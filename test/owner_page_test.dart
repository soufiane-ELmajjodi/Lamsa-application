import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/models/user.dart';
import 'package:flutter_application_1/pages/coiffeur_page.dart';
import 'package:flutter_application_1/services/owner_service.dart';
import 'package:flutter_application_1/state/app_state.dart';

import 'support/fakes.dart';
import 'support/owner_tools_fakes.dart';
import 'support/subscription_fakes.dart';

FakeSubscriptionsService _subscriptions() => FakeSubscriptionsService(
  snapshot: fakeSnapshot(
    subscription: fakeSubscription(
      plan: fakePlan(code: 'BUSINESS', name: 'Business', price: 199, rank: 3),
    ),
  ),
);

class _FakeOwnerService implements OwnerService {
  bool staffActive = true;
  int toggleCalls = 0;
  bool confirmed = false;

  static const _staff = OwnerStaff(
    id: 'staff-1',
    name: 'Karim (démo)',
    role: 'Coiffeur·se',
    isActive: true,
  );

  static final _salon = OwnerSalon(
    id: 'salon-1',
    name: 'Le Fauteuil d’Or (démo)',
    slug: 'fauteuil-or-casablanca',
    status: 'APPROVED',
    address: '12 rue Jean Jaurès',
    district: 'Gauthier',
    city: 'Casablanca',
    timezone: 'Africa/Casablanca',
    staff: const [_staff],
    businessCategories: const ['barber'],
    specialties: const ['Taille de barbe'],
  );

  @override
  Future<List<OwnerSalon>> mySalons() async => [_salon];

  @override
  Future<OwnerStaff> setStaffActive(String staffId, bool active) async {
    toggleCalls += 1;
    staffActive = active;
    return OwnerStaff(
      id: _staff.id,
      name: _staff.name,
      role: _staff.role,
      isActive: active,
    );
  }

  @override
  Future<List<OwnerBooking>> bookings(String salonId, {String? status}) async =>
      [
        OwnerBooking(
          id: 'booking-1',
          clientName: 'Yasmine Ait Baha (démo)',
          clientPhone: '0612345678',
          serviceName: 'Coupe enfant',
          startAt: DateTime(2026, 10, 21, 9),
          price: 60,
          status: 'PENDING',
        ),
      ];

  @override
  Future<OwnerBooking> setBookingStatus(String bookingId, String status) async {
    confirmed = status == 'CONFIRMED';
    return OwnerBooking(
      id: bookingId,
      clientName: 'Yasmine Ait Baha (démo)',
      clientPhone: '0612345678',
      serviceName: 'Coupe enfant',
      startAt: DateTime(2026, 10, 21, 9),
      price: 60,
      status: status,
    );
  }

  @override
  Future<void> updateSalon(
    String salonId, {
    String? name,
    String? cityName,
    String? address,
    String? phone,
    String? description,
    String? coverImage,
    double? latitude,
    double? longitude,
  }) async {}

  @override
  Future<List<SalonPhoto>> salonImages(String salonId) async => const [];

  @override
  Future<SalonPhoto> uploadSalonImage(
    String salonId, {
    required List<int> bytes,
    required String filename,
    String? contentType,
    bool cover = false,
    int? position,
  }) async =>
      const SalonPhoto(id: 'photo-1', url: '/uploads/test.png', position: 0);

  @override
  Future<void> deleteSalonImage(String salonId, String imageId) async {}

  @override
  Future<void> reorderSalonImage(
    String salonId,
    String imageId,
    int position,
  ) async {}

  @override
  Future<List<OwnerServiceItem>> services(String salonId) async => [
    const OwnerServiceItem(
      id: 'svc-1',
      name: 'Coupe test',
      price: 80,
      durationMinutes: 30,
      isActive: true,
    ),
  ];

  @override
  Future<OwnerServiceItem> createService(
    String salonId, {
    required String name,
    required double price,
    required int durationMinutes,
    String? description,
    bool isActive = true,
    String? departmentId,
  }) async => OwnerServiceItem(
    id: 'svc-2',
    name: name,
    price: price,
    durationMinutes: durationMinutes,
    isActive: isActive,
  );

  @override
  Future<OwnerServiceItem> updateService(
    String serviceId, {
    String? name,
    double? price,
    int? durationMinutes,
    String? description,
    bool? isActive,
    String? departmentId,
  }) async => OwnerServiceItem(
    id: serviceId,
    name: name ?? 'Coupe test',
    price: price ?? 80,
    durationMinutes: durationMinutes ?? 30,
    isActive: isActive ?? true,
  );

  @override
  Future<OwnerServiceItem> setServiceActive(
    String serviceId,
    bool isActive,
  ) async => OwnerServiceItem(
    id: serviceId,
    name: 'Coupe test',
    price: 80,
    durationMinutes: 30,
    isActive: isActive,
  );

  @override
  Future<List<OwnerHours>> openingHours(String salonId) async => [
    for (var day = 0; day < 7; day++)
      OwnerHours(
        dayOfWeek: day,
        isClosed: false,
        opensAtMinutes: 540,
        closesAtMinutes: 1140,
      ),
  ];

  @override
  Future<void> saveOpeningHours(String salonId, List<OwnerHours> hours) async {}
}

void main() {
  setUp(() async {
    final view = TestWidgetsFlutterBinding.ensureInitialized()
        .platformDispatcher
        .views
        .first;
    view.physicalSize = const Size(1290, 2796);
    view.devicePixelRatio = 3.0;
    appState = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );
    await appState.signUp(
      'Salma',
      'salma@owner.test',
      'Password1',
      role: UserRole.provider,
    );
    await appState.verifyEmail(
      email: 'salma@owner.test',
      code: LocalAuthService.verificationCode,
    );
  });

  tearDown(() {
    final view = TestWidgetsFlutterBinding.ensureInitialized()
        .platformDispatcher
        .views
        .first;
    view.resetPhysicalSize();
    view.resetDevicePixelRatio();
    appState.signOut();
  });

  testWidgets('owner page loads staff and bookings from the injected service', (
    tester,
  ) async {
    final fake = _FakeOwnerService();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: CoiffeurPage(service: fake, subscriptions: _subscriptions()),
      ),
    );
    await tester.pumpAndSettle();

    // Root pro page (post sign-up) must offer a visible way back to home.
    expect(find.text('Accueil'), findsOneWidget);
    expect(find.text('Le Fauteuil d’Or (démo)'), findsWidgets);
    expect(find.text('Barber / Barbier'), findsOneWidget);
    expect(find.text('Spécialités : Taille de barbe'), findsOneWidget);

    final list = find.byType(Scrollable).first;
    for (final label in [
      'Yasmine Ait Baha (démo)',
      'Confirmer',
      'Karim (démo)',
    ]) {
      final finder = find.text(label);
      await tester.scrollUntilVisible(finder, 300, scrollable: list);
      await tester.pumpAndSettle();
      expect(finder, findsOneWidget);
    }
  });

  testWidgets('toggling a professional calls the API and shows its name', (
    tester,
  ) async {
    final fake = _FakeOwnerService();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: CoiffeurPage(service: fake, subscriptions: _subscriptions()),
      ),
    );
    await tester.pumpAndSettle();

    final staffName = find.text('Karim (démo)');
    await tester.scrollUntilVisible(
      staffName,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    final staffRow = find
        .ancestor(of: staffName, matching: find.byType(Row))
        .first;
    final staffSwitch = find.descendant(
      of: staffRow,
      matching: find.byType(Switch),
    );
    await tester.tap(staffSwitch);
    await tester.pumpAndSettle();

    expect(fake.toggleCalls, 1);
    expect(fake.staffActive, isFalse);
    expect(find.text('Karim (démo) est maintenant inactif.'), findsOneWidget);
  });

  testWidgets('confirming a pending booking updates its status', (
    tester,
  ) async {
    final fake = _FakeOwnerService();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: CoiffeurPage(service: fake, subscriptions: _subscriptions()),
      ),
    );
    await tester.pumpAndSettle();

    final confirm = find.widgetWithText(ElevatedButton, 'Confirmer');
    await tester.scrollUntilVisible(
      confirm,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();

    expect(fake.confirmed, isTrue);
    expect(find.text('Yasmine Ait Baha (démo)'), findsOneWidget);
    expect(find.text('Confirmée'), findsOneWidget);
    expect(find.text('Confirmer'), findsNothing);
  });

  testWidgets('basic plan shows locked PRO tools and hides Business', (
    tester,
  ) async {
    final fake = _FakeOwnerService();
    final subscriptions = FakeSubscriptionsService(
      snapshot: fakeSnapshot(
        subscription: fakeSubscription(
          plan: fakePlan(code: 'BASIC', name: 'Basic', price: 49, rank: 1),
        ),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: CoiffeurPage(
          service: fake,
          subscriptions: subscriptions,
          tools: FakeOwnerToolsService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final list = find.byType(Scrollable).first;
    for (final label in ['Promotions', 'Statistiques']) {
      await tester.scrollUntilVisible(find.text(label), 250, scrollable: list);
      await tester.pumpAndSettle();
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('Offre PRO'), findsWidgets);
    // BUSINESS is no longer offered, so its tools stay hidden.
    expect(find.text('Équipe', skipOffstage: false), findsNothing);
    expect(find.text('Départements', skipOffstage: false), findsNothing);
    expect(find.text('Offre BUSINESS', skipOffstage: false), findsNothing);
  });

  testWidgets('business plan can assign a booking to an employee', (
    tester,
  ) async {
    final fake = _FakeOwnerService();
    final tools = FakeOwnerToolsService();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: CoiffeurPage(
          service: fake,
          subscriptions: _subscriptions(),
          tools: tools,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Yasmine Ait Baha (démo)'),
      300,
      scrollable: list,
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Assigner'),
      200,
      scrollable: list,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Assigner'));
    await tester.pumpAndSettle();
    expect(find.text('Assigner la réservation'), findsOneWidget);

    await tester.tap(find.text('Karim (démo)').last);
    await tester.pumpAndSettle();

    expect(tools.assignedBookingId, 'booking-1');
    expect(tools.assignedProfessionalId, 'staff-1');
    expect(find.text('Réservation assignée à Karim (démo).'), findsOneWidget);
  });
}
