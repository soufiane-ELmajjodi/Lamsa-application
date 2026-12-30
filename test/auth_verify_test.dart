import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/models/user.dart';
import 'package:flutter_application_1/pages/auth/verify_email_page.dart';
import 'package:flutter_application_1/services/auth_service.dart';
import 'package:flutter_application_1/state/app_state.dart';

import 'support/fakes.dart';

Widget _host(Widget child) => MaterialApp(
  locale: const Locale('fr'),
  supportedLocales: const [Locale('fr')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: child,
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

  tearDown(() async {
    final view = TestWidgetsFlutterBinding.ensureInitialized()
        .platformDispatcher
        .views
        .first;
    view.resetPhysicalSize();
    view.resetDevicePixelRatio();
    await appState.signOut();
  });

  test('identifiers are masked and countdowns formatted', () {
    expect(maskEmail('salma@example.ma'), 's•••a@e•••.ma');
    expect(maskEmail('ab@lamsa.test'), 'a•••@l•••.test');
    expect(maskEmail('not-an-email'), '•••');
    expect(maskPhone('+212612345678'), '+212 ••• ••• 78');
    expect(maskPhone('0612345678'), '06 ••• ••• 78');
    expect(formatOtpCountdown(300), '05:00');
    expect(formatOtpCountdown(59), '00:59');
    expect(formatOtpCountdown(0), '00:00');
    expect(formatOtpCountdown(-3), '00:00');
  });

  testWidgets('the e-mail OTP screen masks the address, counts down and '
      'activates the account', (tester) async {
    await tester.runAsync(() async {
      await appState.signUp('OTP Test', 'otp@lamsa.test', 'Password1');
    });
    expect(appState.user, isNull);

    await tester.pumpWidget(
      _host(
        const VerifyEmailPage(
          email: 'otp@lamsa.test',
          initialResendSeconds: 0,
          expiresInMinutes: 5,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Vérifiez votre e-mail'), findsOneWidget);
    expect(find.textContaining('o•••p@l•••.test'), findsOneWidget);
    expect(find.textContaining('otp@lamsa.test'), findsNothing);
    expect(find.textContaining('Code valide encore 05:00'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Code valide encore 04:59'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField),
      LocalAuthService.verificationCode,
    );
    await tester.ensureVisible(find.text('Vérifier mon e-mail'));
    await tester.pump();
    await tester.tap(find.text('Vérifier mon e-mail'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 400));

    expect(appState.user?.email, 'otp@lamsa.test');
    expect(appState.user?.emailVerified, isTrue);
  });

  testWidgets('the WhatsApp OTP screen masks the number and activates the '
      'phone account', (tester) async {
    await tester.runAsync(() async {
      await appState.signUp(
        'Yassine',
        '',
        'Password1',
        channel: VerificationChannel.phone,
        phone: '0612345678',
      );
    });
    expect(appState.user, isNull);

    await tester.pumpWidget(
      _host(
        const VerifyEmailPage(
          identifier: '+212612345678',
          channel: VerificationChannel.phone,
          initialResendSeconds: 0,
          expiresInMinutes: 5,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Vérifiez votre WhatsApp'), findsOneWidget);
    expect(find.textContaining('+212 ••• ••• 78'), findsOneWidget);
    expect(find.textContaining('612345678'), findsNothing);
    expect(find.textContaining('Code valide encore 05:00'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField),
      LocalAuthService.verificationCode,
    );
    await tester.ensureVisible(find.text('Vérifier mon numéro'));
    await tester.pump();
    await tester.tap(find.text('Vérifier mon numéro'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 400));

    expect(appState.user?.phone, '0612345678');
    expect(appState.user?.role, UserRole.client);
  });

  testWidgets('the code expires after 5 minutes and resending restarts the '
      'countdown', (tester) async {
    await tester.runAsync(() async {
      await appState.signUp('OTP Test', 'otp@lamsa.test', 'Password1');
    });

    await tester.pumpWidget(
      _host(
        const VerifyEmailPage(
          email: 'otp@lamsa.test',
          initialResendSeconds: 0,
          expiresInMinutes: 5,
        ),
      ),
    );
    await tester.pump();

    await tester.pump(const Duration(seconds: 65));
    expect(find.textContaining('Code valide encore 03:55'), findsOneWidget);

    await tester.pump(const Duration(seconds: 240));
    expect(find.text('Code expiré. Renvoyez un code.'), findsOneWidget);

    await tester.ensureVisible(find.text('Renvoyer le code'));
    await tester.pump();
    await tester.tap(find.text('Renvoyer le code'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('Un nouveau code vous a été envoyé.'), findsOneWidget);
    expect(find.textContaining('Code valide encore 05:00'), findsOneWidget);
  });
}
