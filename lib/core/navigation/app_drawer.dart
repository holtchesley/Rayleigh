import 'package:bluesky/app_bsky_actor_defs.dart' hide ListView;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:rayleigh/shared/widgets/live_status_badge.dart';
import 'package:rayleigh/shared/widgets/verification_badge.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../features/bookmarks/bookmarks_screen.dart';
import '../../features/lists/lists_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/feeds/discover_feeds_screen.dart';
import '../../features/settings/settings_screen.dart';

/// The app side drawer with profile card, nav links, and footer.
class AppDrawer extends ConsumerWidget {
  const AppDrawer({
    super.key,
    required this.currentTabIndex,
    required this.onTabSelected,
  });

  final int currentTabIndex;
  final void Function(int index) onTabSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPaletteProvider.of(context);
    final session = ref.watch(sessionProvider).value;

    return Drawer(
      backgroundColor: palette.background,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Profile card
            _ProfileCard(palette: palette),
            const Divider(),

            // Navigation links
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _DrawerNavItem(
                    icon: Icons.home_outlined,
                    activeIcon: Icons.home,
                    label: 'Home',
                    isActive: currentTabIndex == 0,
                    palette: palette,
                    onTap: () {
                      Navigator.pop(context);
                      onTabSelected(0);
                    },
                  ),
                  _DrawerNavItem(
                    icon: Icons.search_outlined,
                    activeIcon: Icons.search,
                    label: 'Explore',
                    isActive: currentTabIndex == 1,
                    palette: palette,
                    onTap: () {
                      Navigator.pop(context);
                      onTabSelected(1);
                    },
                  ),
                  _DrawerNavItem(
                    icon: Icons.notifications_outlined,
                    activeIcon: Icons.notifications,
                    label: 'Notifications',
                    isActive: currentTabIndex == 2,
                    palette: palette,
                    onTap: () {
                      Navigator.pop(context);
                      onTabSelected(2);
                    },
                  ),
                  _DrawerNavItem(
                    icon: Icons.mail_outlined,
                    activeIcon: Icons.mail,
                    label: 'Chat',
                    isActive: currentTabIndex == 3,
                    palette: palette,
                    onTap: () {
                      Navigator.pop(context);
                      onTabSelected(3);
                    },
                  ),
                  const Divider(),
                  _DrawerNavItem(
                    icon: Icons.dynamic_feed_outlined,
                    activeIcon: Icons.dynamic_feed,
                    label: 'Feeds',
                    isActive: false,
                    palette: palette,
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const DiscoverFeedsScreen(),
                      ));
                    },
                  ),
                  _DrawerNavItem(
                    icon: Icons.list_outlined,
                    activeIcon: Icons.list,
                    label: 'Lists',
                    isActive: false,
                    palette: palette,
                    onTap: () {
                      Navigator.pop(context);
                      final did = session?.did;
                      if (did != null) {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => ListsScreen(actor: did),
                        ));
                      }
                    },
                  ),
                  _DrawerNavItem(
                    icon: Icons.bookmark_border,
                    activeIcon: Icons.bookmark,
                    label: 'Saved',
                    isActive: false,
                    palette: palette,
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const BookmarksScreen(),
                      ));
                    },
                  ),
                  _DrawerNavItem(
                    icon: Icons.person_outlined,
                    activeIcon: Icons.person,
                    label: 'Profile',
                    isActive: currentTabIndex == 4,
                    palette: palette,
                    onTap: () {
                      Navigator.pop(context);
                      onTabSelected(4);
                    },
                  ),
                  const Divider(),
                  _DrawerNavItem(
                    icon: Icons.settings_outlined,
                    activeIcon: Icons.settings,
                    label: 'Settings',
                    isActive: false,
                    palette: palette,
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const SettingsScreen(),
                      ));
                    },
                  ),
                ],
              ),
            ),

            // Footer links
            const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AlfTokens.spaceLg,
                vertical: AlfTokens.spaceSm,
              ),
              child: Wrap(
                spacing: AlfTokens.spaceLg,
                runSpacing: AlfTokens.spaceXs,
                children: [
                  _FooterLink(
                    label: 'Feedback',
                    palette: palette,
                    onTap: () => launchUrl(
                      Uri.parse('mailto:support@bsky.app?subject=Rayleigh%20Feedback'),
                    ),
                  ),
                  _FooterLink(
                    label: 'Help',
                    palette: palette,
                    onTap: () => launchUrl(
                      Uri.parse('https://blueskyweb.zendesk.com/hc/en-us'),
                    ),
                  ),
                  _FooterLink(
                    label: 'Terms',
                    palette: palette,
                    onTap: () => launchUrl(
                      Uri.parse('https://bsky.social/about/support/tos'),
                    ),
                  ),
                  _FooterLink(
                    label: 'Privacy',
                    palette: palette,
                    onTap: () => launchUrl(
                      Uri.parse('https://bsky.social/about/support/privacy-policy'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileCard extends ConsumerWidget {
  const _ProfileCard({required this.palette});
  final AppPalette palette;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider).value;
    if (session == null) return const SizedBox(height: AlfTokens.spaceLg);

    // Fetch profile to get display name, avatar, counts.
    final profileAsync = ref.watch(_drawerProfileProvider);

    return Padding(
      padding: const EdgeInsets.all(AlfTokens.spaceLg),
      child: profileAsync.when(
        loading: () => const SizedBox(height: 60),
        error: (_, _) => Text(
          '@${session.handle}',
          style: AlfTypography.textMd.copyWith(color: palette.text),
        ),
        data: (profile) {
          if (profile == null) {
            return Text(
              '@${session.handle}',
              style: AlfTypography.textMd.copyWith(color: palette.text),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Avatar
              CircleAvatar(
                radius: 28,
                backgroundImage: profile.avatar != null
                    ? CachedNetworkImageProvider(profile.avatar!)
                    : null,
                child: profile.avatar == null
                    ? const Icon(Icons.person, size: 28)
                    : null,
              ),
              const SizedBox(height: AlfTokens.spaceSm),
              // Display name + verification + live status
              Row(
                children: [
                  Flexible(
                    child: Text(
                      profile.displayName ?? profile.handle,
                      style:
                          AlfTypography.titleSm.copyWith(color: palette.text),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  VerificationBadge(verification: profile.verification),
                  LiveStatusBadge(status: profile.status, compact: true),
                ],
              ),
              Text(
                '@${profile.handle}',
                style: AlfTypography.textSm.copyWith(color: palette.textLight),
              ),
              const SizedBox(height: AlfTokens.spaceSm),
              // Follower/following counts
              Row(
                children: [
                  Text(
                    '${_compact(profile.followersCount ?? 0)}',
                    style: AlfTypography.textSmBold.copyWith(color: palette.text),
                  ),
                  Text(
                    ' followers',
                    style:
                        AlfTypography.textSm.copyWith(color: palette.textLight),
                  ),
                  const SizedBox(width: AlfTokens.spaceMd),
                  Text(
                    '${_compact(profile.followsCount ?? 0)}',
                    style: AlfTypography.textSmBold.copyWith(color: palette.text),
                  ),
                  Text(
                    ' following',
                    style:
                        AlfTypography.textSm.copyWith(color: palette.textLight),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  static String _compact(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return n.toString();
  }
}

/// Provider that fetches the logged-in user's profile for the drawer.
final _drawerProfileProvider = FutureProvider.autoDispose((ref) async {
  final bsky = ref.watch(blueskyProvider);
  final session = ref.watch(sessionProvider).value;
  if (session == null) return null;
  final resp = await bsky.actor.getProfile(actor: session.did);
  return resp.data;
});

class _DrawerNavItem extends StatelessWidget {
  const _DrawerNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isActive,
    required this.palette,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isActive;
  final AppPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(
        isActive ? activeIcon : icon,
        color: isActive ? palette.text : palette.icon,
      ),
      title: Text(
        label,
        style: isActive
            ? AlfTypography.textMdBold.copyWith(color: palette.text)
            : AlfTypography.textMd.copyWith(color: palette.text),
      ),
      onTap: onTap,
    );
  }
}

class _FooterLink extends StatelessWidget {
  const _FooterLink({
    required this.label,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final AppPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Text(
        label,
        style: AlfTypography.textXs.copyWith(color: palette.textLight),
      ),
    );
  }
}
