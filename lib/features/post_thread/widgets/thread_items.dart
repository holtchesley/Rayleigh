import 'package:bluesky/app_bsky_embed_record.dart';
import 'package:bluesky/app_bsky_embed_recordwithmedia.dart';
import 'package:bluesky/app_bsky_feed_defs.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:rayleigh/shared/providers/post_interaction_provider.dart';
import 'package:rayleigh/shared/widgets/embed/external_embed.dart';
import 'package:rayleigh/shared/widgets/embed/image_embed.dart';
import 'package:rayleigh/shared/widgets/embed/quote_embed.dart';
import 'package:rayleigh/shared/widgets/embed/video_embed.dart';
import 'package:rayleigh/shared/widgets/rich_text_renderer.dart';
import 'package:rayleigh/shared/widgets/time_elapsed.dart';
import 'package:rayleigh/shared/widgets/in_app_browser.dart';
import 'package:share_plus/share_plus.dart';

import '../../compose/compose_screen.dart';
import '../../hashtag/hashtag_feed_screen.dart';
import '../../profile/profile_screen.dart';
import '../post_thread_screen.dart';
import '../models/thread_item.dart';

// ---------------------------------------------------------------------------
// Layout constants (matching the original app)
// ---------------------------------------------------------------------------

const double _kTreeIndent = 16;
const double _kTreeAviRadius = 12; // 24px diameter
const double _kLinearAviRadius = 21; // 42px diameter
const double _kReplyLineWidth = 2;
const double _kOuterPadding = 16;

// ---------------------------------------------------------------------------
// Anchor post (focal / highlighted post at depth 0)
// ---------------------------------------------------------------------------

class ThreadItemAnchorWidget extends ConsumerWidget {
  const ThreadItemAnchorWidget({
    super.key,
    required this.post,
    required this.showParentReplyLine,
    this.onTapAuthor,
    this.onTapReply,
    this.onTapLikes,
    this.onTapReposts,
    this.onTapQuotes,
  });

  final PostView post;
  final bool showParentReplyLine;
  final VoidCallback? onTapAuthor;
  final VoidCallback? onTapReply;
  final VoidCallback? onTapLikes;
  final VoidCallback? onTapReposts;
  final VoidCallback? onTapQuotes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPaletteProvider.of(context);
    final author = post.author;
    final text = post.record['text'] as String? ?? '';

    final interactions = ref.watch(postInteractionsProvider);
    final interaction = interactions[post.uri.toString()];
    final liked = post.isLiked(interaction);
    final reposted = post.isReposted(interaction);
    final likeCount = post.effectiveLikeCount(interaction);
    final repostCount = post.effectiveRepostCount(interaction);

    return Container(
      color: palette.backgroundLight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Reply line above anchor (connecting to parent).
          if (showParentReplyLine)
            Center(
              child: Container(
                width: _kReplyLineWidth,
                height: AlfTokens.spaceSm,
                color: palette.replyLine,
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              _kOuterPadding,
              AlfTokens.spaceSm,
              _kOuterPadding,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Author row
                GestureDetector(
                  onTap: onTapAuthor,
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: _kLinearAviRadius,
                        backgroundImage: author.avatar != null
                            ? CachedNetworkImageProvider(author.avatar!)
                            : null,
                        child: author.avatar == null
                            ? const Icon(Icons.person)
                            : null,
                      ),
                      const SizedBox(width: AlfTokens.spaceSm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              author.displayName ?? author.handle,
                              style: AlfTypography.textSmBold
                                  .copyWith(color: palette.text),
                            ),
                            Text(
                              '@${author.handle}',
                              style: AlfTypography.textXs
                                  .copyWith(color: palette.textLight),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                // Post text (larger font, no truncation)
                if (text.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AlfTokens.spaceSm),
                    child: RichTextRenderer(
                      text: text,
                      facets: parseFacetsFromRecord(post.record),
                      style: AlfTypography.postTextLg
                          .copyWith(color: palette.text),
                      onMentionTap: (did) => _navigateToProfile(context, did),
                      onLinkTap: (uri) => openLink(context, uri),
                      onLinkLongPress: (uri) => Share.share(uri),
                      onTagTap: (tag) => _navigateToHashtag(context, tag),
                    ),
                  ),
                // Embeds
                if (post.embed != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AlfTokens.spaceSm),
                    child: _buildEmbed(context, post.embed!),
                  ),
                // Timestamp
                Padding(
                  padding: const EdgeInsets.only(top: AlfTokens.spaceSm),
                  child: Text(
                    _formatDate(post.indexedAt),
                    style: AlfTypography.textSm
                        .copyWith(color: palette.textLight),
                  ),
                ),
                // Engagement stats row
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: AlfTokens.spaceSm,
                  ),
                  child: Row(
                    children: [
                      _stat('Replies', post.replyCount ?? 0, palette),
                      const SizedBox(width: AlfTokens.spaceLg),
                      GestureDetector(
                        onTap: repostCount > 0 ? onTapReposts : null,
                        child: _stat('Reposts', repostCount, palette),
                      ),
                      const SizedBox(width: AlfTokens.spaceLg),
                      GestureDetector(
                        onTap: likeCount > 0 ? onTapLikes : null,
                        child: _stat('Likes', likeCount, palette),
                      ),
                      if ((post.quoteCount ?? 0) > 0) ...[
                        const SizedBox(width: AlfTokens.spaceLg),
                        GestureDetector(
                          onTap: onTapQuotes,
                          child: _stat(
                              'Quotes', post.quoteCount ?? 0, palette),
                        ),
                      ],
                    ],
                  ),
                ),
                Divider(color: palette.border, height: 1),
                // Action buttons
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: AlfTokens.spaceSm,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _actionButton(
                        Icons.chat_bubble_outline,
                        palette.postCtrl,
                        onTapReply,
                      ),
                      _actionButton(
                        Icons.repeat,
                        reposted
                            ? AlfColors.lightPositive500
                            : palette.postCtrl,
                        () => ref
                            .read(postInteractionsProvider.notifier)
                            .toggleRepost(post),
                      ),
                      _actionButton(
                        liked ? Icons.favorite : Icons.favorite_border,
                        liked ? AlfColors.like : palette.postCtrl,
                        () => ref
                            .read(postInteractionsProvider.notifier)
                            .toggleLike(post),
                      ),
                      _actionButton(
                        Icons.format_quote,
                        palette.postCtrl,
                        () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => ComposeScreen(quotePost: post),
                        )),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(color: palette.border, height: 1),
        ],
      ),
    );
  }

  Widget _stat(String label, int count, AppPalette palette) {
    return Row(
      children: [
        Text(
          count.toString(),
          style: AlfTypography.textSmBold.copyWith(color: palette.text),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: AlfTypography.textSm.copyWith(color: palette.textLight),
        ),
      ],
    );
  }

  Widget _actionButton(IconData icon, Color color, VoidCallback? onTap) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Icon(icon, size: 22, color: color),
      ),
    );
  }

  static String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    return '${local.hour}:${local.minute.toString().padLeft(2, '0')}'
        ' · ${local.day}/${local.month}/${local.year}';
  }
}

// ---------------------------------------------------------------------------
// Linear reply post (parent or reply with vertical reply lines)
// ---------------------------------------------------------------------------

class ThreadItemPostWidget extends ConsumerWidget {
  const ThreadItemPostWidget({
    super.key,
    required this.item,
    this.onTap,
    this.onTapAuthor,
  });

  final ThreadItemPost item;
  final VoidCallback? onTap;
  final VoidCallback? onTapAuthor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPaletteProvider.of(context);
    final post = item.post;
    final author = post.author;
    final text = post.record['text'] as String? ?? '';

    final interactions = ref.watch(postInteractionsProvider);
    final interaction = interactions[post.uri.toString()];
    final liked = post.isLiked(interaction);
    final reposted = post.isReposted(interaction);
    final likeCount = post.effectiveLikeCount(interaction);
    final repostCount = post.effectiveRepostCount(interaction);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: _kOuterPadding),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Avatar column with reply lines
            SizedBox(
              width: _kLinearAviRadius * 2,
              child: Column(
                children: [
                  // Reply line above avatar
                  if (item.ui.showParentReplyLine)
                    Container(
                      width: _kReplyLineWidth,
                      height: AlfTokens.spaceSm,
                      color: palette.replyLine,
                    ),
                  // Avatar
                  GestureDetector(
                    onTap: onTapAuthor,
                    child: CircleAvatar(
                      radius: _kLinearAviRadius,
                      backgroundImage: author.avatar != null
                          ? CachedNetworkImageProvider(author.avatar!)
                          : null,
                      child: author.avatar == null
                          ? const Icon(Icons.person, size: 20)
                          : null,
                    ),
                  ),
                  // Reply line below avatar (extends to fill remaining height)
                  if (item.ui.showChildReplyLine)
                    Expanded(
                      child: Container(
                        width: _kReplyLineWidth,
                        color: palette.replyLine,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: AlfTokens.spaceSm),
            // Post body
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(
                  top: AlfTokens.spaceSm,
                  bottom: AlfTokens.spaceSm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Author line
                    GestureDetector(
                      onTap: onTapAuthor,
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              author.displayName ?? author.handle,
                              style: AlfTypography.textSmBold
                                  .copyWith(color: palette.text),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: AlfTokens.spaceXs),
                          Flexible(
                            child: Text(
                              '@${author.handle}',
                              style: AlfTypography.textSm
                                  .copyWith(color: palette.textLight),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            ' · ${timeElapsed(post.indexedAt)}',
                            style: AlfTypography.textSm
                                .copyWith(color: palette.textLight),
                          ),
                        ],
                      ),
                    ),
                    // Text
                    if (text.isNotEmpty)
                      Padding(
                        padding:
                            const EdgeInsets.only(top: AlfTokens.spaceXs),
                        child: RichTextRenderer(
                          text: text,
                          facets: parseFacetsFromRecord(post.record),
                          style: AlfTypography.postText
                              .copyWith(color: palette.text),
                          onMentionTap: (did) =>
                              _navigateToProfile(context, did),
                          onLinkTap: (uri) => openLink(context, uri),
                          onLinkLongPress: (uri) => Share.share(uri),
                          onTagTap: (tag) =>
                              _navigateToHashtag(context, tag),
                        ),
                      ),
                    // Embeds
                    if (post.embed != null)
                      Padding(
                        padding:
                            const EdgeInsets.only(top: AlfTokens.spaceSm),
                        child: _buildEmbed(context, post.embed!),
                      ),
                    // Controls
                    Padding(
                      padding:
                          const EdgeInsets.only(top: AlfTokens.spaceSm),
                      child: Row(
                        children: [
                          _iconCount(Icons.chat_bubble_outline,
                              post.replyCount ?? 0, palette.postCtrl),
                          const SizedBox(width: AlfTokens.spaceXl),
                          _interactiveCount(
                            Icons.repeat,
                            repostCount,
                            reposted
                                ? AlfColors.lightPositive500
                                : palette.postCtrl,
                            () => ref
                                .read(postInteractionsProvider.notifier)
                                .toggleRepost(post),
                          ),
                          const SizedBox(width: AlfTokens.spaceXl),
                          _interactiveCount(
                            liked
                                ? Icons.favorite
                                : Icons.favorite_border,
                            likeCount,
                            liked ? AlfColors.like : palette.postCtrl,
                            () => ref
                                .read(postInteractionsProvider.notifier)
                                .toggleLike(post),
                          ),
                          const SizedBox(width: AlfTokens.spaceXl),
                          GestureDetector(
                            onTap: () =>
                                Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) =>
                                  ComposeScreen(quotePost: post),
                            )),
                            behavior: HitTestBehavior.opaque,
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 4),
                              child: Icon(
                                Icons.format_quote,
                                size: 18,
                                color: palette.postCtrl,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tree reply post (indented, smaller avatar, connector lines)
// ---------------------------------------------------------------------------

class ThreadItemTreePostWidget extends ConsumerWidget {
  const ThreadItemTreePostWidget({
    super.key,
    required this.item,
    this.onTap,
    this.onTapAuthor,
  });

  final ThreadItemPost item;
  final VoidCallback? onTap;
  final VoidCallback? onTapAuthor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPaletteProvider.of(context);
    final post = item.post;
    final author = post.author;
    final text = post.record['text'] as String? ?? '';
    final indent = item.ui.indent;

    final interactions = ref.watch(postInteractionsProvider);
    final interaction = interactions[post.uri.toString()];
    final liked = post.isLiked(interaction);
    final reposted = post.isReposted(interaction);
    final likeCount = post.effectiveLikeCount(interaction);
    final repostCount = post.effectiveRepostCount(interaction);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: _kOuterPadding),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Indent lines
            if (indent > 0)
              CustomPaint(
                painter: _IndentLinesPainter(
                  indent: indent,
                  isLastChild: item.ui.isLastChild,
                  skippedIndices: item.ui.skippedIndentIndices,
                  lineColor: palette.replyLine,
                ),
                size: Size(indent * _kTreeIndent, 0),
                child: SizedBox(width: indent * _kTreeIndent),
              ),
            // Avatar
            Padding(
              padding: const EdgeInsets.only(top: AlfTokens.spaceSm),
              child: GestureDetector(
                onTap: onTapAuthor,
                child: CircleAvatar(
                  radius: _kTreeAviRadius,
                  backgroundImage: author.avatar != null
                      ? CachedNetworkImageProvider(author.avatar!)
                      : null,
                  child: author.avatar == null
                      ? const Icon(Icons.person, size: 14)
                      : null,
                ),
              ),
            ),
            const SizedBox(width: AlfTokens.spaceXs),
            // Post body
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(
                  top: AlfTokens.spaceSm,
                  bottom: AlfTokens.spaceXs,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Author + time
                    GestureDetector(
                      onTap: onTapAuthor,
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              author.displayName ?? author.handle,
                              style: AlfTypography.textXsBold
                                  .copyWith(color: palette.text),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            ' · ${timeElapsed(post.indexedAt)}',
                            style: AlfTypography.textXs
                                .copyWith(color: palette.textLight),
                          ),
                        ],
                      ),
                    ),
                    // Text
                    if (text.isNotEmpty)
                      Padding(
                        padding:
                            const EdgeInsets.only(top: AlfTokens.spaceXs),
                        child: RichTextRenderer(
                          text: text,
                          facets: parseFacetsFromRecord(post.record),
                          style: AlfTypography.textSm
                              .copyWith(color: palette.text),
                          onMentionTap: (did) =>
                              _navigateToProfile(context, did),
                          onLinkTap: (uri) => openLink(context, uri),
                          onLinkLongPress: (uri) => Share.share(uri),
                          onTagTap: (tag) =>
                              _navigateToHashtag(context, tag),
                        ),
                      ),
                    // Embeds
                    if (post.embed != null)
                      Padding(
                        padding:
                            const EdgeInsets.only(top: AlfTokens.spaceXs),
                        child: _buildEmbed(context, post.embed!),
                      ),
                    // Compact controls
                    Padding(
                      padding:
                          const EdgeInsets.only(top: AlfTokens.spaceXs),
                      child: Row(
                        children: [
                          _iconCount(Icons.chat_bubble_outline,
                              post.replyCount ?? 0, palette.postCtrl,
                              size: 16),
                          const SizedBox(width: AlfTokens.spaceLg),
                          _interactiveCount(
                            Icons.repeat,
                            repostCount,
                            reposted
                                ? AlfColors.lightPositive500
                                : palette.postCtrl,
                            () => ref
                                .read(postInteractionsProvider.notifier)
                                .toggleRepost(post),
                            size: 16,
                          ),
                          const SizedBox(width: AlfTokens.spaceLg),
                          _interactiveCount(
                            liked
                                ? Icons.favorite
                                : Icons.favorite_border,
                            likeCount,
                            liked ? AlfColors.like : palette.postCtrl,
                            () => ref
                                .read(postInteractionsProvider.notifier)
                                .toggleLike(post),
                            size: 16,
                          ),
                          const SizedBox(width: AlfTokens.spaceLg),
                          GestureDetector(
                            onTap: () =>
                                Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) =>
                                  ComposeScreen(quotePost: post),
                            )),
                            behavior: HitTestBehavior.opaque,
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 4),
                              child: Icon(
                                Icons.format_quote,
                                size: 16,
                                color: palette.postCtrl,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tombstone (not found / blocked)
// ---------------------------------------------------------------------------

class ThreadItemTombstoneWidget extends StatelessWidget {
  const ThreadItemTombstoneWidget({
    super.key,
    required this.message,
    required this.showParentReplyLine,
    required this.showChildReplyLine,
  });

  final String message;
  final bool showParentReplyLine;
  final bool showChildReplyLine;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _kOuterPadding),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Reply line column
          SizedBox(
            width: _kLinearAviRadius * 2,
            child: Column(
              children: [
                if (showParentReplyLine)
                  Container(
                    width: _kReplyLineWidth,
                    height: AlfTokens.spaceSm,
                    color: palette.replyLine,
                  ),
                const SizedBox(height: AlfTokens.spaceSm),
                if (showChildReplyLine)
                  Expanded(
                    child: Container(
                      width: _kReplyLineWidth,
                      color: palette.replyLine,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AlfTokens.spaceSm),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AlfTokens.spaceMd),
              child: Container(
                padding: const EdgeInsets.all(AlfTokens.spaceMd),
                decoration: BoxDecoration(
                  color: palette.backgroundLight,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: palette.border),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, size: 16, color: palette.textLight),
                    const SizedBox(width: AlfTokens.spaceSm),
                    Expanded(
                      child: Text(
                        message,
                        style: AlfTypography.textSm
                            .copyWith(color: palette.textLight),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Read more link
// ---------------------------------------------------------------------------

class ThreadItemReadMoreWidget extends StatelessWidget {
  const ThreadItemReadMoreWidget({
    super.key,
    required this.item,
    required this.isTreeView,
    this.onTap,
  });

  final ThreadItemReadMore item;
  final bool isTreeView;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);
    final indent = isTreeView ? item.ui.indent : 0;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: _kOuterPadding,
          vertical: AlfTokens.spaceSm,
        ),
        child: Row(
          children: [
            if (indent > 0) SizedBox(width: indent * _kTreeIndent),
            if (!isTreeView) const SizedBox(width: _kLinearAviRadius * 2 + AlfTokens.spaceSm),
            Icon(Icons.subdirectory_arrow_right,
                size: 16, color: palette.link),
            const SizedBox(width: AlfTokens.spaceXs),
            Text(
              item.count == 1
                  ? 'Read 1 more reply'
                  : 'Read ${item.count} more replies',
              style: AlfTypography.textSm.copyWith(color: palette.link),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Indent lines painter for tree view
// ---------------------------------------------------------------------------

class _IndentLinesPainter extends CustomPainter {
  _IndentLinesPainter({
    required this.indent,
    required this.isLastChild,
    required this.skippedIndices,
    required this.lineColor,
  });

  final int indent;
  final bool isLastChild;
  final Set<int> skippedIndices;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = _kReplyLineWidth
      ..style = PaintingStyle.stroke;

    // Draw vertical lines for each indent level.
    for (var i = 0; i < indent; i++) {
      if (skippedIndices.contains(i)) continue;

      final x = (i + 0.5) * _kTreeIndent;

      if (i == indent - 1) {
        // Innermost level: draw L-shaped connector.
        final midY = size.height / 2;
        // Vertical line from top to mid.
        canvas.drawLine(
          Offset(x, 0),
          Offset(x, isLastChild ? midY : size.height),
          paint,
        );
        // Horizontal line from mid to right edge.
        canvas.drawLine(
          Offset(x, midY),
          Offset(size.width, midY),
          paint,
        );
      } else {
        // Outer levels: full vertical line.
        canvas.drawLine(
          Offset(x, 0),
          Offset(x, size.height),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_IndentLinesPainter old) =>
      indent != old.indent ||
      isLastChild != old.isLastChild ||
      skippedIndices != old.skippedIndices ||
      lineColor != old.lineColor;
}

// ---------------------------------------------------------------------------
// Shared helpers
// ---------------------------------------------------------------------------

void _navigateToQuotedPost(BuildContext context, EmbedRecordView view) {
  final record = view.record;
  if (record.isEmbedRecordViewRecord) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) =>
          PostThreadScreen(uri: record.embedRecordViewRecord!.uri),
    ));
  }
}

Widget _buildEmbed(BuildContext context, UPostViewEmbed embed) {
  if (embed.isEmbedImagesView) {
    return ImageEmbed(images: embed.embedImagesView!.images);
  }
  if (embed.isEmbedExternalView) {
    return ExternalEmbed(view: embed.embedExternalView!);
  }
  if (embed.isEmbedVideoView) {
    return VideoEmbed(view: embed.embedVideoView!);
  }
  if (embed.isEmbedRecordView) {
    return QuoteEmbed(
      view: embed.embedRecordView!,
      onTap: () => _navigateToQuotedPost(context, embed.embedRecordView!),
    );
  }
  if (embed.isEmbedRecordWithMediaView) {
    final withMedia = embed.embedRecordWithMediaView!;
    return Column(
      children: [
        if (withMedia.media.isEmbedImagesView)
          ImageEmbed(images: withMedia.media.embedImagesView!.images),
        if (withMedia.media.isEmbedExternalView)
          ExternalEmbed(view: withMedia.media.embedExternalView!),
        if (withMedia.media.isEmbedVideoView)
          VideoEmbed(view: withMedia.media.embedVideoView!),
        const SizedBox(height: AlfTokens.spaceSm),
        QuoteEmbed(
          view: withMedia.record,
          onTap: () => _navigateToQuotedPost(context, withMedia.record),
        ),
      ],
    );
  }
  return const SizedBox.shrink();
}

Widget _iconCount(IconData icon, int count, Color color, {double size = 18}) {
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: size, color: color),
      if (count > 0)
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Text(
            _compactNumber(count),
            style: AlfTypography.textXs.copyWith(color: color),
          ),
        ),
    ],
  );
}

Widget _interactiveCount(
  IconData icon,
  int count,
  Color color,
  VoidCallback? onTap, {
  double size = 18,
}) {
  return GestureDetector(
    onTap: onTap,
    behavior: HitTestBehavior.opaque,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: _iconCount(icon, count, color, size: size),
    ),
  );
}

String _compactNumber(int n) {
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
  return n.toString();
}

void _navigateToProfile(BuildContext context, String did) {
  Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => ProfileScreen(actor: did)),
  );
}

void _navigateToHashtag(BuildContext context, String tag) {
  Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => HashtagFeedScreen(tag: tag)),
  );
}
