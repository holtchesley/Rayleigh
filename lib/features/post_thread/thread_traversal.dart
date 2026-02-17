import 'package:atproto_core/atproto_core.dart';
import 'package:bluesky/app_bsky_feed_defs.dart';
import 'package:bluesky/app_bsky_unspecced_getpostthreadv2.dart' as v2;

import 'models/thread_item.dart';

/// Flattens a V2 thread API response (flat list with depths) into annotated
/// [ThreadItem]s ready for rendering in a ListView.
List<ThreadItem> flattenThreadV2(
  List<v2.ThreadItem> thread, {
  ThreadViewMode viewMode = ThreadViewMode.linear,
}) {
  final raw = <_RawEntry>[];

  for (var i = 0; i < thread.length; i++) {
    final item = thread[i];
    final value = item.value;
    final depth = item.depth;

    // Skip blocked/not-found replies and their entire sub-branches.
    if (depth > 0 &&
        (value.isThreadItemBlocked || value.isThreadItemNotFound)) {
      while (i + 1 < thread.length && thread[i + 1].depth > depth) {
        i++;
      }
      continue;
    }

    if (value.isThreadItemPost) {
      final postData = value.threadItemPost!;

      // Determine isLastSibling for tree view indent lines.
      bool isLastSibling = true;
      if (depth > 0) {
        for (var j = i + 1; j < thread.length; j++) {
          if (thread[j].depth < depth) break;
          if (thread[j].depth == depth) {
            isLastSibling = false;
            break;
          }
        }
      }

      raw.add(_RawPostEntry(
        post: postData.post,
        depth: depth,
        isLastSibling: isLastSibling,
        hasMoreParents: postData.moreParents,
      ));

      // Add read-more if this post has unreturned replies.
      if (postData.moreReplies > 0) {
        final nextDepth =
            i + 1 < thread.length ? thread[i + 1].depth : null;
        final hasLoadedChildren = nextDepth != null && nextDepth > depth;
        if (!hasLoadedChildren) {
          raw.add(_RawReadMoreEntry(
            uri: item.uri,
            count: postData.moreReplies,
            depth: depth + 1,
          ));
        }
      }
    } else if (value.isThreadItemBlocked) {
      // Blocked parent or anchor (depth <= 0).
      raw.add(_RawBlockedEntry(uri: item.uri, depth: depth));
    } else if (value.isThreadItemNotFound) {
      // Not-found parent or anchor (depth <= 0).
      raw.add(_RawNotFoundEntry(uri: item.uri, depth: depth));
    }
    // Skip threadItemNoUnauthenticated.
  }

  // Remove parents above the closest blocked/not-found parent.
  // Walk backward from the anchor; the first blocked parent we encounter
  // marks where to truncate — everything farther from the anchor is hidden.
  int firstVisibleIndex = 0;
  for (var i = raw.length - 1; i >= 0; i--) {
    if (raw[i].depth >= 0) continue;
    if (raw[i] is _RawBlockedEntry || raw[i] is _RawNotFoundEntry) {
      firstVisibleIndex = i;
      break;
    }
  }
  if (firstVisibleIndex > 0) {
    raw.removeRange(0, firstVisibleIndex);
  }

  return _annotateItems(raw, viewMode);
}

// ---------------------------------------------------------------------------
// Pass 2: UI annotation
// ---------------------------------------------------------------------------

List<ThreadItem> _annotateItems(List<_RawEntry> raw, ThreadViewMode mode) {
  final result = <ThreadItem>[];

  for (var i = 0; i < raw.length; i++) {
    final entry = raw[i];
    final isAnchor = entry.depth == 0 && entry is _RawPostEntry;

    final nextDepth = i + 1 < raw.length ? raw[i + 1].depth : null;
    final prevDepth = i > 0 ? raw[i - 1].depth : null;

    // Show parent reply line if there's a post above at a lesser or equal depth.
    final showParentLine =
        entry.depth != 0 || (prevDepth != null && prevDepth < 0);
    // For parents (depth < 0): always show child line to connect to next parent or anchor.
    // For replies: show child line if the next item is at same or greater depth.
    final showChildLine = entry.depth < 0 ||
        (nextDepth != null && nextDepth >= entry.depth && !isAnchor);

    // Tree view indent calculation.
    final indent = mode == ThreadViewMode.tree
        ? (entry.depth > 0 ? entry.depth - 1 : 0)
        : 0;

    // Determine which indent lines to skip (no more siblings at that level).
    final skipped = <int>{};
    if (mode == ThreadViewMode.tree && entry is _RawPostEntry) {
      _computeSkippedIndents(raw, i, skipped);
    }

    final isLast = entry is _RawPostEntry && entry.isLastSibling;

    final ui = ThreadItemUI(
      isAnchor: isAnchor,
      showParentReplyLine: showParentLine && !isAnchor,
      showChildReplyLine: showChildLine && !isAnchor,
      indent: indent,
      isLastChild: isLast,
      skippedIndentIndices: skipped,
    );

    switch (entry) {
      case _RawPostEntry():
        result.add(ThreadItemPost(
          post: entry.post,
          depth: entry.depth,
          ui: ui,
          hasMoreParents: entry.hasMoreParents,
        ));
      case _RawNotFoundEntry():
        result.add(ThreadItemNotFound(
          uri: entry.uri,
          depth: entry.depth,
          ui: ui,
        ));
      case _RawBlockedEntry():
        result.add(ThreadItemBlocked(
          uri: entry.uri,
          depth: entry.depth,
          ui: ui,
        ));
      case _RawReadMoreEntry():
        result.add(ThreadItemReadMore(
          uri: entry.uri,
          count: entry.count,
          depth: entry.depth,
          ui: ui,
        ));
    }
  }

  return result;
}

/// For tree view: compute which indent levels have no more siblings below.
void _computeSkippedIndents(List<_RawEntry> raw, int index, Set<int> out) {
  final currentDepth = raw[index].depth;
  if (currentDepth <= 1) return;

  for (var d = 1; d < currentDepth; d++) {
    var hasMoreAtDepth = false;
    for (var j = index + 1; j < raw.length; j++) {
      if (raw[j].depth < d) break;
      if (raw[j].depth == d) {
        hasMoreAtDepth = true;
        break;
      }
    }
    if (!hasMoreAtDepth) {
      out.add(d - 1); // indent index is depth - 1
    }
  }
}

// ---------------------------------------------------------------------------
// Internal raw entry types (pre-annotation)
// ---------------------------------------------------------------------------

sealed class _RawEntry {
  _RawEntry({required this.depth});
  int depth;
}

class _RawPostEntry extends _RawEntry {
  _RawPostEntry({
    required this.post,
    required super.depth,
    this.isLastSibling = false,
    this.hasMoreParents = false,
  });

  final PostView post;
  final bool isLastSibling;
  bool hasMoreParents;
}

class _RawNotFoundEntry extends _RawEntry {
  _RawNotFoundEntry({required this.uri, required super.depth});
  final AtUri uri;
}

class _RawBlockedEntry extends _RawEntry {
  _RawBlockedEntry({required this.uri, required super.depth});
  final AtUri uri;
}

class _RawReadMoreEntry extends _RawEntry {
  _RawReadMoreEntry({
    required this.uri,
    required this.count,
    required super.depth,
  });

  final AtUri uri;
  final int count;
}
