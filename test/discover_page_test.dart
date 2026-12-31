import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_application_1/l10n/app_translations.dart';
import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/models/salon.dart';
import 'package:flutter_application_1/pages/discover_page.dart';
import 'package:flutter_application_1/pages/main_shell.dart';
import 'package:flutter_application_1/pages/salon_detail_page.dart';
import 'package:flutter_application_1/pages/salons_page.dart';
import 'package:flutter_application_1/services/salon_repository.dart';
import 'package:flutter_application_1/state/app_state.dart';
import 'package:flutter_application_1/theme/app_theme.dart';

import 'support/fake_feed_service.dart';
import 'support/fakes.dart';

const _testCategories = <Category>[
  Category(
    id: 'coupe',
    slug: 'coupe',
    name: 'Coupe',
    subtitle: 'Coupes & dégradés',
    icon: Icons.content_cut_rounded,
    accent: Color(0xFF8068C9),
    tint: Color(0xFFECE7FA),
  ),
  Category(
    id: 'coiffure-femme',
    slug: 'coiffure-femme',
    name: 'Coiffure femme',
    subtitle: 'Brushing & coiffage',
    icon: Icons.face_3_rounded,
    accent: Color(0xFF4CAF7D),
    tint: Color(0xFFE3F0E8),
  ),
  Category(
    id: 'massage',
    slug: 'massage',
    name: 'Massage',
    subtitle: 'Détente & bien-être',
    icon: Icons.self_improvement_rounded,
    accent: Color(0xFFC98A4B),
    tint: Color(0xFFF8EDDD),
  ),
];

class _DiscoverFakeRepository implements SalonRepository {
  _DiscoverFakeRepository(this._salons);

  final List<Salon> _salons;

  @override
  List<Category> get categories => _testCategories;

  @override
  List<Salon> get salons => _salons;

  @override
  List<ServiceOffer> get serviceOffers => const [];

  @override
  List<String> get cities => const ['Casablanca'];

  @override
  Future<void> load() async {}

  @override
  Future<Salon?> fetchDetail(String id) async => byId(id);

  @override
  Salon? byId(String id) {
    for (final salon in _salons) {
      if (salon.id == id) return salon;
    }
    return null;
  }

  @override
  List<Salon> search({String? city, String? categoryId, String? query}) =>
      _salons;
}

Salon _salon({
  required String id,
  required String name,
  required double rating,
  int reviewCount = 10,
  double? price = 100,
  String city = 'Casablanca',
  String district = 'Gauthier',
  double latitude = 33.5899,
  double longitude = -7.6323,
  List<String> categoryIds = const ['coupe'],
  List<OpeningHour> hours = const [],
  List<String> businessCategories = const [],
  List<Service>? services,
  double? distanceKm,
}) {
  final effectiveServices =
      services ??
      [
        if (price != null)
          Service(
            id: '$id-service',
            name: 'Prestation $name',
            price: price,
            durationMin: 30,
            categoryId: categoryIds.isNotEmpty ? categoryIds.first : 'coupe',
          ),
      ];
  return Salon(
    id: id,
    name: name,
    city: city,
    district: district,
    coverUrl: '',
    latitude: latitude,
    longitude: longitude,
    rating: rating,
    reviewCount: reviewCount,
    categoryIds: categoryIds,
    services: effectiveServices,
    professionals: const [],
    tags: const [],
    hours: hours,
    businessCategories: businessCategories,
    minPriceOverride: price,
    distanceKm: distanceKm,
  );
}

Future<void> _pumpDiscover(
  WidgetTester tester, {
  Size logical = const Size(430, 1800),
}) async {
  final view = tester.view;
  view.physicalSize = Size(logical.width * 3, logical.height * 3);
  view.devicePixelRatio = 3;
  addTearDown(() {
    view.resetPhysicalSize();
    view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: AppTheme.lightFor(AppGenderTheme.neutral),
      home: const DiscoverPage(),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const geolocatorChannel = MethodChannel('flutter.baseflow.com/geolocator');

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // GPS is reported as disabled so location flows fail fast in tests.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          geolocatorChannel,
          (call) async =>
              call.method == 'isLocationServiceEnabled' ? false : null,
        );
    appState = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(geolocatorChannel, null);
  });

  test('discover translations are available', () {
    expect(translate('Découvrir', 'en'), 'Discover');
    expect(translate('Coiffure homme', 'en'), 'Men’s hair');
    expect(translate('Barbier', 'ar'), 'حلاق');
    expect(
      translate('Rechercher un salon, une prestation...', 'en'),
      'Search for a salon, a service...',
    );
    expect(
      translate('Les meilleurs salons près de vous', 'en'),
      'Top salons near you',
    );
    expect(translate('Meilleures notes', 'ar'), 'أعلى تقييم');
    expect(translate('Appliquer', 'en'), 'Apply');
  });

  test('availability, distance and query helpers follow the catalogue', () {
    final now = DateTime(2026, 12, 31, 10, 0); // Thursday, 10:00
    final thursday = now.weekday % 7;
    final openMorning = _salon(
      id: 'open',
      name: 'Open',
      rating: 4.8,
      price: 120,
      hours: [
        OpeningHour(
          dayOfWeek: thursday,
          isClosed: false,
          opensAtMinutes: 9 * 60,
          closesAtMinutes: 19 * 60,
        ),
      ],
    );
    final opensLater = _salon(
      id: 'later',
      name: 'Later',
      rating: 4.2,
      price: 90,
      hours: [
        OpeningHour(
          dayOfWeek: thursday,
          isClosed: false,
          opensAtMinutes: 12 * 60,
          closesAtMinutes: 20 * 60,
        ),
      ],
    );
    final closedDay = _salon(
      id: 'closed',
      name: 'Closed',
      rating: 4.9,
      price: 70,
      hours: [
        OpeningHour(
          dayOfWeek: thursday,
          isClosed: true,
          opensAtMinutes: 9 * 60,
          closesAtMinutes: 18 * 60,
        ),
      ],
    );
    expect(isSalonAvailableNow(openMorning, now: now), isTrue);
    expect(isSalonAvailableNow(opensLater, now: now), isFalse);
    expect(isSalonAvailableNow(closedDay, now: now), isFalse);
    expect(
      isSalonAvailableNow(openMorning, now: DateTime(2026, 12, 31, 21, 0)),
      isFalse,
    );
    expect(salonAvailabilityLabel(opensLater, now: now).isOpen, isFalse);
    expect(
      salonAvailabilityLabel(openMorning, now: now).label,
      startsWith('Ouvert'),
    );

    expect(
      isSalonAvailableNow(_salon(id: 'a', name: 'A', rating: 4, price: 80)),
      isTrue,
    );
    expect(
      isSalonAvailableNow(
        _salon(id: 'b', name: 'B', rating: 4, price: null, services: const []),
      ),
      isFalse,
    );

    final casa = _salon(
      id: 'casa',
      name: 'Casa',
      rating: 4.1,
      price: 80,
      latitude: 33.5899,
      longitude: -7.6323,
    );
    final rabat = _salon(
      id: 'rabat',
      name: 'Rabat',
      rating: 4.9,
      price: 300,
      latitude: 34.0209,
      longitude: -6.8416,
    );
    final nearCasa = resolveSalonDistanceKm(
      casa,
      userLat: 33.59,
      userLng: -7.63,
    );
    expect(nearCasa, isNotNull);
    expect(nearCasa!, lessThan(2));
    expect(resolveSalonDistanceKm(casa), isNull);
    expect(
      resolveSalonDistanceKm(
        _salon(
          id: 'known',
          name: 'Known',
          rating: 4,
          price: 50,
          distanceKm: 2.4,
        ),
      ),
      2.4,
    );

    final all = [casa, rabat];
    // Default: best rated first.
    expect(
      queryDiscoverSalons(
        salons: all,
        allCategories: _testCategories,
      ).map((s) => s.id),
      ['rabat', 'casa'],
    );
    // Nearby sorts by distance from the user.
    expect(
      queryDiscoverSalons(
        salons: all,
        allCategories: _testCategories,
        quickFilters: const {DiscoverQuickFilter.nearby},
        userLat: 33.59,
        userLng: -7.63,
      ).map((s) => s.id),
      ['casa', 'rabat'],
    );
    // Advanced filters.
    expect(
      queryDiscoverSalons(
        salons: all,
        allCategories: _testCategories,
        filters: const DiscoverFilters(maxPrice: 200),
      ).map((s) => s.id),
      ['casa'],
    );
    expect(
      queryDiscoverSalons(
        salons: all,
        allCategories: _testCategories,
        filters: const DiscoverFilters(minRating: 4.5),
      ).map((s) => s.id),
      ['rabat'],
    );
    expect(
      queryDiscoverSalons(
        salons: all,
        allCategories: _testCategories,
        filters: const DiscoverFilters(sort: DiscoverSort.priceAsc),
      ).map((s) => s.id),
      ['casa', 'rabat'],
    );
    // Search on name / service and category matching.
    expect(
      queryDiscoverSalons(
        salons: all,
        allCategories: _testCategories,
        query: 'rabat',
      ).map((s) => s.id),
      ['rabat'],
    );
    expect(
      salonMatchesDiscoverCategory(
        _salon(
          id: 'femme',
          name: 'Studio',
          rating: 4,
          categoryIds: const ['coiffure-femme'],
        ),
        'coiffure-femme',
        _testCategories,
      ),
      isTrue,
    );
    expect(
      salonMatchesDiscoverCategory(
        _salon(
          id: 'barber',
          name: 'Barber',
          rating: 4,
          price: null,
          services: const [],
          businessCategories: const ['barber'],
        ),
        'barbier',
        _testCategories,
      ),
      isTrue,
    );
    expect(
      salonMatchesDiscoverCategory(
        _salon(
          id: 'nails',
          name: 'Nails',
          rating: 4,
          services: const [
            Service(
              id: 's',
              name: 'Manucure brésilienne',
              price: 80,
              durationMin: 30,
              categoryId: 'other',
            ),
          ],
        ),
        'onglerie',
        _testCategories,
      ),
      isTrue,
    );
    expect(salonCategoryLabelFor(casa, _testCategories), 'Coupe');
  });

  testWidgets(
    'Discover page shows header, categories, banner and both salon sections',
    (tester) async {
      await appState.bootstrap();
      await _pumpDiscover(tester);
      expect(tester.takeException(), isNull);

      // Header: location + calendar, notifications, profile.
      expect(
        find.byKey(const ValueKey('discover-location-button')),
        findsOneWidget,
      );
      expect(find.text('Localisation'), findsOneWidget);
      expect(find.text('Choisir une ville'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('discover-action-bookings')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('discover-action-notifications')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('discover-action-profile')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('discover-search-field')),
        findsOneWidget,
      );
      final search = tester.widget<TextField>(
        find.byKey(const ValueKey('discover-search-field')),
      );
      expect(
        search.decoration?.hintText,
        'Rechercher un salon, une prestation...',
      );
      expect(
        find.byKey(const ValueKey('discover-filter-button')),
        findsOneWidget,
      );

      // 8 horizontal pastel category cards.
      expect(discoverCategories.length, 8);
      expect(
        find.byKey(const ValueKey('discover-category-coiffure-homme')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('discover-category-coiffure-femme')),
        findsOneWidget,
      );
      expect(find.text('Coiffure homme'), findsWidgets);
      expect(find.text('Coiffure femme'), findsWidgets);
      final categoriesScroll = find.descendant(
        of: find.byKey(const ValueKey('discover-categories-rail')),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.text('Épilation'),
        120,
        scrollable: categoriesScroll,
      );
      expect(find.text('Épilation'), findsOneWidget);
      expect(find.text('Spa & Hammam'), findsOneWidget);

      // Promotional banner.
      expect(find.text('Prenez soin de vous, à prix doux.'), findsOneWidget);
      expect(
        find.text(
          'Découvrez les salons et offres sélectionnés près de chez vous.',
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('discover-promo-arrow')),
        findsOneWidget,
      );

      // Sections and quick filters.
      expect(find.text('Les meilleurs salons près de vous'), findsOneWidget);
      expect(find.text('Voir tout'), findsOneWidget);
      expect(find.text('Salons disponibles maintenant'), findsOneWidget);
      expect(find.text('Disponible maintenant'), findsOneWidget);
      expect(find.text('Près de vous'), findsOneWidget);
      expect(find.text('Meilleures notes'), findsOneWidget);

      // Salon cards in both sections with favourite hearts and info.
      expect(
        find.byKey(const ValueKey('discover-best-card-atelier-test')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('discover-best-card-studio-test')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('discover-available-card-atelier-test')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('discover-available-card-studio-test')),
        findsOneWidget,
      );
      expect(find.text('Atelier Test'), findsNWidgets(2));
      expect(find.text('Studio Test'), findsNWidgets(2));
      expect(find.byIcon(Icons.favorite_border_rounded), findsNWidgets(4));
      expect(find.text('Dès 50 DH'), findsOneWidget);
      expect(find.text('Dès 120 DH'), findsOneWidget);
      expect(find.text('Gauthier, Casablanca'), findsOneWidget);

      // The banner arrow scrolls smoothly to the available salons section.
      await tester.tap(find.byKey(const ValueKey('discover-promo-arrow')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('search filters the salons and handles the empty state', (
    tester,
  ) async {
    await appState.bootstrap();
    await _pumpDiscover(tester);

    await tester.enterText(
      find.byKey(const ValueKey('discover-search-field')),
      'Studio',
    );
    await tester.pump();
    expect(find.text('Studio Test'), findsNWidgets(2));
    expect(find.text('Atelier Test'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('discover-search-clear')));
    await tester.pump();
    expect(find.text('Atelier Test'), findsNWidgets(2));
    expect(find.text('Studio Test'), findsNWidgets(2));

    // Search also matches services ("Massage relaxant" on Atelier Test).
    await tester.enterText(
      find.byKey(const ValueKey('discover-search-field')),
      'massage',
    );
    await tester.pump();
    expect(find.text('Atelier Test'), findsNWidgets(2));
    expect(find.text('Studio Test'), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('discover-search-field')),
      'introuvable-xyz',
    );
    await tester.pump();
    expect(
      find.text('Aucun salon ne correspond à votre recherche.'),
      findsWidgets,
    );
    await tester.tap(
      find.byKey(const ValueKey('discover-reset-filters')).first,
    );
    await tester.pump();
    expect(find.text('Atelier Test'), findsNWidgets(2));
    expect(find.text('Studio Test'), findsNWidgets(2));
  });

  testWidgets('category cards filter the salons and toggle off', (
    tester,
  ) async {
    await appState.bootstrap();
    await _pumpDiscover(tester);

    await tester.tap(
      find.byKey(const ValueKey('discover-category-coiffure-femme')),
    );
    await tester.pump();
    expect(find.text('Studio Test'), findsNWidgets(2));
    expect(find.text('Atelier Test'), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey('discover-category-coiffure-homme')),
    );
    await tester.pump();
    expect(find.text('Atelier Test'), findsNWidgets(2));
    expect(find.text('Studio Test'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('discover-category-barbier')));
    await tester.pump();
    expect(find.text('Atelier Test'), findsNWidgets(2));
    expect(find.text('Studio Test'), findsNothing);

    // Tapping the active category again removes the filter.
    await tester.tap(find.byKey(const ValueKey('discover-category-barbier')));
    await tester.pump();
    expect(find.text('Atelier Test'), findsNWidgets(2));
    expect(find.text('Studio Test'), findsNWidgets(2));
  });

  testWidgets('quick and advanced filters change the results and order', (
    tester,
  ) async {
    final repo = _DiscoverFakeRepository([
      _salon(id: 'beta', name: 'Beta Barber', rating: 4.1, price: 80),
      _salon(
        id: 'zeta',
        name: 'Zeta Salon',
        rating: 4.9,
        reviewCount: 30,
        price: 300,
      ),
      _salon(
        id: 'gamma',
        name: 'Gamma Spa',
        rating: 4.5,
        reviewCount: 8,
        price: 150,
        categoryIds: const ['massage'],
        businessCategories: const ['spa'],
      ),
      _salon(
        id: 'delta',
        name: 'Delta Nouveau',
        rating: 4.7,
        reviewCount: 0,
        price: null,
        services: const [],
      ),
    ]);
    appState = AppState(auth: LocalAuthService(), repository: repo);
    await appState.bootstrap();
    await _pumpDiscover(tester, logical: const Size(700, 2400));
    expect(tester.takeException(), isNull);

    double cardY(String id) => tester
        .getTopLeft(find.byKey(ValueKey('discover-available-card-$id')))
        .dy;

    // Recommended order: rating descending.
    expect(cardY('zeta'), lessThan(cardY('delta')));
    expect(cardY('delta'), lessThan(cardY('gamma')));
    expect(cardY('gamma'), lessThan(cardY('beta')));

    // "Meilleures notes" keeps the rating order.
    await tester.tap(find.byKey(const ValueKey('discover-quick-topRated')));
    await tester.pump();
    expect(cardY('zeta'), lessThan(cardY('beta')));

    // "Disponible maintenant" hides salons that cannot be booked.
    await tester.tap(find.byKey(const ValueKey('discover-quick-availableNow')));
    await tester.pump();
    expect(find.text('Delta Nouveau'), findsNothing);
    expect(find.text('Beta Barber'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('discover-quick-availableNow')));
    await tester.pump();

    // "Près de vous" asks for location when none is known.
    await tester.tap(find.byKey(const ValueKey('discover-quick-nearby')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(
      find.text('Activez la localisation pour trier par distance.'),
      findsOneWidget,
    );

    // Advanced filters: price ascending reorders the best salons.
    await tester.tap(find.byKey(const ValueKey('discover-filter-button')));
    await tester.pumpAndSettle();
    expect(find.text('Filtres'), findsOneWidget);
    expect(find.text('Note minimale'), findsOneWidget);
    expect(find.text('Prix maximum'), findsOneWidget);
    expect(find.text('Trier par'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('filter-sort-priceAsc')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('discover-filter-apply')));
    await tester.pumpAndSettle();
    expect(cardY('beta'), lessThan(cardY('gamma')));
    expect(cardY('gamma'), lessThan(cardY('zeta')));

    // Rating + price filters narrow the results.
    await tester.tap(find.byKey(const ValueKey('discover-filter-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('discover-filter-reset')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('filter-rating-4.5')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('filter-price-200')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('discover-filter-apply')));
    await tester.pumpAndSettle();
    expect(find.text('Gamma Spa'), findsWidgets);
    expect(find.text('Zeta Salon'), findsNothing);
    expect(find.text('Beta Barber'), findsNothing);
    expect(find.text('Delta Nouveau'), findsNothing);
  });

  testWidgets('favourite button is wired and the city picker filters results', (
    tester,
  ) async {
    await appState.bootstrap();
    await _pumpDiscover(tester);

    await tester.tap(
      find.byKey(const ValueKey('discover-favorite-atelier-test')).first,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(
      find.text('Connectez-vous pour enregistrer vos salons favoris.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('discover-location-button')));
    await tester.pumpAndSettle();
    expect(find.text('Me localiser'), findsOneWidget);
    expect(find.byKey(const ValueKey('discover-choose-city')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('discover-choose-city')));
    await tester.pumpAndSettle();
    expect(find.text('Choisissez votre ville'), findsOneWidget);
    await tester.tap(find.text('Marrakech').last);
    await tester.pumpAndSettle();

    expect(find.text('Studio Test'), findsNWidgets(2));
    expect(find.text('Atelier Test'), findsNothing);
  });

  testWidgets('location sheet explains when GPS is unavailable', (
    tester,
  ) async {
    await appState.bootstrap();
    await _pumpDiscover(tester);
    await tester.tap(find.byKey(const ValueKey('discover-location-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('discover-locate-me')));
    await tester.pumpAndSettle();
    expect(
      find.text('Localisation indisponible pour le moment.'),
      findsOneWidget,
    );
  });

  testWidgets('Voir tout opens the full salon list', (tester) async {
    await appState.bootstrap();
    await _pumpDiscover(tester);
    await tester.tap(find.text('Voir tout'));
    await tester.pumpAndSettle();
    expect(find.byType(SalonsPage), findsOneWidget);
  });

  testWidgets('tapping a salon card opens its detail page', (tester) async {
    appState = AppState(
      auth: LocalAuthService(),
      repository: _DiscoverFakeRepository([
        _salon(
          id: 'alpha',
          name: 'Alpha Salon',
          rating: 4.6,
          reviewCount: 0,
          price: 120,
        ),
      ]),
    );
    await appState.bootstrap();
    await _pumpDiscover(tester);
    await tester.tap(find.byKey(const ValueKey('discover-best-card-alpha')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(SalonDetailPage), findsOneWidget);
  });

  testWidgets('MainShell opens Découvrir from the bottom navigation', (
    tester,
  ) async {
    await tester.pumpWidget(
      LamsaApp(home: MainShell(feedService: FakeFeedService())),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('Découvrir'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('discover-search-field')), findsOneWidget);
    expect(find.text('Coiffure homme'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Discover page is responsive on compact and wide screens', (
    tester,
  ) async {
    await appState.bootstrap();
    await _pumpDiscover(tester, logical: const Size(320, 568));
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView).first, const Offset(0, -1600));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Salons disponibles maintenant'), findsOneWidget);

    await _pumpDiscover(tester, logical: const Size(1100, 1700));
    expect(tester.takeException(), isNull);
    expect(find.text('Les meilleurs salons près de vous'), findsOneWidget);
    expect(find.text('Salons disponibles maintenant'), findsOneWidget);
  });
}
