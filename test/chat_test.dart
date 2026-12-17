import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/models/message.dart';
import 'package:flutter_application_1/pages/chat_page.dart';
import 'package:flutter_application_1/pages/conversations_page.dart';
import 'package:flutter_application_1/services/chat_realtime_service.dart';
import 'package:flutter_application_1/services/messages_service.dart';
import 'package:flutter_application_1/state/app_state.dart';

import 'support/fakes.dart';

class FakeChatRealtime implements ChatRealtime {
  final _events = StreamController<ChatEvent>.broadcast();
  bool started = false;
  final List<String> readCalls = [];

  @override
  Stream<ChatEvent> get events => _events.stream;

  @override
  bool get isConnected => false;

  @override
  void start() {
    started = true;
  }

  @override
  void stop() {}

  @override
  void sendRead(String conversationId) {
    readCalls.add(conversationId);
  }

  void emit(ChatEvent event) {
    _events.add(event);
  }

  Future<void> dispose() => _events.close();
}

class FakeMessagesService extends MessagesService {
  FakeMessagesService({
    this.initialMessages = const [],
    this.initialConversations = const [],
  });

  List<ChatMessage> initialMessages;
  List<ConversationSummary> initialConversations;
  final List<String> readCalls = [];
  int sendCount = 0;

  @override
  Future<List<ConversationSummary>> conversations() async {
    return initialConversations;
  }

  @override
  Future<List<ChatMessage>> messages(
    String conversationId, {
    DateTime? after,
  }) async {
    return initialMessages;
  }

  @override
  Future<ChatMessage> send(String conversationId, String body) async {
    sendCount++;
    return ChatMessage(
      id: 'sent-$sendCount',
      conversationId: conversationId,
      senderId: 'me',
      body: body,
      createdAt: DateTime.now(),
      mine: true,
    );
  }

  @override
  Future<String> socketTicket() async => 'test-ticket';

  @override
  Future<void> markRead(String conversationId) async {
    readCalls.add(conversationId);
  }
}

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  test('ConversationSummary exposes the last message status without phone', () {
    final summary = ConversationSummary.fromJson({
      'id': 'conversation-1',
      'salon': {
        'id': 'salon-1',
        'name': 'EBA',
        'coverImage': '/uploads/eba.webp',
        'city': 'Casablanca',
      },
      'client': {'id': 'client-1', 'fullName': 'Sofia'},
      'lastMessage': {
        'body': 'À demain',
        'senderId': 'client-1',
        'createdAt': '2026-12-03T10:00:00Z',
        'readAt': '2026-12-03T10:01:00Z',
        'status': 'read',
      },
      'unreadCount': 0,
      'updatedAt': '2026-12-03T10:01:00Z',
    });

    expect(summary.lastMessage, 'À demain');
    expect(summary.lastMessageSenderId, 'client-1');
    expect(summary.lastMessageIsMine('client-1'), isTrue);
    expect(summary.lastMessageRead, isTrue);
  });

  testWidgets('chat renders sent and read ticks plus privacy notice', (
    tester,
  ) async {
    final now = DateTime.now();
    final service = FakeMessagesService(
      initialMessages: [
        ChatMessage(
          id: 'read-1',
          conversationId: 'conversation-1',
          senderId: 'me',
          body: 'Message lu',
          createdAt: now.subtract(const Duration(minutes: 5)),
          readAt: now.subtract(const Duration(minutes: 4)),
          mine: true,
        ),
        ChatMessage(
          id: 'sent-1',
          conversationId: 'conversation-1',
          senderId: 'me',
          body: 'Message envoyé',
          createdAt: now.subtract(const Duration(minutes: 3)),
          mine: true,
        ),
        ChatMessage(
          id: 'incoming-1',
          conversationId: 'conversation-1',
          senderId: 'other',
          body: 'Bonjour',
          createdAt: now.subtract(const Duration(minutes: 2)),
          mine: false,
        ),
      ],
    );
    final realtime = FakeChatRealtime();

    await tester.pumpWidget(
      MaterialApp(
        home: ChatPage(
          conversationId: 'conversation-1',
          title: 'EBA',
          service: service,
          realtime: realtime,
        ),
      ),
    );
    await settle(tester);

    expect(find.text('Message lu'), findsOneWidget);
    expect(find.text('Message envoyé'), findsOneWidget);
    expect(find.text('Bonjour'), findsOneWidget);
    expect(find.byIcon(Icons.done_all_rounded), findsOneWidget);
    expect(find.byIcon(Icons.done_rounded), findsOneWidget);
    expect(
      find.text('Conversation privée · réservée aux participants'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.lock_outline_rounded), findsWidgets);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await realtime.dispose();
  });

  testWidgets('a read receipt upgrades sent ticks instantly', (tester) async {
    final now = DateTime.now();
    final service = FakeMessagesService(
      initialMessages: [
        ChatMessage(
          id: 'sent-1',
          conversationId: 'conversation-1',
          senderId: 'me',
          body: 'Toujours là ?',
          createdAt: now,
          mine: true,
        ),
      ],
    );
    final realtime = FakeChatRealtime();

    await tester.pumpWidget(
      MaterialApp(
        home: ChatPage(
          conversationId: 'conversation-1',
          title: 'EBA',
          service: service,
          realtime: realtime,
        ),
      ),
    );
    await settle(tester);
    expect(find.byIcon(Icons.done_rounded), findsOneWidget);
    expect(find.byIcon(Icons.done_all_rounded), findsNothing);

    realtime.emit(
      ChatReadEvent(
        conversationId: 'conversation-1',
        readerId: 'other',
        readAt: DateTime.now(),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byIcon(Icons.done_all_rounded), findsOneWidget);
    expect(find.byIcon(Icons.done_rounded), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await realtime.dispose();
  });

  testWidgets('sending a message shows it immediately', (tester) async {
    final service = FakeMessagesService();
    final realtime = FakeChatRealtime();

    await tester.pumpWidget(
      MaterialApp(
        home: ChatPage(
          conversationId: 'conversation-1',
          title: 'EBA',
          service: service,
          realtime: realtime,
        ),
      ),
    );
    await settle(tester);

    await tester.enterText(
      find.byKey(const ValueKey('chat-input')),
      'Nouveau message',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('chat-send')));
    await settle(tester);

    expect(service.sendCount, 1);
    expect(find.text('Nouveau message'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await realtime.dispose();
  });

  testWidgets(
    'conversations list shows last-message read state and refreshes',
    (tester) async {
      final auth = LocalAuthService();
      appState = AppState(auth: auth, repository: MockSalonRepository());
      await tester.runAsync(() async {
        await appState.signUp('Sofia', 'chat@lamsa.test', 'Password1');
        await appState.verifyEmail(
          email: 'chat@lamsa.test',
          code: LocalAuthService.verificationCode,
        );
      });
      final userId = appState.user?.id ?? '';
      final now = DateTime.now();
      final service = FakeMessagesService(
        initialConversations: [
          ConversationSummary(
            id: 'conversation-1',
            salonId: 'salon-1',
            salonName: 'EBA',
            salonCover: '',
            city: 'Casablanca',
            clientId: userId,
            clientName: 'Sofia',
            updatedAt: now,
            unreadCount: 0,
            lastMessage: 'À demain',
            lastMessageSenderId: userId,
            lastMessageReadAt: now,
          ),
          ConversationSummary(
            id: 'conversation-2',
            salonId: 'salon-2',
            salonName: 'Atlas',
            salonCover: '',
            city: 'Rabat',
            clientId: userId,
            clientName: 'Sofia',
            updatedAt: now,
            unreadCount: 2,
            lastMessage: 'Vous êtes ouvert ?',
            lastMessageSenderId: 'other',
          ),
        ],
      );
      final realtime = FakeChatRealtime();

      await tester.pumpWidget(
        MaterialApp(
          home: ConversationsPage(service: service, realtime: realtime),
        ),
      );
      await settle(tester);
      expect(find.text('EBA'), findsOneWidget);
      expect(find.text('Vous : À demain'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.byIcon(Icons.done_all_rounded), findsOneWidget);

      service.initialConversations = [
        ConversationSummary(
          id: 'conversation-3',
          salonId: 'salon-3',
          salonName: 'Nouveau salon',
          salonCover: '',
          city: 'Tanger',
          clientId: userId,
          clientName: 'Sofia',
          updatedAt: DateTime.now(),
          unreadCount: 1,
          lastMessage: 'Bonjour',
          lastMessageSenderId: 'other',
        ),
      ];
      realtime.emit(
        ChatMessageEvent(
          ChatMessage(
            id: 'new-1',
            conversationId: 'conversation-3',
            senderId: 'other',
            body: 'Bonjour',
            createdAt: DateTime.now(),
            mine: false,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Nouveau salon'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      await realtime.dispose();
    },
  );
}
