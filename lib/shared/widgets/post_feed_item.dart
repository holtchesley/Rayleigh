import 'package:bluesky/app_bsky_actor_defs.dart';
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
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/features/settings/moderation/report_dialog.dart';
import 'package:rayleigh/shared/providers/content_label_prefs_provider.dart';
import 'package:rayleigh/shared/providers/post_interaction_provider.dart';
import 'package:rayleigh/shared/widgets/embed/external_embed.dart';
import 'package:rayleigh/shared/widgets/embed/image_embed.dart';
import 'package:rayleigh/shared/widgets/embed/quote_embed.dart';
import 'package:rayleigh/shared/widgets/embed/video_embed.dart';
import 'package:rayleigh/features/post_thread/post_thread_screen.dart';
import 'package:rayleigh/shared/widgets/moderation/moderation_details_dialog.dart';
import 'package:rayleigh/shared/widgets/moderation/post_alerts.dart';
import 'package:rayleigh/shared/widgets/moderation/post_hider.dart';
import 'package:rayleigh/shared/widgets/rich_text_renderer.dart';
import 'package:rayleigh/shared/widgets/time_elapsed.dart';
import 'package:rayleigh/shared/widgets/live_status_badge.dart';
import 'package:rayleigh/shared/widgets/verification_badge.dart';
import 'package:rayleigh/shared/widgets/in_app_browser.dart';
import 'package:share_plus/share_plus.dart';

import '../../features/compose/compose_screen.dart';
import '../../features/hashtag/hashtag_feed_screen.dart';
import '../../features/profile/profile_screen.dart';

/// The core post card rendered in feeds.
class PostFeedItem extends ConsumerWidget {
  const PostFeedItem({
    super.key,
    required this.feedViewPost,
    this.onTapPost,
    this.onTapAuthor,
    this.hideReplyIndicator = false,
    this.showParentReplyLine = false,
  });

  final FeedViewPost feedViewPost;
  final VoidCallback? onTapPost;
  final VoidCallback? onTapAuthor;

  /// When true, suppress the "Reply to @handle" indicator (used when parent
  /// context posts are rendered above this item by the caller).
  final bool hideReplyIndicator;

  /// When true, show a reply line above the avatar connecting to a parent post.
  final bool showParentReplyLine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPaletteProvider.of(context);
    final post = feedViewPost.post;
    final author = post.author;
    final record = post.record;
    final text = record['text'] as String? ?? '';
    final reason = feedViewPost.reason;
    final replyParent = feedViewPost.reply?.parent;

    final interactions = ref.watch(postInteractionsProvider);
    final interaction = interactions[post.uri.toString()];

    // Evaluate moderation for this post.
    final modPrefs = ref.watch(contentLabelPrefsProvider);
    final moderation = evaluateModeration(post.labels, modPrefs);

    // Completely filter hidden posts.
    if (moderation.shouldFilter) {
      return const SizedBox.shrink();
    }

    // Build the post content that may be blurred.
    Widget postContent = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Author line
        _AuthorLine(
          author: author,
          indexedAt: post.indexedAt,
          palette: palette,
          onTap: onTapAuthor,
        ),
        // Post alerts (moderation pills)
        if (moderation.causes.isNotEmpty)
          PostAlerts(
            moderation: moderation,
            onTapCause: (cause) => showModerationDetailsDialog(
              context: context,
              cause: cause,
            ),
          ),
        // Text
        if (text.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AlfTokens.spaceXs),
            child: RichTextRenderer(
              text: text,
              facets: parseFacetsFromRecord(record),
              style: AlfTypography.postText.copyWith(
                color: palette.text,
              ),
              onMentionTap: (did) =>
                  Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => ProfileScreen(actor: did),
              )),
              onLinkTap: (uri) => openLink(context, uri),
              onLinkLongPress: (uri) => Share.share(uri),
              onTagTap: (tag) =>
                  Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => HashtagFeedScreen(tag: tag),
              )),
            ),
          ),
        // Embeds
        if (post.embed != null)
          Padding(
            padding: const EdgeInsets.only(top: AlfTokens.spaceSm),
            child: _buildEmbed(context, post.embed!),
          ),
        // Controls (counts + interactions)
        Padding(
          padding: const EdgeInsets.only(top: AlfTokens.spaceSm),
          child: _PostControls(
            post: post,
            interaction: interaction,
            palette: palette,
            onLike: () => ref
                .read(postInteractionsProvider.notifier)
                .toggleLike(post),
            onRepost: () => ref
                .read(postInteractionsProvider.notifier)
                .toggleRepost(post),
            onQuote: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => ComposeScreen(quotePost: post),
            )),
            onBookmark: () => ref
                .read(postInteractionsProvider.notifier)
                .toggleBookmark(post),
            onMore: () => _showPostMenu(context, ref, post),
          ),
        ),
      ],
    );

    // Wrap with PostHider if content should be blurred.
    if (moderation.shouldBlur) {
      postContent = PostHider(
        moderation: moderation,
        child: postContent,
      );
    }

    return InkWell(
      onTap: onTapPost,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AlfTokens.spaceLg,
          vertical: AlfTokens.spaceSm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Repost reason
            if (reason != null && reason.isReasonRepost)
              _RepostBanner(
                reason: reason.reasonRepost!,
                palette: palette,
              ),
            // Reply-to indicator (hidden when parent context is rendered above)
            if (!hideReplyIndicator &&
                replyParent != null &&
                replyParent.isPostView)
              _ReplyToIndicator(
                parentAuthor: replyParent.postView!.author,
                palette: palette,
              ),
            // Main post content
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Avatar column with optional reply line
                Column(
                  children: [
                    if (showParentReplyLine)
                      Container(
                        width: 2,
                        height: AlfTokens.spaceSm,
                        color: palette.replyLine,
                      ),
                    GestureDetector(
                      onTap: onTapAuthor,
                      child: CircleAvatar(
                        radius: 21,
                        backgroundImage: author.avatar != null
                            ? CachedNetworkImageProvider(author.avatar!)
                            : null,
                        child: author.avatar == null
                            ? const Icon(Icons.person, size: 20)
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: AlfTokens.spaceSm),
                // Post body
                Expanded(child: postContent),
              ],
            ),
            const SizedBox(height: AlfTokens.spaceXs),
            Divider(color: palette.border),
          ],
        ),
      ),
    );
  }

  void _showPostMenu(BuildContext context, WidgetRef ref, PostView post) {
    final session = ref.read(sessionProvider).value;
    final isOwnPost = session != null && session.did == post.author.did;

    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        final palette = AppPaletteProvider.of(ctx);
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isOwnPost)
                ListTile(
                  leading: Icon(Icons.push_pin_outlined, color: palette.icon),
                  title: const Text('Pin to profile'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await _pinPost(context, ref, post);
                  },
                ),
              if (!isOwnPost)
                ListTile(
                  leading:
                      Icon(Icons.volume_off_outlined, color: palette.icon),
                  title: Text('Mute @${post.author.handle}'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    try {
                      final bsky = ref.read(blueskyProvider);
                      await bsky.graph.muteActor(actor: post.author.did);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Muted @${post.author.handle}'),
                          ),
                        );
                      }
                    } catch (_) {}
                  },
                ),
              if (!isOwnPost)
                ListTile(
                  leading: Icon(Icons.block, color: palette.icon),
                  title: Text('Block @${post.author.handle}'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    try {
                      final bsky = ref.read(blueskyProvider);
                      await bsky.graph.block.create(
                          subject: post.author.did);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content:
                                Text('Blocked @${post.author.handle}'),
                          ),
                        );
                      }
                    } catch (_) {}
                  },
                ),
              ListTile(
                leading: Icon(Icons.flag_outlined, color: palette.icon),
                title: const Text('Report post'),
                onTap: () {
                  Navigator.pop(ctx);
                  showReportPostDialog(
                    context: context,
                    ref: ref,
                    post: post,
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pinPost(
      BuildContext context, WidgetRef ref, PostView post) async {
    try {
      final bsky = ref.read(blueskyProvider);
      final session = ref.read(sessionProvider).value!;

      // Get the current profile record.
      final getResp = await bsky.atproto.repo.getRecord(
        repo: session.did,
        collection: 'app.bsky.actor.profile',
        rkey: 'self',
      );
      final record = Map<String, dynamic>.from(getResp.data.value);

      // Toggle pin: if already pinned to this post, unpin; otherwise pin.
      final existingPin = record['pinnedPost'] as Map<String, dynamic>?;
      final isAlreadyPinned =
          existingPin != null && existingPin['uri'] == post.uri.toString();

      if (isAlreadyPinned) {
        record.remove('pinnedPost');
      } else {
        record['pinnedPost'] = {
          'uri': post.uri.toString(),
          'cid': post.cid,
        };
      }

      // Put the updated profile record.
      await bsky.atproto.repo.putRecord(
        repo: session.did,
        collection: 'app.bsky.actor.profile',
        rkey: 'self',
        record: record,
      );

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                isAlreadyPinned ? 'Unpinned from profile' : 'Pinned to profile'),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to pin post: $e')),
        );
      }
    }
  }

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
}

class _RepostBanner extends StatelessWidget {
  const _RepostBanner({required this.reason, required this.palette});
  final ReasonRepost reason;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 50, bottom: AlfTokens.spaceXs),
      child: Row(
        children: [
          Icon(Icons.repeat, size: 14, color: palette.textVeryLight),
          const SizedBox(width: AlfTokens.spaceXs),
          Text(
            'Reposted by ${reason.by.displayName ?? reason.by.handle}',
            style: AlfTypography.textXs.copyWith(
              color: palette.textVeryLight,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReplyToIndicator extends StatelessWidget {
  const _ReplyToIndicator({required this.parentAuthor, required this.palette});
  final ProfileViewBasic parentAuthor;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 50, bottom: AlfTokens.spaceXs),
      child: Text(
        'Reply to @${parentAuthor.handle}',
        style: AlfTypography.textXs.copyWith(color: palette.textVeryLight),
      ),
    );
  }
}

/// Compact parent post card shown above a reply in the feed to provide
/// thread context. Shows avatar, author, truncated text, and a reply line.
class ParentContextPost extends StatelessWidget {
  const ParentContextPost({
    super.key,
    required this.post,
    this.showTopLine = false,
    this.onTap,
  });

  final PostView post;

  /// Show a reply line above the avatar (connecting to a prior parent).
  final bool showTopLine;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);
    final author = post.author;
    final text = post.record['text'] as String? ?? '';

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AlfTokens.spaceLg),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Avatar + reply lines — fixed 42px wide to align with
              // the main post's 21-radius avatar column.
              SizedBox(
                width: 42,
                child: Column(
                  children: [
                    if (showTopLine)
                      Container(
                        width: 2,
                        height: AlfTokens.spaceSm,
                        color: palette.replyLine,
                      ),
                    GestureDetector(
                      onTap: onTap,
                      child: CircleAvatar(
                        radius: 16,
                        backgroundImage: author.avatar != null
                            ? CachedNetworkImageProvider(author.avatar!)
                            : null,
                        child: author.avatar == null
                            ? const Icon(Icons.person, size: 16)
                            : null,
                      ),
                    ),
                    // Reply line below connecting to next post
                    Expanded(
                      child: Container(
                        width: 2,
                        color: palette.replyLine,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AlfTokens.spaceSm),
              // Post content
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(
                    top: AlfTokens.spaceXs,
                    bottom: AlfTokens.spaceXs,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Author line
                      Row(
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
                              style: AlfTypography.textXs
                                  .copyWith(color: palette.textLight),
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
                      if (text.isNotEmpty)
                        Padding(
                          padding:
                              const EdgeInsets.only(top: AlfTokens.spaceXs),
                          child: Text(
                            text,
                            style: AlfTypography.textSm
                                .copyWith(color: palette.text),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AuthorLine extends StatelessWidget {
  const _AuthorLine({
    required this.author,
    required this.indexedAt,
    required this.palette,
    this.onTap,
  });

  final ProfileViewBasic author;
  final DateTime indexedAt;
  final AppPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Row(
        children: [
          if (author.displayName != null && author.displayName!.isNotEmpty)
            Flexible(
              child: Text(
                author.displayName!,
                style: AlfTypography.textSmBold.copyWith(color: palette.text),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          VerificationBadge(verification: author.verification),
          LiveStatusBadge(status: author.status, compact: true),
          const SizedBox(width: AlfTokens.spaceXs),
          Flexible(
            child: Text(
              '@${author.handle}',
              style: AlfTypography.textSm.copyWith(color: palette.textLight),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            ' · ${timeElapsed(indexedAt)}',
            style: AlfTypography.textSm.copyWith(color: palette.textLight),
          ),
        ],
      ),
    );
  }
}

class _PostControls extends StatelessWidget {
  const _PostControls({
    required this.post,
    required this.interaction,
    required this.palette,
    this.onLike,
    this.onRepost,
    this.onQuote,
    this.onBookmark,
    this.onMore,
  });

  final PostView post;
  final PostInteraction? interaction;
  final AppPalette palette;
  final VoidCallback? onLike;
  final VoidCallback? onRepost;
  final VoidCallback? onQuote;
  final VoidCallback? onBookmark;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final liked = post.isLiked(interaction);
    final reposted = post.isReposted(interaction);
    final bookmarked = post.isBookmarked(interaction);
    final likeCount = post.effectiveLikeCount(interaction);
    final repostCount = post.effectiveRepostCount(interaction);

    return Row(
      children: [
        _control(
          Icons.chat_bubble_outline,
          post.replyCount ?? 0,
          palette.postCtrl,
        ),
        const SizedBox(width: AlfTokens.spaceXl),
        _interactiveControl(
          reposted ? Icons.repeat : Icons.repeat,
          repostCount,
          reposted ? AlfColors.lightPositive500 : palette.postCtrl,
          onRepost,
        ),
        const SizedBox(width: AlfTokens.spaceXl),
        _interactiveControl(
          liked ? Icons.favorite : Icons.favorite_border,
          likeCount,
          liked ? AlfColors.like : palette.postCtrl,
          onLike,
        ),
        const SizedBox(width: AlfTokens.spaceXl),
        GestureDetector(
          onTap: onQuote,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Icon(
              Icons.format_quote,
              size: 18,
              color: palette.postCtrl,
            ),
          ),
        ),
        const Spacer(),
        GestureDetector(
          onTap: onBookmark,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Icon(
              bookmarked ? Icons.bookmark : Icons.bookmark_border,
              size: 18,
              color: bookmarked ? AlfColors.brandBlue : palette.postCtrl,
            ),
          ),
        ),
        const SizedBox(width: AlfTokens.spaceMd),
        GestureDetector(
          onTap: onMore,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Icon(Icons.more_horiz, size: 18, color: palette.postCtrl),
          ),
        ),
      ],
    );
  }

  Widget _control(IconData icon, int count, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: color),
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

  Widget _interactiveControl(
    IconData icon,
    int count,
    Color color,
    VoidCallback? onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: _control(icon, count, color),
      ),
    );
  }

  static String _compactNumber(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return n.toString();
  }
}
