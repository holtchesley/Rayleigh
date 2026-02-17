import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/session/session_provider.dart';
import '../../core/theme/alf_tokens.dart';
import '../../core/theme/alf_typography.dart';
import 'password_recovery_screen.dart';
import 'signup_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.isAddingAccount = false});

  /// When true, shows a back button and pops after login instead of
  /// relying on the auth gate to navigate.
  final bool isAddingAccount;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  String? _error;

  Future<void> _login() async {
    setState(() => _error = null);

    await ref.read(sessionProvider.notifier).login(
          identifier: _identifierController.text.trim(),
          password: _passwordController.text,
        );

    final session = ref.read(sessionProvider);
    if (session.hasError && mounted) {
      setState(() => _error = session.error.toString());
    } else if (widget.isAddingAccount && mounted) {
      // Pop back to wherever we came from (account switcher).
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = ref.watch(sessionProvider).isLoading;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isAddingAccount ? 'Add Account' : 'Rayleigh',
          style: AlfTypography.titleLg,
        ),
        automaticallyImplyLeading: widget.isAddingAccount,
      ),
      body: Padding(
        padding: const EdgeInsets.all(AlfTokens.space2xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextField(
              controller: _identifierController,
              decoration: const InputDecoration(
                labelText: 'Handle or email',
              ),
              autocorrect: false,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: AlfTokens.spaceLg),
            TextField(
              controller: _passwordController,
              decoration: const InputDecoration(
                labelText: 'App password',
              ),
              obscureText: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _login(),
            ),
            const SizedBox(height: AlfTokens.space2xl),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: AlfTokens.spaceLg),
                child: Text(
                  _error!,
                  style: AlfTypography.textSm.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: isLoading ? null : _login,
                child: isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text('Log in', style: AlfTypography.button),
              ),
            ),
            const SizedBox(height: AlfTokens.spaceMd),
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PasswordRecoveryScreen(),
                ),
              ),
              child: const Text('Forgot password?'),
            ),
            if (!widget.isAddingAccount) ...[
              const SizedBox(height: AlfTokens.spaceSm),
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const SignupScreen(),
                  ),
                ),
                child: const Text('Create a new account'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
