import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/models/subscription.dart';
import 'package:flutter_application_1/models/user.dart';
import 'package:flutter_application_1/pages/admin_subscriptions_page.dart';
import 'package:flutter_application_1/pages/subscription_page.dart';
import 'package:flutter_application_1/state/app_state.dart';

import 'support/fakes.dart';
import 'support/subscription_fakes.dart';

class _AdminAppState extends AppState {
  _AdminAppState()
    : super(auth: LocalAuthService(), repository: MockSalonRepository());

  @override
  User? get user => const User(
    id: 'admin_1',
    name: 'Admin Lamsa',
    email: 'admin@lamsa.ma',
    role: UserRole.admin,
  );
}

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

  testWidgets('subscription page shows the trial, dates and all plans', (
    tester,
  ) async {
    final service = FakeSubscriptionsService();
    await tester.pumpWidget(_app(SubscriptionPage(service: service)));
    await tester.pumpAndSettle();

    expect(find.text('Mon abonnement'), findsOneWidget);
    expect(find.text('Pro'), findsWidgets);
    expect(find.textContaining('5 jours restants'), findsWidgets);

    final list = find.byType(Scrollable).first;
    for (final finder in [
      find.text('Choisir Basic'),
      find.text('Votre offre actuelle'),
    ]) {
      await tester.scrollUntilVisible(finder, 300, scrollable: list);
      await tester.pumpAndSettle();
      expect(finder, findsOneWidget);
    }
    expect(find.text('Business', skipOffstage: false), findsNothing);
  });

  testWidgets('requesting a plan records a pending manual payment', (
    tester,
  ) async {
    final service = FakeSubscriptionsService();
    await tester.pumpWidget(_app(SubscriptionPage(service: service)));
    await tester.pumpAndSettle();

    final choose = find.text('Choisir Basic');
    await tester.scrollUntilVisible(
      choose,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(choose);
    await tester.pumpAndSettle();

    expect(find.text('Choisir Basic ?'), findsOneWidget);
    expect(
      find.textContaining('vérifié manuellement par l’équipe Lamsa'),
      findsOneWidget,
    );

    await tester.tap(find.text('Envoyer la demande'));
    await tester.pumpAndSettle();

    expect(service.lastRequestedPlanId, 'plan_basic');
    expect(
      find.text(
        'Demande envoyée. En attente de validation par l’administration.',
      ),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(
      find.text('Demande en attente de validation'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Demande en attente de validation'), findsOneWidget);
    expect(find.text('Demande en attente'), findsOneWidget);
  });

  testWidgets('admin console shows metrics and verifies a manual payment', (
    tester,
  ) async {
    appState = _AdminAppState();
    final pending = fakePayment(
      id: 'pay_1',
      planId: 'plan_basic',
      amount: 49,
      status: 'PENDING',
      professionalName: 'Amine Tazi',
    );
    final service = FakeSubscriptionsService(
      metrics: const AdminSubscriptionMetrics(
        mrr: 99,
        currency: 'MAD',
        activeSubscriptions: 1,
        subscribersByPlan: {'BASIC': 0, 'PRO': 1, 'BUSINESS': 0},
        totalSubscriptions: 2,
      ),
      rows: [fakeAdminRow()],
      adminPayments: [pending],
    );

    await tester.pumpWidget(_app(AdminSubscriptionsPage(service: service)));
    await tester.pumpAndSettle();

    expect(find.text('Administration Lamsa'), findsOneWidget);
    expect(find.text('99 DH'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Vérifier le paiement'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Amine Tazi'), findsOneWidget);

    await tester.tap(find.text('Vérifier le paiement'));
    await tester.pumpAndSettle();
    expect(find.text('Vérifier ce paiement ?'), findsOneWidget);
    await tester.tap(find.text('Marquer comme payé'));
    await tester.pumpAndSettle();

    expect(service.verifiedPaymentId, 'pay_1');

    await tester.tap(find.text('Paiements'));
    await tester.pumpAndSettle();
    expect(find.text('Aucun paiement enregistré.'), findsNothing);
  });

  testWidgets('admin assigns a plan to a professional without one', (
    tester,
  ) async {
    appState = _AdminAppState();
    final service = FakeSubscriptionsService(
      rows: [
        fakeAdminRow(),
        const AdminSubscriptionRow(
          userId: 'user_2',
          fullName: 'Sans Plan',
          email: 'sansplan@salon.ma',
          phone: null,
          subscription: null,
        ),
      ],
    );

    await tester.pumpWidget(_app(AdminSubscriptionsPage(service: service)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abonnements'));
    await tester.pumpAndSettle();

    final list = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.text('Sans Plan'),
      300,
      scrollable: list,
    );
    await tester.pumpAndSettle();
    expect(find.text('Aucun plan'), findsWidgets);

    final assign = find.text('Attribuer un plan');
    await tester.scrollUntilVisible(assign, 200, scrollable: list);
    await tester.pumpAndSettle();
    await tester.tap(assign);
    await tester.pumpAndSettle();

    expect(find.text('Changer l’offre de Sans Plan'), findsOneWidget);
    await tester.tap(find.text('Pro').last);
    await tester.pumpAndSettle();

    expect(service.renewedUserId, 'user_2');
    expect(service.renewedPlanId, 'plan_pro');
  });

  testWidgets('non-admin accounts see the restricted message', (tester) async {
    final service = FakeSubscriptionsService();
    await tester.pumpWidget(_app(AdminSubscriptionsPage(service: service)));
    await tester.pumpAndSettle();

    expect(
      find.text('Cet espace est réservé aux administrateurs Lamsa.'),
      findsOneWidget,
    );
  });
}
