import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:bluesky/app_bsky_feed_defs.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:rayleigh/features/profile/profile_screen.dart';

class DiscoverFeedsScreen extends ConsumerStatefulWidget {
  const DiscoverFeedsScreen({super.key});

  @override
  ConsumerState<DiscoverFeedsScreen> createState() =>
      _DiscoverFeedsScreenState();
}

class _DiscoverFeedsScreenState extends ConsumerState<DiscoverFeedsScreen> {
  List<GeneratorView> _feeds = [];
  String? _cursor;
  bool _loading = true;
  bool _loadingMore = false;
  Set<String> _savedFeedUris = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final bsky = ref.read(blueskyProvider);

      // Load suggested feeds and saved feed uris in parallel.
      final suggestedFuture = bsky.feed.getSuggestedFeeds(limit: 30);
      final prefsFuture = bsky.actor.getPreferences();

      final suggested = await suggestedFuture;
      final prefs = await prefsFuture;

      // Extract saved feed URIs from preferences.
      final savedUris = <String>{};
      for (final pref in prefs.data.preferences) {
        if (pref.isSavedFeedsPrefV2) {
          for (final item in pref.savedFeedsPrefV2!.items) {
            savedUris.add(item.value);
          }
        } else if (pref.isSavedFeedsPref) {
          for (final uri in pref.savedFeedsPref!.saved) {
            savedUris.add(uri.toString());
          }
          for (final uri in pref.savedFeedsPref!.pinned) {
            savedUris.add(uri.toString());
          }
        }
      }

      if (mounted) {
        setState(() {
          _feeds = suggested.data.feeds;
          _cursor = suggested.data.cursor;
          _savedFeedUris = savedUris;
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
      final resp =
          await bsky.feed.getSuggestedFeeds(limit: 30, cursor: _cursor);
      if (mounted) {
        setState(() {
          _feeds = [..._feeds, ...resp.data.feeds];
          _cursor = resp.data.cursor;
          _loadingMore = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _toggleSaveFeed(GeneratorView feed) async {
    final uri = feed.uri.toString();
    final isSaved = _savedFeedUris.contains(uri);

    try {
      final bsky = ref.read(blueskyProvider);
      final prefs = await bsky.actor.getPreferences();

      // Find or create savedFeedsPrefV2.
      final allPrefs = List<UPreferences>.from(prefs.data.preferences);
      int v2Index = allPrefs.indexWhere((p) => p.isSavedFeedsPrefV2);

      List<SavedFeed> items;
      if (v2Index >= 0) {
        items = List<SavedFeed>.from(
            allPrefs[v2Index].savedFeedsPrefV2!.items);
      } else {
        items = [];
      }

      if (isSaved) {
        items.removeWhere((item) => item.value == uri);
        setState(() => _savedFeedUris.remove(uri));
      } else {
        items.add(SavedFeed(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          type: SavedFeedType.knownValue(data: KnownSavedFeedType.feed),
          value: uri,
          pinned: false,
        ));
        setState(() => _savedFeedUris.add(uri));
      }

      final newPref = UPreferences.savedFeedsPrefV2(
        data: SavedFeedsPrefV2(items: items),
      );

      if (v2Index >= 0) {
        allPrefs[v2Index] = newPref;
      } else {
        allPrefs.add(newPref);
      }

      await bsky.actor.putPreferences(preferences: allPrefs);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isSaved
                ? 'Removed ${feed.displayName}'
                : 'Saved ${feed.displayName}'),
          ),
        );
      }
    } catch (e) {
      // Revert optimistic update.
      setState(() {
        if (isSaved) {
          _savedFeedUris.add(uri);
        } else {
          _savedFeedUris.remove(uri);
        }
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Discover Feeds')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _feeds.isEmpty
              ? Center(
                  child: Text(
                    'No feeds found',
                    style: AlfTypography.textMd
                        .copyWith(color: palette.textLight),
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
                    itemCount:
                        _feeds.length + (_loadingMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _feeds.length) {
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(
                              child: CircularProgressIndicator()),
                        );
                      }
                      final feed = _feeds[index];
                      final isSaved = _savedFeedUris
                          .contains(feed.uri.toString());
                      return _FeedCard(
                        feed: feed,
                        palette: palette,
                        isSaved: isSaved,
                        onToggleSave: () => _toggleSaveFeed(feed),
                        onTapCreator: () =>
                            Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) =>
                              ProfileScreen(actor: feed.creator.did),
                        )),
                      );
                    },
                  ),
                ),
    );
  }
}

class _FeedCard extends StatelessWidget {
  const _FeedCard({
    required this.feed,
    required this.palette,
    required this.isSaved,
    this.onToggleSave,
    this.onTapCreator,
  });

  final GeneratorView feed;
  final AppPalette palette;
  final bool isSaved;
  final VoidCallback? onToggleSave;
  final VoidCallback? onTapCreator;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AlfTokens.spaceLg,
        vertical: AlfTokens.spaceSm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Feed avatar
          ClipRRect(
            borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
            child: feed.avatar != null
                ? CachedNetworkImage(
                    imageUrl: feed.avatar!,
                    width: 44,
                    height: 44,
                    fit: BoxFit.cover,
                  )
                : Container(
                    width: 44,
                    height: 44,
                    color: palette.backgroundLight,
                    child: Icon(Icons.rss_feed, color: palette.icon),
                  ),
          ),
          const SizedBox(width: AlfTokens.spaceMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  feed.displayName,
                  style: AlfTypography.textSmBold
                      .copyWith(color: palette.text),
                ),
                GestureDetector(
                  onTap: onTapCreator,
                  child: Text(
                    'by @${feed.creator.handle}',
                    style: AlfTypography.textXs
                        .copyWith(color: palette.textLight),
                  ),
                ),
                if (feed.description != null &&
                    feed.description!.isNotEmpty) ...[
                  const SizedBox(height: AlfTokens.spaceXs),
                  Text(
                    feed.description!,
                    style: AlfTypography.textXs
                        .copyWith(color: palette.text),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: AlfTokens.spaceXs),
                Text(
                  '${feed.likeCount ?? 0} likes',
                  style: AlfTypography.textXs
                      .copyWith(color: palette.textLight),
                ),
              ],
            ),
          ),
          const SizedBox(width: AlfTokens.spaceSm),
          IconButton(
            onPressed: onToggleSave,
            icon: Icon(
              isSaved ? Icons.bookmark : Icons.bookmark_border,
              color: isSaved ? AlfColors.brandBlue : palette.icon,
            ),
          ),
        ],
      ),
    );
  }
}
