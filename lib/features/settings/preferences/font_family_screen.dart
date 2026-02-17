import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

const _storageKey = 'font_family_pref';

enum FontFamilyOption {
  system('system', 'System default'),
  inter('inter', 'Inter');

  const FontFamilyOption(this.value, this.label);
  final String value;
  final String label;
}

class FontFamilyNotifier extends Notifier<FontFamilyOption> {
  static const _storage = FlutterSecureStorage();

  @override
  FontFamilyOption build() {
    _load();
    return FontFamilyOption.system;
  }

  Future<void> _load() async {
    final value = await _storage.read(key: _storageKey);
    if (value == FontFamilyOption.inter.value) {
      state = FontFamilyOption.inter;
    } else {
      state = FontFamilyOption.system;
    }
  }

  Future<void> set(FontFamilyOption option) async {
    state = option;
    await _storage.write(key: _storageKey, value: option.value);
  }
}

final fontFamilyProvider =
    NotifierProvider<FontFamilyNotifier, FontFamilyOption>(
  FontFamilyNotifier.new,
);

class FontFamilyScreen extends ConsumerWidget {
  const FontFamilyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPaletteProvider.of(context);
    final current = ref.watch(fontFamilyProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Font Family')),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(AlfTokens.spaceLg),
            child: Text(
              'Choose the font family used throughout the app.',
              style:
                  AlfTypography.textSm.copyWith(color: palette.textLight),
            ),
          ),
          for (final option in FontFamilyOption.values)
            ListTile(
              leading: Icon(
                option == current
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                color: option == current
                    ? AlfColors.brandBlue
                    : palette.icon,
              ),
              title: Text(
                option.label,
                style: AlfTypography.textMd.copyWith(
                  color: option == current
                      ? AlfColors.brandBlue
                      : palette.text,
                  fontFamily: option == FontFamilyOption.inter ? 'Inter' : null,
                ),
              ),
              onTap: () => ref.read(fontFamilyProvider.notifier).set(option),
              dense: true,
            ),
          const Divider(),
          // Preview
          Padding(
            padding: const EdgeInsets.all(AlfTokens.spaceLg),
            child: Text(
              'Preview',
              style: AlfTypography.textSmBold.copyWith(color: palette.text),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AlfTokens.spaceLg),
            child: Text(
              'The quick brown fox jumps over the lazy dog. '
              'This is a preview of how text will appear with the selected font.',
              style: AlfTypography.postText.copyWith(
                color: palette.text,
                fontFamily:
                    current == FontFamilyOption.inter ? 'Inter' : null,
              ),
            ),
          ),
          const SizedBox(height: AlfTokens.space2xl),
        ],
      ),
    );
  }
}
