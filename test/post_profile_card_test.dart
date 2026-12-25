import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/models/feed_post.dart';
import 'package:flutter_application_1/pages/feed_home_page.dart';
import 'package:flutter_application_1/state/app_state.dart';
import 'package:flutter_application_1/widgets/post_profile_card.dart';

import 'support/fake_feed_service.dart';
import 'support/fakes.dart';

const _post = FeedPost(
  id: 'post-card',
  mediaUrl: '',
  mediaType: 'IMAGE',
  caption: 'Coupe fraîche et barbe nette.',
  theme: 'barbe',
  salon: FeedSalon(
    id: 'salon-1',
    name: 'Salon Atlas',
    city: 'Casablanca',
    minPrice: 80,
  ),
  author: FeedAuthor(
    id: 'author-1',
    name: 'Karim Barber',
    avatarUrl: '/uploads/avatars/karim.jpg',
  ),
);

Widget _wrap(Widget child) {
  return MaterialApp(
    locale: const Locale('fr'),
    supportedLocales: const [Locale('fr')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Scaffold(backgroundColor: Colors.black, body: child),
  );
}

void main() {
  testWidgets('PostProfileCard keeps the profile info in a glass card', (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpWidget(
      _wrap(
        Center(
          child: SizedBox(
            width: 360,
            child: PostProfileCard(
              post: _post,
              onOpenSalon: () => opened++,
            ),
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('post-profile-card')), findsOneWidget);
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(find.text('Karim Barber'), findsOneWidget);
    expect(find.text('Salon Atlas · Casablanca'), findsOneWidget);
    expect(find.text('Coupe fraîche et barbe nette.'), findsOneWidget);
    expect(find.text('Barbe'), findsOneWidget);
    expect(find.text('dès 80 DH'), findsOneWidget);
    expect(find.text('Pro'), findsOneWidget);
    expect(find.byKey(const ValueKey('post-profile-pro-badge')), findsOneWidget);
    expect(find.byKey(const ValueKey('post-profile-crown')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('post-profile-open')));
    expect(opened, 1);
  });

  testWidgets('PostProfileCard avatar is circular, cover-cropped and glowing', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const Center(
          child: SizedBox(
            width: 360,
            child: PostProfileCard(post: _post, onOpenSalon: _noop),
          ),
        ),
      ),
    );

    expect(find.byType(ClipOval), findsOneWidget);
    final image = tester.widget<CachedNetworkImage>(
      find.byType(CachedNetworkImage),
    );
    expect(image.fit, BoxFit.cover);
    expect(image.width, image.height);

    final avatar = tester.widget<Container>(
      find.byKey(const ValueKey('post-profile-avatar')),
    );
    final decoration = avatar.decoration! as BoxDecoration;
    expect(decoration.shape, BoxShape.circle);
    final ring = decoration.gradient! as LinearGradient;
    expect(
      ring.colors.any((color) => color == const Color(0xFF8B5CF6)),
      isTrue,
    );
    expect(
      ring.colors.any((color) => color == const Color(0xFF4F9DF7)),
      isTrue,
    );
    expect(decoration.boxShadow, isNotEmpty);
  });

  testWidgets('PostProfileCard falls back to initials without a photo', (
    tester,
  ) async {
    const post = FeedPost(
      id: 'post-initials',
      mediaUrl: '',
      mediaType: 'IMAGE',
      salon: FeedSalon(id: 'salon-1', name: 'Salon Atlas', city: 'Casablanca'),
      author: FeedAuthor(id: 'author-1', name: 'Karim Barber'),
    );
    await tester.pumpWidget(
      _wrap(
        const Center(
          child: SizedBox(
            width: 360,
            child: PostProfileCard(post: post, onOpenSalon: _noop),
          ),
        ),
      ),
    );

    expect(find.byType(CachedNetworkImage), findsNothing);
    expect(find.text('KB'), findsOneWidget);
    expect(find.text('Pro'), findsOneWidget);
    // No caption/theme/price: the footer stays out of the layout.
    expect(find.text('dès 80 DH'), findsNothing);
  });

  testWidgets('PostProfileCard fits narrow screens and large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.35;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      _wrap(
        Center(
          child: SizedBox(
            width: 284,
            child: PostProfileCard(post: _post, onOpenSalon: _noop),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Karim Barber'), findsOneWidget);
  });

  testWidgets('the feed renders the premium post profile card', (tester) async {
    appState = AppState(
      auth: LocalAuthService(),
      repository: MockSalonRepository(),
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: FeedHomePage(service: FakeFeedService()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.takeException(), isNull);
    expect(find.byType(PostProfileCard), findsOneWidget);
    expect(find.text('Karim Barber'), findsOneWidget);
    expect(find.text('Salon Atlas · Casablanca'), findsOneWidget);
    expect(find.text('Coupe fraîche et barbe nette.'), findsOneWidget);
    expect(find.text('Barbe'), findsOneWidget);
    expect(find.text('dès 80 DH'), findsOneWidget);
    expect(find.text('Pro'), findsOneWidget);
  });
}

void _noop() {}
