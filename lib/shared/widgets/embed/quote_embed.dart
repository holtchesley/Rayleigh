import 'package:bluesky/app_bsky_embed_record.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:rayleigh/shared/widgets/embed/image_embed.dart';
import 'package:rayleigh/shared/widgets/embed/video_embed.dart';
import 'package:rayleigh/shared/widgets/embed/external_embed.dart';
import 'package:rayleigh/shared/widgets/rich_text_renderer.dart';
import 'package:rayleigh/shared/widgets/time_elapsed.dart';

/// Renders a quoted post embed card.
class QuoteEmbed extends StatelessWidget {
  const QuoteEmbed({super.key, required this.view, this.onTap});

  final EmbedRecordView view;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final record = view.record;

    if (record.isEmbedRecordViewRecord) {
      return _QuotePostCard(
        record: record.embedRecordViewRecord!,
        onTap: onTap,
      );
    }
    if (record.isEmbedRecordViewNotFound) {
      return _QuoteTombstone(message: 'Post not found');
    }
    if (record.isEmbedRecordViewBlocked) {
      return _QuoteTombstone(message: 'Post by blocked user');
    }
    if (record.isEmbedRecordViewDetached) {
      return _QuoteTombstone(message: 'Post unavailable');
    }

    return const SizedBox.shrink();
  }
}

class _QuotePostCard extends StatelessWidget {
  const _QuotePostCard({required this.record, this.onTap});

  final EmbedRecordViewRecord record;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);
    final author = record.author;
    final text = record.value['text'] as String? ?? '';
    final facets = parseFacetsFromRecord(record.value);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: palette.border),
          borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
        ),
        padding: const EdgeInsets.all(AlfTokens.spaceSm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Author row
            Row(
              children: [
                CircleAvatar(
                  radius: 10,
                  backgroundImage: author.avatar != null
                      ? CachedNetworkImageProvider(author.avatar!)
                      : null,
                  child: author.avatar == null
                      ? const Icon(Icons.person, size: 10)
                      : null,
                ),
                const SizedBox(width: AlfTokens.spaceXs),
                Flexible(
                  child: Text(
                    author.displayName ?? author.handle,
                    style: AlfTypography.textXsBold
                        .copyWith(color: palette.text),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: AlfTokens.spaceXs),
                Text(
                  '@${author.handle}',
                  style:
                      AlfTypography.textXs.copyWith(color: palette.textLight),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  ' · ${timeElapsed(record.indexedAt)}',
                  style:
                      AlfTypography.textXs.copyWith(color: palette.textLight),
                ),
              ],
            ),
            // Text
            if (text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: AlfTokens.spaceXs),
                child: RichTextRenderer(
                  text: text,
                  facets: facets,
                  style: AlfTypography.textSm.copyWith(color: palette.text),
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            // Embeds (images, video, external link)
            if (record.embeds != null)
              for (final embed in record.embeds!)
                Padding(
                  padding: const EdgeInsets.only(top: AlfTokens.spaceXs),
                  child: ClipRRect(
                    borderRadius:
                        BorderRadius.circular(AlfTokens.radiusSm),
                    child: _buildRecordEmbed(embed),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

Widget _buildRecordEmbed(UEmbedRecordViewRecordEmbeds embed) {
  if (embed.isEmbedImagesView) {
    return ImageEmbed(images: embed.embedImagesView!.images);
  }
  if (embed.isEmbedExternalView) {
    return ExternalEmbed(view: embed.embedExternalView!);
  }
  if (embed.isEmbedVideoView) {
    return VideoEmbed(view: embed.embedVideoView!);
  }
  return const SizedBox.shrink();
}

class _QuoteTombstone extends StatelessWidget {
  const _QuoteTombstone({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: palette.border),
        borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
        color: palette.backgroundLight,
      ),
      padding: const EdgeInsets.all(AlfTokens.spaceMd),
      child: Row(
        children: [
          Icon(Icons.info_outline, size: 16, color: palette.textLight),
          const SizedBox(width: AlfTokens.spaceSm),
          Text(
            message,
            style: AlfTypography.textSm.copyWith(color: palette.textLight),
          ),
        ],
      ),
    );
  }
}
