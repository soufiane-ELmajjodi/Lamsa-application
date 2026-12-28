import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/l10n/app_translations.dart';
import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/models/salon.dart';
import 'package:flutter_application_1/pages/auth/auth_landing_page.dart';
import 'package:flutter_application_1/pages/auth/register_page.dart';
import 'package:flutter_application_1/state/app_state.dart';
import 'package:flutter_application_1/theme/app_theme.dart';
import 'package:flutter_application_1/theme/theme_controller.dart';
import 'package:flutter_application_1/widgets/service_showcase.dart';

import 'support/fakes.dart';

Widget _host(Widget child) {
  return MaterialApp(
    locale: const Locale('fr'),
    supportedLocales: const [Locale('fr')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Scaffold(backgroundColor: Colors.black, body: child),
  );
}

void main() {
  setUp(() {
    appState = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );
    themeController.setGender(AppGenderTheme.neutral);
  });

  tearDown(() => themeController.setGender(AppGenderTheme.neutral));

  test('the 11 showcase photos are bundled with credits and translations', () {
    for (final service in [
      ...showcaseWomenServices,
      ...showcaseMenServices,
    ]) {
      final file = File(service.asset);
      expect(file.existsSync(), isTrue, reason: '${service.asset} is missing');
      expect(file.lengthSync(), greaterThan(20000));
    }
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('- assets/images/'));
    final credits = File('design/photo-credits.md').readAsStringSync();
    for (final service in [
      ...showcaseWomenServices,
      ...showcaseMenServices,
    ]) {
      expect(credits, contains(service.asset));
    }
    expect(showcaseWomenServices.map((s) => s.label), [
      'Soins du visage',
      'Manucure',
      'Nail art',
      'Vernis',
      'Pédicure',
      'Soins des mains',
    ]);
    expect(showcaseMenServices.map((s) => s.label), [
      'Coiffure',
      'Dégradé',
      'Taille de barbe',
      'Soins du visage',
      'Manucure masculine',
    ]);
    expect(translate('Vernis', 'en'), 'Nail polish');
    expect(translate('Soins des mains', 'ar'), 'العناية باليدين');
    expect(translate('Dégradé', 'en'), 'Fade');
    expect(translate('Manucure masculine', 'ar'), 'مانيكير الرجال');
    expect(translate('Pour elle', 'en'), 'For her');
    expect(translate('Pour lui', 'ar'), 'له');
    expect(translate('Soins du visage', 'en'), 'Facial care');
    expect(translate('Soins du visage', 'ar'), 'العناية بالوجه');
    expect(translate('Beauté & soins', 'en'), 'Beauty & care');
    expect(translate('Beauté & soins', 'ar'), 'جمال وعناية');
  });

  testWidgets('showcase lists the women services then switches to men', (
    tester,
  ) async {
    var audience = AudienceFilter.all;
    ShowcaseService? tapped;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) => Align(
            alignment: Alignment.topLeft,
            child: ServiceShowcase(
              audience: audience,
              onAudienceChanged: (value) => setState(() => audience = value),
              onServiceTap: (service) => tapped = service,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Pour elle'), findsOneWidget);
    expect(find.text('Beauté & soins'), findsOneWidget);
    expect(find.text('Soins du visage'), findsOneWidget);
    for (final service in showcaseWomenServices) {
      expect(find.text(service.label), findsOneWidget);
    }
    expect(find.text('Dégradé'), findsNothing);
    expect(find.text('Manucure masculine'), findsNothing);
    expect(find.byKey(const ValueKey('showcase-filter-women')), findsOne);
    expect(find.byKey(const ValueKey('showcase-filter-men')), findsOne);

    await tester.tap(find.text('Manucure'));
    await tester.pump();
    expect(tapped?.label, 'Manucure');

    await tester.tap(find.byKey(const ValueKey('showcase-filter-men')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(audience, AudienceFilter.men);
    expect(find.text('Pour lui'), findsOneWidget);
    expect(find.text('Coiffure & soins'), findsOneWidget);
    for (final service in showcaseMenServices) {
      expect(find.text(service.label), findsOneWidget);
    }
    expect(find.text('Nail art'), findsNothing);
    expect(find.text('Soins des mains'), findsNothing);

    await tester.tap(find.text('Dégradé'));
    await tester.pump();
    expect(tapped?.label, 'Dégradé');
  });

  testWidgets('opening the app shows the showcase and honours the filter', (
    tester,
  ) async {
    final view = tester.view;
    view.physicalSize = const Size(390 * 3, 844 * 3);
    view.devicePixelRatio = 3;
    addTearDown(() {
      view.resetPhysicalSize();
      view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const LamsaApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(AuthLandingPage), findsOneWidget);
    expect(find.text('Beauté & soins'), findsOneWidget);
    expect(find.text('Soins du visage'), findsOneWidget);
    expect(find.text('Manucure'), findsOneWidget);
    expect(find.text('Nail art'), findsOneWidget);
    expect(find.text('Dégradé'), findsNothing);
    // The rail scrolls horizontally to reveal the last women's services.
    await tester.drag(
      find.byKey(const ValueKey('service-showcase-rail')),
      const Offset(-420, 0),
    );
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('Soins des mains'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('showcase-filter-men')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(appState.audience, AudienceFilter.men);
    expect(themeController.gender, AppGenderTheme.men);
    expect(find.text('Coiffure & soins'), findsOneWidget);
    expect(find.text('Coiffure'), findsOneWidget);
    expect(find.text('Dégradé'), findsOneWidget);
    expect(find.text('Soins des mains'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Dégradé'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(RegisterPage), findsOneWidget);
  });

  testWidgets('showcase and pro landing fit a compact phone viewport', (
    tester,
  ) async {
    final view = tester.view;
    view.physicalSize = const Size(320 * 3, 568 * 3);
    view.devicePixelRatio = 3;
    addTearDown(() {
      view.resetPhysicalSize();
      view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const LamsaApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Professionnel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    // Professional welcome reel keeps its original single-slide layout.
    expect(find.text('Beauté & soins'), findsNothing);
    expect(
      find.text(
        'Publiez vos créations, remplissez votre agenda et recevez vos clients.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
