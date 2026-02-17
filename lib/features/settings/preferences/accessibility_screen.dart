import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

/// Accessibility preferences stored locally via Riverpod.
class AccessibilityPrefs {
  const AccessibilityPrefs({
    this.requireAltText = false,
    this.largerAltBadges = false,
    this.disableHaptics = false,
  });

  final bool requireAltText;
  final bool largerAltBadges;
  final bool disableHaptics;

  AccessibilityPrefs copyWith({
    bool? requireAltText,
    bool? largerAltBadges,
    bool? disableHaptics,
  }) {
    return AccessibilityPrefs(
      requireAltText: requireAltText ?? this.requireAltText,
      largerAltBadges: largerAltBadges ?? this.largerAltBadges,
      disableHaptics: disableHaptics ?? this.disableHaptics,
    );
  }
}

class AccessibilityPrefsNotifier extends Notifier<AccessibilityPrefs> {
  @override
  AccessibilityPrefs build() => const AccessibilityPrefs();

  void setRequireAltText(bool val) =>
      state = state.copyWith(requireAltText: val);
  void setLargerAltBadges(bool val) =>
      state = state.copyWith(largerAltBadges: val);
  void setDisableHaptics(bool val) =>
      state = state.copyWith(disableHaptics: val);
}

final accessibilityPrefsProvider =
    NotifierProvider<AccessibilityPrefsNotifier, AccessibilityPrefs>(
  AccessibilityPrefsNotifier.new,
);

class AccessibilityScreen extends ConsumerWidget {
  const AccessibilityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPaletteProvider.of(context);
    final prefs = ref.watch(accessibilityPrefsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Accessibility')),
      body: ListView(
        children: [
          const SizedBox(height: AlfTokens.spaceSm),
          SwitchListTile(
            title: Text(
              'Require alt text before posting',
              style: AlfTypography.textMd.copyWith(color: palette.text),
            ),
            subtitle: Text(
              'Prevents posting images without alt text',
              style: AlfTypography.textSm.copyWith(color: palette.textLight),
            ),
            value: prefs.requireAltText,
            onChanged: (val) => ref
                .read(accessibilityPrefsProvider.notifier)
                .setRequireAltText(val),
          ),
          const Divider(),
          SwitchListTile(
            title: Text(
              'Display larger alt text badges',
              style: AlfTypography.textMd.copyWith(color: palette.text),
            ),
            subtitle: Text(
              'Shows alt text badges more prominently on images',
              style: AlfTypography.textSm.copyWith(color: palette.textLight),
            ),
            value: prefs.largerAltBadges,
            onChanged: (val) => ref
                .read(accessibilityPrefsProvider.notifier)
                .setLargerAltBadges(val),
          ),
          const Divider(),
          SwitchListTile(
            title: Text(
              'Disable haptic feedback',
              style: AlfTypography.textMd.copyWith(color: palette.text),
            ),
            subtitle: Text(
              'Turns off vibration on interactions',
              style: AlfTypography.textSm.copyWith(color: palette.textLight),
            ),
            value: prefs.disableHaptics,
            onChanged: (val) => ref
                .read(accessibilityPrefsProvider.notifier)
                .setDisableHaptics(val),
          ),
        ],
      ),
    );
  }
}
