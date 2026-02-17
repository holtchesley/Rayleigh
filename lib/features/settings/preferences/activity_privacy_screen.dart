import 'package:bluesky/app_bsky_notification_declaration.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

class ActivityPrivacyScreen extends ConsumerStatefulWidget {
  const ActivityPrivacyScreen({super.key});

  @override
  ConsumerState<ActivityPrivacyScreen> createState() =>
      _ActivityPrivacyScreenState();
}

class _ActivityPrivacyScreenState extends ConsumerState<ActivityPrivacyScreen> {
  KnownNotificationDeclarationAllowSubscriptions _allowSubscriptions =
      KnownNotificationDeclarationAllowSubscriptions.followers;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadSetting();
  }

  Future<void> _loadSetting() async {
    try {
      final bsky = ref.read(blueskyProvider);
      final did = ref.read(sessionProvider).value!.did;
      final resp = await bsky.notification.declaration.get(repo: did);
      final record = resp.data.value;
      final allow = record['allowSubscriptions'] as String?;
      if (allow != null) {
        for (final option
            in KnownNotificationDeclarationAllowSubscriptions.values) {
          if (option.value == allow) {
            _allowSubscriptions = option;
            break;
          }
        }
      }
    } catch (_) {
      // Declaration may not exist yet — use default.
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _saveSetting(
      KnownNotificationDeclarationAllowSubscriptions value) async {
    setState(() {
      _allowSubscriptions = value;
      _saving = true;
    });
    try {
      final bsky = ref.read(blueskyProvider);
      await bsky.notification.declaration.put(
        allowSubscriptions:
            NotificationDeclarationAllowSubscriptions.knownValue(data: value),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save: $e')),
        );
      }
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Activity Privacy'),
        actions: [
          if (_saving)
            const Padding(
              padding: EdgeInsets.only(right: AlfTokens.spaceMd),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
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
                    'Choose who can subscribe to notifications about your posts.',
                    style: AlfTypography.textSm
                        .copyWith(color: palette.textLight),
                  ),
                ),
                _OptionTile(
                  title: 'Followers',
                  subtitle:
                      'Anyone who follows you can subscribe to your activity',
                  value:
                      KnownNotificationDeclarationAllowSubscriptions.followers,
                  groupValue: _allowSubscriptions,
                  palette: palette,
                  onTap: _saveSetting,
                ),
                _OptionTile(
                  title: 'Mutuals',
                  subtitle:
                      'Only people you follow back can subscribe',
                  value:
                      KnownNotificationDeclarationAllowSubscriptions.mutuals,
                  groupValue: _allowSubscriptions,
                  palette: palette,
                  onTap: _saveSetting,
                ),
                _OptionTile(
                  title: 'No one',
                  subtitle:
                      'Nobody can subscribe to your activity notifications',
                  value: KnownNotificationDeclarationAllowSubscriptions.none,
                  groupValue: _allowSubscriptions,
                  palette: palette,
                  onTap: _saveSetting,
                ),
              ],
            ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.groupValue,
    required this.palette,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final KnownNotificationDeclarationAllowSubscriptions value;
  final KnownNotificationDeclarationAllowSubscriptions groupValue;
  final AppPalette palette;
  final ValueChanged<KnownNotificationDeclarationAllowSubscriptions> onTap;

  @override
  Widget build(BuildContext context) {
    final isSelected = value == groupValue;
    return ListTile(
      leading: Icon(
        isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
        color: isSelected ? AlfColors.brandBlue : palette.icon,
      ),
      title: Text(
        title,
        style: AlfTypography.textSm.copyWith(
          color: isSelected ? AlfColors.brandBlue : palette.text,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: AlfTypography.textXs.copyWith(color: palette.textLight),
      ),
      onTap: () => onTap(value),
    );
  }
}
