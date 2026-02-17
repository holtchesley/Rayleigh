import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

import '../../profile/profile_screen.dart';

class MutedAccountsScreen extends ConsumerStatefulWidget {
  const MutedAccountsScreen({super.key});

  @override
  ConsumerState<MutedAccountsScreen> createState() =>
      _MutedAccountsScreenState();
}

class _MutedAccountsScreenState extends ConsumerState<MutedAccountsScreen> {
  List<ProfileView> _muted = [];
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
      final resp = await bsky.graph.getMutes(limit: 50);
      if (mounted) {
        setState(() {
          _muted = resp.data.mutes;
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
      final resp = await bsky.graph.getMutes(limit: 50, cursor: _cursor);
      if (mounted) {
        setState(() {
          _muted = [..._muted, ...resp.data.mutes];
          _cursor = resp.data.cursor;
          _loadingMore = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _unmute(int index) async {
    final profile = _muted[index];
    setState(() => _muted.removeAt(index));
    try {
      final bsky = ref.read(blueskyProvider);
      await bsky.graph.unmuteActor(actor: profile.did);
    } catch (_) {
      // Re-add on failure.
      if (mounted) setState(() => _muted.insert(index, profile));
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
      appBar: AppBar(title: const Text('Muted accounts')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _muted.isEmpty
              ? Center(
                  child: Text(
                    'No muted accounts',
                    style: AlfTypography.textMd
                        .copyWith(color: palette.textLight),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    controller: _scrollController,
                    itemCount: _muted.length + (_loadingMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _muted.length) {
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      final profile = _muted[index];
                      return _ModerationAccountTile(
                        profile: profile,
                        palette: palette,
                        actionLabel: 'Unmute',
                        onAction: () => _unmute(index),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                ProfileScreen(actor: profile.did),
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}

class _ModerationAccountTile extends StatelessWidget {
  const _ModerationAccountTile({
    required this.profile,
    required this.palette,
    required this.actionLabel,
    this.onAction,
    this.onTap,
  });

  final ProfileView profile;
  final AppPalette palette;
  final String actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AlfTokens.spaceLg,
          vertical: AlfTokens.spaceSm,
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundImage: profile.avatar != null
                  ? CachedNetworkImageProvider(profile.avatar!)
                  : null,
              child: profile.avatar == null
                  ? const Icon(Icons.person, size: 20)
                  : null,
            ),
            const SizedBox(width: AlfTokens.spaceMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profile.displayName ?? profile.handle,
                    style: AlfTypography.textSmBold
                        .copyWith(color: palette.text),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '@${profile.handle}',
                    style: AlfTypography.textXs
                        .copyWith(color: palette.textLight),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: onAction,
              child: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
  }
}
