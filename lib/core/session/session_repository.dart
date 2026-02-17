import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Persists session data to secure storage for auto-resume on launch.
///
/// Supports multiple accounts. Each account is stored by its DID.
/// The active account DID is tracked separately.
class SessionRepository {
  SessionRepository({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  // Legacy key (single account) — used for migration.
  static const _keySessionJson = 'bsky_session';
  // Multi-account keys.
  static const _keyActiveAccountDid = 'active_account_did';
  static const _keyAccountPrefix = 'bsky_account_';
  static const _keyAccountList = 'bsky_account_list';

  /// Load the active session, migrating from legacy single-account if needed.
  Future<Map<String, dynamic>?> loadSession() async {
    // Check for legacy single-account data and migrate.
    final legacy = await _storage.read(key: _keySessionJson);
    if (legacy != null) {
      final data = jsonDecode(legacy) as Map<String, dynamic>;
      final did = data['did'] as String?;
      if (did != null) {
        await saveAccount(did, data);
        await setActiveAccountDid(did);
      }
      await _storage.delete(key: _keySessionJson);
      return data;
    }

    // Multi-account path.
    final activeDid = await getActiveAccountDid();
    if (activeDid == null) return null;
    return loadAccount(activeDid);
  }

  /// Save session data (legacy compatibility — saves to active account).
  Future<void> saveSession(Map<String, dynamic> sessionJson) async {
    final did = sessionJson['did'] as String?;
    if (did != null) {
      await saveAccount(did, sessionJson);
      await setActiveAccountDid(did);
    }
  }

  /// Clear the active session only. Removes the account from the list.
  Future<void> clearSession() async {
    final activeDid = await getActiveAccountDid();
    if (activeDid != null) {
      await removeAccount(activeDid);
    }
    // If there are remaining accounts, switch to the first one.
    final remaining = await listAccountDids();
    if (remaining.isNotEmpty) {
      await setActiveAccountDid(remaining.first);
    } else {
      await _storage.delete(key: _keyActiveAccountDid);
    }
  }

  // --- Multi-account API ---

  /// Get the DID of the currently active account.
  Future<String?> getActiveAccountDid() async {
    return _storage.read(key: _keyActiveAccountDid);
  }

  /// Set the active account by DID.
  Future<void> setActiveAccountDid(String did) async {
    await _storage.write(key: _keyActiveAccountDid, value: did);
  }

  /// Load session data for a specific account by DID.
  Future<Map<String, dynamic>?> loadAccount(String did) async {
    final json = await _storage.read(key: '$_keyAccountPrefix$did');
    if (json == null) return null;
    return jsonDecode(json) as Map<String, dynamic>;
  }

  /// Save session data for a specific account.
  Future<void> saveAccount(String did, Map<String, dynamic> data) async {
    await _storage.write(
      key: '$_keyAccountPrefix$did',
      value: jsonEncode(data),
    );
    // Add to account list.
    final dids = await listAccountDids();
    if (!dids.contains(did)) {
      dids.add(did);
      await _storage.write(
        key: _keyAccountList,
        value: jsonEncode(dids),
      );
    }
  }

  /// Remove an account by DID.
  Future<void> removeAccount(String did) async {
    await _storage.delete(key: '$_keyAccountPrefix$did');
    final dids = await listAccountDids();
    dids.remove(did);
    await _storage.write(key: _keyAccountList, value: jsonEncode(dids));
  }

  /// List all stored account DIDs.
  Future<List<String>> listAccountDids() async {
    final json = await _storage.read(key: _keyAccountList);
    if (json == null) return [];
    return (jsonDecode(json) as List).cast<String>();
  }
}
