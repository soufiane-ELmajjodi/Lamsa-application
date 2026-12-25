import 'api_client.dart';

/// Favorites badge helpers: unseen favorites since the last consultation.
class FavoritesService {
  FavoritesService({ApiClient? client}) : _client = client ?? apiClient;

  final ApiClient _client;

  Future<int> unseenCount() async {
    final response = await _client.get('/favorites/unseen-count', auth: true);
    final data = response['data'];
    return data is Map ? (data['unseenCount'] as num?)?.toInt() ?? 0 : 0;
  }

  /// Marks every favorite as consulted; rows stay in the history.
  Future<int> markSeen() async {
    final response = await _client.post('/favorites/seen', auth: true);
    final data = response['data'];
    return data is Map ? (data['unseenCount'] as num?)?.toInt() ?? 0 : 0;
  }
}
