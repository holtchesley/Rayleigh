import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const _keyOnboardingComplete = 'onboarding_complete';

/// Tracks whether the user has completed onboarding.
/// The flag is per-device (not per-account) for simplicity.
final onboardingCompleteProvider =
    AsyncNotifierProvider<OnboardingNotifier, bool>(OnboardingNotifier.new);

class OnboardingNotifier extends AsyncNotifier<bool> {
  final _storage = const FlutterSecureStorage();

  @override
  Future<bool> build() async {
    final value = await _storage.read(key: _keyOnboardingComplete);
    return value == 'true';
  }

  Future<void> markComplete() async {
    await _storage.write(key: _keyOnboardingComplete, value: 'true');
    state = const AsyncData(true);
  }

  Future<void> reset() async {
    await _storage.delete(key: _keyOnboardingComplete);
    state = const AsyncData(false);
  }
}
