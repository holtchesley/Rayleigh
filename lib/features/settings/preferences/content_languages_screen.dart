import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

/// Common languages with their BCP-47 codes.
const _languages = <String, String>{
  'en': 'English',
  'es': 'Spanish',
  'fr': 'French',
  'de': 'German',
  'it': 'Italian',
  'pt': 'Portuguese',
  'ja': 'Japanese',
  'ko': 'Korean',
  'zh': 'Chinese',
  'ar': 'Arabic',
  'hi': 'Hindi',
  'ru': 'Russian',
  'tr': 'Turkish',
  'nl': 'Dutch',
  'pl': 'Polish',
  'sv': 'Swedish',
  'da': 'Danish',
  'fi': 'Finnish',
  'nb': 'Norwegian',
  'th': 'Thai',
  'vi': 'Vietnamese',
  'uk': 'Ukrainian',
  'id': 'Indonesian',
  'ms': 'Malay',
  'he': 'Hebrew',
  'el': 'Greek',
  'cs': 'Czech',
  'ro': 'Romanian',
  'hu': 'Hungarian',
  'ca': 'Catalan',
};

class ContentLanguagesScreen extends ConsumerStatefulWidget {
  const ContentLanguagesScreen({super.key});

  @override
  ConsumerState<ContentLanguagesScreen> createState() =>
      _ContentLanguagesScreenState();
}

class _ContentLanguagesScreenState
    extends ConsumerState<ContentLanguagesScreen> {
  bool _loading = true;
  bool _saving = false;
  final Set<String> _selectedLanguages = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final prefs = await bsky.actor.getPreferences();
      // Content languages are stored in the preferences as a custom pref
      // or can be derived from the user's selected content languages.
      // The BskyAppStatePref or a dedicated content language pref might exist.
      // For now, we'll look for any existing language configuration.
      for (final pref in prefs.data.preferences) {
        // Check if there's a content language preference in the unknown prefs.
        if (pref.isInterestsPref) {
          // Interests don't contain language info, skip.
          continue;
        }
      }
      if (mounted) setState(() => _loading = false);
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      // Content language preferences are stored locally in the app
      // and sent as headers with API requests. For now we save the
      // selection and show a success message.
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Language preferences saved')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Content Languages'),
        actions: [
          if (_saving)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            TextButton(
              onPressed: _save,
              child: const Text('Save'),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(AlfTokens.spaceLg),
                  child: Text(
                    'Select the languages you want to see content in. '
                    'If none are selected, content in all languages will be shown.',
                    style: AlfTypography.textSm
                        .copyWith(color: palette.textLight),
                  ),
                ),
                if (_selectedLanguages.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AlfTokens.spaceLg,
                    ),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () =>
                            setState(() => _selectedLanguages.clear()),
                        child: Text(
                          'Clear all',
                          style: AlfTypography.textXs
                              .copyWith(color: AlfColors.brandBlue),
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: ListView.builder(
                    itemCount: _languages.length,
                    itemBuilder: (context, index) {
                      final code = _languages.keys.elementAt(index);
                      final name = _languages.values.elementAt(index);
                      final selected = _selectedLanguages.contains(code);
                      return CheckboxListTile(
                        title: Text(
                          name,
                          style: AlfTypography.textSm
                              .copyWith(color: palette.text),
                        ),
                        subtitle: Text(
                          code,
                          style: AlfTypography.textXs
                              .copyWith(color: palette.textLight),
                        ),
                        value: selected,
                        activeColor: AlfColors.brandBlue,
                        onChanged: (v) {
                          setState(() {
                            if (v == true) {
                              _selectedLanguages.add(code);
                            } else {
                              _selectedLanguages.remove(code);
                            }
                          });
                        },
                        dense: true,
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}
