import 'package:bluesky/app_bsky_graph_defs.dart' as graph;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:rayleigh/features/lists/list_detail_screen.dart';

/// Shows moderation lists the user has subscribed to (mute lists + block lists).
class SubscribedListsScreen extends ConsumerStatefulWidget {
  const SubscribedListsScreen({super.key});

  @override
  ConsumerState<SubscribedListsScreen> createState() =>
      _SubscribedListsScreenState();
}

class _SubscribedListsScreenState extends ConsumerState<SubscribedListsScreen> {
  List<graph.ListView> _muteLists = [];
  List<graph.ListView> _blockLists = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final muteResp = await bsky.graph.getListMutes(limit: 50);
      final blockResp = await bsky.graph.getListBlocks(limit: 50);
      if (mounted) {
        setState(() {
          _muteLists = muteResp.data.lists;
          _blockLists = blockResp.data.lists;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Subscribed Lists')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : (_muteLists.isEmpty && _blockLists.isEmpty)
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AlfTokens.spaceLg),
                    child: Text(
                      'No subscribed moderation lists',
                      style: AlfTypography.textMd
                          .copyWith(color: palette.textLight),
                    ),
                  ),
                )
              : ListView(
                  children: [
                    if (_muteLists.isNotEmpty) ...[
                      _SectionHeader(title: 'Mute Lists', palette: palette),
                      for (final list in _muteLists)
                        _ListTile(
                          list: list,
                          type: 'Mute',
                          palette: palette,
                          onTap: () => _openList(list),
                          onUnsubscribe: () => _unsubscribeMute(list),
                        ),
                    ],
                    if (_blockLists.isNotEmpty) ...[
                      _SectionHeader(title: 'Block Lists', palette: palette),
                      for (final list in _blockLists)
                        _ListTile(
                          list: list,
                          type: 'Block',
                          palette: palette,
                          onTap: () => _openList(list),
                          onUnsubscribe: () => _unsubscribeBlock(list),
                        ),
                    ],
                  ],
                ),
    );
  }

  void _openList(graph.ListView list) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ListDetailScreen(listUri: list.uri),
    ));
  }

  Future<void> _unsubscribeMute(graph.ListView list) async {
    try {
      final bsky = ref.read(blueskyProvider);
      await bsky.graph.unmuteActorList(list: list.uri);
      setState(() => _muteLists.remove(list));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unsubscribed from mute list')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e')),
        );
      }
    }
  }

  Future<void> _unsubscribeBlock(graph.ListView list) async {
    try {
      final bsky = ref.read(blueskyProvider);
      // Block lists use listBlock records to subscribe. Unsubscribing requires
      // deleting the listblock record.
      final viewer = list.viewer;
      if (viewer != null && viewer.blocked != null) {
        await bsky.graph.listblock.delete(rkey: viewer.blocked!.rkey);
      }
      setState(() => _blockLists.remove(list));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unsubscribed from block list')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e')),
        );
      }
    }
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.palette});
  final String title;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AlfTokens.spaceLg,
        AlfTokens.spaceLg,
        AlfTokens.spaceLg,
        AlfTokens.spaceSm,
      ),
      child: Text(
        title,
        style: AlfTypography.textSmBold.copyWith(color: palette.textLight),
      ),
    );
  }
}

class _ListTile extends StatelessWidget {
  const _ListTile({
    required this.list,
    required this.type,
    required this.palette,
    required this.onTap,
    required this.onUnsubscribe,
  });

  final graph.ListView list;
  final String type;
  final AppPalette palette;
  final VoidCallback onTap;
  final VoidCallback onUnsubscribe;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: CircleAvatar(
        backgroundImage: list.avatar != null
            ? CachedNetworkImageProvider(list.avatar!)
            : null,
        child: list.avatar == null
            ? const Icon(Icons.list, size: 20)
            : null,
      ),
      title: Text(
        list.name,
        style: AlfTypography.textSm.copyWith(color: palette.text),
      ),
      subtitle: Text(
        'by @${list.creator.handle}',
        style: AlfTypography.textXs.copyWith(color: palette.textLight),
      ),
      trailing: TextButton(
        onPressed: onUnsubscribe,
        child: Text(
          'Unsubscribe',
          style: AlfTypography.textXs.copyWith(color: AlfColors.red3),
        ),
      ),
      onTap: onTap,
    );
  }
}
