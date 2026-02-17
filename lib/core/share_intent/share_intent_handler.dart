import 'dart:async';

import 'package:flutter/material.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

import '../../features/compose/compose_screen.dart';

/// Handles incoming share intents from other apps.
///
/// When text/URLs are shared, opens the composer with pre-filled text.
/// When images are shared, opens the composer with images attached.
class ShareIntentHandler {
  ShareIntentHandler({required this.navigatorKey});

  final GlobalKey<NavigatorState> navigatorKey;
  StreamSubscription<List<SharedMediaFile>>? _sub;

  /// Start listening for share intents.
  void init() {
    // Handle shared media while app is running.
    _sub = ReceiveSharingIntent.instance
        .getMediaStream()
        .listen(_handleSharedMedia);

    // Handle initial shared media (cold start).
    ReceiveSharingIntent.instance.getInitialMedia().then((files) {
      if (files.isNotEmpty) _handleSharedMedia(files);
    });
  }

  void dispose() {
    _sub?.cancel();
  }

  void _handleSharedMedia(List<SharedMediaFile> files) {
    final navigator = navigatorKey.currentState;
    if (navigator == null || files.isEmpty) return;

    // Separate text/url items from image items.
    final imagePaths = <String>[];
    final textParts = <String>[];

    for (final file in files) {
      switch (file.type) {
        case SharedMediaType.image:
          imagePaths.add(file.path);
        case SharedMediaType.text:
        case SharedMediaType.url:
          // For text/url types, the path contains the shared text/URL.
          textParts.add(file.path);
        default:
          break;
      }
      // Also collect any message text (iOS).
      if (file.message != null && file.message!.isNotEmpty) {
        textParts.add(file.message!);
      }
    }

    final sharedText = textParts.isNotEmpty ? textParts.join('\n') : null;

    navigator.push(MaterialPageRoute(
      builder: (_) => ComposeScreen(
        initialText: sharedText,
        initialImagePaths: imagePaths.isNotEmpty ? imagePaths : null,
      ),
    ));

    // Reset the intent so it doesn't fire again.
    ReceiveSharingIntent.instance.reset();
  }
}
