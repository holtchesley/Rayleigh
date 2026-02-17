import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

import '../profile/profile_screen.dart';

/// Multi-step screen for finding Bluesky users from phone contacts.
///
/// Flow: Enter phone → Verify SMS code → View matched contacts.
class FindContactsScreen extends ConsumerStatefulWidget {
  const FindContactsScreen({super.key});

  @override
  ConsumerState<FindContactsScreen> createState() =>
      _FindContactsScreenState();
}

class _FindContactsScreenState extends ConsumerState<FindContactsScreen> {
  // Step 0: phone input, Step 1: code verification, Step 2: matches
  int _step = 0;
  final _phoneController = TextEditingController();
  final _codeController = TextEditingController();
  bool _loading = false;
  String? _error;

  // Matches.
  List<ProfileView> _matches = [];
  String? _matchesCursor;
  bool _loadingMatches = false;

  @override
  void initState() {
    super.initState();
    // Check if we already have matches (previously verified).
    _checkExistingMatches();
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _checkExistingMatches() async {
    try {
      final bsky = ref.read(blueskyProvider);
      final status = await bsky.contact.getSyncStatus();
      // If already synced, go straight to matches.
      if (status.data.syncStatus != null) {
        _step = 2;
        await _loadMatches();
      }
    } catch (_) {
      // No existing sync, start fresh.
    }
    if (mounted) setState(() {});
  }

  Future<void> _sendVerification() async {
    final phone = _phoneController.text.trim();
    if (phone.isEmpty) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final bsky = ref.read(blueskyProvider);
      await bsky.contact.startPhoneVerification(phone: phone);
      if (mounted) setState(() => _step = 1);
    } catch (e) {
      if (mounted) setState(() => _error = 'Failed to send code: $e');
    }

    if (mounted) setState(() => _loading = false);
  }

  Future<void> _verifyCode() async {
    final phone = _phoneController.text.trim();
    final code = _codeController.text.trim();
    if (code.isEmpty) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final bsky = ref.read(blueskyProvider);
      // Verify phone and get import token.
      // Note: The actual contact hashing and import would require
      // reading device contacts and applying the hashing protocol.
      // For now, we verify the phone and show matches.
      await bsky.contact.verifyPhone(phone: phone, code: code);
      setState(() => _step = 2);
      await _loadMatches();
    } catch (e) {
      if (mounted) setState(() => _error = 'Verification failed: $e');
    }

    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadMatches() async {
    setState(() => _loadingMatches = true);

    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.contact.getMatches(limit: 50);
      if (mounted) {
        setState(() {
          _matches = resp.data.matches;
          _matchesCursor = resp.data.cursor;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Failed to load matches: $e');
      }
    }

    if (mounted) setState(() => _loadingMatches = false);
  }

  Future<void> _dismissMatch(String did) async {
    try {
      final bsky = ref.read(blueskyProvider);
      await bsky.contact.dismissMatch(subject: did);
      setState(() {
        _matches.removeWhere((m) => m.did == did);
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to dismiss: $e')),
        );
      }
    }
  }

  Future<void> _removeData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove contact data'),
        content: const Text(
          'This will remove all stored contact hashes, matches, '
          'and sync status. You will need to verify your phone again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        final bsky = ref.read(blueskyProvider);
        await bsky.contact.removeData();
        if (mounted) {
          setState(() {
            _step = 0;
            _matches = [];
            _error = null;
          });
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to remove data: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Find Contacts'),
        actions: [
          if (_step == 2)
            IconButton(
              onPressed: _removeData,
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Remove contact data',
            ),
        ],
      ),
      body: switch (_step) {
        0 => _PhoneInputStep(
            controller: _phoneController,
            loading: _loading,
            error: _error,
            palette: palette,
            onSubmit: _sendVerification,
          ),
        1 => _CodeVerifyStep(
            phone: _phoneController.text.trim(),
            controller: _codeController,
            loading: _loading,
            error: _error,
            palette: palette,
            onSubmit: _verifyCode,
            onResend: _sendVerification,
          ),
        2 => _MatchesStep(
            matches: _matches,
            loading: _loadingMatches,
            error: _error,
            palette: palette,
            onDismiss: _dismissMatch,
          ),
        _ => const SizedBox.shrink(),
      },
    );
  }
}

class _PhoneInputStep extends StatelessWidget {
  const _PhoneInputStep({
    required this.controller,
    required this.loading,
    required this.error,
    required this.palette,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final bool loading;
  final String? error;
  final AppPalette palette;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AlfTokens.space2xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Find people you know',
            style: AlfTypography.titleLg.copyWith(color: palette.text),
          ),
          const SizedBox(height: AlfTokens.spaceSm),
          Text(
            'Enter your phone number to find contacts who are also on Bluesky. '
            'Your contacts are matched securely using a privacy-preserving protocol.',
            style: AlfTypography.textSm.copyWith(color: palette.textLight),
          ),
          const SizedBox(height: AlfTokens.space2xl),
          TextField(
            controller: controller,
            decoration: const InputDecoration(
              labelText: 'Phone number',
              hintText: '+1234567890',
              prefixIcon: Icon(Icons.phone),
            ),
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => onSubmit(),
          ),
          if (error != null) ...[
            const SizedBox(height: AlfTokens.spaceSm),
            Text(
              error!,
              style: AlfTypography.textXs.copyWith(color: AlfColors.red3),
            ),
          ],
          const SizedBox(height: AlfTokens.space2xl),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: loading ? null : onSubmit,
              child: loading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Send verification code'),
            ),
          ),
        ],
      ),
    );
  }
}

class _CodeVerifyStep extends StatelessWidget {
  const _CodeVerifyStep({
    required this.phone,
    required this.controller,
    required this.loading,
    required this.error,
    required this.palette,
    required this.onSubmit,
    required this.onResend,
  });

  final String phone;
  final TextEditingController controller;
  final bool loading;
  final String? error;
  final AppPalette palette;
  final VoidCallback onSubmit;
  final VoidCallback onResend;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AlfTokens.space2xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Enter verification code',
            style: AlfTypography.titleLg.copyWith(color: palette.text),
          ),
          const SizedBox(height: AlfTokens.spaceSm),
          Text(
            'We sent a code to $phone',
            style: AlfTypography.textSm.copyWith(color: palette.textLight),
          ),
          const SizedBox(height: AlfTokens.space2xl),
          TextField(
            controller: controller,
            decoration: const InputDecoration(
              labelText: 'Verification code',
              prefixIcon: Icon(Icons.lock_outline),
            ),
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => onSubmit(),
          ),
          if (error != null) ...[
            const SizedBox(height: AlfTokens.spaceSm),
            Text(
              error!,
              style: AlfTypography.textXs.copyWith(color: AlfColors.red3),
            ),
          ],
          const SizedBox(height: AlfTokens.space2xl),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: loading ? null : onSubmit,
              child: loading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Verify'),
            ),
          ),
          const SizedBox(height: AlfTokens.spaceMd),
          Center(
            child: TextButton(
              onPressed: loading ? null : onResend,
              child: Text(
                'Resend code',
                style: AlfTypography.textSm
                    .copyWith(color: AlfColors.brandBlue),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MatchesStep extends StatelessWidget {
  const _MatchesStep({
    required this.matches,
    required this.loading,
    required this.error,
    required this.palette,
    required this.onDismiss,
  });

  final List<ProfileView> matches;
  final bool loading;
  final String? error;
  final AppPalette palette;
  final void Function(String did) onDismiss;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (error != null) {
      return Center(
        child: Text(error!, style: AlfTypography.textSm.copyWith(color: AlfColors.red3)),
      );
    }

    if (matches.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AlfTokens.space2xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.contacts_outlined, size: 48, color: palette.textLight),
              const SizedBox(height: AlfTokens.spaceLg),
              Text(
                'No matches found',
                style: AlfTypography.titleSm.copyWith(color: palette.text),
              ),
              const SizedBox(height: AlfTokens.spaceSm),
              Text(
                'None of your contacts have imported their contacts yet. '
                'Matches appear when both parties have synced.',
                style: AlfTypography.textSm.copyWith(color: palette.textLight),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      itemCount: matches.length,
      itemBuilder: (context, index) {
        final profile = matches[index];
        return ListTile(
          leading: CircleAvatar(
            backgroundImage: profile.avatar != null
                ? CachedNetworkImageProvider(profile.avatar!)
                : null,
            child: profile.avatar == null
                ? const Icon(Icons.person)
                : null,
          ),
          title: Text(
            profile.displayName ?? profile.handle,
            style: AlfTypography.textSmBold.copyWith(color: palette.text),
          ),
          subtitle: Text(
            '@${profile.handle}',
            style: AlfTypography.textXs.copyWith(color: palette.textLight),
          ),
          trailing: IconButton(
            onPressed: () => onDismiss(profile.did),
            icon: Icon(Icons.close, size: 18, color: palette.textLight),
            tooltip: 'Dismiss match',
          ),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => ProfileScreen(actor: profile.did),
          )),
        );
      },
    );
  }
}
