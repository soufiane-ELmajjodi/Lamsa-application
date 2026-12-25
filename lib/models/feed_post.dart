class FeedSalon {
  const FeedSalon({
    required this.id,
    required this.name,
    required this.city,
    this.district,
    this.coverImage,
    this.rating = 0,
    this.reviewCount = 0,
    this.minPrice,
    this.audience = 'ALL',
  });

  factory FeedSalon.fromJson(Map<String, dynamic> json) {
    final city = json['city'];
    return FeedSalon(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      city: city is Map ? city['name'] as String? ?? '' : '',
      district: json['district'] as String?,
      coverImage: json['coverImage'] as String?,
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
      minPrice: (json['minPrice'] as num?)?.toDouble(),
      audience: json['audience'] as String? ?? 'ALL',
    );
  }

  final String id;
  final String name;
  final String city;
  final String? district;
  final String? coverImage;
  final double rating;
  final int reviewCount;
  final double? minPrice;
  final String audience;
}

class FeedAuthor {
  const FeedAuthor({required this.id, required this.name, this.avatarUrl});

  factory FeedAuthor.fromJson(Map<String, dynamic> json) => FeedAuthor(
    id: json['id'] as String? ?? '',
    name: json['fullName'] as String? ?? '',
    avatarUrl: json['avatarUrl'] as String?,
  );

  final String id;
  final String name;
  final String? avatarUrl;
}

class FeedPost {
  const FeedPost({
    required this.id,
    required this.mediaUrl,
    required this.mediaType,
    required this.salon,
    required this.author,
    this.caption,
    this.theme,
    this.likeCount = 0,
    this.commentCount = 0,
    this.isLiked = false,
    this.createdAt,
  });

  factory FeedPost.fromJson(Map<String, dynamic> json) => FeedPost(
    id: json['id'] as String,
    mediaUrl: json['mediaUrl'] as String? ?? '',
    mediaType: json['mediaType'] as String? ?? 'IMAGE',
    caption: json['caption'] as String?,
    theme: json['theme'] as String?,
    likeCount: (json['likeCount'] as num?)?.toInt() ?? 0,
    commentCount: (json['commentCount'] as num?)?.toInt() ?? 0,
    isLiked: json['isLiked'] == true,
    createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
    salon: FeedSalon.fromJson(
      json['salon'] is Map<String, dynamic>
          ? json['salon'] as Map<String, dynamic>
          : const {},
    ),
    author: FeedAuthor.fromJson(
      json['author'] is Map<String, dynamic>
          ? json['author'] as Map<String, dynamic>
          : const {},
    ),
  );

  final String id;
  final String mediaUrl;
  final String mediaType;
  final String? caption;
  final String? theme;
  final int likeCount;
  final int commentCount;
  final bool isLiked;
  final DateTime? createdAt;
  final FeedSalon salon;
  final FeedAuthor author;

  bool get isVideo => mediaType.toUpperCase() == 'VIDEO';

  FeedPost copyWith({bool? isLiked, int? likeCount, int? commentCount}) {
    return FeedPost(
      id: id,
      mediaUrl: mediaUrl,
      mediaType: mediaType,
      caption: caption,
      theme: theme,
      likeCount: likeCount ?? this.likeCount,
      commentCount: commentCount ?? this.commentCount,
      isLiked: isLiked ?? this.isLiked,
      createdAt: createdAt,
      salon: salon,
      author: author,
    );
  }
}

class FeedComment {
  const FeedComment({
    required this.id,
    required this.body,
    required this.author,
    this.createdAt,
  });

  factory FeedComment.fromJson(Map<String, dynamic> json) => FeedComment(
    id: json['id'] as String,
    body: json['body'] as String? ?? '',
    createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
    author: FeedAuthor.fromJson(
      json['user'] is Map<String, dynamic>
          ? json['user'] as Map<String, dynamic>
          : const {},
    ),
  );

  final String id;
  final String body;
  final DateTime? createdAt;
  final FeedAuthor author;
}

class FeedStory {
  const FeedStory({
    required this.id,
    required this.mediaUrl,
    required this.mediaType,
    this.caption,
    this.createdAt,
    this.expiresAt,
    this.viewed = false,
    this.isOwn = false,
    this.viewCount = 0,
    this.liked = false,
    this.likeCount = 0,
  });

  factory FeedStory.fromJson(Map<String, dynamic> json) => FeedStory(
    id: json['id'] as String? ?? '',
    mediaUrl: json['mediaUrl'] as String? ?? '',
    mediaType: json['mediaType'] as String? ?? 'IMAGE',
    caption: json['caption'] as String?,
    createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
    expiresAt: DateTime.tryParse(json['expiresAt'] as String? ?? ''),
    viewed: json['viewed'] == true,
    isOwn: json['isOwn'] == true,
    viewCount: (json['viewCount'] as num?)?.toInt() ?? 0,
    liked: json['liked'] == true,
    likeCount: (json['likeCount'] as num?)?.toInt() ?? 0,
  );

  final String id;
  final String mediaUrl;
  final String mediaType;
  final String? caption;
  final DateTime? createdAt;
  final DateTime? expiresAt;
  final bool viewed;
  final bool isOwn;
  final int viewCount;
  final bool liked;
  final int likeCount;

  bool get isVideo => mediaType.toUpperCase() == 'VIDEO';

  /// True once the 24h lifetime has elapsed.
  bool get isExpired => expiresAt != null && !expiresAt!.isAfter(DateTime.now());

  FeedStory copyWith({
    bool? viewed,
    int? viewCount,
    bool? liked,
    int? likeCount,
  }) {
    return FeedStory(
      id: id,
      mediaUrl: mediaUrl,
      mediaType: mediaType,
      caption: caption,
      createdAt: createdAt,
      expiresAt: expiresAt,
      viewed: viewed ?? this.viewed,
      isOwn: isOwn,
      viewCount: viewCount ?? this.viewCount,
      liked: liked ?? this.liked,
      likeCount: likeCount ?? this.likeCount,
    );
  }
}

/// One unique viewer of a story (returned to the story's owner).
class StoryViewer {
  const StoryViewer({required this.user, this.viewedAt});

  factory StoryViewer.fromJson(Map<String, dynamic> json) => StoryViewer(
    user: FeedAuthor.fromJson(
      json['user'] is Map
          ? (json['user'] as Map).cast<String, dynamic>()
          : const {},
    ),
    viewedAt: DateTime.tryParse(json['viewedAt'] as String? ?? '')?.toLocal(),
  );

  final FeedAuthor user;
  final DateTime? viewedAt;
}

/// Unique viewer list + counters for one of the salon's own stories.
class StoryViewersResult {
  const StoryViewersResult({
    required this.storyId,
    required this.viewCount,
    required this.likeCount,
    required this.viewers,
  });

  factory StoryViewersResult.fromJson(Map<String, dynamic> json) =>
      StoryViewersResult(
        storyId: json['storyId'] as String? ?? '',
        viewCount: (json['viewCount'] as num?)?.toInt() ?? 0,
        likeCount: (json['likeCount'] as num?)?.toInt() ?? 0,
        viewers: [
          if (json['viewers'] is List)
            for (final item in json['viewers'] as List)
              if (item is Map)
                StoryViewer.fromJson(item.cast<String, dynamic>()),
        ],
      );

  final String storyId;
  final int viewCount;
  final int likeCount;
  final List<StoryViewer> viewers;
}

class FeedStoryGroup {
  const FeedStoryGroup({
    required this.salon,
    required this.author,
    required this.stories,
    this.seen = false,
  });

  factory FeedStoryGroup.fromJson(Map<String, dynamic> json) => FeedStoryGroup(
    salon: FeedSalon.fromJson(
      json['salon'] is Map
          ? (json['salon'] as Map).cast<String, dynamic>()
          : const {},
    ),
    author: FeedAuthor.fromJson(
      json['author'] is Map
          ? (json['author'] as Map).cast<String, dynamic>()
          : const {},
    ),
    seen: json['seen'] == true,
    stories: [
      if (json['stories'] is List)
        for (final item in json['stories'] as List)
          if (item is Map) FeedStory.fromJson(item.cast<String, dynamic>()),
    ],
  );

  final FeedSalon salon;
  final FeedAuthor author;
  final bool seen;
  final List<FeedStory> stories;
}
