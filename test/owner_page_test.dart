import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/models/user.dart';
import 'package:flutter_application_1/pages/coiffeur_page.dart';
import 'package:flutter_application_1/services/owner_service.dart';
import 'package:flutter_application_1/state/app_state.dart';

import 'support/fakes.dart';
import 'support/owner_tools_fakes.dart';

class _FakeOwnerService implements OwnerService {
  _FakeOwnerService({List<OwnerHours>? hours})
    : hoursValue =
          hours ??
          [
            for (var day = 0; day < 7; day++)
              OwnerHours(
                dayOfWeek: day,
                isClosed: false,
                opensAtMinutes: 540,
                closesAtMinutes: 1140,
              ),
          ];

  List<OwnerHours> hoursValue;
  List<OwnerHours>? savedHours;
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
    for (final hour in savedHours ?? hoursValue) hour,
  ];

  @override
  Future<void> saveOpeningHours(String salonId, List<OwnerHours> hours) async {
    savedHours = [for (final hour in hours) hour];
  }
}

Future<void> _openHoursEditor(WidgetTester tester) async {
  final list = find.byType(Scrollable).first;
  for (
    var i = 0;
    i < 12 && find.text('Horaires d’ouverture').evaluate().isEmpty;
    i++
  ) {
    await tester.drag(list, const Offset(0, -500));
    await tester.pumpAndSettle();
  }
  expect(find.text('Horaires d’ouverture'), findsOneWidget);
  await tester.ensureVisible(find.text('Horaires d’ouverture'));
  await tester.pumpAndSettle();
  final edit = find.widgetWithText(TextButton, 'Modifier').first;
  await tester.ensureVisible(edit);
  await tester.pumpAndSettle();
  await tester.tap(edit);
  await tester.pumpAndSettle();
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
        home: CoiffeurPage(service: fake),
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
        home: CoiffeurPage(service: fake),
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
        home: CoiffeurPage(service: fake),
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

  testWidgets('every professional tool is unlocked for free', (tester) async {
    final fake = _FakeOwnerService();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: CoiffeurPage(service: fake, tools: FakeOwnerToolsService()),
      ),
    );
    await tester.pumpAndSettle();

    final list = find.byType(Scrollable).first;
    for (final label in [
      'Promotions',
      'Statistiques',
      'Équipe',
      'Départements',
      'Rapports business',
      'Nouvelle branche',
    ]) {
      await tester.scrollUntilVisible(find.text(label), 250, scrollable: list);
      await tester.pumpAndSettle();
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.textContaining('Offre '), findsNothing);
    expect(find.byIcon(Icons.lock_outline_rounded), findsNothing);
    expect(find.text('Changer de plan'), findsNothing);
    expect(find.text('Mon abonnement'), findsNothing);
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
        home: CoiffeurPage(service: fake, tools: tools),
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

  testWidgets('an unsaved salon starts from sensible opening hours', (
    tester,
  ) async {
    final fake = _FakeOwnerService(hours: const []);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: CoiffeurPage(service: fake),
      ),
    );
    await tester.pumpAndSettle();

    final list = find.byType(Scrollable).first;
    for (
      var i = 0;
      i < 12 && find.text('Horaires d’ouverture').evaluate().isEmpty;
      i++
    ) {
      await tester.drag(list, const Offset(0, -500));
      await tester.pumpAndSettle();
    }
    expect(find.text('Horaires non renseignés.'), findsOneWidget);
    expect(find.text('24h/24'), findsNothing);

    await _openHoursEditor(tester);
    // Defaults offered to the owner: 09:00 – 19:00, not fixed 24h/24.
    expect(find.text('09:00'), findsWidgets);
    expect(find.text('19:00'), findsWidgets);
    expect(find.text('24:00'), findsNothing);

    await tester.ensureVisible(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    final saved = fake.savedHours;
    expect(saved, isNotNull);
    expect(saved!.length, 7);
    for (final hour in saved) {
      expect(hour.isClosed, isFalse);
      expect(hour.opensAtMinutes, 9 * 60);
      expect(hour.closesAtMinutes, 19 * 60);
    }
    expect(find.text('Horaires enregistrés.'), findsOneWidget);
  });

  testWidgets('a 24:00 closing time opens a valid picker and is kept', (
    tester,
  ) async {
    final fake = _FakeOwnerService(
      hours: [
        for (var day = 0; day < 7; day++)
          OwnerHours(
            dayOfWeek: day,
            isClosed: day == 6,
            opensAtMinutes: 0,
            closesAtMinutes: 24 * 60,
          ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: CoiffeurPage(service: fake),
      ),
    );
    await tester.pumpAndSettle();

    final list = find.byType(Scrollable).first;
    for (
      var i = 0;
      i < 12 && find.text('Horaires d’ouverture').evaluate().isEmpty;
      i++
    ) {
      await tester.drag(list, const Offset(0, -500));
      await tester.pumpAndSettle();
    }
    // Full days read "24h/24" like the client-facing salon page.
    expect(find.text('24h/24'), findsNWidgets(6));
    expect(find.text('00:00 – 24:00'), findsNothing);

    await _openHoursEditor(tester);
    final closingButton = find.widgetWithText(TextButton, '24:00').first;
    await tester.ensureVisible(closingButton);
    await tester.pumpAndSettle();
    await tester.tap(closingButton);
    await tester.pumpAndSettle();

    final dialog = find.byType(TimePickerDialog);
    expect(dialog, findsOneWidget);
    final dialogTexts = find
        .descendant(of: dialog, matching: find.byType(Text))
        .evaluate()
        .map((element) => (element.widget as Text).data)
        .toList();
    // The picker never starts on the invalid hour 24.
    expect(dialogTexts, isNot(contains('24')));
    expect(dialogTexts.where((text) => text == '00').length, greaterThanOrEqualTo(2));

    // Confirming 00:00 for a closing time keeps the end-of-day 24:00 value.
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.byType(TimePickerDialog), findsNothing);
    expect(find.widgetWithText(TextButton, '24:00'), findsWidgets);

    await tester.ensureVisible(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    final saved = fake.savedHours;
    expect(saved, isNotNull);
    expect(saved![0].opensAtMinutes, 0);
    expect(saved[0].closesAtMinutes, 24 * 60);
    expect(saved[6].isClosed, isTrue);
  });
}
