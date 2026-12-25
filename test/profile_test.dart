import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/models/user.dart';
import 'package:flutter_application_1/pages/edit_profile_page.dart';
import 'package:flutter_application_1/pages/profile_page.dart';
import 'package:flutter_application_1/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

void main() {
  test('user json keeps the phone and maps the role', () {
    final user = User.fromJson({
      'id': 'u1',
      'fullName': 'Salma Bennani',
      'email': 'salma@lamsa.test',
      'phone': '+212612345678',
      'avatarUrl': '/uploads/avatars/u1/photo.png',
      'role': 'CLIENT',
    });

    expect(user.name, 'Salma Bennani');
    expect(user.phone, '+212612345678');
    expect(user.avatarUrl, '/uploads/avatars/u1/photo.png');
    expect(user.role, UserRole.client);
  });

  test('updateProfile refreshes the signed-in user', () async {
    final state = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );
    await state.signUp('Ancien Nom', 'profil@lamsa.test', 'Password1');
    await state.verifyEmail(
      email: 'profil@lamsa.test',
      code: LocalAuthService.verificationCode,
    );

    await state.updateProfile(name: 'Nouveau Nom', phone: '0612345678');

    expect(state.user?.name, 'Nouveau Nom');
    expect(state.user?.phone, '0612345678');
  });

  test('uploadAvatar and removeAvatar refresh the session user', () async {
    final state = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );
    await state.signUp('Photo Test', 'photo@lamsa.test', 'Password1');
    await state.verifyEmail(
      email: 'photo@lamsa.test',
      code: LocalAuthService.verificationCode,
    );
    expect(state.user?.avatarUrl, isNull);

    await state.uploadAvatar(bytes: const [1, 2, 3], filename: 'avatar.png');
    expect(state.user?.avatarUrl, isNotNull);

    await state.removeAvatar();
    expect(state.user?.avatarUrl, isNull);
  });

  testWidgets('professional profile hides the subscription entry', (
    tester,
  ) async {
    appState = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );
    await tester.runAsync(() async {
      await appState.signUp(
        'Pro Salma',
        'pro@lamsa.test',
        'Password1',
        role: UserRole.provider,
      );
      await appState.verifyEmail(
        email: 'pro@lamsa.test',
        code: LocalAuthService.verificationCode,
      );
    });

    await tester.pumpWidget(const LamsaApp(home: ProfilePage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Espace professionnel'),
      200,
      scrollable: list,
    );
    await tester.pump();
    expect(find.text('Espace professionnel'), findsOneWidget);
    expect(find.text('Mon abonnement'), findsNothing);
  });

  testWidgets('edit profile page exposes the profile photo controls', (
    tester,
  ) async {
    appState = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );
    // LocalAuthService has a real 600 ms delay; testWidgets uses fake async,
    // so run the sign-up against the real clock before pumping the page.
    await tester.runAsync(() async {
      await appState.signUp('Photo Test', 'page@lamsa.test', 'Password1');
      await appState.verifyEmail(
        email: 'page@lamsa.test',
        code: LocalAuthService.verificationCode,
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const EditProfilePage(),
      ),
    );
    // pumpAndSettle can wait forever on text-field cursor timers; one frame
    // is enough to check the controls are present.
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Changer la photo'), findsOneWidget);
    expect(find.text('Nom complet'), findsOneWidget);
  });
}
