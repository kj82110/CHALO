import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:chalo/core/network/api_client.dart';
import 'package:chalo/core/services/realtime_service.dart';
import 'package:chalo/core/storage/storage_service.dart';
import 'package:chalo/screens/chat_screen.dart';

const String kChaloMessageChannelId = 'chalo_messages_channel';
const String kChaloMessageChannelName = 'CHALO Ride & Chat Messages';

@pragma('vm:entry-point')
Future<void> chaloFirebaseBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (e) {
    debugPrint('[FCM Background] Firebase unavailable: $e');
  }
}

class PushNotificationService {
  static final PushNotificationService _instance =
      PushNotificationService._internal();
  factory PushNotificationService() => _instance;
  PushNotificationService._internal();

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _firebaseReady = false;
  bool _initialized = false;
  String? _currentFcmToken;
  Map<String, dynamic>? _pendingOpenData;

  bool get isFirebaseReady => _firebaseReady;
  String? get currentFcmToken => _currentFcmToken;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    await _initLocalNotifications();

    if (kIsWeb) {
      debugPrint('[Push] Skipping native Firebase setup on web.');
      return;
    }

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _firebaseReady = Firebase.apps.isNotEmpty;
    } catch (e) {
      _firebaseReady = false;
      debugPrint(
          '[Push] Firebase not configured yet (add google-services.json via flutterfire configure): $e');
      return;
    }

    if (!_firebaseReady) return;

    FirebaseMessaging.onBackgroundMessage(chaloFirebaseBackgroundHandler);

    final messaging = FirebaseMessaging.instance;
    try {
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    } catch (e) {
      debugPrint('[Push] Permission request warning: $e');
    }

    // Foreground push messages
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final data = Map<String, dynamic>.from(message.data);
      final convId = int.tryParse((data['conversation_id'] ?? '').toString());
      if (convId != null && RealtimeService().activeConversationId == convId) {
        // User is already viewing this exact conversation in foreground
        return;
      }
      final title = message.notification?.title ??
          data['title']?.toString() ??
          'CHALO – New Message';
      final body = message.notification?.body ?? data['body']?.toString() ?? '';
      if (body.isNotEmpty) {
        showLocalNotification(
          id: message.hashCode,
          title: title,
          body: body,
          payloadData: data,
        );
      }
    });

    // Notification tap when app is in background
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      handleNotificationPayload(Map<String, dynamic>.from(message.data));
    });

    // Notification tap from terminated state
    try {
      final initialMsg = await messaging.getInitialMessage();
      if (initialMsg != null) {
        _pendingOpenData = Map<String, dynamic>.from(initialMsg.data);
      }
    } catch (_) {}

    // Listen for token refresh
    messaging.onTokenRefresh.listen((newToken) async {
      _currentFcmToken = newToken;
      await registerCurrentTokenWithBackend();
    });

    await registerCurrentTokenWithBackend();
  }

  Future<void> _initLocalNotifications() async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);
    try {
      await _localNotifications.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          final payload = response.payload;
          if (payload != null && payload.isNotEmpty) {
            try {
              final data = jsonDecode(payload);
              if (data is Map<String, dynamic>) {
                handleNotificationPayload(data);
              }
            } catch (_) {}
          }
        },
      );

      final androidPlugin =
          _localNotifications.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          kChaloMessageChannelId,
          kChaloMessageChannelName,
          description: 'Real-time CHALO ride and chat notifications',
          importance: Importance.max,
          playSound: true,
        ),
      );
      await androidPlugin?.requestNotificationsPermission();
    } catch (e) {
      debugPrint('[LocalNotifications] Init warning: $e');
    }
  }

  Future<void> showLocalNotification({
    required int id,
    required String title,
    required String body,
    Map<String, dynamic>? payloadData,
  }) async {
    try {
      await _localNotifications.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            kChaloMessageChannelId,
            kChaloMessageChannelName,
            channelDescription: 'Real-time CHALO ride and chat notifications',
            importance: Importance.max,
            priority: Priority.high,
            playSound: true,
            icon: '@mipmap/ic_launcher',
          ),
        ),
        payload: payloadData != null ? jsonEncode(payloadData) : null,
      );
    } catch (e) {
      debugPrint('[LocalNotifications] Show error: $e');
    }
  }

  Future<void> registerCurrentTokenWithBackend() async {
    final accessToken = await StorageService.getAccessToken();
    if (accessToken == null || accessToken.isEmpty) return;
    if (!_firebaseReady || kIsWeb) return;

    try {
      final token = _currentFcmToken ?? await FirebaseMessaging.instance.getToken();
      if (token == null || token.trim().isEmpty) return;
      _currentFcmToken = token;
      await ApiClient().dio.post('/notifications/device-tokens', data: {
        'token': token,
        'platform': defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
        'device_name': defaultTargetPlatform.name,
      });
    } catch (e) {
      debugPrint('[Push] Token registration warning: $e');
    }
  }

  Future<void> unregisterTokenOnLogout() async {
    try {
      if (_currentFcmToken != null && _currentFcmToken!.isNotEmpty) {
        await ApiClient().dio.delete(
          '/notifications/device-tokens',
          data: {'token': _currentFcmToken},
        );
      }
    } catch (_) {}
  }

  void processPendingNavigation() {
    if (_pendingOpenData == null) return;
    final data = _pendingOpenData!;
    _pendingOpenData = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      handleNotificationPayload(data);
    });
  }

  void handleNotificationPayload(Map<String, dynamic> data) {
    final nav = navigatorKey.currentState;
    if (nav == null) {
      _pendingOpenData = data;
      return;
    }

    final convId = int.tryParse((data['conversation_id'] ?? '').toString());
    final rideId = int.tryParse((data['ride_id'] ?? '').toString());
    final senderName = data['sender_name']?.toString();

    if (convId != null || rideId != null) {
      nav.push(
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            conversationId: convId,
            rideId: rideId,
            title: senderName != null && senderName.isNotEmpty
                ? 'Chat with $senderName'
                : 'Ride Chat',
          ),
        ),
      );
    }
  }
}
