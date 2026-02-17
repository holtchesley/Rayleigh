import 'package:atproto_core/atproto_core.dart' show AtUri;
import 'package:bluesky/app_bsky_feed_defs.dart' hide ReplyRef;
import 'package:bluesky/app_bsky_graph_defs.dart' as graph;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:rayleigh/features/profile/profile_screen.dart';
import 'package:rayleigh/shared/widgets/post_feed_item.dart';

class ListDetailScreen extends ConsumerStatefulWidget {
  const ListDetailScreen({super.key, required this.listUri});

  final AtUri listUri;

  @override
  ConsumerState<ListDetailScreen> createState() => _ListDetailScreenState();
}

class _ListDetailScreenState extends ConsumerState<ListDetailScreen>
    with SingleTickerProviderStateMixin {
  graph.ListView? _list;
  List<graph.ListItemView> _items = [];
  String? _cursor;
  bool _loading = true;
  bool _loadingMore = false;

  // Feed tab state.
  List<FeedViewPost> _feedPosts = [];
  String? _feedCursor;
  bool _feedLoading = false;
  bool _feedLoadingMore = false;

  // Subscription state for moderation lists.
  bool _isSubscribed = false;
  bool _subscribing = false;

  TabController? _tabController;

  bool get _isOwnList {
    final session = ref.read(sessionProvider).value;
    return session != null && _list != null && _list!.creator.did == session.did;
  }

  bool get _isModerationList =>
      _list?.purpose.knownValue ==
      graph.KnownListPurpose.appBskyGraphDefsModlist;

  bool get _isCurationList =>
      _list?.purpose.knownValue ==
      graph.KnownListPurpose.appBskyGraphDefsCuratelist;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.graph.getList(list: widget.listUri, limit: 30);
      if (mounted) {
        final list = resp.data.list;
        // Check if the viewer is subscribed to this moderation list.
        final subscribed = list.viewer?.muted == true ||
            list.viewer?.blocked != null;

        final showFeed = list.purpose.knownValue ==
            graph.KnownListPurpose.appBskyGraphDefsCuratelist;

        _tabController?.dispose();
        _tabController = TabController(
          length: showFeed ? 2 : 1,
          vsync: this,
        );

        setState(() {
          _list = list;
          _items = resp.data.items;
          _cursor = resp.data.cursor;
          _isSubscribed = subscribed;
          _loading = false;
        });

        // Auto-load feed for curation lists.
        if (showFeed) {
          _loadFeed();
        }
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadFeed() async {
    if (_feedLoading) return;
    setState(() => _feedLoading = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.feed.getListFeed(
        list: widget.listUri,
        limit: 25,
      );
      if (mounted) {
        setState(() {
          _feedPosts = resp.data.feed;
          _feedCursor = resp.data.cursor;
          _feedLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _feedLoading = false);
    }
  }

  Future<void> _loadMoreFeed() async {
    if (_feedLoadingMore || _feedCursor == null) return;
    setState(() => _feedLoadingMore = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.feed.getListFeed(
        list: widget.listUri,
        limit: 25,
        cursor: _feedCursor,
      );
      if (mounted) {
        setState(() {
          _feedPosts = [..._feedPosts, ...resp.data.feed];
          _feedCursor = resp.data.cursor;
          _feedLoadingMore = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _feedLoadingMore = false);
    }
  }

  Future<void> _toggleSubscription() async {
    if (_subscribing) return;
    setState(() => _subscribing = true);
    try {
      final bsky = ref.read(blueskyProvider);
      if (_isSubscribed) {
        // Unsubscribe: unmute the list.
        await bsky.graph.unmuteActorList(list: widget.listUri);
        setState(() => _isSubscribed = false);
      } else {
        // Subscribe: mute the list (applies moderation).
        await bsky.graph.muteActorList(list: widget.listUri);
        setState(() => _isSubscribed = true);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isSubscribed ? 'Subscribed to list' : 'Unsubscribed from list',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _subscribing = false);
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _cursor == null) return;
    setState(() => _loadingMore = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.graph.getList(
        list: widget.listUri,
        limit: 30,
        cursor: _cursor,
      );
      if (mounted) {
        setState(() {
          _items = [..._items, ...resp.data.items];
          _cursor = resp.data.cursor;
          _loadingMore = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _addMember() async {
    final handle = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final controller = TextEditingController();
        return AlertDialog(
          title: const Text('Add Member'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(
              labelText: 'Handle or DID',
              hintText: 'user.bsky.social',
            ),
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                final text = controller.text.trim();
                if (text.isNotEmpty) Navigator.pop(ctx, text);
              },
              child: const Text('Add'),
            ),
          ],
        );
      },
    );
    if (handle == null) return;

    try {
      final bsky = ref.read(blueskyProvider);
      // Resolve handle to DID if needed.
      String did = handle;
      if (!handle.startsWith('did:')) {
        final cleanHandle =
            handle.startsWith('@') ? handle.substring(1) : handle;
        final resp =
            await bsky.atproto.identity.resolveHandle(handle: cleanHandle);
        did = resp.data.did;
      }

      await bsky.graph.listitem.create(
        subject: did,
        list: widget.listUri,
      );
      _load(); // Refresh.
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to add member: $e')),
        );
      }
    }
  }

  Future<void> _removeMember(graph.ListItemView item) async {
    try {
      final bsky = ref.read(blueskyProvider);
      await bsky.graph.listitem.delete(rkey: item.uri.rkey);
      setState(() => _items.remove(item));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to remove member: $e')),
        );
      }
    }
  }

  Future<void> _deleteList() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete List'),
        content: Text('Delete "${_list?.name}"? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      final bsky = ref.read(blueskyProvider);
      await bsky.graph.list.delete(rkey: widget.listUri.rkey);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete list: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    if (_loading) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final list = _list;
    if (list == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('List not found')),
      );
    }

    final purposeLabel = list.purpose.knownValue ==
            graph.KnownListPurpose.appBskyGraphDefsModlist
        ? 'Moderation List'
        : list.purpose.knownValue ==
                graph.KnownListPurpose.appBskyGraphDefsCuratelist
            ? 'Curation List'
            : 'Reference List';

    return Scaffold(
      appBar: AppBar(
        title: Text(list.name),
        actions: [
          if (_isOwnList)
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'add') _addMember();
                if (value == 'delete') _deleteList();
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'add',
                  child: Text('Add member'),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Text('Delete list',
                      style: TextStyle(color: Colors.red)),
                ),
              ],
            ),
        ],
      ),
      body: Column(
        children: [
          // List header
          Padding(
            padding: const EdgeInsets.all(AlfTokens.spaceLg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (list.avatar != null)
                      CircleAvatar(
                        radius: 24,
                        backgroundImage:
                            CachedNetworkImageProvider(list.avatar!),
                      )
                    else
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: palette.backgroundLight,
                        child: Icon(Icons.list, color: palette.icon),
                      ),
                    const SizedBox(width: AlfTokens.spaceMd),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            list.name,
                            style: AlfTypography.titleSm
                                .copyWith(color: palette.text),
                          ),
                          Text(
                            '$purposeLabel · by @${list.creator.handle}',
                            style: AlfTypography.textXs
                                .copyWith(color: palette.textLight),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (list.description != null &&
                    list.description!.isNotEmpty) ...[
                  const SizedBox(height: AlfTokens.spaceSm),
                  Text(
                    list.description!,
                    style:
                        AlfTypography.textSm.copyWith(color: palette.text),
                  ),
                ],
                const SizedBox(height: AlfTokens.spaceSm),
                Row(
                  children: [
                    Text(
                      '${list.listItemCount ?? _items.length} members',
                      style: AlfTypography.textSmBold
                          .copyWith(color: palette.textLight),
                    ),
                    const SizedBox(width: AlfTokens.spaceLg),
                    if (_isModerationList && !_isOwnList)
                      FilledButton.tonal(
                        onPressed: _subscribing ? null : _toggleSubscription,
                        style: FilledButton.styleFrom(
                          backgroundColor: _isSubscribed
                              ? palette.backgroundLight
                              : AlfColors.brandBlue,
                          foregroundColor: _isSubscribed
                              ? palette.text
                              : Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AlfTokens.spaceMd,
                            vertical: AlfTokens.spaceXs,
                          ),
                        ),
                        child: Text(
                          _isSubscribed ? 'Unsubscribe' : 'Subscribe',
                          style: AlfTypography.textXs,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          // Tabs for curation lists
          if (_isCurationList && _tabController != null) ...[
            TabBar(
              controller: _tabController,
              tabs: const [
                Tab(text: 'Members'),
                Tab(text: 'Feed'),
              ],
            ),
          ],
          Divider(color: palette.border, height: 1),
          // Content
          Expanded(
            child: _isCurationList && _tabController != null
                ? TabBarView(
                    controller: _tabController,
                    children: [
                      _buildMembersList(palette),
                      _buildFeedList(palette),
                    ],
                  )
                : _buildMembersList(palette),
          ),
        ],
      ),
    );
  }

  Widget _buildMembersList(AppPalette palette) {
    if (_items.isEmpty) {
      return Center(
        child: Text(
          'No members',
          style: AlfTypography.textMd.copyWith(color: palette.textLight),
        ),
      );
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.pixels >=
            notification.metrics.maxScrollExtent - 200) {
          _loadMore();
        }
        return false;
      },
      child: ListView.builder(
        itemCount: _items.length + (_loadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == _items.length) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final item = _items[index];
          return _MemberTile(
            item: item,
            palette: palette,
            canRemove: _isOwnList,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => ProfileScreen(actor: item.subject.did),
            )),
            onRemove: () => _removeMember(item),
          );
        },
      ),
    );
  }

  Widget _buildFeedList(AppPalette palette) {
    if (_feedLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_feedPosts.isEmpty) {
      return Center(
        child: Text(
          'No posts from list members',
          style: AlfTypography.textMd.copyWith(color: palette.textLight),
        ),
      );
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.pixels >=
            notification.metrics.maxScrollExtent - 200) {
          _loadMoreFeed();
        }
        return false;
      },
      child: ListView.builder(
        itemCount: _feedPosts.length + (_feedLoadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == _feedPosts.length) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return PostFeedItem(feedViewPost: _feedPosts[index]);
        },
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({
    required this.item,
    required this.palette,
    required this.canRemove,
    this.onTap,
    this.onRemove,
  });

  final graph.ListItemView item;
  final AppPalette palette;
  final bool canRemove;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final profile = item.subject;
    return ListTile(
      leading: CircleAvatar(
        backgroundImage: profile.avatar != null
            ? CachedNetworkImageProvider(profile.avatar!)
            : null,
        child: profile.avatar == null
            ? const Icon(Icons.person, size: 20)
            : null,
      ),
      title: Text(
        profile.displayName ?? profile.handle,
        style: AlfTypography.textSmBold.copyWith(color: palette.text),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '@${profile.handle}',
        style: AlfTypography.textXs.copyWith(color: palette.textLight),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: canRemove
          ? IconButton(
              icon: Icon(Icons.remove_circle_outline,
                  size: 20, color: palette.textLight),
              onPressed: onRemove,
            )
          : null,
      onTap: onTap,
    );
  }
}
