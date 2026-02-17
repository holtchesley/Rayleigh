import 'dart:convert';

import 'package:atproto_core/atproto_core.dart' show AtUri;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:rayleigh/core/session/session_provider.dart';

const _storageKey = 'muted_thread_roots';

/// Provider for managing muted threads.
/// Muting is done via graph API; we also track locally for UI state.
class MutedThreadsNotifier extends Notifier<Set<String>> {
  static const _storage = FlutterSecureStorage();

  @override
  Set<String> build() {
    _load();
    return {};
  }

  Future<void> _load() async {
    final json = await _storage.read(key: _storageKey);
    if (json != null) {
      final list = (jsonDecode(json) as List).cast<String>();
      state = list.toSet();
    }
  }

  bool isMuted(String rootUri) => state.contains(rootUri);

  Future<void> muteThread(String rootUri) async {
    final bsky = ref.read(blueskyProvider);
    await bsky.graph.muteThread(root: AtUri(rootUri));

    state = {...state, rootUri};
    await _storage.write(
      key: _storageKey,
      value: jsonEncode(state.toList()),
    );
  }

  Future<void> unmuteThread(String rootUri) async {
    final bsky = ref.read(blueskyProvider);
    await bsky.graph.unmuteThread(root: AtUri(rootUri));

    final updated = {...state}..remove(rootUri);
    state = updated;
    await _storage.write(
      key: _storageKey,
      value: jsonEncode(state.toList()),
    );
  }
}

final mutedThreadsProvider =
    NotifierProvider<MutedThreadsNotifier, Set<String>>(
  MutedThreadsNotifier.new,
);
