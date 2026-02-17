import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

class VerificationPreferencesScreen extends ConsumerStatefulWidget {
  const VerificationPreferencesScreen({super.key});

  @override
  ConsumerState<VerificationPreferencesScreen> createState() =>
      _VerificationPreferencesScreenState();
}

class _VerificationPreferencesScreenState
    extends ConsumerState<VerificationPreferencesScreen> {
  bool _hideBadges = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.actor.getPreferences();
      for (final pref in resp.data.preferences) {
        if (pref.isVerificationPrefs) {
          setState(() {
            _hideBadges = pref.verificationPrefs!.hideBadges;
          });
          break;
        }
      }
    } catch (_) {
      // Use defaults if loading fails.
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _savePrefs() async {
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.actor.getPreferences();
      final prefs = resp.data.preferences.toList();

      // Remove existing verification prefs.
      prefs.removeWhere((p) => p.isVerificationPrefs);

      // Add updated prefs.
      prefs.add(UPreferences.verificationPrefs(
        data: VerificationPrefs(hideBadges: _hideBadges),
      ));

      await bsky.actor.putPreferences(preferences: prefs);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Preferences saved')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Verification')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                Padding(
                  padding: const EdgeInsets.all(AlfTokens.spaceLg),
                  child: Text(
                    'Control how verification badges appear in the app.',
                    style: AlfTypography.textSm
                        .copyWith(color: palette.textLight),
                  ),
                ),
                SwitchListTile(
                  title: Text(
                    'Hide verification badges',
                    style: AlfTypography.textSm
                        .copyWith(color: palette.text),
                  ),
                  subtitle: Text(
                    'Hide blue check badges for verified accounts and trusted verifiers',
                    style: AlfTypography.textXs
                        .copyWith(color: palette.textLight),
                  ),
                  value: _hideBadges,
                  onChanged: (value) {
                    setState(() => _hideBadges = value);
                    _savePrefs();
                  },
                ),
              ],
            ),
    );
  }
}
