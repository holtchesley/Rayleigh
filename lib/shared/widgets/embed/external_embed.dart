import 'package:bluesky/app_bsky_embed_external.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:rayleigh/shared/widgets/embed/external_player_embed.dart';
import 'package:rayleigh/shared/widgets/in_app_browser.dart';

/// Returns true if the external embed URI looks like a Tenor GIF.
bool _isGifEmbed(EmbedExternalViewExternal ext) {
  final uri = ext.uri;
  return uri.contains('media.tenor.com') ||
      uri.contains('t.gifs.bsky.app') ||
      uri.contains('tenor.com/view');
}

/// Extracts width/height from Tenor GIF URL query params (ww= and hh=).
double? _gifAspectRatio(String uri) {
  final parsed = Uri.tryParse(uri);
  if (parsed == null) return null;
  final ww = double.tryParse(parsed.queryParameters['ww'] ?? '');
  final hh = double.tryParse(parsed.queryParameters['hh'] ?? '');
  if (ww != null && hh != null && hh > 0) return ww / hh;
  return null;
}

/// Renders a link card preview embed, or a full-bleed GIF for Tenor embeds.
class ExternalEmbed extends StatelessWidget {
  const ExternalEmbed({super.key, required this.view});

  final EmbedExternalView view;

  @override
  Widget build(BuildContext context) {
    final ext = view.external;

    if (_isGifEmbed(ext)) {
      return _GifEmbed(ext: ext);
    }

    // Check if the URL matches a known video/music platform.
    if (isKnownPlayerUrl(ext.uri)) {
      return ExternalPlayerEmbed(
        uri: ext.uri,
        title: ext.title,
        description: ext.description,
        thumb: ext.thumb,
      );
    }

    return _LinkCardEmbed(ext: ext);
  }
}

/// Renders a Tenor GIF as a full-width animated image.
class _GifEmbed extends StatelessWidget {
  const _GifEmbed({required this.ext});

  final EmbedExternalViewExternal ext;

  @override
  Widget build(BuildContext context) {
    // Use the URI itself as the GIF source (it's the actual .gif URL).
    final gifUrl = ext.uri;
    final ar = _gifAspectRatio(gifUrl) ?? 1.0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
      child: AspectRatio(
        aspectRatio: ar.clamp(0.5, 3.0),
        child: CachedNetworkImage(
          imageUrl: gifUrl,
          fit: BoxFit.cover,
          placeholder: (_, _) => Container(color: Colors.grey.shade200),
          errorWidget: (_, _, _) => Container(
            color: Colors.grey.shade200,
            child: const Icon(Icons.broken_image),
          ),
        ),
      ),
    );
  }
}

/// Renders a standard link card preview embed.
class _LinkCardEmbed extends StatelessWidget {
  const _LinkCardEmbed({required this.ext});

  final EmbedExternalViewExternal ext;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return GestureDetector(
      onTap: () => openLink(context, ext.uri),
      child: _LinkCardContent(ext: ext, palette: palette),
    );
  }
}

/// The visual content of a link card (separated for composition).
class _LinkCardContent extends StatelessWidget {
  const _LinkCardContent({required this.ext, required this.palette});

  final EmbedExternalViewExternal ext;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: palette.border),
        borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (ext.thumb != null)
            CachedNetworkImage(
              imageUrl: ext.thumb!,
              height: 160,
              fit: BoxFit.cover,
              placeholder: (_, _) =>
                  Container(height: 160, color: Colors.grey.shade200),
              errorWidget: (_, _, _) => const SizedBox.shrink(),
            ),
          Padding(
            padding: const EdgeInsets.all(AlfTokens.spaceSm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  Uri.tryParse(ext.uri)?.host ?? ext.uri,
                  style: AlfTypography.textXs.copyWith(
                    color: palette.textVeryLight,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (ext.title.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      ext.title,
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
    );
  }
}
