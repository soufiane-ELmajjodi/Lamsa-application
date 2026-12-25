import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/models/salon.dart';
import 'package:flutter_application_1/pages/salon_detail_page.dart';
import 'package:flutter_application_1/state/app_state.dart';
import 'package:flutter_application_1/widgets/liquid_glass.dart';

import 'support/fakes.dart';

Salon _withPhone(Salon b) => Salon(
  id: 'quick-test',
  name: b.name,
  city: b.city,
  district: b.district,
  coverUrl: b.coverUrl,
  latitude: b.latitude,
  longitude: b.longitude,
  rating: b.rating,
  reviewCount: 0,
  categoryIds: b.categoryIds,
  services: b.services,
  professionals: b.professionals,
  tags: b.tags,
  address: '12 rue Test',
  phone: '+212600000000',
);

Future<void> _checkCentered(WidgetTester tester) async {
  const labels = {
    'Itinéraire': Icons.directions_rounded,
    'Appeler': Icons.call_outlined,
    'Message': Icons.chat_bubble_outline_rounded,
    'Partager': Icons.ios_share_rounded,
  };
  final rects = <String, Rect>{};
  for (final entry in labels.entries) {
    final text = find.text(entry.key).first;
    expect(text, findsOneWidget, reason: '${entry.key} visible');
    final textCenter = tester.getCenter(text);
    final pills = find.ancestor(of: text, matching: find.byType(LiquidGlass));
    Element? pillElement;
    Rect? pill;
    for (final element in pills.evaluate()) {
      final box = element.renderObject! as RenderBox;
      final rect = box.localToGlobal(Offset.zero) & box.size;
      if (rect.contains(textCenter) &&
          (pill == null ||
              rect.width * rect.height < pill.width * pill.height)) {
        pill = rect;
        pillElement = element;
      }
    }
    expect(pill, isNotNull);
    rects[entry.key] = pill!;
    final pillFinder = find.byElementPredicate((e) => e == pillElement);
    final iconFinder = find.descendant(
      of: pillFinder,
      matching: find.byIcon(entry.value),
    );
    expect(iconFinder, findsOneWidget, reason: '${entry.key} icon in pill');
    final iconCenter = tester.getCenter(iconFinder);
    expect(
      (textCenter.dx - pill.center.dx).abs(),
      lessThan(0.6),
      reason: '${entry.key} text h-center',
    );
    expect(
      (iconCenter.dx - pill.center.dx).abs(),
      lessThan(0.6),
      reason: '${entry.key} icon h-center',
    );
    final groupTop = tester.getTopLeft(iconFinder).dy;
    final groupBottom = tester.getBottomLeft(text).dy;
    final groupCenterY = (groupTop + groupBottom) / 2;
    expect(
      (groupCenterY - pill.center.dy).abs(),
      lessThan(0.6),
      reason: '${entry.key} content v-center',
    );
  }
  final heights = rects.values.map((r) => r.height).toSet();
  expect(heights.length, 1, reason: 'all pills share the same height');
}

void main() {
  for (final (size, scale) in const [
    (Size(402, 874), 1.0),
    (Size(320, 568), 1.0),
    (Size(800, 600), 1.0),
    (Size(320, 568), 1.35),
  ]) {
    testWidgets('quick actions centred at $size @ $scale', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      SharedPreferences.setMockInitialValues({});
      final repo = MockSalonRepository();
      appState = AppState(auth: LocalAuthService(), repository: repo);
      final full = _withPhone(repo.salons.first);
      await tester.pumpWidget(LamsaApp(home: SalonDetailPage(salon: full)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await _checkCentered(tester);
    });
  }
}
