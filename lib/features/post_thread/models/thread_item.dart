import 'package:atproto_core/atproto_core.dart';
import 'package:bluesky/app_bsky_feed_defs.dart';

/// The view mode for thread display.
enum ThreadViewMode { linear, tree }

/// Sort order for thread replies.
enum ThreadSortOrder { top, oldest, newest }

/// UI metadata computed during traversal for rendering reply lines and indents.
class ThreadItemUI {
  const ThreadItemUI({
    this.isAnchor = false,
    this.showParentReplyLine = false,
    this.showChildReplyLine = false,
    this.indent = 0,
    this.isLastChild = false,
    this.skippedIndentIndices = const {},
  });

  /// Whether this is the focal/anchor post.
  final bool isAnchor;

  /// Show a vertical reply line above this item (connecting to parent).
  final bool showParentReplyLine;

  /// Show a vertical reply line below this item (connecting to child).
  final bool showChildReplyLine;

  /// Indent level for tree view (0 = no indent, 1+ = nested).
  final int indent;

  /// Whether this is the last child in its sibling group.
  final bool isLastChild;

  /// Indent levels where vertical lines should be skipped (no more siblings).
  final Set<int> skippedIndentIndices;
}

/// A flattened thread item ready for rendering in a list view.
sealed class ThreadItem {
  const ThreadItem({required this.depth, required this.ui});

  /// Position relative to anchor: negative = parent, 0 = anchor, positive = reply.
  final int depth;

  /// Pre-computed UI rendering hints.
  final ThreadItemUI ui;
}

/// A normal post in the thread.
class ThreadItemPost extends ThreadItem {
  const ThreadItemPost({
    required this.post,
    required super.depth,
    required super.ui,
    this.hasMoreParents = false,
  });

  final PostView post;

  /// If this is the topmost parent, whether there are even more parents above.
  final bool hasMoreParents;
}

/// A post that was not found (deleted or unavailable).
class ThreadItemNotFound extends ThreadItem {
  const ThreadItemNotFound({
    required this.uri,
    required super.depth,
    required super.ui,
  });

  final AtUri uri;
}

/// A post from a blocked user.
class ThreadItemBlocked extends ThreadItem {
  const ThreadItemBlocked({
    required this.uri,
    required super.depth,
    required super.ui,
  });

  final AtUri uri;
}

/// A "read more replies" link in the thread.
class ThreadItemReadMore extends ThreadItem {
  const ThreadItemReadMore({
    required this.uri,
    required this.count,
    required super.depth,
    required super.ui,
  });

  /// URI of the post whose replies should be expanded.
  final AtUri uri;

  /// Number of additional replies available.
  final int count;
}
