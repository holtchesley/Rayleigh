import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/app.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

import '../bookmarks/bookmarks_screen.dart';
import 'about_screen.dart';
import 'find_contacts_screen.dart';
import 'preferences/app_icon_screen.dart';
import 'account/account_settings_screen.dart';
import 'account/account_switcher_screen.dart';
import 'account/app_passwords_screen.dart';
import 'account/privacy_settings_screen.dart';
import 'moderation/moderation_screen.dart';
import 'preferences/accessibility_screen.dart';
import 'preferences/autoplay_screen.dart';
import 'preferences/content_languages_screen.dart';
import 'preferences/export_data_screen.dart';
import 'preferences/external_media_screen.dart';
import 'preferences/activity_privacy_screen.dart';
import 'preferences/birthday_screen.dart';
import 'preferences/feed_preferences_screen.dart';
import 'preferences/notification_preferences_screen.dart';
import 'preferences/interests_screen.dart';
import 'preferences/app_language_screen.dart';
import 'preferences/font_family_screen.dart';
import 'preferences/font_size_screen.dart';
import 'preferences/saved_feeds_screen.dart';
import 'preferences/thread_preferences_screen.dart';
import 'preferences/verification_preferences_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPaletteProvider.of(context);
    final session = ref.watch(sessionProvider).value;
    final currentTheme = ref.watch(themeModeProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          // Account section
          _SectionHeader(title: 'Account', palette: palette),
          if (session != null) ...[
            _InfoTile(
              icon: Icons.person_outline,
              label: 'Handle',
              value: '@${session.handle}',
              palette: palette,
            ),
            _InfoTile(
              icon: Icons.badge_outlined,
              label: 'DID',
              value: session.did,
              palette: palette,
            ),
          ],
          _NavTile(
            icon: Icons.manage_accounts_outlined,
            label: 'Account settings',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const AccountSettingsScreen(),
            )),
          ),
          _NavTile(
            icon: Icons.lock_outline,
            label: 'Privacy & security',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const PrivacySettingsScreen(),
            )),
          ),
          _NavTile(
            icon: Icons.switch_account_outlined,
            label: 'Switch account',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const AccountSwitcherScreen(),
            )),
          ),
          const Divider(),

          // Bookmarks
          _NavTile(
            icon: Icons.bookmark_outline,
            label: 'Bookmarks',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const BookmarksScreen(),
            )),
          ),
          _NavTile(
            icon: Icons.key_outlined,
            label: 'App passwords',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const AppPasswordsScreen(),
            )),
          ),
          const Divider(),

          // Appearance section
          _SectionHeader(title: 'Appearance', palette: palette),
          _ThemeTile(
            label: 'System',
            mode: AppThemeMode.system,
            currentMode: currentTheme,
            palette: palette,
            onTap: () => ref.read(themeModeProvider.notifier).set(AppThemeMode.system),
          ),
          _ThemeTile(
            label: 'Light',
            mode: AppThemeMode.light,
            currentMode: currentTheme,
            palette: palette,
            onTap: () => ref.read(themeModeProvider.notifier).set(AppThemeMode.light),
          ),
          _ThemeTile(
            label: 'Dark',
            mode: AppThemeMode.dark,
            currentMode: currentTheme,
            palette: palette,
            onTap: () => ref.read(themeModeProvider.notifier).set(AppThemeMode.dark),
          ),
          _ThemeTile(
            label: 'Dim',
            mode: AppThemeMode.dim,
            currentMode: currentTheme,
            palette: palette,
            onTap: () => ref.read(themeModeProvider.notifier).set(AppThemeMode.dim),
          ),
          _NavTile(
            icon: Icons.app_shortcut,
            label: 'App icon',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const AppIconScreen(),
            )),
          ),
          _NavTile(
            icon: Icons.accessibility_new,
            label: 'Accessibility',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const AccessibilityScreen(),
            )),
          ),
          _NavTile(
            icon: Icons.text_fields,
            label: 'Font size',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const FontSizeScreen(),
            )),
          ),
          _NavTile(
            icon: Icons.font_download_outlined,
            label: 'Font family',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const FontFamilyScreen(),
            )),
          ),
          _NavTile(
            icon: Icons.language,
            label: 'App language',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const AppLanguageScreen(),
            )),
          ),
          const Divider(),

          // Notifications
          _NavTile(
            icon: Icons.notifications_outlined,
            label: 'Notification preferences',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const NotificationPreferencesScreen(),
            )),
          ),
          const Divider(),

          // Content & Media section
          _SectionHeader(title: 'Content & Media', palette: palette),
          _NavTile(
            icon: Icons.tune,
            label: 'Following feed',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const FeedPreferencesScreen(),
            )),
          ),
          _NavTile(
            icon: Icons.forum_outlined,
            label: 'Thread preferences',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const ThreadPreferencesScreen(),
            )),
          ),
          _NavTile(
            icon: Icons.rss_feed,
            label: 'Saved feeds',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const SavedFeedsScreen(),
            )),
          ),
          _NavTile(
            icon: Icons.translate,
            label: 'Content languages',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const ContentLanguagesScreen(),
            )),
          ),
          _NavTile(
            icon: Icons.play_circle_outline,
            label: 'Autoplay',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const AutoplayScreen(),
            )),
          ),
          _NavTile(
            icon: Icons.extension_outlined,
            label: 'External media',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const ExternalMediaScreen(),
            )),
          ),
          _NavTile(
            icon: Icons.verified_outlined,
            label: 'Verification',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const VerificationPreferencesScreen(),
            )),
          ),
          _NavTile(
            icon: Icons.interests_outlined,
            label: 'Interests',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const InterestsScreen(),
            )),
          ),
          _NavTile(
            icon: Icons.notifications_active_outlined,
            label: 'Activity privacy',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const ActivityPrivacyScreen(),
            )),
          ),
          _NavTile(
            icon: Icons.cake_outlined,
            label: 'Birthday',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const BirthdayScreen(),
            )),
          ),
          const Divider(),

          // Moderation section
          _SectionHeader(title: 'Moderation', palette: palette),
          _NavTile(
            icon: Icons.shield_outlined,
            label: 'Moderation',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const ModerationScreen(),
            )),
          ),
          const Divider(),

          // Discovery
          _NavTile(
            icon: Icons.contacts_outlined,
            label: 'Find contacts',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const FindContactsScreen(),
            )),
          ),
          const Divider(),

          // Data & About
          _NavTile(
            icon: Icons.download_outlined,
            label: 'Export my data',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const ExportDataScreen(),
            )),
          ),
          _NavTile(
            icon: Icons.info_outline,
            label: 'About',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const AboutScreen(),
            )),
          ),
          const Divider(),

          // Logout
          Padding(
            padding: const EdgeInsets.all(AlfTokens.spaceLg),
            child: OutlinedButton.icon(
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Sign out'),
                    content: const Text('Are you sure you want to sign out?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Sign out'),
                      ),
                    ],
                  ),
                );
                if (confirmed == true) {
                  ref.read(sessionProvider.notifier).logout();
                }
              },
              icon: const Icon(Icons.logout, color: AlfColors.red3),
              label: Text(
                'Sign out',
                style: AlfTypography.textSmBold.copyWith(color: AlfColors.red3),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AlfColors.red3),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.palette});
  final String title;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AlfTokens.spaceLg,
        AlfTokens.spaceLg,
        AlfTokens.spaceLg,
        AlfTokens.spaceSm,
      ),
      child: Text(
        title,
        style: AlfTypography.textXs.copyWith(
          color: palette.textLight,
          letterSpacing: 1,
        ),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.palette,
  });

  final IconData icon;
  final String label;
  final String value;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: palette.icon),
      title: Text(label, style: AlfTypography.textSm.copyWith(color: palette.text)),
      subtitle: Text(
        value,
        style: AlfTypography.textXs.copyWith(color: palette.textLight),
        overflow: TextOverflow.ellipsis,
      ),
      dense: true,
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.label,
    required this.palette,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final AppPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: palette.icon),
      title: Text(label, style: AlfTypography.textSm.copyWith(color: palette.text)),
      trailing: Icon(Icons.chevron_right, color: palette.textLight),
      onTap: onTap,
      dense: true,
    );
  }
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    required this.label,
    required this.mode,
    required this.currentMode,
    required this.palette,
    this.onTap,
  });

  final String label;
  final AppThemeMode mode;
  final AppThemeMode currentMode;
  final AppPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isSelected = mode == currentMode;
    return ListTile(
      leading: Icon(
        isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
        color: isSelected ? AlfColors.brandBlue : palette.icon,
      ),
      title: Text(
        label,
        style: AlfTypography.textSm.copyWith(
          color: isSelected ? AlfColors.brandBlue : palette.text,
        ),
      ),
      onTap: onTap,
      dense: true,
    );
  }
}
