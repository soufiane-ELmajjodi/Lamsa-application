import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/models/message.dart';
import 'package:flutter_application_1/pages/conversations_page.dart';
import 'package:flutter_application_1/pages/favorites_page.dart';
import 'package:flutter_application_1/pages/feed_home_page.dart';
import 'package:flutter_application_1/pages/profile_page.dart';
import 'package:flutter_application_1/services/chat_realtime_service.dart';
import 'package:flutter_application_1/services/favorites_service.dart';
import 'package:flutter_application_1/services/messages_service.dart';
import 'package:flutter_application_1/state/app_state.dart';
import 'package:flutter_application_1/state/favorites_inbox.dart';
import 'package:flutter_application_1/state/messages_inbox.dart';
import 'package:flutter_application_1/state/notifications_inbox.dart';
import 'package:flutter_application_1/widgets/header_actions.dart';

import 'support/fake_feed_service.dart';
import 'support/fakes.dart';

class _FakeRealtime implements ChatRealtime {
  final _events = StreamController<ChatEvent>.broadcast();
  bool started = false;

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
  void sendRead(String conversationId) {}

  void emit(ChatEvent event) => _events.add(event);

  Future<void> dispose() => _events.close();
}

class _FakeFavoritesService extends FavoritesService {
  int unseen = 0;
  int unseenCalls = 0;
  int markSeenCalls = 0;

  @override
  Future<int> unseenCount() async {
    unseenCalls++;
    return unseen;
  }

  @override
  Future<int> markSeen() async {
    markSeenCalls++;
    unseen = 0;
    return 0;
  }
}

class _FakeMessagesService extends MessagesService {
  int unread = 0;
  int unreadCalls = 0;
  List<ConversationSummary> items = const [];

  @override
  Future<int> unreadCount() async {
    unreadCalls++;
    return unread;
  }

  @override
  Future<List<ConversationSummary>> conversations() async => items;
}

Finder _headerButton(HeaderGlyphKind kind) => find.byWidgetPredicate(
  (widget) => widget is HeaderGlassButton && widget.kind == kind,
);

Widget _app(Widget home) => MaterialApp(
  locale: const Locale('fr'),
  supportedLocales: const [Locale('fr')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: home,
);

void main() {
  setUp(() {
    notificationsInbox.updateUnreadCount(0);
    messagesInbox.updateUnreadCount(0);
    favoritesInbox.updateUnreadCount(0);
    appState = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );
  });

  tearDown(() {
    notificationsInbox.updateUnreadCount(0);
    messagesInbox.updateUnreadCount(0);
    favoritesInbox.updateUnreadCount(0);
  });

  test('FavoritesInbox syncs with the API, socket events and markSeen', () async {
    final service = _FakeFavoritesService()..unseen = 3;
    final realtime = _FakeRealtime();
    final inbox = FavoritesInbox(
      service: service,
      realtime: realtime,
      isAuthenticated: () => true,
    );
    addTearDown(() async {
      inbox.dispose();
      await realtime.dispose();
    });

    inbox.start();
    await Future<void>.delayed(Duration.zero);
    expect(service.unseenCalls, 1);
    expect(inbox.unreadCount, 3);

    realtime.emit(const FavoritesUnseenEvent(unseenCount: 1, total: 4));
    await Future<void>.delayed(Duration.zero);
    expect(inbox.unreadCount, 1);
    expect(inbox.total, 4);

    // Reconnecting backfills from the API.
    service.unseen = 2;
    realtime.emit(const ChatConnectionEvent(true));
    await Future<void>.delayed(Duration.zero);
    expect(inbox.unreadCount, 2);

    await inbox.markSeen();
    expect(service.markSeenCalls, 1);
    expect(inbox.unreadCount, 0);

    inbox.stop();
    expect(inbox.unreadCount, 0);
  });

  test('MessagesInbox syncs with the API and realtime socket events', () async {
    final service = _FakeMessagesService()..unread = 7;
    final realtime = _FakeRealtime();
    final inbox = MessagesInbox(
      service: service,
      realtime: realtime,
      isAuthenticated: () => true,
    );
    addTearDown(() async {
      inbox.dispose();
      await realtime.dispose();
    });

    inbox.start();
    await Future<void>.delayed(Duration.zero);
    expect(service.unreadCalls, 1);
    expect(inbox.unreadCount, 7);

    realtime.emit(
      const MessagesUnreadEvent(unreadCount: 3, conversationId: 'c1'),
    );
    await Future<void>.delayed(Duration.zero);
    expect(inbox.unreadCount, 3);

    service.unread = 4;
    realtime.emit(
      ChatMessageEvent(
        ChatMessage(
          id: 'm1',
          conversationId: 'c1',
          senderId: 'other',
          body: 'Salut',
          createdAt: DateTime.now(),
          mine: false,
        ),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(inbox.unreadCount, 4);

    realtime.emit(const MessagesUnreadEvent(unreadCount: 0));
    await Future<void>.delayed(Duration.zero);
    expect(inbox.unreadCount, 0);

    // Reconnecting backfills from the API.
    service.unread = 2;
    realtime.emit(const ChatConnectionEvent(true));
    await Future<void>.delayed(Duration.zero);
    expect(inbox.unreadCount, 2);

    inbox.stop();
    expect(inbox.unreadCount, 0);
  });

  testWidgets('header icons show notification and message badges', (
    tester,
  ) async {
    notificationsInbox.updateUnreadCount(5);
    messagesInbox.updateUnreadCount(2);
    favoritesInbox.updateUnreadCount(4);
    await tester.pumpWidget(
      _app(FeedHomePage(service: FakeFeedService())),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      tester.widget<HeaderGlassButton>(_headerButton(HeaderGlyphKind.bell))
          .badgeCount,
      5,
    );
    expect(
      tester.widget<HeaderGlassButton>(_headerButton(HeaderGlyphKind.message))
          .badgeCount,
      2,
    );
    expect(
      find.descendant(
        of: _headerButton(HeaderGlyphKind.bell),
        matching: find.text('5'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _headerButton(HeaderGlyphKind.message),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );
    expect(
      tester.widget<HeaderGlassButton>(_headerButton(HeaderGlyphKind.favorite))
          .badgeCount,
      4,
    );
    expect(
      find.descendant(
        of: _headerButton(HeaderGlyphKind.favorite),
        matching: find.text('4'),
      ),
      findsOneWidget,
    );

    // Reaching zero hides every badge.
    notificationsInbox.updateUnreadCount(0);
    messagesInbox.updateUnreadCount(0);
    favoritesInbox.updateUnreadCount(0);
    await tester.pump();
    expect(
      tester.widget<HeaderGlassButton>(_headerButton(HeaderGlyphKind.bell))
          .badgeCount,
      0,
    );
    expect(
      tester.widget<HeaderGlassButton>(_headerButton(HeaderGlyphKind.message))
          .badgeCount,
      0,
    );
    expect(
      tester.widget<HeaderGlassButton>(_headerButton(HeaderGlyphKind.favorite))
          .badgeCount,
      0,
    );
    expect(
      find.descendant(
        of: _headerButton(HeaderGlyphKind.message),
        matching: find.byType(Text),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: _headerButton(HeaderGlyphKind.favorite),
        matching: find.byType(Text),
      ),
      findsNothing,
    );
  });

  testWidgets('profile rows show and hide the message unread badge', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await appState.signUp('Badge Client', 'badge@lamsa.test', 'Password1');
      await appState.verifyEmail(
        email: 'badge@lamsa.test',
        code: LocalAuthService.verificationCode,
      );
    });
    messagesInbox.updateUnreadCount(4);
    notificationsInbox.updateUnreadCount(3);
    favoritesInbox.updateUnreadCount(6);

    await tester.pumpWidget(const LamsaApp(home: ProfilePage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Mes messages'),
      200,
      scrollable: list,
    );
    await tester.pump();
    expect(find.text('4'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('6'), findsOneWidget);

    messagesInbox.updateUnreadCount(0);
    favoritesInbox.updateUnreadCount(0);
    await tester.pump();
    expect(find.text('4'), findsNothing);
    expect(find.text('6'), findsNothing);
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('conversations list keeps the global message badge in sync', (
    tester,
  ) async {
    final now = DateTime.now();
    final service = _FakeMessagesService()
      ..items = [
        ConversationSummary(
          id: 'c1',
          salonId: 's1',
          salonName: 'EBA',
          salonCover: '',
          city: 'Casablanca',
          clientId: 'me',
          clientName: 'Sofia',
          updatedAt: now,
          unreadCount: 2,
          lastMessage: 'Bonjour',
          lastMessageSenderId: 'other',
        ),
        ConversationSummary(
          id: 'c2',
          salonId: 's2',
          salonName: 'Atlas',
          salonCover: '',
          city: 'Rabat',
          clientId: 'me',
          clientName: 'Sofia',
          updatedAt: now,
          unreadCount: 1,
          lastMessage: 'Vous êtes ouvert ?',
          lastMessageSenderId: 'other',
        ),
      ];
    final realtime = _FakeRealtime();
    final inbox = MessagesInbox(
      service: service,
      realtime: realtime,
      isAuthenticated: () => true,
    );
    addTearDown(() async {
      inbox.dispose();
      await realtime.dispose();
    });

    await tester.pumpWidget(
      _app(
        ConversationsPage(service: service, realtime: realtime, inbox: inbox),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(inbox.unreadCount, 3);
    expect(find.text('3 non lus'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('viewing the favorites page clears the heart badge', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await appState.signUp('Fav Client', 'fav@lamsa.test', 'Password1');
      await appState.verifyEmail(
        email: 'fav@lamsa.test',
        code: LocalAuthService.verificationCode,
      );
    });
    final service = _FakeFavoritesService()..unseen = 2;
    final realtime = _FakeRealtime();
    final inbox = FavoritesInbox(
      service: service,
      realtime: realtime,
      isAuthenticated: () => true,
    );
    inbox.updateUnreadCount(2);
    addTearDown(() async {
      inbox.dispose();
      await realtime.dispose();
    });

    // Offstage inside the tab shell: consulting has not happened yet.
    await tester.pumpWidget(
      _app(FavoritesPage(active: false, inbox: inbox)),
    );
    await tester.pump();
    expect(service.markSeenCalls, 0);
    expect(inbox.unreadCount, 2);

    // Becoming the active tab marks favorites as consulted.
    await tester.pumpWidget(
      _app(FavoritesPage(active: true, inbox: inbox)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(service.markSeenCalls, 1);
    expect(inbox.unreadCount, 0);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
