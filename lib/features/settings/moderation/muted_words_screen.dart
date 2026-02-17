import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

class MutedWordsScreen extends ConsumerStatefulWidget {
  const MutedWordsScreen({super.key});

  @override
  ConsumerState<MutedWordsScreen> createState() => _MutedWordsScreenState();
}

class _MutedWordsScreenState extends ConsumerState<MutedWordsScreen> {
  List<MutedWord> _words = [];
  List<UPreferences> _allPrefs = [];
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
      final prefs = await bsky.actor.getPreferences();
      _allPrefs = List<UPreferences>.from(prefs.data.preferences);

      final words = <MutedWord>[];
      for (final pref in _allPrefs) {
        if (pref.isMutedWordsPref) {
          words.addAll(pref.mutedWordsPref!.items);
        }
      }
      if (mounted) {
        setState(() {
          _words = words;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addWord() async {
    final result = await showDialog<_AddWordResult>(
      context: context,
      builder: (ctx) => const _AddMutedWordDialog(),
    );
    if (result == null) return;

    // Compute expiration DateTime from selected duration.
    DateTime? expiresAt;
    if (result.expirationDuration != null) {
      expiresAt = DateTime.now().toUtc().add(result.expirationDuration!);
    }

    final word = MutedWord(
      value: result.value,
      targets: result.targets,
      expiresAt: expiresAt,
      actorTarget: result.actorTarget,
    );

    setState(() => _words.add(word));
    await _savePreferences();
  }

  Future<void> _removeWord(int index) async {
    setState(() => _words.removeAt(index));
    await _savePreferences();
  }

  Future<void> _savePreferences() async {
    try {
      final bsky = ref.read(blueskyProvider);
      // Re-fetch to get latest prefs.
      final prefs = await bsky.actor.getPreferences();
      final allPrefs = List<UPreferences>.from(prefs.data.preferences);

      // Find or create mutedWordsPref.
      final idx = allPrefs.indexWhere((p) => p.isMutedWordsPref);
      final newPref = UPreferences.mutedWordsPref(
        data: MutedWordsPref(items: _words),
      );

      if (idx >= 0) {
        allPrefs[idx] = newPref;
      } else {
        allPrefs.add(newPref);
      }

      await bsky.actor.putPreferences(preferences: allPrefs);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Muted Words')),
      floatingActionButton: FloatingActionButton(
        onPressed: _addWord,
        backgroundColor: AlfColors.brandBlue,
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _words.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.speaker_notes_off,
                          size: 48, color: palette.textLight),
                      const SizedBox(height: 16),
                      Text(
                        'No muted words',
                        style: AlfTypography.textMd
                            .copyWith(color: palette.textLight),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Add words to hide posts containing them',
                        style: AlfTypography.textSm
                            .copyWith(color: palette.textVeryLight),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  itemCount: _words.length,
                  itemBuilder: (context, index) {
                    final word = _words[index];
                    final targetLabels = word.targets
                        .map((t) => t.knownValue?.name ?? 'unknown')
                        .join(', ');

                    // Expiration info.
                    String expirationLabel;
                    if (word.expiresAt == null) {
                      expirationLabel = 'Never expires';
                    } else {
                      final remaining =
                          word.expiresAt!.difference(DateTime.now().toUtc());
                      if (remaining.isNegative) {
                        expirationLabel = 'Expired';
                      } else if (remaining.inDays > 0) {
                        expirationLabel =
                            'Expires in ${remaining.inDays} day${remaining.inDays == 1 ? '' : 's'}';
                      } else if (remaining.inHours > 0) {
                        expirationLabel =
                            'Expires in ${remaining.inHours} hour${remaining.inHours == 1 ? '' : 's'}';
                      } else {
                        expirationLabel =
                            'Expires in ${remaining.inMinutes} min';
                      }
                    }

                    // Audience filter info.
                    final isExcludeFollowing = word.actorTarget?.knownValue ==
                        KnownMutedWordActorTarget.excludeFollowing;
                    final audienceLabel = isExcludeFollowing
                        ? 'Excludes followed accounts'
                        : null;

                    return ListTile(
                      title: Text(
                        word.value,
                        style: AlfTypography.textSmBold
                            .copyWith(color: palette.text),
                      ),
                      subtitle: Text(
                        [
                          'Applies to: $targetLabels',
                          expirationLabel,
                          ?audienceLabel,
                        ].join(' · '),
                        style: AlfTypography.textXs
                            .copyWith(color: palette.textLight),
                      ),
                      trailing: IconButton(
                        icon: Icon(Icons.close, color: palette.textLight),
                        onPressed: () => _removeWord(index),
                      ),
                    );
                  },
                ),
    );
  }
}

class _AddWordResult {
  const _AddWordResult({
    required this.value,
    required this.targets,
    this.expirationDuration,
    this.actorTarget,
  });
  final String value;
  final List<MutedWordTarget> targets;

  /// How long the mute should last. Null means forever.
  final Duration? expirationDuration;

  /// Audience filter. Null means everyone.
  final MutedWordActorTarget? actorTarget;
}

class _AddMutedWordDialog extends StatefulWidget {
  const _AddMutedWordDialog();

  @override
  State<_AddMutedWordDialog> createState() => _AddMutedWordDialogState();
}

/// Expiration duration options for muted words.
enum _ExpirationOption {
  day24h('24 hours', Duration(hours: 24)),
  days7('7 days', Duration(days: 7)),
  days30('30 days', Duration(days: 30)),
  forever('Forever', null);

  const _ExpirationOption(this.label, this.duration);
  final String label;
  final Duration? duration;
}

class _AddMutedWordDialogState extends State<_AddMutedWordDialog> {
  final _controller = TextEditingController();
  bool _matchContent = true;
  bool _matchTags = true;
  _ExpirationOption _expiration = _ExpirationOption.forever;
  bool _excludeFollowing = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add muted word'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _controller,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Enter a word or phrase...',
              ),
            ),
            const SizedBox(height: AlfTokens.spaceMd),
            const Text('Apply to:'),
            CheckboxListTile(
              value: _matchContent,
              title: const Text('Text content'),
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: (v) => setState(() => _matchContent = v ?? true),
            ),
            CheckboxListTile(
              value: _matchTags,
              title: const Text('Tags'),
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: (v) => setState(() => _matchTags = v ?? true),
            ),
            const SizedBox(height: AlfTokens.spaceMd),
            const Text('Duration:'),
            const SizedBox(height: AlfTokens.spaceXs),
            DropdownButtonFormField<_ExpirationOption>(
              initialValue: _expiration,
              isExpanded: true,
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: AlfTokens.spaceSm,
                  vertical: AlfTokens.spaceSm,
                ),
              ),
              items: _ExpirationOption.values.map((opt) {
                return DropdownMenuItem(
                  value: opt,
                  child: Text(opt.label),
                );
              }).toList(),
              onChanged: (val) {
                if (val != null) setState(() => _expiration = val);
              },
            ),
            const SizedBox(height: AlfTokens.spaceMd),
            SwitchListTile(
              value: _excludeFollowing,
              title: const Text('Exclude accounts you follow'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              onChanged: (v) => setState(() => _excludeFollowing = v),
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
            final text = _controller.text.trim();
            if (text.isEmpty) return;
            final targets = <MutedWordTarget>[];
            if (_matchContent) {
              targets.add(MutedWordTarget.knownValue(
                data: KnownMutedWordTarget.content,
              ));
            }
            if (_matchTags) {
              targets.add(MutedWordTarget.knownValue(
                data: KnownMutedWordTarget.tag,
              ));
            }
            if (targets.isEmpty) return;

            final actorTarget = _excludeFollowing
                ? MutedWordActorTarget.knownValue(
                    data: KnownMutedWordActorTarget.excludeFollowing,
                  )
                : null;

            Navigator.pop(
              context,
              _AddWordResult(
                value: text,
                targets: targets,
                expirationDuration: _expiration.duration,
                actorTarget: actorTarget,
              ),
            );
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}
