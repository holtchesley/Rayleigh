import 'package:atproto_core/atproto_core.dart' show AtUri;
import 'package:bluesky/app_bsky_feed_defs.dart' hide ReplyRef;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:rayleigh/shared/widgets/post_feed_item.dart';

/// Screen showing all posts that quoted a specific post.
class PostQuotesScreen extends ConsumerStatefulWidget {
  const PostQuotesScreen({
    super.key,
    required this.postUri,
  });

  final AtUri postUri;

  @override
  ConsumerState<PostQuotesScreen> createState() => _PostQuotesScreenState();
}

class _PostQuotesScreenState extends ConsumerState<PostQuotesScreen> {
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
      final resp = await bsky.feed.getQuotes(
        uri: widget.postUri,
        limit: 25,
      );
      if (mounted) {
        setState(() {
          _posts = resp.data.posts;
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
      final resp = await bsky.feed.getQuotes(
        uri: widget.postUri,
        limit: 25,
        cursor: _cursor,
      );
      if (mounted) {
        setState(() {
          _posts = [..._posts, ...resp.data.posts];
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
      appBar: AppBar(title: const Text('Quotes')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _posts.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AlfTokens.spaceLg),
                    child: Text(
                      'No quotes yet',
                      style: AlfTypography.textMd
                          .copyWith(color: palette.textLight),
                    ),
                  ),
                )
              : NotificationListener<ScrollNotification>(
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
                      return PostFeedItem(feedViewPost: FeedViewPost(post: _posts[index]));
                    },
                  ),
                ),
    );
  }
}
