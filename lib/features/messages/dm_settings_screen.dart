import 'package:bluesky/chat_bsky_actor_declaration.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

class DmSettingsScreen extends ConsumerStatefulWidget {
  const DmSettingsScreen({super.key});

  @override
  ConsumerState<DmSettingsScreen> createState() => _DmSettingsScreenState();
}

class _DmSettingsScreenState extends ConsumerState<DmSettingsScreen> {
  KnownActorDeclarationAllowIncoming? _current;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final chat = ref.read(blueskyChatProvider);
      final session = ref.read(sessionProvider).value!;
      final resp = await chat.actor.declaration.get(repo: session.did);
      final record = resp.data.value as Map<String, dynamic>;
      final allowIncoming = record['allowIncoming'] as String?;
      if (mounted) {
        setState(() {
          _current = _parseAllowIncoming(allowIncoming);
          _loading = false;
        });
      }
    } catch (_) {
      // If no record exists, default to "all".
      if (mounted) {
        setState(() {
          _current = KnownActorDeclarationAllowIncoming.all;
          _loading = false;
        });
      }
    }
  }

  KnownActorDeclarationAllowIncoming _parseAllowIncoming(String? value) {
    switch (value) {
      case 'none':
        return KnownActorDeclarationAllowIncoming.none;
      case 'following':
        return KnownActorDeclarationAllowIncoming.following;
      default:
        return KnownActorDeclarationAllowIncoming.all;
    }
  }

  Future<void> _save(KnownActorDeclarationAllowIncoming value) async {
    if (_saving || value == _current) return;
    final previous = _current;
    setState(() {
      _current = value;
      _saving = true;
    });
    try {
      final chat = ref.read(blueskyChatProvider);
      await chat.actor.declaration.put(
        allowIncoming: ActorDeclarationAllowIncoming.knownValue(data: value),
      );
      if (mounted) setState(() => _saving = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _current = previous;
          _saving = false;
        });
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
      appBar: AppBar(title: const Text('Chat Settings')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Allow messages from',
                    style: AlfTypography.textSmBold
                        .copyWith(color: palette.text),
                  ),
                ),
                _OptionTile(
                  label: 'Everyone',
                  description: 'Anyone on Bluesky can message you',
                  value: KnownActorDeclarationAllowIncoming.all,
                  current: _current,
                  palette: palette,
                  onTap: () =>
                      _save(KnownActorDeclarationAllowIncoming.all),
                ),
                _OptionTile(
                  label: 'People I follow',
                  description: 'Only people you follow can start conversations',
                  value: KnownActorDeclarationAllowIncoming.following,
                  current: _current,
                  palette: palette,
                  onTap: () =>
                      _save(KnownActorDeclarationAllowIncoming.following),
                ),
                _OptionTile(
                  label: 'No one',
                  description: 'Nobody can send you new messages',
                  value: KnownActorDeclarationAllowIncoming.none,
                  current: _current,
                  palette: palette,
                  onTap: () =>
                      _save(KnownActorDeclarationAllowIncoming.none),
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

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.label,
    required this.description,
    required this.value,
    required this.current,
    required this.palette,
    this.onTap,
  });

  final String label;
  final String description;
  final KnownActorDeclarationAllowIncoming value;
  final KnownActorDeclarationAllowIncoming? current;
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
