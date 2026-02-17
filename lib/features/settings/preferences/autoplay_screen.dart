import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

class AutoplayPrefs {
  const AutoplayPrefs({
    this.autoplayVideos = true,
    this.autoplayGifs = true,
  });

  final bool autoplayVideos;
  final bool autoplayGifs;

  AutoplayPrefs copyWith({bool? autoplayVideos, bool? autoplayGifs}) {
    return AutoplayPrefs(
      autoplayVideos: autoplayVideos ?? this.autoplayVideos,
      autoplayGifs: autoplayGifs ?? this.autoplayGifs,
    );
  }
}

class AutoplayPrefsNotifier extends Notifier<AutoplayPrefs> {
  @override
  AutoplayPrefs build() => const AutoplayPrefs();

  void setAutoplayVideos(bool val) =>
      state = state.copyWith(autoplayVideos: val);
  void setAutoplayGifs(bool val) =>
      state = state.copyWith(autoplayGifs: val);
}

final autoplayPrefsProvider =
    NotifierProvider<AutoplayPrefsNotifier, AutoplayPrefs>(
  AutoplayPrefsNotifier.new,
);

class AutoplayScreen extends ConsumerWidget {
  const AutoplayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPaletteProvider.of(context);
    final prefs = ref.watch(autoplayPrefsProvider);
    final notifier = ref.read(autoplayPrefsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Autoplay')),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(AlfTokens.spaceLg),
            child: Text(
              'Control whether media plays automatically in your feed.',
              style:
                  AlfTypography.textSm.copyWith(color: palette.textLight),
            ),
          ),
          SwitchListTile(
            title: Text(
              'Autoplay videos',
              style: AlfTypography.textMd.copyWith(color: palette.text),
            ),
            subtitle: Text(
              'Videos will play automatically when scrolled into view',
              style: AlfTypography.textSm.copyWith(color: palette.textLight),
            ),
            value: prefs.autoplayVideos,
            onChanged: notifier.setAutoplayVideos,
          ),
          const Divider(),
          SwitchListTile(
            title: Text(
              'Autoplay GIFs',
              style: AlfTypography.textMd.copyWith(color: palette.text),
            ),
            subtitle: Text(
              'GIFs will animate automatically when scrolled into view',
              style: AlfTypography.textSm.copyWith(color: palette.textLight),
            ),
            value: prefs.autoplayGifs,
            onChanged: notifier.setAutoplayGifs,
          ),
        ],
      ),
    );
  }
}
