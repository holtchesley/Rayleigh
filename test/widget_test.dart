import 'package:atproto_core/atproto_core.dart' as core;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:rayleigh/app.dart';
import 'package:rayleigh/core/session/session_provider.dart';

void main() {
  testWidgets('App renders login screen when logged out', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          // Skip the real secure-storage read; start logged out.
          sessionProvider.overrideWith(
            () => _NoOpSessionNotifier(),
          ),
        ],
        child: const RayleighApp(),
      ),
    );
    await tester.pump();

    expect(find.text('Rayleigh'), findsOneWidget);
    expect(find.text('Log in'), findsOneWidget);
  });
}

class _NoOpSessionNotifier extends SessionNotifier {
  @override
  Future<core.Session?> build() async => null;
}
