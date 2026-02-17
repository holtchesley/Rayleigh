import 'package:bluesky/app_bsky_unspecced_defs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';

class TrendingTopicsNotifier extends AsyncNotifier<List<TrendingTopic>> {
  @override
  Future<List<TrendingTopic>> build() async {
    final bsky = ref.read(blueskyProvider);
    final resp = await bsky.unspecced.getTrendingTopics(limit: 15);
    return resp.data.topics;
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.unspecced.getTrendingTopics(limit: 15);
      return resp.data.topics;
    });
  }
}

final trendingTopicsProvider =
    AsyncNotifierProvider<TrendingTopicsNotifier, List<TrendingTopic>>(
  TrendingTopicsNotifier.new,
);
