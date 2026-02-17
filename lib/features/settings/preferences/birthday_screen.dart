import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

/// Screen to set/update the user's birthday for age verification.
class BirthdayScreen extends ConsumerStatefulWidget {
  const BirthdayScreen({super.key});

  @override
  ConsumerState<BirthdayScreen> createState() => _BirthdayScreenState();
}

class _BirthdayScreenState extends ConsumerState<BirthdayScreen> {
  DateTime? _birthDate;
  bool _loading = true;
  bool _saving = false;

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
        if (pref.isPersonalDetailsPref) {
          _birthDate = pref.personalDetailsPref!.birthDate;
          break;
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _savePrefs() async {
    if (_birthDate == null) return;
    setState(() => _saving = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.actor.getPreferences();
      final prefs = resp.data.preferences.toList();
      prefs.removeWhere((p) => p.isPersonalDetailsPref);
      prefs.add(UPreferences.personalDetailsPref(
        data: PersonalDetailsPref(birthDate: _birthDate),
      ));
      await bsky.actor.putPreferences(preferences: prefs);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Birthday saved')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save: $e')),
        );
      }
    }
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: 'Select your birthday',
    );
    if (picked != null) {
      setState(() => _birthDate = picked);
      _savePrefs();
    }
  }

  int? get _age {
    if (_birthDate == null) return null;
    final now = DateTime.now();
    var age = now.year - _birthDate!.year;
    if (now.month < _birthDate!.month ||
        (now.month == _birthDate!.month && now.day < _birthDate!.day)) {
      age--;
    }
    return age;
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Birthday')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                Padding(
                  padding: const EdgeInsets.all(AlfTokens.spaceLg),
                  child: Text(
                    'Your birthday is used to determine age-appropriate content settings. '
                    'This information is private.',
                    style: AlfTypography.textSm
                        .copyWith(color: palette.textLight),
                  ),
                ),
                ListTile(
                  leading: Icon(Icons.cake_outlined, color: palette.icon),
                  title: Text(
                    _birthDate != null
                        ? '${_birthDate!.month}/${_birthDate!.day}/${_birthDate!.year}'
                        : 'Not set',
                    style:
                        AlfTypography.textMd.copyWith(color: palette.text),
                  ),
                  subtitle: _age != null
                      ? Text(
                          '$_age years old',
                          style: AlfTypography.textXs
                              .copyWith(color: palette.textLight),
                        )
                      : null,
                  trailing: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : TextButton(
                          onPressed: _pickDate,
                          child: Text(
                            _birthDate != null ? 'Change' : 'Set',
                            style: AlfTypography.textSm
                                .copyWith(color: AlfColors.brandBlue),
                          ),
                        ),
                ),
                if (_age != null) ...[
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.all(AlfTokens.spaceLg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Age Verification Status',
                          style: AlfTypography.textSmBold
                              .copyWith(color: palette.text),
                        ),
                        const SizedBox(height: AlfTokens.spaceSm),
                        _AgeCheck(
                          label: 'Over 13',
                          passed: _age! >= 13,
                          palette: palette,
                        ),
                        _AgeCheck(
                          label: 'Over 16',
                          passed: _age! >= 16,
                          palette: palette,
                        ),
                        _AgeCheck(
                          label: 'Over 18',
                          passed: _age! >= 18,
                          palette: palette,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class _AgeCheck extends StatelessWidget {
  const _AgeCheck({
    required this.label,
    required this.passed,
    required this.palette,
  });

  final String label;
  final bool passed;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AlfTokens.spaceXs),
      child: Row(
        children: [
          Icon(
            passed ? Icons.check_circle : Icons.cancel,
            size: 18,
            color: passed ? AlfColors.lightPositive500 : AlfColors.red3,
          ),
          const SizedBox(width: AlfTokens.spaceSm),
          Text(
            label,
            style: AlfTypography.textSm.copyWith(color: palette.text),
          ),
        ],
      ),
    );
  }
}
