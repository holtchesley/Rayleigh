import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

const _interests = [
  'animals',
  'art',
  'books',
  'comedy',
  'comics',
  'culture',
  'dev',
  'education',
  'finance',
  'food',
  'gaming',
  'journalism',
  'movies',
  'music',
  'nature',
  'news',
  'pets',
  'photography',
  'politics',
  'science',
  'sports',
  'tech',
  'tv',
  'writers',
];

class InterestsScreen extends ConsumerStatefulWidget {
  const InterestsScreen({super.key});

  @override
  ConsumerState<InterestsScreen> createState() => _InterestsScreenState();
}

class _InterestsScreenState extends ConsumerState<InterestsScreen> {
  final Set<String> _selected = {};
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
        if (pref.isInterestsPref) {
          _selected.addAll(pref.interestsPref!.tags);
          break;
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _savePrefs() async {
    setState(() => _saving = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.actor.getPreferences();
      final prefs = resp.data.preferences.toList();
      prefs.removeWhere((p) => p.isInterestsPref);
      prefs.add(UPreferences.interestsPref(
        data: InterestsPref(tags: _selected.toList()),
      ));
      await bsky.actor.putPreferences(preferences: prefs);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save: $e')),
        );
      }
    }
    if (mounted) setState(() => _saving = false);
  }

  void _toggle(String tag) {
    setState(() {
      if (_selected.contains(tag)) {
        _selected.remove(tag);
      } else {
        _selected.add(tag);
      }
    });
    _savePrefs();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Interests'),
        actions: [
          if (_saving)
            const Padding(
              padding: EdgeInsets.only(right: AlfTokens.spaceMd),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.all(AlfTokens.spaceLg),
                  child: Text(
                    'Select topics you\'re interested in. This helps personalize your experience.',
                    style: AlfTypography.textSm
                        .copyWith(color: palette.textLight),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AlfTokens.spaceLg),
                    child: Wrap(
                      spacing: AlfTokens.spaceSm,
                      runSpacing: AlfTokens.spaceSm,
                      children: _interests.map((tag) {
                        final isSelected = _selected.contains(tag);
                        return FilterChip(
                          label: Text(
                            tag[0].toUpperCase() + tag.substring(1),
                            style: AlfTypography.textSm.copyWith(
                              color: isSelected
                                  ? Colors.white
                                  : palette.text,
                            ),
                          ),
                          selected: isSelected,
                          onSelected: (_) => _toggle(tag),
                          selectedColor: AlfColors.brandBlue,
                          checkmarkColor: Colors.white,
                          backgroundColor: palette.backgroundLight,
                          side: BorderSide(
                            color: isSelected
                                ? AlfColors.brandBlue
                                : palette.border,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(AlfTokens.radiusLg),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
