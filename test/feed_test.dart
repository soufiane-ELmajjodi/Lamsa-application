import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/pages/feed_home_page.dart';
import 'package:flutter_application_1/state/app_state.dart';

import 'support/fake_feed_service.dart';
import 'support/fakes.dart';

void main() {
  testWidgets('the feed displays posts', (tester) async {
    appState = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );
    final feedService = FakeFeedService();

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: FeedHomePage(service: feedService),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Coupe fraîche et barbe nette.'), findsOneWidget);
  });
}
