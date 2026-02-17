import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';

/// Known global label identifiers and their default visibility.
enum LabelId {
  porn('porn', 'Adult Content', 'Explicit sexual images', true),
  sexual('sexual', 'Sexually Suggestive', 'Does not include nudity', true),
  nudity('nudity', 'Non-sexual Nudity', 'E.g. artistic nudes', true),
  graphicMedia('graphic-media', 'Graphic Media',
      'Explicit or potentially disturbing media', false);

  const LabelId(this.value, this.name, this.description, this.isAdultOnly);
  final String value;
  @override
  final String name;
  final String description;
  final bool isAdultOnly;

  static LabelId? fromValue(String val) {
    for (final id in values) {
      if (id.value == val) return id;
    }
    return null;
  }
}

/// Resolved visibility for a content label.
enum LabelVisibility {
  hide,
  warn,
  show,
  ignore;

  static LabelVisibility fromKnown(KnownContentLabelPrefVisibility known) {
    switch (known) {
      case KnownContentLabelPrefVisibility.hide:
        return LabelVisibility.hide;
      case KnownContentLabelPrefVisibility.warn:
        return LabelVisibility.warn;
      case KnownContentLabelPrefVisibility.show:
      case KnownContentLabelPrefVisibility.ignore:
        return LabelVisibility.ignore;
    }
  }
}

/// Holds the user's content moderation preferences.
class ContentModerationPrefs {
  const ContentModerationPrefs({
    required this.adultContentEnabled,
    required this.labelPrefs,
  });

  /// Whether adult content is enabled (requires birth date).
  final bool adultContentEnabled;

  /// Per-label visibility map. Key is the label string (e.g. 'porn').
  final Map<String, LabelVisibility> labelPrefs;

  /// Default prefs: adult content off, all labels warn.
  static const defaults = ContentModerationPrefs(
    adultContentEnabled: false,
    labelPrefs: {
      'porn': LabelVisibility.hide,
      'sexual': LabelVisibility.hide,
      'nudity': LabelVisibility.warn,
      'graphic-media': LabelVisibility.warn,
    },
  );

  /// Get the effective visibility for a label, accounting for adult content toggle.
  LabelVisibility visibilityFor(String label) {
    final labelId = LabelId.fromValue(label);

    // If it's an adult label and adult content is disabled, always hide.
    if (labelId != null && labelId.isAdultOnly && !adultContentEnabled) {
      return LabelVisibility.hide;
    }

    return labelPrefs[label] ?? LabelVisibility.warn;
  }

  ContentModerationPrefs copyWith({
    bool? adultContentEnabled,
    Map<String, LabelVisibility>? labelPrefs,
  }) {
    return ContentModerationPrefs(
      adultContentEnabled: adultContentEnabled ?? this.adultContentEnabled,
      labelPrefs: labelPrefs ?? this.labelPrefs,
    );
  }
}

/// Provider that loads and exposes content moderation preferences.
class ContentLabelPrefsNotifier extends Notifier<ContentModerationPrefs> {
  @override
  ContentModerationPrefs build() {
    // Load async on init.
    _load();
    return ContentModerationPrefs.defaults;
  }

  Future<void> _load() async {
    try {
      final bsky = ref.read(blueskyProvider);
      final prefs = await bsky.actor.getPreferences();
      final allPrefs = prefs.data.preferences;

      bool adultEnabled = false;
      final labelMap = Map<String, LabelVisibility>.from(
        ContentModerationPrefs.defaults.labelPrefs,
      );

      for (final pref in allPrefs) {
        if (pref.isAdultContentPref) {
          adultEnabled = pref.adultContentPref!.enabled;
        }
        if (pref.isContentLabelPref) {
          final clp = pref.contentLabelPref!;
          // Only handle global labels (no labelerDid) for now.
          if (clp.labelerDid == null) {
            final known = clp.visibility.knownValue;
            if (known != null) {
              labelMap[clp.label] = LabelVisibility.fromKnown(known);
            }
          }
        }
      }

      state = ContentModerationPrefs(
        adultContentEnabled: adultEnabled,
        labelPrefs: labelMap,
      );
    } catch (_) {
      // Keep defaults on error.
    }
  }

  /// Reload preferences from the server.
  Future<void> refresh() async {
    await _load();
  }

  /// Set the adult content toggle and persist to server.
  Future<void> setAdultContentEnabled(bool enabled) async {
    state = state.copyWith(adultContentEnabled: enabled);
    await _saveAdultContentPref(enabled);
  }

  /// Set a label's visibility and persist to server.
  Future<void> setLabelVisibility(String label, LabelVisibility vis) async {
    final updated = Map<String, LabelVisibility>.from(state.labelPrefs);
    updated[label] = vis;
    state = state.copyWith(labelPrefs: updated);
    await _saveLabelPref(label, vis);
  }

  Future<void> _saveAdultContentPref(bool enabled) async {
    try {
      final bsky = ref.read(blueskyProvider);
      final prefs = await bsky.actor.getPreferences();
      final allPrefs = List<UPreferences>.from(prefs.data.preferences);

      // Find and replace or add AdultContentPref.
      final idx = allPrefs.indexWhere((p) => p.isAdultContentPref);
      final newPref = UPreferences.adultContentPref(
        data: AdultContentPref(enabled: enabled),
      );

      if (idx >= 0) {
        allPrefs[idx] = newPref;
      } else {
        allPrefs.add(newPref);
      }

      await bsky.actor.putPreferences(preferences: allPrefs);
    } catch (_) {}
  }

  Future<void> _saveLabelPref(String label, LabelVisibility vis) async {
    try {
      final bsky = ref.read(blueskyProvider);
      final prefs = await bsky.actor.getPreferences();
      final allPrefs = List<UPreferences>.from(prefs.data.preferences);

      // Remove existing pref for this label (global only).
      allPrefs.removeWhere(
        (p) =>
            p.isContentLabelPref &&
            p.contentLabelPref!.label == label &&
            p.contentLabelPref!.labelerDid == null,
      );

      // Map our enum to the API enum.
      final KnownContentLabelPrefVisibility apiVis;
      switch (vis) {
        case LabelVisibility.hide:
          apiVis = KnownContentLabelPrefVisibility.hide;
        case LabelVisibility.warn:
          apiVis = KnownContentLabelPrefVisibility.warn;
        case LabelVisibility.show:
        case LabelVisibility.ignore:
          apiVis = KnownContentLabelPrefVisibility.ignore;
      }

      allPrefs.add(UPreferences.contentLabelPref(
        data: ContentLabelPref(
          label: label,
          visibility: ContentLabelPrefVisibility.knownValue(data: apiVis),
        ),
      ));

      await bsky.actor.putPreferences(preferences: allPrefs);
    } catch (_) {}
  }
}

final contentLabelPrefsProvider =
    NotifierProvider<ContentLabelPrefsNotifier, ContentModerationPrefs>(
  ContentLabelPrefsNotifier.new,
);
