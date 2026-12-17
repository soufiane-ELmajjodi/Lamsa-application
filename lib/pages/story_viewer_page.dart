import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:video_player/video_player.dart';

import '../config/app_config.dart';
import '../l10n/app_text.dart';
import '../models/feed_post.dart';
import '../services/feed_service.dart';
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
  late final List<FeedStoryGroup> _groups = [...widget.groups];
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
    _groupIndex = widget.initialGroup.clamp(0, _groups.length - 1);
    _progress = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _next();
      });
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

  Future<void> _deleteStory() async {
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
    if (confirmed != true) return;
    try {
      await _service.deleteStory(_story.id);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Suppression impossible.')),
        );
      return;
    }
    if (!mounted) return;
    final group = _groups[_groupIndex];
    final remaining = [...group.stories]..removeAt(_storyIndex);
    if (remaining.isEmpty) {
      _groups.removeAt(_groupIndex);
      if (_groups.isEmpty) {
        Navigator.of(context).maybePop();
        return;
      }
      if (_groupIndex >= _groups.length) _groupIndex = _groups.length - 1;
      _storyIndex = 0;
    } else {
      _groups[_groupIndex] = FeedStoryGroup(
        salon: group.salon,
        author: group.author,
        seen: group.seen,
        stories: remaining,
      );
      if (_storyIndex >= remaining.length) _storyIndex = remaining.length - 1;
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
          if (details.localPosition.dx < width * 0.32) {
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
                                Text(
                                  group.salon.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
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
            if (story.caption != null && story.caption!.isNotEmpty)
              Positioned(
                left: 16,
                right: 16,
                bottom: 34,
                child: SafeArea(
                  top: false,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      story.caption!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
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
