import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/pages/auth/verify_email_page.dart';
import 'package:flutter_application_1/state/app_state.dart';

import 'support/fakes.dart';

void main() {
  testWidgets('the OTP screen activates the account', (tester) async {
    appState = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );
    await tester.runAsync(() async {
      await appState.signUp('OTP Test', 'otp@lamsa.test', 'Password1');
    });
    expect(appState.user, isNull);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const VerifyEmailPage(
          email: 'otp@lamsa.test',
          initialResendSeconds: 0,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Vérifiez votre e-mail'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField),
      LocalAuthService.verificationCode,
    );
    await tester.tap(find.text('Vérifier mon e-mail'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 400));

    expect(appState.user?.email, 'otp@lamsa.test');
    expect(appState.user?.emailVerified, isTrue);
  });
}
