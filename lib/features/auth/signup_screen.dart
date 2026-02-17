import 'package:atproto/atproto.dart' as atp;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

/// Multi-step signup flow: email + password → handle selection → done.
class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _pageController = PageController();
  int _currentStep = 0;

  // Step 1: email + password.
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  // Step 2: handle.
  final _handleController = TextEditingController();

  // Step 3: optional invite code.
  final _inviteCodeController = TextEditingController();

  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _pageController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _handleController.dispose();
    _inviteCodeController.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (_currentStep == 0) {
      // Validate email and password.
      if (_emailController.text.trim().isEmpty) {
        setState(() => _error = 'Email is required');
        return;
      }
      if (_passwordController.text.length < 8) {
        setState(() => _error = 'Password must be at least 8 characters');
        return;
      }
      if (_passwordController.text != _confirmPasswordController.text) {
        setState(() => _error = 'Passwords do not match');
        return;
      }
    } else if (_currentStep == 1) {
      if (_handleController.text.trim().isEmpty) {
        setState(() => _error = 'Handle is required');
        return;
      }
    }

    setState(() => _error = null);
    _pageController.nextPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
    setState(() => _currentStep++);
  }

  void _prevStep() {
    if (_currentStep > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      setState(() {
        _currentStep--;
        _error = null;
      });
    }
  }

  Future<void> _createAccount() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final handle = _handleController.text.trim();
      final fullHandle =
          handle.contains('.') ? handle : '$handle.bsky.social';
      final inviteCode = _inviteCodeController.text.trim();

      final atproto = atp.ATProto.anonymous();
      await atproto.server.createAccount(
        email: _emailController.text.trim(),
        handle: fullHandle,
        password: _passwordController.text,
        inviteCode: inviteCode.isNotEmpty ? inviteCode : null,
      );

      // Log in with the new session.
      if (mounted) {
        await ref.read(sessionProvider.notifier).login(
              identifier: fullHandle,
              password: _passwordController.text,
            );
        if (mounted) {
          Navigator.of(context).pop(true);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Create Account (${_currentStep + 1}/3)'),
      ),
      body: Column(
        children: [
          // Step indicator.
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AlfTokens.spaceLg,
              vertical: AlfTokens.spaceSm,
            ),
            child: Row(
              children: List.generate(3, (i) {
                return Expanded(
                  child: Container(
                    height: 4,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: i <= _currentStep
                          ? AlfColors.brandBlue
                          : Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                );
              }),
            ),
          ),

          // Pages.
          Expanded(
            child: PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _buildEmailPasswordStep(),
                _buildHandleStep(),
                _buildInviteCodeStep(),
              ],
            ),
          ),

          // Error.
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: AlfTokens.spaceLg),
              child: Text(
                _error!,
                style: AlfTypography.textXs
                    .copyWith(color: AlfColors.red3),
                textAlign: TextAlign.center,
              ),
            ),

          // Navigation buttons.
          Padding(
            padding: EdgeInsets.only(
              left: AlfTokens.spaceLg,
              right: AlfTokens.spaceLg,
              bottom:
                  MediaQuery.of(context).padding.bottom + AlfTokens.spaceLg,
              top: AlfTokens.spaceSm,
            ),
            child: Row(
              children: [
                if (_currentStep > 0)
                  TextButton(
                    onPressed: _prevStep,
                    child: const Text('Back'),
                  ),
                const Spacer(),
                if (_currentStep < 2)
                  FilledButton(
                    onPressed: _nextStep,
                    child: const Text('Next'),
                  )
                else
                  FilledButton(
                    onPressed: _loading ? null : _createAccount,
                    child: _loading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child:
                                CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Create Account'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmailPasswordStep() {
    return Padding(
      padding: const EdgeInsets.all(AlfTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Your email & password',
              style: AlfTypography.titleSm),
          const SizedBox(height: AlfTokens.spaceLg),
          TextField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Email',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AlfTokens.spaceMd),
          TextField(
            controller: _passwordController,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Password',
              border: OutlineInputBorder(),
              helperText: 'At least 8 characters',
            ),
          ),
          const SizedBox(height: AlfTokens.spaceMd),
          TextField(
            controller: _confirmPasswordController,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Confirm password',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHandleStep() {
    return Padding(
      padding: const EdgeInsets.all(AlfTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Choose your handle', style: AlfTypography.titleSm),
          const SizedBox(height: AlfTokens.spaceSm),
          Text(
            'This is how people will find you on Bluesky.',
            style: AlfTypography.textSm
                .copyWith(color: Colors.grey.shade600),
          ),
          const SizedBox(height: AlfTokens.spaceLg),
          TextField(
            controller: _handleController,
            decoration: const InputDecoration(
              labelText: 'Handle',
              border: OutlineInputBorder(),
              prefixText: '@',
              suffixText: '.bsky.social',
              helperText: 'You can use a custom domain later',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInviteCodeStep() {
    return Padding(
      padding: const EdgeInsets.all(AlfTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Almost there!', style: AlfTypography.titleSm),
          const SizedBox(height: AlfTokens.spaceSm),
          Text(
            'If you have an invite code, enter it below. Otherwise leave blank.',
            style: AlfTypography.textSm
                .copyWith(color: Colors.grey.shade600),
          ),
          const SizedBox(height: AlfTokens.spaceLg),
          TextField(
            controller: _inviteCodeController,
            decoration: const InputDecoration(
              labelText: 'Invite code (optional)',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
    );
  }
}
