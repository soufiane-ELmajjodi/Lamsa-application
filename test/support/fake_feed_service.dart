import 'package:flutter_application_1/models/feed_post.dart';
import 'package:flutter_application_1/services/feed_service.dart';

/// Test-only feed service. Never used by the application.
class FakeFeedService extends FeedService {
  FakeFeedService({List<FeedPost>? posts}) : posts = posts ?? samplePosts;

  final List<FeedPost> posts;
  final List<({String postId, bool liked})> likeCalls = [];
  final Map<String, List<FeedComment>> _comments = {};

  static final samplePosts = [
    FeedPost(
      id: 'post-1',
      mediaUrl: '',
      mediaType: 'IMAGE',
      caption: 'Coupe fraîche et barbe nette.',
      theme: 'barbe',
      likeCount: 12,
      commentCount: 3,
      salon: const FeedSalon(
        id: 'salon-1',
        name: 'Salon Atlas',
        city: 'Casablanca',
        district: 'Gauthier',
        rating: 4.8,
        reviewCount: 42,
        minPrice: 80,
      ),
      author: const FeedAuthor(id: 'pro-1', name: 'Karim Barber'),
    ),
  ];

  @override
  Future<List<FeedStoryGroup>> loadStories() async => const [];

  @override
  Future<void> markStoryViewed(String storyId) async {}

  @override
  Future<List<FeedPost>> loadFeed({
    String? theme,
    String? city,
    int page = 1,
    int limit = 10,
  }) async => posts;

  @override
  Future<void> setLike(String postId, bool liked) async {
    likeCalls.add((postId: postId, liked: liked));
  }

  @override
  Future<List<FeedComment>> comments(String postId) async =>
      _comments[postId] ?? const [];

  @override
  Future<FeedComment> addComment(String postId, String body) async {
    final comment = FeedComment(
      id: 'comment-${body.hashCode}',
      body: body,
      author: const FeedAuthor(id: 'me', name: 'Moi'),
    );
    _comments.putIfAbsent(postId, () => []).add(comment);
    return comment;
  }
}
