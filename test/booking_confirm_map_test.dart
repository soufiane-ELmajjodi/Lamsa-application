import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/models/booking.dart';
import 'package:flutter_application_1/models/salon.dart';
import 'package:flutter_application_1/pages/booking/booking_confirm_page.dart';

void main() {
  testWidgets('booking confirmation shows the salon location map', (
    tester,
  ) async {
    const service = Service(
      id: 'svc-1',
      name: 'Coupe',
      price: 100,
      durationMin: 30,
      categoryId: 'coupe',
    );
    const salon = Salon(
      id: 'salon-1',
      name: 'Salon Test',
      city: 'Marrakech',
      district: 'Gueliz',
      coverUrl: '',
      latitude: 31.6295,
      longitude: -7.9811,
      rating: 4.5,
      reviewCount: 10,
      categoryIds: ['coupe'],
      services: [service],
      professionals: [],
      tags: [],
    );
    final draft = BookingDraft(salon: salon)
      ..service = service
      ..date = DateTime(2026, 11, 20)
      ..time = const TimeOfDay(hour: 10, minute: 0)
      ..startAtIso = '2026-11-20T10:00:00Z';

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: BookingConfirmPage(draft: draft),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Localisation'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Localisation'), findsOneWidget);
    expect(find.textContaining('Gueliz'), findsWidgets);
    expect(find.byType(FlutterMap), findsOneWidget);
  });
}
