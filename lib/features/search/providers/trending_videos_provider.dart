import 'package:bluesky/app_bsky_feed_defs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';

/// Fetches trending video posts by discovering video feed generators and
/// loading their content.
class TrendingVideosNotifier extends AsyncNotifier<List<FeedViewPost>> {
  @override
  Future<List<FeedViewPost>> build() async {
    final bsky = ref.read(blueskyProvider);

    // Discover video feed generators.
    final genResp = await bsky.unspecced.getPopularFeedGenerators(
      query: 'video',
      limit: 5,
    );

    final generators = genResp.data.feeds;
    if (generators.isEmpty) return [];

    // Use the first video feed generator.
    final feedUri = generators.first.uri;
    final feedResp = await bsky.feed.getFeed(feed: feedUri, limit: 20);

    // Filter to posts that actually have video embeds.
    return feedResp.data.feed.where((fvp) {
      final embed = fvp.post.embed;
      if (embed == null) return false;
      return embed.isEmbedVideoView;
    }).toList();
  }
}

final trendingVideosProvider =
    AsyncNotifierProvider<TrendingVideosNotifier, List<FeedViewPost>>(
  TrendingVideosNotifier.new,
);
