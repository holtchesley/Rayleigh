import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:flutter/material.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';

/// Displays a blue check badge if the user has valid verification.
///
/// Returns an empty SizedBox if the user is not verified or verification
/// data is not available.
class VerificationBadge extends StatelessWidget {
  const VerificationBadge({
    super.key,
    required this.verification,
    this.size = 16,
  });

  final VerificationState? verification;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (verification == null) return const SizedBox.shrink();

    final status = verification!.verifiedStatus;
    final isVerified = status.knownValue ==
        KnownVerificationStateVerifiedStatus.valid;

    if (!isVerified) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Icon(
        Icons.verified,
        size: size,
        color: AlfColors.brandBlue,
      ),
    );
  }
}
