import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:atproto_core/atproto_core.dart';
import 'package:flutter/material.dart';

import '../../features/compose/compose_screen.dart';
import '../../features/post_thread/post_thread_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/search/search_screen.dart';
import '../../features/starter_packs/starter_pack_screen.dart';

/// Handles incoming deep links (custom scheme + universal links).
///
/// Supported URL patterns:
/// - `https://bsky.app/profile/{handle}`
/// - `https://bsky.app/profile/{did}/post/{rkey}`
/// - `https://bsky.app/search?q={query}`
/// - `https://bsky.app/start/{handle}/{rkey}`
/// - `bluesky://intent/compose?text={text}`
/// - `rayleigh://profile/{handle}`
class DeepLinkHandler {
  DeepLinkHandler({required this.navigatorKey});

  final GlobalKey<NavigatorState> navigatorKey;
  final _appLinks = AppLinks();
  StreamSubscription<Uri>? _sub;

  /// Start listening for deep links.
  void init() {
    // Handle the initial link (cold start).
    _appLinks.getInitialLink().then((uri) {
      if (uri != null) _handleUri(uri);
    });

    // Handle subsequent links while the app is running.
    _sub = _appLinks.uriLinkStream.listen(_handleUri);
  }

  void dispose() {
    _sub?.cancel();
  }

  void _handleUri(Uri uri) {
    final navigator = navigatorKey.currentState;
    if (navigator == null) return;

    // Normalize: handle both https://bsky.app/... and custom schemes.
    final segments = uri.pathSegments;

    if (uri.host == 'bsky.app' || uri.host == 'staging.bsky.app') {
      _handleBskyAppUrl(navigator, segments, uri.queryParameters);
    } else if (uri.scheme == 'bluesky' || uri.scheme == 'rayleigh') {
      _handleCustomScheme(navigator, segments, uri.queryParameters);
    }
  }

  void _handleBskyAppUrl(
    NavigatorState navigator,
    List<String> segments,
    Map<String, String> queryParams,
  ) {
    if (segments.isEmpty) return;

    switch (segments[0]) {
      case 'profile' when segments.length >= 2:
        final actor = segments[1];
        if (segments.length >= 4 && segments[2] == 'post') {
          // /profile/{did}/post/{rkey} → post thread
          final rkey = segments[3];
          final postUri = AtUri.make(actor, 'app.bsky.feed.post', rkey);
          navigator.push(MaterialPageRoute(
            builder: (_) => PostThreadScreen(uri: postUri),
          ));
        } else {
          // /profile/{handle} → profile
          navigator.push(MaterialPageRoute(
            builder: (_) => ProfileScreen(actor: actor),
          ));
        }

      case 'search':
        // /search?q=query → search
        navigator.push(MaterialPageRoute(
          builder: (_) => const SearchScreen(),
        ));

      case 'start' when segments.length >= 3:
        // /start/{handle}/{rkey} → starter pack
        final handle = segments[1];
        final rkey = segments[2];
        final packUri =
            AtUri.make(handle, 'app.bsky.graph.starterpack', rkey);
        navigator.push(MaterialPageRoute(
          builder: (_) => StarterPackScreen(uri: packUri),
        ));
    }
  }

  void _handleCustomScheme(
    NavigatorState navigator,
    List<String> segments,
    Map<String, String> queryParams,
  ) {
    if (segments.isEmpty) return;

    // rayleigh://profile/{handle}
    if (segments[0] == 'profile' && segments.length >= 2) {
      navigator.push(MaterialPageRoute(
        builder: (_) => ProfileScreen(actor: segments[1]),
      ));
      return;
    }

    // bluesky:///intent/compose?text=...
    if (segments.contains('intent') && segments.contains('compose')) {
      final text = queryParams['text'];
      navigator.push(MaterialPageRoute(
        builder: (_) => ComposeScreen(initialText: text),
      ));
      return;
    }
  }
}
