import 'package:atproto_core/atproto_core.dart' show AtUri;
import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';

/// Provider for managing hidden posts via preferences.
class HiddenPostsNotifier extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() async {
    final bsky = ref.read(blueskyProvider);
    final prefs = await bsky.actor.getPreferences();

    for (final pref in prefs.data.preferences) {
      if (pref.isHiddenPostsPref) {
        return pref.hiddenPostsPref!.items
            .map((uri) => uri.toString())
            .toSet();
      }
    }
    return {};
  }

  bool isHidden(String postUri) {
    return state.value?.contains(postUri) ?? false;
  }

  Future<void> hidePost(String postUri) async {
    final current = state.value ?? {};
    if (current.contains(postUri)) return;

    final updated = {...current, postUri};
    state = AsyncData(updated);

    await _saveToPref(updated);
  }

  Future<void> unhidePost(String postUri) async {
    final current = state.value ?? {};
    if (!current.contains(postUri)) return;

    final updated = {...current}..remove(postUri);
    state = AsyncData(updated);

    await _saveToPref(updated);
  }

  Future<void> _saveToPref(Set<String> uris) async {
    final bsky = ref.read(blueskyProvider);
    final prefs = await bsky.actor.getPreferences();

    final updatedPrefs = <UPreferences>[];
    for (final pref in prefs.data.preferences) {
      if (!pref.isHiddenPostsPref) {
        updatedPrefs.add(pref);
      }
    }

    updatedPrefs.add(UPreferences.hiddenPostsPref(
      data: HiddenPostsPref(
        items: uris.map((u) => AtUri(u)).toList(),
      ),
    ));

    await bsky.actor.putPreferences(preferences: updatedPrefs);
  }
}

final hiddenPostsProvider =
    AsyncNotifierProvider<HiddenPostsNotifier, Set<String>>(
  HiddenPostsNotifier.new,
);
