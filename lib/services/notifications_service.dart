import '../models/app_notification.dart';
import 'api_client.dart';

class NotificationsResult {
  const NotificationsResult({required this.items, required this.unreadCount});

  final List<AppNotification> items;
  final int unreadCount;
}

/// Unified notification center: bookings, messages and reviews.
class NotificationsService {
  NotificationsService({ApiClient? client}) : _client = client ?? apiClient;

  final ApiClient _client;

  Future<NotificationsResult> list({int page = 1, int limit = 50}) async {
    final response = await _client.get(
      '/notifications',
      query: {'page': '$page', 'limit': '$limit'},
      auth: true,
    );
    final data = response['data'];
    final meta = response['meta'];
    final items = [
      if (data is List)
        for (final item in data)
          if (item is Map<String, dynamic>) AppNotification.fromJson(item),
    ];
    return NotificationsResult(
      items: items,
      unreadCount: meta is Map
          ? (meta['unreadCount'] as num?)?.toInt() ?? 0
          : 0,
    );
  }

  /// Fills notification gaps for existing unread messages, recent reviews and
  /// upcoming bookings. Idempotent; safe to call on every launch/page open.
  Future<void> sync() async {
    await _client.post('/notifications/sync', auth: true);
  }

  Future<int> unreadCount() async {
    final response = await _client.get(
      '/notifications/unread-count',
      auth: true,
    );
    final data = response['data'];
    return data is Map ? (data['unreadCount'] as num?)?.toInt() ?? 0 : 0;
  }

  /// Returns the server-computed unread count after the update when available.
  Future<int?> markRead(String notificationId) async {
    final response = await _client.post(
      '/notifications/$notificationId/read',
      auth: true,
    );
    final data = response['data'];
    return data is Map ? (data['unreadCount'] as num?)?.toInt() : null;
  }

  /// Marks the consulted notifications read; returns the remaining server
  /// unread count when available. Rows stay in the history.
  Future<int?> markReadBatch(List<String> ids) async {
    if (ids.isEmpty) return null;
    final response = await _client.post(
      '/notifications/read',
      auth: true,
      body: {'ids': ids},
    );
    final data = response['data'];
    return data is Map ? (data['unreadCount'] as num?)?.toInt() : null;
  }

  Future<void> markAllRead() async {
    await _client.post('/notifications/read-all', auth: true);
  }
}
