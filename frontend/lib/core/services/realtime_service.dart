import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:chalo/core/network/api_client.dart';

class RealtimeService {
  static final RealtimeService _instance = RealtimeService._internal();
  factory RealtimeService() => _instance;
  RealtimeService._internal();

  WebSocketChannel? _userChannel;
  StreamSubscription? _sub;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  String? _activeToken;
  bool _manualDisconnect = false;
  int _reconnectAttempts = 0;

  // Tracks which conversation the user currently has open in foreground
  int? activeConversationId;

  final StreamController<Map<String, dynamic>> _eventController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<bool> _connectionController =
      StreamController<bool>.broadcast();

  Stream<Map<String, dynamic>> get events => _eventController.stream;
  Stream<bool> get connectionChanges => _connectionController.stream;
  bool _isConnected = false;
  bool get isConnected => _isConnected;

  static Uri buildWebSocketUri(String path, String token) {
    final baseUri = Uri.parse(ApiClient().baseUrl);
    final wsScheme = baseUri.scheme == 'https' ? 'wss' : 'ws';
    final cleanBasePath = baseUri.path.endsWith('/')
        ? baseUri.path.substring(0, baseUri.path.length - 1)
        : baseUri.path;
    final cleanPath = path.startsWith('/') ? path : '/$path';
    return Uri(
      scheme: wsScheme,
      host: baseUri.host,
      port: baseUri.hasPort ? baseUri.port : null,
      path: '$cleanBasePath$cleanPath',
      queryParameters: {'token': token},
    );
  }

  void connect(String accessToken) {
    if (accessToken.isEmpty) return;
    if (_activeToken == accessToken && _userChannel != null && _isConnected) {
      return;
    }
    _activeToken = accessToken;
    _manualDisconnect = false;
    _reconnectAttempts = 0;
    _openUserSocket();
  }

  void _openUserSocket() {
    _cleanupSocket();
    final token = _activeToken;
    if (token == null || token.isEmpty || _manualDisconnect) return;

    try {
      final wsUri = buildWebSocketUri('/chat/ws/user', token);
      _userChannel = WebSocketChannel.connect(wsUri);
      _setConnected(true);

      _sub = _userChannel!.stream.listen(
        (raw) {
          _reconnectAttempts = 0;
          if (!_isConnected) _setConnected(true);
          try {
            final parsed = jsonDecode(raw.toString());
            if (parsed is Map<String, dynamic>) {
              _eventController.add(parsed);
            }
          } catch (_) {}
        },
        onError: (_) {
          _setConnected(false);
          _scheduleReconnect();
        },
        onDone: () {
          _setConnected(false);
          _scheduleReconnect();
        },
        cancelOnError: false,
      );

      _pingTimer = Timer.periodic(const Duration(seconds: 25), (_) {
        try {
          _userChannel?.sink.add(jsonEncode({'type': 'ping'}));
        } catch (_) {}
      });
    } catch (e) {
      debugPrint('[RealtimeService] WebSocket connect error: $e');
      _setConnected(false);
      _scheduleReconnect();
    }
  }

  void _setConnected(bool val) {
    if (_isConnected != val) {
      _isConnected = val;
      _connectionController.add(val);
    }
  }

  void _scheduleReconnect() {
    if (_manualDisconnect || _activeToken == null) return;
    _reconnectTimer?.cancel();
    _reconnectAttempts++;
    final seconds = (_reconnectAttempts * 2).clamp(2, 20);
    _reconnectTimer = Timer(Duration(seconds: seconds), _openUserSocket);
  }

  void _cleanupSocket() {
    _pingTimer?.cancel();
    _pingTimer = null;
    _sub?.cancel();
    _sub = null;
    try {
      _userChannel?.sink.close();
    } catch (_) {}
    _userChannel = null;
  }

  void disconnect() {
    _manualDisconnect = true;
    _activeToken = null;
    _reconnectTimer?.cancel();
    _cleanupSocket();
    _setConnected(false);
  }
}
