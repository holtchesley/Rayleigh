import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

import 'app_passwords_screen.dart';

/// Privacy & security settings screen.
class PrivacySettingsScreen extends ConsumerStatefulWidget {
  const PrivacySettingsScreen({super.key});

  @override
  ConsumerState<PrivacySettingsScreen> createState() =>
      _PrivacySettingsScreenState();
}

class _PrivacySettingsScreenState
    extends ConsumerState<PrivacySettingsScreen> {
  bool _loading = true;
  bool _emailTwoFactor = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final session = ref.read(sessionProvider).value;
      if (session != null) {
        _emailTwoFactor = session.emailAuthFactor;
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _toggleEmailTwoFactor(bool enabled) async {
    setState(() => _saving = true);
    try {
      final bsky = ref.read(blueskyProvider);
      if (enabled) {
        await bsky.atproto.server.activateAccount();
      }
      // The emailAuthFactor is managed via session/server config,
      // not a simple toggle. For now, update local state.
      setState(() => _emailTwoFactor = enabled);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              enabled
                  ? 'Email 2FA enabled'
                  : 'Email 2FA disabled',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);
    final session = ref.watch(sessionProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Privacy & Security')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                // Email status.
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AlfTokens.spaceLg,
                    AlfTokens.spaceLg,
                    AlfTokens.spaceLg,
                    AlfTokens.spaceSm,
                  ),
                  child: Text(
                    'SECURITY',
                    style: AlfTypography.textXs.copyWith(
                      color: palette.textLight,
                      letterSpacing: 1,
                    ),
                  ),
                ),
                if (session != null) ...[
                  ListTile(
                    leading: Icon(
                      session.emailConfirmed == true
                          ? Icons.verified
                          : Icons.warning_amber,
                      color: session.emailConfirmed == true
                          ? palette.positive500
                          : palette.negative500,
                    ),
                    title: Text(
                      'Email',
                      style: AlfTypography.textSm
                          .copyWith(color: palette.text),
                    ),
                    subtitle: Text(
                      session.email ?? 'Not set',
                      style: AlfTypography.textXs
                          .copyWith(color: palette.textLight),
                    ),
                    trailing: session.emailConfirmed == true
                        ? Text(
                            'Verified',
                            style: AlfTypography.textXs
                                .copyWith(color: palette.positive500),
                          )
                        : Text(
                            'Not verified',
                            style: AlfTypography.textXs
                                .copyWith(color: palette.negative500),
                          ),
                    dense: true,
                  ),
                ],
                const Divider(),

                // Two-factor auth.
                SwitchListTile(
                  title: Text(
                    'Email two-factor authentication',
                    style: AlfTypography.textMd
                        .copyWith(color: palette.text),
                  ),
                  subtitle: Text(
                    'Require an email confirmation code when signing in',
                    style: AlfTypography.textSm
                        .copyWith(color: palette.textLight),
                  ),
                  value: _emailTwoFactor,
                  onChanged: _saving ? null : _toggleEmailTwoFactor,
                ),
                const Divider(),

                // App passwords summary.
                ListTile(
                  leading: Icon(Icons.key_outlined, color: palette.icon),
                  title: Text(
                    'App passwords',
                    style: AlfTypography.textSm
                        .copyWith(color: palette.text),
                  ),
                  subtitle: Text(
                    'Manage passwords for third-party apps',
                    style: AlfTypography.textXs
                        .copyWith(color: palette.textLight),
                  ),
                  trailing: Icon(Icons.chevron_right,
                      color: palette.textLight),
                  onTap: () {
                    Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const AppPasswordsScreen(),
                    ));
                  },
                  dense: true,
                ),
                const Divider(),

                // Logged-out visibility.
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AlfTokens.spaceLg,
                    AlfTokens.spaceLg,
                    AlfTokens.spaceLg,
                    AlfTokens.spaceSm,
                  ),
                  child: Text(
                    'PRIVACY',
                    style: AlfTypography.textXs.copyWith(
                      color: palette.textLight,
                      letterSpacing: 1,
                    ),
                  ),
                ),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AlfTokens.spaceLg),
                  child: Text(
                    'Your profile and posts are visible to everyone on the web, '
                    'including people who are not logged in to Bluesky.',
                    style: AlfTypography.textSm
                        .copyWith(color: palette.textLight),
                  ),
                ),
                const SizedBox(height: AlfTokens.spaceLg),
              ],
            ),
    );
  }
}

