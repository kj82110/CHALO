class MessageModel {
  final int id;
  final int conversationId;
  final int senderId;
  final String messageText;
  final String? clientMsgId;
  final String status; // sent, delivered, read, sending, failed
  final bool isRead;
  final DateTime? deliveredAt;
  final DateTime? readAt;
  final DateTime createdAt;
  final String? senderName;

  MessageModel({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.messageText,
    this.clientMsgId,
    this.status = 'sent',
    required this.isRead,
    this.deliveredAt,
    this.readAt,
    required this.createdAt,
    this.senderName,
  });

  MessageModel copyWith({
    int? id,
    String? status,
    bool? isRead,
    DateTime? deliveredAt,
    DateTime? readAt,
    String? senderName,
  }) {
    return MessageModel(
      id: id ?? this.id,
      conversationId: conversationId,
      senderId: senderId,
      messageText: messageText,
      clientMsgId: clientMsgId,
      status: status ?? this.status,
      isRead: isRead ?? this.isRead,
      deliveredAt: deliveredAt ?? this.deliveredAt,
      readAt: readAt ?? this.readAt,
      createdAt: createdAt,
      senderName: senderName ?? this.senderName,
    );
  }

  factory MessageModel.fromJson(Map<String, dynamic> json) {
    return MessageModel(
      id: (json['id'] ?? json['message_id'] ?? 0) as int,
      conversationId: (json['conversation_id'] ?? 0) as int,
      senderId: (json['sender_id'] ?? 0) as int,
      messageText: (json['message_text'] ?? '').toString(),
      clientMsgId: json['client_msg_id']?.toString(),
      status: (json['status'] ?? (json['is_read'] == true ? 'read' : 'sent')).toString(),
      isRead: json['is_read'] == true,
      deliveredAt: json['delivered_at'] != null
          ? DateTime.tryParse(json['delivered_at'].toString())
          : null,
      readAt: json['read_at'] != null
          ? DateTime.tryParse(json['read_at'].toString())
          : null,
      createdAt:
          DateTime.tryParse((json['created_at'] ?? '').toString()) ?? DateTime.now(),
      senderName:
          json['sender_name']?.toString() ?? json['sender']?['full_name']?.toString(),
    );
  }
}

class ConversationModel {
  final int id;
  final int? rideId;
  final String title;
  final int? otherUserId;
  final String? otherUserName;
  final bool otherUserOnline;
  final String? ridePickup;
  final String? rideDestination;
  final MessageModel? lastMessage;
  final int unreadCount;
  final DateTime updatedAt;

  ConversationModel({
    required this.id,
    this.rideId,
    required this.title,
    this.otherUserId,
    this.otherUserName,
    this.otherUserOnline = false,
    this.ridePickup,
    this.rideDestination,
    this.lastMessage,
    this.unreadCount = 0,
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? DateTime.now();

  factory ConversationModel.fromJson(Map<String, dynamic> json) {
    return ConversationModel(
      id: (json['id'] ?? 0) as int,
      rideId: json['ride_id'] as int?,
      title: (json['title'] ?? 'Ride Chat').toString(),
      otherUserId: json['other_user_id'] as int?,
      otherUserName: json['other_user_name']?.toString(),
      otherUserOnline: json['other_user_online'] == true,
      ridePickup: json['ride_pickup']?.toString(),
      rideDestination: json['ride_destination']?.toString(),
      lastMessage: json['last_message'] != null
          ? MessageModel.fromJson(json['last_message'] as Map<String, dynamic>)
          : null,
      unreadCount: (json['unread_count'] ?? 0) as int,
      updatedAt:
          DateTime.tryParse((json['updated_at'] ?? '').toString()) ?? DateTime.now(),
    );
  }
}

class NotificationModel {
  final int id;
  final int userId;
  final int? senderId;
  final String? senderName;
  final int? conversationId;
  final int? rideId;
  final String title;
  final String body;
  final String notificationType;
  final String? referenceId;
  final bool isRead;
  final DateTime createdAt;

  NotificationModel({
    required this.id,
    this.userId = 0,
    this.senderId,
    this.senderName,
    this.conversationId,
    this.rideId,
    required this.title,
    required this.body,
    required this.notificationType,
    this.referenceId,
    required this.isRead,
    required this.createdAt,
  });

  NotificationModel copyWith({bool? isRead}) {
    return NotificationModel(
      id: id,
      userId: userId,
      senderId: senderId,
      senderName: senderName,
      conversationId: conversationId,
      rideId: rideId,
      title: title,
      body: body,
      notificationType: notificationType,
      referenceId: referenceId,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: (json['id'] ?? 0) as int,
      userId: (json['user_id'] ?? 0) as int,
      senderId: json['sender_id'] as int?,
      senderName: json['sender_name']?.toString(),
      conversationId: json['conversation_id'] as int?,
      rideId: json['ride_id'] as int?,
      title: (json['title'] ?? 'CHALO Notification').toString(),
      body: (json['body'] ?? '').toString(),
      notificationType: (json['notification_type'] ?? 'system').toString(),
      referenceId: json['reference_id']?.toString(),
      isRead: json['is_read'] == true,
      createdAt:
          DateTime.tryParse((json['created_at'] ?? '').toString()) ?? DateTime.now(),
    );
  }
}
