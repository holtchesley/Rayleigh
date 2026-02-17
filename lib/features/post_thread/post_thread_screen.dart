import 'package:atproto_core/atproto_core.dart';
import 'package:bluesky/app_bsky_feed_defs.dart' hide ReplyRef;
import 'package:bluesky/app_bsky_unspecced_getpostthreadv2.dart'
    hide ThreadItem;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:atproto/com_atproto_repo_strongref.dart';
import 'package:bluesky/app_bsky_feed_post.dart';

import '../../features/settings/moderation/muted_threads_provider.dart';
import '../compose/compose_screen.dart';
import '../profile/profile_screen.dart';
import 'liked_by_screen.dart';
import 'models/thread_item.dart';
import 'post_quotes_screen.dart';
import 'reposted_by_screen.dart';
import 'thread_traversal.dart';
import 'widgets/thread_items.dart';

class PostThreadScreen extends ConsumerStatefulWidget {
  const PostThreadScreen({super.key, required this.uri});

  final AtUri uri;

  @override
  ConsumerState<PostThreadScreen> createState() => _PostThreadScreenState();
}

class _PostThreadScreenState extends ConsumerState<PostThreadScreen> {
  late Future<XRPCResponse<UnspeccedGetPostThreadV2Output>> _threadFuture;
  ThreadViewMode _viewMode = ThreadViewMode.linear;
  ThreadSortOrder _sortOrder = ThreadSortOrder.top;

  // Inline reply state.
  final _replyController = TextEditingController();
  bool _sendingReply = false;
  PostView? _anchorPost;

  @override
  void initState() {
    super.initState();
    _loadThread();
  }

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  void _loadThread() {
    final bsky = ref.read(blueskyProvider);
    _threadFuture = bsky.unspecced.getPostThreadV2(
      anchor: widget.uri,
      sort: _v2Sort(_sortOrder),
      branchingFactor: _viewMode == ThreadViewMode.tree ? 10 : 1,
    );
  }

  static UnspeccedGetPostThreadV2Sort _v2Sort(ThreadSortOrder order) {
    return switch (order) {
      ThreadSortOrder.top => UnspeccedGetPostThreadV2Sort.knownValue(
          data: KnownUnspeccedGetPostThreadV2Sort.top),
      ThreadSortOrder.oldest => UnspeccedGetPostThreadV2Sort.knownValue(
          data: KnownUnspeccedGetPostThreadV2Sort.oldest),
      ThreadSortOrder.newest => UnspeccedGetPostThreadV2Sort.knownValue(
          data: KnownUnspeccedGetPostThreadV2Sort.newest),
    };
  }

  /// Get the root URI of the thread. If the anchor post has a reply record
  /// pointing to a root, use that; otherwise the anchor post itself is the root.
  String? _getRootUri() {
    final post = _anchorPost;
    if (post == null) return widget.uri.toString();
    final replyRecord = post.record;
    if (replyRecord['reply'] != null) {
      final rootData = replyRecord['reply'] as Map<String, dynamic>? ?? {};
      final rootUri = rootData['root']?['uri'] as String?;
      if (rootUri != null) return rootUri;
    }
    return post.uri.toString();
  }

  Future<void> _toggleMuteThread() async {
    final rootUri = _getRootUri();
    if (rootUri == null) return;

    final notifier = ref.read(mutedThreadsProvider.notifier);
    final isMuted = notifier.isMuted(rootUri);

    try {
      if (isMuted) {
        await notifier.unmuteThread(rootUri);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Thread unmuted')),
          );
        }
      } else {
        await notifier.muteThread(rootUri);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Thread muted')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to ${isMuted ? 'unmute' : 'mute'} thread: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Post'),
        actions: [
          // View mode toggle
          IconButton(
            icon: Icon(
              _viewMode == ThreadViewMode.tree
                  ? Icons.account_tree
                  : Icons.list,
            ),
            tooltip: _viewMode == ThreadViewMode.tree
                ? 'Switch to linear'
                : 'Switch to tree',
            onPressed: () {
              setState(() {
                _viewMode = _viewMode == ThreadViewMode.linear
                    ? ThreadViewMode.tree
                    : ThreadViewMode.linear;
                _loadThread();
              });
            },
          ),
          // Sort picker
          PopupMenuButton<ThreadSortOrder>(
            icon: const Icon(Icons.sort),
            tooltip: 'Sort replies',
            onSelected: (order) => setState(() {
              _sortOrder = order;
              _loadThread();
            }),
            itemBuilder: (_) => [
              _sortMenuItem(ThreadSortOrder.top, 'Top', Icons.trending_up),
              _sortMenuItem(
                  ThreadSortOrder.oldest, 'Oldest', Icons.arrow_upward),
              _sortMenuItem(
                  ThreadSortOrder.newest, 'Newest', Icons.arrow_downward),
            ],
          ),
          // Thread actions menu (mute/unmute)
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            tooltip: 'Thread actions',
            onSelected: (action) {
              if (action == 'mute_thread') {
                _toggleMuteThread();
              }
            },
            itemBuilder: (_) {
              final rootUri = _getRootUri();
              final isMuted = rootUri != null &&
                  ref.read(mutedThreadsProvider.notifier).isMuted(rootUri);
              return [
                PopupMenuItem(
                  value: 'mute_thread',
                  child: Row(
                    children: [
                      Icon(
                        isMuted
                            ? Icons.notifications_active
                            : Icons.notifications_off_outlined,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(isMuted ? 'Unmute thread' : 'Mute thread'),
                    ],
                  ),
                ),
              ];
            },
          ),
        ],
      ),
      body: FutureBuilder(
        future: _threadFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AlfTokens.spaceLg),
                child: Text(
                  'Error loading thread: ${snapshot.error}',
                  style:
                      AlfTypography.textMd.copyWith(color: palette.textLight),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final response = snapshot.data!.data;

          // Find the anchor post (depth 0) for inline reply.
          _anchorPost = null;
          for (final item in response.thread) {
            if (item.depth == 0 && item.value.isThreadItemPost) {
              _anchorPost = item.value.threadItemPost!.post;
              break;
            }
          }

          final items = flattenThreadV2(
            response.thread,
            viewMode: _viewMode,
          );

          if (items.isEmpty) {
            return Center(
              child: Text(
                'Post not found',
                style:
                    AlfTypography.textMd.copyWith(color: palette.textLight),
              ),
            );
          }

          return Column(
            children: [
              Expanded(
                child: ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (context, index) =>
                      _buildItem(context, items[index]),
                ),
              ),
              // Inline reply bar
              Container(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: palette.border)),
                  color: palette.background,
                ),
                padding: EdgeInsets.only(
                  left: AlfTokens.spaceLg,
                  right: AlfTokens.spaceSm,
                  top: AlfTokens.spaceSm,
                  bottom: MediaQuery.of(context).padding.bottom +
                      AlfTokens.spaceSm,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _replyController,
                        maxLines: 2,
                        minLines: 1,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _sendInlineReply(),
                        style: AlfTypography.textSm
                            .copyWith(color: palette.text),
                        decoration: InputDecoration(
                          hintText: 'Write a reply...',
                          hintStyle: AlfTypography.textSm
                              .copyWith(color: palette.textLight),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                                AlfTokens.radiusLg),
                            borderSide:
                                BorderSide(color: palette.border),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                                AlfTokens.radiusLg),
                            borderSide:
                                BorderSide(color: palette.border),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                                AlfTokens.radiusLg),
                            borderSide: BorderSide(
                                color: palette.primary500),
                          ),
                          contentPadding:
                              const EdgeInsets.symmetric(
                            horizontal: AlfTokens.spaceMd,
                            vertical: AlfTokens.spaceSm,
                          ),
                          filled: true,
                          fillColor: palette.backgroundLight,
                        ),
                      ),
                    ),
                    const SizedBox(width: AlfTokens.spaceSm),
                    IconButton(
                      onPressed:
                          _sendingReply ? null : _sendInlineReply,
                      icon: _sendingReply
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2),
                            )
                          : Icon(Icons.send,
                              color: AlfColors.brandBlue),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildItem(BuildContext context, ThreadItem item) {
    switch (item) {
      case ThreadItemPost():
        if (item.ui.isAnchor) {
          return ThreadItemAnchorWidget(
            post: item.post,
            showParentReplyLine: item.ui.showParentReplyLine,
            onTapAuthor: () => _navigateToProfile(item.post.author.did),
            onTapReply: () => _openComposer(item.post),
            onTapLikes: () => _navigateToLikedBy(item.post.uri),
            onTapReposts: () => _navigateToRepostedBy(item.post.uri),
            onTapQuotes: () => _navigateToQuotes(item.post.uri),
          );
        }
        if (_viewMode == ThreadViewMode.tree && item.depth > 0) {
          return _wrapWithHideReply(
            item,
            ThreadItemTreePostWidget(
              item: item,
              onTap: () => _navigateToThread(item.post.uri),
              onTapAuthor: () => _navigateToProfile(item.post.author.did),
            ),
          );
        }
        return _wrapWithHideReply(item, _buildLinearPostItem(item));

      case ThreadItemNotFound():
        return ThreadItemTombstoneWidget(
          message: 'Post not found — it may have been deleted.',
          showParentReplyLine: item.ui.showParentReplyLine,
          showChildReplyLine: item.ui.showChildReplyLine,
        );

      case ThreadItemBlocked():
        return ThreadItemTombstoneWidget(
          message: 'Post hidden — from a blocked user.',
          showParentReplyLine: item.ui.showParentReplyLine,
          showChildReplyLine: item.ui.showChildReplyLine,
        );

      case ThreadItemReadMore():
        return ThreadItemReadMoreWidget(
          item: item,
          isTreeView: _viewMode == ThreadViewMode.tree,
          onTap: () => _navigateToThread(item.uri),
        );
    }
  }

  /// Wraps a reply widget with long-press "Hide reply" action when the
  /// current user is the thread author.
  Widget _wrapWithHideReply(ThreadItemPost item, Widget child) {
    final session = ref.read(sessionProvider).value;
    final isThreadAuthor =
        _anchorPost != null && session?.did == _anchorPost!.author.did;
    if (!isThreadAuthor || item.depth <= 0) return child;

    return GestureDetector(
      onLongPress: () => _showHideReplyDialog(item.post),
      child: child,
    );
  }

  void _showHideReplyDialog(PostView reply) {
    final palette = AppPaletteProvider.of(context);
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.visibility_off, color: palette.icon),
              title: const Text('Hide reply'),
              subtitle: const Text('This reply will be hidden from the thread'),
              onTap: () {
                Navigator.pop(ctx);
                _hideReply(reply.uri);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _hideReply(AtUri replyUri) async {
    try {
      final bsky = ref.read(blueskyProvider);
      final session = ref.read(sessionProvider).value!;
      final postRkey = widget.uri.rkey;

      // Try to get existing threadgate.
      List<AtUri> hiddenReplies = [];
      try {
        final existing =
            await bsky.feed.threadgate.get(repo: session.did, rkey: postRkey);
        final record = existing.data.value;
        final existingHidden = record['hiddenReplies'] as List<dynamic>?;
        if (existingHidden != null) {
          hiddenReplies = existingHidden
              .map((e) => AtUri(e.toString()))
              .toList();
        }
      } catch (_) {
        // No threadgate exists yet.
      }

      hiddenReplies.add(replyUri);

      await bsky.feed.threadgate.put(
        post: widget.uri,
        hiddenReplies: hiddenReplies,
        rkey: postRkey,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Reply hidden')),
        );
        // Reload thread.
        setState(_loadThread);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to hide reply: $e')),
        );
      }
    }
  }

  Widget _buildLinearPostItem(ThreadItemPost item) {
    // For linear parent/reply posts, we need IntrinsicHeight so the reply
    // line Expanded widget gets a bounded height.
    return IntrinsicHeight(
      child: ThreadItemPostWidget(
        item: item,
        onTap: item.depth != 0 ? () => _navigateToThread(item.post.uri) : null,
        onTapAuthor: () => _navigateToProfile(item.post.author.did),
      ),
    );
  }

  PopupMenuItem<ThreadSortOrder> _sortMenuItem(
    ThreadSortOrder order,
    String label,
    IconData icon,
  ) {
    return PopupMenuItem(
      value: order,
      child: Row(
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 8),
          Text(label),
          if (_sortOrder == order) ...[
            const Spacer(),
            const Icon(Icons.check, size: 18),
          ],
        ],
      ),
    );
  }

  void _navigateToProfile(String did) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ProfileScreen(actor: did)),
    );
  }

  void _navigateToThread(AtUri uri) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PostThreadScreen(uri: uri)),
    );
  }

  void _navigateToLikedBy(AtUri uri) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => LikedByScreen(uri: uri)),
    );
  }

  void _navigateToRepostedBy(AtUri uri) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => RepostedByScreen(uri: uri)),
    );
  }

  void _openComposer(PostView post) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ComposeScreen(replyTo: post)),
    );
  }

  void _navigateToQuotes(AtUri uri) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PostQuotesScreen(postUri: uri)),
    );
  }

  Future<void> _sendInlineReply() async {
    final text = _replyController.text.trim();
    if (text.isEmpty || _sendingReply || _anchorPost == null) return;

    setState(() => _sendingReply = true);

    try {
      final bsky = ref.read(blueskyProvider);
      final parent = _anchorPost!;
      final parentRef = RepoStrongRef(uri: parent.uri, cid: parent.cid);

      // Determine root ref.
      final replyRecord = parent.record;
      RepoStrongRef rootRef;
      if (replyRecord['reply'] != null) {
        final rootData =
            replyRecord['reply'] as Map<String, dynamic>? ?? {};
        final rootUri = rootData['root']?['uri'] as String?;
        final rootCid = rootData['root']?['cid'] as String?;
        if (rootUri != null && rootCid != null) {
          rootRef = RepoStrongRef(uri: AtUri(rootUri), cid: rootCid);
        } else {
          rootRef = parentRef;
        }
      } else {
        rootRef = parentRef;
      }

      await bsky.feed.post.create(
        text: text,
        reply: ReplyRef(root: rootRef, parent: parentRef),
      );

      _replyController.clear();
      // Reload thread to show new reply.
      setState(() {
        _sendingReply = false;
        _loadThread();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to reply: $e')),
        );
        setState(() => _sendingReply = false);
      }
    }
  }
}
