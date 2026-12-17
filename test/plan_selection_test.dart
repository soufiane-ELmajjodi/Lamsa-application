import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/pages/auth/plan_selection_page.dart';
import 'package:flutter_application_1/state/app_state.dart';

import 'support/fakes.dart';
import 'support/subscription_fakes.dart';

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

  testWidgets('professional sees plans first and must choose one', (
    tester,
  ) async {
    final service = FakeSubscriptionsService();
    await tester.pumpWidget(_app(PlanSelectionPage(service: service)));
    await tester.pumpAndSettle();

    expect(find.text('Choisir ma formule'), findsOneWidget);
    expect(find.text('Basic'), findsOneWidget);
    expect(find.text('Pro'), findsOneWidget);
    expect(find.text('Business', skipOffstage: false), findsNothing);
    expect(find.text('Choisissez une formule'), findsOneWidget);

    await tester.tap(find.text('Basic'));
    await tester.pumpAndSettle();
    expect(find.text('Créer mon compte Basic'), findsOneWidget);

    await tester.tap(find.text('Créer mon compte Basic'));
    await tester.pumpAndSettle();

    expect(find.text('Créer un compte professionnel'), findsOneWidget);
    expect(
      find.text('Basic · 49 DH/mois · essai gratuit 7 jours'),
      findsOneWidget,
    );
  });
}
