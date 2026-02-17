import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

/// Known regional moderation labelers.
const _regionalLabelers = <_RegionalLabeler>[
  _RegionalLabeler(
    did: 'did:plc:ar7c4by46qjdydhdevvrndac',
    name: 'Bluesky Moderation (Global)',
    region: 'Global',
    description: 'Default Bluesky moderation service.',
    removable: false,
  ),
  _RegionalLabeler(
    did: 'did:plc:e4elbtctnfqocyfcml6h2lf5',
    name: 'EU Digital Services Act',
    region: 'EU',
    description: 'Compliance labeler for EU DSA regulations.',
    removable: false,
  ),
];

class _RegionalLabeler {
  const _RegionalLabeler({
    required this.did,
    required this.name,
    required this.region,
    required this.description,
    required this.removable,
  });

  final String did;
  final String name;
  final String region;
  final String description;
  final bool removable;
}

/// Shows regional moderation authority labelers with auto-subscription.
class RegionalLabelersScreen extends ConsumerStatefulWidget {
  const RegionalLabelersScreen({super.key});

  @override
  ConsumerState<RegionalLabelersScreen> createState() =>
      _RegionalLabelersScreenState();
}

class _RegionalLabelersScreenState
    extends ConsumerState<RegionalLabelersScreen> {
  final Set<String> _subscribedDids = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadSubscriptions();
  }

  Future<void> _loadSubscriptions() async {
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.actor.getPreferences();
      for (final pref in resp.data.preferences) {
        if (pref.isLabelersPref) {
          final labelers = pref.labelersPref!.labelers;
          for (final labeler in labelers) {
            _subscribedDids.add(labeler.did);
          }
          break;
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _toggleSubscription(_RegionalLabeler labeler) async {
    if (!labeler.removable && _subscribedDids.contains(labeler.did)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This labeler cannot be removed'),
        ),
      );
      return;
    }

    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.actor.getPreferences();
      final prefs = resp.data.preferences.toList();

      // Find existing labelers pref.
      List<LabelerPrefItem> labelerItems = [];
      for (final pref in prefs) {
        if (pref.isLabelersPref) {
          labelerItems = pref.labelersPref!.labelers.toList();
          break;
        }
      }
      prefs.removeWhere((p) => p.isLabelersPref);

      final isSubscribed = _subscribedDids.contains(labeler.did);
      if (isSubscribed) {
        labelerItems.removeWhere((l) => l.did == labeler.did);
        _subscribedDids.remove(labeler.did);
      } else {
        labelerItems.add(LabelerPrefItem(did: labeler.did));
        _subscribedDids.add(labeler.did);
      }

      prefs.add(UPreferences.labelersPref(
        data: LabelersPref(labelers: labelerItems),
      ));
      await bsky.actor.putPreferences(preferences: prefs);
      setState(() {});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Regional Authorities')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                Padding(
                  padding: const EdgeInsets.all(AlfTokens.spaceLg),
                  child: Text(
                    'Regional moderation authorities enforce local content regulations. '
                    'Required labelers cannot be unsubscribed.',
                    style: AlfTypography.textSm
                        .copyWith(color: palette.textLight),
                  ),
                ),
                for (final labeler in _regionalLabelers) ...[
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: palette.backgroundLight,
                      child: Text(
                        labeler.region.substring(0, 2),
                        style: AlfTypography.textXsBold
                            .copyWith(color: palette.text),
                      ),
                    ),
                    title: Text(
                      labeler.name,
                      style: AlfTypography.textSm
                          .copyWith(color: palette.text),
                    ),
                    subtitle: Text(
                      labeler.description,
                      style: AlfTypography.textXs
                          .copyWith(color: palette.textLight),
                    ),
                    trailing: _subscribedDids.contains(labeler.did)
                        ? labeler.removable
                            ? TextButton(
                                onPressed: () =>
                                    _toggleSubscription(labeler),
                                child: Text(
                                  'Unsubscribe',
                                  style: AlfTypography.textXs
                                      .copyWith(color: AlfColors.red3),
                                ),
                              )
                            : Icon(Icons.lock, size: 16,
                                color: palette.textLight)
                        : TextButton(
                            onPressed: () =>
                                _toggleSubscription(labeler),
                            child: Text(
                              'Subscribe',
                              style: AlfTypography.textXs
                                  .copyWith(color: AlfColors.brandBlue),
                            ),
                          ),
                  ),
                ],
              ],
            ),
    );
  }
}
