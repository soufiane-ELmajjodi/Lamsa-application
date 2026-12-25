import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/models/salon.dart';
import 'package:flutter_application_1/widgets/category_menu.dart';
import 'package:flutter_application_1/theme/app_theme.dart';
import 'package:flutter_application_1/widgets/service_category_icon.dart';

void main() {
  test('service families map to gender colours', () {
    expect(
      serviceCategoryKindFor('coupe', 'Coupe'),
      ServiceCategoryKind.haircut,
    );
    expect(
      serviceCategoryKindFor('barbe', 'Barbe'),
      ServiceCategoryKind.beard,
    );
    expect(
      serviceCategoryKindFor('coiffure-femme', 'Coiffure femme'),
      ServiceCategoryKind.womensHair,
    );
    expect(
      serviceCategoryKindFor('onglerie', 'Onglerie'),
      ServiceCategoryKind.nails,
    );
    expect(
      serviceCategoryKindFor('epilation', 'Épilation'),
      ServiceCategoryKind.waxing,
    );
    expect(
      serviceCategoryColor(ServiceCategoryKind.beard),
      const Color(0xFF3E6B9F),
    );
    expect(
      serviceCategoryColor(ServiceCategoryKind.waxing),
      const Color(0xFFC46A85),
    );
    expect(
      serviceCategoryColor(ServiceCategoryKind.massage),
      const Color(0xFFB8934A),
    );
    expect(
      serviceCategoryColor(ServiceCategoryKind.shaving),
      const Color(0xFF3E6B9F),
    );
    expect(
      serviceCategoryColor(ServiceCategoryKind.pedicure),
      const Color(0xFFC46A85),
    );
  });

  test('every service name gets its own glyph family', () {
    const expected = {
      'Coupes': ServiceCategoryKind.haircut,
      'Coupes & dégradés': ServiceCategoryKind.haircut,
      'Taille de barbe': ServiceCategoryKind.beard,
      'Rasage': ServiceCategoryKind.shaving,
      'Brushing & coiffage': ServiceCategoryKind.womensHair,
      'Coloration': ServiceCategoryKind.color,
      'Soins du visage': ServiceCategoryKind.facial,
      'Soins de la peau': ServiceCategoryKind.facial,
      'Massage relaxant': ServiceCategoryKind.massage,
      'Manucure': ServiceCategoryKind.nails,
      'Pédicure': ServiceCategoryKind.pedicure,
      'Épilation': ServiceCategoryKind.waxing,
      'Maquillage': ServiceCategoryKind.makeup,
      'thssina': ServiceCategoryKind.beauty,
    };
    expected.forEach((name, kind) {
      expect(serviceKindForName(name), kind, reason: name);
    });
    // Unknown beauty rituals still read as a treatment, never a blank mark.
    expect(
      serviceKindForName('Rituel de la mariée'),
      ServiceCategoryKind.beauty,
    );
  });

  testWidgets('the compact category menu opens with labelled icons', (
    tester,
  ) async {
    String? picked;
    const categories = [
      Category(
        id: 'coupe',
        slug: 'coupe',
        name: 'Coupe',
        subtitle: 'Coupes & dégradés',
        icon: Icons.content_cut_rounded,
        accent: Color(0xFF3E6B9F),
        tint: Color(0xFFEAF1F9),
      ),
      Category(
        id: 'barbe',
        slug: 'barbe',
        name: 'Barbe',
        subtitle: 'Barbe & rasage',
        icon: Icons.face_retouching_natural_rounded,
        accent: Color(0xFF3E6B9F),
        tint: Color(0xFFEAF1F9),
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: Center(
            child: CategoryMenu(
              categories: categories,
              selectedSlug: null,
              onSelected: (slug) => picked = slug,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Tout'), findsNothing);
    await tester.tap(find.byKey(const Key('category-menu-toggle')));
    await tester.pumpAndSettle();

    expect(find.text('Tout'), findsOneWidget);
    expect(find.text('Coupe'), findsOneWidget);
    expect(find.text('Barbe'), findsOneWidget);

    await tester.tap(find.text('Coupe'));
    await tester.pumpAndSettle();
    expect(picked, 'coupe');
    expect(find.text('Barbe'), findsNothing);
  });

  test('service icons use readable pastel glyphs on dark glass', () {
    expect(
      serviceCategoryGlyphColor(AppPalette.lightPalette, ServiceCategoryKind.beard),
      const Color(0xFFA9CAF5),
    );
    expect(
      serviceCategoryGlyphColor(AppPalette.lightPalette, ServiceCategoryKind.waxing),
      const Color(0xFFF3B8CC),
    );
    expect(
      serviceCategoryGlyphColor(AppPalette.lightPalette, ServiceCategoryKind.massage),
      const Color(0xFFF6E0A8),
    );
    final men = AppPalette.menLightPalette;
    expect(
      serviceCategoryGlyphColor(men, ServiceCategoryKind.beard),
      isNot(men.accent),
    );
  });

  testWidgets('service icons are glass medallions with gradient ring and glow', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ServiceCategoryIcon(
                  kind: ServiceCategoryKind.haircut,
                  selected: true,
                ),
                SizedBox(height: 12),
                ServiceGlyphBadge(kind: ServiceCategoryKind.nails),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.byType(BackdropFilter), findsNWidgets(2));
    final icon = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(ServiceCategoryIcon),
            matching: find.byType(Container),
          )
          .first,
    );
    final decoration = icon.decoration! as BoxDecoration;
    expect(decoration.shape, BoxShape.circle);
    final ring = decoration.gradient! as LinearGradient;
    expect(ring.colors, hasLength(4));
    expect(decoration.boxShadow, isNotEmpty);
  });

  testWidgets('category orbs keep a label and respond to taps', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: Center(
            child: ServiceCategoryOrb(
              kind: ServiceCategoryKind.waxing,
              label: 'Épilation',
              selected: true,
              onTap: () => tapped = true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Épilation'), findsOneWidget);
    expect(find.byType(ServiceCategoryIcon), findsOneWidget);
    await tester.tap(find.byType(ServiceCategoryOrb));
    expect(tapped, isTrue);
  });
}
