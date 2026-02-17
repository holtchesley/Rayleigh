import 'package:bluesky/app_bsky_bookmark_defs.dart';
import 'package:bluesky/app_bsky_feed_defs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:rayleigh/shared/widgets/post_feed_item.dart';

import '../post_thread/post_thread_screen.dart';
import '../profile/profile_screen.dart';

class BookmarksScreen extends ConsumerStatefulWidget {
  const BookmarksScreen({super.key});

  @override
  ConsumerState<BookmarksScreen> createState() => _BookmarksScreenState();
}

class _BookmarksScreenState extends ConsumerState<BookmarksScreen> {
  List<PostView> _posts = [];
  String? _cursor;
  bool _loading = true;
  bool _loadingMore = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.bookmark.getBookmarks(limit: 25);
      if (mounted) {
        setState(() {
          _posts = resp.data.bookmarks
              .where((b) => b.item.isPostView)
              .map((b) => b.item.postView!)
              .toList();
          _cursor = resp.data.cursor;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _cursor == null) return;
    setState(() => _loadingMore = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.bookmark.getBookmarks(
        limit: 25,
        cursor: _cursor,
      );
      if (mounted) {
        setState(() {
          _posts = [
            ..._posts,
            ...resp.data.bookmarks
                .where((b) => b.item.isPostView)
                .map((b) => b.item.postView!)
          ];
          _cursor = resp.data.cursor;
          _loadingMore = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Bookmarks')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _posts.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.bookmark_border,
                          size: 48, color: palette.textLight),
                      const SizedBox(height: 16),
                      Text(
                        'No bookmarks yet',
                        style: AlfTypography.textMd
                            .copyWith(color: palette.textLight),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Save posts to find them later',
                        style: AlfTypography.textSm
                            .copyWith(color: palette.textVeryLight),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: NotificationListener<ScrollNotification>(
                    onNotification: (notification) {
                      if (notification.metrics.pixels >=
                          notification.metrics.maxScrollExtent - 200) {
                        _loadMore();
                      }
                      return false;
                    },
                    child: ListView.builder(
                      itemCount: _posts.length + (_loadingMore ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == _posts.length) {
                          return const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        final post = _posts[index];
                        return PostFeedItem(
                          feedViewPost: FeedViewPost(post: post),
                          onTapPost: () =>
                              Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) =>
                                PostThreadScreen(uri: post.uri),
                          )),
                          onTapAuthor: () =>
                              Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) =>
                                ProfileScreen(actor: post.author.did),
                          )),
                        );
                      },
                    ),
                  ),
                ),
    );
  }
}
