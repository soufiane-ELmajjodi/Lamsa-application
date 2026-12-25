import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/api_client.dart';
import '../services/chat_realtime_service.dart';
import '../services/messages_service.dart';

/// Keeps the total unread-message count in sync for every message badge.
///
/// Values come from FastAPI (`/conversations/unread-count`) and are pushed in
/// real time over the chat socket whenever a message arrives or a thread is
/// marked read, so the badge drops to zero as soon as everything is consulted.
class MessagesInbox extends ChangeNotifier {
  MessagesInbox({
    MessagesService? service,
    ChatRealtime? realtime,
    bool Function()? isAuthenticated,
  }) : _service = service ?? MessagesService(),
       _realtime = realtime ?? chatRealtime,
       _isAuthenticated = isAuthenticated ?? (() => apiClient.isAuthenticated);

  final MessagesService _service;
  final ChatRealtime _realtime;
  final bool Function() _isAuthenticated;
  final StreamController<int> _changes = StreamController<int>.broadcast();

  StreamSubscription<ChatEvent>? _subscription;
  bool _started = false;
  int _unreadCount = 0;

  /// Bumped on start/stop so late REST answers from a previous session are
  /// dropped; [_pushVersion] does the same against older refresh() calls that
  /// raced with a newer socket push.
  int _epoch = 0;
  int _pushVersion = 0;

  int get unreadCount => _unreadCount;

  /// Emits the new count whenever it changes (useful for tests/observers).
  Stream<int> get changes => _changes.stream;

  void start() {
    if (_started) return;
    if (!_isAuthenticated()) return;
    _started = true;
    _epoch++;
    _subscription = _realtime.events.listen(_onEvent);
    unawaited(refresh());
  }

  void stop() {
    _started = false;
    _epoch++;
    _subscription?.cancel();
    _subscription = null;
    updateUnreadCount(0);
  }

  Future<void> refresh() async {
    final epoch = _epoch;
    final pushVersion = _pushVersion;
    try {
      final count = await _service.unreadCount();
      if (!_started || epoch != _epoch || pushVersion != _pushVersion) return;
      updateUnreadCount(count);
    } catch (_) {
      // Keep the last known count; the socket will correct it on the next event.
    }
  }

  void updateUnreadCount(int count) {
    final value = count < 0 ? 0 : count;
    if (_unreadCount == value) return;
    _unreadCount = value;
    if (!_changes.isClosed) _changes.add(value);
    notifyListeners();
  }

  void _onEvent(ChatEvent event) {
    // Backfill anything missed while the socket was down.
    if (event is ChatConnectionEvent) {
      if (event.connected && _started) unawaited(refresh());
      return;
    }
    if (event is MessagesUnreadEvent) {
      _pushVersion++;
      updateUnreadCount(event.unreadCount);
      return;
    }
    if (event is ChatMessageEvent && !event.message.mine && _started) {
      // A new incoming message always changes the total; refresh as a safety
      // net in case the dedicated unread push was missed.
      unawaited(refresh());
    }
  }

  @override
  void dispose() {
    stop();
    _changes.close();
    super.dispose();
  }
}

final messagesInbox = MessagesInbox();
