import 'package:atproto_core/atproto_core.dart';
import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:bluesky/app_bsky_feed_getlikes.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

import '../profile/profile_screen.dart';

class LikedByScreen extends ConsumerStatefulWidget {
  const LikedByScreen({super.key, required this.uri});

  final AtUri uri;

  @override
  ConsumerState<LikedByScreen> createState() => _LikedByScreenState();
}

class _LikedByScreenState extends ConsumerState<LikedByScreen> {
  List<Like> _likes = [];
  String? _cursor;
  bool _loading = true;
  bool _loadingMore = false;

  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _load();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      _loadMore();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.feed.getLikes(uri: widget.uri, limit: 50);
      if (mounted) {
        setState(() {
          _likes = resp.data.likes;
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
      final resp = await bsky.feed.getLikes(
        uri: widget.uri,
        limit: 50,
        cursor: _cursor,
      );
      if (mounted) {
        setState(() {
          _likes = [..._likes, ...resp.data.likes];
          _cursor = resp.data.cursor;
          _loadingMore = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Liked by')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _likes.isEmpty
              ? Center(
                  child: Text(
                    'No likes yet',
                    style: AlfTypography.textMd
                        .copyWith(color: palette.textLight),
                  ),
                )
              : ListView.builder(
                  controller: _scrollController,
                  itemCount: _likes.length + (_loadingMore ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == _likes.length) {
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    return _UserTile(
                      actor: _likes[index].actor,
                      palette: palette,
                      onTap: () {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) =>
                              ProfileScreen(actor: _likes[index].actor.did),
                        ));
                      },
                    );
                  },
                ),
    );
  }
}

class _UserTile extends StatelessWidget {
  const _UserTile({
    required this.actor,
    required this.palette,
    this.onTap,
  });

  final ProfileView actor;
  final AppPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        radius: 21,
        backgroundImage: actor.avatar != null
            ? CachedNetworkImageProvider(actor.avatar!)
            : null,
        child: actor.avatar == null ? const Icon(Icons.person) : null,
      ),
      title: Text(
        actor.displayName ?? actor.handle,
        style: AlfTypography.textSmBold.copyWith(color: palette.text),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '@${actor.handle}',
        style: AlfTypography.textXs.copyWith(color: palette.textLight),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
