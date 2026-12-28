import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/l10n/app_translations.dart';
import 'package:flutter_application_1/models/professional_registration.dart';
import 'package:flutter_application_1/models/user.dart';
import 'package:flutter_application_1/pages/auth/login_page.dart';
import 'package:flutter_application_1/pages/auth/register_page.dart';
import 'package:flutter_application_1/services/auth_service.dart';
import 'package:flutter_application_1/services/social_auth_service.dart';
import 'package:flutter_application_1/state/app_state.dart';

import 'support/fakes.dart';

Widget _host(Widget home) {
  return MaterialApp(
    locale: const Locale('fr'),
    supportedLocales: const [Locale('fr')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: home,
  );
}

class _Launcher extends StatelessWidget {
  const _Launcher({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () =>
              Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: (_) => child)),
          child: const Text('Ouvrir'),
        ),
      ),
    );
  }
}

Finder _googleLogo() => find.byWidgetPredicate(
  (widget) =>
      widget is Image &&
      widget.image is AssetImage &&
      (widget.image as AssetImage).assetName ==
          'assets/images/google_g_logo.png',
);

Finder _field(String label) => find.widgetWithText(TextFormField, label);

Future<void> _settleSocial(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
  await tester.pumpAndSettle();
}

Future<void> _fillVisible(
  WidgetTester tester,
  Finder finder,
  String text,
) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.enterText(finder, text);
  await tester.pumpAndSettle();
}

void main() {
  late FakeSocialAuthService social;

  setUp(() {
    social = FakeSocialAuthService();
    appState = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
      socialAuth: social,
    );
    final view = TestWidgetsFlutterBinding.ensureInitialized()
        .platformDispatcher
        .views
        .first;
    view.physicalSize = const Size(1170, 2532);
    view.devicePixelRatio = 3.0;
  });

  tearDown(() async {
    final view = TestWidgetsFlutterBinding.ensureInitialized()
        .platformDispatcher
        .views
        .first;
    view.resetPhysicalSize();
    view.resetDevicePixelRatio();
    await appState.signOut();
  });

  test('Google / Apple sign-up assets and translations are bundled', () {
    final logo = File('assets/images/google_g_logo.png');
    expect(logo.existsSync(), isTrue);
    expect(logo.lengthSync(), greaterThan(500));
    expect(translate('Inscription rapide', 'en'), 'Quick sign-up');
    expect(translate('Connexion rapide', 'en'), 'Quick sign-in');
    expect(translate('Continuer avec Google', 'en'), 'Continue with Google');
    expect(translate('Continuer avec Apple', 'ar'), 'تابع مع Apple');
    expect(translate('ou', 'en'), 'or');
    expect(
      translate('Compte vérifié avec Google', 'en'),
      'Account verified with Google',
    );
    expect(
      translate('Numéro de téléphone (facultatif)', 'en'),
      'Phone number (optional)',
    );
    expect(
      translate('La connexion Google n’est pas encore configurée.', 'en'),
      'Google sign-in is not configured yet.',
    );
  });

  testWidgets('login page shows Google and Apple buttons plus classic form', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const LoginPage()));
    await tester.pump();

    expect(find.text('Connexion rapide'), findsOneWidget);
    expect(find.byKey(const ValueKey('social-google')), findsOneWidget);
    expect(find.text('Continuer avec Google'), findsOneWidget);
    expect(_googleLogo(), findsOneWidget);
    expect(find.byKey(const ValueKey('social-apple')), findsOneWidget);
    expect(find.text('Continuer avec Apple'), findsOneWidget);
    expect(find.byIcon(Icons.apple), findsOneWidget);
    expect(find.text('ou'), findsOneWidget);
    // Classic e-mail / password form is untouched below.
    expect(_field('E-mail ou téléphone'), findsOneWidget);
    expect(_field('Mot de passe'), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);
    expect(find.text('Créer un compte'), findsOneWidget);
  });

  testWidgets('register page shows Google and Apple buttons for every flow', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const RegisterPage()));
    await tester.pump();
    expect(find.text('Inscription rapide'), findsOneWidget);
    expect(find.byKey(const ValueKey('social-google')), findsOneWidget);
    expect(find.byKey(const ValueKey('social-apple')), findsOneWidget);
    expect(find.text('Quel type de compte souhaitez-vous créer ?'), findsOne);

    await tester.pumpWidget(
      _host(RegisterPage(key: UniqueKey(), initialRole: UserRole.client)),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('social-google')), findsOneWidget);
    expect(find.byKey(const ValueKey('social-apple')), findsOneWidget);
    expect(find.text('Inscription avec'), findsOneWidget);

    await tester.pumpWidget(
      _host(RegisterPage(key: UniqueKey(), initialRole: UserRole.provider)),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('social-google')), findsOneWidget);
    expect(find.byKey(const ValueKey('social-apple')), findsOneWidget);
    expect(
      find.text('Quelle est votre activité professionnelle ?'),
      findsOneWidget,
    );
  });

  testWidgets('login with an existing verified account signs in directly', (
    tester,
  ) async {
    final auth = LocalAuthService();
    appState = AppState(
      auth: auth,
      repository: MockSalonRepository(),
      socialAuth: social,
    );
    await tester.runAsync(() async {
      await auth.signUp(
        name: 'Salma',
        email: 'social.google@lamsa.test',
        password: 'Password1',
      );
      await auth.verifyEmail(
        email: 'social.google@lamsa.test',
        code: LocalAuthService.verificationCode,
      );
    });

    await tester.pumpWidget(_host(const _Launcher(child: LoginPage())));
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('social-google')));
    await _settleSocial(tester);

    expect(social.calls, [SocialProvider.google]);
    expect(appState.user?.email, 'social.google@lamsa.test');
    expect(appState.user?.role, UserRole.client);
    expect(find.byType(LoginPage), findsNothing);
  });

  testWidgets(
    'login with a new identity asks only role and phone, then creates client',
    (tester) async {
      await tester.pumpWidget(_host(const _Launcher(child: LoginPage())));
      await tester.tap(find.text('Ouvrir'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('social-google')));
      await _settleSocial(tester);

      expect(find.byType(RegisterPage), findsOneWidget);
      expect(find.text('Compte vérifié avec Google'), findsOneWidget);
      expect(find.text('social.google@lamsa.test'), findsOneWidget);
      expect(find.text('Compte Google'), findsOneWidget);
      expect(
        find.text('Quel type de compte souhaitez-vous créer ?'),
        findsOneWidget,
      );
      // Provider-verified fields and the classic form are not asked again.
      expect(find.byKey(const ValueKey('social-google')), findsNothing);
      expect(find.byKey(const ValueKey('social-apple')), findsNothing);
      expect(find.text('Inscription avec'), findsNothing);
      expect(_field('Mot de passe'), findsNothing);
      expect(_field('Nom complet'), findsNothing);

      await tester.tap(find.text('Client'));
      await tester.pump();
      final continueButton = find.text('Continuer');
      await tester.ensureVisible(continueButton);
      await tester.pumpAndSettle();
      await tester.tap(continueButton);
      await tester.pumpAndSettle();

      expect(find.text('Vos informations'), findsOneWidget);
      expect(find.text('Compte vérifié avec Google'), findsOneWidget);
      expect(_field('Numéro de téléphone (facultatif)'), findsOneWidget);
      expect(_field('Mot de passe'), findsNothing);
      expect(_field('Nom complet'), findsNothing);
      expect(_field('Adresse e-mail'), findsNothing);
      expect(find.text('Inscription avec'), findsNothing);

      await _fillVisible(
        tester,
        _field('Numéro de téléphone (facultatif)'),
        '0612345678',
      );
      final submit = find.widgetWithText(FilledButton, 'Créer mon compte');
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await _settleSocial(tester);

      expect(appState.user?.email, 'social.google@lamsa.test');
      expect(appState.user?.name, 'Compte Google');
      expect(appState.user?.role, UserRole.client);
      expect(appState.user?.emailVerified, isTrue);
      expect(appState.user?.phone, '0612345678');
      expect(find.byType(RegisterPage), findsNothing);
    },
  );

  testWidgets('register with Apple asks only the missing phone for clients', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const _Launcher(child: RegisterPage(initialRole: UserRole.client))),
    );
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('social-apple')));
    await _settleSocial(tester);

    expect(social.calls, [SocialProvider.apple]);
    expect(find.text('Compte vérifié avec Apple'), findsOneWidget);
    expect(find.text('social.apple@lamsa.test'), findsOneWidget);
    expect(find.text('Salma Apple'), findsOneWidget);
    expect(find.text('Inscription avec'), findsNothing);
    expect(_field('Mot de passe'), findsNothing);
    expect(_field('Numéro de téléphone (facultatif)'), findsOneWidget);

    final submit = find.widgetWithText(FilledButton, 'Créer mon compte');
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await _settleSocial(tester);

    expect(appState.user?.email, 'social.apple@lamsa.test');
    expect(appState.user?.name, 'Salma Apple');
    expect(appState.user?.role, UserRole.client);
    expect(appState.user?.phone, isNull);
    expect(find.byType(RegisterPage), findsNothing);
  });

  testWidgets(
    'register as professional with Google keeps the business steps only',
    (tester) async {
      await tester.pumpWidget(
        _host(
          const _Launcher(child: RegisterPage(initialRole: UserRole.provider)),
        ),
      );
      await tester.tap(find.text('Ouvrir'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('social-google')));
      await _settleSocial(tester);

      expect(find.text('Compte vérifié avec Google'), findsOneWidget);
      expect(find.byKey(const ValueKey('social-google')), findsNothing);
      expect(
        find.text('Quelle est votre activité professionnelle ?'),
        findsOneWidget,
      );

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

      expect(find.text('Votre compte professionnel'), findsOneWidget);
      expect(find.text('Compte vérifié avec Google'), findsOneWidget);
      expect(_field('Téléphone'), findsOneWidget);
      expect(_field('Mot de passe'), findsNothing);
      expect(_field('Adresse e-mail'), findsNothing);
      expect(_field('Nom complet'), findsNothing);
      expect(find.text('Inscription avec'), findsNothing);
      expect(_field('Nom de l’établissement'), findsOneWidget);
    },
  );

  testWidgets('completing a professional social sign-up keeps the owner role', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final pending = await appState.signInWithGoogle();
      expect(pending, isA<SocialRegistrationRequired>());
      final user = await appState.completeSocialRegistration(
        pending: pending as SocialRegistrationRequired,
        role: UserRole.provider,
        phone: '0612345678',
        professionalRegistration: const ProfessionalRegistration(
          businessName: 'Salon Google',
          city: 'Casablanca',
          address: '12 rue Anfa',
          categories: ['barber'],
          specialties: ['Coupes & dégradés'],
        ),
      );
      expect(user.role, UserRole.provider);
      expect(user.email, 'social.google@lamsa.test');
      expect(user.emailVerified, isTrue);
    });
    expect(appState.user?.role, UserRole.provider);
    expect(appState.user?.phone, '0612345678');
  });

  testWidgets('an unverified existing e-mail is never linked automatically', (
    tester,
  ) async {
    final auth = LocalAuthService();
    appState = AppState(
      auth: auth,
      repository: MockSalonRepository(),
      socialAuth: social,
    );
    await tester.runAsync(() async {
      await auth.signUp(
        name: 'Salma',
        email: 'social.google@lamsa.test',
        password: 'Password1',
      );
    });

    await tester.pumpWidget(
      _host(RegisterPage(key: UniqueKey(), initialRole: UserRole.client)),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('social-google')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      find.text(
        'Un compte non vérifié existe déjà avec cet e-mail. '
        'Connectez-vous ou terminez sa vérification.',
      ),
      findsOneWidget,
    );
    expect(appState.user, isNull);
    expect(find.text('Compte vérifié avec Google'), findsNothing);
  });

  testWidgets('a cancelled provider sheet shows its message', (tester) async {
    social.error = const SocialAuthException('Connexion Apple annulée.');
    await tester.pumpWidget(_host(const LoginPage()));
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('social-apple')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Connexion Apple annulée.'), findsOneWidget);
    expect(appState.user, isNull);
    expect(find.byType(LoginPage), findsOneWidget);
  });

  testWidgets('unconfigured Google explains it is not set up yet', (
    tester,
  ) async {
    appState = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );
    await tester.pumpWidget(_host(const LoginPage()));
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('social-google')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      find.text('La connexion Google n’est pas encore configurée.'),
      findsOneWidget,
    );
    expect(appState.user, isNull);
  });

  testWidgets('unconfigured Apple explains it is not set up yet', (
    tester,
  ) async {
    appState = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );
    await tester.pumpWidget(
      _host(RegisterPage(key: UniqueKey(), initialRole: UserRole.client)),
    );
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('social-apple')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      find.text('La connexion Apple n’est pas encore configurée.'),
      findsOneWidget,
    );
    expect(appState.user, isNull);
  });

  testWidgets('classic professional registration still works unchanged', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(RegisterPage(key: UniqueKey(), initialRole: UserRole.provider)),
    );
    await tester.pump();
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

    expect(find.text('Votre compte professionnel'), findsOneWidget);
    expect(_field('Nom complet'), findsOneWidget);
    expect(_field('Adresse e-mail'), findsOneWidget);
    expect(_field('Mot de passe'), findsOneWidget);
    expect(find.text('Inscription avec'), findsOneWidget);
  });
}
