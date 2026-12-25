import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/models/booking.dart';
import 'package:flutter_application_1/models/message.dart';
import 'package:flutter_application_1/models/salon.dart';
import 'package:flutter_application_1/pages/chat_page.dart';
import 'package:flutter_application_1/services/chat_realtime_service.dart';
import 'package:flutter_application_1/services/messages_service.dart';
import 'package:flutter_application_1/widgets/booking_chat_button.dart';

class _FakeChatRealtime implements ChatRealtime {
  final _events = StreamController<ChatEvent>.broadcast();

  @override
  Stream<ChatEvent> get events => _events.stream;

  @override
  bool get isConnected => false;

  @override
  void start() {}

  @override
  void stop() {}

  @override
  void sendRead(String conversationId) {}

  Future<void> dispose() => _events.close();
}

class _FakeMessagesService extends MessagesService {
  final List<({String? salonId, String? professionalId})> startCalls = [];
  final List<String> openedConversations = [];

  @override
  Future<ConversationSummary> startConversation({
    String? salonId,
    String? clientId,
    String? professionalId,
    String? message,
  }) async {
    startCalls.add((salonId: salonId, professionalId: professionalId));
    return ConversationSummary(
      id: 'conversation-9',
      salonId: salonId ?? '',
      salonName: 'Mohamed Barber Salon',
      salonCover: '',
      city: 'Casablanca',
      clientId: 'client-1',
      clientName: 'Sofia',
      professionalName: 'Karim',
      updatedAt: DateTime.now(),
      unreadCount: 0,
    );
  }

  @override
  Future<List<ChatMessage>> messages(
    String conversationId, {
    DateTime? after,
  }) async {
    openedConversations.add(conversationId);
    return const [];
  }

  @override
  Future<void> markRead(String conversationId) async {}
}

Booking _booking({Professional? professional}) {
  const salon = Salon(
    id: 'salon-1',
    name: 'Mohamed Barber Salon',
    city: 'Casablanca',
    district: 'Maârif',
    coverUrl: '/uploads/salons/cover.jpg',
    rating: 4.9,
    reviewCount: 12,
    categoryIds: ['coupe'],
    services: [
      Service(
        id: 'service-1',
        name: 'Coupe + barbe',
        price: 150,
        durationMin: 45,
        categoryId: 'coupe',
      ),
    ],
    professionals: [],
    tags: [],
  );
  return Booking(
    id: 'booking-1',
    salon: salon,
    service: salon.services.first,
    professional:
        professional ??
        const Professional(
          id: 'professional-1',
          name: 'Karim',
          role: 'Barbier',
          rating: 4.8,
          reviewCount: 20,
        ),
    dateTime: DateTime.now().add(const Duration(days: 1)),
    status: BookingStatus.pending,
  );
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('booking chat button opens a conversation with the professional', (
    tester,
  ) async {
    final service = _FakeMessagesService();
    final realtime = _FakeChatRealtime();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: BookingChatButton(
              booking: _booking(),
              service: service,
              realtime: realtime,
              expanded: true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Contacter le professionnel'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('booking-chat-booking-1')));
    await _settle(tester);

    expect(service.startCalls, hasLength(1));
    expect(service.startCalls.single.salonId, 'salon-1');
    expect(service.startCalls.single.professionalId, 'professional-1');
    expect(find.byType(ChatPage), findsOneWidget);
    expect(service.openedConversations, contains('conversation-9'));
    expect(find.text('Karim'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await realtime.dispose();
  });

  testWidgets('compact booking chat button starts a salon-level conversation', (
    tester,
  ) async {
    final service = _FakeMessagesService();
    final realtime = _FakeChatRealtime();
    final booking = Booking(
      id: 'booking-2',
      salon: _booking().salon,
      service: _booking().service,
      professional: null,
      dateTime: DateTime.now().add(const Duration(days: 1)),
      status: BookingStatus.confirmed,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: BookingChatButton(
              booking: booking,
              service: service,
              realtime: realtime,
            ),
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.chat_bubble_outline_rounded), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('booking-chat-booking-2')));
    await _settle(tester);

    expect(service.startCalls, hasLength(1));
    expect(service.startCalls.single.salonId, 'salon-1');
    expect(service.startCalls.single.professionalId, isNull);
    expect(find.byType(ChatPage), findsOneWidget);
    expect(find.text('Mohamed Barber Salon'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await realtime.dispose();
  });
}
