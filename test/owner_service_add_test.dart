import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/models/user.dart';
import 'package:flutter_application_1/pages/coiffeur_page.dart';
import 'package:flutter_application_1/services/owner_service.dart';
import 'package:flutter_application_1/widgets/liquid_glass.dart';
import 'package:flutter_application_1/state/app_state.dart';

import 'support/fakes.dart';

class _AddServiceOwnerService implements OwnerService {
  final List<OwnerServiceItem> items = [
    const OwnerServiceItem(
      id: 'svc-1',
      name: 'Coupe test',
      price: 80,
      durationMinutes: 30,
      isActive: true,
    ),
  ];
  ({String name, double price, int duration})? created;

  static final _salon = OwnerSalon(
    id: 'salon-1',
    name: 'Le Fauteuil d’Or (démo)',
    slug: 'fauteuil-or-casablanca',
    status: 'APPROVED',
    address: '12 rue Jean Jaurès',
    district: 'Gauthier',
    city: 'Casablanca',
    timezone: 'Africa/Casablanca',
    staff: const [],
    businessCategories: const ['barber'],
    specialties: const ['Taille de barbe'],
  );

  @override
  Future<List<OwnerSalon>> mySalons() async => [_salon];

  @override
  Future<OwnerStaff> setStaffActive(String staffId, bool active) =>
      throw UnimplementedError();

  @override
  Future<List<OwnerBooking>> bookings(String salonId, {String? status}) async =>
      const [];

  @override
  Future<OwnerBooking> setBookingStatus(String bookingId, String status) =>
      throw UnimplementedError();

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
  }) => throw UnimplementedError();

  @override
  Future<void> deleteSalonImage(String salonId, String imageId) async {}

  @override
  Future<void> reorderSalonImage(
    String salonId,
    String imageId,
    int position,
  ) async {}

  @override
  Future<List<OwnerServiceItem>> services(String salonId) async => [...items];

  @override
  Future<OwnerServiceItem> createService(
    String salonId, {
    required String name,
    required double price,
    required int durationMinutes,
    String? description,
    bool isActive = true,
    String? departmentId,
  }) async {
    created = (name: name, price: price, duration: durationMinutes);
    final item = OwnerServiceItem(
      id: 'svc-new',
      name: name,
      price: price,
      durationMinutes: durationMinutes,
      isActive: isActive,
      description: description,
      departmentId: departmentId,
    );
    items.add(item);
    return item;
  }

  @override
  Future<OwnerServiceItem> updateService(
    String serviceId, {
    String? name,
    double? price,
    int? durationMinutes,
    String? description,
    bool? isActive,
    String? departmentId,
  }) => throw UnimplementedError();

  @override
  Future<OwnerServiceItem> setServiceActive(
    String serviceId,
    bool isActive,
  ) => throw UnimplementedError();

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

Future<void> _pumpOwnerPage(
  WidgetTester tester,
  _AddServiceOwnerService service, {
  Locale locale = const Locale('fr'),
}) async {
  final view = TestWidgetsFlutterBinding.ensureInitialized()
      .platformDispatcher
      .views
      .first;
  view.physicalSize = const Size(1290, 2796);
  view.devicePixelRatio = 3.0;
  addTearDown(() {
    view.resetPhysicalSize();
    view.resetDevicePixelRatio();
  });
  appState = AppState(
    auth: LocalAuthService(),
    repository: MockSalonRepository(),
  );
  await tester.runAsync(() async {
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

  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      supportedLocales: [locale],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: CoiffeurPage(service: service),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _field(String label) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == label,
);

void main() {
  testWidgets('owner can add a new service from the professional space', (
    tester,
  ) async {
    final service = _AddServiceOwnerService();
    await _pumpOwnerPage(tester, service);

    final servicesCard = find
        .ancestor(
          of: find.text('Prestations'),
          matching: find.byType(LiquidGlass),
        )
        .first;
    final addButton = find.descendant(
      of: servicesCard,
      matching: find.text('Ajouter'),
    );
    await tester.scrollUntilVisible(
      find.text('Prestations'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(addButton);
    await tester.pumpAndSettle();

    expect(find.text('Nouvelle prestation'), findsOneWidget);
    await tester.enterText(_field('Nom de la prestation'), 'Li bghiti');
    await tester.enterText(_field('Prix (DH)'), '20');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(service.created, (name: 'Li bghiti', price: 20.0, duration: 30));
    expect(find.text('Li bghiti'), findsOneWidget);
    expect(find.text('Prestation enregistrée.'), findsOneWidget);
  });

  testWidgets('adding a service works in Darija RTL', (tester) async {
    final service = _AddServiceOwnerService();
    await _pumpOwnerPage(tester, service, locale: const Locale('ar'));

    final servicesCard = find
        .ancestor(
          of: find.text('الخدمات'),
          matching: find.byType(LiquidGlass),
        )
        .first;
    final addButton = find.descendant(
      of: servicesCard,
      matching: find.text('زيد'),
    );
    await tester.scrollUntilVisible(
      find.text('الخدمات'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(addButton);
    await tester.pumpAndSettle();

    expect(find.text('خدمة جديدة'), findsOneWidget);
    await tester.enterText(_field('اسم الخدمة'), 'Li bghiti');
    await tester.enterText(_field('الثمن (درهم)'), '20');
    await tester.tap(find.text('سجل'));
    await tester.pumpAndSettle();

    expect(service.created, (name: 'Li bghiti', price: 20.0, duration: 30));
    expect(find.text('Li bghiti'), findsOneWidget);
    expect(find.text('الخدمة تسجلت.'), findsOneWidget);
  });
}
