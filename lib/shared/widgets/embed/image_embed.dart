import 'package:bluesky/app_bsky_embed_images.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/shared/widgets/image_lightbox.dart';

/// Renders 1-4 image thumbnails in a grid.
/// Tapping an image opens a full-screen lightbox viewer.
class ImageEmbed extends StatelessWidget {
  const ImageEmbed({super.key, required this.images});

  final List<EmbedImagesViewImage> images;

  @override
  Widget build(BuildContext context) {
    if (images.isEmpty) return const SizedBox.shrink();

    // For single images, use the API-provided aspect ratio so the full
    // image is visible without cropping.
    final singleRatio = images.length == 1
        ? (images[0].aspectRatio != null
            ? images[0].aspectRatio!.width / images[0].aspectRatio!.height
            : 16 / 9)
        : 1.0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
      child: AspectRatio(
        aspectRatio: images.length == 1 ? singleRatio : 1,
        child: switch (images.length) {
          1 => _image(context, images[0], 0),
          2 => Row(
              children: [
                Expanded(child: _image(context, images[0], 0)),
                const SizedBox(width: 2),
                Expanded(child: _image(context, images[1], 1)),
              ],
            ),
          3 => Row(
              children: [
                Expanded(child: _image(context, images[0], 0)),
                const SizedBox(width: 2),
                Expanded(
                  child: Column(
                    children: [
                      Expanded(child: _image(context, images[1], 1)),
                      const SizedBox(height: 2),
                      Expanded(child: _image(context, images[2], 2)),
                    ],
                  ),
                ),
              ],
            ),
          _ => Column(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Expanded(child: _image(context, images[0], 0)),
                      const SizedBox(width: 2),
                      Expanded(child: _image(context, images[1], 1)),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                Expanded(
                  child: Row(
                    children: [
                      Expanded(child: _image(context, images[2], 2)),
                      const SizedBox(width: 2),
                      Expanded(
                        child: images.length > 3
                            ? _image(context, images[3], 3)
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
        },
      ),
    );
  }

  Widget _image(BuildContext context, EmbedImagesViewImage img, int index) {
    return GestureDetector(
      onTap: () => openImageLightbox(
        context: context,
        images: images,
        initialIndex: index,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CachedNetworkImage(
            imageUrl: img.thumb,
            fit: BoxFit.cover,
            placeholder: (_, _) => Container(color: Colors.grey.shade200),
            errorWidget: (_, _, _) => Container(
              color: Colors.grey.shade200,
              child: const Icon(Icons.broken_image),
            ),
          ),
          // ALT badge
          if (img.alt.isNotEmpty)
            Positioned(
              left: 4,
              bottom: 4,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  'ALT',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
