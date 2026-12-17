import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/pages/employee_space_page.dart';
import 'package:flutter_application_1/pages/owner_business_reports_page.dart';
import 'package:flutter_application_1/pages/owner_departments_page.dart';
import 'package:flutter_application_1/pages/owner_promotions_page.dart';
import 'package:flutter_application_1/pages/owner_stats_page.dart';
import 'package:flutter_application_1/pages/owner_team_page.dart';
import 'package:flutter_application_1/services/owner_service.dart';
import 'package:flutter_application_1/services/owner_tools_service.dart';
import 'package:flutter_application_1/services/professional_self_service.dart';
import 'package:flutter_application_1/state/app_state.dart';

import 'support/fakes.dart';
import 'support/owner_tools_fakes.dart';

Widget _app(Widget home) => MaterialApp(
  locale: const Locale('fr'),
  supportedLocales: const [Locale('fr')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: home,
);

void main() {
  setUp(() {
    appState = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );
    final view = TestWidgetsFlutterBinding.ensureInitialized()
        .platformDispatcher
        .views
        .first;
    view.physicalSize = const Size(1170, 2532);
    view.devicePixelRatio = 3.0;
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

  testWidgets('promotions page lists active offers', (tester) async {
    final tools = FakeOwnerToolsService(
      promotions: [
        OwnerPromotion(
          id: 'promo-1',
          title: 'Remise de lancement',
          description: 'Sur toutes les coupes',
          kind: 'PROMOTION',
          discountType: 'PERCENT',
          value: 20,
          startsAt: DateTime(2026, 12, 1),
          endsAt: DateTime(2026, 12, 20),
          isActive: true,
          status: 'ACTIVE',
        ),
      ],
    );
    await tester.pumpWidget(
      _app(
        OwnerPromotionsPage(
          salonId: 'salon-1',
          salonName: 'Salon test',
          tools: tools,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Promotions & réductions'), findsOneWidget);
    expect(find.text('Remise de lancement'), findsOneWidget);
    expect(find.text('-20 %'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Créer une promotion'), findsOneWidget);
  });

  testWidgets('stats page shows KPIs, services and employees', (tester) async {
    final tools = FakeOwnerToolsService();
    await tester.pumpWidget(
      _app(
        OwnerStatsPage(
          salonId: 'salon-1',
          salonName: 'Salon test',
          tools: tools,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Votre performance'), findsOneWidget);
    expect(find.text('1080 DH'), findsWidgets);
    expect(find.text('12'), findsWidgets);
    expect(find.text('4'), findsWidgets);

    final list = find.byType(Scrollable).first;
    for (final label in [
      'Prestations populaires',
      'Coupe femme',
      'Performance des employés',
      'Karim',
    ]) {
      await tester.scrollUntilVisible(find.text(label), 300, scrollable: list);
      await tester.pumpAndSettle();
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('departments and team pages expose business data', (
    tester,
  ) async {
    final tools = FakeOwnerToolsService(
      departments: const [
        DepartmentInfo(
          id: 'dept-1',
          name: 'Coiffure',
          isActive: true,
          serviceCount: 3,
        ),
      ],
      employees: const [
        EmployeeInfo(
          id: 'employee-1',
          userId: 'user-1',
          displayName: 'Karim Employé',
          email: 'karim@salon.ma',
          isActive: true,
          hasLogin: true,
          accountActive: true,
          services: [EmployeeServiceInfo(id: 's1', name: 'Coupe homme')],
          schedule: [],
        ),
      ],
    );
    await tester.pumpWidget(
      _app(
        OwnerDepartmentsPage(
          salonId: 'salon-1',
          salonName: 'Salon test',
          tools: tools,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Coiffure'), findsOneWidget);
    expect(find.text('3 prestation(s)'), findsOneWidget);

    await tester.pumpWidget(
      _app(
        OwnerTeamPage(
          salonId: 'salon-1',
          salonName: 'Salon test',
          tools: tools,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Karim Employé'), findsOneWidget);
    expect(find.text('karim@salon.ma'), findsOneWidget);
    expect(find.text('Connexion active'), findsOneWidget);
    expect(find.text('Planning'), findsOneWidget);
  });

  testWidgets('business owner creates an employee account from the team page', (
    tester,
  ) async {
    final tools = FakeOwnerToolsService();
    await tester.pumpWidget(
      _app(
        OwnerTeamPage(
          salonId: 'salon-1',
          salonName: 'Salon test',
          tools: tools,
          services: const [
            OwnerServiceItem(
              id: 's1',
              name: 'Coupe homme',
              price: 80,
              durationMinutes: 30,
              isActive: true,
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Créer un compte employé'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Nom complet'),
      'Karim Alaoui',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Adresse e-mail de connexion'),
      'karim.employee@salon.ma',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Mot de passe'),
      'Employee123',
    );
    await tester.ensureVisible(find.text('Créer le compte'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Créer le compte'));
    await tester.pumpAndSettle();

    expect(tools.createdEmployeeEmail, 'karim.employee@salon.ma');
    expect(find.text('Compte employé créé.'), findsOneWidget);
  });

  testWidgets('business reports show branch and employee figures', (
    tester,
  ) async {
    final tools = FakeOwnerToolsService();
    await tester.pumpWidget(
      _app(
        OwnerBusinessReportsPage(
          salonId: 'salon-1',
          salonName: 'Salon test',
          tools: tools,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Vue consolidée'), findsOneWidget);
    expect(find.text('Salon test'), findsOneWidget);
    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Performance employés'),
      300,
      scrollable: list,
    );
    await tester.pumpAndSettle();
    expect(find.text('Karim'), findsOneWidget);
  });

  testWidgets('employee space only shows the employee data', (tester) async {
    final service = FakeProfessionalSelfService(
      bookings: [
        EmployeeBooking(
          id: 'booking-1',
          startAt: DateTime(2026, 12, 8, 10, 30),
          status: 'CONFIRMED',
          totalPrice: 120,
          serviceName: 'Coupe homme',
          salonName: 'Salon test',
          clientName: 'Yasmine Ait Baha',
          clientPhone: '0612345678',
        ),
      ],
    );
    await tester.pumpWidget(_app(EmployeeSpacePage(service: service)));
    await tester.pumpAndSettle();

    expect(find.text('Mon espace'), findsOneWidget);
    expect(find.text('Karim Employé'), findsOneWidget);
    expect(find.text('Coupe homme'), findsWidgets);
    expect(find.text('Yasmine Ait Baha'), findsOneWidget);
    expect(find.text('Confirmée'), findsOneWidget);
    expect(find.text('Planning de la semaine'), findsOneWidget);
  });
}
