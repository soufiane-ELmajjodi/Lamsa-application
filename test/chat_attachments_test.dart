import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/models/message.dart';
import 'package:flutter_application_1/pages/chat_page.dart';
import 'package:flutter_application_1/services/chat_realtime_service.dart';
import 'package:flutter_application_1/services/messages_service.dart';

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
  _FakeMessagesService({this.initialMessages = const []});

  final List<ChatMessage> initialMessages;

  @override
  Future<List<ChatMessage>> messages(
    String conversationId, {
    DateTime? after,
  }) async => initialMessages;

  @override
  Future<ChatMessage> send(String conversationId, String body) async {
    return ChatMessage(
      id: 'sent',
      conversationId: conversationId,
      senderId: 'me',
      body: body,
      createdAt: DateTime.now(),
      mine: true,
    );
  }

  @override
  Future<void> markRead(String conversationId) async {}
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

final Uint8List _onePixelPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

void main() {
  test('ChatMessage parses attachment payloads from JSON', () {
    final message = ChatMessage.fromJson({
      'id': 'message-1',
      'conversationId': 'conversation-1',
      'senderId': 'client-1',
      'body': 'Voici le devis',
      'createdAt': '2026-12-20T10:00:00Z',
      'attachment': {
        'url': '/uploads/messages/conversation-1/devis.pdf',
        'name': 'devis.pdf',
        'contentType': 'application/pdf',
        'kind': 'PDF',
        'size': 2048,
      },
    }, currentUserId: 'client-1');

    expect(message.mine, isTrue);
    expect(message.body, 'Voici le devis');
    expect(message.attachment, isNotNull);
    expect(message.attachment!.isPdf, isTrue);
    expect(message.attachment!.name, 'devis.pdf');
    expect(message.attachment!.size, 2048);
    expect(message.attachment!.url, '/uploads/messages/conversation-1/devis.pdf');
  });

  test('ChatAttachment previews are readable per kind', () {
    const photo = ChatAttachment(
      url: '/uploads/messages/c/photo.jpg',
      name: 'photo.jpg',
      contentType: 'image/jpeg',
      kind: 'IMAGE',
      size: 10,
    );
    const pdf = ChatAttachment(
      url: '/uploads/messages/c/devis.pdf',
      name: 'devis.pdf',
      contentType: 'application/pdf',
      kind: 'PDF',
      size: 10,
    );
    const file = ChatAttachment(
      url: '/uploads/messages/c/notes.txt',
      name: 'notes.txt',
      contentType: 'text/plain',
      kind: 'FILE',
      size: 10,
    );
    expect(photo.isImage, isTrue);
    expect(photo.preview, '[Photo] photo.jpg');
    expect(pdf.isPdf, isTrue);
    expect(pdf.preview, '[PDF] devis.pdf');
    expect(file.preview, '[Fichier] notes.txt');
  });

  test('ConversationSummary falls back to attachment label when body empty', () {
    final summary = ConversationSummary.fromJson({
      'id': 'conversation-1',
      'salon': {'id': 'salon-1', 'name': 'EBA', 'coverImage': '', 'city': 'Rabat'},
      'client': {'id': 'client-1', 'fullName': 'Sofia'},
      'lastMessage': {
        'body': '',
        'senderId': 'client-1',
        'createdAt': '2026-12-20T10:00:00Z',
        'attachment': {
          'url': '/uploads/messages/conversation-1/photo.jpg',
          'name': 'photo.jpg',
          'contentType': 'image/jpeg',
          'kind': 'IMAGE',
          'size': 1200,
        },
      },
      'updatedAt': '2026-12-20T10:00:00Z',
      'unreadCount': 0,
    });

    expect(summary.lastMessage, '');
    expect(summary.lastAttachment, isNotNull);
    expect(summary.lastMessagePreview, '[Photo] photo.jpg');
  });

  testWidgets('chat renders PDF, video and local image attachments', (
    tester,
  ) async {
    final now = DateTime.now();
    final service = _FakeMessagesService(
      initialMessages: [
        ChatMessage(
          id: 'pdf-1',
          conversationId: 'conversation-1',
          senderId: 'other',
          body: '',
          createdAt: now.subtract(const Duration(minutes: 3)),
          mine: false,
          attachment: const ChatAttachment(
            url: '/uploads/messages/conversation-1/devis.pdf',
            name: 'devis.pdf',
            contentType: 'application/pdf',
            kind: 'PDF',
            size: 2048,
          ),
        ),
        ChatMessage(
          id: 'video-1',
          conversationId: 'conversation-1',
          senderId: 'me',
          body: 'Regarde cette vidéo',
          createdAt: now.subtract(const Duration(minutes: 2)),
          mine: true,
          attachment: const ChatAttachment(
            url: '/uploads/messages/conversation-1/clip.mp4',
            name: 'clip.mp4',
            contentType: 'video/mp4',
            kind: 'VIDEO',
            size: 3145728,
          ),
        ),
        ChatMessage(
          id: 'local-1',
          conversationId: 'conversation-1',
          senderId: 'me',
          body: '',
          createdAt: now.subtract(const Duration(minutes: 1)),
          mine: true,
          pending: true,
          localBytes: _onePixelPng,
          attachment: ChatAttachment(
            url: '',
            name: 'photo.png',
            contentType: 'image/png',
            kind: 'IMAGE',
            size: _onePixelPng.length,
          ),
        ),
      ],
    );
    final realtime = _FakeChatRealtime();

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
    await _settle(tester);

    expect(find.text('Document PDF'), findsOneWidget);
    expect(find.text('devis.pdf · 2 Ko'), findsOneWidget);
    expect(find.text('Vidéo'), findsOneWidget);
    expect(find.text('clip.mp4 · 3.0 Mo'), findsOneWidget);
    expect(find.text('Regarde cette vidéo'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(find.byIcon(Icons.picture_as_pdf_rounded), findsOneWidget);
    expect(find.byIcon(Icons.play_circle_fill_rounded), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await realtime.dispose();
  });

  testWidgets('composer attachment button opens sharing choices', (
    tester,
  ) async {
    final service = _FakeMessagesService();
    final realtime = _FakeChatRealtime();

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
    await _settle(tester);

    expect(find.byKey(const ValueKey('chat-attach')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('chat-attach')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byKey(const ValueKey('attach-photo')), findsOneWidget);
    expect(find.byKey(const ValueKey('attach-video')), findsOneWidget);
    expect(find.byKey(const ValueKey('attach-pdf')), findsOneWidget);
    expect(find.byKey(const ValueKey('attach-file')), findsOneWidget);
    expect(find.text('Photo'), findsOneWidget);
    expect(find.text('Vidéo'), findsOneWidget);
    expect(find.text('PDF'), findsOneWidget);
    expect(find.text('Autre fichier'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await realtime.dispose();
  });
}
