import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';

class SuggestedAccountsNotifier extends AsyncNotifier<List<ProfileView>> {
  @override
  Future<List<ProfileView>> build() async {
    final bsky = ref.read(blueskyProvider);
    final resp = await bsky.actor.getSuggestions(limit: 10);
    return resp.data.actors;
  }
}

final suggestedAccountsProvider =
    AsyncNotifierProvider<SuggestedAccountsNotifier, List<ProfileView>>(
  SuggestedAccountsNotifier.new,
);
