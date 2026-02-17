import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:rayleigh/features/auth/login_screen.dart';

/// Displays all stored accounts and allows switching between them
/// or adding a new account.
class AccountSwitcherScreen extends ConsumerWidget {
  const AccountSwitcherScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPaletteProvider.of(context);
    final currentSession = ref.watch(sessionProvider).value;
    final accountsAsync = ref.watch(storedAccountsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Accounts')),
      body: accountsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (dids) {
          return ListView(
            children: [
              // List stored accounts.
              for (final did in dids)
                _AccountTile(
                  did: did,
                  isActive: currentSession?.did == did,
                  palette: palette,
                  onTap: currentSession?.did == did
                      ? null
                      : () async {
                          await ref
                              .read(sessionProvider.notifier)
                              .switchAccount(did);
                          if (context.mounted) {
                            // Pop back to root after switching.
                            Navigator.of(context)
                                .popUntil((route) => route.isFirst);
                          }
                        },
                ),

              const Divider(),

              // Add account button.
              ListTile(
                leading: Icon(Icons.add, color: AlfColors.brandBlue),
                title: Text(
                  'Add account',
                  style: AlfTypography.textSm
                      .copyWith(color: AlfColors.brandBlue),
                ),
                onTap: () {
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const LoginScreen(isAddingAccount: true),
                  ));
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AccountTile extends StatelessWidget {
  const _AccountTile({
    required this.did,
    required this.isActive,
    required this.palette,
    this.onTap,
  });

  final String did;
  final bool isActive;
  final AppPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: CircleAvatar(
        radius: 20,
        backgroundColor: isActive ? AlfColors.brandBlue : palette.backgroundLight,
        child: Icon(
          Icons.person,
          color: isActive ? Colors.white : palette.icon,
          size: 20,
        ),
      ),
      title: Text(
        did,
        style: AlfTypography.textSm.copyWith(
          color: palette.text,
          fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: isActive
          ? Icon(Icons.check_circle, color: AlfColors.brandBlue, size: 20)
          : null,
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AlfTokens.spaceLg,
        vertical: AlfTokens.spaceXs,
      ),
    );
  }
}
