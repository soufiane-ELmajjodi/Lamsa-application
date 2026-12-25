import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/material.dart' as material;
import 'package:video_player/video_player.dart';

import '../config/app_config.dart';
import '../l10n/app_text.dart';
import '../models/feed_post.dart';
import '../services/api_client.dart';
import '../services/feed_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/premium_widgets.dart';

/// Full-screen Instagram-style story viewer with auto-advancing progress bars.
class StoryViewerPage extends StatefulWidget {
  const StoryViewerPage({
    super.key,
    required this.groups,
    this.initialGroup = 0,
    this.service,
  });

  final List<FeedStoryGroup> groups;
  final int initialGroup;
  final FeedService? service;

  @override
  State<StoryViewerPage> createState() => _StoryViewerPageState();
}

class _StoryViewerPageState extends State<StoryViewerPage>
    with SingleTickerProviderStateMixin {
  late final FeedService _service = widget.service ?? FeedService();
  late final AnimationController _progress;
  late final List<FeedStoryGroup> _groups;
  int _groupIndex = 0;
  int _storyIndex = 0;
  VideoPlayerController? _video;
  bool _videoReady = false;
  bool _advancing = false;

  FeedStoryGroup get _group => _groups[_groupIndex];
  FeedStory get _story => _group.stories[_storyIndex];

  @override
  void initState() {
    super.initState();
    // Drop stories whose 24h lifetime elapsed since the feed was loaded.
    _groups = [
      for (final group in widget.groups)
        if (group.stories.any((story) => !story.isExpired))
          FeedStoryGroup(
            salon: group.salon,
            author: group.author,
            seen: group.seen,
            stories: [
              for (final story in group.stories)
                if (!story.isExpired) story,
            ],
          ),
    ];
    _progress = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _next();
      });
    if (_groups.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).maybePop();
      });
      return;
    }
    _groupIndex = widget.initialGroup.clamp(0, _groups.length - 1);
    _showCurrent();
  }

  @override
  void dispose() {
    _progress.dispose();
    _video?.dispose();
    super.dispose();
  }

  Future<void> _showCurrent() async {
    if (_groups.isEmpty) return;
    _advancing = false;
    if (_story.isExpired) {
      _next();
      return;
    }
    _video?.removeListener(_noop);
    await _video?.dispose();
    _video = null;
    _videoReady = false;
    if (mounted) setState(() {});
    final story = _story;
    unawaited(_service.markStoryViewed(story.id).catchError((_) {}));
    _progress
      ..stop()
      ..reset();

    if (story.isVideo) {
      final controller = VideoPlayerController.networkUrl(
        Uri.parse(AppConfig.mediaUrl(story.mediaUrl)),
      );
      _video = controller;
      _progress.duration = const Duration(seconds: 15);
      _progress.forward();
      try {
        await controller.initialize();
        if (!mounted || _video != controller) return;
        controller.setLooping(false);
        await controller.play();
        _progress.duration = controller.value.duration > Duration.zero
            ? controller.value.duration
            : const Duration(seconds: 15);
        _progress.forward(from: 0);
        setState(() => _videoReady = true);
      } catch (_) {
        if (!mounted || _video != controller) return;
        setState(() => _videoReady = false);
      }
    } else {
      _progress.duration = const Duration(seconds: 5);
      _progress.forward();
    }
  }

  void _noop() {}

  void _next() {
    if (_advancing) return;
    _advancing = true;
    if (_storyIndex + 1 < _group.stories.length) {
      _storyIndex += 1;
      _showCurrent();
      return;
    }
    if (_groupIndex + 1 < _groups.length) {
      _groupIndex += 1;
      _storyIndex = 0;
      _showCurrent();
      return;
    }
    Navigator.of(context).maybePop();
  }

  void _previous() {
    if (_storyIndex > 0) {
      _storyIndex -= 1;
      _showCurrent();
      return;
    }
    if (_groupIndex > 0) {
      _groupIndex -= 1;
      _storyIndex = _groups[_groupIndex].stories.length - 1;
      _showCurrent();
    }
  }

  void _updateStory(String storyId, FeedStory Function(FeedStory) update) {
    for (var groupIndex = 0; groupIndex < _groups.length; groupIndex++) {
      final group = _groups[groupIndex];
      final storyIndex = group.stories.indexWhere(
        (story) => story.id == storyId,
      );
      if (storyIndex < 0) continue;
      final stories = [...group.stories];
      stories[storyIndex] = update(stories[storyIndex]);
      _groups[groupIndex] = FeedStoryGroup(
        salon: group.salon,
        author: group.author,
        seen: group.seen,
        stories: stories,
      );
      if (mounted) setState(() {});
      return;
    }
  }

  Future<void> _toggleLike(FeedStory story) async {
    final storyId = story.id;
    final nextLiked = !story.liked;
    final optimisticCount = math.max(
      0,
      story.likeCount + (nextLiked ? 1 : -1),
    );
    _updateStory(
      storyId,
      (item) => item.copyWith(liked: nextLiked, likeCount: optimisticCount),
    );
    try {
      final result = await _service.setStoryLike(storyId, nextLiked);
      if (!mounted) return;
      _updateStory(
        storyId,
        (item) => item.copyWith(liked: result.liked, likeCount: result.likeCount),
      );
    } catch (_) {
      if (!mounted) return;
      _updateStory(
        storyId,
        (item) =>
            item.copyWith(liked: story.liked, likeCount: story.likeCount),
      );
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Impossible d’enregistrer ce like. Réessayez.'),
          ),
        );
    }
  }

  Future<void> _openStoryViewers(FeedStory story) async {
    final storyId = story.id;
    _progress.stop();
    _video?.pause();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _StoryViewersSheet(
        storyId: storyId,
        service: _service,
        onResult: (result) {
          _updateStory(
            storyId,
            (item) => item.copyWith(
              viewCount: result.viewCount,
              likeCount: result.likeCount,
            ),
          );
        },
      ),
    );
    if (!mounted) return;
    if (_groups.isEmpty || _story.id != storyId) return;
    // Resume playback where it was paused while the sheet was open.
    _video?.play();
    if (!_progress.isCompleted) _progress.forward();
  }

  Future<void> _deleteStory() async {
    // Capture the target before any await: auto-advance must not change which
    // story is deleted or removed locally while the dialog/request runs.
    final groupIndex = _groupIndex;
    final storyIndex = _storyIndex;
    final storyId = _groups[groupIndex].stories[storyIndex].id;
    _progress.stop();
    _video?.pause();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer cette story ?'),
        content: const Text('Elle ne sera plus visible par vos clients.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (confirmed != true) {
      _video?.play();
      _progress.forward();
      return;
    }
    try {
      await _service.deleteStory(storyId);
    } catch (_) {
      if (!mounted) return;
      _video?.play();
      _progress.forward();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Suppression impossible.')),
        );
      return;
    }
    if (!mounted) return;
    if (groupIndex >= _groups.length) return;
    final group = _groups[groupIndex];
    if (storyIndex >= group.stories.length) return;
    final remaining = [...group.stories]..removeAt(storyIndex);
    if (remaining.isEmpty) {
      _groups.removeAt(groupIndex);
      if (_groups.isEmpty) {
        Navigator.of(context).maybePop();
        return;
      }
      if (_groupIndex >= _groups.length) {
        _groupIndex = _groups.length - 1;
      } else if (_groupIndex > groupIndex) {
        _groupIndex -= 1;
      }
      _storyIndex = 0;
    } else {
      _groups[groupIndex] = FeedStoryGroup(
        salon: group.salon,
        author: group.author,
        seen: group.seen,
        stories: remaining,
      );
      if (groupIndex == _groupIndex && _storyIndex >= remaining.length) {
        _storyIndex = remaining.length - 1;
      }
    }
    _showCurrent();
  }

  @override
  Widget build(BuildContext context) {
    if (_groups.isEmpty) {
      return const Scaffold(backgroundColor: Colors.black);
    }
    final story = _story;
    final group = _group;
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) {
          final width = MediaQuery.sizeOf(context).width;
          final rtl = Directionality.of(context) == TextDirection.rtl;
          final dx = details.localPosition.dx;
          // In RTL the "previous" side is the right edge.
          final previousZone = rtl ? dx > width * 0.68 : dx < width * 0.32;
          if (previousZone) {
            _previous();
          } else {
            _next();
          }
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(
              color: Colors.black,
              child: story.isVideo
                  ? _buildVideo()
                  : CachedNetworkImage(
                      imageUrl: AppConfig.mediaUrl(story.mediaUrl),
                      fit: BoxFit.contain,
                      placeholder: (_, _) => const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      ),
                      errorWidget: (_, _, _) => const Center(
                        child: Icon(
                          Icons.broken_image_outlined,
                          color: Colors.white54,
                          size: 48,
                        ),
                      ),
                    ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xAA000000),
                      Color(0x00000000),
                      Color(0x00000000),
                      Color(0xCC000000),
                    ],
                    stops: [0, 0.2, 0.62, 1],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Column(
                    children: [
                      _ProgressBars(
                        count: group.stories.length,
                        current: _storyIndex,
                        progress: _progress,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          AppAvatar(
                            label: group.salon.name.isEmpty
                                ? '?'
                                : group.salon.name[0].toUpperCase(),
                            imageUrl: group.salon.coverImage,
                            size: 36,
                            ring: true,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                material.Text(
                                  group.salon.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const material.TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  [
                                        group.salon.city,
                                        if (story.createdAt != null)
                                          _ago(story.createdAt!),
                                      ]
                                      .where((item) => item.isNotEmpty)
                                      .join(' · '),
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (story.isOwn) ...[
                            Semantics(
                              button: true,
                              label:
                                  'Voir les spectateurs (${story.viewCount})',
                              child: GestureDetector(
                                key: const ValueKey('story-viewers-open'),
                                behavior: HitTestBehavior.opaque,
                                onTap: () => _openStoryViewers(story),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.35),
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.visibility_outlined,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${story.viewCount}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                          ],
                          if (story.isOwn)
                            IconButton(
                              tooltip: 'Supprimer la story',
                              onPressed: _deleteStory,
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: Colors.white,
                              ),
                            ),
                          IconButton(
                            tooltip: 'Fermer',
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if ((story.caption != null && story.caption!.isNotEmpty) ||
                !story.isOwn)
              Positioned(
                left: 16,
                right: 16,
                bottom: 24,
                child: SafeArea(
                  top: false,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: story.caption != null &&
                                story.caption!.isNotEmpty
                            ? Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: material.Text(
                                  story.caption!,
                                  style: const material.TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    height: 1.35,
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                      if (!story.isOwn) ...[
                        if (story.caption != null &&
                            story.caption!.isNotEmpty)
                          const SizedBox(width: 12),
                        _StoryLikeButton(
                          story: story,
                          onTap: () => _toggleLike(story),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildVideo() {
    final video = _video;
    if (video == null || !_videoReady) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }
    return Center(
      child: AspectRatio(
        aspectRatio: video.value.aspectRatio == 0
            ? 9 / 16
            : video.value.aspectRatio,
        child: VideoPlayer(video),
      ),
    );
  }

  String _ago(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 1) return 'à l’instant';
    if (diff.inMinutes < 60) return 'il y a ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'il y a ${diff.inHours} h';
    return Formatters.shortDate(date);
  }
}

class _ProgressBars extends StatelessWidget {
  const _ProgressBars({
    required this.count,
    required this.current,
    required this.progress,
  });

  final int count;
  final int current;
  final Animation<double> progress;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: progress,
      builder: (context, _) => Row(
        children: [
          for (var index = 0; index < count; index++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: index < current
                        ? 1
                        : index == current
                        ? progress.value
                        : 0,
                    minHeight: 3,
                    backgroundColor: Colors.white.withValues(alpha: 0.28),
                    color: Colors.white,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}


class _StoryLikeButton extends StatelessWidget {
  const _StoryLikeButton({required this.story, required this.onTap});

  final FeedStory story;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: story.liked,
      label: story.liked ? 'Retirer le like' : 'Aimer la story',
      child: GestureDetector(
        key: const ValueKey('story-like'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.35),
                shape: BoxShape.circle,
              ),
              child: Icon(
                story.liked
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: story.liked ? const Color(0xFFFF3B5C) : Colors.white,
                size: 26,
              ),
            ),
            if (story.likeCount > 0) ...[
              const SizedBox(height: 4),
              Text(
                '${story.likeCount}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StoryViewersSheet extends StatefulWidget {
  const _StoryViewersSheet({
    required this.storyId,
    required this.service,
    required this.onResult,
  });

  final String storyId;
  final FeedService service;
  final ValueChanged<StoryViewersResult> onResult;

  @override
  State<_StoryViewersSheet> createState() => _StoryViewersSheetState();
}

class _StoryViewersSheetState extends State<_StoryViewersSheet> {
  StoryViewersResult? _result;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.service.storyViewers(widget.storyId);
      if (!mounted) return;
      setState(() {
        _result = result;
        _loading = false;
      });
      widget.onResult(result);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Impossible de charger les spectateurs.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final result = _result;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.62;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Spectateurs',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontSize: 20),
                    ),
                  ),
                  if (result != null) ...[
                    Icon(
                      Icons.visibility_outlined,
                      size: 16,
                      color: palette.muted,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      result.viewCount == 1
                          ? '1 vue'
                          : '${result.viewCount} vues',
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
              if (result != null && result.likeCount > 0) ...[
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(
                      Icons.favorite_rounded,
                      size: 14,
                      color: Color(0xFFFF3B5C),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      result.likeCount == 1
                          ? '1 like'
                          : '${result.likeCount} likes',
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 36),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Column(
                    children: [
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _load,
                        child: const Text('Réessayer'),
                      ),
                    ],
                  ),
                )
              else if (result == null || result.viewers.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(
                          Icons.visibility_off_outlined,
                          color: palette.muted,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Aucune vue pour le moment.',
                          style: TextStyle(color: palette.muted),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: result.viewers.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final viewer = result.viewers[index];
                      final name = viewer.user.name.isEmpty
                          ? 'Utilisateur'
                          : viewer.user.name;
                      return Row(
                        key: ValueKey('story-viewer-${viewer.user.id}'),
                        children: [
                          AppAvatar(
                            label: Formatters.initials(name),
                            imageUrl: viewer.user.avatarUrl,
                            size: 38,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: material.Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const material.TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (viewer.viewedAt != null)
                            Text(
                              _viewedAgo(viewer.viewedAt!),
                              style: TextStyle(
                                color: palette.muted,
                                fontSize: 10,
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _viewedAgo(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 1) return 'à l’instant';
    if (diff.inMinutes < 60) return 'il y a ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'il y a ${diff.inHours} h';
    return Formatters.shortDate(date);
  }
}
