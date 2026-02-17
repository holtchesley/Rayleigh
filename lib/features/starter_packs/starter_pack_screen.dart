import 'package:atproto_core/atproto_core.dart';
import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:bluesky/app_bsky_feed_defs.dart';
import 'package:bluesky/app_bsky_graph_defs.dart' hide ListView;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:rayleigh/features/profile/profile_screen.dart';

/// Displays a starter pack with its members and feeds.
class StarterPackScreen extends ConsumerStatefulWidget {
  const StarterPackScreen({super.key, required this.uri});

  final AtUri uri;

  @override
  ConsumerState<StarterPackScreen> createState() => _StarterPackScreenState();
}

class _StarterPackScreenState extends ConsumerState<StarterPackScreen> {
  StarterPackView? _pack;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.graph.getStarterPack(starterPack: widget.uri);
      if (mounted) {
        setState(() {
          _pack = resp.data.starterPack;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Starter Pack')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.error_outline,
                          size: 48, color: palette.textLight),
                      const SizedBox(height: 16),
                      Text(
                        'Failed to load starter pack',
                        style: AlfTypography.textMd
                            .copyWith(color: palette.textLight),
                      ),
                      const SizedBox(height: 8),
                      TextButton(onPressed: _load, child: const Text('Retry')),
                    ],
                  ),
                )
              : _buildContent(palette),
    );
  }

  Widget _buildContent(AppPalette palette) {
    final pack = _pack!;
    final name = pack.record['name'] as String? ?? 'Starter Pack';
    final description = pack.record['description'] as String?;
    final members = pack.listItemsSample ?? [];
    final feeds = pack.feeds ?? [];

    return ListView(
      children: [
        // Header
        Padding(
          padding: const EdgeInsets.all(AlfTokens.spaceLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Pack icon + name
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0A7AFF), Color(0xFF59B9FF)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
                    ),
                    child: const Icon(Icons.backpack_outlined,
                        color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: AlfTokens.spaceMd),
                  Expanded(
                    child: Text(
                      name,
                      style:
                          AlfTypography.titleLg.copyWith(color: palette.text),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AlfTokens.spaceMd),
              // Creator
              GestureDetector(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) =>
                      ProfileScreen(actor: pack.creator.did),
                )),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 14,
                      backgroundImage: pack.creator.avatar != null
                          ? CachedNetworkImageProvider(pack.creator.avatar!)
                          : null,
                      child: pack.creator.avatar == null
                          ? const Icon(Icons.person, size: 14)
                          : null,
                    ),
                    const SizedBox(width: AlfTokens.spaceSm),
                    Text(
                      'by ${pack.creator.displayName ?? pack.creator.handle}',
                      style: AlfTypography.textSm
                          .copyWith(color: palette.textLight),
                    ),
                  ],
                ),
              ),
              if (description != null && description.isNotEmpty) ...[
                const SizedBox(height: AlfTokens.spaceMd),
                Text(
                  description,
                  style: AlfTypography.textMd.copyWith(color: palette.text),
                ),
              ],
              // Stats
              if (pack.joinedAllTimeCount != null &&
                  pack.joinedAllTimeCount! > 0) ...[
                const SizedBox(height: AlfTokens.spaceSm),
                Text(
                  '${pack.joinedAllTimeCount} people have used this starter pack',
                  style: AlfTypography.textXs
                      .copyWith(color: palette.textLight),
                ),
              ],
            ],
          ),
        ),
        const Divider(),
        // Members section
        if (members.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AlfTokens.spaceLg,
              AlfTokens.spaceMd,
              AlfTokens.spaceLg,
              AlfTokens.spaceSm,
            ),
            child: Text(
              'People (${pack.list?.listItemCount ?? members.length})',
              style: AlfTypography.textSmBold.copyWith(color: palette.text),
            ),
          ),
          ...members.map((item) => _MemberTile(
                profile: item.subject,
                palette: palette,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) =>
                      ProfileScreen(actor: item.subject.did),
                )),
              )),
          const Divider(),
        ],
        // Feeds section
        if (feeds.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AlfTokens.spaceLg,
              AlfTokens.spaceMd,
              AlfTokens.spaceLg,
              AlfTokens.spaceSm,
            ),
            child: Text(
              'Feeds (${feeds.length})',
              style: AlfTypography.textSmBold.copyWith(color: palette.text),
            ),
          ),
          ...feeds.map((feed) => _FeedTile(
                feed: feed,
                palette: palette,
              )),
        ],
      ],
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({
    required this.profile,
    required this.palette,
    this.onTap,
  });

  final ProfileView profile;
  final AppPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: CircleAvatar(
        radius: 22,
        backgroundImage: profile.avatar != null
            ? CachedNetworkImageProvider(profile.avatar!)
            : null,
        child: profile.avatar == null ? const Icon(Icons.person) : null,
      ),
      title: Text(
        profile.displayName ?? profile.handle,
        style: AlfTypography.textSmBold.copyWith(color: palette.text),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '@${profile.handle}',
        style: AlfTypography.textXs.copyWith(color: palette.textLight),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      onTap: onTap,
      dense: true,
    );
  }
}

class _FeedTile extends StatelessWidget {
  const _FeedTile({
    required this.feed,
    required this.palette,
  });

  final GeneratorView feed;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AlfColors.brandBlue.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
        ),
        child: feed.avatar != null
            ? ClipRRect(
                borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
                child: CachedNetworkImage(
                  imageUrl: feed.avatar!,
                  width: 40,
                  height: 40,
                  fit: BoxFit.cover,
                ),
              )
            : const Icon(Icons.rss_feed, color: AlfColors.brandBlue),
      ),
      title: Text(
        feed.displayName,
        style: AlfTypography.textSmBold.copyWith(color: palette.text),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        'by ${feed.creator.displayName ?? feed.creator.handle}',
        style: AlfTypography.textXs.copyWith(color: palette.textLight),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Text(
        '${feed.likeCount ?? 0} likes',
        style: AlfTypography.textXs.copyWith(color: palette.textLight),
      ),
      dense: true,
    );
  }
}
