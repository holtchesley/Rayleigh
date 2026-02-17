import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';

/// Streams the unread notification count, polling every 30 seconds.
final unreadNotificationCountProvider = StreamProvider<int>((ref) async* {
  final bsky = ref.read(blueskyProvider);
  while (true) {
    try {
      final resp = await bsky.notification.getUnreadCount();
      yield resp.data.count;
    } catch (_) {
      yield 0;
    }
    await Future.delayed(const Duration(seconds: 30));
  }
});
