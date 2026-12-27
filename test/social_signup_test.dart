import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/l10n/app_translations.dart';
import 'package:flutter_application_1/models/user.dart';
import 'package:flutter_application_1/pages/auth/register_page.dart';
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
  const _Launcher();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const RegisterPage(initialRole: UserRole.client),
            ),
          ),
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
    expect(translate('Continuer avec Google', 'en'), 'Continue with Google');
    expect(translate('Continuer avec Apple', 'ar'), 'تابع مع Apple');
    expect(translate('ou', 'en'), 'or');
    expect(
      translate('La connexion Google n’est pas encore configurée.', 'en'),
      'Google sign-in is not configured yet.',
    );
  });

  testWidgets('client registration shows Google and Apple buttons', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const RegisterPage(initialRole: UserRole.client)),
    );
    await tester.pump();

    expect(find.text('Inscription rapide'), findsOneWidget);
    expect(find.byKey(const ValueKey('social-google')), findsOneWidget);
    expect(find.text('Continuer avec Google'), findsOneWidget);
    expect(_googleLogo(), findsOneWidget);
    expect(find.byKey(const ValueKey('social-apple')), findsOneWidget);
    expect(find.text('Continuer avec Apple'), findsOneWidget);
    expect(find.byIcon(Icons.apple), findsOneWidget);
    expect(find.text('ou'), findsOneWidget);
    // The existing e-mail / phone form stays available below.
    expect(find.text('Inscription avec'), findsOneWidget);
  });

  testWidgets('Google creates a verified client account and leaves sign-up', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const _Launcher()));
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();
    expect(find.byType(RegisterPage), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('social-google')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();

    expect(social.calls, [SocialProvider.google]);
    expect(appState.user?.email, 'social.google@lamsa.test');
    expect(appState.user?.role, UserRole.client);
    expect(appState.user?.emailVerified, isTrue);
    expect(find.byType(RegisterPage), findsNothing);
  });

  testWidgets('Apple creates a verified client account with the given name', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const _Launcher()));
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('social-apple')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();

    expect(social.calls, [SocialProvider.apple]);
    expect(appState.user?.email, 'social.apple@lamsa.test');
    expect(appState.user?.name, 'Salma Apple');
    expect(appState.user?.role, UserRole.client);
    expect(find.byType(RegisterPage), findsNothing);
  });

  testWidgets('a cancelled provider sheet shows its message', (tester) async {
    social.error = const SocialAuthException('Connexion Apple annulée.');
    await tester.pumpWidget(
      _host(const RegisterPage(initialRole: UserRole.client)),
    );
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('social-apple')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Connexion Apple annulée.'), findsOneWidget);
    expect(appState.user, isNull);
    expect(find.byType(RegisterPage), findsOneWidget);
  });

  testWidgets('unconfigured Google explains it is not set up yet', (
    tester,
  ) async {
    appState = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );
    await tester.pumpWidget(
      _host(const RegisterPage(initialRole: UserRole.client)),
    );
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
      _host(const RegisterPage(initialRole: UserRole.client)),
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

  testWidgets('professional registration keeps its form-only flow', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const RegisterPage(initialRole: UserRole.provider)),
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
    expect(find.byKey(const ValueKey('social-google')), findsNothing);
    expect(find.byKey(const ValueKey('social-apple')), findsNothing);
  });
}
