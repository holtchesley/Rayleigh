import 'package:atproto/atproto.dart' as atp;
import 'package:flutter/material.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

/// Multi-step password recovery: enter email → enter code → set new password.
class PasswordRecoveryScreen extends StatefulWidget {
  const PasswordRecoveryScreen({super.key});

  @override
  State<PasswordRecoveryScreen> createState() =>
      _PasswordRecoveryScreenState();
}

class _PasswordRecoveryScreenState
    extends State<PasswordRecoveryScreen> {
  int _step = 0; // 0 = email, 1 = code + new password, 2 = success
  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  final _newPasswordController = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _newPasswordController.dispose();
    super.dispose();
  }

  Future<void> _requestReset() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(() => _error = 'Please enter your email');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final atproto = atp.ATProto.anonymous();
      await atproto.server.requestPasswordReset(email: email);
      if (mounted) setState(() => _step = 1);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _resetPassword() async {
    final code = _codeController.text.trim();
    final newPassword = _newPasswordController.text;
    if (code.isEmpty) {
      setState(() => _error = 'Please enter the reset code');
      return;
    }
    if (newPassword.length < 8) {
      setState(() => _error = 'Password must be at least 8 characters');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final atproto = atp.ATProto.anonymous();
      await atproto.server.resetPassword(
        token: code,
        password: newPassword,
      );
      if (mounted) setState(() => _step = 2);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reset Password')),
      body: Padding(
        padding: const EdgeInsets.all(AlfTokens.spaceLg),
        child: _step == 0
            ? _buildEmailStep()
            : _step == 1
                ? _buildCodeStep()
                : _buildSuccessStep(),
      ),
    );
  }

  Widget _buildEmailStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Forgot your password?', style: AlfTypography.titleSm),
        const SizedBox(height: AlfTokens.spaceSm),
        Text(
          'Enter your email address and we\'ll send you a reset code.',
          style: AlfTypography.textSm.copyWith(color: Colors.grey.shade600),
        ),
        const SizedBox(height: AlfTokens.spaceLg),
        TextField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'Email',
            border: OutlineInputBorder(),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: AlfTokens.spaceSm),
          Text(_error!,
              style: AlfTypography.textXs.copyWith(color: AlfColors.red3)),
        ],
        const SizedBox(height: AlfTokens.spaceLg),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _loading ? null : _requestReset,
            child: _loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Send Reset Code'),
          ),
        ),
      ],
    );
  }

  Widget _buildCodeStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Enter reset code', style: AlfTypography.titleSm),
        const SizedBox(height: AlfTokens.spaceSm),
        Text(
          'Check your email for a reset code and enter it below with your new password.',
          style: AlfTypography.textSm.copyWith(color: Colors.grey.shade600),
        ),
        const SizedBox(height: AlfTokens.spaceLg),
        TextField(
          controller: _codeController,
          decoration: const InputDecoration(
            labelText: 'Reset code',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: AlfTokens.spaceMd),
        TextField(
          controller: _newPasswordController,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'New password',
            border: OutlineInputBorder(),
            helperText: 'At least 8 characters',
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: AlfTokens.spaceSm),
          Text(_error!,
              style: AlfTypography.textXs.copyWith(color: AlfColors.red3)),
        ],
        const SizedBox(height: AlfTokens.spaceLg),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _loading ? null : _resetPassword,
            child: _loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Reset Password'),
          ),
        ),
      ],
    );
  }

  Widget _buildSuccessStep() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.check_circle, size: 64, color: AlfColors.brandBlue),
        const SizedBox(height: AlfTokens.spaceLg),
        Text('Password Reset', style: AlfTypography.titleSm),
        const SizedBox(height: AlfTokens.spaceSm),
        Text(
          'Your password has been updated. You can now log in with your new password.',
          style: AlfTypography.textSm.copyWith(color: Colors.grey.shade600),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AlfTokens.spaceLg),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Back to Login'),
        ),
      ],
    );
  }
}
