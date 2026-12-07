import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../data/repositories/home.repo.dart';
import '../../data/services/storage.service.dart';
import '../values/storage.dart';
import 'notification_router.dart';

const _channelId = 'sn_default_channel';
const _channelName = 'General notifications';
const _channelDesc = 'Booking, grievance, and blood-request updates.';

/// Handles a message that arrived while the app was backgrounded/terminated.
/// Must be a top-level (or static) function — the plugin runs it in its own
/// isolate. Our messages always carry a "notification" payload, which the
/// OS already renders as a system notification on its own (now including
/// the picture, via the backend's AndroidNotification.ImageURL/APNS
/// FCMOptions.ImageURL), so there is nothing else to do here; this only
/// exists so the plugin has a handler registered.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {}

/// Registers this device for push notifications and keeps the backend's
/// copy of the FCM token in sync. Call [init] once at app start (after
/// `Firebase.initializeApp()`) and [syncToken] again right after login —
/// the token may already exist before the user is authenticated, in which
/// case there was nothing to attach it to until now.
class PushNotificationService {
  PushNotificationService._();
  static final PushNotificationService instance = PushNotificationService._();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  bool _listenersReady = false;

  Future<void> init() async {
    await _requestPermission();
    if (!_listenersReady) {
      _listenersReady = true;
      await _initLocalNotifications();
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      // Foreground display: render the same rich notification (picture +
      // sound) locally via flutter_local_notifications — the OS only
      // auto-renders a `notification` payload for background/terminated,
      // so without this, a push while the app is open showed nothing here
      // (NotificationSocketService's WebSocket banner covered that gap
      // with a plain toast; this brings the system-style notification too).
      FirebaseMessaging.onMessage.listen(_showForeground);

      // A tapped push that reopened a backgrounded app → deep-link.
      FirebaseMessaging.onMessageOpenedApp.listen(_handleTap);

      _messaging.onTokenRefresh.listen(_sendToken);
    }

    // A tap that cold-started the app from terminated. The router queues it
    // if nav/auth isn't ready yet and delivers it once the app lands home.
    final initial = await _messaging.getInitialMessage();
    if (initial != null) _handleTap(initial);

    await syncToken();
  }

  Future<void> _initLocalNotifications() async {
    const androidInit = AndroidInitializationSettings('ic_notification');
    const iosInit = DarwinInitializationSettings();
    await _local.initialize(
      settings: const InitializationSettings(android: androidInit, iOS: iosInit),
      onDidReceiveNotificationResponse: _onLocalNotificationTap,
    );
    const channel = AndroidNotificationChannel(
      _channelId,
      _channelName,
      description: _channelDesc,
      importance: Importance.high,
    );
    await _local
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
  }

  /// Renders an FCM message that arrived while the app is in the
  /// foreground — same title/body/image/sound a backgrounded device gets
  /// from the OS, shown locally instead since Firebase doesn't auto-render
  /// in this case. Best-effort: an image that fails to download just
  /// shows a plain notification rather than blocking it.
  Future<void> _showForeground(RemoteMessage message) async {
    final data = message.data;
    final notification = message.notification;
    final title = notification?.title ?? data['title'] ?? 'ServiceNin';
    final body = notification?.body ?? data['body'] ?? '';
    final imageUrl = (data['image_url'] ??
            notification?.android?.imageUrl ??
            notification?.apple?.imageUrl ??
            '')
        .toString();

    AndroidBitmap<Object>? largeIcon;
    StyleInformation? style;
    if (imageUrl.isNotEmpty) {
      final bytes = await _downloadBytes(imageUrl);
      if (bytes != null) {
        largeIcon = ByteArrayAndroidBitmap(bytes);
        style = BigPictureStyleInformation(
          ByteArrayAndroidBitmap(bytes),
          largeIcon: largeIcon,
          contentTitle: title,
          summaryText: body,
        );
      }
    }

    final id = (data['reference_id'] ?? message.messageId ?? title).hashCode;
    await _local.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDesc,
          importance: Importance.high,
          priority: Priority.high,
          icon: 'ic_notification',
          color: const Color(0xFFF15A24),
          largeIcon: largeIcon,
          styleInformation: style,
        ),
        // Image attachment on iOS needs a local file (not a bare URL) via a
        // notification service extension — out of scope here; foreground
        // iOS still gets the title/body/sound, which is already the real
        // gap being closed (today: nothing at all while foregrounded).
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      // Round-trips the same data map a background tap already hands to
      // NotificationRouter — see _onLocalNotificationTap below.
      payload: jsonEncode(data),
    );
  }

  Future<Uint8List?> _downloadBytes(String url) async {
    try {
      final res = await Dio().get<List<int>>(
        url,
        options: Options(
          responseType: ResponseType.bytes,
          receiveTimeout: const Duration(seconds: 6),
          sendTimeout: const Duration(seconds: 6),
        ),
      );
      final data = res.data;
      return data == null ? null : Uint8List.fromList(data);
    } catch (_) {
      return null;
    }
  }

  /// Tap on a notification THIS app rendered locally (foreground case) —
  /// decode the payload back into the same data map FCM itself would hand
  /// to [_handleTap], so routing is identical either way.
  void _onLocalNotificationTap(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;
    try {
      final decoded = jsonDecode(payload) as Map;
      final data = decoded.map((k, v) => MapEntry(k.toString(), v?.toString() ?? ''));
      NotificationRouter.instance.handleFcmData(data);
    } catch (_) {
      // Malformed/old payload — nothing sane to route to.
    }
  }

  /// Route a tapped push to its detail page via the shared router.
  void _handleTap(RemoteMessage message) {
    if (message.data.isEmpty) return;
    NotificationRouter.instance.handleFcmData(message.data);
  }

  /// Re-sends the current device token to the backend, if a user is
  /// currently signed in. Safe to call as often as needed (e.g. right
  /// after login) — a no-op if there's no token yet or no signed-in user.
  Future<void> syncToken() async {
    try {
      final token = await _messaging.getToken();
      if (token != null) await _sendToken(token);
    } catch (_) {
      // Token retrieval can fail (e.g. Play Services unavailable) — push
      // just stays off for this session, nothing else depends on it.
    }
  }

  Future<void> _requestPermission() async {
    if (Platform.isAndroid) {
      // Android 13+'s runtime POST_NOTIFICATIONS permission; no-op (and no
      // prompt) on older versions where it's granted at install time.
      await Permission.notification.request();
    }
    await _messaging.requestPermission(alert: true, badge: true, sound: true);
  }

  Future<void> _sendToken(String token) async {
    if (token.isEmpty) return;
    final accessToken = StorageService.getString(StorageConstants.accessToken);
    if (accessToken.isEmpty) return;
    try {
      await Get.find<HomeRepository>().registerDeviceToken(token);
    } catch (_) {
      // Best-effort — a failed registration just means no push until the
      // next successful sync (app restart, token refresh, or next login).
    }
  }
}
