import 'package:atproto/com_atproto_admin_defs.dart' show RepoRef;
import 'package:atproto/com_atproto_moderation_createreport.dart';
import 'package:atproto/com_atproto_moderation_defs.dart';
import 'package:atproto/com_atproto_repo_strongref.dart';
import 'package:atproto_core/atproto_core.dart' show AtUri;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

/// Report categories with sub-reasons.
class ReportCategory {
  const ReportCategory({
    required this.label,
    required this.icon,
    required this.reasons,
  });

  final String label;
  final IconData icon;
  final List<ReportReason> reasons;
}

class ReportReason {
  const ReportReason({
    required this.label,
    required this.knownReason,
    this.description,
  });

  final String label;
  final KnownReasonType knownReason;
  final String? description;
}

const _categories = <ReportCategory>[
  ReportCategory(
    label: 'Spam',
    icon: Icons.report_outlined,
    reasons: [
      ReportReason(
        label: 'Spam',
        knownReason: KnownReasonType.comAtprotoModerationDefsReasonSpam,
        description: 'Excessive or unwanted content',
      ),
    ],
  ),
  ReportCategory(
    label: 'Unwanted sexual content',
    icon: Icons.do_not_disturb_on_outlined,
    reasons: [
      ReportReason(
        label: 'Unwanted sexual content',
        knownReason: KnownReasonType.comAtprotoModerationDefsReasonSexual,
        description: 'Sexual content that is not labeled or appropriate',
      ),
    ],
  ),
  ReportCategory(
    label: 'Anti-social behavior',
    icon: Icons.person_off_outlined,
    reasons: [
      ReportReason(
        label: 'Harassment',
        knownReason: KnownReasonType.comAtprotoModerationDefsReasonRude,
        description: 'Bullying, threats, or targeted harassment',
      ),
    ],
  ),
  ReportCategory(
    label: 'Illegal content',
    icon: Icons.gavel_outlined,
    reasons: [
      ReportReason(
        label: 'Illegal and urgent',
        knownReason: KnownReasonType.comAtprotoModerationDefsReasonViolation,
        description: 'Content that violates laws or presents an imminent danger',
      ),
    ],
  ),
  ReportCategory(
    label: 'Other',
    icon: Icons.flag_outlined,
    reasons: [
      ReportReason(
        label: 'Other',
        knownReason: KnownReasonType.comAtprotoModerationDefsReasonOther,
        description: 'Other issue not listed above',
      ),
    ],
  ),
  ReportCategory(
    label: 'Misleading',
    icon: Icons.warning_amber,
    reasons: [
      ReportReason(
        label: 'Misleading content',
        knownReason: KnownReasonType.comAtprotoModerationDefsReasonMisleading,
        description: 'Misleading accounts, impersonation, or misinformation',
      ),
    ],
  ),
];

/// Multi-step report flow screen.
class ReportFlowScreen extends ConsumerStatefulWidget {
  const ReportFlowScreen({
    super.key,
    required this.subjectUri,
    required this.subjectDid,
    this.subjectCid,
  });

  final String subjectUri;
  final String subjectDid;
  final String? subjectCid;

  @override
  ConsumerState<ReportFlowScreen> createState() => _ReportFlowScreenState();
}

class _ReportFlowScreenState extends ConsumerState<ReportFlowScreen> {
  int _step = 0; // 0 = category, 1 = reason, 2 = details, 3 = done
  ReportCategory? _selectedCategory;
  ReportReason? _selectedReason;
  final _detailsController = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_selectedReason == null) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final bsky = ref.read(blueskyProvider);

      // Build the subject — use repoStrongRef for posts, repoRef for accounts.
      final UModerationCreateReportSubject subject;
      if (widget.subjectCid != null) {
        subject = UModerationCreateReportSubject.repoStrongRef(
          data: RepoStrongRef(
            uri: AtUri(widget.subjectUri),
            cid: widget.subjectCid!,
          ),
        );
      } else {
        subject = UModerationCreateReportSubject.repoRef(
          data: RepoRef(did: widget.subjectDid),
        );
      }

      await bsky.atproto.moderation.createReport(
        reasonType: ReasonType.knownValue(
          data: _selectedReason!.knownReason,
        ),
        subject: subject,
        reason: _detailsController.text.trim().isNotEmpty
            ? _detailsController.text.trim()
            : null,
      );

      if (mounted) {
        setState(() {
          _step = 3;
          _submitting = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_step == 3 ? 'Report Sent' : 'Report'),
      ),
      body: switch (_step) {
        0 => _buildCategoryStep(palette),
        1 => _buildReasonStep(palette),
        2 => _buildDetailsStep(palette),
        3 => _buildDoneStep(palette),
        _ => const SizedBox.shrink(),
      },
    );
  }

  Widget _buildCategoryStep(AppPalette palette) {
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.all(AlfTokens.spaceLg),
          child: Text(
            'What type of issue would you like to report?',
            style: AlfTypography.textMd.copyWith(color: palette.text),
          ),
        ),
        for (final cat in _categories)
          ListTile(
            leading: Icon(cat.icon, color: palette.icon),
            title: Text(
              cat.label,
              style: AlfTypography.textSm.copyWith(color: palette.text),
            ),
            trailing:
                Icon(Icons.chevron_right, color: palette.textLight),
            onTap: () {
              setState(() {
                _selectedCategory = cat;
                if (cat.reasons.length == 1) {
                  _selectedReason = cat.reasons.first;
                  _step = 2;
                } else {
                  _step = 1;
                }
              });
            },
          ),
      ],
    );
  }

  Widget _buildReasonStep(AppPalette palette) {
    if (_selectedCategory == null) return const SizedBox.shrink();

    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.all(AlfTokens.spaceLg),
          child: Text(
            'Select the specific reason:',
            style: AlfTypography.textMd.copyWith(color: palette.text),
          ),
        ),
        for (final reason in _selectedCategory!.reasons)
          ListTile(
            title: Text(
              reason.label,
              style: AlfTypography.textSm.copyWith(color: palette.text),
            ),
            subtitle: reason.description != null
                ? Text(
                    reason.description!,
                    style: AlfTypography.textXs
                        .copyWith(color: palette.textLight),
                  )
                : null,
            trailing:
                Icon(Icons.chevron_right, color: palette.textLight),
            onTap: () {
              setState(() {
                _selectedReason = reason;
                _step = 2;
              });
            },
          ),
      ],
    );
  }

  Widget _buildDetailsStep(AppPalette palette) {
    return Padding(
      padding: const EdgeInsets.all(AlfTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Reporting: ${_selectedReason?.label ?? ''}',
            style: AlfTypography.textSmBold.copyWith(color: palette.text),
          ),
          const SizedBox(height: AlfTokens.spaceLg),
          Text(
            'Add any additional details (optional):',
            style: AlfTypography.textSm.copyWith(color: palette.textLight),
          ),
          const SizedBox(height: AlfTokens.spaceSm),
          TextField(
            controller: _detailsController,
            maxLines: 4,
            maxLength: 300,
            decoration: InputDecoration(
              hintText: 'Describe the issue...',
              hintStyle: AlfTypography.textSm
                  .copyWith(color: palette.textLight),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: AlfTokens.spaceSm),
            Text(
              _error!,
              style: AlfTypography.textXs
                  .copyWith(color: palette.negative500),
            ),
          ],
          const SizedBox(height: AlfTokens.spaceLg),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _submitting ? null : _submit,
              child: _submitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Submit Report'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDoneStep(AppPalette palette) {
    return Padding(
      padding: const EdgeInsets.all(AlfTokens.space2xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.check_circle, color: palette.positive500, size: 64),
          const SizedBox(height: AlfTokens.spaceLg),
          Text(
            'Report submitted',
            style: AlfTypography.titleSm.copyWith(color: palette.text),
          ),
          const SizedBox(height: AlfTokens.spaceSm),
          Text(
            'Thank you for reporting. Our moderation team will review this.',
            style: AlfTypography.textSm.copyWith(color: palette.textLight),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AlfTokens.space2xl),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
          const SizedBox(height: AlfTokens.spaceSm),
          OutlinedButton.icon(
            onPressed: () async {
              // Block the reported user.
              try {
                final bsky = ref.read(blueskyProvider);
                await bsky.graph.block.create(subject: widget.subjectDid);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('User blocked')),
                  );
                  Navigator.of(context).pop();
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Failed to block: $e')),
                  );
                }
              }
            },
            icon: Icon(Icons.block, color: AlfColors.red3),
            label: Text(
              'Block this user',
              style: AlfTypography.textSm.copyWith(color: AlfColors.red3),
            ),
          ),
        ],
      ),
    );
  }
}
