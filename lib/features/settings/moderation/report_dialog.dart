import 'package:atproto/com_atproto_admin_defs.dart';
import 'package:atproto/com_atproto_moderation_createreport.dart';
import 'package:atproto/com_atproto_moderation_defs.dart';
import 'package:atproto/com_atproto_repo_strongref.dart' as strong_ref;
import 'package:bluesky/app_bsky_feed_defs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

/// Report reasons mapped to user-friendly labels.
final _reportReasons = <(String, KnownReasonType)>[
  ('Spam', KnownReasonType.comAtprotoModerationDefsReasonSpam),
  ('Misleading', KnownReasonType.comAtprotoModerationDefsReasonMisleading),
  ('Unwanted sexual content', KnownReasonType.comAtprotoModerationDefsReasonSexual),
  ('Rude', KnownReasonType.comAtprotoModerationDefsReasonRude),
  ('Violates community guidelines', KnownReasonType.comAtprotoModerationDefsReasonViolation),
  ('Other', KnownReasonType.comAtprotoModerationDefsReasonOther),
];

/// Shows a report dialog for a post.
Future<void> showReportPostDialog({
  required BuildContext context,
  required WidgetRef ref,
  required PostView post,
}) {
  return _showReportDialog(
    context: context,
    ref: ref,
    title: 'Report post',
    subject: UModerationCreateReportSubject.repoStrongRef(
      data: strong_ref.RepoStrongRef(uri: post.uri, cid: post.cid),
    ),
  );
}

/// Shows a report dialog for an account.
Future<void> showReportAccountDialog({
  required BuildContext context,
  required WidgetRef ref,
  required String did,
}) {
  return _showReportDialog(
    context: context,
    ref: ref,
    title: 'Report account',
    subject: UModerationCreateReportSubject.repoRef(
      data: RepoRef(did: did),
    ),
  );
}

Future<void> _showReportDialog({
  required BuildContext context,
  required WidgetRef ref,
  required String title,
  required UModerationCreateReportSubject subject,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (context) => _ReportSheet(
      title: title,
      subject: subject,
      ref: ref,
    ),
  );
}

class _ReportSheet extends StatefulWidget {
  const _ReportSheet({
    required this.title,
    required this.subject,
    required this.ref,
  });

  final String title;
  final UModerationCreateReportSubject subject;
  final WidgetRef ref;

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  KnownReasonType? _selectedReason;
  final _detailsController = TextEditingController();
  bool _submitting = false;

  Future<void> _submit() async {
    if (_selectedReason == null) return;

    setState(() => _submitting = true);
    try {
      final bsky = widget.ref.read(blueskyProvider);
      await bsky.atproto.moderation.createReport(
        reasonType: ReasonType.knownValue(data: _selectedReason!),
        reason: _detailsController.text.trim().isNotEmpty
            ? _detailsController.text.trim()
            : null,
        subject: widget.subject,
      );
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Report submitted. Thank you.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to submit report: $e')),
        );
        setState(() => _submitting = false);
      }
    }
  }

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                widget.title,
                style: AlfTypography.titleSm.copyWith(color: palette.text),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Why are you reporting this?',
                style: AlfTypography.textSm.copyWith(color: palette.textLight),
              ),
            ),
            const SizedBox(height: 8),
            RadioGroup<KnownReasonType>(
              groupValue: _selectedReason,
              onChanged: (v) => setState(() => _selectedReason = v),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (label, reason) in _reportReasons)
                    ListTile(
                      leading: Radio<KnownReasonType>(value: reason),
                      title: Text(
                        label,
                        style: AlfTypography.textSm
                            .copyWith(color: palette.text),
                      ),
                      onTap: () => setState(() => _selectedReason = reason),
                      dense: true,
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _detailsController,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: 'Additional details (optional)',
                  hintStyle:
                      AlfTypography.textSm.copyWith(color: palette.textLight),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed:
                      _selectedReason != null && !_submitting ? _submit : null,
                  child: _submitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Submit report'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
