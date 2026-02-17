import 'dart:io';

import 'package:bluesky/app_bsky_notification_registerpush.dart';
import 'package:bluesky/app_bsky_notification_unregisterpush.dart';
import 'package:bluesky/bluesky.dart';
import 'package:flutter/foundation.dart';

/// Service for managing push notification registration with Bluesky.
///
/// Push notifications require:
/// 1. Firebase Messaging (FCM) configured in the iOS project
/// 2. APNs entitlements in Xcode
/// 3. A Bluesky push notification service DID
///
/// To complete setup:
/// - Add `firebase_messaging` package to pubspec.yaml
/// - Configure GoogleService-Info.plist in the iOS Runner
/// - Enable Push Notifications capability in Xcode
/// - Call [registerDevice] after login
class PushNotificationService {
  PushNotificationService(this._bsky);

  final Bluesky _bsky;

  /// The Bluesky push notification service DID.
  static const _pushServiceDid = 'did:web:push.bsky.app';

  /// App bundle identifier.
  static const _appId = 'com.rayleigh.app';

  /// Register the device for push notifications.
  ///
  /// Call this after successful login and when the device token changes.
  Future<void> registerDevice(String deviceToken) async {
    try {
      await _bsky.notification.registerPush(
        serviceDid: _pushServiceDid,
        token: deviceToken,
        platform: Platform.isIOS
            ? NotificationRegisterPushPlatform.knownValue(
                data: KnownNotificationRegisterPushPlatform.ios)
            : NotificationRegisterPushPlatform.knownValue(
                data: KnownNotificationRegisterPushPlatform.android),
        appId: _appId,
      );
      debugPrint('Push notifications registered');
    } catch (e) {
      debugPrint('Failed to register push: $e');
    }
  }

  /// Unregister the device from push notifications.
  ///
  /// Call this on logout.
  Future<void> unregisterDevice(String deviceToken) async {
    try {
      await _bsky.notification.unregisterPush(
        serviceDid: _pushServiceDid,
        token: deviceToken,
        platform: Platform.isIOS
            ? NotificationUnregisterPushPlatform.knownValue(
                data: KnownNotificationUnregisterPushPlatform.ios)
            : NotificationUnregisterPushPlatform.knownValue(
                data: KnownNotificationUnregisterPushPlatform.android),
        appId: _appId,
      );
      debugPrint('Push notifications unregistered');
    } catch (e) {
      debugPrint('Failed to unregister push: $e');
    }
  }
}
