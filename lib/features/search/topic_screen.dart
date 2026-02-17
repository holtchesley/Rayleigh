import 'package:bluesky/app_bsky_feed_defs.dart';
import 'package:bluesky/app_bsky_feed_searchposts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:rayleigh/shared/widgets/post_feed_item.dart';

import '../post_thread/post_thread_screen.dart';
import '../profile/profile_screen.dart';

/// Screen for viewing posts about a trending topic.
class TopicScreen extends ConsumerStatefulWidget {
  const TopicScreen({
    super.key,
    required this.topic,
    this.displayName,
  });

  final String topic;
  final String? displayName;

  @override
  ConsumerState<TopicScreen> createState() => _TopicScreenState();
}

class _TopicScreenState extends ConsumerState<TopicScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _topTab = _TopicTabState();
  final _latestTab = _TopicTabState();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadTab(_topTab, KnownFeedSearchPostsSort.top);
    _loadTab(_latestTab, KnownFeedSearchPostsSort.latest);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _topTab.scrollController.dispose();
    _latestTab.scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadTab(
    _TopicTabState tab,
    KnownFeedSearchPostsSort sort,
  ) async {
    tab.loading = true;
    if (mounted) setState(() {});

    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.feed.searchPosts(
        q: widget.topic,
        sort: FeedSearchPostsSort.knownValue(data: sort),
        limit: 25,
      );
      if (mounted) {
        setState(() {
          tab.posts = resp.data.posts;
          tab.cursor = resp.data.cursor;
          tab.loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => tab.loading = false);
    }
  }

  Future<void> _loadMore(
    _TopicTabState tab,
    KnownFeedSearchPostsSort sort,
  ) async {
    if (tab.loadingMore || tab.cursor == null) return;
    tab.loadingMore = true;
    if (mounted) setState(() {});

    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.feed.searchPosts(
        q: widget.topic,
        sort: FeedSearchPostsSort.knownValue(data: sort),
        limit: 25,
        cursor: tab.cursor,
      );
      if (mounted) {
        setState(() {
          tab.posts = [...tab.posts, ...resp.data.posts];
          tab.cursor = resp.data.cursor;
          tab.loadingMore = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => tab.loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.displayName ?? widget.topic),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Top'),
            Tab(text: 'Latest'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildTabBody(_topTab, KnownFeedSearchPostsSort.top),
          _buildTabBody(_latestTab, KnownFeedSearchPostsSort.latest),
        ],
      ),
    );
  }

  Widget _buildTabBody(
    _TopicTabState tab,
    KnownFeedSearchPostsSort sort,
  ) {
    final palette = AppPaletteProvider.of(context);

    if (tab.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (tab.posts.isEmpty) {
      return Center(
        child: Text(
          'No posts found',
          style: AlfTypography.textMd.copyWith(color: palette.textLight),
        ),
      );
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.pixels >=
            notification.metrics.maxScrollExtent - 200) {
          _loadMore(tab, sort);
        }
        return false;
      },
      child: RefreshIndicator(
        onRefresh: () => _loadTab(tab, sort),
        child: ListView.builder(
          controller: tab.scrollController,
          itemCount: tab.posts.length + (tab.loadingMore ? 1 : 0),
          itemBuilder: (context, index) {
            if (index == tab.posts.length) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final post = tab.posts[index];
            return PostFeedItem(
              feedViewPost: FeedViewPost(post: post),
              onTapPost: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => PostThreadScreen(uri: post.uri),
              )),
              onTapAuthor: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => ProfileScreen(actor: post.author.did),
              )),
            );
          },
        ),
      ),
    );
  }
}

class _TopicTabState {
  List<PostView> posts = [];
  String? cursor;
  bool loading = false;
  bool loadingMore = false;
  final scrollController = ScrollController();
}
