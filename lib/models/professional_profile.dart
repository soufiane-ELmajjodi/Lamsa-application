/// Public professional profile with aggregated stars and client reviews.
class ProfessionalProfile {
  const ProfessionalProfile({
    required this.id,
    required this.name,
    required this.rating,
    required this.reviewCount,
    required this.isNew,
    required this.services,
    required this.salon,
    required this.reviews,
    this.title,
    this.bio,
    this.avatarUrl,
  });

  final String id;
  final String name;
  final String? title;
  final String? bio;
  final String? avatarUrl;
  final double rating;
  final int reviewCount;
  final bool isNew;
  final List<ProfessionalProfileService> services;
  final ProfessionalSalonSummary salon;
  final List<ProfessionalReview> reviews;

  factory ProfessionalProfile.fromJson(Map<String, dynamic> json) {
    final professional = json['professional'];
    final data = professional is Map<String, dynamic>
        ? professional
        : const <String, dynamic>{};
    final salon = json['salon'];
    final reviews = json['reviews'];
    return ProfessionalProfile(
      id: data['id'] as String? ?? '',
      name: data['displayName'] as String? ?? 'Professionnel',
      title: data['title'] as String?,
      bio: data['bio'] as String?,
      avatarUrl: data['avatarUrl'] as String?,
      rating: (data['rating'] as num?)?.toDouble() ?? 0,
      reviewCount: (data['reviewCount'] as num?)?.toInt() ?? 0,
      isNew: data['isNew'] == true,
      services: [
        if (data['services'] is List)
          for (final item in data['services'] as List)
            if (item is Map<String, dynamic>)
              ProfessionalProfileService.fromJson(item),
      ],
      salon: ProfessionalSalonSummary.fromJson(
        salon is Map<String, dynamic> ? salon : const {},
      ),
      reviews: [
        if (reviews is List)
          for (final item in reviews)
            if (item is Map<String, dynamic>) ProfessionalReview.fromJson(item),
      ],
    );
  }
}

class ProfessionalProfileService {
  const ProfessionalProfileService({
    required this.id,
    required this.name,
    required this.price,
    required this.durationMinutes,
  });

  final String id;
  final String name;
  final double price;
  final int durationMinutes;

  factory ProfessionalProfileService.fromJson(Map<String, dynamic> json) {
    return ProfessionalProfileService(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0,
      durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 0,
    );
  }
}

class ProfessionalSalonSummary {
  const ProfessionalSalonSummary({
    required this.id,
    required this.name,
    required this.city,
    required this.coverImage,
    required this.rating,
    required this.reviewCount,
  });

  final String id;
  final String name;
  final String city;
  final String coverImage;
  final double rating;
  final int reviewCount;

  factory ProfessionalSalonSummary.fromJson(Map<String, dynamic> json) {
    return ProfessionalSalonSummary(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      city: json['city'] as String? ?? '',
      coverImage: json['coverImage'] as String? ?? '',
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class ProfessionalReview {
  const ProfessionalReview({
    required this.id,
    required this.rating,
    required this.createdAt,
    required this.authorName,
    this.comment,
  });

  final String id;
  final int rating;
  final String? comment;
  final DateTime createdAt;
  final String authorName;

  factory ProfessionalReview.fromJson(Map<String, dynamic> json) {
    final author = json['author'];
    return ProfessionalReview(
      id: json['id'] as String? ?? '',
      rating: (json['rating'] as num?)?.toInt() ?? 0,
      comment: json['comment'] as String?,
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '')?.toLocal() ??
          DateTime.now(),
      authorName: author is Map<String, dynamic>
          ? author['name'] as String? ?? 'Client'
          : 'Client',
    );
  }
}
