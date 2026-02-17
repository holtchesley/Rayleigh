import 'package:atproto/com_atproto_label_defs.dart';
import 'package:flutter/material.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:rayleigh/shared/providers/content_label_prefs_provider.dart';

/// Describes why content is being moderated.
class ModerationCause {
  const ModerationCause({
    required this.type,
    required this.label,
    this.source,
    this.expiry,
  });

  final ModerationCauseType type;

  /// The label string (e.g. 'porn', 'sexual', 'graphic-media').
  final String label;

  /// DID of the labeler source, if applicable.
  final String? source;

  /// When this label expires.
  final DateTime? expiry;

  /// Human-readable name for the label.
  String get displayName {
    final id = LabelId.fromValue(label);
    if (id != null) return id.name;
    // Capitalize unknown labels.
    if (label.startsWith('!')) return label.substring(1);
    return label[0].toUpperCase() + label.substring(1);
  }

  /// Human-readable description.
  String get description {
    final id = LabelId.fromValue(label);
    return id?.description ?? 'This content has been labeled.';
  }
}

enum ModerationCauseType { label, muted, blocked, hidden }

/// Determines moderation action for a post based on its labels and user prefs.
class ModerationDecision {
  const ModerationDecision({
    required this.shouldBlur,
    required this.shouldFilter,
    required this.shouldAlert,
    required this.causes,
  });

  /// Content should be blurred with a reveal button.
  final bool shouldBlur;

  /// Content should be completely hidden from feeds.
  final bool shouldFilter;

  /// Content should show alert pills but not be blurred.
  final bool shouldAlert;

  /// All moderation causes for this content.
  final List<ModerationCause> causes;

  static const none = ModerationDecision(
    shouldBlur: false,
    shouldFilter: false,
    shouldAlert: false,
    causes: [],
  );
}

/// Evaluate moderation for a post given its labels and user preferences.
ModerationDecision evaluateModeration(
  List<Label>? labels,
  ContentModerationPrefs prefs,
) {
  if (labels == null || labels.isEmpty) return ModerationDecision.none;

  final causes = <ModerationCause>[];
  bool shouldBlur = false;
  bool shouldFilter = false;
  bool shouldAlert = false;

  for (final label in labels) {
    // Skip negation labels.
    if (label.neg == true) continue;

    // Skip expired labels.
    if (label.exp != null && label.exp!.isBefore(DateTime.now())) continue;

    // System labels that force behavior.
    if (label.val.startsWith('!')) {
      if (label.val == '!hide' || label.val == '!takedown') {
        shouldFilter = true;
        causes.add(ModerationCause(
          type: ModerationCauseType.label,
          label: label.val,
          source: label.src,
          expiry: label.exp,
        ));
      } else if (label.val == '!warn') {
        shouldAlert = true;
        causes.add(ModerationCause(
          type: ModerationCauseType.label,
          label: label.val,
          source: label.src,
          expiry: label.exp,
        ));
      }
      continue;
    }

    final visibility = prefs.visibilityFor(label.val);
    final cause = ModerationCause(
      type: ModerationCauseType.label,
      label: label.val,
      source: label.src,
      expiry: label.exp,
    );

    switch (visibility) {
      case LabelVisibility.hide:
        shouldFilter = true;
        causes.add(cause);
      case LabelVisibility.warn:
        shouldBlur = true;
        causes.add(cause);
      case LabelVisibility.show:
      case LabelVisibility.ignore:
        // Ignore — but still track for alert display.
        break;
    }
  }

  return ModerationDecision(
    shouldBlur: shouldBlur,
    shouldFilter: shouldFilter,
    shouldAlert: shouldAlert,
    causes: causes,
  );
}

/// Widget that wraps post content and blurs it when moderation requires.
class PostHider extends StatefulWidget {
  const PostHider({
    super.key,
    required this.moderation,
    required this.child,
  });

  final ModerationDecision moderation;
  final Widget child;

  @override
  State<PostHider> createState() => _PostHiderState();
}

class _PostHiderState extends State<PostHider> {
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    if (!widget.moderation.shouldBlur || _revealed) {
      return widget.child;
    }

    final palette = AppPaletteProvider.of(context);
    final cause = widget.moderation.causes.isNotEmpty
        ? widget.moderation.causes.first
        : null;

    return InkWell(
      onTap: () => setState(() => _revealed = true),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AlfTokens.spaceLg,
          vertical: AlfTokens.spaceMd,
        ),
        child: Row(
          children: [
            Icon(
              Icons.visibility_off,
              size: 16,
              color: palette.textLight,
            ),
            const SizedBox(width: AlfTokens.spaceSm),
            Expanded(
              child: Text(
                cause?.displayName ?? 'Content warning',
                style: AlfTypography.textSm.copyWith(color: palette.textLight),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: palette.backgroundLight,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                'Show',
                style: AlfTypography.textXs.copyWith(
                  color: palette.text,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
