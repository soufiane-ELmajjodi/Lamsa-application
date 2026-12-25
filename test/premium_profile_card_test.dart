import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/models/professional_profile.dart';
import 'package:flutter_application_1/models/salon.dart';
import 'package:flutter_application_1/pages/edit_profile_page.dart';
import 'package:flutter_application_1/pages/professional_profile_page.dart';
import 'package:flutter_application_1/pages/profile_page.dart';
import 'package:flutter_application_1/pages/salon_detail_page.dart';
import 'package:flutter_application_1/services/reviews_service.dart';
import 'package:flutter_application_1/state/app_state.dart';
import 'package:flutter_application_1/widgets/premium_profile_card.dart';
import 'package:flutter_application_1/widgets/rating_stars.dart';

import 'support/fakes.dart';

class _FakeReviewsService extends ReviewsService {
  _FakeReviewsService(this.profile);

  final ProfessionalProfile profile;

  @override
  Future<ProfessionalProfile> professionalProfile(String professionalId) async {
    return profile;
  }
}

void main() {
  testWidgets('GradientRingAvatar is circular, cover-cropped and glowing', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          backgroundColor: Colors.black,
          body: Center(
            child: GradientRingAvatar(
              label: 'SB',
              imageUrl: '/uploads/avatars/sb.jpg',
              size: 76,
            ),
          ),
        ),
      ),
    );

    expect(find.byType(GradientRingAvatar), findsOneWidget);
    expect(find.byType(ClipOval), findsOneWidget);
    final image = tester.widget<CachedNetworkImage>(
      find.byType(CachedNetworkImage),
    );
    expect(image.fit, BoxFit.cover);
    expect(image.width, lessThan(76));
    expect(image.height, image.width);

    final rings = tester
        .widgetList<Container>(
          find.descendant(
            of: find.byType(GradientRingAvatar),
            matching: find.byType(Container),
          ),
        )
        .toList();
    final ring = rings.firstWhere((container) {
      final decoration = container.decoration;
      return decoration is BoxDecoration &&
          decoration.shape == BoxShape.circle &&
          decoration.gradient != null;
    });
    final decoration = ring.decoration! as BoxDecoration;
    expect(decoration.gradient, isA<LinearGradient>());
    expect((decoration.gradient! as LinearGradient).colors, hasLength(4));
    expect(decoration.boxShadow, isNotNull);
    expect(decoration.boxShadow!, isNotEmpty);
  });

  testWidgets('GradientRingAvatar keeps an initials fallback when no photo', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: GradientRingAvatar(label: 'AB', size: 70),
          ),
        ),
      ),
    );
    expect(find.byType(ClipOval), findsOneWidget);
    expect(find.byType(CachedNetworkImage), findsNothing);
    expect(find.text('AB'), findsOneWidget);
  });

  testWidgets('DarkGlassCard blurs the backdrop and keeps its child', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: DarkGlassCard(
              padding: EdgeInsets.all(16),
              child: Text('Contenu'),
            ),
          ),
        ),
      ),
    );
    expect(find.byType(BackdropFilter), findsWidgets);
    expect(find.text('Contenu'), findsOneWidget);
  });

  testWidgets('profile page card stays readable and responsive on 320px', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    appState = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );
    await tester.runAsync(() async {
      await appState.signUp('Salma Bennani', 'salma@lamsa.test', 'Password1');
      await appState.verifyEmail(
        email: 'salma@lamsa.test',
        code: LocalAuthService.verificationCode,
      );
      await appState.updateProfile(name: 'Salma Bennani', phone: '0612345678');
    });

    await tester.pumpWidget(const LamsaApp(home: ProfilePage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(tester.takeException(), isNull);
    expect(find.byType(DarkGlassCard), findsOneWidget);
    expect(find.byType(GradientRingAvatar), findsOneWidget);
    expect(find.text('Salma Bennani'), findsOneWidget);
    expect(find.text('salma@lamsa.test'), findsOneWidget);
    expect(find.text('0612345678'), findsOneWidget);
    expect(find.text('Client'), findsOneWidget);
    expect(find.text('Réservations'), findsOneWidget);
    expect(find.text('Favoris'), findsOneWidget);
  });

  testWidgets('professional header uses the dark glass card and ring avatar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final profile = ProfessionalProfile(
      id: 'pro-1',
      name: 'Amine',
      title: 'Barbier',
      bio: 'Spécialiste du dégradé.',
      rating: 4.8,
      reviewCount: 12,
      isNew: false,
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
          professionalId: 'pro-1',
          service: _FakeReviewsService(profile),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(tester.takeException(), isNull);
    expect(find.byType(DarkGlassCard), findsOneWidget);
    expect(find.byType(GradientRingAvatar), findsOneWidget);
    expect(find.text('Amine'), findsWidgets);
    expect(find.text('Barbier'), findsOneWidget);
    expect(find.text('Spécialiste du dégradé.'), findsOneWidget);
    expect(find.text('4.8'), findsWidgets);
    final stars = tester.widget<RatingStars>(find.byType(RatingStars).first);
    expect(stars.onDark, isTrue);
  });

  testWidgets('salon detail professional card uses the premium glass style', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    appState = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );
    const salon = Salon(
      id: 'premium-card-test',
      name: 'Salon Test',
      city: 'Casablanca',
      district: 'Gauthier',
      coverUrl: '',
      rating: 4.8,
      reviewCount: 0,
      categoryIds: ['coupe'],
      services: [],
      tags: [],
      professionals: [
        Professional(
          id: 'pro-new',
          name: 'Amine Test',
          role: 'Barbier',
          rating: 4.8,
        ),
        Professional(
          id: 'pro-rated',
          name: 'Yasmine Test',
          role: 'Coiffeuse',
          rating: 4.9,
          reviewCount: 12,
        ),
      ],
    );

    await tester.pumpWidget(const LamsaApp(home: SalonDetailPage(salon: salon)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    expect(tester.takeException(), isNull);
    expect(find.byType(DarkGlassCard), findsNWidgets(2));
    expect(find.byType(GradientRingAvatar), findsNWidgets(2));
    expect(find.text('Amine Test'), findsOneWidget);
    expect(find.text('Barbier'), findsOneWidget);
    expect(find.text('Nouveau'), findsOneWidget);
    expect(find.text('Yasmine Test'), findsOneWidget);
    expect(find.text('Coiffeuse'), findsOneWidget);
    final stars = tester.widget<RatingStars>(find.byType(RatingStars).first);
    expect(stars.onDark, isTrue);
  });

  testWidgets('edit profile page uses the gradient ring avatar', (
    tester,
  ) async {
    appState = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );
    await tester.runAsync(() async {
      await appState.signUp('Photo Test', 'ring@lamsa.test', 'Password1');
      await appState.verifyEmail(
        email: 'ring@lamsa.test',
        code: LocalAuthService.verificationCode,
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const EditProfilePage(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(GradientRingAvatar), findsOneWidget);
    expect(find.text('Photo Test'), findsOneWidget);
  });
}
