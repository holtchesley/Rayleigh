import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:bluesky/app_bsky_labeler_defs.dart';
import 'package:bluesky/app_bsky_labeler_getservices.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

/// Screen to manage labeler subscriptions.
class LabelerSubscriptionsScreen extends ConsumerStatefulWidget {
  const LabelerSubscriptionsScreen({super.key});

  @override
  ConsumerState<LabelerSubscriptionsScreen> createState() =>
      _LabelerSubscriptionsScreenState();
}

class _LabelerSubscriptionsScreenState
    extends ConsumerState<LabelerSubscriptionsScreen> {
  bool _loading = true;
  List<LabelerPrefItem> _subscribedLabelers = [];
  Map<String, LabelerViewDetailed> _labelerDetails = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final prefs = await bsky.actor.getPreferences();

      for (final pref in prefs.data.preferences) {
        if (pref.isLabelersPref) {
          _subscribedLabelers = List.from(pref.labelersPref!.labelers);
          break;
        }
      }

      // Fetch detailed info for subscribed labelers.
      if (_subscribedLabelers.isNotEmpty) {
        try {
          final resp = await bsky.labeler.getServices(
            dids: _subscribedLabelers.map((l) => l.did).toList(),
            detailed: true,
          );
          for (final view in resp.data.views) {
            if (view.isLabelerViewDetailed) {
              final detailed = view.labelerViewDetailed!;
              _labelerDetails[detailed.creator.did] = detailed;
            }
          }
        } catch (_) {}
      }

      if (mounted) setState(() => _loading = false);
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _unsubscribe(String did) async {
    setState(() => _saving = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final prefs = await bsky.actor.getPreferences();

      final updatedPrefs = <UPreferences>[];
      for (final pref in prefs.data.preferences) {
        if (pref.isLabelersPref) {
          final updated = pref.labelersPref!.labelers
              .where((l) => l.did != did)
              .toList();
          updatedPrefs.add(UPreferences.labelersPref(
            data: LabelersPref(labelers: updated),
          ));
        } else {
          updatedPrefs.add(pref);
        }
      }

      await bsky.actor.putPreferences(preferences: updatedPrefs);

      setState(() {
        _subscribedLabelers.removeWhere((l) => l.did == did);
        _labelerDetails.remove(did);
        _saving = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unsubscribed from labeler')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e')),
        );
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _subscribeByDid() async {
    final controller = TextEditingController();
    final did = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Subscribe to Labeler'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'did:plc:...',
            labelText: 'Labeler DID',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Subscribe'),
          ),
        ],
      ),
    );
    if (did == null || did.isEmpty) return;

    setState(() => _saving = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final prefs = await bsky.actor.getPreferences();

      final updatedPrefs = <UPreferences>[];
      bool foundLabelersPref = false;

      for (final pref in prefs.data.preferences) {
        if (pref.isLabelersPref) {
          foundLabelersPref = true;
          final existing = pref.labelersPref!.labelers;
          if (existing.any((l) => l.did == did)) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Already subscribed')),
              );
            }
            setState(() => _saving = false);
            return;
          }
          updatedPrefs.add(UPreferences.labelersPref(
            data: LabelersPref(
              labelers: [...existing, LabelerPrefItem(did: did)],
            ),
          ));
        } else {
          updatedPrefs.add(pref);
        }
      }

      if (!foundLabelersPref) {
        updatedPrefs.add(UPreferences.labelersPref(
          data: LabelersPref(labelers: [LabelerPrefItem(did: did)]),
        ));
      }

      await bsky.actor.putPreferences(preferences: updatedPrefs);
      await _load();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Subscribed to labeler')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Labeler Subscriptions'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: _saving ? null : _subscribeByDid,
            tooltip: 'Subscribe to labeler',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _subscribedLabelers.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AlfTokens.spaceLg),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.label_outline,
                            size: 48, color: palette.textLight),
                        const SizedBox(height: AlfTokens.spaceSm),
                        Text(
                          'No labeler subscriptions',
                          style: AlfTypography.textMd
                              .copyWith(color: palette.textLight),
                        ),
                        const SizedBox(height: AlfTokens.spaceSm),
                        Text(
                          'Subscribe to third-party moderation labelers '
                          'to get additional content labels.',
                          style: AlfTypography.textSm
                              .copyWith(color: palette.textLight),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  itemCount: _subscribedLabelers.length,
                  itemBuilder: (context, index) {
                    final labeler = _subscribedLabelers[index];
                    final details = _labelerDetails[labeler.did];
                    return _LabelerTile(
                      did: labeler.did,
                      details: details,
                      palette: palette,
                      onUnsubscribe: () => _unsubscribe(labeler.did),
                    );
                  },
                ),
    );
  }
}

class _LabelerTile extends StatelessWidget {
  const _LabelerTile({
    required this.did,
    this.details,
    required this.palette,
    this.onUnsubscribe,
  });

  final String did;
  final LabelerViewDetailed? details;
  final AppPalette palette;
  final VoidCallback? onUnsubscribe;

  @override
  Widget build(BuildContext context) {
    final name = details?.creator.displayName ?? did;
    final handle = details?.creator.handle;
    final labelCount = details?.policies.labelValues.length ?? 0;

    return ListTile(
      leading: Icon(Icons.label, color: AlfColors.brandBlue),
      title: Text(
        name,
        style: AlfTypography.textSmBold.copyWith(color: palette.text),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (handle != null)
            Text(
              '@$handle',
              style: AlfTypography.textXs.copyWith(color: palette.textLight),
            ),
          Text(
            '$labelCount label definitions',
            style: AlfTypography.textXs.copyWith(color: palette.textLight),
          ),
        ],
      ),
      trailing: IconButton(
        icon: Icon(Icons.remove_circle_outline, color: AlfColors.red3),
        onPressed: onUnsubscribe,
        tooltip: 'Unsubscribe',
      ),
      isThreeLine: handle != null,
    );
  }
}
