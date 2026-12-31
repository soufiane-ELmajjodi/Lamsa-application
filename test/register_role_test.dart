import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/models/user.dart';
import 'package:flutter_application_1/pages/auth/login_page.dart';
import 'package:flutter_application_1/pages/auth/register_page.dart';
import 'package:flutter_application_1/state/app_state.dart';

import 'support/fakes.dart';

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

  testWidgets('registration starts with account type selection', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('fr'),
        supportedLocales: [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: RegisterPage(),
      ),
    );

    expect(
      find.text('Quel type de compte souhaitez-vous créer ?'),
      findsOneWidget,
    );
    expect(find.text('Client'), findsOneWidget);
    expect(find.text('Professionnel'), findsOneWidget);
    expect(find.text('Nom complet'), findsNothing);

    await tester.tap(find.text('Client'));
    await tester.ensureVisible(find.text('Continuer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();

    expect(find.text('Vos informations'), findsOneWidget);
    expect(find.text('Nom complet'), findsOneWidget);
    expect(find.text('Nom de l’établissement'), findsNothing);
  });

  testWidgets('professional activity selection is multi-select', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('fr'),
        supportedLocales: [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: RegisterPage(),
      ),
    );
    await tester.ensureVisible(find.text('Professionnel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Professionnel'));
    await tester.ensureVisible(find.text('Continuer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();

    expect(
      find.text('Quelle est votre activité professionnelle ?'),
      findsOneWidget,
    );
    final barber = find.text('Barber / Barbier');
    await tester.ensureVisible(barber);
    await tester.pumpAndSettle();
    await tester.tap(barber);
    await tester.pumpAndSettle();
    final massage = find.text('Massage & Bien-être');
    await tester.ensureVisible(massage);
    await tester.pumpAndSettle();
    await tester.tap(massage);
    await tester.pumpAndSettle();

    final counter = find.text('2 activités sélectionnées');
    await tester.scrollUntilVisible(
      counter,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(counter, findsOneWidget);

    final continueButton = find.text('Continuer');
    await tester.ensureVisible(continueButton);
    await tester.pumpAndSettle();
    await tester.tap(continueButton);
    await tester.pumpAndSettle();
    expect(find.text('Votre compte professionnel'), findsOneWidget);
    for (final label in [
      'Nom de l’établissement',
      'Services proposés',
      'Taille de barbe',
      'Massage relaxant',
    ]) {
      final finder = find.text(label);
      await tester.scrollUntilVisible(
        finder,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(finder, findsOneWidget);
    }
  });

  testWidgets('professional signup keeps the owner role and profile fields', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('fr'),
        supportedLocales: [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: RegisterPage(),
      ),
    );

    await tester.ensureVisible(find.text('Professionnel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Professionnel'));
    await tester.ensureVisible(find.text('Continuer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();
    final barber = find.text('Barber / Barbier');
    await tester.ensureVisible(barber);
    await tester.pumpAndSettle();
    await tester.tap(barber);
    await tester.pumpAndSettle();
    final continueButton = find.text('Continuer');
    await tester.ensureVisible(continueButton);
    await tester.pumpAndSettle();
    await tester.tap(continueButton);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nom complet'),
      'Amine Tazi',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Adresse e-mail'),
      'amine@salon.ma',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Téléphone'),
      '0612345678',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Mot de passe'),
      'secret123',
    );

    Future<void> fillField(String label, String value) async {
      final field = find.widgetWithText(TextFormField, label);
      await tester.scrollUntilVisible(
        field,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.enterText(field, value);
      await tester.pumpAndSettle();
    }

    await fillField('Nom de l’établissement', 'Salon Amine');
    await fillField('Ville', 'Casablanca');
    await fillField('Adresse professionnelle', '12 rue Anfa');

    final cta = find.text('Créer mon espace professionnel');
    await tester.scrollUntilVisible(
      cta,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(cta);
    await tester.pumpAndSettle();
    final ctaButton = find.widgetWithText(
      FilledButton,
      'Créer mon espace professionnel',
    );
    await tester.tap(ctaButton);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 400));

    // Sign-up now lands on the e-mail OTP screen; the account is not active
    // until the 6-digit code is verified.
    expect(find.text('Vérifiez votre e-mail'), findsOneWidget);
    expect(appState.user, isNull);

    await tester.enterText(
      find.byType(TextField).last,
      LocalAuthService.verificationCode,
    );
    await tester.tap(find.text('Vérifier mon e-mail'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 400));

    expect(appState.user, isNotNull);
    expect(appState.user!.role, UserRole.provider);
    expect(appState.user!.isProvider, isTrue);
    expect(appState.user!.name, 'Amine Tazi');
  });

  testWidgets('client and professional registrations have separate forms', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('fr'),
        supportedLocales: [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: RegisterPage(
          key: ValueKey('client-form'),
          initialRole: UserRole.client,
        ),
      ),
    );
    expect(find.text('Créer un compte client'), findsOneWidget);
    expect(find.text('Nom complet'), findsOneWidget);
    expect(
      find.text('Quel type de compte souhaitez-vous créer ?'),
      findsNothing,
    );
    expect(find.text('Nom de l’établissement'), findsNothing);

    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('fr'),
        supportedLocales: [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: RegisterPage(
          key: ValueKey('pro-form'),
          initialRole: UserRole.provider,
        ),
      ),
    );
    expect(find.text('Créer un compte professionnel'), findsOneWidget);
    expect(
      find.text('Quelle est votre activité professionnelle ?'),
      findsOneWidget,
    );
    expect(find.text('Nom complet'), findsNothing);
  });

  testWidgets('sign-up offers e-mail and WhatsApp identifiers', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('fr'),
        supportedLocales: [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: RegisterPage(initialRole: UserRole.client),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Inscription avec'), findsOneWidget);
    expect(
      find.widgetWithText(TextFormField, 'Adresse e-mail'),
      findsOneWidget,
    );
    expect(find.text('WhatsApp'), findsOneWidget);
    expect(find.text('Code WhatsApp'), findsOneWidget);

    await tester.ensureVisible(find.text('WhatsApp'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('WhatsApp'));
    await tester.pumpAndSettle();

    expect(
      find.widgetWithText(TextFormField, 'Numéro de téléphone'),
      findsOneWidget,
    );
    expect(find.widgetWithText(TextFormField, 'Adresse e-mail'), findsNothing);
    expect(
      find.text('Vous recevrez votre code de vérification sur WhatsApp.'),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('E-mail'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('E-mail'));
    await tester.pumpAndSettle();
    expect(
      find.widgetWithText(TextFormField, 'Adresse e-mail'),
      findsOneWidget,
    );
  });

  testWidgets('quick Google / Apple sign-up buttons are removed', (
    tester,
  ) async {
    for (final page in const <Widget>[
      LoginPage(),
      RegisterPage(),
      RegisterPage(initialRole: UserRole.client),
      RegisterPage(initialRole: UserRole.provider),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          locale: const Locale('fr'),
          supportedLocales: const [Locale('fr')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: page,
        ),
      );
      await tester.pump();
      expect(find.text('Inscription rapide'), findsNothing);
      expect(find.text('Connexion rapide'), findsNothing);
      expect(find.text('Continuer avec Google'), findsNothing);
      expect(find.text('Continuer avec Apple'), findsNothing);
      expect(find.byIcon(Icons.apple), findsNothing);
      expect(find.byKey(const ValueKey('social-google')), findsNothing);
      expect(find.byKey(const ValueKey('social-apple')), findsNothing);
    }
  });
}
