import 'package:bluesky/app_bsky_feed_defs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/session/session_provider.dart';

/// A group of posts shown together in the feed. For replies, this includes
/// parent context posts (up to 3 total: root → parent → main post).
class FeedSlice {
  const FeedSlice({
    required this.posts,
    required this.feedViewPost,
    this.isIncompleteThread = false,
  });

  /// Posts in display order: [root?, parent?, main]. Length 1–3.
  final List<PostView> posts;

  /// The original FeedViewPost (for the main/bottom post).
  final FeedViewPost feedViewPost;

  /// True if there are missing posts between root and parent.
  final bool isIncompleteThread;
}

/// Converts raw API FeedViewPost items into display slices with reply context.
List<FeedSlice> buildFeedSlices(List<FeedViewPost> feed) {
  return feed.map(_buildSlice).toList();
}

FeedSlice _buildSlice(FeedViewPost fvp) {
  final reply = fvp.reply;
  final mainPost = fvp.post;

  // No reply context, or post is a repost/pin — just the main post.
  if (reply == null || fvp.reason != null) {
    return FeedSlice(posts: [mainPost], feedViewPost: fvp);
  }

  final parent = reply.parent;
  final root = reply.root;

  // Parent must be a viewable PostView to show context.
  if (!parent.isPostView) {
    return FeedSlice(posts: [mainPost], feedViewPost: fvp);
  }

  final parentPost = parent.postView!;
  final posts = <PostView>[];
  var incomplete = false;

  // Add root if it's a different post from the parent.
  if (root.isPostView && root.postView!.uri != parentPost.uri) {
    posts.add(root.postView!);

    // Check if there's a gap between root and parent.
    final parentRecord = parentPost.record;
    final parentReplyUri =
        (parentRecord['reply'] as Map<String, dynamic>?)?['parent']
            ?['uri'] as String?;
    if (parentReplyUri != null &&
        parentReplyUri != root.postView!.uri.toString()) {
      incomplete = true;
    }
  }

  posts.add(parentPost);
  posts.add(mainPost);

  return FeedSlice(
    posts: posts,
    feedViewPost: fvp,
    isIncompleteThread: incomplete,
  );
}

/// State for the home timeline feed.
class TimelineState {
  const TimelineState({
    this.slices = const [],
    this.rawPosts = const [],
    this.cursor,
    this.isLoadingMore = false,
    this.centerIndex = 0,
  });

  final List<FeedSlice> slices;
  final List<FeedViewPost> rawPosts;
  final String? cursor;
  final bool isLoadingMore;

  /// Index into [slices] where the "center" begins. Slices before this
  /// index were prepended by [refreshAndPrepend] and live at negative
  /// scroll offsets in a [CustomScrollView] with a center key.
  final int centerIndex;

  bool get canLoadMore => cursor != null;
}

final timelineProvider =
    AsyncNotifierProvider<TimelineNotifier, TimelineState>(
        TimelineNotifier.new);

class TimelineNotifier extends AsyncNotifier<TimelineState> {
  @override
  Future<TimelineState> build() async {
    final bsky = ref.read(blueskyProvider);
    final response = await bsky.feed.getTimeline(limit: 30);
    final feed = response.data.feed;
    return TimelineState(
      slices: buildFeedSlices(feed),
      rawPosts: feed,
      cursor: response.data.cursor,
    );
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final bsky = ref.read(blueskyProvider);
      final response = await bsky.feed.getTimeline(limit: 30);
      final feed = response.data.feed;
      return TimelineState(
        slices: buildFeedSlices(feed),
        rawPosts: feed,
        cursor: response.data.cursor,
      );
    });
  }

  /// Fetches new posts and prepends them to the existing list (deduplicated).
  /// Returns the number of new slices prepended, so the caller can adjust
  /// scroll position.
  Future<int> refreshAndPrepend() async {
    final current = state.value;
    if (current == null) {
      await refresh();
      return 0;
    }

    final bsky = ref.read(blueskyProvider);
    final response = await bsky.feed.getTimeline(limit: 30);
    final freshFeed = response.data.feed;

    // Deduplicate: only keep posts not already in the list.
    final existingUris =
        current.rawPosts.map((p) => p.post.uri.toString()).toSet();
    final newPosts = freshFeed
        .where((p) => !existingUris.contains(p.post.uri.toString()))
        .toList();

    if (newPosts.isEmpty) return 0;

    final allPosts = [...newPosts, ...current.rawPosts];
    final newSlices = buildFeedSlices(newPosts);

    state = AsyncData(TimelineState(
      slices: [...newSlices, ...current.slices],
      rawPosts: allPosts,
      cursor: current.cursor,
      centerIndex: current.centerIndex + newSlices.length,
    ));

    return newSlices.length;
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.canLoadMore || current.isLoadingMore) return;

    state = AsyncData(TimelineState(
      slices: current.slices,
      rawPosts: current.rawPosts,
      cursor: current.cursor,
      isLoadingMore: true,
      centerIndex: current.centerIndex,
    ));

    try {
      final bsky = ref.read(blueskyProvider);
      final response = await bsky.feed.getTimeline(
        limit: 30,
        cursor: current.cursor,
      );
      final newFeed = response.data.feed;
      state = AsyncData(TimelineState(
        slices: [...current.slices, ...buildFeedSlices(newFeed)],
        rawPosts: [...current.rawPosts, ...newFeed],
        cursor: response.data.cursor,
        centerIndex: current.centerIndex,
      ));
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }
}
