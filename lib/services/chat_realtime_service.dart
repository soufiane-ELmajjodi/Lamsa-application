import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../config/app_config.dart';
import '../models/app_notification.dart';
import '../models/message.dart';
import '../state/app_state.dart';
import 'api_client.dart';
import 'messages_service.dart';

sealed class ChatEvent {
  const ChatEvent();
}

class ChatMessageEvent extends ChatEvent {
  const ChatMessageEvent(this.message);

  final ChatMessage message;
}

class ChatReadEvent extends ChatEvent {
  const ChatReadEvent({
    required this.conversationId,
    required this.readerId,
    this.readAt,
  });

  final String conversationId;
  final String readerId;
  final DateTime? readAt;
}

class ChatConnectionEvent extends ChatEvent {
  const ChatConnectionEvent(this.connected);

  final bool connected;
}

class ChatSocketError extends ChatEvent {
  const ChatSocketError({required this.code, required this.message});

  final String code;
  final String message;
}

/// A new notification arrived, or its read state / badge count changed.
class NotificationRealtimeEvent extends ChatEvent {
  const NotificationRealtimeEvent({
    required this.unreadCount,
    this.notification,
    this.isNew = false,
  });

  final AppNotification? notification;
  final int unreadCount;
  final bool isNew;
}

/// The signed-in user's total unread-message count changed.
class MessagesUnreadEvent extends ChatEvent {
  const MessagesUnreadEvent({required this.unreadCount, this.conversationId});

  final int unreadCount;
  final String? conversationId;
}

/// The user's favorites badge changed (new or consulted favorites).
class FavoritesUnseenEvent extends ChatEvent {
  const FavoritesUnseenEvent({required this.unseenCount, this.total = 0});

  final int unseenCount;
  final int total;
}

/// Small surface the UI needs; makes the socket injectable in widget tests.
abstract class ChatRealtime {
  Stream<ChatEvent> get events;

  bool get isConnected;

  void start();

  void stop();

  void sendRead(String conversationId);
}

/// WebSocket client for messages and read receipts.
///
/// The socket is authenticated with a single-use ticket fetched over HTTPS,
/// so the JWT never appears in a URL. Reconnects use capped exponential
/// backoff, and the chat UI keeps a slow REST fallback while disconnected.
class ChatRealtimeService extends ChangeNotifier implements ChatRealtime {
  ChatRealtimeService({
    MessagesService? messages,
    WebSocketConnector? connector,
  }) : _messages = messages ?? MessagesService(),
       _connectSocket = connector ?? WebSocketChannel.connect;

  final MessagesService _messages;
  final WebSocketConnector _connectSocket;

  final StreamController<ChatEvent> _events =
      StreamController<ChatEvent>.broadcast();

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _reconnectTimer;
  Timer? _heartbeat;
  bool _wanted = false;
  bool _connecting = false;
  bool _connected = false;
  int _attempt = 0;

  /// Incremented by start()/stop(): an in-flight connection attempt or socket
  /// callback from an older epoch is ignored so quick logout/login cannot
  /// leave duplicate sockets or let an old socket tear down the current one.
  int _epoch = 0;
  DateTime? _lastFrameAt;

  @override
  Stream<ChatEvent> get events => _events.stream;

  @override
  bool get isConnected => _connected;

  @override
  void start() {
    if (_wanted) return;
    // Sessions are restored asynchronously; MainShell starts us once signed in.
    if (!apiClient.isAuthenticated) return;
    _wanted = true;
    _attempt = 0;
    _epoch++;
    unawaited(_connect());
  }

  @override
  void stop() {
    _wanted = false;
    _epoch++;
    _connecting = false;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _heartbeat?.cancel();
    _heartbeat = null;
    _subscription?.cancel();
    _subscription = null;
    _channel?.sink.close();
    _channel = null;
    _setConnected(false);
  }

  @override
  void sendRead(String conversationId) {
    _send({'type': 'read', 'conversationId': conversationId});
  }

  Future<void> _connect() async {
    if (!_wanted || _connecting || _connected) return;
    if (!apiClient.isAuthenticated) {
      // Logged out (or session refresh failed): stop until the next login.
      _wanted = false;
      return;
    }
    final epoch = _epoch;
    _connecting = true;
    WebSocketChannel? channel;
    try {
      final ticket = await _messages.socketTicket();
      if (!_wanted || epoch != _epoch) return;
      final uri = _socketUri(ticket);
      channel = _connectSocket(uri);
      _channel = channel;
      await channel.ready.timeout(const Duration(seconds: 12));
      if (!_wanted || epoch != _epoch || _channel != channel) {
        if (_channel == channel) _channel = null;
        await channel.sink.close();
        return;
      }
      final activeChannel = channel;
      _subscription = activeChannel.stream.listen(
        (raw) {
          if (epoch != _epoch || _channel != activeChannel) return;
          _onFrame(raw);
        },
        onDone: () => _onClosedFor(epoch, activeChannel),
        onError: (_) => _onClosedFor(epoch, activeChannel),
        cancelOnError: true,
      );
      _attempt = 0;
      _lastFrameAt = DateTime.now();
      _setConnected(true);
      _heartbeat?.cancel();
      _heartbeat = Timer.periodic(const Duration(seconds: 25), (_) {
        if (epoch != _epoch) return;
        final last = _lastFrameAt;
        if (last != null &&
            DateTime.now().difference(last) > const Duration(seconds: 55)) {
          // The socket stopped answering: force a clean reconnect.
          _channel?.sink.close();
          _onClosedFor(epoch, activeChannel);
          return;
        }
        _send({'type': 'ping'});
      });
    } on ApiException catch (error) {
      debugPrint('Chat socket ticket failed: ${error.message}');
      await _failConnect(epoch, channel);
    } catch (error) {
      debugPrint('Chat socket connection failed: $error');
      await _failConnect(epoch, channel);
    } finally {
      if (epoch == _epoch) _connecting = false;
    }
  }

  Future<void> _failConnect(int epoch, WebSocketChannel? channel) async {
    if (epoch != _epoch) return;
    if (channel != null) {
      if (_channel == channel) _channel = null;
      try {
        await channel.sink.close();
      } catch (_) {}
    }
    _setConnected(false);
    _scheduleReconnect();
  }

  Uri _socketUri(String ticket) {
    final base = Uri.parse(AppConfig.apiBaseUrl);
    final basePath = base.path.endsWith('/')
        ? base.path.substring(0, base.path.length - 1)
        : base.path;
    return base.replace(
      scheme: base.scheme == 'https' ? 'wss' : 'ws',
      path: '$basePath/ws/chat',
      queryParameters: {'ticket': ticket},
    );
  }

  void _onFrame(dynamic raw) {
    _lastFrameAt = DateTime.now();
    if (raw is! String) return;
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return;
    }
    if (decoded is! Map<String, dynamic>) return;
    switch (decoded['type']) {
      case 'message.new':
      case 'message.ack':
        final message = decoded['message'];
        if (message is Map<String, dynamic>) {
          _emit(
            ChatMessageEvent(
              ChatMessage.fromJson(message, currentUserId: appState.user?.id),
            ),
          );
        }
      case 'message.read':
        final conversationId = decoded['conversationId'];
        final readerId = decoded['readerId'];
        if (conversationId is String && readerId is String) {
          _emit(
            ChatReadEvent(
              conversationId: conversationId,
              readerId: readerId,
              readAt: DateTime.tryParse(decoded['readAt'] as String? ?? '')
                  ?.toLocal(),
            ),
          );
        }
      case 'notification.new':
        final notification = decoded['notification'];
        if (notification is Map<String, dynamic>) {
          _emit(
            NotificationRealtimeEvent(
              notification: AppNotification.fromJson(notification),
              unreadCount:
                  (decoded['unreadCount'] as num?)?.toInt() ?? 0,
              isNew: true,
            ),
          );
        }
      case 'notification.read':
        _emit(
          NotificationRealtimeEvent(
            unreadCount: (decoded['unreadCount'] as num?)?.toInt() ?? 0,
          ),
        );
      case 'messages.unread':
        _emit(
          MessagesUnreadEvent(
            unreadCount: (decoded['unreadCount'] as num?)?.toInt() ?? 0,
            conversationId: decoded['conversationId'] as String?,
          ),
        );
      case 'favorites.unseen':
        _emit(
          FavoritesUnseenEvent(
            unseenCount: (decoded['unseenCount'] as num?)?.toInt() ?? 0,
            total: (decoded['total'] as num?)?.toInt() ?? 0,
          ),
        );
      case 'error':
        _emit(
          ChatSocketError(
            code: decoded['code'] as String? ?? 'ERROR',
            message:
                decoded['message'] as String? ??
                'Erreur de connexion temps réel.',
          ),
        );
      case 'pong':
        break;
    }
  }

  void _onClosedFor(int epoch, WebSocketChannel? channel) {
    if (epoch != _epoch) return;
    // A stale socket must never tear down the currently active one.
    if (channel != null && _channel != channel) return;
    _heartbeat?.cancel();
    _heartbeat = null;
    _subscription?.cancel();
    _subscription = null;
    _channel = null;
    _setConnected(false);
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (!_wanted || _connected) return;
    _reconnectTimer?.cancel();
    final seconds = math.min(30, 1 << math.min(_attempt, 5));
    _attempt++;
    _reconnectTimer = Timer(Duration(seconds: seconds), () {
      _reconnectTimer = null;
      unawaited(_connect());
    });
  }

  void _send(Map<String, dynamic> payload) {
    final channel = _channel;
    if (channel == null || !_connected) return;
    try {
      channel.sink.add(jsonEncode(payload));
    } catch (_) {
      _onClosedFor(_epoch, channel);
    }
  }

  void _setConnected(bool value) {
    if (_connected == value) return;
    _connected = value;
    notifyListeners();
    _emit(ChatConnectionEvent(value));
  }

  void _emit(ChatEvent event) {
    if (!_events.isClosed) _events.add(event);
  }

  @override
  void dispose() {
    stop();
    _events.close();
    super.dispose();
  }
}

typedef WebSocketConnector = WebSocketChannel Function(Uri uri);

final chatRealtime = ChatRealtimeService();
