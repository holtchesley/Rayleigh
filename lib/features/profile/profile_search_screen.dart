import 'package:bluesky/app_bsky_feed_defs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:rayleigh/shared/widgets/post_feed_item.dart';

import '../post_thread/post_thread_screen.dart';
import 'profile_screen.dart';

/// Search within a specific user's posts.
class ProfileSearchScreen extends ConsumerStatefulWidget {
  const ProfileSearchScreen({
    super.key,
    required this.actor,
    required this.handle,
  });

  final String actor;
  final String handle;

  @override
  ConsumerState<ProfileSearchScreen> createState() =>
      _ProfileSearchScreenState();
}

class _ProfileSearchScreenState extends ConsumerState<ProfileSearchScreen> {
  final _searchController = TextEditingController();
  List<PostView> _results = [];
  String? _cursor;
  bool _loading = false;
  bool _loadingMore = false;
  bool _searched = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;

    setState(() {
      _loading = true;
      _searched = true;
    });

    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.feed.searchPosts(
        q: query,
        author: widget.actor,
        limit: 25,
      );
      if (mounted) {
        setState(() {
          _results = resp.data.posts;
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
      final resp = await bsky.feed.searchPosts(
        q: _searchController.text.trim(),
        author: widget.actor,
        limit: 25,
        cursor: _cursor,
      );
      if (mounted) {
        setState(() {
          _results = [..._results, ...resp.data.posts];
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
      appBar: AppBar(
        title: TextField(
          controller: _searchController,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _search(),
          style: AlfTypography.textMd.copyWith(color: palette.text),
          decoration: InputDecoration(
            hintText: 'Search @${widget.handle}\'s posts...',
            hintStyle: AlfTypography.textMd.copyWith(color: palette.textLight),
            border: InputBorder.none,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: _search,
          ),
        ],
      ),
      body: _buildBody(palette),
    );
  }

  Widget _buildBody(AppPalette palette) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!_searched) {
      return Center(
        child: Text(
          'Search this user\'s posts',
          style: AlfTypography.textMd.copyWith(color: palette.textLight),
        ),
      );
    }
    if (_results.isEmpty) {
      return Center(
        child: Text(
          'No posts found',
          style: AlfTypography.textMd.copyWith(color: palette.textLight),
        ),
      );
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.pixels >=
            notification.metrics.maxScrollExtent - 200) {
          _loadMore();
        }
        return false;
      },
      child: ListView.builder(
        itemCount: _results.length + (_loadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == _results.length) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final post = _results[index];
          return PostFeedItem(
            feedViewPost: FeedViewPost(post: post),
            onTapPost: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => PostThreadScreen(uri: post.uri),
            )),
            onTapAuthor: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => ProfileScreen(actor: post.author.did),
            )),
          );
        },
      ),
    );
  }
}
