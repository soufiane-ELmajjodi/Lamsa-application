import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/models/feed_post.dart';
import 'package:flutter_application_1/pages/story_viewer_page.dart';
import 'package:flutter_application_1/services/feed_service.dart';

class _FakeStoryFeedService extends FeedService {
  final List<({String storyId, bool liked})> likeCalls = [];
  final List<String> viewedCalls = [];
  final List<String> viewerCalls = [];

  @override
  Future<void> markStoryViewed(String storyId) async {
    viewedCalls.add(storyId);
  }

  @override
  Future<({bool liked, int likeCount})> setStoryLike(
    String storyId,
    bool liked,
  ) async {
    likeCalls.add((storyId: storyId, liked: liked));
    return (liked: liked, likeCount: liked ? 3 : 2);
  }

  @override
  Future<StoryViewersResult> storyViewers(String storyId) async {
    viewerCalls.add(storyId);
    return StoryViewersResult(
      storyId: storyId,
      viewCount: 2,
      likeCount: 3,
      viewers: [
        StoryViewer(
          user: const FeedAuthor(id: 'viewer-1', name: 'Amina'),
          viewedAt: DateTime.now().subtract(const Duration(minutes: 3)),
        ),
        StoryViewer(
          user: const FeedAuthor(id: 'viewer-2', name: 'Youssef'),
          viewedAt: DateTime.now().subtract(const Duration(minutes: 1)),
        ),
      ],
    );
  }
}

FeedStoryGroup _group(List<FeedStory> stories) => FeedStoryGroup(
  salon: const FeedSalon(id: 'salon-1', name: 'Mohamed Barber Salon', city: 'Casablanca'),
  author: const FeedAuthor(id: 'owner-1', name: 'Mohamed'),
  stories: stories,
);

FeedStory _story({
  String id = 'story-1',
  String? caption,
  bool isOwn = false,
  bool liked = false,
  int likeCount = 2,
  int viewCount = 0,
  DateTime? expiresAt,
}) => FeedStory(
  id: id,
  mediaUrl: '/uploads/stories/salon-1/media.jpg',
  mediaType: 'IMAGE',
  caption: caption,
  createdAt: DateTime.now(),
  expiresAt: expiresAt ?? DateTime.now().add(const Duration(hours: 20)),
  isOwn: isOwn,
  liked: liked,
  likeCount: likeCount,
  viewCount: viewCount,
);

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  test('FeedStory parses likes and viewer result JSON', () {
    final story = FeedStory.fromJson({
      'id': 'story-1',
      'mediaUrl': '/uploads/stories/s/photo.jpg',
      'mediaType': 'IMAGE',
      'viewed': true,
      'isOwn': false,
      'viewCount': 4,
      'liked': true,
      'likeCount': 7,
    });
    expect(story.viewed, isTrue);
    expect(story.viewCount, 4);
    expect(story.liked, isTrue);
    expect(story.likeCount, 7);
    expect(story.copyWith(liked: false, likeCount: 6).liked, isFalse);

    final result = StoryViewersResult.fromJson({
      'storyId': 'story-1',
      'viewCount': 2,
      'likeCount': 1,
      'viewers': [
        {
          'user': {'id': 'client-1', 'fullName': 'Sofia', 'avatarUrl': null},
          'viewedAt': '2026-12-20T10:00:00.000Z',
        },
      ],
    });
    expect(result.viewCount, 2);
    expect(result.likeCount, 1);
    expect(result.viewers.single.user.name, 'Sofia');
    expect(result.viewers.single.viewedAt, isNotNull);
  });

  testWidgets('heart toggles a story like optimistically', (tester) async {
    final service = _FakeStoryFeedService();

    await tester.pumpWidget(
      MaterialApp(
        home: StoryViewerPage(
          groups: [_group([_story(caption: 'Nouvelle coupe', likeCount: 2)])],
          service: service,
        ),
      ),
    );
    await _settle(tester);

    expect(find.byKey(const ValueKey('story-like')), findsOneWidget);
    expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);
    expect(find.byIcon(Icons.favorite_rounded), findsNothing);
    expect(find.text('2'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('story-like')));
    await _settle(tester);

    expect(service.likeCalls, [(storyId: 'story-1', liked: true)]);
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
    expect(find.text('3'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('story-like')));
    await _settle(tester);

    expect(service.likeCalls.last, (storyId: 'story-1', liked: false));
    expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);
    expect(find.text('2'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('own story shows unique views and opens the viewer list', (
    tester,
  ) async {
    final service = _FakeStoryFeedService();

    await tester.pumpWidget(
      MaterialApp(
        home: StoryViewerPage(
          groups: [
            _group([
              _story(isOwn: true, viewCount: 4, likeCount: 3),
            ]),
          ],
          service: service,
        ),
      ),
    );
    await _settle(tester);

    // No like button on your own story; eye count + viewer list instead.
    expect(find.byKey(const ValueKey('story-like')), findsNothing);
    expect(find.byKey(const ValueKey('story-viewers-open')), findsOneWidget);
    expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('story-viewers-open')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(service.viewerCalls, ['story-1']);
    expect(find.text('Spectateurs'), findsOneWidget);
    expect(find.text('2 vues'), findsOneWidget);
    expect(find.text('3 likes'), findsOneWidget);
    expect(find.byKey(const ValueKey('story-viewer-viewer-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('story-viewer-viewer-2')), findsOneWidget);
    expect(find.text('Amina'), findsOneWidget);
    expect(find.text('Youssef'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('expired stories are skipped automatically', (tester) async {
    final service = _FakeStoryFeedService();
    final now = DateTime.now();

    await tester.pumpWidget(
      MaterialApp(
        home: StoryViewerPage(
          groups: [
            _group([
              _story(
                id: 'old-story',
                caption: 'Ancienne story',
                expiresAt: now.subtract(const Duration(minutes: 1)),
              ),
              _story(
                id: 'new-story',
                caption: 'Nouvelle story',
                expiresAt: now.add(const Duration(hours: 23)),
              ),
            ]),
          ],
          service: service,
        ),
      ),
    );
    await _settle(tester);

    expect(find.text('Nouvelle story'), findsOneWidget);
    expect(find.text('Ancienne story'), findsNothing);
    expect(service.viewedCalls, ['new-story']);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
