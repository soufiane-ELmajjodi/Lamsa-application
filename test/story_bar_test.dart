import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/models/feed_post.dart';
import 'package:flutter_application_1/widgets/story_bar.dart';

void main() {
  testWidgets('story bar shows create actions and story circles', (
    tester,
  ) async {
    var createStory = 0;
    var createPost = 0;
    var opened = -1;
    final group = FeedStoryGroup(
      salon: const FeedSalon(
        id: 'salon-1',
        name: 'Studio Amina',
        city: 'Casablanca',
      ),
      author: const FeedAuthor(id: 'pro-1', name: 'Amina'),
      stories: const [
        FeedStory(
          id: 'story-1',
          mediaUrl: '',
          mediaType: 'IMAGE',
          caption: 'Nouvelle collection',
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          backgroundColor: Colors.black,
          body: StoryBar(
            groups: [group],
            isProvider: true,
            onOpenGroup: (index) => opened = index,
            onCreateStory: () => createStory += 1,
            onCreatePost: () => createPost += 1,
          ),
        ),
      ),
    );

    expect(find.text('Story'), findsOneWidget);
    expect(find.text('Post'), findsOneWidget);
    expect(find.text('Studio Amina'), findsOneWidget);

    await tester.tap(find.text('Story'));
    await tester.tap(find.text('Post'));
    await tester.tap(find.text('Studio Amina'));
    expect(createStory, 1);
    expect(createPost, 1);
    expect(opened, 0);
  });
}
