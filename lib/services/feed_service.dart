import '../models/feed_post.dart';
import 'api_client.dart';

class FeedService {
  FeedService({ApiClient? client}) : _client = client ?? apiClient;

  final ApiClient _client;

  Future<List<FeedPost>> loadFeed({
    String? theme,
    String? city,
    int page = 1,
    int limit = 10,
  }) async {
    final response = await _client.get(
      '/feed',
      query: {
        'page': '$page',
        'limit': '$limit',
        if (theme != null && theme.isNotEmpty) 'theme': theme,
        if (city != null && city.isNotEmpty) 'city': city,
      },
      auth: true,
    );
    final data = response['data'];
    return [
      if (data is List)
        for (final item in data)
          if (item is Map<String, dynamic>) FeedPost.fromJson(item),
    ];
  }

  Future<void> setLike(String postId, bool liked) async {
    if (liked) {
      await _client.post('/feed/$postId/like', auth: true);
    } else {
      await _client.delete('/feed/$postId/like', auth: true);
    }
  }

  Future<List<FeedComment>> comments(String postId) async {
    final response = await _client.get(
      '/feed/$postId/comments',
      query: const {'limit': '50'},
      auth: true,
    );
    final data = response['data'];
    return [
      if (data is List)
        for (final item in data)
          if (item is Map<String, dynamic>) FeedComment.fromJson(item),
    ];
  }

  Future<FeedComment> addComment(String postId, String body) async {
    final response = await _client.post(
      '/feed/$postId/comments',
      body: {'body': body},
      auth: true,
    );
    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException('Réponse inattendue du serveur.');
    }
    return FeedComment.fromJson(data);
  }

  Future<FeedPost> publish({
    required String salonId,
    required List<int> bytes,
    required String filename,
    String? contentType,
    String? caption,
    String? theme,
  }) async {
    final response = await _client.upload(
      '/owner/posts',
      field: 'file',
      bytes: bytes,
      filename: filename,
      contentType: contentType,
      fields: {
        'salonId': salonId,
        if (caption != null && caption.trim().isNotEmpty)
          'caption': caption.trim(),
        if (theme != null && theme.isNotEmpty) 'theme': theme,
      },
    );
    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException('Réponse inattendue du serveur.');
    }
    return FeedPost.fromJson(data);
  }

  Future<List<FeedPost>> ownerPosts(String salonId) async {
    final response = await _client.get(
      '/owner/posts',
      query: {'salonId': salonId},
      auth: true,
    );
    final data = response['data'];
    return [
      if (data is List)
        for (final item in data)
          if (item is Map<String, dynamic>) FeedPost.fromJson(item),
    ];
  }

  Future<void> deletePost(String postId) async {
    await _client.delete('/owner/posts/$postId', auth: true);
  }

  Future<List<FeedStoryGroup>> loadStories() async {
    final response = await _client.get('/feed/stories', auth: true);
    final data = response['data'];
    return [
      if (data is List)
        for (final item in data)
          if (item is Map)
            FeedStoryGroup.fromJson(item.cast<String, dynamic>()),
    ];
  }

  Future<void> markStoryViewed(String storyId) async {
    await _client.post('/feed/stories/$storyId/view', auth: true);
  }

  /// Likes or unlikes a story; returns the server-side counters.
  Future<({bool liked, int likeCount})> setStoryLike(
    String storyId,
    bool liked,
  ) async {
    final response = liked
        ? await _client.post('/feed/stories/$storyId/like', auth: true)
        : await _client.delete('/feed/stories/$storyId/like', auth: true);
    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException('Réponse inattendue du serveur.');
    }
    return (
      liked: data['liked'] == true,
      likeCount: (data['likeCount'] as num?)?.toInt() ?? 0,
    );
  }

  /// Unique viewers of one of the salon's own stories.
  Future<StoryViewersResult> storyViewers(String storyId) async {
    final response = await _client.get(
      '/owner/stories/$storyId/viewers',
      auth: true,
    );
    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException('Réponse inattendue du serveur.');
    }
    return StoryViewersResult.fromJson(data);
  }

  Future<FeedStory> publishStory({
    required String salonId,
    required List<int> bytes,
    required String filename,
    String? contentType,
    String? caption,
  }) async {
    final response = await _client.upload(
      '/owner/stories',
      field: 'file',
      bytes: bytes,
      filename: filename,
      contentType: contentType,
      fields: {
        'salonId': salonId,
        if (caption != null && caption.trim().isNotEmpty)
          'caption': caption.trim(),
      },
    );
    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException('Réponse inattendue du serveur.');
    }
    return FeedStory.fromJson(data);
  }

  Future<void> deleteStory(String storyId) async {
    await _client.delete('/owner/stories/$storyId', auth: true);
  }
}
