import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

const _storageKey = 'app_language_pref';

/// Available app languages. The key is a BCP-47 code (or 'system').
const _appLanguages = <String, String>{
  'system': 'System default',
  'en': 'English',
  'es': 'Spanish',
  'fr': 'French',
  'de': 'German',
  'ja': 'Japanese',
  'ko': 'Korean',
  'pt': 'Portuguese',
  'zh': 'Chinese (Simplified)',
  'it': 'Italian',
  'nl': 'Dutch',
  'ar': 'Arabic',
  'hi': 'Hindi',
  'ru': 'Russian',
  'tr': 'Turkish',
  'pl': 'Polish',
};

/// Notifier for the selected app language locale code.
/// Defaults to 'system' (follow OS setting).
class AppLanguageNotifier extends Notifier<String> {
  static const _storage = FlutterSecureStorage();

  @override
  String build() {
    _load();
    return 'system';
  }

  Future<void> _load() async {
    final value = await _storage.read(key: _storageKey);
    if (value != null && _appLanguages.containsKey(value)) {
      state = value;
    } else {
      state = 'system';
    }
  }

  Future<void> set(String localeCode) async {
    state = localeCode;
    await _storage.write(key: _storageKey, value: localeCode);
  }
}

final appLanguageProvider =
    NotifierProvider<AppLanguageNotifier, String>(AppLanguageNotifier.new);

/// Screen for selecting the app's display language.
class AppLanguageScreen extends ConsumerWidget {
  const AppLanguageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPaletteProvider.of(context);
    final current = ref.watch(appLanguageProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('App Language')),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(AlfTokens.spaceLg),
            child: Text(
              'Choose the language for the app interface. '
              'Selecting "System default" will follow your device setting.',
              style:
                  AlfTypography.textSm.copyWith(color: palette.textLight),
            ),
          ),
          for (final entry in _appLanguages.entries)
            ListTile(
              leading: Icon(
                entry.key == current
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                color: entry.key == current
                    ? AlfColors.brandBlue
                    : palette.icon,
              ),
              title: Text(
                entry.value,
                style: AlfTypography.textMd.copyWith(
                  color: entry.key == current
                      ? AlfColors.brandBlue
                      : palette.text,
                ),
              ),
              subtitle: entry.key != 'system'
                  ? Text(
                      entry.key,
                      style: AlfTypography.textXs
                          .copyWith(color: palette.textLight),
                    )
                  : null,
              onTap: () =>
                  ref.read(appLanguageProvider.notifier).set(entry.key),
              dense: true,
            ),
        ],
      ),
    );
  }
}
