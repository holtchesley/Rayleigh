import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:rayleigh/shared/widgets/in_app_browser.dart';

/// Known platform types for external media embeds.
enum _Platform {
  youtube(Icons.play_circle_fill, Color(0xFFFF0000), 'YouTube'),
  spotify(Icons.music_note, Color(0xFF1DB954), 'Spotify'),
  twitch(Icons.videogame_asset, Color(0xFF9146FF), 'Twitch'),
  tiktok(Icons.music_video, Color(0xFF000000), 'TikTok'),
  vimeo(Icons.play_circle_outline, Color(0xFF1AB7EA), 'Vimeo'),
  instagram(Icons.camera_alt, Color(0xFFE1306C), 'Instagram'),
  appleMusic(Icons.headphones, Color(0xFFFA2D48), 'Apple Music');

  const _Platform(this.icon, this.color, this.label);
  final IconData icon;
  final Color color;
  final String label;
}

/// Detects whether a URL belongs to a known video/music platform.
_Platform? _detectPlatform(String uri) {
  final lower = uri.toLowerCase();
  if (lower.contains('youtube.com/watch?v=') || lower.contains('youtu.be/')) {
    return _Platform.youtube;
  }
  if (lower.contains('open.spotify.com/track/') ||
      lower.contains('open.spotify.com/album/')) {
    return _Platform.spotify;
  }
  if (lower.contains('twitch.tv/')) {
    return _Platform.twitch;
  }
  if (lower.contains('tiktok.com/@')) {
    return _Platform.tiktok;
  }
  if (lower.contains('vimeo.com/')) {
    return _Platform.vimeo;
  }
  if (lower.contains('instagram.com/p/') ||
      lower.contains('instagram.com/reel/')) {
    return _Platform.instagram;
  }
  if (lower.contains('music.apple.com/')) {
    return _Platform.appleMusic;
  }
  return null;
}

/// Returns true if the given URL matches a known media platform.
bool isKnownPlayerUrl(String uri) => _detectPlatform(uri) != null;

/// Extracts a YouTube video ID from a URL, or null if not a YouTube URL.
String? _extractYouTubeVideoId(String uri) {
  // youtube.com/watch?v=VIDEO_ID
  final parsed = Uri.tryParse(uri);
  if (parsed == null) return null;

  if (parsed.host.contains('youtube.com') || parsed.host.contains('www.youtube.com')) {
    return parsed.queryParameters['v'];
  }
  // youtu.be/VIDEO_ID
  if (parsed.host == 'youtu.be') {
    final path = parsed.pathSegments;
    if (path.isNotEmpty) return path.first;
  }
  return null;
}

/// A widget that renders a player-style embed for known video/music platform
/// URLs instead of a generic link card.
class ExternalPlayerEmbed extends StatelessWidget {
  const ExternalPlayerEmbed({
    super.key,
    required this.uri,
    required this.title,
    required this.description,
    this.thumb,
  });

  final String uri;
  final String title;
  final String description;
  final String? thumb;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);
    final platform = _detectPlatform(uri);
    if (platform == null) return const SizedBox.shrink();

    // YouTube special case: show thumbnail with play overlay.
    if (platform == _Platform.youtube) {
      return _YouTubePlayerCard(
        uri: uri,
        title: title,
        palette: palette,
        thumb: thumb,
      );
    }

    return _GenericPlayerCard(
      uri: uri,
      title: title,
      description: description,
      thumb: thumb,
      platform: platform,
      palette: palette,
    );
  }
}

/// YouTube-specific card with thumbnail and play button overlay.
class _YouTubePlayerCard extends StatelessWidget {
  const _YouTubePlayerCard({
    required this.uri,
    required this.title,
    required this.palette,
    this.thumb,
  });

  final String uri;
  final String title;
  final AppPalette palette;
  final String? thumb;

  @override
  Widget build(BuildContext context) {
    final videoId = _extractYouTubeVideoId(uri);
    final thumbnailUrl = videoId != null
        ? 'https://img.youtube.com/vi/$videoId/hqdefault.jpg'
        : thumb;

    return GestureDetector(
      onTap: () => openLink(context, uri),
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: palette.border),
          borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Thumbnail with play overlay.
            Stack(
              alignment: Alignment.center,
              children: [
                if (thumbnailUrl != null)
                  CachedNetworkImage(
                    imageUrl: thumbnailUrl,
                    height: 180,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    placeholder: (_, _) => Container(
                      height: 180,
                      color: Colors.grey.shade200,
                    ),
                    errorWidget: (_, _, _) => Container(
                      height: 180,
                      color: Colors.grey.shade900,
                      child: const Icon(Icons.videocam, color: Colors.white54),
                    ),
                  )
                else
                  Container(
                    height: 180,
                    color: Colors.black87,
                  ),
                // Play button overlay.
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: const Color(0xCCFF0000),
                    borderRadius: BorderRadius.circular(AlfTokens.radiusMd),
                  ),
                  child: const Icon(
                    Icons.play_arrow,
                    color: Colors.white,
                    size: 36,
                  ),
                ),
              ],
            ),
            // Title bar.
            Padding(
              padding: const EdgeInsets.all(AlfTokens.spaceSm),
              child: Row(
                children: [
                  const Icon(
                    Icons.play_circle_fill,
                    size: 18,
                    color: Color(0xFFFF0000),
                  ),
                  const SizedBox(width: AlfTokens.spaceSm),
                  Expanded(
                    child: Text(
                      title.isNotEmpty ? title : 'YouTube',
                      style: AlfTypography.textSmMedium.copyWith(
                        color: palette.text,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Generic player card for non-YouTube platforms.
class _GenericPlayerCard extends StatelessWidget {
  const _GenericPlayerCard({
    required this.uri,
    required this.title,
    required this.description,
    this.thumb,
    required this.platform,
    required this.palette,
  });

  final String uri;
  final String title;
  final String description;
  final String? thumb;
  final _Platform platform;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final isAudio =
        platform == _Platform.spotify || platform == _Platform.appleMusic;
    final actionLabel = isAudio ? 'Open' : 'Play';

    return GestureDetector(
      onTap: () => openLink(context, uri),
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: palette.border),
          borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Thumbnail if available.
            if (thumb != null && thumb!.isNotEmpty)
              CachedNetworkImage(
                imageUrl: thumb!,
                height: 140,
                fit: BoxFit.cover,
                placeholder: (_, _) =>
                    Container(height: 140, color: Colors.grey.shade200),
                errorWidget: (_, _, _) => const SizedBox.shrink(),
              ),
            // Platform info + action.
            Padding(
              padding: const EdgeInsets.all(AlfTokens.spaceSm),
              child: Row(
                children: [
                  Icon(
                    platform.icon,
                    size: 22,
                    color: platform.color,
                  ),
                  const SizedBox(width: AlfTokens.spaceSm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          platform.label,
                          style: AlfTypography.textXs.copyWith(
                            color: palette.textVeryLight,
                          ),
                        ),
                        if (title.isNotEmpty)
                          Text(
                            title,
                            style: AlfTypography.textSmMedium.copyWith(
                              color: palette.text,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AlfTokens.spaceSm),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AlfTokens.spaceSm,
                      vertical: AlfTokens.spaceXs,
                    ),
                    decoration: BoxDecoration(
                      color: platform.color,
                      borderRadius:
                          BorderRadius.circular(AlfTokens.radiusFull),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isAudio
                              ? Icons.open_in_new
                              : Icons.play_arrow,
                          size: 14,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          actionLabel,
                          style: AlfTypography.textXs.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
