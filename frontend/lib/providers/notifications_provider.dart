import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chalo/core/network/api_client.dart';
import 'package:chalo/core/services/push_notification_service.dart';
import 'package:chalo/core/services/realtime_service.dart';
import 'package:chalo/models/chat_model.dart';

class NotificationsState {
  final List<NotificationModel> notifications;
  final List<ConversationModel> conversations;
  final int unreadNotifications;
  final int unreadMessages;
  final bool isLoading;
  final bool firebaseConfigured;
  final int activeDeviceTokens;
  final String? errorMessage;

  NotificationsState({
    this.notifications = const [],
    this.conversations = const [],
    this.unreadNotifications = 0,
    this.unreadMessages = 0,
    this.isLoading = false,
    this.firebaseConfigured = false,
    this.activeDeviceTokens = 0,
    this.errorMessage,
  });

  int get totalBadgeCount => unreadNotifications;

  NotificationsState copyWith({
    List<NotificationModel>? notifications,
    List<ConversationModel>? conversations,
    int? unreadNotifications,
    int? unreadMessages,
    bool? isLoading,
    bool? firebaseConfigured,
    int? activeDeviceTokens,
    String? errorMessage,
  }) {
    return NotificationsState(
      notifications: notifications ?? this.notifications,
      conversations: conversations ?? this.conversations,
      unreadNotifications: unreadNotifications ?? this.unreadNotifications,
      unreadMessages: unreadMessages ?? this.unreadMessages,
      isLoading: isLoading ?? this.isLoading,
      firebaseConfigured: firebaseConfigured ?? this.firebaseConfigured,
      activeDeviceTokens: activeDeviceTokens ?? this.activeDeviceTokens,
      errorMessage: errorMessage,
    );
  }
}

class NotificationsNotifier extends StateNotifier<NotificationsState> {
  final ApiClient _api = ApiClient();
  StreamSubscription<Map<String, dynamic>>? _wsSub;

  NotificationsNotifier() : super(NotificationsState()) {
    _wsSub = RealtimeService().events.listen(_handleRealtimeEvent);
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    super.dispose();
  }

  void _handleRealtimeEvent(Map<String, dynamic> event) {
    final type = event['event']?.toString();
    if (type == 'unread_counts' || type == 'connected') {
      state = state.copyWith(
        unreadNotifications:
            (event['unread_notifications'] ?? state.unreadNotifications) as int,
        unreadMessages:
            (event['unread_messages'] ?? state.unreadMessages) as int,
      );
    } else if (type == 'notification_created') {
      final raw = event['notification'];
      if (raw is Map<String, dynamic>) {
        final notif = NotificationModel.fromJson(raw);
        final exists = state.notifications.any((n) => n.id == notif.id);
        if (!exists) {
          state = state.copyWith(notifications: [notif, ...state.notifications]);
        }
      }
    } else if (type == 'new_message_alert') {
      final convId = event['conversation_id'] as int?;
      final senderName = event['sender_name']?.toString() ?? 'CHALO';
      final preview = event['message_text']?.toString() ?? '';
      // Show an in-app Android local notification when user is not inside that chat
      if (convId != null && RealtimeService().activeConversationId != convId) {
        PushNotificationService().showLocalNotification(
          id: convId * 1000 + (DateTime.now().millisecondsSinceEpoch % 900),
          title: 'CHALO – New Message',
          body: '$senderName: $preview',
          payloadData: event,
        );
      }
      fetchConversations();
    }
  }

  Future<void> refreshAll() async {
    await Future.wait([
      fetchUnreadCount(),
      fetchNotifications(),
      fetchConversations(),
      fetchFcmStatus(),
    ]);
  }

  Future<void> fetchUnreadCount() async {
    try {
      final res = await _api.dio.get('/notifications/unread-count');
      state = state.copyWith(
        unreadNotifications: (res.data['unread_notifications'] ?? 0) as int,
        unreadMessages: (res.data['unread_messages'] ?? 0) as int,
      );
    } catch (_) {}
  }

  Future<void> fetchNotifications() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final res = await _api.dio.get('/notifications');
      final list = (res.data as List<dynamic>)
          .map((e) => NotificationModel.fromJson(e as Map<String, dynamic>))
          .toList();
      final unreadCount = list.where((n) => !n.isRead).length;
      state = state.copyWith(
        notifications: list,
        unreadNotifications: unreadCount,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage:
            ApiClient.extractErrorMessage(e, 'Unable to load notifications.'),
      );
    }
  }

  Future<void> fetchConversations() async {
    try {
      final res = await _api.dio.get('/chat/conversations');
      final list = (res.data as List<dynamic>)
          .map((e) => ConversationModel.fromJson(e as Map<String, dynamic>))
          .toList();
      final totalUnread =
          list.fold<int>(0, (acc, item) => acc + item.unreadCount);
      state = state.copyWith(
        conversations: list,
        unreadMessages: totalUnread,
      );
    } catch (_) {}
  }

  Future<void> fetchFcmStatus() async {
    try {
      final res = await _api.dio.get('/notifications/fcm-status');
      state = state.copyWith(
        firebaseConfigured: res.data['firebase_configured'] == true,
        activeDeviceTokens: (res.data['active_device_tokens'] ?? 0) as int,
      );
    } catch (_) {}
  }

  Future<void> markAsRead(int notificationId) async {
    state = state.copyWith(
      notifications: state.notifications
          .map((n) => n.id == notificationId ? n.copyWith(isRead: true) : n)
          .toList(),
    );
    try {
      await _api.dio.put('/notifications/$notificationId/read');
      await fetchUnreadCount();
    } catch (_) {}
  }

  Future<void> markAllAsRead() async {
    state = state.copyWith(
      notifications:
          state.notifications.map((n) => n.copyWith(isRead: true)).toList(),
      unreadNotifications: 0,
    );
    try {
      await _api.dio.put('/notifications/mark-all-read');
      await fetchUnreadCount();
    } catch (_) {}
  }

  void clearOnLogout() {
    state = NotificationsState();
  }
}

final notificationsProvider =
    StateNotifierProvider<NotificationsNotifier, NotificationsState>((ref) {
  return NotificationsNotifier();
});
