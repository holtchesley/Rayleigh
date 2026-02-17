import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:rayleigh/shared/providers/content_label_prefs_provider.dart';

import 'blocked_accounts_screen.dart';
import 'labeler_subscriptions_screen.dart';
import 'muted_accounts_screen.dart';
import 'muted_words_screen.dart';
import 'regional_labelers_screen.dart';
import 'subscribed_lists_screen.dart';

class ModerationScreen extends ConsumerWidget {
  const ModerationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPaletteProvider.of(context);
    final prefs = ref.watch(contentLabelPrefsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Moderation')),
      body: ListView(
        children: [
          // Moderation tools section
          _SectionHeader(title: 'Moderation Tools', palette: palette),
          _NavTile(
            icon: Icons.volume_off_outlined,
            label: 'Muted accounts',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const MutedAccountsScreen(),
            )),
          ),
          _NavTile(
            icon: Icons.block,
            label: 'Blocked accounts',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const BlockedAccountsScreen(),
            )),
          ),
          _NavTile(
            icon: Icons.speaker_notes_off_outlined,
            label: 'Muted words & tags',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const MutedWordsScreen(),
            )),
          ),
          _NavTile(
            icon: Icons.label_outlined,
            label: 'Labeler subscriptions',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const LabelerSubscriptionsScreen(),
            )),
          ),
          _NavTile(
            icon: Icons.playlist_add_check,
            label: 'Subscribed lists',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const SubscribedListsScreen(),
            )),
          ),
          _NavTile(
            icon: Icons.public,
            label: 'Regional authorities',
            palette: palette,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const RegionalLabelersScreen(),
            )),
          ),
          const Divider(),

          // Content filters section
          _SectionHeader(title: 'Content Filters', palette: palette),

          // Adult content toggle
          SwitchListTile(
            title: Text(
              'Enable adult content',
              style: AlfTypography.textMd.copyWith(color: palette.text),
            ),
            subtitle: Text(
              'Shows content intended for adults',
              style: AlfTypography.textSm.copyWith(color: palette.textLight),
            ),
            value: prefs.adultContentEnabled,
            onChanged: (val) {
              ref
                  .read(contentLabelPrefsProvider.notifier)
                  .setAdultContentEnabled(val);
            },
          ),
          const Divider(),

          // Adult content labels (only if adult content is enabled)
          if (prefs.adultContentEnabled) ...[
            _SectionHeader(title: 'Adult Content Labels', palette: palette),
            for (final labelId
                in LabelId.values.where((l) => l.isAdultOnly)) ...[
              _LabelPreferenceRow(
                labelId: labelId,
                visibility:
                    prefs.labelPrefs[labelId.value] ?? LabelVisibility.warn,
                enabled: true,
                palette: palette,
                onChanged: (vis) {
                  ref
                      .read(contentLabelPrefsProvider.notifier)
                      .setLabelVisibility(labelId.value, vis);
                },
              ),
            ],
            const Divider(),
          ],

          // Other content labels
          _SectionHeader(title: 'Other Labels', palette: palette),
          for (final labelId
              in LabelId.values.where((l) => !l.isAdultOnly)) ...[
            _LabelPreferenceRow(
              labelId: labelId,
              visibility:
                  prefs.labelPrefs[labelId.value] ?? LabelVisibility.warn,
              enabled: true,
              palette: palette,
              onChanged: (vis) {
                ref
                    .read(contentLabelPrefsProvider.notifier)
                    .setLabelVisibility(labelId.value, vis);
              },
            ),
          ],
          const SizedBox(height: AlfTokens.space2xl),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.palette});
  final String title;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AlfTokens.spaceLg,
        AlfTokens.spaceLg,
        AlfTokens.spaceLg,
        AlfTokens.spaceSm,
      ),
      child: Text(
        title,
        style: AlfTypography.textSmBold.copyWith(color: palette.textLight),
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.label,
    required this.palette,
    this.onTap,
  });
  final IconData icon;
  final String label;
  final AppPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: palette.icon),
      title: Text(label,
          style: AlfTypography.textMd.copyWith(color: palette.text)),
      trailing: Icon(Icons.chevron_right, color: palette.textVeryLight),
      onTap: onTap,
    );
  }
}

class _LabelPreferenceRow extends StatelessWidget {
  const _LabelPreferenceRow({
    required this.labelId,
    required this.visibility,
    required this.enabled,
    required this.palette,
    required this.onChanged,
  });

  final LabelId labelId;
  final LabelVisibility visibility;
  final bool enabled;
  final AppPalette palette;
  final ValueChanged<LabelVisibility> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AlfTokens.spaceLg,
        vertical: AlfTokens.spaceSm,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  labelId.name,
                  style: AlfTypography.textMd.copyWith(
                    color: enabled ? palette.text : palette.textVeryLight,
                  ),
                ),
                Text(
                  labelId.description,
                  style: AlfTypography.textXs.copyWith(
                    color: palette.textLight,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AlfTokens.spaceSm),
          _VisibilityToggle(
            visibility: visibility,
            enabled: enabled,
            palette: palette,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _VisibilityToggle extends StatelessWidget {
  const _VisibilityToggle({
    required this.visibility,
    required this.enabled,
    required this.palette,
    required this.onChanged,
  });

  final LabelVisibility visibility;
  final bool enabled;
  final AppPalette palette;
  final ValueChanged<LabelVisibility> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: palette.backgroundLight,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _toggleButton('Hide', LabelVisibility.hide),
          _toggleButton('Warn', LabelVisibility.warn),
          _toggleButton('Show', LabelVisibility.ignore),
        ],
      ),
    );
  }

  Widget _toggleButton(String label, LabelVisibility value) {
    final isSelected = visibility == value;
    return GestureDetector(
      onTap: enabled ? () => onChanged(value) : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? palette.primary500 : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: AlfTypography.textXs.copyWith(
            color: isSelected ? Colors.white : palette.textLight,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}
