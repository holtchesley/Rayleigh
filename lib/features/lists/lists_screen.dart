import 'package:bluesky/app_bsky_graph_defs.dart' as graph;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

import 'list_detail_screen.dart';

class ListsScreen extends ConsumerStatefulWidget {
  const ListsScreen({super.key, required this.actor});

  final String actor;

  @override
  ConsumerState<ListsScreen> createState() => _ListsScreenState();
}

class _ListsScreenState extends ConsumerState<ListsScreen> {
  List<graph.ListView> _lists = [];
  String? _cursor;
  bool _loading = true;
  bool _loadingMore = false;

  bool get _isOwnProfile {
    final session = ref.read(sessionProvider).value;
    return session != null && session.did == widget.actor;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.graph.getLists(actor: widget.actor, limit: 30);
      if (mounted) {
        setState(() {
          _lists = resp.data.lists;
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
      final resp = await bsky.graph.getLists(
        actor: widget.actor,
        limit: 30,
        cursor: _cursor,
      );
      if (mounted) {
        setState(() {
          _lists = [..._lists, ...resp.data.lists];
          _cursor = resp.data.cursor;
          _loadingMore = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _createList() async {
    final result =
        await showDialog<(String, String, graph.KnownListPurpose)?>(
      context: context,
      builder: (ctx) => const _CreateListDialog(),
    );
    if (result == null) return;

    final (name, description, purpose) = result;
    try {
      final bsky = ref.read(blueskyProvider);
      await bsky.graph.list.create(
        name: name,
        description: description.isNotEmpty ? description : null,
        purpose: graph.ListPurpose.knownValue(data: purpose),
      );
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to create list: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lists'),
        actions: [
          if (_isOwnProfile)
            IconButton(
              icon: const Icon(Icons.add),
              onPressed: _createList,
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
    if (_lists.isEmpty) {
      return Center(
        child: Text(
          'No lists yet',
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
      child: RefreshIndicator(
        onRefresh: _load,
        child: _buildListView(palette),
      ),
    );
  }

  Widget _buildListView(AppPalette palette) {
    // Using explicit Flutter ListView.builder (not graph.ListView).
    return ListView.builder(
      itemCount: _lists.length + (_loadingMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _lists.length) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final list = _lists[index];
        return _ListCard(
          list: list,
          palette: palette,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => ListDetailScreen(listUri: list.uri),
          )),
        );
      },
    );
  }
}

class _ListCard extends StatelessWidget {
  const _ListCard({
    required this.list,
    required this.palette,
    this.onTap,
  });

  final graph.ListView list;
  final AppPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final purposeLabel =
        list.purpose.knownValue == graph.KnownListPurpose.appBskyGraphDefsModlist
            ? 'Moderation'
            : list.purpose.knownValue ==
                    graph.KnownListPurpose.appBskyGraphDefsCuratelist
                ? 'Curation'
                : 'Reference';

    return ListTile(
      leading: list.avatar != null
          ? CircleAvatar(
              backgroundImage: CachedNetworkImageProvider(list.avatar!),
            )
          : CircleAvatar(
              backgroundColor: palette.backgroundLight,
              child: Icon(Icons.list, color: palette.icon),
            ),
      title: Text(
        list.name,
        style: AlfTypography.textSmBold.copyWith(color: palette.text),
      ),
      subtitle: Text(
        '$purposeLabel · ${list.listItemCount ?? 0} members',
        style: AlfTypography.textXs.copyWith(color: palette.textLight),
      ),
      onTap: onTap,
    );
  }
}

class _CreateListDialog extends StatefulWidget {
  const _CreateListDialog();

  @override
  State<_CreateListDialog> createState() => _CreateListDialogState();
}

class _CreateListDialogState extends State<_CreateListDialog> {
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  graph.KnownListPurpose _purpose =
      graph.KnownListPurpose.appBskyGraphDefsCuratelist;

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New List'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'My List',
              ),
              autofocus: true,
            ),
            const SizedBox(height: AlfTokens.spaceSm),
            TextField(
              controller: _descController,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
              ),
              maxLines: 2,
            ),
            const SizedBox(height: AlfTokens.spaceMd),
            DropdownButtonFormField<graph.KnownListPurpose>(
              value: _purpose,
              decoration: const InputDecoration(labelText: 'Type'),
              items: const [
                DropdownMenuItem(
                  value: graph.KnownListPurpose.appBskyGraphDefsCuratelist,
                  child: Text('Curation List'),
                ),
                DropdownMenuItem(
                  value: graph.KnownListPurpose.appBskyGraphDefsModlist,
                  child: Text('Moderation List'),
                ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _purpose = v);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            final name = _nameController.text.trim();
            if (name.isEmpty) return;
            Navigator.pop(
              context,
              (name, _descController.text.trim(), _purpose),
            );
          },
          child: const Text('Create'),
        ),
      ],
    );
  }
}
