import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:flutter/material.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

/// A small "LIVE" badge shown when a user has an active live status.
class LiveStatusBadge extends StatelessWidget {
  const LiveStatusBadge({super.key, required this.status, this.compact = false});

  final StatusView? status;

  /// If true, shows a smaller dot-only indicator (for author lines).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (status == null) return const SizedBox.shrink();

    // Only show for live status that is active (or has no expiry).
    final isLive = status!.status.knownValue ==
        KnownStatusViewStatus.appBskyActorStatusLive;
    if (!isLive) return const SizedBox.shrink();

    // If isActive is explicitly false, don't show.
    if (status!.isActive == false) return const SizedBox.shrink();

    if (compact) {
      return Padding(
        padding: const EdgeInsets.only(left: 4),
        child: Container(
          width: 8,
          height: 8,
          decoration: const BoxDecoration(
            color: AlfColors.red3,
            shape: BoxShape.circle,
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AlfColors.red3,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        'LIVE',
        style: AlfTypography.textXs.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 10,
        ),
      ),
    );
  }
}
