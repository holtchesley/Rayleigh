import 'package:flutter/material.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:url_launcher/url_launcher.dart';

// TODO: Add `webview_flutter` dependency to pubspec.yaml and replace this
// fallback implementation with a proper WebView-based in-app browser.
// Currently using url_launcher to open URLs in the system browser.

/// Opens a link using the in-app browser. Falls back to launching in the
/// system browser if WebView is not available.
///
/// For Bluesky internal URLs (bsky.app) that reference profiles, posts, feeds,
/// etc., callers should handle those via in-app navigation instead of calling
/// this function.
void openLink(BuildContext context, String url) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => InAppBrowser(url: url),
    ),
  );
}

/// A simple in-app browser screen.
///
/// Since `webview_flutter` is not yet in the project dependencies, this screen
/// shows a loading state, then opens the URL in the system browser and pops
/// back. When `webview_flutter` is added, this should be replaced with a
/// proper WebView implementation.
class InAppBrowser extends StatefulWidget {
  const InAppBrowser({super.key, required this.url});

  final String url;

  @override
  State<InAppBrowser> createState() => _InAppBrowserState();
}

class _InAppBrowserState extends State<InAppBrowser> {
  bool _launched = false;

  @override
  void initState() {
    super.initState();
    // Open in system browser as fallback since webview_flutter is not available.
    WidgetsBinding.instance.addPostFrameCallback((_) => _launchInBrowser());
  }

  Future<void> _launchInBrowser() async {
    if (_launched) return;
    _launched = true;

    final uri = Uri.tryParse(widget.url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);
    final host = Uri.tryParse(widget.url)?.host ?? widget.url;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Loading...',
              style: AlfTypography.textSmBold.copyWith(color: palette.text),
            ),
            Text(
              host,
              style: AlfTypography.textXs.copyWith(color: palette.textLight),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.open_in_browser),
            tooltip: 'Open in browser',
            onPressed: () {
              final uri = Uri.tryParse(widget.url);
              if (uri != null) {
                launchUrl(uri, mode: LaunchMode.externalApplication);
              }
            },
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const LinearProgressIndicator(),
            const SizedBox(height: AlfTokens.spaceXl),
            Text(
              'Opening in browser...',
              style: AlfTypography.textSm.copyWith(color: palette.textLight),
            ),
          ],
        ),
      ),
    );
  }
}
