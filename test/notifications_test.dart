import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/models/app_notification.dart';
import 'package:flutter_application_1/pages/notifications_page.dart';
import 'package:flutter_application_1/services/chat_realtime_service.dart';
import 'package:flutter_application_1/services/notifications_service.dart';
import 'package:flutter_application_1/state/notifications_inbox.dart';

class FakeNotificationsService extends NotificationsService {
  FakeNotificationsService({this.items = const [], this.unread = 0});

  List<AppNotification> items;
  int unread;
  int markAllCalls = 0;
  final List<String> readIds = [];

  @override
  Future<NotificationsResult> list({int page = 1, int limit = 50}) async {
    return NotificationsResult(items: items, unreadCount: unread);
  }

  @override
  Future<void> sync() async {}

  @override
  Future<int> unreadCount() async => unread;

  @override
  Future<int?> markRead(String notificationId) async {
    readIds.add(notificationId);
    if (unread > 0) unread--;
    items = [
      for (final item in items)
        item.id == notificationId ? item.copyWith(isRead: true) : item,
    ];
    return unread;
  }

  @override
  Future<void> markAllRead() async {
    markAllCalls++;
    unread = 0;
    items = [for (final item in items) item.copyWith(isRead: true)];
  }
}

class _FakeRealtime implements ChatRealtime {
  @override
  Stream<ChatEvent> get events => const Stream.empty();

  @override
  bool get isConnected => false;

  @override
  void start() {}

  @override
  void stop() {}

  @override
  void sendRead(String conversationId) {}
}

AppNotification _notification({
  required String id,
  required String type,
  required String title,
  required String body,
  bool read = false,
}) {
  return AppNotification(
    id: id,
    type: type,
    title: title,
    body: body,
    createdAt: DateTime(2026, 12, 3, 10, 30),
    isRead: read,
  );
}

Future<NotificationsInbox> _pumpPage(
  WidgetTester tester,
  FakeNotificationsService service,
) async {
  final inbox = NotificationsInbox(
    service: service,
    realtime: _FakeRealtime(),
  );
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: NotificationsPage(service: service, inbox: inbox),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  return inbox;
}

void main() {
  test('AppNotification parses its type, data and read state', () {
    final item = AppNotification.fromJson({
      'id': 'n-1',
      'type': 'message',
      'title': 'Nouveau message de Sofia',
      'body': 'Bonjour',
      'referenceId': 'conversation-1',
      'data': {'conversationId': 'conversation-1'},
      'isRead': false,
      'createdAt': '2026-12-03T10:00:00Z',
      'readAt': null,
    });

    expect(item.type, NotificationTypes.message);
    expect(item.data['conversationId'], 'conversation-1');
    expect(item.isRead, isFalse);
    expect(item.createdAt.isUtc, isFalse);
  });

  testWidgets('the center lists bookings, messages and reviews together', (
    tester,
  ) async {
    final service = FakeNotificationsService(
      unread: 3,
      items: [
        _notification(
          id: 'booking',
          type: NotificationTypes.bookingCreated,
          title: 'Nouvelle réservation',
          body: 'Yasmine a réservé Coupe le 21/10/2026 à 09:00.',
        ),
        _notification(
          id: 'message',
          type: NotificationTypes.message,
          title: 'Nouveau message de Sofia',
          body: 'Bonjour, êtes-vous disponible ?',
        ),
        _notification(
          id: 'review',
          type: NotificationTypes.review,
          title: 'Nouvel avis client',
          body: 'Sofia a laissé 5★ à EBA.',
        ),
      ],
    );
    final inbox = await _pumpPage(tester, service);

    expect(find.text('Nouvelle réservation'), findsOneWidget);
    expect(find.textContaining('Yasmine'), findsOneWidget);
    expect(find.text('Nouveau message de Sofia'), findsOneWidget);
    expect(find.text('Nouvel avis client'), findsOneWidget);
    expect(find.text('RÉSERVATION'), findsOneWidget);
    expect(find.text('MESSAGE'), findsOneWidget);
    expect(find.text('AVIS'), findsOneWidget);
    expect(find.textContaining('3 non lues'), findsOneWidget);
    expect(inbox.unreadCount, 3);

    await tester.tap(find.text('Tout lire'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(service.markAllCalls, 1);
    expect(service.unread, 0);
    expect(inbox.unreadCount, 0);
    expect(find.text('Tout lire'), findsNothing);
  });

  testWidgets('tapping a notification marks it read', (tester) async {
    final service = FakeNotificationsService(
      unread: 1,
      items: [
        _notification(
          id: 'system-1',
          type: 'system',
          title: 'Bienvenue sur Lamsa',
          body: 'Votre centre de notifications est prêt.',
        ),
      ],
    );
    final inbox = await _pumpPage(tester, service);

    await tester.tap(find.text('Bienvenue sur Lamsa'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(service.readIds, contains('system-1'));
    expect(service.unread, 0);
    expect(inbox.unreadCount, 0);
  });
}
