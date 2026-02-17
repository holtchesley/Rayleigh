import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

class AccountSettingsScreen extends ConsumerStatefulWidget {
  const AccountSettingsScreen({super.key});

  @override
  ConsumerState<AccountSettingsScreen> createState() =>
      _AccountSettingsScreenState();
}

class _AccountSettingsScreenState
    extends ConsumerState<AccountSettingsScreen> {
  bool _actionInProgress = false;

  Future<void> _changeHandle() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change Handle'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'new-handle.bsky.social',
            prefixText: '@',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (result == null || result.isEmpty) return;

    setState(() => _actionInProgress = true);
    try {
      final bsky = ref.read(blueskyProvider);
      await bsky.atproto.identity.updateHandle(handle: result);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Handle updated successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update handle: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _actionInProgress = false);
    }
  }

  Future<void> _requestPasswordReset() async {
    final session = ref.read(sessionProvider).value;
    if (session == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Password'),
        content: const Text(
          'We will send a password reset email to your account email address. Continue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Send Email'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _actionInProgress = true);
    try {
      final bsky = ref.read(blueskyProvider);
      await bsky.atproto.server.requestPasswordReset(
        email: session.email ?? '',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Password reset email sent. Check your inbox.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send reset email: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _actionInProgress = false);
    }
  }

  Future<void> _requestAccountDeletion() async {
    final session = ref.read(sessionProvider).value;
    if (session == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Account'),
        content: const Text(
          'This will permanently delete your account. '
          'A confirmation email will be sent to verify this action. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Delete Account',
              style: TextStyle(color: AlfColors.red3),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _actionInProgress = true);
    try {
      final bsky = ref.read(blueskyProvider);
      await bsky.atproto.server.requestAccountDelete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Account deletion email sent. Follow the instructions to complete.',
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
      if (mounted) setState(() => _actionInProgress = false);
    }
  }

  Future<void> _deactivateAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Deactivate Account'),
        content: const Text(
          'Your account will be deactivated. Your data will be preserved, '
          'but your profile and posts will not be visible. '
          'You can reactivate at any time by logging in.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Deactivate',
              style: TextStyle(color: AlfColors.red3),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _actionInProgress = true);
    try {
      final bsky = ref.read(blueskyProvider);
      await bsky.atproto.server.deactivateAccount();
      if (mounted) {
        ref.read(sessionProvider.notifier).logout();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e')),
        );
        setState(() => _actionInProgress = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);
    final session = ref.watch(sessionProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: _actionInProgress
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                // Account info
                _SectionHeader(title: 'ACCOUNT INFO', palette: palette),
                if (session != null) ...[
                  _InfoTile(
                    label: 'Email',
                    value: session.email ?? 'Not set',
                    palette: palette,
                  ),
                  _InfoTile(
                    label: 'Handle',
                    value: '@${session.handle}',
                    palette: palette,
                  ),
                  _InfoTile(
                    label: 'DID',
                    value: session.did,
                    palette: palette,
                  ),
                ],
                const Divider(),

                // Actions
                _SectionHeader(title: 'ACCOUNT ACTIONS', palette: palette),
                _ActionTile(
                  icon: Icons.alternate_email,
                  label: 'Change handle',
                  palette: palette,
                  onTap: _changeHandle,
                ),
                _ActionTile(
                  icon: Icons.lock_outline,
                  label: 'Reset password',
                  subtitle: 'Send a password reset email',
                  palette: palette,
                  onTap: _requestPasswordReset,
                ),
                const Divider(),

                // Danger zone
                _SectionHeader(title: 'DANGER ZONE', palette: palette),
                _ActionTile(
                  icon: Icons.pause_circle_outline,
                  label: 'Deactivate account',
                  subtitle: 'Temporarily hide your profile and posts',
                  palette: palette,
                  isDestructive: true,
                  onTap: _deactivateAccount,
                ),
                _ActionTile(
                  icon: Icons.delete_forever,
                  label: 'Delete account',
                  subtitle: 'Permanently remove your account',
                  palette: palette,
                  isDestructive: true,
                  onTap: _requestAccountDeletion,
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
        AlfTokens.spaceLg, AlfTokens.spaceLg,
        AlfTokens.spaceLg, AlfTokens.spaceSm,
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
    required this.label,
    required this.value,
    required this.palette,
  });

  final String label;
  final String value;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(label,
          style: AlfTypography.textSm.copyWith(color: palette.text)),
      subtitle: Text(
        value,
        style: AlfTypography.textXs.copyWith(color: palette.textLight),
        overflow: TextOverflow.ellipsis,
      ),
      dense: true,
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    this.subtitle,
    required this.palette,
    this.isDestructive = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final AppPalette palette;
  final bool isDestructive;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = isDestructive ? AlfColors.red3 : palette.text;
    final iconColor = isDestructive ? AlfColors.red3 : palette.icon;
    return ListTile(
      leading: Icon(icon, color: iconColor),
      title: Text(label, style: AlfTypography.textSm.copyWith(color: color)),
      subtitle: subtitle != null
          ? Text(subtitle!,
              style: AlfTypography.textXs.copyWith(color: palette.textLight))
          : null,
      trailing: Icon(Icons.chevron_right, color: palette.textLight),
      onTap: onTap,
      dense: true,
    );
  }
}
