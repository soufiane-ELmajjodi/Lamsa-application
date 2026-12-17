import '../models/professional_profile.dart';
import 'api_client.dart';

class SalonReview {
  const SalonReview({
    required this.id,
    required this.rating,
    required this.comment,
    required this.createdAt,
    required this.authorName,
    this.professionalName,
  });

  final String id;
  final int rating;
  final String? comment;
  final DateTime createdAt;
  final String authorName;
  final String? professionalName;

  factory SalonReview.fromJson(Map<String, dynamic> json) {
    final author = json['author'];
    final professional = json['professional'];
    return SalonReview(
      id: json['id'] as String,
      rating: (json['rating'] as num?)?.toInt() ?? 0,
      comment: json['comment'] as String?,
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      authorName: author is Map
          ? author['name'] as String? ?? 'Client'
          : 'Client',
      professionalName: professional is Map
          ? professional['displayName'] as String?
          : null,
    );
  }
}

/// Reviews for salon profiles and for completed bookings.
class ReviewsService {
  ReviewsService({ApiClient? client}) : _client = client ?? apiClient;

  final ApiClient _client;

  Future<List<SalonReview>> forSalon(String salonId, {int limit = 5}) async {
    final response = await _client.get(
      '/salons/$salonId/reviews',
      query: {'limit': '$limit'},
    );
    final data = response['data'];
    return [
      if (data is List)
        for (final item in data)
          if (item is Map<String, dynamic>) SalonReview.fromJson(item),
    ];
  }

  Future<ProfessionalProfile> professionalProfile(String professionalId) async {
    final response = await _client.get('/professionals/$professionalId');
    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException('Réponse inattendue du serveur.');
    }
    return ProfessionalProfile.fromJson(data);
  }

  Future<void> create({
    required String salonId,
    required String bookingId,
    required int rating,
    String? comment,
  }) async {
    await _client.post(
      '/salons/$salonId/reviews',
      auth: true,
      body: {
        'bookingId': bookingId,
        'rating': rating,
        if (comment != null && comment.trim().isNotEmpty)
          'comment': comment.trim(),
      },
    );
  }
}
