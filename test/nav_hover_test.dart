import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/theme/app_theme.dart';
import 'package:flutter_application_1/widgets/app_bottom_nav.dart';

void main() {
  testWidgets('a hovered tab lifts and scales smoothly', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: AppTheme.lightFor(AppGenderTheme.neutral),
        home: Scaffold(
          bottomNavigationBar: AppBottomNav(currentIndex: 0, onTap: (_) {}),
        ),
      ),
    );

    final scaleFinder = find.byKey(const ValueKey('nav-scale-Découvrir'));
    expect(tester.widget<AnimatedScale>(scaleFinder).scale, 1.0);

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);

    await gesture.moveTo(tester.getCenter(find.text('Découvrir')));
    await tester.pumpAndSettle();

    expect(tester.widget<AnimatedScale>(scaleFinder).scale, 1.08);
    expect(
      tester
          .widget<AnimatedSlide>(
            find
                .ancestor(of: scaleFinder, matching: find.byType(AnimatedSlide))
                .first,
          )
          .offset
          .dy,
      isNot(0),
    );
  });
}
