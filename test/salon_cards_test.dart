import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/models/salon.dart';
import 'package:flutter_application_1/pages/salons_page.dart';
import 'package:flutter_application_1/state/app_state.dart';
import 'package:flutter_application_1/widgets/premium_glass.dart';
import 'package:flutter_application_1/widgets/salon_card.dart';

import 'support/fakes.dart';

const _services = [
  Service(
    id: 's1',
    name: 'Coupe',
    price: 80,
    durationMin: 30,
    categoryId: 'coupe',
  ),
  Service(
    id: 's2',
    name: 'Barbe',
    price: 50,
    durationMin: 20,
    categoryId: 'barbe',
  ),
  Service(
    id: 's3',
    name: 'Soin',
    price: 120,
    durationMin: 40,
    categoryId: 'soin',
  ),
  Service(
    id: 's4',
    name: 'Masque',
    price: 90,
    durationMin: 25,
    categoryId: 'soin',
  ),
];

const _salon = Salon(
  id: 'salon-glass',
  name: 'Salon Atlas',
  city: 'Casablanca',
  district: 'Gauthier',
  coverUrl: '',
  rating: 4.8,
  reviewCount: 42,
  categoryIds: ['coupe', 'barbe'],
  services: _services,
  professionals: [],
  tags: ['Hommes'],
  isPopular: true,
  minPriceOverride: 50,
);

Widget _wrap(Widget child) {
  return MaterialApp(
    locale: const Locale('fr'),
    supportedLocales: const [Locale('fr')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  testWidgets('compact SalonCard keeps its content on the dark glass panel', (
    tester,
  ) async {
    var opened = 0;
    var booked = 0;
    var favorited = 0;
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 276,
          child: SalonCard(
            salon: _salon,
            compact: true,
            onTap: () => opened++,
            onBook: () => booked++,
            onFavorite: () => favorited++,
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(PremiumGlassPanel), findsOneWidget);
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(find.text('Salon Atlas'), findsOneWidget);
    expect(find.text('Gauthier, Casablanca'), findsOneWidget);
    expect(find.text('4.8'), findsOneWidget);
    expect(find.text('(42)'), findsOneWidget);
    expect(find.text('dès 50 DH'), findsOneWidget);
    expect(find.text('Réserver'), findsOneWidget);
    // The popular badge stays hidden on compact cards, like before.
    expect(find.text('Populaire'), findsNothing);

    await tester.tap(find.text('Réserver'));
    expect(booked, 1);
    expect(opened, 0);

    await tester.tap(find.byIcon(Icons.favorite_border_rounded));
    expect(favorited, 1);

    await tester.tap(find.text('Salon Atlas'));
    expect(opened, 1);
  });

  testWidgets('full SalonCard keeps services, price and favorite state', (
    tester,
  ) async {
    var favorited = 0;
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 320,
          child: SalonCard(
            salon: _salon,
            isFavorite: true,
            onTap: () {},
            onBook: () {},
            onFavorite: () => favorited++,
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(PremiumGlassPanel), findsOneWidget);
    expect(find.text('Salon Atlas'), findsOneWidget);
    expect(find.text('Gauthier, Casablanca'), findsOneWidget);
    expect(find.text('Populaire'), findsOneWidget);
    expect(find.text('Coupe'), findsOneWidget);
    expect(find.text('Barbe'), findsOneWidget);
    expect(find.text('Soin'), findsOneWidget);
    expect(find.text('À PARTIR DE'), findsOneWidget);
    expect(find.text('50 DH'), findsOneWidget);
    expect(find.text('Réserver'), findsOneWidget);
    expect(find.byIcon(Icons.favorite_rounded), findsWidgets);

    await tester.tap(find.byIcon(Icons.favorite_rounded).first);
    expect(favorited, 1);
  });

  testWidgets('wide SalonCard stays compact and keeps its content', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 520,
          child: SalonCard(
            salon: _salon,
            wide: true,
            onTap: () {},
            onBook: () {},
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(PremiumGlassPanel), findsOneWidget);
    expect(find.text('Salon Atlas'), findsOneWidget);
    expect(find.text('Coupe'), findsOneWidget);
    expect(find.text('À PARTIR DE'), findsOneWidget);
    expect(find.text('Réserver'), findsOneWidget);
  });

  testWidgets('Google-imported salon shows provenance and no booking CTA', (
    tester,
  ) async {
    const googleSalon = Salon(
      id: 'google-1',
      name: 'Glow Studio',
      city: 'Rabat',
      district: 'Agdal',
      coverUrl: '',
      rating: 0,
      reviewCount: 0,
      categoryIds: [],
      services: [],
      professionals: [],
      tags: [],
      source: 'GOOGLE',
      googleRating: 4.2,
      googleRatingCount: 10,
    );
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 276,
          child: SalonCard(
            salon: googleSalon,
            compact: true,
            onTap: () {},
            onBook: () {},
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Google Maps'), findsOneWidget);
    expect(find.text('4.2'), findsOneWidget);
    expect(find.text('Google'), findsOneWidget);
    expect(find.text('Réserver'), findsNothing);
    expect(find.text('Prix sur demande'), findsOneWidget);
  });

  testWidgets('compact SalonCard fits narrow widths and large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.35;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 276,
          child: SalonCard(
            salon: _salon,
            compact: true,
            onTap: () {},
            onBook: () {},
            onFavorite: () {},
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Salon Atlas'), findsOneWidget);
    expect(find.text('Réserver'), findsOneWidget);
  });

  testWidgets('salon without services shows Bientôt instead of Réserver', (
    tester,
  ) async {
    const noServices = Salon(
      id: 'empty-1',
      name: 'Bareber Wafa',
      city: 'Casablanca',
      district: 'Berchid',
      coverUrl: '',
      rating: 0,
      reviewCount: 0,
      categoryIds: [],
      services: [],
      professionals: [],
      tags: [],
    );
    var booked = 0;
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 276,
          child: SalonCard(
            salon: noServices,
            compact: true,
            onTap: () {},
            onBook: () => booked++,
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Bientôt'), findsOneWidget);
    expect(find.text('Réserver'), findsNothing);
    expect(find.text('Prix sur demande'), findsOneWidget);
    await tester.tap(find.text('Bientôt'));
    expect(booked, 0);
  });

  testWidgets('salon card borders are thin and subtle with a soft glow', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 276,
          child: SalonCard(salon: _salon, compact: true, onTap: () {}),
        ),
      ),
    );

    final panel = tester.widget<PremiumGlassPanel>(
      find.byType(PremiumGlassPanel),
    );
    expect(panel.borderWidth, lessThan(1));
    expect(panel.borderOpacity, lessThan(1));

    final outer = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(PremiumGlassPanel),
            matching: find.byType(Container),
          )
          .first,
    );
    final decoration = outer.decoration! as BoxDecoration;
    final border = decoration.gradient! as LinearGradient;
    expect(border.colors.first.a, lessThan(0.35));
    expect(border.colors[1].a, lessThan(0.35));
    expect(border.colors[2].a, lessThan(0.35));
    expect(decoration.boxShadow, isNotEmpty);
    expect(find.byType(BackdropFilter), findsOneWidget);
  });

  testWidgets('Explorer renders the salon cards on premium dark glass', (
    tester,
  ) async {
    appState = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );
    await appState.bootstrap();
    await tester.pumpWidget(const LamsaApp(home: SalonsPage()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(PremiumGlassPanel), findsNWidgets(2));
    expect(find.text('Atelier Test'), findsOneWidget);
    expect(find.text('Studio Test'), findsOneWidget);
    expect(find.text('4.8'), findsOneWidget);
    expect(find.text('4.6'), findsOneWidget);
  });
}
