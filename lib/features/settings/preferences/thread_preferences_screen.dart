import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

class ThreadPreferencesScreen extends ConsumerStatefulWidget {
  const ThreadPreferencesScreen({super.key});

  @override
  ConsumerState<ThreadPreferencesScreen> createState() =>
      _ThreadPreferencesScreenState();
}

class _ThreadPreferencesScreenState
    extends ConsumerState<ThreadPreferencesScreen> {
  bool _loading = true;
  bool _saving = false;
  KnownThreadViewPrefSort _sort = KnownThreadViewPrefSort.oldest;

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
      for (final pref in prefs.data.preferences) {
        if (pref.isThreadViewPref) {
          final sort = pref.threadViewPref!.sort;
          if (sort != null) {
            _sort = sort.knownValue ?? KnownThreadViewPrefSort.oldest;
          }
          break;
        }
      }
      if (mounted) setState(() => _loading = false);
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save(KnownThreadViewPrefSort value) async {
    if (_saving) return;
    final previous = _sort;
    setState(() {
      _sort = value;
      _saving = true;
    });
    try {
      final bsky = ref.read(blueskyProvider);
      final prefs = await bsky.actor.getPreferences();
      final allPrefs = List<UPreferences>.from(prefs.data.preferences);

      final newPref = UPreferences.threadViewPref(
        data: ThreadViewPref(
          sort: ThreadViewPrefSort.knownValue(data: value),
        ),
      );

      final idx = allPrefs.indexWhere((p) => p.isThreadViewPref);
      if (idx >= 0) {
        allPrefs[idx] = newPref;
      } else {
        allPrefs.add(newPref);
      }

      await bsky.actor.putPreferences(preferences: allPrefs);
    } catch (e) {
      if (mounted) {
        setState(() => _sort = previous);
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
      appBar: AppBar(title: const Text('Thread Preferences')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                Padding(
                  padding: const EdgeInsets.all(AlfTokens.spaceLg),
                  child: Text(
                    'Default sort order for thread replies',
                    style: AlfTypography.textSm
                        .copyWith(color: palette.textLight),
                  ),
                ),
                _SortOption(
                  label: 'Oldest first',
                  description: 'Show replies in chronological order',
                  value: KnownThreadViewPrefSort.oldest,
                  current: _sort,
                  palette: palette,
                  onTap: () => _save(KnownThreadViewPrefSort.oldest),
                ),
                _SortOption(
                  label: 'Newest first',
                  description: 'Show newest replies at the top',
                  value: KnownThreadViewPrefSort.newest,
                  current: _sort,
                  palette: palette,
                  onTap: () => _save(KnownThreadViewPrefSort.newest),
                ),
                _SortOption(
                  label: 'Most liked',
                  description: 'Sort by number of likes',
                  value: KnownThreadViewPrefSort.mostLikes,
                  current: _sort,
                  palette: palette,
                  onTap: () => _save(KnownThreadViewPrefSort.mostLikes),
                ),
                _SortOption(
                  label: 'Hot',
                  description: 'Sort by engagement and recency',
                  value: KnownThreadViewPrefSort.hotness,
                  current: _sort,
                  palette: palette,
                  onTap: () => _save(KnownThreadViewPrefSort.hotness),
                ),
                if (_saving)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _SortOption extends StatelessWidget {
  const _SortOption({
    required this.label,
    required this.description,
    required this.value,
    required this.current,
    required this.palette,
    this.onTap,
  });

  final String label;
  final String description;
  final KnownThreadViewPrefSort value;
  final KnownThreadViewPrefSort current;
  final AppPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isSelected = value == current;
    return ListTile(
      leading: Icon(
        isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
        color: isSelected ? AlfColors.brandBlue : palette.icon,
      ),
      title: Text(
        label,
        style: AlfTypography.textSm.copyWith(
          color: isSelected ? AlfColors.brandBlue : palette.text,
        ),
      ),
      subtitle: Text(
        description,
        style: AlfTypography.textXs.copyWith(color: palette.textLight),
      ),
      onTap: onTap,
      dense: true,
    );
  }
}
