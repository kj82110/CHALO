import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:chalo/core/constants/app_colors.dart';
import 'package:chalo/core/network/api_client.dart';
import 'package:chalo/core/services/realtime_service.dart';
import 'package:chalo/core/storage/storage_service.dart';
import 'package:chalo/models/chat_model.dart';
import 'package:chalo/providers/auth_provider.dart';
import 'package:chalo/providers/notifications_provider.dart';

enum _SocketStatus { connecting, connected, reconnecting, offline }

class ChatScreen extends ConsumerStatefulWidget {
  final int? rideId;
  final int? conversationId;
  final String title;

  const ChatScreen({
    super.key,
    this.rideId,
    this.conversationId,
    required this.title,
  });

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen>
    with WidgetsBindingObserver {
  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final Uuid _uuid = const Uuid();

  int? _conversationId;
  String _headerTitle = '';
  bool _otherOnline = false;
  List<MessageModel> _messages = [];
  bool _isLoading = true;
  String? _loadError;

  WebSocketChannel? _channel;
  StreamSubscription? _wsSub;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  int _reconnectAttempt = 0;
  bool _disposed = false;
  _SocketStatus _socketStatus = _SocketStatus.connecting;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _headerTitle = widget.title;
    _conversationId = widget.conversationId;
    _initChat();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_disposed && _conversationId != null) {
      _loadMessages();
      _connectConversationSocket();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    if (_conversationId != null &&
        RealtimeService().activeConversationId == _conversationId) {
      RealtimeService().activeConversationId = null;
    }
    _reconnectTimer?.cancel();
    _cleanupSocket();
    _msgController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _initChat() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      if (_conversationId == null && widget.rideId != null) {
        final res = await ApiClient().dio.get('/chat/rides/${widget.rideId}');
        _conversationId = res.data['id'] as int?;
        _otherOnline = res.data['other_user_online'] == true;
        final otherName = res.data['other_user_name']?.toString();
        if (otherName != null && otherName.isNotEmpty && widget.title == 'Ride Chat') {
          _headerTitle = otherName;
        }
      }
      if (_conversationId == null) {
        setState(() {
          _isLoading = false;
          _loadError = 'Unable to open this conversation.';
        });
        return;
      }

      RealtimeService().activeConversationId = _conversationId;
      await _loadMessages();
      await _connectConversationSocket();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError =
            ApiClient.extractErrorMessage(e, 'Unable to load conversation.');
      });
    }
  }

  Future<void> _loadMessages() async {
    if (_conversationId == null) return;
    try {
      final res = await ApiClient()
          .dio
          .get('/chat/conversations/$_conversationId/messages');
      final list = (res.data as List<dynamic>)
          .map((m) => MessageModel.fromJson(m as Map<String, dynamic>))
          .toList();
      if (!mounted) return;
      setState(() {
        _messages = list;
        _isLoading = false;
        _loadError = null;
      });
      _scrollToBottom();
      ref.read(notificationsProvider.notifier).fetchUnreadCount();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = ApiClient.extractErrorMessage(
          e,
          'Could not fetch message history.',
        );
      });
    }
  }

  Future<void> _connectConversationSocket() async {
    if (_disposed || _conversationId == null) return;
    _cleanupSocket();

    final token = await StorageService.getAccessToken();
    if (token == null || token.isEmpty || _disposed) {
      if (mounted) setState(() => _socketStatus = _SocketStatus.offline);
      return;
    }

    if (mounted) {
      setState(() => _socketStatus = _reconnectAttempt > 0
          ? _SocketStatus.reconnecting
          : _SocketStatus.connecting);
    }

    try {
      final wsUri = RealtimeService.buildWebSocketUri(
        '/chat/ws/$_conversationId',
        token,
      );
      _channel = WebSocketChannel.connect(wsUri);
      if (mounted) {
        setState(() {
          _socketStatus = _SocketStatus.connected;
          _reconnectAttempt = 0;
        });
      }

      _wsSub = _channel!.stream.listen(
        _onSocketMessage,
        onError: (_) => _handleSocketClosed(),
        onDone: _handleSocketClosed,
        cancelOnError: false,
      );

      _pingTimer = Timer.periodic(const Duration(seconds: 25), (_) {
        try {
          _channel?.sink.add(jsonEncode({'type': 'ping'}));
        } catch (_) {}
      });
    } catch (_) {
      _handleSocketClosed();
    }
  }

  void _onSocketMessage(dynamic raw) {
    if (!mounted) return;
    try {
      final parsed = jsonDecode(raw.toString());
      if (parsed is! Map<String, dynamic>) return;
      final event = parsed['event']?.toString();

      if (event == 'new_message') {
        final incoming = MessageModel.fromJson(parsed);
        setState(() {
          final byClientId = incoming.clientMsgId != null
              ? _messages.indexWhere(
                  (m) => m.clientMsgId == incoming.clientMsgId)
              : -1;
          final byId = _messages.indexWhere((m) => m.id > 0 && m.id == incoming.id);
          if (byClientId >= 0) {
            _messages[byClientId] = incoming;
          } else if (byId >= 0) {
            _messages[byId] = incoming;
          } else {
            _messages.add(incoming);
          }
        });
        _scrollToBottom();

        final myId = ref.read(authProvider).user?.id ?? 0;
        if (incoming.senderId != myId) {
          try {
            _channel?.sink.add(jsonEncode({'type': 'mark_read'}));
          } catch (_) {}
        }
      } else if (event == 'messages_read') {
        final readerId = parsed['reader_id'] as int?;
        final myId = ref.read(authProvider).user?.id ?? 0;
        if (readerId != null && readerId != myId) {
          setState(() {
            _messages = _messages
                .map((m) => m.senderId == myId
                    ? m.copyWith(status: 'read', isRead: true)
                    : m)
                .toList();
          });
        }
      }
    } catch (_) {}
  }

  void _handleSocketClosed() {
    if (_disposed) return;
    _cleanupSocket();
    if (!mounted) return;
    _reconnectAttempt++;
    setState(() {
      _socketStatus = _reconnectAttempt > 3
          ? _SocketStatus.offline
          : _SocketStatus.reconnecting;
    });
    _reconnectTimer?.cancel();
    final delaySec = (_reconnectAttempt * 2).clamp(2, 15);
    _reconnectTimer = Timer(Duration(seconds: delaySec), () async {
      if (_disposed) return;
      await _loadMessages();
      await _connectConversationSocket();
    });
  }

  void _cleanupSocket() {
    _pingTimer?.cancel();
    _pingTimer = null;
    _wsSub?.cancel();
    _wsSub = null;
    try {
      _channel?.sink.close();
    } catch (_) {}
    _channel = null;
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage({String? retryText, String? retryClientId}) async {
    final text = (retryText ?? _msgController.text).trim();
    if (text.isEmpty || _conversationId == null) return;

    final user = ref.read(authProvider).user;
    final clientMsgId = retryClientId ?? _uuid.v4();
    if (retryText == null) {
      _msgController.clear();
    }

    final optimistic = MessageModel(
      id: -DateTime.now().millisecondsSinceEpoch,
      conversationId: _conversationId!,
      senderId: user?.id ?? 0,
      senderName: user?.fullName,
      messageText: text,
      clientMsgId: clientMsgId,
      status: 'sending',
      isRead: false,
      createdAt: DateTime.now(),
    );

    setState(() {
      final idx = _messages.indexWhere((m) => m.clientMsgId == clientMsgId);
      if (idx >= 0) {
        _messages[idx] = optimistic;
      } else {
        _messages.add(optimistic);
      }
    });
    _scrollToBottom();

    // Always try reliable REST POST with client_msg_id deduplication OR live WebSocket
    if (_socketStatus == _SocketStatus.connected && _channel != null) {
      try {
        _channel!.sink.add(jsonEncode({
          'type': 'message',
          'message_text': text,
          'client_msg_id': clientMsgId,
        }));
        return;
      } catch (_) {}
    }

    try {
      final res = await ApiClient().dio.post(
        '/chat/conversations/$_conversationId/messages',
        data: {'message_text': text, 'client_msg_id': clientMsgId},
      );
      final confirmed =
          MessageModel.fromJson(res.data as Map<String, dynamic>);
      if (!mounted) return;
      setState(() {
        final idx = _messages.indexWhere((m) => m.clientMsgId == clientMsgId);
        if (idx >= 0) {
          _messages[idx] = confirmed;
        } else {
          _messages.add(confirmed);
        }
      });
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        final idx = _messages.indexWhere((m) => m.clientMsgId == clientMsgId);
        if (idx >= 0) {
          _messages[idx] = _messages[idx].copyWith(status: 'failed');
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ApiClient.extractErrorMessage(e, 'Failed to send message.'),
          ),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  String _formatDateLabel(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final msgDay = DateTime(dt.year, dt.month, dt.day);
    final diff = today.difference(msgDay).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return DateFormat('d MMM yyyy').format(dt);
  }

  Widget _buildDeliveryIcon(MessageModel m) {
    if (m.status == 'sending') {
      return const Icon(Icons.access_time, size: 13, color: Colors.white70);
    }
    if (m.status == 'failed') {
      return const Icon(Icons.error_outline, size: 14, color: Colors.amberAccent);
    }
    if (m.isRead || m.status == 'read') {
      return const Icon(Icons.done_all, size: 15, color: Color(0xFFA5F3FC));
    }
    if (m.status == 'delivered') {
      return const Icon(Icons.done_all, size: 15, color: Colors.white70);
    }
    return const Icon(Icons.done, size: 14, color: Colors.white70);
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = ref.watch(authProvider).user?.id ?? 0;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _headerTitle,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: _socketStatus == _SocketStatus.connected
                        ? AppColors.success
                        : (_socketStatus == _SocketStatus.offline
                            ? AppColors.error
                            : Colors.amber),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  _socketStatus == _SocketStatus.connected
                      ? (_otherOnline ? 'Live • Online' : 'Live chat connected')
                      : (_socketStatus == _SocketStatus.reconnecting
                          ? 'Reconnecting...'
                          : _socketStatus == _SocketStatus.offline
                              ? 'Offline • Retrying'
                              : 'Connecting...'),
                  style: const TextStyle(
                      fontSize: 11, color: AppColors.textSecondaryLight),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Sync Messages',
            icon: const Icon(Icons.refresh),
            onPressed: _loadMessages,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_socketStatus == _SocketStatus.reconnecting ||
                _socketStatus == _SocketStatus.offline)
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                color: (_socketStatus == _SocketStatus.offline
                        ? AppColors.error
                        : Colors.amber.shade700)
                    .withValues(alpha: 0.14),
                child: Row(
                  children: [
                    Icon(
                      _socketStatus == _SocketStatus.offline
                          ? Icons.wifi_off
                          : Icons.sync,
                      size: 16,
                      color: _socketStatus == _SocketStatus.offline
                          ? AppColors.error
                          : Colors.amber.shade900,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _socketStatus == _SocketStatus.offline
                            ? 'Connection lost. Messages will sync automatically when online.'
                            : 'Reconnecting real-time chat...',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    TextButton(
                      onPressed: _connectConversationSocket,
                      child: const Text('Retry', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _loadError != null && _messages.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.error_outline,
                                    size: 48, color: AppColors.error),
                                const SizedBox(height: 12),
                                Text(_loadError!, textAlign: TextAlign.center),
                                const SizedBox(height: 12),
                                ElevatedButton(
                                  onPressed: _initChat,
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : _messages.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(28),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.chat_bubble_outline_rounded,
                                        size: 58,
                                        color: AppColors.primary
                                            .withValues(alpha: 0.35)),
                                    const SizedBox(height: 12),
                                    const Text(
                                      'Start the conversation',
                                      style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700),
                                    ),
                                    const SizedBox(height: 6),
                                    const Text(
                                      'Ask about pickup gate, departure timing, or luggage. Messages appear instantly in real time.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          color: AppColors.textSecondaryLight),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : ListView.builder(
                              controller: _scrollController,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                              itemCount: _messages.length,
                              itemBuilder: (ctx, idx) {
                                final m = _messages[idx];
                                final isMe = m.senderId == currentUserId;
                                final timeStr =
                                    DateFormat('hh:mm a').format(m.createdAt.toLocal());
                                final dateLabel = _formatDateLabel(m.createdAt.toLocal());
                                final showDateHeader = idx == 0 ||
                                    _formatDateLabel(_messages[idx - 1].createdAt.toLocal()) !=
                                        dateLabel;

                                return Column(
                                  children: [
                                    if (showDateHeader)
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 10),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: Colors.grey
                                                .withValues(alpha: 0.14),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                            dateLabel,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color:
                                                  AppColors.textSecondaryLight,
                                            ),
                                          ),
                                        ),
                                      ),
                                    Align(
                                      alignment: isMe
                                          ? Alignment.centerRight
                                          : Alignment.centerLeft,
                                      child: GestureDetector(
                                        onTap: m.status == 'failed'
                                            ? () => _sendMessage(
                                                  retryText: m.messageText,
                                                  retryClientId: m.clientMsgId,
                                                )
                                            : null,
                                        child: Container(
                                          margin:
                                              const EdgeInsets.only(bottom: 8),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 14, vertical: 10),
                                          constraints: BoxConstraints(
                                              maxWidth: MediaQuery.of(context)
                                                      .size
                                                      .width *
                                                  0.76),
                                          decoration: BoxDecoration(
                                            color: isMe
                                                ? AppColors.primary
                                                : Theme.of(context).cardColor,
                                            border: isMe
                                                ? null
                                                : Border.all(
                                                    color:
                                                        AppColors.borderLight),
                                            borderRadius: BorderRadius.only(
                                              topLeft:
                                                  const Radius.circular(16),
                                              topRight:
                                                  const Radius.circular(16),
                                              bottomLeft:
                                                  Radius.circular(isMe ? 16 : 4),
                                              bottomRight:
                                                  Radius.circular(isMe ? 4 : 16),
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black
                                                    .withValues(alpha: 0.04),
                                                blurRadius: 4,
                                                offset: const Offset(0, 2),
                                              ),
                                            ],
                                          ),
                                          child: Column(
                                            crossAxisAlignment: isMe
                                                ? CrossAxisAlignment.end
                                                : CrossAxisAlignment.start,
                                            children: [
                                              if (!isMe &&
                                                  m.senderName != null &&
                                                  m.senderName!.isNotEmpty) ...[
                                                Text(
                                                  m.senderName!,
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
                                                    color: AppColors.primary,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                              ],
                                              Text(
                                                m.messageText,
                                                style: TextStyle(
                                                  color: isMe
                                                      ? Colors.white
                                                      : Theme.of(context)
                                                          .textTheme
                                                          .bodyLarge
                                                          ?.color,
                                                  fontSize: 14.5,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    m.status == 'failed'
                                                        ? 'Tap to retry'
                                                        : timeStr,
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      color: isMe
                                                          ? Colors.white70
                                                          : AppColors
                                                              .textSecondaryLight,
                                                    ),
                                                  ),
                                                  if (isMe) ...[
                                                    const SizedBox(width: 4),
                                                    _buildDeliveryIcon(m),
                                                  ],
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                border:
                    const Border(top: BorderSide(color: AppColors.borderLight)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgController,
                      textCapitalization: TextCapitalization.sentences,
                      minLines: 1,
                      maxLines: 4,
                      decoration: InputDecoration(
                        hintText: 'Write a message...',
                        isDense: true,
                        filled: true,
                        fillColor:
                            Theme.of(context).scaffoldBackgroundColor,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    backgroundColor: AppColors.primary,
                    child: IconButton(
                      icon: const Icon(Icons.send_rounded,
                          color: Colors.white, size: 20),
                      onPressed: () => _sendMessage(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
