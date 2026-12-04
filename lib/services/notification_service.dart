import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../core/router/app_router.dart';
import '../models/customer_notification_model.dart';

const _customerTopic = 'all_customers';
const _notificationChannel = AndroidNotificationChannel(
  'rdx_notifications',
  'RDX Notifications',
  description: 'Notifications from RDX',
  importance: Importance.max,
);

final FlutterLocalNotificationsPlugin _localNotifications =
    FlutterLocalNotificationsPlugin();

void _openNotificationsScreen([CustomerNotification? notification]) {
  appRouter.go(AppRoutes.notifications, extra: notification);
}

CustomerNotification? _notificationFromPayload(String? payload) {
  if (payload == null || payload.isEmpty) return null;

  try {
    final decoded = jsonDecode(payload);
    if (decoded is! Map<String, dynamic>) return null;

    final id = decoded['id'];
    final title = decoded['title'];
    final message = decoded['message'];
    if (id is! String || title is! String || message is! String) return null;

    final timestamp = decoded['createdAt'];
    return CustomerNotification(
      id: id,
      title: title,
      message: message,
      createdAt: timestamp is String ? DateTime.tryParse(timestamp) : null,
    );
  } on FormatException {
    return null;
  }
}

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  if (message.notification == null) {
    await _initializeLocalNotifications();
    await _showLocalNotification(message);
  }
}

Future<void> _initializeLocalNotifications() async {
  await _localNotifications.initialize(
    const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    ),
    onDidReceiveNotificationResponse: (response) {
      _openNotificationsScreen(
        _notificationFromPayload(response.payload),
      );
    },
  );
  await _localNotifications
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(_notificationChannel);
}

Future<void> _showLocalNotification(RemoteMessage message) async {
  final title = message.notification?.title ?? message.data['title'] as String?;
  final body = message.notification?.body ??
      message.data['body'] as String? ??
      message.data['message'] as String?;
  if (title == null && body == null) return;

  await _localNotifications.show(
    DateTime.now().millisecondsSinceEpoch.remainder(1 << 31),
    title ?? 'RDX',
    body,
    NotificationDetails(
      android: AndroidNotificationDetails(
        _notificationChannel.id,
        _notificationChannel.name,
        channelDescription: _notificationChannel.description,
        importance: Importance.max,
        priority: Priority.high,
      ),
      iOS: const DarwinNotificationDetails(),
    ),
    payload: jsonEncode({
      'id': message.data['notification_id'] ??
          message.messageId ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      'title': title ?? 'RDX',
      'message': body ?? '',
      'createdAt': (message.sentTime ?? DateTime.now()).toIso8601String(),
    }),
  );
}

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  Future<void> _authUpdates = Future<void>.value();
  Future<void>? _permissionRequest;

  bool get _isSupportedPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> initialize() async {
    if (!_isSupportedPlatform) return;

    try {
      await _initializeLocalNotifications();
      final launchDetails =
          await _localNotifications.getNotificationAppLaunchDetails();
      if (launchDetails?.didNotificationLaunchApp ?? false) {
        _openNotificationsScreen(
          _notificationFromPayload(
            launchDetails?.notificationResponse?.payload,
          ),
        );
      }
    } catch (error, stackTrace) {
      debugPrint(
          '[Notifications] Could not initialize local notifications: $error');
      debugPrintStack(stackTrace: stackTrace);
    }

    FirebaseMessaging.onBackgroundMessage(
      firebaseMessagingBackgroundHandler,
    );

    try {
      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
        alert: false,
        badge: false,
        sound: false,
      );
    } catch (error, stackTrace) {
      debugPrint(
        '[Notifications] Could not configure foreground presentation: $error',
      );
      debugPrintStack(stackTrace: stackTrace);
    }

    FirebaseMessaging.onMessage.listen(
      (message) {
        unawaited(_showLocalNotification(message).catchError(
          (Object error, StackTrace stackTrace) {
            debugPrint('[Notifications] Could not show notification: $error');
            debugPrintStack(stackTrace: stackTrace);
          },
        ));
      },
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('[Notifications] Foreground message stream failed: $error');
        debugPrintStack(stackTrace: stackTrace);
      },
    );
    FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap);

    try {
      final initialMessage =
          await FirebaseMessaging.instance.getInitialMessage();
      if (initialMessage != null) _handleNotificationTap(initialMessage);
    } catch (error, stackTrace) {
      debugPrint('[Notifications] Could not read initial message: $error');
      debugPrintStack(stackTrace: stackTrace);
    }

    unawaited(_requestPermission());
    FirebaseAuth.instance.authStateChanges().listen(
      _queueAuthUpdate,
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('[Notifications] Auth state stream failed: $error');
        debugPrintStack(stackTrace: stackTrace);
      },
    );
  }

  Future<void> _requestPermission() {
    return _permissionRequest ??= _requestPermissionImpl().whenComplete(() {
      _permissionRequest = null;
    });
  }

  Future<void> _requestPermissionImpl() async {
    try {
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      debugPrint(
        '[Notifications] Permission status: ${settings.authorizationStatus}',
      );
    } catch (error, stackTrace) {
      debugPrint('[Notifications] Could not request permission: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  void _queueAuthUpdate(User? user) {
    _authUpdates = _authUpdates.then((_) async {
      try {
        if (user == null) {
          await FirebaseMessaging.instance.unsubscribeFromTopic(_customerTopic);
          return;
        }

        await _requestPermission();
        if (FirebaseAuth.instance.currentUser?.uid != user.uid) return;
        await FirebaseMessaging.instance.subscribeToTopic(_customerTopic);
      } catch (error, stackTrace) {
        debugPrint('[Notifications] Could not update customer topic: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    });
  }

  void _handleNotificationTap(RemoteMessage message) {
    debugPrint(
      '[Notifications] Opened notification: '
      '${message.data['notification_id'] ?? message.messageId ?? 'unknown'}',
    );
    final title = message.notification?.title ??
        (message.data['title'] is String
            ? message.data['title'] as String
            : null);
    final body = message.notification?.body ??
        (message.data['body'] is String
            ? message.data['body'] as String
            : null) ??
        (message.data['message'] is String
            ? message.data['message'] as String
            : null);
    final notification = title == null && body == null
        ? null
        : CustomerNotification(
            id: message.data['notification_id'] as String? ??
                message.messageId ??
                DateTime.now().millisecondsSinceEpoch.toString(),
            title: title ?? 'RDX',
            message: body ?? '',
            createdAt: message.sentTime ?? DateTime.now(),
          );
    _openNotificationsScreen(notification);
  }
}
