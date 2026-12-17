import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_notification.dart';
import '../services/api_client.dart';
import '../services/chat_realtime_service.dart';
import '../services/notifications_service.dart';

/// Keeps the unread notification count and pushes fresh notifications to the UI.
class NotificationsInbox extends ChangeNotifier {
  NotificationsInbox({NotificationsService? service, ChatRealtime? realtime})
    : _service = service ?? NotificationsService(),
      _realtime = realtime ?? chatRealtime;

  final NotificationsService _service;
  final ChatRealtime _realtime;
  final StreamController<AppNotification> _incoming =
      StreamController<AppNotification>.broadcast();

  StreamSubscription<ChatEvent>? _subscription;
  bool _started = false;
  int _unreadCount = 0;

  int get unreadCount => _unreadCount;

  Stream<AppNotification> get incoming => _incoming.stream;

  void start() {
    if (_started) return;
    if (!apiClient.isAuthenticated) return;
    _started = true;
    _subscription = _realtime.events.listen(_onEvent);
    unawaited(_bootstrap());
  }

  Future<void> _bootstrap() async {
    try {
      await _service.sync();
    } catch (_) {
      // Sync is best-effort; the list still works without it.
    }
    await refresh();
  }

  void stop() {
    _started = false;
    _subscription?.cancel();
    _subscription = null;
    updateUnreadCount(0);
  }

  Future<void> refresh() async {
    try {
      final count = await _service.unreadCount();
      updateUnreadCount(count);
    } catch (_) {
      // Keep the last known count; the socket will correct it on the next event.
    }
  }

  void updateUnreadCount(int count) {
    final value = count < 0 ? 0 : count;
    if (_unreadCount == value) return;
    _unreadCount = value;
    notifyListeners();
  }

  void _onEvent(ChatEvent event) {
    if (event is! NotificationRealtimeEvent) return;
    updateUnreadCount(event.unreadCount);
    if (event.isNew && event.notification != null) {
      _incoming.add(event.notification!);
    }
  }
}

final notificationsInbox = NotificationsInbox();
