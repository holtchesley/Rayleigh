import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

enum FontSizeOption {
  smaller(0.85, 'Smaller'),
  defaultSize(1.0, 'Default'),
  larger(1.15, 'Larger');

  const FontSizeOption(this.scaleFactor, this.label);
  final double scaleFactor;
  final String label;
}

class FontSizeNotifier extends Notifier<FontSizeOption> {
  @override
  FontSizeOption build() => FontSizeOption.defaultSize;

  void set(FontSizeOption option) => state = option;
}

final fontSizeProvider =
    NotifierProvider<FontSizeNotifier, FontSizeOption>(FontSizeNotifier.new);

class FontSizeScreen extends ConsumerWidget {
  const FontSizeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPaletteProvider.of(context);
    final current = ref.watch(fontSizeProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Font Size')),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(AlfTokens.spaceLg),
            child: Text(
              'Choose your preferred text size for the app.',
              style:
                  AlfTypography.textSm.copyWith(color: palette.textLight),
            ),
          ),
          for (final option in FontSizeOption.values)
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
                ),
              ),
              onTap: () => ref.read(fontSizeProvider.notifier).set(option),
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
              'This is a preview of how text will appear at the selected size.',
              style: AlfTypography.postText.copyWith(
                color: palette.text,
                fontSize:
                    AlfTypography.postText.fontSize! * current.scaleFactor,
              ),
            ),
          ),
          const SizedBox(height: AlfTokens.space2xl),
        ],
      ),
    );
  }
}
