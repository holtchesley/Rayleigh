import 'package:atproto/com_atproto_repo_strongref.dart';
import 'package:atproto_core/atproto_core.dart';
import 'package:bluesky/app_bsky_feed_defs.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/session/session_provider.dart';

/// Tracks optimistic overrides for post interactions (likes, reposts).
///
/// Keyed by post URI string. Widgets merge these overrides with the
/// original PostView data to reflect immediate user actions.
final postInteractionsProvider =
    NotifierProvider<PostInteractionsNotifier, Map<String, PostInteraction>>(
  PostInteractionsNotifier.new,
);

class PostInteraction {
  const PostInteraction({
    this.liked,
    this.likeUri,
    this.likeCountDelta = 0,
    this.reposted,
    this.repostUri,
    this.repostCountDelta = 0,
    this.bookmarked,
  });

  final bool? liked;
  final AtUri? likeUri;
  final int likeCountDelta;
  final bool? reposted;
  final AtUri? repostUri;
  final int repostCountDelta;
  final bool? bookmarked;

  PostInteraction copyWith({
    bool? liked,
    AtUri? likeUri,
    bool clearLikeUri = false,
    int? likeCountDelta,
    bool? reposted,
    AtUri? repostUri,
    bool clearRepostUri = false,
    int? repostCountDelta,
    bool? bookmarked,
  }) {
    return PostInteraction(
      liked: liked ?? this.liked,
      likeUri: clearLikeUri ? null : (likeUri ?? this.likeUri),
      likeCountDelta: likeCountDelta ?? this.likeCountDelta,
      reposted: reposted ?? this.reposted,
      repostUri: clearRepostUri ? null : (repostUri ?? this.repostUri),
      repostCountDelta: repostCountDelta ?? this.repostCountDelta,
      bookmarked: bookmarked ?? this.bookmarked,
    );
  }
}

class PostInteractionsNotifier extends Notifier<Map<String, PostInteraction>> {
  @override
  Map<String, PostInteraction> build() => {};

  /// Toggle like on a post. Optimistically updates state immediately.
  Future<void> toggleLike(PostView post) async {
    HapticFeedback.lightImpact();
    final key = post.uri.toString();
    final current = state[key];
    final wasLiked = current?.liked ?? post.viewer?.hasLike == true;
    final existingLikeUri = current?.likeUri ?? post.viewer?.like;

    // Optimistic update.
    final prevDelta = current?.likeCountDelta ?? 0;
    if (wasLiked) {
      state = {
        ...state,
        key: (current ?? const PostInteraction()).copyWith(
          liked: false,
          clearLikeUri: true,
          likeCountDelta: prevDelta - 1,
        ),
      };
    } else {
      state = {
        ...state,
        key: (current ?? const PostInteraction()).copyWith(
          liked: true,
          likeCountDelta: prevDelta + 1,
        ),
      };
    }

    try {
      final bsky = ref.read(blueskyProvider);
      if (wasLiked && existingLikeUri != null) {
        await bsky.feed.like.delete(rkey: existingLikeUri.rkey);
      } else if (!wasLiked) {
        final resp = await bsky.feed.like.create(
          subject: RepoStrongRef(uri: post.uri, cid: post.cid),
        );
        // Store the real like URI for future unlike.
        final updated = state[key];
        if (updated != null) {
          state = {
            ...state,
            key: updated.copyWith(likeUri: resp.data.uri),
          };
        }
      }
    } catch (_) {
      // Revert on failure.
      final reverted = state[key];
      if (reverted != null) {
        final revertDelta = reverted.likeCountDelta;
        state = {
          ...state,
          key: reverted.copyWith(
            liked: wasLiked,
            likeUri: existingLikeUri,
            likeCountDelta: wasLiked ? revertDelta + 1 : revertDelta - 1,
          ),
        };
      }
    }
  }

  /// Toggle repost on a post. Optimistically updates state immediately.
  Future<void> toggleRepost(PostView post) async {
    HapticFeedback.lightImpact();
    final key = post.uri.toString();
    final current = state[key];
    final wasReposted = current?.reposted ?? post.viewer?.hasRepost == true;
    final existingRepostUri = current?.repostUri ?? post.viewer?.repost;

    // Optimistic update.
    final prevDelta = current?.repostCountDelta ?? 0;
    if (wasReposted) {
      state = {
        ...state,
        key: (current ?? const PostInteraction()).copyWith(
          reposted: false,
          clearRepostUri: true,
          repostCountDelta: prevDelta - 1,
        ),
      };
    } else {
      state = {
        ...state,
        key: (current ?? const PostInteraction()).copyWith(
          reposted: true,
          repostCountDelta: prevDelta + 1,
        ),
      };
    }

    try {
      final bsky = ref.read(blueskyProvider);
      if (wasReposted && existingRepostUri != null) {
        await bsky.feed.repost.delete(rkey: existingRepostUri.rkey);
      } else if (!wasReposted) {
        final resp = await bsky.feed.repost.create(
          subject: RepoStrongRef(uri: post.uri, cid: post.cid),
        );
        final updated = state[key];
        if (updated != null) {
          state = {
            ...state,
            key: updated.copyWith(repostUri: resp.data.uri),
          };
        }
      }
    } catch (_) {
      // Revert on failure.
      final reverted = state[key];
      if (reverted != null) {
        final revertDelta = reverted.repostCountDelta;
        state = {
          ...state,
          key: reverted.copyWith(
            reposted: wasReposted,
            repostUri: existingRepostUri,
            repostCountDelta: wasReposted ? revertDelta + 1 : revertDelta - 1,
          ),
        };
      }
    }
  }

  /// Toggle bookmark on a post. Optimistically updates state immediately.
  Future<void> toggleBookmark(PostView post) async {
    HapticFeedback.lightImpact();
    final key = post.uri.toString();
    final current = state[key];
    final wasBookmarked =
        current?.bookmarked ?? post.viewer?.isBookmarked == true;

    // Optimistic update.
    state = {
      ...state,
      key: (current ?? const PostInteraction()).copyWith(
        bookmarked: !wasBookmarked,
      ),
    };

    try {
      final bsky = ref.read(blueskyProvider);
      if (wasBookmarked) {
        await bsky.bookmark.deleteBookmark(uri: post.uri);
      } else {
        await bsky.bookmark.createBookmark(uri: post.uri, cid: post.cid);
      }
    } catch (_) {
      // Revert on failure.
      state = {
        ...state,
        key: (state[key] ?? const PostInteraction()).copyWith(
          bookmarked: wasBookmarked,
        ),
      };
    }
  }
}

/// Helpers to merge interaction overrides with original post data.
extension PostInteractionMerge on PostView {
  bool isLiked(PostInteraction? override) =>
      override?.liked ?? viewer?.hasLike == true;

  bool isReposted(PostInteraction? override) =>
      override?.reposted ?? viewer?.hasRepost == true;

  bool isBookmarked(PostInteraction? override) =>
      override?.bookmarked ?? viewer?.isBookmarked == true;

  int effectiveLikeCount(PostInteraction? override) =>
      (likeCount ?? 0) + (override?.likeCountDelta ?? 0);

  int effectiveRepostCount(PostInteraction? override) =>
      (repostCount ?? 0) + (override?.repostCountDelta ?? 0);
}
