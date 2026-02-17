import 'package:bluesky/app_bsky_notification_defs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

/// Notification preference settings — 13 categories with push, list, and
/// audience filter controls.
class NotificationPreferencesScreen extends ConsumerStatefulWidget {
  const NotificationPreferencesScreen({super.key});

  @override
  ConsumerState<NotificationPreferencesScreen> createState() =>
      _NotificationPreferencesScreenState();
}

class _NotificationPreferencesScreenState
    extends ConsumerState<NotificationPreferencesScreen> {
  Preferences? _prefs;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.notification.getPreferences();
      if (mounted) setState(() => _prefs = resp.data.preferences);
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save({
    ChatPreference? chat,
    FilterablePreference? follow,
    FilterablePreference? like,
    FilterablePreference? likeViaRepost,
    FilterablePreference? mention,
    FilterablePreference? quote,
    FilterablePreference? reply,
    FilterablePreference? repost,
    FilterablePreference? repostViaRepost,
    Preference? starterpackJoined,
    Preference? subscribedPost,
    Preference? unverified,
    Preference? verified,
  }) async {
    setState(() => _saving = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.notification.putPreferencesV2(
        chat: chat,
        follow: follow,
        like: like,
        likeViaRepost: likeViaRepost,
        mention: mention,
        quote: quote,
        reply: reply,
        repost: repost,
        repostViaRepost: repostViaRepost,
        starterpackJoined: starterpackJoined,
        subscribedPost: subscribedPost,
        unverified: unverified,
        verified: verified,
      );
      if (mounted) setState(() => _prefs = resp.data.preferences);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save: $e')),
        );
      }
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (_saving)
            const Padding(
              padding: EdgeInsets.only(right: AlfTokens.spaceMd),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _prefs == null
              ? Center(
                  child: Text('Could not load preferences',
                      style: AlfTypography.textMd
                          .copyWith(color: palette.textLight)),
                )
              : ListView(
                  children: [
                    _SectionHeader(
                        title: 'Social', palette: palette),
                    _FilterableRow(
                      label: 'Likes',
                      icon: Icons.favorite_border,
                      pref: _prefs!.like,
                      palette: palette,
                      onChanged: (p) => _save(like: p),
                    ),
                    _FilterableRow(
                      label: 'Replies',
                      icon: Icons.chat_bubble_outline,
                      pref: _prefs!.reply,
                      palette: palette,
                      onChanged: (p) => _save(reply: p),
                    ),
                    _FilterableRow(
                      label: 'Mentions',
                      icon: Icons.alternate_email,
                      pref: _prefs!.mention,
                      palette: palette,
                      onChanged: (p) => _save(mention: p),
                    ),
                    _FilterableRow(
                      label: 'Quotes',
                      icon: Icons.format_quote,
                      pref: _prefs!.quote,
                      palette: palette,
                      onChanged: (p) => _save(quote: p),
                    ),
                    _FilterableRow(
                      label: 'Reposts',
                      icon: Icons.repeat,
                      pref: _prefs!.repost,
                      palette: palette,
                      onChanged: (p) => _save(repost: p),
                    ),
                    _FilterableRow(
                      label: 'New followers',
                      icon: Icons.person_add_outlined,
                      pref: _prefs!.follow,
                      palette: palette,
                      onChanged: (p) => _save(follow: p),
                    ),
                    const Divider(),

                    _SectionHeader(
                        title: 'Activity', palette: palette),
                    _FilterableRow(
                      label: 'Likes on reposts',
                      icon: Icons.favorite_border,
                      pref: _prefs!.likeViaRepost,
                      palette: palette,
                      onChanged: (p) => _save(likeViaRepost: p),
                    ),
                    _FilterableRow(
                      label: 'Reposts of reposts',
                      icon: Icons.repeat,
                      pref: _prefs!.repostViaRepost,
                      palette: palette,
                      onChanged: (p) => _save(repostViaRepost: p),
                    ),
                    const Divider(),

                    _SectionHeader(
                        title: 'Other', palette: palette),
                    _SimpleRow(
                      label: 'Subscribed posts',
                      icon: Icons.notifications_active_outlined,
                      pref: _prefs!.subscribedPost,
                      palette: palette,
                      onChanged: (p) => _save(subscribedPost: p),
                    ),
                    _SimpleRow(
                      label: 'Starter pack joins',
                      icon: Icons.backpack_outlined,
                      pref: _prefs!.starterpackJoined,
                      palette: palette,
                      onChanged: (p) => _save(starterpackJoined: p),
                    ),
                    _SimpleRow(
                      label: 'Verified',
                      icon: Icons.verified_outlined,
                      pref: _prefs!.verified,
                      palette: palette,
                      onChanged: (p) => _save(verified: p),
                    ),
                    _SimpleRow(
                      label: 'Unverified',
                      icon: Icons.gpp_bad_outlined,
                      pref: _prefs!.unverified,
                      palette: palette,
                      onChanged: (p) => _save(unverified: p),
                    ),
                    const Divider(),

                    _SectionHeader(
                        title: 'Messages', palette: palette),
                    _ChatRow(
                      pref: _prefs!.chat,
                      palette: palette,
                      onChanged: (p) => _save(chat: p),
                    ),
                    const SizedBox(height: AlfTokens.space2xl),
                  ],
                ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.palette});
  final String title;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AlfTokens.spaceLg, AlfTokens.spaceLg,
        AlfTokens.spaceLg, AlfTokens.spaceSm,
      ),
      child: Text(
        title,
        style: AlfTypography.textSmBold.copyWith(color: palette.textLight),
      ),
    );
  }
}

class _FilterableRow extends StatelessWidget {
  const _FilterableRow({
    required this.label,
    required this.icon,
    required this.pref,
    required this.palette,
    required this.onChanged,
  });

  final String label;
  final IconData icon;
  final FilterablePreference pref;
  final AppPalette palette;
  final ValueChanged<FilterablePreference> onChanged;

  bool get _isAll =>
      pref.include.knownValue ==
      KnownFilterablePreferenceInclude.all;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AlfTokens.spaceLg,
        vertical: AlfTokens.spaceXs,
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: palette.icon),
          const SizedBox(width: AlfTokens.spaceSm),
          Expanded(
            child: Text(label,
                style: AlfTypography.textSm.copyWith(color: palette.text)),
          ),
          // Audience filter
          GestureDetector(
            onTap: () {
              final newInclude = _isAll
                  ? FilterablePreferenceInclude.knownValue(
                      data: KnownFilterablePreferenceInclude.follows)
                  : FilterablePreferenceInclude.knownValue(
                      data: KnownFilterablePreferenceInclude.all);
              onChanged(FilterablePreference(
                include: newInclude,
                list: pref.list,
                push: pref.push,
              ));
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: palette.backgroundLight,
                borderRadius: BorderRadius.circular(AlfTokens.radiusXs),
              ),
              child: Text(
                _isAll ? 'All' : 'Following',
                style: AlfTypography.textXs.copyWith(color: palette.textLight),
              ),
            ),
          ),
          const SizedBox(width: AlfTokens.spaceSm),
          // Push toggle
          _MiniToggle(
            icon: Icons.notifications_outlined,
            enabled: pref.push,
            palette: palette,
            onTap: () => onChanged(FilterablePreference(
              include: pref.include,
              list: pref.list,
              push: !pref.push,
            )),
          ),
          const SizedBox(width: AlfTokens.spaceXs),
          // List toggle
          _MiniToggle(
            icon: Icons.list,
            enabled: pref.list,
            palette: palette,
            onTap: () => onChanged(FilterablePreference(
              include: pref.include,
              list: !pref.list,
              push: pref.push,
            )),
          ),
        ],
      ),
    );
  }
}

class _SimpleRow extends StatelessWidget {
  const _SimpleRow({
    required this.label,
    required this.icon,
    required this.pref,
    required this.palette,
    required this.onChanged,
  });

  final String label;
  final IconData icon;
  final Preference pref;
  final AppPalette palette;
  final ValueChanged<Preference> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AlfTokens.spaceLg,
        vertical: AlfTokens.spaceXs,
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: palette.icon),
          const SizedBox(width: AlfTokens.spaceSm),
          Expanded(
            child: Text(label,
                style: AlfTypography.textSm.copyWith(color: palette.text)),
          ),
          _MiniToggle(
            icon: Icons.notifications_outlined,
            enabled: pref.push,
            palette: palette,
            onTap: () => onChanged(Preference(
              list: pref.list,
              push: !pref.push,
            )),
          ),
          const SizedBox(width: AlfTokens.spaceXs),
          _MiniToggle(
            icon: Icons.list,
            enabled: pref.list,
            palette: palette,
            onTap: () => onChanged(Preference(
              list: !pref.list,
              push: pref.push,
            )),
          ),
        ],
      ),
    );
  }
}

class _ChatRow extends StatelessWidget {
  const _ChatRow({
    required this.pref,
    required this.palette,
    required this.onChanged,
  });

  final ChatPreference pref;
  final AppPalette palette;
  final ValueChanged<ChatPreference> onChanged;

  bool get _isAll =>
      pref.include.knownValue == KnownChatPreferenceInclude.all;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AlfTokens.spaceLg,
        vertical: AlfTokens.spaceXs,
      ),
      child: Row(
        children: [
          Icon(Icons.chat_outlined, size: 20, color: palette.icon),
          const SizedBox(width: AlfTokens.spaceSm),
          Expanded(
            child: Text('Direct messages',
                style: AlfTypography.textSm.copyWith(color: palette.text)),
          ),
          GestureDetector(
            onTap: () {
              final newInclude = _isAll
                  ? ChatPreferenceInclude.knownValue(
                      data: KnownChatPreferenceInclude.accepted)
                  : ChatPreferenceInclude.knownValue(
                      data: KnownChatPreferenceInclude.all);
              onChanged(ChatPreference(
                include: newInclude,
                push: pref.push,
              ));
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: palette.backgroundLight,
                borderRadius: BorderRadius.circular(AlfTokens.radiusXs),
              ),
              child: Text(
                _isAll ? 'All' : 'Accepted',
                style: AlfTypography.textXs.copyWith(color: palette.textLight),
              ),
            ),
          ),
          const SizedBox(width: AlfTokens.spaceSm),
          _MiniToggle(
            icon: Icons.notifications_outlined,
            enabled: pref.push,
            palette: palette,
            onTap: () => onChanged(ChatPreference(
              include: pref.include,
              push: !pref.push,
            )),
          ),
        ],
      ),
    );
  }
}

class _MiniToggle extends StatelessWidget {
  const _MiniToggle({
    required this.icon,
    required this.enabled,
    required this.palette,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final AppPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Icon(
        icon,
        size: 20,
        color: enabled ? AlfColors.brandBlue : palette.textVeryLight,
      ),
    );
  }
}
