import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/models/professional_profile.dart';
import 'package:flutter_application_1/pages/professional_profile_page.dart';
import 'package:flutter_application_1/services/reviews_service.dart';

class FakeReviewsService extends ReviewsService {
  FakeReviewsService(this.profile);

  final ProfessionalProfile profile;

  @override
  Future<ProfessionalProfile> professionalProfile(String professionalId) async {
    return profile;
  }
}

void main() {
  test('professional profile parses aggregate stars and reviews', () {
    final profile = ProfessionalProfile.fromJson({
      'professional': {
        'id': 'pro-1',
        'displayName': 'Amine',
        'title': 'Barbier',
        'bio': 'Spécialiste du dégradé.',
        'avatarUrl': null,
        'rating': 4.8,
        'reviewCount': 12,
        'isNew': false,
        'services': [
          {
            'id': 'service-1',
            'name': 'Coupe + barbe',
            'price': 130,
            'durationMinutes': 45,
          },
        ],
      },
      'salon': {
        'id': 'salon-1',
        'name': 'EBA',
        'city': 'Casablanca',
        'coverImage': '',
        'rating': 4.6,
        'reviewCount': 20,
      },
      'reviews': [
        {
          'id': 'review-1',
          'rating': 5,
          'comment': 'Excellent travail.',
          'createdAt': '2026-12-03T10:00:00Z',
          'author': {'name': 'Sofia'},
        },
      ],
    });

    expect(profile.name, 'Amine');
    expect(profile.rating, 4.8);
    expect(profile.reviewCount, 12);
    expect(profile.isNew, isFalse);
    expect(profile.services.single.name, 'Coupe + barbe');
    expect(profile.salon.name, 'EBA');
    expect(profile.reviews.single.authorName, 'Sofia');
    expect(profile.reviews.single.rating, 5);
  });

  testWidgets('professional profile displays stars and client reviews', (
    tester,
  ) async {
    final profile = ProfessionalProfile(
      id: 'pro-1',
      name: 'Amine',
      title: 'Barbier',
      bio: 'Spécialiste du dégradé.',
      rating: 4.8,
      reviewCount: 12,
      isNew: false,
      services: const [
        ProfessionalProfileService(
          id: 'service-1',
          name: 'Coupe + barbe',
          price: 130,
          durationMinutes: 45,
        ),
      ],
      salon: const ProfessionalSalonSummary(
        id: 'salon-1',
        name: 'EBA',
        city: 'Casablanca',
        coverImage: '',
        rating: 4.6,
        reviewCount: 20,
      ),
      reviews: [
        ProfessionalReview(
          id: 'review-1',
          rating: 5,
          comment: 'Excellent travail.',
          createdAt: DateTime(2026, 12, 3),
          authorName: 'Sofia',
        ),
      ],
    );

    await tester.pumpWidget(
      LamsaApp(
        home: ProfessionalProfilePage(
          professionalId: 'pro-1',
          service: FakeReviewsService(profile),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Amine'), findsWidgets);
    expect(find.text('4.8'), findsWidgets);
    expect(find.text('12 avis vérifiés'), findsOneWidget);
    expect(find.text('Excellent travail.'), findsOneWidget);
    expect(find.text('Sofia'), findsOneWidget);
    expect(find.text('Coupe + barbe'), findsOneWidget);
  });

  testWidgets('a new professional stays visible with a new-talent state', (
    tester,
  ) async {
    final profile = ProfessionalProfile(
      id: 'pro-2',
      name: 'Leïla',
      title: 'Coiffeuse',
      rating: 0,
      reviewCount: 0,
      isNew: true,
      services: const [],
      salon: const ProfessionalSalonSummary(
        id: 'salon-1',
        name: 'EBA',
        city: 'Casablanca',
        coverImage: '',
        rating: 4.6,
        reviewCount: 20,
      ),
      reviews: const [],
    );

    await tester.pumpWidget(
      LamsaApp(
        home: ProfessionalProfilePage(
          professionalId: 'pro-2',
          service: FakeReviewsService(profile),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Leïla'), findsWidgets);
    expect(find.text('Nouveau talent'), findsOneWidget);
    expect(find.textContaining('Pas encore d’avis'), findsOneWidget);
  });
}
