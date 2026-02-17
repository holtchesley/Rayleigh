import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

class FeedPreferencesScreen extends ConsumerStatefulWidget {
  const FeedPreferencesScreen({super.key});

  @override
  ConsumerState<FeedPreferencesScreen> createState() =>
      _FeedPreferencesScreenState();
}

class _FeedPreferencesScreenState
    extends ConsumerState<FeedPreferencesScreen> {
  bool _loading = true;
  bool _saving = false;
  List<UPreferences> _allPrefs = [];

  // Following feed settings.
  bool _hideReplies = false;
  bool _hideRepliesByUnfollowed = true;
  int _hideRepliesByLikeCount = 0;
  bool _hideReposts = false;
  bool _hideQuotePosts = false;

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
      _allPrefs = List<UPreferences>.from(prefs.data.preferences);

      for (final pref in _allPrefs) {
        if (pref.isFeedViewPref) {
          final feed = pref.feedViewPref!;
          // "home" or "following" feed.
          if (feed.feed == 'home' ||
              feed.feed.contains('following') ||
              feed.feed.isEmpty) {
            _hideReplies = feed.hideReplies ?? false;
            _hideRepliesByUnfollowed = feed.hideRepliesByUnfollowed;
            _hideRepliesByLikeCount = feed.hideRepliesByLikeCount ?? 0;
            _hideReposts = feed.hideReposts ?? false;
            _hideQuotePosts = feed.hideQuotePosts ?? false;
            break;
          }
        }
      }

      if (mounted) setState(() => _loading = false);
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final bsky = ref.read(blueskyProvider);
      // Re-fetch latest prefs.
      final prefs = await bsky.actor.getPreferences();
      final allPrefs = List<UPreferences>.from(prefs.data.preferences);

      final newPref = UPreferences.feedViewPref(
        data: FeedViewPref(
          feed: 'home',
          hideReplies: _hideReplies,
          hideRepliesByUnfollowed: _hideRepliesByUnfollowed,
          hideRepliesByLikeCount: _hideRepliesByLikeCount,
          hideReposts: _hideReposts,
          hideQuotePosts: _hideQuotePosts,
        ),
      );

      // Find existing feedViewPref for home feed.
      final idx = allPrefs.indexWhere((p) =>
          p.isFeedViewPref &&
          (p.feedViewPref!.feed == 'home' ||
              p.feedViewPref!.feed.contains('following') ||
              p.feedViewPref!.feed.isEmpty));

      if (idx >= 0) {
        allPrefs[idx] = newPref;
      } else {
        allPrefs.add(newPref);
      }

      await bsky.actor.putPreferences(preferences: allPrefs);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Preferences saved')),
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

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Following Feed'),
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
                Padding(
                  padding: const EdgeInsets.all(AlfTokens.spaceLg),
                  child: Text(
                    'Customize what appears in your Following feed',
                    style: AlfTypography.textSm
                        .copyWith(color: palette.textLight),
                  ),
                ),
                SwitchListTile(
                  title: Text(
                    'Show replies',
                    style: AlfTypography.textSm.copyWith(color: palette.text),
                  ),
                  subtitle: Text(
                    'Show reply posts in your feed',
                    style: AlfTypography.textXs
                        .copyWith(color: palette.textLight),
                  ),
                  value: !_hideReplies,
                  onChanged: (v) => setState(() => _hideReplies = !v),
                ),
                if (!_hideReplies)
                  SwitchListTile(
                    title: Text(
                      'Show replies from unfollowed',
                      style: AlfTypography.textSm
                          .copyWith(color: palette.text),
                    ),
                    subtitle: Text(
                      'Include replies from people you don\'t follow',
                      style: AlfTypography.textXs
                          .copyWith(color: palette.textLight),
                    ),
                    value: !_hideRepliesByUnfollowed,
                    onChanged: (v) =>
                        setState(() => _hideRepliesByUnfollowed = !v),
                  ),
                if (!_hideReplies)
                  ListTile(
                    title: Text(
                      'Minimum likes for replies',
                      style: AlfTypography.textSm
                          .copyWith(color: palette.text),
                    ),
                    subtitle: Text(
                      'Only show replies with at least this many likes',
                      style: AlfTypography.textXs
                          .copyWith(color: palette.textLight),
                    ),
                    trailing: DropdownButton<int>(
                      value: _hideRepliesByLikeCount,
                      underline: const SizedBox(),
                      items: [0, 2, 5, 10, 25]
                          .map((v) => DropdownMenuItem(
                                value: v,
                                child: Text(v == 0 ? 'Off' : '$v+'),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setState(() => _hideRepliesByLikeCount = v);
                        }
                      },
                    ),
                  ),
                const Divider(),
                SwitchListTile(
                  title: Text(
                    'Show reposts',
                    style: AlfTypography.textSm.copyWith(color: palette.text),
                  ),
                  subtitle: Text(
                    'Show reposted posts in your feed',
                    style: AlfTypography.textXs
                        .copyWith(color: palette.textLight),
                  ),
                  value: !_hideReposts,
                  onChanged: (v) => setState(() => _hideReposts = !v),
                ),
                SwitchListTile(
                  title: Text(
                    'Show quote posts',
                    style: AlfTypography.textSm.copyWith(color: palette.text),
                  ),
                  subtitle: Text(
                    'Show quote posts in your feed',
                    style: AlfTypography.textXs
                        .copyWith(color: palette.textLight),
                  ),
                  value: !_hideQuotePosts,
                  onChanged: (v) => setState(() => _hideQuotePosts = !v),
                ),
              ],
            ),
    );
  }
}
