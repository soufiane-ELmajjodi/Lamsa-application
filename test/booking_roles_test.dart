import 'package:flutter_application_1/models/user.dart';
import 'package:flutter_application_1/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

void main() {
  test('only client accounts can book', () async {
    final state = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );

    // Anonymous visitors keep the CTA: they will sign in or register.
    expect(state.canBook, isTrue);

    await state.signUp('Client Test', 'client@lamsa.test', 'Password1');
    await state.verifyEmail(
      email: 'client@lamsa.test',
      code: LocalAuthService.verificationCode,
    );
    expect(state.user?.role, UserRole.client);
    expect(state.canBook, isTrue);

    await state.signOut();
    await state.signUp(
      'Professionnel Test',
      'pro@lamsa.test',
      'Password1',
      role: UserRole.provider,
    );
    await state.verifyEmail(
      email: 'pro@lamsa.test',
      code: LocalAuthService.verificationCode,
    );
    expect(state.user?.role, UserRole.provider);
    expect(state.canBook, isFalse);
  });
}
