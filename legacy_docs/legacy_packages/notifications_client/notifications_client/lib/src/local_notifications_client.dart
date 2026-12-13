import 'dart:async';

import 'package:notifications_client/notifications_client.dart';

/// {@template local_notifications_client}
/// Lightweight fallback [NotificationsClient] when external push providers
/// (e.g. FCM) are not configured. In-app notifications are served by Go Backend.
/// {@endtemplate}
class LocalNotificationsClient implements NotificationsClient {
  /// {@macro local_notifications_client}
  const LocalNotificationsClient();

  @override
  Stream<String> onTokenRefresh() => const Stream<String>.empty();

  @override
  Future<void> requestPermission() async {}

  @override
  Future<String?> fetchToken({String? vapidKey}) async => null;
}
