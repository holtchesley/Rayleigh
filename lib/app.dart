import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/deep_links/deep_link_handler.dart';
import 'core/navigation/main_shell.dart';
import 'core/share_intent/share_intent_handler.dart';
import 'core/session/session_provider.dart';
import 'core/theme/alf_theme.dart';
import 'features/auth/login_screen.dart';
import 'features/home/home_screen.dart';
import 'features/messages/conversations_screen.dart';
import 'features/notifications/notifications_screen.dart';
import 'features/notifications/providers/unread_count_provider.dart';
import 'features/onboarding/onboarding_provider.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/search/search_screen.dart';

/// Riverpod provider for the current theme mode.
final themeModeProvider =
    NotifierProvider<ThemeModeNotifier, AppThemeMode>(ThemeModeNotifier.new);

class ThemeModeNotifier extends Notifier<AppThemeMode> {
  @override
  AppThemeMode build() => AppThemeMode.light;

  void set(AppThemeMode mode) => state = mode;
}

class RayleighApp extends ConsumerStatefulWidget {
  const RayleighApp({super.key});

  @override
  ConsumerState<RayleighApp> createState() => _RayleighAppState();
}

class _RayleighAppState extends ConsumerState<RayleighApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  late final DeepLinkHandler _deepLinkHandler;
  late final ShareIntentHandler _shareIntentHandler;

  @override
  void initState() {
    super.initState();
    _deepLinkHandler = DeepLinkHandler(navigatorKey: _navigatorKey);
    _deepLinkHandler.init();
    _shareIntentHandler = ShareIntentHandler(navigatorKey: _navigatorKey);
    _shareIntentHandler.init();
  }

  @override
  void dispose() {
    _deepLinkHandler.dispose();
    _shareIntentHandler.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final platformBrightness = MediaQuery.platformBrightnessOf(context);
    final resolved = resolveThemeMode(themeMode, platformBrightness);

    return AppPaletteProvider(
      palette: paletteFor(resolved),
      child: MaterialApp(
        title: 'Rayleigh',
        navigatorKey: _navigatorKey,
        theme: buildTheme(resolved),
        home: const _AuthGate(),
      ),
    );
  }
}

/// Shows the login screen when logged out, main shell when logged in.
class _AuthGate extends ConsumerWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionAsync = ref.watch(sessionProvider);

    return sessionAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => const LoginScreen(),
      data: (session) {
        if (session == null) return const LoginScreen();
        final onboardingDone =
            ref.watch(onboardingCompleteProvider).value ?? false;
        if (!onboardingDone) {
          return OnboardingScreen(
            onComplete: () =>
                ref.read(onboardingCompleteProvider.notifier).markComplete(),
          );
        }
        final myDid = session.did;
        final unreadCount =
            ref.watch(unreadNotificationCountProvider).value ?? 0;
        return MainShell(
          tabs: [
            TabItem(
              label: 'Home',
              icon: Icons.home_outlined,
              activeIcon: Icons.home,
              builder: (_) => const HomeScreen(),
            ),
            TabItem(
              label: 'Search',
              icon: Icons.search_outlined,
              activeIcon: Icons.search,
              builder: (_) => const SearchScreen(),
            ),
            TabItem(
              label: 'Notifications',
              icon: Icons.notifications_outlined,
              activeIcon: Icons.notifications,
              badgeCount: unreadCount,
              builder: (_) => const NotificationsScreen(),
            ),
            TabItem(
              label: 'Messages',
              icon: Icons.mail_outlined,
              activeIcon: Icons.mail,
              builder: (_) => const ConversationsScreen(),
            ),
            TabItem(
              label: 'Profile',
              icon: Icons.person_outlined,
              activeIcon: Icons.person,
              builder: (_) => ProfileScreen(actor: myDid),
            ),
          ],
        );
      },
    );
  }
}
