import 'package:atproto/atproto.dart' as atp;
import 'package:atproto_core/atproto_core.dart' as core;
import 'package:bluesky/bluesky.dart';
import 'package:bluesky/bluesky_chat.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'session_repository.dart';

final sessionRepositoryProvider = Provider<SessionRepository>((ref) {
  return SessionRepository();
});

/// Holds the current session state. null means logged out.
final sessionProvider =
    AsyncNotifierProvider<SessionNotifier, core.Session?>(SessionNotifier.new);

class SessionNotifier extends AsyncNotifier<core.Session?> {
  @override
  Future<core.Session?> build() async {
    final repo = ref.read(sessionRepositoryProvider);
    final saved = await repo.loadSession();
    if (saved == null) return null;

    try {
      final session = core.Session.fromJson(saved);
      // Refresh the session to get a valid access token.
      final refreshed = await atp.refreshSession(
        refreshJwt: session.refreshJwt,
      );
      await repo.saveSession(refreshed.data.toJson());
      return refreshed.data;
    } catch (_) {
      // If refresh fails, clear stored session and require fresh login.
      await repo.clearSession();
      return null;
    }
  }

  Future<void> login({
    required String identifier,
    required String password,
  }) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final response = await atp.createSession(
        identifier: identifier,
        password: password,
      );
      final repo = ref.read(sessionRepositoryProvider);
      await repo.saveSession(response.data.toJson());
      return response.data;
    });
  }

  /// Log out the active account. If other accounts exist, switch to the first.
  Future<void> logout() async {
    final repo = ref.read(sessionRepositoryProvider);
    await repo.clearSession();

    // Check if there's another account to switch to.
    final remaining = await repo.listAccountDids();
    if (remaining.isNotEmpty) {
      // Switch to the next account.
      await switchAccount(remaining.first);
    } else {
      state = const AsyncData(null);
    }
  }

  /// Switch to a different stored account by DID.
  Future<void> switchAccount(String did) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(sessionRepositoryProvider);
      final saved = await repo.loadAccount(did);
      if (saved == null) return null;

      final session = core.Session.fromJson(saved);
      try {
        final refreshed = await atp.refreshSession(
          refreshJwt: session.refreshJwt,
        );
        await repo.saveAccount(did, refreshed.data.toJson());
        await repo.setActiveAccountDid(did);
        return refreshed.data;
      } catch (_) {
        // If refresh fails, remove the stale account.
        await repo.removeAccount(did);
        return null;
      }
    });
  }
}

/// Provides a list of stored account DIDs for the account switcher.
final storedAccountsProvider = FutureProvider<List<String>>((ref) async {
  // Re-evaluate when the session changes.
  ref.watch(sessionProvider);
  final repo = ref.read(sessionRepositoryProvider);
  return repo.listAccountDids();
});

/// Provides a [Bluesky] client derived from the current session.
/// Only available when logged in.
final blueskyProvider = Provider<Bluesky>((ref) {
  final session = ref.watch(sessionProvider).value;
  if (session == null) {
    throw StateError('blueskyProvider accessed without an active session');
  }
  return Bluesky.fromSession(session);
});

/// Provides a [BlueskyChat] client derived from the current session.
/// Only available when logged in.
final blueskyChatProvider = Provider<BlueskyChat>((ref) {
  final session = ref.watch(sessionProvider).value;
  if (session == null) {
    throw StateError('blueskyChatProvider accessed without an active session');
  }
  return BlueskyChat.fromSession(session);
});
