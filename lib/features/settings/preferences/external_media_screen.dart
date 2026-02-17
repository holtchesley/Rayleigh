import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

/// External media embed preferences.
class ExternalMediaPrefs {
  const ExternalMediaPrefs({
    this.youtube = true,
    this.spotify = true,
    this.appleMusic = true,
    this.twitch = true,
    this.tiktok = true,
    this.vimeo = true,
    this.instagram = true,
    this.giphy = true,
  });

  final bool youtube;
  final bool spotify;
  final bool appleMusic;
  final bool twitch;
  final bool tiktok;
  final bool vimeo;
  final bool instagram;
  final bool giphy;

  ExternalMediaPrefs copyWith({
    bool? youtube,
    bool? spotify,
    bool? appleMusic,
    bool? twitch,
    bool? tiktok,
    bool? vimeo,
    bool? instagram,
    bool? giphy,
  }) {
    return ExternalMediaPrefs(
      youtube: youtube ?? this.youtube,
      spotify: spotify ?? this.spotify,
      appleMusic: appleMusic ?? this.appleMusic,
      twitch: twitch ?? this.twitch,
      tiktok: tiktok ?? this.tiktok,
      vimeo: vimeo ?? this.vimeo,
      instagram: instagram ?? this.instagram,
      giphy: giphy ?? this.giphy,
    );
  }
}

class ExternalMediaPrefsNotifier extends Notifier<ExternalMediaPrefs> {
  @override
  ExternalMediaPrefs build() => const ExternalMediaPrefs();

  void setYoutube(bool val) => state = state.copyWith(youtube: val);
  void setSpotify(bool val) => state = state.copyWith(spotify: val);
  void setAppleMusic(bool val) => state = state.copyWith(appleMusic: val);
  void setTwitch(bool val) => state = state.copyWith(twitch: val);
  void setTiktok(bool val) => state = state.copyWith(tiktok: val);
  void setVimeo(bool val) => state = state.copyWith(vimeo: val);
  void setInstagram(bool val) => state = state.copyWith(instagram: val);
  void setGiphy(bool val) => state = state.copyWith(giphy: val);
}

final externalMediaPrefsProvider =
    NotifierProvider<ExternalMediaPrefsNotifier, ExternalMediaPrefs>(
  ExternalMediaPrefsNotifier.new,
);

class ExternalMediaScreen extends ConsumerWidget {
  const ExternalMediaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPaletteProvider.of(context);
    final prefs = ref.watch(externalMediaPrefsProvider);
    final notifier = ref.read(externalMediaPrefsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('External Media')),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(AlfTokens.spaceLg),
            child: Text(
              'Enable or disable inline embeds for external media sources.',
              style:
                  AlfTypography.textSm.copyWith(color: palette.textLight),
            ),
          ),
          _ToggleTile(
            title: 'YouTube',
            subtitle: 'Show YouTube video embeds',
            value: prefs.youtube,
            onChanged: notifier.setYoutube,
            palette: palette,
          ),
          _ToggleTile(
            title: 'Spotify',
            subtitle: 'Show Spotify embeds',
            value: prefs.spotify,
            onChanged: notifier.setSpotify,
            palette: palette,
          ),
          _ToggleTile(
            title: 'Apple Music',
            subtitle: 'Show Apple Music embeds',
            value: prefs.appleMusic,
            onChanged: notifier.setAppleMusic,
            palette: palette,
          ),
          _ToggleTile(
            title: 'Twitch',
            subtitle: 'Show Twitch embeds',
            value: prefs.twitch,
            onChanged: notifier.setTwitch,
            palette: palette,
          ),
          _ToggleTile(
            title: 'TikTok',
            subtitle: 'Show TikTok embeds',
            value: prefs.tiktok,
            onChanged: notifier.setTiktok,
            palette: palette,
          ),
          _ToggleTile(
            title: 'Vimeo',
            subtitle: 'Show Vimeo video embeds',
            value: prefs.vimeo,
            onChanged: notifier.setVimeo,
            palette: palette,
          ),
          _ToggleTile(
            title: 'Instagram',
            subtitle: 'Show Instagram embeds',
            value: prefs.instagram,
            onChanged: notifier.setInstagram,
            palette: palette,
          ),
          _ToggleTile(
            title: 'Giphy',
            subtitle: 'Show Giphy GIF embeds',
            value: prefs.giphy,
            onChanged: notifier.setGiphy,
            palette: palette,
          ),
        ],
      ),
    );
  }
}

class _ToggleTile extends StatelessWidget {
  const _ToggleTile({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    required this.palette,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      title: Text(
        title,
        style: AlfTypography.textMd.copyWith(color: palette.text),
      ),
      subtitle: Text(
        subtitle,
        style: AlfTypography.textSm.copyWith(color: palette.textLight),
      ),
      value: value,
      onChanged: onChanged,
    );
  }
}
