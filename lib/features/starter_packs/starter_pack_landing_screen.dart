import 'package:atproto_core/atproto_core.dart' show AtUri;
import 'package:bluesky/app_bsky_actor_defs.dart';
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

/// Landing screen for a starter pack.
/// Shows pack info, members, feeds, and a "Use this starter pack" action.
class StarterPackLandingScreen extends ConsumerStatefulWidget {
  const StarterPackLandingScreen({
    super.key,
    this.uri,
    this.creator,
    this.rkey,
  }) : assert(uri != null || (creator != null && rkey != null));

  /// Direct AT URI for the starter pack.
  final AtUri? uri;

  /// Creator handle or DID (used with rkey to construct the URI).
  final String? creator;

  /// Record key (used with creator to construct the URI).
  final String? rkey;

  @override
  ConsumerState<StarterPackLandingScreen> createState() =>
      _StarterPackLandingScreenState();
}

class _StarterPackLandingScreenState
    extends ConsumerState<StarterPackLandingScreen> {
  StarterPackView? _pack;
  bool _loading = true;
  String? _error;
  bool _using = false;

  // Track per-member follow state: DID -> follow URI (null = not following).
  final Map<String, String?> _followState = {};
  final Set<String> _followLoading = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  AtUri get _resolvedUri {
    if (widget.uri != null) return widget.uri!;
    return AtUri.make(widget.creator!, 'app.bsky.graph.starterpack', widget.rkey!);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.graph.getStarterPack(starterPack: _resolvedUri);
      if (mounted) {
        final pack = resp.data.starterPack;
        // Initialize follow state from member profiles.
        final members = pack.listItemsSample ?? [];
        for (final item in members) {
          _followState[item.subject.did] =
              item.subject.viewer?.following?.toString();
        }
        setState(() {
          _pack = pack;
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

  /// Follow all members and save all feeds from this starter pack.
  Future<void> _useStarterPack() async {
    if (_using || _pack == null) return;
    setState(() => _using = true);

    try {
      final bsky = ref.read(blueskyProvider);
      final members = _pack!.listItemsSample ?? [];
      final feeds = _pack!.feeds ?? [];

      // Follow all members that aren't already followed.
      for (final item in members) {
        final existingFollow = _followState[item.subject.did];
        if (existingFollow == null) {
          try {
            final resp = await bsky.graph.follow.create(
              subject: item.subject.did,
            );
            _followState[item.subject.did] = resp.data.uri.toString();
          } catch (_) {
            // Continue with other members if one fails.
          }
        }
      }

      // Save feeds to preferences.
      if (feeds.isNotEmpty) {
        try {
          final prefsResp = await bsky.actor.getPreferences();
          final prefs = prefsResp.data.preferences;

          // Extract existing saved feed URIs.
          final savedUris = <String>{};
          for (final pref in prefs) {
            if (pref.isSavedFeedsPrefV2) {
              for (final item in pref.savedFeedsPrefV2!.items) {
                savedUris.add(item.value);
              }
            } else if (pref.isSavedFeedsPref) {
              for (final uri in pref.savedFeedsPref!.saved) {
                savedUris.add(uri.toString());
              }
            }
          }

          // Add new feed URIs that aren't already saved by updating prefs.
          final newFeedUris = feeds
              .where((f) => !savedUris.contains(f.uri.toString()))
              .toList();
          if (newFeedUris.isNotEmpty) {
            // Rebuild the saved feeds pref with added feeds.
            // This uses the preference update pattern via putPreferences.
            final updatedItems = <SavedFeed>[];
            for (final pref in prefs) {
              if (pref.isSavedFeedsPrefV2) {
                updatedItems.addAll(pref.savedFeedsPrefV2!.items);
              }
            }
            for (final feed in newFeedUris) {
              updatedItems.add(SavedFeed(
                id: feed.uri.toString(),
                type: SavedFeedType.knownValue(
                    data: KnownSavedFeedType.feed),
                value: feed.uri.toString(),
                pinned: false,
              ));
            }
            // Rebuild full prefs list, replacing the saved feeds pref.
            final newPrefs = <UPreferences>[];
            bool replacedV2 = false;
            for (final pref in prefs) {
              if (pref.isSavedFeedsPrefV2) {
                if (!replacedV2) {
                  newPrefs.add(UPreferences.savedFeedsPrefV2(
                    data: SavedFeedsPrefV2(items: updatedItems),
                  ));
                  replacedV2 = true;
                }
              } else {
                newPrefs.add(pref);
              }
            }
            if (!replacedV2 && updatedItems.isNotEmpty) {
              newPrefs.add(UPreferences.savedFeedsPrefV2(
                data: SavedFeedsPrefV2(items: updatedItems),
              ));
            }
            await bsky.actor.putPreferences(preferences: newPrefs);
          }
        } catch (_) {
          // Non-critical: feeds save failure shouldn't block success.
        }
      }

      if (mounted) {
        setState(() => _using = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Following ${members.length} members'
              '${feeds.isNotEmpty ? ' and saved ${feeds.length} feeds' : ''}',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _using = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  /// Toggle follow for a single member.
  Future<void> _toggleFollow(ProfileView profile) async {
    if (_followLoading.contains(profile.did)) return;
    setState(() => _followLoading.add(profile.did));

    try {
      final bsky = ref.read(blueskyProvider);
      final existingFollow = _followState[profile.did];

      if (existingFollow != null) {
        // Unfollow.
        final followUri = AtUri(existingFollow);
        await bsky.graph.follow.delete(rkey: followUri.rkey);
        _followState[profile.did] = null;
      } else {
        // Follow.
        final resp = await bsky.graph.follow.create(subject: profile.did);
        _followState[profile.did] = resp.data.uri.toString();
      }
    } catch (_) {
      // Silently handle follow errors.
    }

    if (mounted) {
      setState(() => _followLoading.remove(profile.did));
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
                      TextButton(
                          onPressed: _load, child: const Text('Retry')),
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

    return Column(
      children: [
        Expanded(
          child: ListView(
            children: [
              // Header.
              Padding(
                padding: const EdgeInsets.all(AlfTokens.spaceLg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Pack icon + name.
                    Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF0A7AFF), Color(0xFF59B9FF)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius:
                                BorderRadius.circular(AlfTokens.radiusMd),
                          ),
                          child: const Icon(Icons.backpack_outlined,
                              color: Colors.white, size: 32),
                        ),
                        const SizedBox(width: AlfTokens.spaceMd),
                        Expanded(
                          child: Text(
                            name,
                            style: AlfTypography.titleLg
                                .copyWith(color: palette.text),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AlfTokens.spaceMd),
                    // Creator info.
                    GestureDetector(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              ProfileScreen(actor: pack.creator.did),
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 16,
                            backgroundImage: pack.creator.avatar != null
                                ? CachedNetworkImageProvider(
                                    pack.creator.avatar!)
                                : null,
                            child: pack.creator.avatar == null
                                ? const Icon(Icons.person, size: 16)
                                : null,
                          ),
                          const SizedBox(width: AlfTokens.spaceSm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  pack.creator.displayName ??
                                      pack.creator.handle,
                                  style: AlfTypography.textSmBold
                                      .copyWith(color: palette.text),
                                ),
                                Text(
                                  '@${pack.creator.handle}',
                                  style: AlfTypography.textXs
                                      .copyWith(color: palette.textLight),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (description != null && description.isNotEmpty) ...[
                      const SizedBox(height: AlfTokens.spaceMd),
                      Text(
                        description,
                        style:
                            AlfTypography.textMd.copyWith(color: palette.text),
                      ),
                    ],
                    // Member count.
                    const SizedBox(height: AlfTokens.spaceSm),
                    Row(
                      children: [
                        Icon(Icons.people_outline,
                            size: 16, color: palette.textLight),
                        const SizedBox(width: 4),
                        Text(
                          '${pack.list?.listItemCount ?? members.length} members',
                          style: AlfTypography.textXs
                              .copyWith(color: palette.textLight),
                        ),
                        if (pack.joinedAllTimeCount != null &&
                            pack.joinedAllTimeCount! > 0) ...[
                          const SizedBox(width: AlfTokens.spaceMd),
                          Icon(Icons.trending_up,
                              size: 16, color: palette.textLight),
                          const SizedBox(width: 4),
                          Text(
                            '${pack.joinedAllTimeCount} joined',
                            style: AlfTypography.textXs
                                .copyWith(color: palette.textLight),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(),
              // Feeds section.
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
                    style:
                        AlfTypography.textSmBold.copyWith(color: palette.text),
                  ),
                ),
                ...feeds.map((feed) => ListTile(
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AlfColors.brandBlue.withValues(alpha: 0.1),
                          borderRadius:
                              BorderRadius.circular(AlfTokens.radiusSm),
                        ),
                        child: feed.avatar != null
                            ? ClipRRect(
                                borderRadius:
                                    BorderRadius.circular(AlfTokens.radiusSm),
                                child: CachedNetworkImage(
                                  imageUrl: feed.avatar!,
                                  width: 40,
                                  height: 40,
                                  fit: BoxFit.cover,
                                ),
                              )
                            : const Icon(Icons.rss_feed,
                                color: AlfColors.brandBlue),
                      ),
                      title: Text(
                        feed.displayName,
                        style: AlfTypography.textSmBold
                            .copyWith(color: palette.text),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        'by ${feed.creator.displayName ?? feed.creator.handle}',
                        style: AlfTypography.textXs
                            .copyWith(color: palette.textLight),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Text(
                        '${feed.likeCount ?? 0} likes',
                        style: AlfTypography.textXs
                            .copyWith(color: palette.textLight),
                      ),
                      dense: true,
                    )),
                const Divider(),
              ],
              // Members section.
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AlfTokens.spaceLg,
                  AlfTokens.spaceMd,
                  AlfTokens.spaceLg,
                  AlfTokens.spaceSm,
                ),
                child: Text(
                  'People (${pack.list?.listItemCount ?? members.length})',
                  style:
                      AlfTypography.textSmBold.copyWith(color: palette.text),
                ),
              ),
              ...members.map((item) => _MemberTileWithFollow(
                    profile: item.subject,
                    palette: palette,
                    isFollowing: _followState[item.subject.did] != null,
                    isLoading: _followLoading.contains(item.subject.did),
                    onFollow: () => _toggleFollow(item.subject),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            ProfileScreen(actor: item.subject.did),
                      ),
                    ),
                  )),
              const SizedBox(height: AlfTokens.spaceLg),
            ],
          ),
        ),
        // "Use this starter pack" button.
        Container(
          padding: EdgeInsets.only(
            left: AlfTokens.spaceLg,
            right: AlfTokens.spaceLg,
            top: AlfTokens.spaceMd,
            bottom: MediaQuery.of(context).padding.bottom + AlfTokens.spaceMd,
          ),
          decoration: BoxDecoration(
            color: palette.background,
            border: Border(top: BorderSide(color: palette.border)),
          ),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _using ? null : _useStarterPack,
              icon: _using
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.backpack_outlined),
              label: Text(
                _using ? 'Setting up...' : 'Use this starter pack',
                style: AlfTypography.textSmBold.copyWith(color: AlfColors.white),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AlfColors.brandBlue,
                disabledBackgroundColor: AlfColors.brandBlue.withAlpha(150),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MemberTileWithFollow extends StatelessWidget {
  const _MemberTileWithFollow({
    required this.profile,
    required this.palette,
    required this.isFollowing,
    required this.isLoading,
    required this.onFollow,
    this.onTap,
  });

  final ProfileView profile;
  final AppPalette palette;
  final bool isFollowing;
  final bool isLoading;
  final VoidCallback onFollow;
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
      trailing: isLoading
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : SizedBox(
              width: 90,
              child: isFollowing
                  ? OutlinedButton(
                      onPressed: onFollow,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 32),
                      ),
                      child: Text(
                        'Following',
                        style: AlfTypography.textXs
                            .copyWith(color: palette.text),
                      ),
                    )
                  : FilledButton(
                      onPressed: onFollow,
                      style: FilledButton.styleFrom(
                        backgroundColor: AlfColors.brandBlue,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 32),
                      ),
                      child: Text(
                        'Follow',
                        style: AlfTypography.textXs
                            .copyWith(color: AlfColors.white),
                      ),
                    ),
            ),
      onTap: onTap,
      dense: true,
    );
  }
}
