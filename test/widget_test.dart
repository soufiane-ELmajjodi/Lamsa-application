import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/pages/main_shell.dart';
import 'package:flutter_application_1/state/app_state.dart';

import 'support/fake_feed_service.dart';
import 'support/fakes.dart';

void main() {
  late FakeFeedService feedService;

  setUp(() {
    feedService = FakeFeedService();
    // Local fakes: widget tests must not call the API.
    appState = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );
  });

  testWidgets('Lamsa displays the premium home page', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      LamsaApp(home: MainShell(feedService: feedService)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Lamsa'), findsWidgets);
    expect(find.text('Ma ville'), findsNothing);
    expect(find.text('Coupe fraîche et barbe nette.'), findsOneWidget);
    expect(find.text('Salon Atlas · Casablanca'), findsOneWidget);
  });

  testWidgets('Bottom navigation exposes the core destinations', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      LamsaApp(home: MainShell(feedService: feedService)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Accueil'), findsOneWidget);
    expect(find.text('Découvrir'), findsOneWidget);
    expect(find.text('Carte'), findsOneWidget);
    expect(find.text('Favoris'), findsNothing);
    expect(find.text('Réservations'), findsOneWidget);
    expect(find.text('Messages'), findsNothing);
    expect(find.text('Profil'), findsOneWidget);
  });

  testWidgets('an empty catalogue invites the first professional', (
    WidgetTester tester,
  ) async {
    appState = AppState(
      auth: LocalAuthService(),
      repository: EmptySalonRepository(),
    );
    feedService = FakeFeedService(posts: []);
    await tester.pumpWidget(
      LamsaApp(home: MainShell(feedService: feedService)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Le feed beauté arrive'), findsOneWidget);
    expect(find.text('Explorer les salons'), findsOneWidget);
  });

  testWidgets('logged-out users are forced to the auth landing', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({'lhla9.onboarding_seen': true});
    appState = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );

    await tester.pumpWidget(const LamsaApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Bienvenue dans l’univers Lamssa ✨'), findsOneWidget);
    expect(find.text('Créer un compte'), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);
    expect(find.text('Client'), findsOneWidget);
    expect(find.text('Professionnel'), findsOneWidget);
    expect(find.text('Accueil'), findsNothing);

    await tester.tap(find.text('Professionnel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.text(
        'Publiez vos créations, remplissez votre agenda et recevez vos clients.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Compte professionnel'), findsOneWidget);
  });

  testWidgets('professionals sign up free without a plan chooser', (
    tester,
  ) async {
    appState = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );
    await tester.pumpWidget(const LamsaApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Professionnel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Choisir ma formule'), findsNothing);
    expect(find.text('Créer un compte'), findsOneWidget);

    await tester.tap(find.text('Créer un compte'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Choisir ma formule'), findsNothing);
    expect(find.text('Créer un compte professionnel'), findsOneWidget);
  });

  testWidgets('the welcome phrases rotate', (tester) async {
    appState = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );
    await tester.pumpWidget(const LamsaApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Bienvenue dans l’univers Lamssa ✨'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      find.text('Révélez votre beauté, prenez soin de vous.'),
      findsOneWidget,
    );
  });
}
