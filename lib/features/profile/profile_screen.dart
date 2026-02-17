import 'package:atproto/com_atproto_label_defs.dart';
import 'package:atproto_core/atproto_core.dart';
import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:bluesky/app_bsky_feed_defs.dart';
import 'package:bluesky/app_bsky_actor_status.dart';
import 'package:bluesky/app_bsky_embed_external.dart';
import 'package:bluesky/app_bsky_labeler_defs.dart';
import 'package:bluesky/app_bsky_labeler_getservices.dart';
import 'package:bluesky/app_bsky_notification_defs.dart';
import 'package:bluesky/app_bsky_feed_getauthorfeed.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/session/session_provider.dart';
import '../../core/theme/alf_colors.dart';
import '../../core/theme/alf_theme.dart';
import '../../core/theme/alf_tokens.dart';
import '../../core/theme/alf_typography.dart';
import '../../shared/widgets/post_feed_item.dart';
import '../../shared/widgets/live_status_badge.dart';
import '../../shared/widgets/verification_badge.dart';
import '../messages/chat_screen.dart';
import '../post_thread/post_thread_screen.dart';
import '../settings/moderation/report_dialog.dart';
import '../settings/settings_screen.dart';
import 'edit_profile_screen.dart';
import 'known_followers_screen.dart';
import 'profile_search_screen.dart';
import '../lists/lists_screen.dart';
import '../starter_packs/actor_starter_packs_screen.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key, required this.actor});

  /// DID or handle.
  final String actor;

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen>
    with SingleTickerProviderStateMixin {
  ProfileViewDetailed? _profile;
  bool _loading = true;
  String? _error;

  // Follow state (optimistic).
  bool? _followOverride;
  AtUri? _followUri;
  int _followerCountDelta = 0;

  // Activity subscription state (optimistic).
  bool? _subscriptionOverride;

  // Known followers.
  List<ProfileView>? _knownFollowers;

  // Suggested follows.
  List<ProfileView>? _suggestedFollows;

  late TabController _tabController;

  bool get _isOwnProfile {
    final session = ref.read(sessionProvider).value;
    return session != null && session.did == widget.actor;
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadProfile();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final bsky = ref.read(blueskyProvider);
      final profileResp =
          await bsky.actor.getProfile(actor: widget.actor);
      setState(() {
        _profile = profileResp.data;
        _loading = false;
        _followOverride = null;
        _followUri = null;
        _followerCountDelta = 0;
      });

      // Load known followers and suggested follows in background.
      if (!_isOwnProfile) {
        _loadKnownFollowers();
        _loadSuggestedFollows();
      }
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _loadKnownFollowers() async {
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.graph.getKnownFollowers(
        actor: widget.actor,
        limit: 5,
      );
      if (mounted) {
        setState(() => _knownFollowers = resp.data.followers);
      }
    } catch (_) {
      // Non-critical, silently fail.
    }
  }

  Future<void> _loadSuggestedFollows() async {
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.graph.getSuggestedFollowsByActor(
        actor: widget.actor,
      );
      if (mounted) {
        setState(() => _suggestedFollows = resp.data.suggestions);
      }
    } catch (_) {
      // Non-critical, silently fail.
    }
  }

  void _onProfileAction(String action, ProfileViewDetailed profile) {
    switch (action) {
      case 'mute':
        _muteAccount(profile);
      case 'block':
        _blockAccount(profile);
      case 'report':
        showReportAccountDialog(
          context: context,
          ref: ref,
          did: profile.did,
        );
    }
  }

  Future<void> _muteAccount(ProfileViewDetailed profile) async {
    try {
      final bsky = ref.read(blueskyProvider);
      await bsky.graph.muteActor(actor: profile.did);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Muted @${profile.handle}'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to mute: $e')),
        );
      }
    }
  }

  Future<void> _blockAccount(ProfileViewDetailed profile) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Block account'),
        content: Text(
          'Block @${profile.handle}? They will not be able to see your posts or interact with you.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Block'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      final bsky = ref.read(blueskyProvider);
      await bsky.graph.block.create(subject: profile.did);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Blocked @${profile.handle}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to block: $e')),
        );
      }
    }
  }

  Future<void> _openChat() async {
    final profile = _profile;
    if (profile == null) return;

    try {
      final chat = ref.read(blueskyChatProvider);
      final resp =
          await chat.convo.getConvoForMembers(members: [profile.did]);
      if (mounted) {
        Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ChatScreen(convoId: resp.data.convo.id),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open chat: $e')),
        );
      }
    }
  }

  Future<void> _toggleFollow() async {
    HapticFeedback.lightImpact();
    final profile = _profile;
    if (profile == null) return;

    final wasFollowing = _followOverride ?? profile.viewer?.hasFollowing == true;
    final existingFollowUri = _followUri ?? profile.viewer?.following;

    setState(() {
      _followOverride = !wasFollowing;
      _followerCountDelta += wasFollowing ? -1 : 1;
      if (wasFollowing) _followUri = null;
    });

    try {
      final bsky = ref.read(blueskyProvider);
      if (wasFollowing && existingFollowUri != null) {
        await bsky.graph.follow.delete(rkey: existingFollowUri.rkey);
      } else if (!wasFollowing) {
        final resp = await bsky.graph.follow.create(
          subject: profile.did,
        );
        setState(() => _followUri = resp.data.uri);
      }
    } catch (_) {
      setState(() {
        _followOverride = wasFollowing;
        _followerCountDelta += wasFollowing ? 1 : -1;
        if (wasFollowing) _followUri = existingFollowUri;
      });
    }
  }

  Future<void> _setLiveStatus() async {
    final urlController = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Go Live'),
        content: TextField(
          controller: urlController,
          decoration: const InputDecoration(
            labelText: 'Stream URL',
            hintText: 'https://...',
          ),
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.done,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, urlController.text.trim()),
            child: const Text('Go Live'),
          ),
        ],
      ),
    );

    if (result == null || result.isEmpty) return;

    try {
      final bsky = ref.read(blueskyProvider);
      await bsky.actor.status.put(
        status: const ActorStatusStatus.knownValue(
          data: KnownActorStatusStatus.appBskyActorStatusLive,
        ),
        embed: UActorStatusEmbed.embedExternal(
          data: EmbedExternal(
            external: EmbedExternalExternal(
              uri: result,
              title: 'Live Stream',
              description: '',
            ),
          ),
        ),
      );
      _loadProfile();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to go live: $e')),
        );
      }
    }
  }

  Future<void> _removeLiveStatus() async {
    try {
      final bsky = ref.read(blueskyProvider);
      await bsky.actor.status.delete();
      _loadProfile();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to end live: $e')),
        );
      }
    }
  }

  Future<void> _showLabelDefinitions(String profileDid) async {
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.labeler.getServices(
        dids: [profileDid],
        detailed: true,
      );

      if (!mounted) return;

      final labelDefs = <LabelValueDefinition>[];
      for (final view in resp.data.views) {
        if (view.isLabelerViewDetailed) {
          final detailed = view.labelerViewDetailed!;
          if (detailed.policies.labelValueDefinitions != null) {
            labelDefs.addAll(detailed.policies.labelValueDefinitions!);
          }
        }
      }

      final palette = AppPaletteProvider.of(context);
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: palette.background,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AlfTokens.radiusLg),
          ),
        ),
        builder: (ctx) => DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize: 0.3,
          maxChildSize: 0.9,
          expand: false,
          builder: (ctx, scrollController) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(AlfTokens.spaceLg),
                child: Text(
                  'Label Definitions',
                  style: AlfTypography.titleSm.copyWith(color: palette.text),
                ),
              ),
              Divider(color: palette.border, height: 1),
              Expanded(
                child: labelDefs.isEmpty
                    ? Center(
                        child: Text(
                          'No custom label definitions',
                          style: AlfTypography.textMd
                              .copyWith(color: palette.textLight),
                        ),
                      )
                    : ListView.builder(
                        controller: scrollController,
                        itemCount: labelDefs.length,
                        itemBuilder: (ctx, index) {
                          final def = labelDefs[index];
                          final name = def.locales.isNotEmpty
                              ? def.locales.first.name
                              : def.identifier;
                          final description = def.locales.isNotEmpty
                              ? def.locales.first.description
                              : '';
                          return ListTile(
                            leading: Icon(
                              Icons.label_outline,
                              color: palette.icon,
                            ),
                            title: Text(
                              name,
                              style: AlfTypography.textSmBold
                                  .copyWith(color: palette.text),
                            ),
                            subtitle: description.isNotEmpty
                                ? Text(
                                    description,
                                    style: AlfTypography.textXs
                                        .copyWith(color: palette.textLight),
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                  )
                                : null,
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load label definitions: $e')),
        );
      }
    }
  }

  Future<void> _toggleSubscription() async {
    HapticFeedback.lightImpact();
    final profile = _profile;
    if (profile == null) return;

    final wasSubscribed = _subscriptionOverride ??
        profile.viewer?.hasActivitySubscription == true;

    // Optimistic update.
    setState(() => _subscriptionOverride = !wasSubscribed);

    try {
      final bsky = ref.read(blueskyProvider);
      await bsky.notification.putActivitySubscription(
        subject: profile.did,
        activitySubscription: ActivitySubscription(
          post: !wasSubscribed,
          reply: !wasSubscribed,
        ),
      );
    } catch (_) {
      // Revert on failure.
      setState(() => _subscriptionOverride = wasSubscribed);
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

    if (_error != null || _profile == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error ?? 'Profile not found'),
              const SizedBox(height: 16),
              FilledButton(
                  onPressed: _loadProfile, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }

    final profile = _profile!;
    final isFollowing =
        _followOverride ?? profile.viewer?.hasFollowing == true;
    final followersCount =
        (profile.followersCount ?? 0) + _followerCountDelta;

    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          SliverAppBar(
            expandedHeight: 150,
            pinned: true,
            actions: [
              // Search user's posts
              IconButton(
                icon: const Icon(Icons.search),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ProfileSearchScreen(
                    actor: widget.actor,
                    handle: profile.handle,
                  ),
                )),
              ),
              // User's lists
              IconButton(
                icon: const Icon(Icons.list),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ListsScreen(actor: widget.actor),
                )),
              ),
              // User's starter packs
              IconButton(
                icon: const Icon(Icons.backpack_outlined),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ActorStarterPacksScreen(
                    actor: widget.actor,
                    actorName: _profile?.displayName,
                  ),
                )),
              ),
              if (_isOwnProfile)
                IconButton(
                  icon: const Icon(Icons.settings_outlined),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const SettingsScreen(),
                    ),
                  ),
                )
              else
                PopupMenuButton<String>(
                  onSelected: (value) => _onProfileAction(value, profile),
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'mute',
                      child: Text('Mute account'),
                    ),
                    const PopupMenuItem(
                      value: 'block',
                      child: Text('Block account'),
                    ),
                    const PopupMenuItem(
                      value: 'report',
                      child: Text('Report account'),
                    ),
                  ],
                ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: profile.banner != null
                  ? CachedNetworkImage(
                      imageUrl: profile.banner!,
                      fit: BoxFit.cover,
                    )
                  : Container(color: AlfColors.blue3),
            ),
          ),
          SliverToBoxAdapter(
            child: _ProfileHeader(
              profile: profile,
              palette: palette,
              isOwnProfile: _isOwnProfile,
              isFollowing: isFollowing,
              isSubscribed: _subscriptionOverride ??
                  profile.viewer?.hasActivitySubscription == true,
              followersCount: followersCount,
              isLabeler: profile.associated?.labeler == true,
              onToggleFollow: _toggleFollow,
              onToggleSubscription: _toggleSubscription,
              onMessage: _openChat,
              onGoLive: _setLiveStatus,
              onEndLive: _removeLiveStatus,
              onEditProfile: () async {
                final updated = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => EditProfileScreen(profile: profile),
                  ),
                );
                if (updated == true) _loadProfile();
              },
              onViewLabelDefinitions: profile.associated?.labeler == true
                  ? () => _showLabelDefinitions(profile.did)
                  : null,
            ),
          ),
          // Known followers section
          if (_knownFollowers != null && _knownFollowers!.isNotEmpty)
            SliverToBoxAdapter(
              child: _KnownFollowersSection(
                followers: _knownFollowers!,
                palette: palette,
                onTapSection: () =>
                    Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => KnownFollowersScreen(actor: widget.actor),
                )),
              ),
            ),
          // Suggested follows section
          if (_suggestedFollows != null && _suggestedFollows!.isNotEmpty)
            SliverToBoxAdapter(
              child: _SuggestedFollowsSection(
                suggestions: _suggestedFollows!,
                palette: palette,
                onTapProfile: (did) =>
                    Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ProfileScreen(actor: did),
                )),
              ),
            ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _TabBarDelegate(
              TabBar(
                controller: _tabController,
                labelColor: palette.text,
                unselectedLabelColor: palette.textLight,
                indicatorColor: AlfColors.brandBlue,
                labelStyle: AlfTypography.textSmBold,
                unselectedLabelStyle: AlfTypography.textSm,
                tabs: [
                  const Tab(text: 'Posts'),
                  const Tab(text: 'Replies'),
                  const Tab(text: 'Media'),
                  if (_isOwnProfile)
                    const Tab(text: 'Likes')
                  else
                    const Tab(text: 'Likes'),
                ],
              ),
              palette,
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabController,
          children: [
            _ProfileFeedTab(
              actor: widget.actor,
              filter: FeedGetAuthorFeedFilter.knownValue(
                data: KnownFeedGetAuthorFeedFilter.posts_no_replies,
              ),
            ),
            _ProfileFeedTab(
              actor: widget.actor,
              filter: FeedGetAuthorFeedFilter.knownValue(
                data: KnownFeedGetAuthorFeedFilter.posts_with_replies,
              ),
            ),
            _ProfileFeedTab(
              actor: widget.actor,
              filter: FeedGetAuthorFeedFilter.knownValue(
                data: KnownFeedGetAuthorFeedFilter.posts_with_media,
              ),
            ),
            _LikesTab(actor: widget.actor, isOwnProfile: _isOwnProfile),
          ],
        ),
      ),
    );
  }
}

class _TabBarDelegate extends SliverPersistentHeaderDelegate {
  const _TabBarDelegate(this.tabBar, this.palette);

  final TabBar tabBar;
  final AppPalette palette;

  @override
  double get minExtent => tabBar.preferredSize.height;
  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: palette.background,
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(covariant _TabBarDelegate oldDelegate) => false;
}

/// A reusable tab that loads posts from getAuthorFeed with a filter.
class _ProfileFeedTab extends ConsumerStatefulWidget {
  const _ProfileFeedTab({
    required this.actor,
    required this.filter,
  });

  final String actor;
  final FeedGetAuthorFeedFilter filter;

  @override
  ConsumerState<_ProfileFeedTab> createState() => _ProfileFeedTabState();
}

class _ProfileFeedTabState extends ConsumerState<_ProfileFeedTab>
    with AutomaticKeepAliveClientMixin {
  List<FeedViewPost> _posts = [];
  String? _cursor;
  bool _loading = true;
  bool _loadingMore = false;

  final _scrollController = ScrollController();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _load();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      _loadMore();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.feed.getAuthorFeed(
        actor: widget.actor,
        limit: 30,
        filter: widget.filter,
      );
      if (mounted) {
        setState(() {
          _posts = resp.data.feed;
          _cursor = resp.data.cursor;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _cursor == null) return;
    setState(() => _loadingMore = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.feed.getAuthorFeed(
        actor: widget.actor,
        limit: 30,
        cursor: _cursor,
        filter: widget.filter,
      );
      if (mounted) {
        setState(() {
          _posts = [..._posts, ...resp.data.feed];
          _cursor = resp.data.cursor;
          _loadingMore = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_posts.isEmpty) {
      final palette = AppPaletteProvider.of(context);
      return Center(
        child: Text(
          'No posts yet',
          style: AlfTypography.textMd.copyWith(color: palette.textLight),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        controller: _scrollController,
        itemCount: _posts.length + (_loadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == _posts.length) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final fvp = _posts[index];
          return PostFeedItem(
            feedViewPost: fvp,
            onTapPost: () {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => PostThreadScreen(uri: fvp.post.uri),
              ));
            },
            onTapAuthor: () {
              if (fvp.post.author.did != widget.actor) {
                Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) =>
                      ProfileScreen(actor: fvp.post.author.did),
                ));
              }
            },
          );
        },
      ),
    );
  }
}

/// Likes tab — only works for the logged-in user's own profile.
class _LikesTab extends ConsumerStatefulWidget {
  const _LikesTab({required this.actor, required this.isOwnProfile});
  final String actor;
  final bool isOwnProfile;

  @override
  ConsumerState<_LikesTab> createState() => _LikesTabState();
}

class _LikesTabState extends ConsumerState<_LikesTab>
    with AutomaticKeepAliveClientMixin {
  List<FeedViewPost> _posts = [];
  String? _cursor;
  bool _loading = true;
  bool _loadingMore = false;

  final _scrollController = ScrollController();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    if (widget.isOwnProfile) _load();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      _loadMore();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.feed.getActorLikes(
        actor: widget.actor,
        limit: 30,
      );
      if (mounted) {
        setState(() {
          _posts = resp.data.feed;
          _cursor = resp.data.cursor;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _cursor == null) return;
    setState(() => _loadingMore = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.feed.getActorLikes(
        actor: widget.actor,
        limit: 30,
        cursor: _cursor,
      );
      if (mounted) {
        setState(() {
          _posts = [..._posts, ...resp.data.feed];
          _cursor = resp.data.cursor;
          _loadingMore = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final palette = AppPaletteProvider.of(context);

    if (!widget.isOwnProfile) {
      return Center(
        child: Text(
          'Likes are private',
          style: AlfTypography.textMd.copyWith(color: palette.textLight),
        ),
      );
    }
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_posts.isEmpty) {
      return Center(
        child: Text(
          'No liked posts yet',
          style: AlfTypography.textMd.copyWith(color: palette.textLight),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        controller: _scrollController,
        itemCount: _posts.length + (_loadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == _posts.length) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final fvp = _posts[index];
          return PostFeedItem(
            feedViewPost: fvp,
            onTapPost: () {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => PostThreadScreen(uri: fvp.post.uri),
              ));
            },
            onTapAuthor: () {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) =>
                    ProfileScreen(actor: fvp.post.author.did),
              ));
            },
          );
        },
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.profile,
    required this.palette,
    required this.isOwnProfile,
    required this.isFollowing,
    required this.isSubscribed,
    required this.followersCount,
    this.isLabeler = false,
    this.onToggleFollow,
    this.onToggleSubscription,
    this.onMessage,
    this.onGoLive,
    this.onEndLive,
    this.onEditProfile,
    this.onViewLabelDefinitions,
  });

  final ProfileViewDetailed profile;
  final AppPalette palette;
  final bool isOwnProfile;
  final bool isFollowing;
  final bool isSubscribed;
  final int followersCount;
  final bool isLabeler;
  final VoidCallback? onToggleFollow;
  final VoidCallback? onToggleSubscription;
  final VoidCallback? onMessage;
  final VoidCallback? onGoLive;
  final VoidCallback? onEndLive;
  final VoidCallback? onEditProfile;
  final VoidCallback? onViewLabelDefinitions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AlfTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Avatar row + follow button
          Row(
            children: [
              CircleAvatar(
                radius: 40,
                backgroundImage: profile.avatar != null
                    ? CachedNetworkImageProvider(profile.avatar!)
                    : null,
                child: profile.avatar == null
                    ? const Icon(Icons.person, size: 40)
                    : null,
              ),
              const Spacer(),
              if (isOwnProfile) ...[
                if (profile.status != null)
                  Padding(
                    padding: const EdgeInsets.only(right: AlfTokens.spaceXs),
                    child: OutlinedButton.icon(
                      onPressed: onEndLive,
                      icon: const Icon(Icons.stop_circle, color: AlfColors.red3, size: 18),
                      label: Text(
                        'End Live',
                        style: AlfTypography.textSmBold.copyWith(color: AlfColors.red3),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AlfColors.red3),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AlfTokens.radiusFull),
                        ),
                      ),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(right: AlfTokens.spaceXs),
                    child: OutlinedButton.icon(
                      onPressed: onGoLive,
                      icon: Icon(Icons.videocam_outlined, color: palette.text, size: 18),
                      label: Text(
                        'Go Live',
                        style: AlfTypography.textSmBold.copyWith(color: palette.text),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: palette.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AlfTokens.radiusFull),
                        ),
                      ),
                    ),
                  ),
                OutlinedButton(
                  onPressed: onEditProfile,
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: palette.border),
                    shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(AlfTokens.radiusFull),
                    ),
                  ),
                  child: Text(
                    'Edit Profile',
                    style: AlfTypography.textSmBold
                        .copyWith(color: palette.text),
                  ),
                ),
              ],
              if (!isOwnProfile) ...[
                IconButton(
                  onPressed: onToggleSubscription,
                  icon: Icon(
                    isSubscribed
                        ? Icons.notifications_active
                        : Icons.notifications_none,
                    color: isSubscribed ? AlfColors.brandBlue : palette.text,
                  ),
                  style: IconButton.styleFrom(
                    side: BorderSide(
                      color: isSubscribed ? AlfColors.brandBlue : palette.border,
                    ),
                    shape: const CircleBorder(),
                  ),
                ),
                const SizedBox(width: AlfTokens.spaceXs),
                IconButton(
                  onPressed: onMessage,
                  icon: Icon(Icons.mail_outline, color: palette.text),
                  style: IconButton.styleFrom(
                    side: BorderSide(color: palette.border),
                    shape: const CircleBorder(),
                  ),
                ),
                const SizedBox(width: AlfTokens.spaceSm),
                _FollowButton(
                  isFollowing: isFollowing,
                  palette: palette,
                  onPressed: onToggleFollow,
                ),
              ],
            ],
          ),
          const SizedBox(height: AlfTokens.spaceSm),
          // Display name + verification badge
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  profile.displayName ?? profile.handle,
                  style: AlfTypography.titleLg.copyWith(color: palette.text),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              VerificationBadge(
                verification: profile.verification,
                size: 20,
              ),
              if (isLabeler) ...[
                const SizedBox(width: AlfTokens.spaceXs),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AlfTokens.spaceSm,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AlfColors.brandBlue.withAlpha(30),
                    borderRadius:
                        BorderRadius.circular(AlfTokens.radiusXs),
                  ),
                  child: Text(
                    'Labeler',
                    style: AlfTypography.textXsBold
                        .copyWith(color: AlfColors.brandBlue),
                  ),
                ),
              ],
              if (profile.status != null) ...[
                const SizedBox(width: AlfTokens.spaceXs),
                LiveStatusBadge(status: profile.status),
              ],
            ],
          ),
          // Handle
          Text(
            '@${profile.handle}',
            style: AlfTypography.textMd.copyWith(color: palette.textLight),
          ),
          // Follows you badge
          if (profile.viewer?.hasFollowedBy == true)
            Padding(
              padding: const EdgeInsets.only(top: AlfTokens.spaceXs),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AlfTokens.spaceSm,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: palette.backgroundLight,
                  borderRadius: BorderRadius.circular(AlfTokens.radiusXs),
                ),
                child: Text(
                  'Follows you',
                  style:
                      AlfTypography.textXs.copyWith(color: palette.textLight),
                ),
              ),
            ),
          // Bio
          if (profile.description != null &&
              profile.description!.isNotEmpty) ...[
            const SizedBox(height: AlfTokens.spaceSm),
            Text(
              profile.description!,
              style: AlfTypography.textMd.copyWith(color: palette.text),
            ),
          ],
          // Labeler: view label definitions button
          if (isLabeler && onViewLabelDefinitions != null) ...[
            const SizedBox(height: AlfTokens.spaceSm),
            OutlinedButton.icon(
              onPressed: onViewLabelDefinitions,
              icon: Icon(Icons.label_outline, size: 18, color: AlfColors.brandBlue),
              label: Text(
                'View label definitions',
                style: AlfTypography.textSmBold
                    .copyWith(color: AlfColors.brandBlue),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AlfColors.brandBlue),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
                ),
              ),
            ),
          ],
          // Follower/following counts
          const SizedBox(height: AlfTokens.spaceMd),
          Row(
            children: [
              _countLabel(
                count: profile.followsCount ?? 0,
                label: 'following',
                palette: palette,
              ),
              const SizedBox(width: AlfTokens.spaceLg),
              _countLabel(
                count: followersCount,
                label: 'followers',
                palette: palette,
              ),
              const SizedBox(width: AlfTokens.spaceLg),
              _countLabel(
                count: profile.postsCount ?? 0,
                label: 'posts',
                palette: palette,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _countLabel({
    required int count,
    required String label,
    required AppPalette palette,
  }) {
    return Row(
      children: [
        Text(
          count.toString(),
          style: AlfTypography.textSmBold.copyWith(color: palette.text),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: AlfTypography.textSm.copyWith(color: palette.textLight),
        ),
      ],
    );
  }
}

class _FollowButton extends StatelessWidget {
  const _FollowButton({
    required this.isFollowing,
    required this.palette,
    this.onPressed,
  });

  final bool isFollowing;
  final AppPalette palette;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    if (isFollowing) {
      return OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: palette.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AlfTokens.radiusFull),
          ),
        ),
        child: Text(
          'Following',
          style: AlfTypography.textSmBold.copyWith(color: palette.text),
        ),
      );
    }
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: AlfColors.brandBlue,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AlfTokens.radiusFull),
        ),
      ),
      child: Text(
        'Follow',
        style: AlfTypography.textSmBold.copyWith(color: AlfColors.white),
      ),
    );
  }
}

class _KnownFollowersSection extends StatelessWidget {
  const _KnownFollowersSection({
    required this.followers,
    required this.palette,
    required this.onTapSection,
  });

  final List<ProfileView> followers;
  final AppPalette palette;
  final VoidCallback onTapSection;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AlfTokens.spaceLg,
        vertical: AlfTokens.spaceXs,
      ),
      child: GestureDetector(
        onTap: onTapSection,
        child: Row(
          children: [
            // Stacked avatars (up to 3).
            SizedBox(
              width: 16.0 * followers.take(3).length + 16,
              height: 24,
              child: Stack(
                children: [
                  for (int i = 0;
                      i < followers.take(3).length;
                      i++)
                    Positioned(
                      left: i * 16.0,
                      child: CircleAvatar(
                        radius: 12,
                        backgroundImage: followers[i].avatar != null
                            ? CachedNetworkImageProvider(
                                followers[i].avatar!)
                            : null,
                        child: followers[i].avatar == null
                            ? const Icon(Icons.person, size: 10)
                            : null,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: AlfTokens.spaceXs),
            Expanded(
              child: Text(
                _buildLabel(),
                style: AlfTypography.textXs
                    .copyWith(color: palette.textLight),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _buildLabel() {
    if (followers.isEmpty) return '';
    final names = followers
        .take(2)
        .map((f) => f.displayName ?? f.handle)
        .toList();
    final remaining = followers.length - names.length;
    if (remaining > 0) {
      return 'Followed by ${names.join(', ')} and $remaining more you follow';
    }
    return 'Followed by ${names.join(' and ')}';
  }
}

class _SuggestedFollowsSection extends StatelessWidget {
  const _SuggestedFollowsSection({
    required this.suggestions,
    required this.palette,
    required this.onTapProfile,
  });

  final List<ProfileView> suggestions;
  final AppPalette palette;
  final void Function(String did) onTapProfile;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            left: AlfTokens.spaceLg,
            right: AlfTokens.spaceLg,
            top: AlfTokens.spaceSm,
          ),
          child: Text(
            'Suggested for you',
            style:
                AlfTypography.textSmBold.copyWith(color: palette.textLight),
          ),
        ),
        SizedBox(
          height: 80,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: AlfTokens.spaceLg,
              vertical: AlfTokens.spaceXs,
            ),
            itemCount: suggestions.take(10).length,
            itemBuilder: (context, index) {
              final profile = suggestions[index];
              return GestureDetector(
                onTap: () => onTapProfile(profile.did),
                child: Padding(
                  padding:
                      const EdgeInsets.only(right: AlfTokens.spaceMd),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundImage: profile.avatar != null
                            ? CachedNetworkImageProvider(
                                profile.avatar!)
                            : null,
                        child: profile.avatar == null
                            ? const Icon(Icons.person, size: 20)
                            : null,
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        width: 64,
                        child: Text(
                          profile.displayName ?? profile.handle,
                          style: AlfTypography.textXs
                              .copyWith(color: palette.text),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Divider(color: palette.border, height: 1),
      ],
    );
  }
}
