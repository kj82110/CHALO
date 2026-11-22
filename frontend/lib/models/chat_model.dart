class MessageModel {
  final int id;
  final int conversationId;
  final int senderId;
  final String messageText;
  final bool isRead;
  final DateTime createdAt;
  final String? senderName;

  MessageModel({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.messageText,
    required this.isRead,
    required this.createdAt,
    this.senderName,
  });

  factory MessageModel.fromJson(Map<String, dynamic> json) {
    return MessageModel(
      id: json['id'] ?? 0,
      conversationId: json['conversation_id'] ?? 0,
      senderId: json['sender_id'] ?? 0,
      messageText: json['message_text'] ?? '',
      isRead: json['is_read'] ?? false,
      createdAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
      senderName: json['sender']?['full_name'],
    );
  }
}

class ConversationModel {
  final int id;
  final int? rideId;
  final String title;
  final MessageModel? lastMessage;
  final int unreadCount;

  ConversationModel({
    required this.id,
    this.rideId,
    required this.title,
    this.lastMessage,
    this.unreadCount = 0,
  });

  factory ConversationModel.fromJson(Map<String, dynamic> json) {
    return ConversationModel(
      id: json['id'] ?? 0,
      rideId: json['ride_id'],
      title: json['title'] ?? 'Ride Chat',
      lastMessage: json['last_message'] != null ? MessageModel.fromJson(json['last_message']) : null,
      unreadCount: json['unread_count'] ?? 0,
    );
  }
}
