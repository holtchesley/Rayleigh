import 'package:flutter/material.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:rayleigh/shared/widgets/moderation/post_hider.dart';

/// Shows details about why content is moderated.
void showModerationDetailsDialog({
  required BuildContext context,
  required ModerationCause cause,
}) {
  showDialog(
    context: context,
    builder: (ctx) => _ModerationDetailsDialog(cause: cause),
  );
}

class _ModerationDetailsDialog extends StatelessWidget {
  const _ModerationDetailsDialog({required this.cause});
  final ModerationCause cause;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return AlertDialog(
      backgroundColor: palette.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      title: Row(
        children: [
          Icon(
            _iconForType(cause.type),
            size: 20,
            color: palette.text,
          ),
          const SizedBox(width: AlfTokens.spaceSm),
          Expanded(
            child: Text(
              cause.displayName,
              style: AlfTypography.titleSm.copyWith(color: palette.text),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            cause.description,
            style: AlfTypography.textMd.copyWith(color: palette.textLight),
          ),
          if (cause.source != null) ...[
            const SizedBox(height: AlfTokens.spaceMd),
            Text(
              'Source',
              style: AlfTypography.textSmBold.copyWith(color: palette.text),
            ),
            const SizedBox(height: AlfTokens.spaceXs),
            Text(
              _sourceDescription(cause.source!),
              style: AlfTypography.textSm.copyWith(color: palette.textLight),
            ),
          ],
          if (cause.expiry != null) ...[
            const SizedBox(height: AlfTokens.spaceMd),
            Text(
              'Expires',
              style: AlfTypography.textSmBold.copyWith(color: palette.text),
            ),
            const SizedBox(height: AlfTokens.spaceXs),
            Text(
              _formatExpiry(cause.expiry!),
              style: AlfTypography.textSm.copyWith(color: palette.textLight),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            'OK',
            style: AlfTypography.textSmBold.copyWith(color: palette.primary500),
          ),
        ),
      ],
    );
  }

  IconData _iconForType(ModerationCauseType type) {
    switch (type) {
      case ModerationCauseType.label:
        return Icons.shield_outlined;
      case ModerationCauseType.muted:
        return Icons.volume_off;
      case ModerationCauseType.blocked:
        return Icons.block;
      case ModerationCauseType.hidden:
        return Icons.visibility_off;
    }
  }

  String _sourceDescription(String did) {
    if (did == 'did:plc:ar7c4by46qjdydhdevvrndac') {
      return 'Bluesky Moderation Service';
    }
    return 'Labeler: $did';
  }

  String _formatExpiry(DateTime expiry) {
    final now = DateTime.now();
    final diff = expiry.difference(now);
    if (diff.isNegative) return 'Expired';
    if (diff.inDays > 0) return 'In ${diff.inDays} day(s)';
    if (diff.inHours > 0) return 'In ${diff.inHours} hour(s)';
    return 'In ${diff.inMinutes} minute(s)';
  }
}
