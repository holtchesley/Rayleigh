import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:url_launcher/url_launcher.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  void _openUrl(String url) {
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: ListView(
        children: [
          // App info header
          Padding(
            padding: const EdgeInsets.symmetric(
              vertical: AlfTokens.space2xl,
              horizontal: AlfTokens.spaceLg,
            ),
            child: Column(
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0066FF), Color(0xFF00BFFF)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(Icons.air, color: Colors.white, size: 40),
                ),
                const SizedBox(height: AlfTokens.spaceMd),
                Text(
                  'Rayleigh',
                  style: AlfTypography.titleLg.copyWith(color: palette.text),
                ),
                const SizedBox(height: 4),
                Text(
                  'v0.1.0',
                  style: AlfTypography.textSm
                      .copyWith(color: palette.textLight),
                ),
                const SizedBox(height: AlfTokens.spaceSm),
                Text(
                  'A Bluesky client built with Flutter',
                  style: AlfTypography.textSm
                      .copyWith(color: palette.textLight),
                ),
              ],
            ),
          ),
          const Divider(),

          // Links
          _LinkTile(
            icon: Icons.description_outlined,
            label: 'Terms of Service',
            palette: palette,
            onTap: () => _openUrl('https://bsky.social/about/support/tos'),
          ),
          _LinkTile(
            icon: Icons.privacy_tip_outlined,
            label: 'Privacy Policy',
            palette: palette,
            onTap: () =>
                _openUrl('https://bsky.social/about/support/privacy-policy'),
          ),
          _LinkTile(
            icon: Icons.gavel_outlined,
            label: 'Community Guidelines',
            palette: palette,
            onTap: () => _openUrl(
                'https://bsky.social/about/support/community-guidelines'),
          ),
          _LinkTile(
            icon: Icons.copyright_outlined,
            label: 'Copyright Policy',
            palette: palette,
            onTap: () => _openUrl(
                'https://bsky.social/about/support/copyright'),
          ),
          const Divider(),

          _LinkTile(
            icon: Icons.help_outline,
            label: 'Help & Support',
            palette: palette,
            onTap: () => _openUrl('https://blueskyweb.zendesk.com'),
          ),
          _LinkTile(
            icon: Icons.code,
            label: 'AT Protocol',
            palette: palette,
            onTap: () => _openUrl('https://atproto.com'),
          ),
          const Divider(),

          // Clear image cache
          ListTile(
            leading: Icon(Icons.cleaning_services_outlined,
                color: palette.icon),
            title: Text('Clear image cache',
                style: AlfTypography.textSm.copyWith(color: palette.text)),
            dense: true,
            onTap: () async {
              await DefaultCacheManager().emptyCache();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Image cache cleared')),
                );
              }
            },
          ),
          const Divider(),

          // Build info
          Padding(
            padding: const EdgeInsets.all(AlfTokens.spaceLg),
            child: Column(
              children: [
                Text(
                  'Built with Flutter + bluesky Dart',
                  style: AlfTypography.textXs
                      .copyWith(color: palette.textVeryLight),
                ),
                const SizedBox(height: 4),
                Text(
                  'Powered by the AT Protocol',
                  style: AlfTypography.textXs
                      .copyWith(color: palette.textVeryLight),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LinkTile extends StatelessWidget {
  const _LinkTile({
    required this.icon,
    required this.label,
    required this.palette,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final AppPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: palette.icon),
      title: Text(label,
          style: AlfTypography.textSm.copyWith(color: palette.text)),
      trailing: Icon(Icons.open_in_new, size: 16, color: palette.textLight),
      onTap: onTap,
      dense: true,
    );
  }
}
