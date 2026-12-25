import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/models/booking.dart';
import 'package:flutter_application_1/models/salon.dart';
import 'package:flutter_application_1/pages/booking/booking_confirm_page.dart';
import 'package:flutter_application_1/pages/booking/booking_service_page.dart';
import 'package:flutter_application_1/pages/booking/booking_success_page.dart';

Widget _wrap(Widget child) => MaterialApp(
  locale: const Locale('fr'),
  supportedLocales: const [Locale('fr')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: child,
);

final _starts = DateTime.utc(2026, 12, 20);
final _ends = DateTime.utc(2026, 12, 27);

SalonPromotion _promo({
  String id = 'promo-1',
  String title = 'ch3er',
  String discountType = 'PERCENT',
  double value = 12,
  String? serviceId,
  DateTime? startsAt,
  DateTime? endsAt,
}) => SalonPromotion(
  id: id,
  title: title,
  discountType: discountType,
  value: value,
  serviceId: serviceId,
  startsAt: startsAt ?? _starts,
  endsAt: endsAt ?? _ends,
);

const _service = Service(
  id: 'svc-1',
  name: 'Coupe homme',
  price: 100,
  durationMin: 30,
  categoryId: 'coupe',
);

final _salon = Salon(
  id: 'salon-1',
  name: 'Ahmed barber',
  city: 'Casablanca',
  district: 'Gauthier',
  coverUrl: '',
  rating: 4.8,
  reviewCount: 12,
  categoryIds: const ['coupe'],
  services: const [_service],
  professionals: const [],
  tags: const [],
  promotions: [
    SalonPromotion(
      id: 'promo-1',
      title: 'ch3er',
      description: '12% sur tout',
      discountType: 'PERCENT',
      value: 12,
      startsAt: _starts,
      endsAt: _ends,
    ),
  ],
);

void _phoneView(WidgetTester tester) {
  tester.view.physicalSize = const Size(402, 874);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  test('promotions mirror the server discount rules', () {
    final at = DateTime.utc(2026, 12, 21, 10);
    final percent = _promo(value: 12);
    final fixed = _promo(
      id: 'p2',
      title: '20 DH',
      discountType: 'FIXED',
      value: 20,
      serviceId: 'svc-1',
    );

    expect(percent.priceFor(100), 88);
    expect(percent.discountFor(100), 12);
    expect(percent.valueLabel, '-12 %');
    expect(fixed.valueLabel, '-20 DH');
    expect(fixed.priceFor(50), 30);
    expect(fixed.priceFor(10), 0);

    // Best amount wins; a service offer wins ties over a salon-wide offer.
    expect(bestPromotionFor([percent, fixed], 'svc-1', 100, at: at)?.id, 'p2');
    final tie = _promo(
      id: 'tie',
      title: '10 DH',
      discountType: 'FIXED',
      value: 10,
      serviceId: 'svc-1',
    );
    final tenPercent = _promo(id: 'pct10', value: 10);
    expect(
      bestPromotionFor([tenPercent, tie], 'svc-1', 100, at: at)?.id,
      'tie',
    );

    // Another service is not eligible; expiration is checked at appointment.
    expect(bestPromotionFor([fixed], 'svc-2', 100, at: at), isNull);
    expect(
      bestPromotionFor([percent], 'svc-1', 100, at: _ends.add(const Duration(hours: 1))),
      isNull,
    );
    expect(
      bestPromotionFor([percent], 'svc-1', 100, at: _starts.subtract(const Duration(hours: 1))),
      isNull,
    );

    final parsed = SalonPromotion.fromJson(const {
      'id': 'promo-json',
      'serviceId': null,
      'title': 'ch3er',
      'description': '12% sur tout',
      'kind': 'PROMOTION',
      'discountType': 'PERCENT',
      'value': 12,
      'startsAt': '2026-12-20T22:09:29.377Z',
      'endsAt': '2026-12-27T22:09:29.377Z',
    });
    expect(parsed.isPercent, isTrue);
    expect(parsed.priceFor(50), 44);
    expect(parsed.isRunningAt(at), isTrue);
  });

  testWidgets('service booking step displays the running promotion', (
    tester,
  ) async {
    _phoneView(tester);
    await tester.pumpWidget(
      _wrap(BookingServicePage(draft: BookingDraft(salon: _salon))),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Promotion en cours'), findsOneWidget);
    expect(find.text('ch3er'), findsOneWidget);
    expect(find.text('12% sur tout'), findsOneWidget);
    expect(find.text('Offre valable sur toutes les prestations'), findsOneWidget);
    expect(find.text('-12 %'), findsOneWidget);
    expect(find.text('88 DH'), findsOneWidget);
    expect(find.text('100 DH'), findsOneWidget);

    // Selecting the discounted service still works.
    await tester.tap(find.text('Coupe homme'));
    await tester.pump();
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
  });

  testWidgets('tapping a promotion reserves its service and continues', (
    tester,
  ) async {
    _phoneView(tester);
    final draft = BookingDraft(salon: _salon);
    await tester.pumpWidget(_wrap(BookingServicePage(draft: draft)));
    await tester.pump();

    expect(find.text('Réserver'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('promotion-reserve-promo-1')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(draft.service?.id, 'svc-1');
    expect(find.text('Date & heure'), findsOneWidget);
  });

  testWidgets('promotion click picks the targeted service', (tester) async {
    _phoneView(tester);
    const barbe = Service(
      id: 'svc-2',
      name: 'Barbe',
      price: 60,
      durationMin: 20,
      categoryId: 'barbe',
    );
    final salon = _salon.copyWith(promotions: null);
    final promoted = Salon(
      id: salon.id,
      name: salon.name,
      city: salon.city,
      district: salon.district,
      coverUrl: '',
      rating: salon.rating,
      reviewCount: salon.reviewCount,
      categoryIds: salon.categoryIds,
      services: const [_service, barbe],
      professionals: const [],
      tags: const [],
      promotions: [
        _promo(
          id: 'promo-barbe',
          title: 'Barbe offerte',
          discountType: 'FIXED',
          value: 20,
          serviceId: 'svc-2',
        ),
      ],
    );
    final draft = BookingDraft(salon: promoted);
    await tester.pumpWidget(_wrap(BookingServicePage(draft: draft)));
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('promotion-reserve-promo-barbe')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(draft.service?.id, 'svc-2');
    expect(find.text('Date & heure'), findsOneWidget);
  });

  testWidgets('service-specific promotion names its service', (tester) async {
    _phoneView(tester);
    final salon = _salon.copyWith(
      promotions: [
        _promo(serviceId: 'svc-1', title: 'Coupe à -12%'),
      ],
    );
    await tester.pumpWidget(
      _wrap(BookingServicePage(draft: BookingDraft(salon: salon))),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(
      find.text('Offre valable sur cette prestation : Coupe homme'),
      findsOneWidget,
    );
    expect(find.text('Coupe à -12% · -12 %'), findsOneWidget);
  });

  testWidgets('confirmation step shows the promotion breakdown', (
    tester,
  ) async {
    _phoneView(tester);
    final draft = BookingDraft(salon: _salon)
      ..service = _service
      ..date = DateTime(2026, 12, 21)
      ..time = const TimeOfDay(hour: 10, minute: 0)
      ..startAtIso = '2026-12-21T10:00:00.000Z';
    await tester.pumpWidget(_wrap(BookingConfirmPage(draft: draft)));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Prix initial'), findsOneWidget);
    expect(find.text('Promotion appliquée'), findsOneWidget);
    expect(find.text('ch3er'), findsOneWidget);
    expect(find.text('-12 DH'), findsOneWidget);
    expect(find.text('Confirmer — 88 DH'), findsOneWidget);
  });

  testWidgets('confirmation ignores a promotion expired at appointment time', (
    tester,
  ) async {
    _phoneView(tester);
    final draft = BookingDraft(salon: _salon)
      ..service = _service
      ..date = DateTime(2026, 12, 28)
      ..time = const TimeOfDay(hour: 10, minute: 0)
      ..startAtIso = '2026-12-28T10:00:00.000Z';
    await tester.pumpWidget(_wrap(BookingConfirmPage(draft: draft)));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Promotion appliquée'), findsNothing);
    expect(find.text('Confirmer — 100 DH'), findsOneWidget);
  });

  testWidgets('success page shows the applied promotion and saving', (
    tester,
  ) async {
    _phoneView(tester);
    final booking = Booking(
      id: 'b1',
      salon: _salon,
      service: const Service(
        id: 'svc-1',
        name: 'Coupe homme',
        price: 88,
        durationMin: 30,
        categoryId: 'coupe',
      ),
      professional: null,
      dateTime: DateTime(2026, 12, 21, 10),
      status: BookingStatus.pending,
      originalPrice: 100,
      discountAmount: 12,
    );
    await tester.pumpWidget(
      _wrap(BookingSuccessPage(booking: booking, promotionTitle: 'ch3er')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));

    expect(tester.takeException(), isNull);
    expect(find.text('ch3er'), findsOneWidget);
    expect(find.text('-12 DH'), findsOneWidget);
    expect(find.text('100 DH'), findsOneWidget);
    expect(find.text('88 DH'), findsOneWidget);
  });
}
