import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/models/salon.dart';
import 'package:flutter_application_1/pages/salons_page.dart';
import 'package:flutter_application_1/state/app_state.dart';
import 'package:flutter_application_1/theme/app_theme.dart';
import 'package:flutter_application_1/theme/theme_controller.dart';
import 'package:flutter_application_1/widgets/premium_widgets.dart';
import 'package:flutter_application_1/widgets/service_category_icon.dart';

import 'support/fakes.dart';

void main() {
  setUp(() => themeController.setGender(AppGenderTheme.neutral));
  tearDown(() => themeController.setGender(AppGenderTheme.neutral));

  test('each mood exposes its accent in light and dark', () {
    expect(
      AppPalette.lightFor(AppGenderTheme.men).accent,
      const Color(0xFF3E6B9F),
    );
    expect(
      AppPalette.darkFor(AppGenderTheme.men).accent,
      const Color(0xFF86B0DD),
    );
    expect(
      AppPalette.lightFor(AppGenderTheme.women).accent,
      const Color(0xFFB0576F),
    );
    expect(
      AppPalette.darkFor(AppGenderTheme.women).accent,
      const Color(0xFFE3A8BC),
    );
    expect(
      AppPalette.lightFor(AppGenderTheme.neutral).accent,
      const Color(0xFFB8934A),
    );
    expect(
      AppPalette.lightFor(AppGenderTheme.men).gender,
      AppGenderTheme.men,
    );
    expect(AppPalette.lightFor(AppGenderTheme.women).isNeutral, isFalse);
    expect(AppPalette.lightFor(AppGenderTheme.neutral).isNeutral, isTrue);
  });

  test('primary actions follow the mood', () {
    final neutral = AppPalette.lightPalette;
    expect(neutral.action, neutral.ink);
    expect(neutral.onAction, Colors.white);

    final men = AppPalette.lightFor(AppGenderTheme.men);
    expect(men.action, const Color(0xFF3E6B9F));
    expect(men.onAction, Colors.white);

    final womenDark = AppPalette.darkFor(AppGenderTheme.women);
    expect(womenDark.action, const Color(0xFFE3A8BC));
    expect(womenDark.onAction, const Color(0xFF2A1019));
  });

  test('selecting an audience switches the global mood', () {
    final state = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );
    expect(state.audience, AudienceFilter.all);
    expect(themeController.gender, AppGenderTheme.neutral);

    state.selectAudience(AudienceFilter.men);
    expect(themeController.gender, AppGenderTheme.men);
    expect(state.audience, AudienceFilter.men);

    state.selectAudience(AudienceFilter.women);
    expect(themeController.gender, AppGenderTheme.women);
    expect(state.audience, AudienceFilter.women);

    state.selectAudience(AudienceFilter.all);
    expect(themeController.gender, AppGenderTheme.neutral);
    expect(state.audience, AudienceFilter.all);
  });

  test('category glyphs use the global accent in a gender mood', () {
    final men = AppPalette.lightFor(AppGenderTheme.men);
    final women = AppPalette.lightFor(AppGenderTheme.women);
    final neutral = AppPalette.lightFor(AppGenderTheme.neutral);

    expect(
      serviceCategoryDisplayColor(men, ServiceCategoryKind.womensHair),
      men.accent,
    );
    expect(
      serviceCategoryDisplayColor(women, ServiceCategoryKind.beard),
      women.accent,
    );
    expect(
      serviceCategoryDisplayColor(neutral, ServiceCategoryKind.beard),
      const Color(0xFF3E6B9F),
    );
    expect(
      serviceCategoryDisplayColor(neutral, ServiceCategoryKind.waxing),
      const Color(0xFFC46A85),
    );
    expect(
      serviceCategoryDisplayColor(neutral, ServiceCategoryKind.massage),
      const Color(0xFFB8934A),
    );
  });

  testWidgets('the app repaints when the mood changes', (tester) async {
    await tester.pumpWidget(
      ListenableBuilder(
        listenable: themeController,
        builder: (context, _) => MaterialApp(
          theme: AppTheme.lightFor(themeController.gender),
          home: const Scaffold(body: SizedBox.expand()),
        ),
      ),
    );

    final context = tester.element(find.byType(Scaffold));
    expect(AppPalette.of(context).gender, AppGenderTheme.neutral);
    expect(AppPalette.of(context).accent, const Color(0xFFB8934A));
    expect(Theme.of(context).colorScheme.primary, const Color(0xFF151515));

    themeController.setGender(AppGenderTheme.women);
    await tester.pumpAndSettle();
    final women = AppPalette.of(context);
    expect(women.gender, AppGenderTheme.women);
    expect(women.accent, const Color(0xFFB0576F));
    expect(Theme.of(context).colorScheme.primary, const Color(0xFFB0576F));

    themeController.setGender(AppGenderTheme.men);
    await tester.pumpAndSettle();
    final men = AppPalette.of(context);
    expect(men.gender, AppGenderTheme.men);
    expect(men.accent, const Color(0xFF3E6B9F));
    expect(Theme.of(context).colorScheme.primary, const Color(0xFF3E6B9F));
  });

  testWidgets('a pushed route keeps the active mood', (tester) async {
    await tester.pumpWidget(
      ListenableBuilder(
        listenable: themeController,
        builder: (context, _) => MaterialApp(
          theme: AppTheme.lightFor(themeController.gender),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const Scaffold(
                        key: Key('detail'),
                        body: SizedBox.expand(),
                      ),
                    ),
                  ),
                  child: const Text('Ouvrir'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    themeController.setGender(AppGenderTheme.men);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();

    final detailContext = tester.element(find.byKey(const Key('detail')));
    expect(AppPalette.of(detailContext).gender, AppGenderTheme.men);
    expect(AppPalette.of(detailContext).accent, const Color(0xFF3E6B9F));
  });

  testWidgets('every audience tab is tappable across its whole area', (
    tester,
  ) async {
    AudienceFilter? changed;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightFor(AppGenderTheme.women),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              child: AudienceTabs(
                value: AudienceFilter.women,
                onChanged: (value) => changed = value,
              ),
            ),
          ),
        ),
      ),
    );

    final tabs = find.byType(AnimatedContainer);
    expect(tabs, findsNWidgets(3));

    // Tap the left edge of the middle (men) tab, away from its label.
    final menRect = tester.getRect(tabs.at(1));
    await tester.tapAt(menRect.centerLeft + const Offset(8, 0));
    await tester.pump();
    expect(changed, AudienceFilter.men);

    // A second tap should also fire so the user can switch back.
    changed = null;
    await tester.tapAt(menRect.center);
    await tester.pump();
    expect(changed, AudienceFilter.men);

    // And the all tab must be tappable too.
    changed = null;
    final allRect = tester.getRect(tabs.at(0));
    await tester.tapAt(allRect.center);
    await tester.pump();
    expect(changed, AudienceFilter.all);
  });

  testWidgets('the men tab is tappable in RTL too', (tester) async {
    AudienceFilter? changed;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightFor(AppGenderTheme.women),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                child: AudienceTabs(
                  value: AudienceFilter.women,
                  onChanged: (value) => changed = value,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final tabs = find.byType(AnimatedContainer);
    final menRect = tester.getRect(tabs.at(1));
    await tester.tapAt(menRect.center);
    await tester.pump();
    expect(changed, AudienceFilter.men);
  });

  testWidgets('Explorer really switches to blue when Hommes is tapped', (
    tester,
  ) async {
    appState = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );
    await appState.bootstrap();
    await tester.pumpWidget(const LamsaApp(home: SalonsPage()));
    await tester.pumpAndSettle();

    expect(appState.audience, AudienceFilter.all);
    expect(themeController.gender, AppGenderTheme.neutral);

    final tabs = find.descendant(
      of: find.byType(AudienceTabs),
      matching: find.byType(AnimatedContainer),
    );
    expect(tabs, findsNWidgets(3));
    await tester.tap(tabs.at(1));
    await tester.pumpAndSettle();

    expect(appState.audience, AudienceFilter.men);
    expect(themeController.gender, AppGenderTheme.men);
    final palette = AppPalette.of(tester.element(find.byType(SalonsPage)));
    expect(palette.gender, AppGenderTheme.men);
    expect(palette.accent, const Color(0xFF3E6B9F));

    await tester.tap(tabs.at(2));
    await tester.pumpAndSettle();
    expect(appState.audience, AudienceFilter.women);
    expect(themeController.gender, AppGenderTheme.women);
    expect(
      AppPalette.of(tester.element(find.byType(SalonsPage))).accent,
      const Color(0xFFB0576F),
    );
  });

  testWidgets('the audience selector paints the active accent', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightFor(AppGenderTheme.men),
        home: Scaffold(
          body: AudienceTabs(
            value: AudienceFilter.men,
            onChanged: (_) {},
          ),
        ),
      ),
    );

    // Tabs are built in enum order: Tous, Hommes, Femmes.
    final tabs = tester
        .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
        .toList();
    expect(tabs, hasLength(3));
    expect(
      (tabs[0].decoration! as BoxDecoration).color,
      Colors.transparent,
    );
    expect(
      (tabs[1].decoration! as BoxDecoration).color,
      const Color(0xFF3E6B9F),
    );
    expect(
      (tabs[2].decoration! as BoxDecoration).color,
      Colors.transparent,
    );
  });
}
