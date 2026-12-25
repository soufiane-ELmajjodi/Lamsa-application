import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/l10n/app_translations.dart';
import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/models/salon.dart';
import 'package:flutter_application_1/pages/booking/booking_flow.dart';
import 'package:flutter_application_1/pages/booking/booking_service_page.dart';
import 'package:flutter_application_1/pages/salon_detail_page.dart';
import 'package:flutter_application_1/state/app_state.dart';

import 'support/fakes.dart';

const _noServices = Salon(
  id: 'no-services-test',
  name: 'Bareber Wafa',
  city: 'Casablanca',
  district: 'Berchid',
  coverUrl: '',
  rating: 0,
  reviewCount: 0,
  categoryIds: ['coupe'],
  services: [],
  professionals: [],
  tags: [],
);

Future<void> _signInClient(WidgetTester tester) async {
  appState = AppState(
    auth: LocalAuthService(),
    repository: MockSalonRepository(),
  );
  await tester.runAsync(() async {
    await appState.signUp('Test Client', 'client@lamsa.test', 'Password1');
    await appState.verifyEmail(
      email: 'client@lamsa.test',
      code: LocalAuthService.verificationCode,
    );
  });
}

void main() {
  test('profile and prestation labels are translated in Darija', () {
    expect(translate('Mes favoris', 'ar'), 'المفضلة ديالي');
    expect(
      translate('Réservations, messages et avis', 'ar'),
      isNot('Réservations, messages et avis'),
    );
    expect(translate('3 rendez-vous', 'ar'), '3 مواعيد');
    expect(translate('Bientôt', 'ar'), 'قريباً');
    expect(
      translate('Prestations bientôt disponibles', 'ar'),
      'الخدمات قريباً',
    );
  });

  testWidgets('salon detail without services shows a clean empty state', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _signInClient(tester);

    await tester.pumpWidget(
      const LamsaApp(home: SalonDetailPage(salon: _noServices)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    expect(tester.takeException(), isNull);
    expect(find.text('Aucune prestation'), findsOneWidget);
    expect(
      find.text('Ce salon n’a pas encore publié ses prestations.'),
      findsOneWidget,
    );
    expect(find.text('Prestations bientôt disponibles'), findsOneWidget);
    expect(find.text('Réserver maintenant'), findsNothing);
  });

  testWidgets('booking a salon without services stays on the page', (
    tester,
  ) async {
    await _signInClient(tester);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => startBookingFlow(context, _noServices),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.takeException(), isNull);
    expect(find.byType(BookingServicePage), findsNothing);
    expect(
      find.text('Ce salon n’a pas encore publié ses prestations.'),
      findsOneWidget,
    );
  });
}
