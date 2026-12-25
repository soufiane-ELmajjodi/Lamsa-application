import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/api_client.dart';
import '../services/chat_realtime_service.dart';
import '../services/favorites_service.dart';

/// Keeps the unseen-favorites count in sync for the heart badge.
///
/// Values come from FastAPI (`/favorites/unseen-count`) and are pushed in real
/// time over the socket when favorites change or are consulted, so the badge
/// disappears as soon as the favorites page has been viewed.
class FavoritesInbox extends ChangeNotifier {
  FavoritesInbox({
    FavoritesService? service,
    ChatRealtime? realtime,
    bool Function()? isAuthenticated,
  }) : _service = service ?? FavoritesService(),
       _realtime = realtime ?? chatRealtime,
       _isAuthenticated = isAuthenticated ?? (() => apiClient.isAuthenticated);

  final FavoritesService _service;
  final ChatRealtime _realtime;
  final bool Function() _isAuthenticated;

  StreamSubscription<ChatEvent>? _subscription;
  bool _started = false;
  int _unseenCount = 0;
  int _total = 0;

  /// Bumped on start/stop so late REST answers from a previous session are
  /// dropped; [_pushVersion] does the same against older refresh() calls that
  /// raced with a newer socket push.
  int _epoch = 0;
  int _pushVersion = 0;

  int get unreadCount => _unseenCount;
  int get total => _total;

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
      final count = await _service.unseenCount();
      if (!_started || epoch != _epoch || pushVersion != _pushVersion) return;
      updateUnreadCount(count);
    } catch (_) {
      // Keep the last known count; the socket will correct it on the next event.
    }
  }

  /// Marks consulted favorites as seen (opening the favorites page).
  Future<void> markSeen() async {
    try {
      final remaining = await _service.markSeen();
      _pushVersion++;
      updateUnreadCount(remaining);
    } catch (_) {
      // Keep the badge; the socket or the next visit will settle it.
    }
  }

  void updateUnreadCount(int count) {
    final value = count < 0 ? 0 : count;
    if (_unseenCount == value) return;
    _unseenCount = value;
    notifyListeners();
  }

  void _onEvent(ChatEvent event) {
    if (event is ChatConnectionEvent) {
      if (event.connected && _started) unawaited(refresh());
      return;
    }
    if (event is FavoritesUnseenEvent) {
      _pushVersion++;
      _total = event.total;
      updateUnreadCount(event.unseenCount);
    }
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}

final favoritesInbox = FavoritesInbox();
