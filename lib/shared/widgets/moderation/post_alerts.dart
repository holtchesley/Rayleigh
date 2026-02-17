import 'package:flutter/material.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:rayleigh/shared/widgets/moderation/post_hider.dart';

/// Inline moderation alert pills shown on posts.
class PostAlerts extends StatelessWidget {
  const PostAlerts({
    super.key,
    required this.moderation,
    this.onTapCause,
  });

  final ModerationDecision moderation;
  final void Function(ModerationCause cause)? onTapCause;

  @override
  Widget build(BuildContext context) {
    if (moderation.causes.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: AlfTokens.spaceXs),
      child: Wrap(
        spacing: AlfTokens.spaceXs,
        runSpacing: AlfTokens.spaceXs,
        children: moderation.causes.map((cause) {
          return _AlertPill(cause: cause, onTap: onTapCause);
        }).toList(),
      ),
    );
  }
}

class _AlertPill extends StatelessWidget {
  const _AlertPill({required this.cause, this.onTap});
  final ModerationCause cause;
  final void Function(ModerationCause cause)? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return GestureDetector(
      onTap: onTap != null ? () => onTap!(cause) : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: palette.backgroundLight,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: palette.border, width: 0.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _iconForCause(cause),
              size: 12,
              color: palette.textLight,
            ),
            const SizedBox(width: 3),
            Text(
              cause.displayName,
              style: AlfTypography.textXs.copyWith(
                color: palette.textLight,
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _iconForCause(ModerationCause cause) {
    switch (cause.type) {
      case ModerationCauseType.label:
        return Icons.shield_outlined;
      case ModerationCauseType.muted:
        return Icons.volume_off_outlined;
      case ModerationCauseType.blocked:
        return Icons.block;
      case ModerationCauseType.hidden:
        return Icons.visibility_off_outlined;
    }
  }
}
