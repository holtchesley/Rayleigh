import 'package:bluesky/app_bsky_graph_defs.dart' hide ListView;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

import 'create_starter_pack_screen.dart';
import 'starter_pack_screen.dart';

/// Lists all starter packs created by a given actor.
class ActorStarterPacksScreen extends ConsumerStatefulWidget {
  const ActorStarterPacksScreen({
    super.key,
    required this.actor,
    this.actorName,
  });

  final String actor;
  final String? actorName;

  @override
  ConsumerState<ActorStarterPacksScreen> createState() =>
      _ActorStarterPacksScreenState();
}

class _ActorStarterPacksScreenState
    extends ConsumerState<ActorStarterPacksScreen> {
  List<StarterPackViewBasic> _packs = [];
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
      final resp = await bsky.graph.getActorStarterPacks(
        actor: widget.actor,
        limit: 25,
      );
      if (mounted) {
        setState(() {
          _packs = resp.data.starterPacks;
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
      final resp = await bsky.graph.getActorStarterPacks(
        actor: widget.actor,
        limit: 25,
        cursor: _cursor,
      );
      if (mounted) {
        setState(() {
          _packs = [..._packs, ...resp.data.starterPacks];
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
    final title =
        widget.actorName != null ? "${widget.actorName}'s Starter Packs" : 'Starter Packs';

    final session = ref.watch(sessionProvider).value;
    final isOwnProfile = session != null && session.did == widget.actor;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      floatingActionButton: isOwnProfile
          ? FloatingActionButton(
              onPressed: () async {
                final created = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => const CreateStarterPackScreen(),
                  ),
                );
                if (created == true) _load();
              },
              backgroundColor: AlfColors.brandBlue,
              child: const Icon(Icons.add, color: Colors.white),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _packs.isEmpty
              ? Center(
                  child: Text(
                    'No starter packs',
                    style: AlfTypography.textMd
                        .copyWith(color: palette.textLight),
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
                      itemCount: _packs.length + (_loadingMore ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == _packs.length) {
                          return const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        final pack = _packs[index];
                        return _StarterPackCard(
                          pack: pack,
                          palette: palette,
                          onTap: () =>
                              Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) =>
                                StarterPackScreen(uri: pack.uri),
                          )),
                        );
                      },
                    ),
                  ),
                ),
    );
  }
}

class _StarterPackCard extends StatelessWidget {
  const _StarterPackCard({
    required this.pack,
    required this.palette,
    this.onTap,
  });

  final StarterPackViewBasic pack;
  final AppPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final name = pack.record['name'] as String? ?? 'Starter Pack';
    final description = pack.record['description'] as String?;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AlfTokens.spaceLg,
          vertical: AlfTokens.spaceMd,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Pack icon
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0A7AFF), Color(0xFF59B9FF)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
              ),
              child: const Icon(Icons.backpack_outlined,
                  color: Colors.white, size: 24),
            ),
            const SizedBox(width: AlfTokens.spaceMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: AlfTypography.textSmBold
                        .copyWith(color: palette.text),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'by ${pack.creator.displayName ?? pack.creator.handle}',
                    style: AlfTypography.textXs
                        .copyWith(color: palette.textLight),
                  ),
                  if (description != null && description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: AlfTypography.textSm
                          .copyWith(color: palette.text),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  if (pack.joinedAllTimeCount != null &&
                      pack.joinedAllTimeCount! >= 50) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.people_outline,
                            size: 14, color: palette.textLight),
                        const SizedBox(width: 4),
                        Text(
                          '${pack.joinedAllTimeCount} joined',
                          style: AlfTypography.textXs
                              .copyWith(color: palette.textLight),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: palette.textLight),
          ],
        ),
      ),
    );
  }
}
