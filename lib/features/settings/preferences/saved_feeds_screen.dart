import 'package:atproto_core/atproto_core.dart' show AtUri;
import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:bluesky/app_bsky_feed_defs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

/// Screen to manage pinned and saved feeds (reorder, remove).
class SavedFeedsScreen extends ConsumerStatefulWidget {
  const SavedFeedsScreen({super.key});

  @override
  ConsumerState<SavedFeedsScreen> createState() => _SavedFeedsScreenState();
}

class _SavedFeedsScreenState extends ConsumerState<SavedFeedsScreen> {
  bool _loading = true;
  bool _saving = false;
  List<_FeedEntry> _pinnedFeeds = [];
  List<_FeedEntry> _savedFeeds = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final prefs = await bsky.actor.getPreferences();

      final pinned = <String>[];
      final saved = <String>[];

      for (final pref in prefs.data.preferences) {
        if (pref.isSavedFeedsPrefV2) {
          final sfPref = pref.savedFeedsPrefV2!;
          for (final item in sfPref.items) {
            if (item.pinned) {
              pinned.add(item.value);
            } else {
              saved.add(item.value);
            }
          }
        }
      }

      // Resolve feed generator info for display.
      final allUris = [...pinned, ...saved]
          .where((u) => u.startsWith('at://'))
          .toList();

      Map<String, GeneratorView> generatorMap = {};
      if (allUris.isNotEmpty) {
        try {
          final genResp = await bsky.feed.getFeedGenerators(
            feeds: allUris.map((u) => AtUri(u)).toList(),
          );
          for (final gen in genResp.data.feeds) {
            generatorMap[gen.uri.toString()] = gen;
          }
        } catch (_) {}
      }

      if (mounted) {
        setState(() {
          _pinnedFeeds = pinned.map((uri) {
            final gen = generatorMap[uri];
            return _FeedEntry(
              uri: uri,
              displayName: gen?.displayName ?? _extractName(uri),
              description: gen?.description,
            );
          }).toList();
          _savedFeeds = saved.map((uri) {
            final gen = generatorMap[uri];
            return _FeedEntry(
              uri: uri,
              displayName: gen?.displayName ?? _extractName(uri),
              description: gen?.description,
            );
          }).toList();
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _extractName(String uri) {
    // Extract a readable name from the AT URI.
    final parts = uri.split('/');
    return parts.isNotEmpty ? parts.last : uri;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final prefs = await bsky.actor.getPreferences();

      // Rebuild preferences, replacing the saved feeds pref.
      final updatedPrefs = <UPreferences>[];
      for (final pref in prefs.data.preferences) {
        if (!pref.isSavedFeedsPrefV2) {
          updatedPrefs.add(pref);
        }
      }

      final items = <SavedFeed>[];
      for (final feed in _pinnedFeeds) {
        items.add(SavedFeed(
          id: feed.uri.hashCode.toString(),
          type: SavedFeedType.knownValue(data: KnownSavedFeedType.feed),
          value: feed.uri,
          pinned: true,
        ));
      }
      for (final feed in _savedFeeds) {
        items.add(SavedFeed(
          id: feed.uri.hashCode.toString(),
          type: SavedFeedType.knownValue(data: KnownSavedFeedType.feed),
          value: feed.uri,
          pinned: false,
        ));
      }

      updatedPrefs.add(UPreferences.savedFeedsPrefV2(
        data: SavedFeedsPrefV2(items: items),
      ));

      await bsky.actor.putPreferences(preferences: updatedPrefs);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Feeds saved')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _removePinned(int index) {
    setState(() {
      final removed = _pinnedFeeds.removeAt(index);
      _savedFeeds.add(removed);
    });
  }

  void _removeSaved(int index) {
    setState(() {
      _savedFeeds.removeAt(index);
    });
  }

  void _pinSaved(int index) {
    setState(() {
      final removed = _savedFeeds.removeAt(index);
      _pinnedFeeds.add(removed);
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved Feeds'),
        actions: [
          if (_saving)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            TextButton(
              onPressed: _save,
              child: const Text('Save'),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                // Pinned feeds (reorderable).
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AlfTokens.spaceLg,
                    AlfTokens.spaceLg,
                    AlfTokens.spaceLg,
                    AlfTokens.spaceSm,
                  ),
                  child: Text(
                    'PINNED FEEDS',
                    style: AlfTypography.textXs.copyWith(
                      color: palette.textLight,
                      letterSpacing: 1,
                    ),
                  ),
                ),
                if (_pinnedFeeds.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(AlfTokens.spaceLg),
                    child: Text(
                      'No pinned feeds',
                      style: AlfTypography.textSm
                          .copyWith(color: palette.textLight),
                    ),
                  ),
                ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _pinnedFeeds.length,
                  onReorder: (oldIndex, newIndex) {
                    setState(() {
                      if (newIndex > oldIndex) newIndex--;
                      final item = _pinnedFeeds.removeAt(oldIndex);
                      _pinnedFeeds.insert(newIndex, item);
                    });
                  },
                  itemBuilder: (context, index) {
                    final feed = _pinnedFeeds[index];
                    return ListTile(
                      key: ValueKey(feed.uri),
                      leading: Icon(Icons.drag_handle,
                          color: palette.textLight),
                      title: Text(
                        feed.displayName,
                        style: AlfTypography.textSm
                            .copyWith(color: palette.text),
                      ),
                      trailing: IconButton(
                        icon: Icon(Icons.remove_circle_outline,
                            color: AlfColors.red3),
                        onPressed: () => _removePinned(index),
                      ),
                      dense: true,
                    );
                  },
                ),
                Divider(color: palette.border),

                // Saved (non-pinned) feeds.
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AlfTokens.spaceLg,
                    AlfTokens.spaceLg,
                    AlfTokens.spaceLg,
                    AlfTokens.spaceSm,
                  ),
                  child: Text(
                    'SAVED FEEDS',
                    style: AlfTypography.textXs.copyWith(
                      color: palette.textLight,
                      letterSpacing: 1,
                    ),
                  ),
                ),
                if (_savedFeeds.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(AlfTokens.spaceLg),
                    child: Text(
                      'No saved feeds',
                      style: AlfTypography.textSm
                          .copyWith(color: palette.textLight),
                    ),
                  ),
                for (var i = 0; i < _savedFeeds.length; i++)
                  ListTile(
                    title: Text(
                      _savedFeeds[i].displayName,
                      style: AlfTypography.textSm
                          .copyWith(color: palette.text),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: Icon(Icons.push_pin_outlined,
                              color: palette.icon),
                          onPressed: () => _pinSaved(i),
                          tooltip: 'Pin',
                        ),
                        IconButton(
                          icon: Icon(Icons.delete_outline,
                              color: AlfColors.red3),
                          onPressed: () => _removeSaved(i),
                          tooltip: 'Remove',
                        ),
                      ],
                    ),
                    dense: true,
                  ),
              ],
            ),
    );
  }
}

class _FeedEntry {
  _FeedEntry({
    required this.uri,
    required this.displayName,
    this.description,
  });

  final String uri;
  final String displayName;
  final String? description;
}
