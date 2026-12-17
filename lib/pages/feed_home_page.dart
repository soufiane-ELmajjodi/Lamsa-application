import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:video_player/video_player.dart';

import '../config/app_config.dart';
import '../l10n/app_text.dart';
import '../models/feed_post.dart';
import '../models/subscription.dart';
import '../services/feed_service.dart';
import '../services/owner_service.dart';
import '../services/subscriptions_service.dart';
import '../state/app_state.dart';
import '../state/notifications_inbox.dart';
import '../theme/app_theme.dart';
import '../widgets/app_logo.dart';
import '../widgets/header_actions.dart';
import '../widgets/premium_widgets.dart';
import '../widgets/story_bar.dart';
import 'notifications_page.dart';
import 'publish_post_page.dart';
import 'salon_detail_page.dart';
import 'story_composer_page.dart';
import 'story_viewer_page.dart';

/// Immersive vertical discovery feed (photos + videos) with likes, comments
/// and a direct booking action.
class FeedHomePage extends StatefulWidget {
  const FeedHomePage({
    super.key,
    this.onOpenSearch,
    this.onOpenFavorites,
    this.onOpenMessages,
    this.service,
  });

  final VoidCallback? onOpenSearch;
  final VoidCallback? onOpenFavorites;
  final VoidCallback? onOpenMessages;

  final FeedService? service;

  @override
  State<FeedHomePage> createState() => _FeedHomePageState();
}

class _FeedHomePageState extends State<FeedHomePage>
    with WidgetsBindingObserver {
  static const _pageSize = 8;

  late final FeedService _service;
  final _pageController = PageController();

  List<FeedPost> _posts = const [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;
  String? _theme;
  int _page = 1;
  int _current = 0;
  VideoPlayerController? _video;
  bool _videoReady = false;
  bool _videoMuted = true;
  List<FeedStoryGroup> _storyGroups = const [];
  List<OwnerSalon>? _providerSalons;
  ProfessionalSubscription? _subscription;
  bool _ownerContextLoading = false;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? FeedService();
    _load();
    _loadStories();
  }

  Future<void> _loadStories() async {
    try {
      final groups = await _service.loadStories();
      if (!mounted) return;
      setState(() => _storyGroups = groups);
    } catch (_) {
      // Stories are an enhancement; the feed keeps working without them.
    }
  }

  Future<void> _refreshAll() async {
    await Future.wait([_load(), _loadStories()]);
  }

  @override
  void dispose() {
    _video?.dispose();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _load({bool refresh = true}) async {
    if (refresh) {
      setState(() {
        _loading = true;
        _error = null;
        _page = 1;
        _hasMore = true;
      });
    }
    try {
      final items = await _service.loadFeed(
        theme: _theme,
        city: appState.selectedCity,
        page: _page,
        limit: _pageSize,
      );
      if (!mounted) return;
      setState(() {
        _posts = refresh ? items : [..._posts, ...items];
        _loading = false;
        _hasMore = items.length >= _pageSize;
        _current = 0;
      });
      _activateVideo(0);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$error';
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore || _loading) return;
    _loadingMore = true;
    final next = _page + 1;
    try {
      final items = await _service.loadFeed(
        theme: _theme,
        city: appState.selectedCity,
        page: next,
        limit: _pageSize,
      );
      if (!mounted) return;
      setState(() {
        _page = next;
        _posts = [..._posts, ...items];
        _hasMore = items.length >= _pageSize;
        _loadingMore = false;
      });
    } catch (_) {
      if (mounted) _loadingMore = false;
    }
  }

  void _activateVideo(int index) {
    _video?.dispose();
    _video = null;
    _videoReady = false;
    if (index < 0 || index >= _posts.length) {
      if (mounted) setState(() {});
      return;
    }
    final post = _posts[index];
    if (!post.isVideo) {
      if (mounted) setState(() {});
      return;
    }
    final controller = VideoPlayerController.networkUrl(
      Uri.parse(AppConfig.mediaUrl(post.mediaUrl)),
    );
    _video = controller;
    controller
        .initialize()
        .then((_) {
          if (!mounted || _video != controller) return;
          controller
            ..setLooping(true)
            ..setVolume(_videoMuted ? 0 : 1)
            ..play();
          setState(() => _videoReady = true);
        })
        .catchError((_) {
          if (mounted && _video == controller) {
            setState(() => _videoReady = false);
          }
        });
    setState(() {});
  }

  void _toggleVideo() {
    final video = _video;
    if (video == null || !_videoReady) return;
    if (video.value.isPlaying) {
      video.pause();
    } else {
      video.play();
    }
    setState(() {});
  }

  void _toggleMute() {
    final video = _video;
    _videoMuted = !_videoMuted;
    if (video != null) {
      video.setVolume(_videoMuted ? 0 : 1);
    }
    setState(() {});
  }

  Future<void> _openSalon(FeedPost post) async {
    _video?.pause();
    var salon = appState.salonById(post.salon.id);
    salon ??= await appState.ensureSalonDetail(post.salon.id);
    if (!mounted) return;
    if (salon == null) {
      _snack('Ce salon n’est plus disponible.');
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            SalonDetailPage(salon: salon!, heroTag: 'feed-${post.id}'),
      ),
    );
    if (mounted) _video?.play();
  }

  Future<void> _prepareOwnerContext() async {
    if (_ownerContextLoading) return;
    _ownerContextLoading = true;
    try {
      _providerSalons ??= await ApiOwnerService().mySalons();
      if (_subscription == null) {
        try {
          _subscription =
              (await ApiSubscriptionsService().mySubscription()).subscription;
        } catch (_) {
          // The API still enforces video permissions.
        }
      }
    } catch (_) {
      _providerSalons ??= const [];
    } finally {
      _ownerContextLoading = false;
    }
  }

  Future<OwnerSalon?> _chooseSalon() async {
    await _prepareOwnerContext();
    if (!mounted) return null;
    final salons = _providerSalons ?? const <OwnerSalon>[];
    if (salons.isEmpty) {
      _snack(
        'Créez d’abord votre établissement depuis l’espace professionnel.',
      );
      return null;
    }
    if (salons.length == 1) return salons.first;
    return showModalBottomSheet<OwnerSalon>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Text(
              'Publier pour quel établissement ?',
              style: Theme.of(sheetContext).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            for (final salon in salons)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.storefront_outlined),
                title: Text(salon.name),
                subtitle: Text(salon.city),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(sheetContext).pop(salon),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _createStory() async {
    final salon = await _chooseSalon();
    if (salon == null || !mounted) return;
    final published = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => StoryComposerPage(
          salonId: salon.id,
          salonName: salon.name,
          videoAllowed: _subscription?.hasFeature('video_portfolio') ?? true,
        ),
      ),
    );
    if (published == true && mounted) {
      await _loadStories();
      _snack('Story publiée. Visible pendant 24 heures.');
    }
  }

  Future<void> _createPost() async {
    final salon = await _chooseSalon();
    if (salon == null || !mounted) return;
    final published = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => PublishPostPage(
          salonId: salon.id,
          salonName: salon.name,
          videoAllowed: _subscription?.hasFeature('video_portfolio') ?? true,
        ),
      ),
    );
    if (published == true && mounted) {
      await _refreshAll();
      _snack('Publication ajoutée au feed.');
    }
  }

  Future<void> _openStories(int index) async {
    if (_storyGroups.isEmpty) return;
    _video?.pause();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StoryViewerPage(
          groups: _storyGroups,
          initialGroup: index,
          service: _service,
        ),
      ),
    );
    if (!mounted) return;
    await _loadStories();
    if (mounted) _video?.play();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Scaffold(
      backgroundColor: const Color(0xFF0B0B0B),
      body: ListenableBuilder(
        listenable: appState,
        builder: (context, _) {
          final user = appState.user;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_loading)
                    const _FeedLoading()
                  else if (_error != null)
                    _FeedError(message: _error!, onRetry: () => _load())
                  else if (_posts.isEmpty)
                    _FeedEmpty(
                      onExplore: widget.onOpenSearch,
                      isProvider: user?.isProvider ?? false,
                    )
                  else
                    PageView.builder(
                      controller: _pageController,
                      scrollDirection: Axis.vertical,
                      itemCount: _posts.length,
                      onPageChanged: (index) {
                        setState(() => _current = index);
                        _activateVideo(index);
                        if (index >= _posts.length - 2) _loadMore();
                      },
                      itemBuilder: (context, index) {
                        final post = _posts[index];
                        return _PostView(
                          post: post,
                          isCurrent: index == _current,
                          video: index == _current ? _video : null,
                          videoReady: index == _current && _videoReady,
                          videoMuted: _videoMuted,
                          onOpenSalon: () => _openSalon(post),
                          onToggleVideo: _toggleVideo,
                          onToggleMute: _toggleMute,
                        );
                      },
                    ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: _FeedHeader(
                      onOpenFavorites: widget.onOpenFavorites,
                      onOpenMessages: widget.onOpenMessages,
                    ),
                  ),
                  if (_storyGroups.isNotEmpty ||
                      (appState.user?.isProvider ?? false))
                    Positioned(
                      top: MediaQuery.paddingOf(context).top + 56,
                      left: 0,
                      right: 0,
                      child: StoryBar(
                        groups: _storyGroups,
                        isProvider: appState.user?.isProvider ?? false,
                        onOpenGroup: _openStories,
                        onCreateStory: _createStory,
                        onCreatePost: _createPost,
                      ),
                    ),
                  if (_loadingMore)
                    Positioned(
                      bottom: 18,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: palette.gold,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _FeedHeader extends StatelessWidget {
  const _FeedHeader({
    required this.onOpenFavorites,
    required this.onOpenMessages,
  });

  final VoidCallback? onOpenFavorites;
  final VoidCallback? onOpenMessages;

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.paddingOf(context).top;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xCC000000), Color(0x00000000)],
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, topPadding + 8, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const AppLogo(dark: true),
                const Spacer(),
                const _NotificationBell(),
                const SizedBox(width: 6),
                _FavoritesButton(onTap: onOpenFavorites),
                const SizedBox(width: 6),
                _MessagesButton(onTap: onOpenMessages),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationBell extends StatelessWidget {
  const _NotificationBell();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: notificationsInbox,
      builder: (context, _) {
        final count = notificationsInbox.unreadCount;
        final label = count > 0
            ? '${context.tr('Notifications')} · $count'
            : context.tr('Notifications');
        return HeaderGlassButton(
          kind: HeaderGlyphKind.bell,
          label: label,
          badgeCount: count,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const NotificationsPage()),
          ),
        );
      },
    );
  }
}

class _FavoritesButton extends StatelessWidget {
  const _FavoritesButton({this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final count = appState.favorites.length;
        return HeaderGlassButton(
          kind: HeaderGlyphKind.favorite,
          label: count > 0
              ? '${context.tr('Favoris')} · $count'
              : context.tr('Favoris'),
          badgeCount: count,
          onTap: onTap,
        );
      },
    );
  }
}

class _MessagesButton extends StatelessWidget {
  const _MessagesButton({this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return HeaderGlassButton(
      kind: HeaderGlyphKind.message,
      label: context.tr('Messages'),
      onTap: onTap,
    );
  }
}

class _PostView extends StatelessWidget {
  const _PostView({
    required this.post,
    required this.isCurrent,
    required this.video,
    required this.videoReady,
    required this.videoMuted,
    required this.onOpenSalon,
    required this.onToggleVideo,
    required this.onToggleMute,
  });

  final FeedPost post;
  final bool isCurrent;
  final VideoPlayerController? video;
  final bool videoReady;
  final bool videoMuted;
  final VoidCallback onOpenSalon;
  final VoidCallback onToggleVideo;
  final VoidCallback onToggleMute;

  @override
  Widget build(BuildContext context) {
    final navInset = MediaQuery.paddingOf(context).bottom;
    final mediaUrl = AppConfig.mediaUrl(post.mediaUrl);
    return GestureDetector(
      onTap: post.isVideo ? onToggleVideo : onOpenSalon,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (post.isVideo)
            videoReady && video != null
                ? FittedBox(
                    fit: BoxFit.cover,
                    clipBehavior: Clip.hardEdge,
                    child: SizedBox(
                      width: video!.value.size.width,
                      height: video!.value.size.height,
                      child: VideoPlayer(video!),
                    ),
                  )
                : const _VideoLoading()
          else if (post.mediaUrl.isEmpty)
            const _MediaFallback()
          else
            CachedNetworkImage(
              imageUrl: mediaUrl,
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
              errorWidget: (_, _, _) => const _MediaFallback(),
              placeholder: (_, _) => const _MediaFallback(),
            ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x66000000),
                  Color(0x00000000),
                  Color(0x00000000),
                  Color(0xCC000000),
                ],
                stops: [0, 0.25, 0.55, 1],
              ),
            ),
          ),
          if (post.isVideo && videoReady && video?.value.isPlaying == false)
            Center(
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 38,
                ),
              ),
            ),
          if (post.isVideo)
            Positioned(
              top: MediaQuery.paddingOf(context).top + 160,
              right: 14,
              child: _RoundAction(
                icon: videoMuted
                    ? Icons.volume_off_rounded
                    : Icons.volume_up_rounded,
                onTap: onToggleMute,
              ),
            ),
          Positioned(
            left: 18,
            right: 18,
            bottom: 18 + navInset,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        onTap: onOpenSalon,
                        child: Row(
                          children: [
                            AppAvatar(
                              label: post.author.name.isEmpty
                                  ? post.salon.name
                                  : post.author.name,
                              imageUrl: post.author.avatarUrl,
                              size: 38,
                              ring: true,
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    post.author.name.isEmpty
                                        ? post.salon.name
                                        : post.author.name,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    '${post.salon.name} · ${post.salon.city}',
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.72,
                                      ),
                                      fontSize: 11,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (post.caption != null && post.caption!.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          post.caption!,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.92),
                            fontSize: 12.5,
                            height: 1.4,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          if (post.theme != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                _themeLabel(post.theme!),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                          const Spacer(),
                          if (post.salon.minPrice != null)
                            Text(
                              'dès ${post.salon.minPrice!.round()} DH',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _themeLabel(String theme) {
    return theme
        .split('-')
        .map(
          (part) => part.isEmpty
              ? part
              : '${part[0].toUpperCase()}${part.substring(1)}',
        )
        .join(' ');
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.3),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white24),
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }
}

class _MediaFallback extends StatelessWidget {
  const _MediaFallback();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Color(0xFF151515),
      child: Center(
        child: Icon(Icons.spa_outlined, color: Colors.white24, size: 54),
      ),
    );
  }
}

class _VideoLoading extends StatelessWidget {
  const _VideoLoading();

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return ColoredBox(
      color: const Color(0xFF151515),
      child: Center(
        child: SizedBox(
          width: 26,
          height: 26,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: palette.accent,
          ),
        ),
      ),
    );
  }
}

class _FeedLoading extends StatelessWidget {
  const _FeedLoading();

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return ColoredBox(
      color: const Color(0xFF0B0B0B),
      child: Center(
        child: SizedBox(
          width: 26,
          height: 26,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: palette.accent,
          ),
        ),
      ),
    );
  }
}

class _FeedError extends StatelessWidget {
  const _FeedError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF0B0B0B),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                color: Colors.white54,
                size: 42,
              ),
              const SizedBox(height: 14),
              const Text(
                'Feed indisponible',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
              const SizedBox(height: 18),
              FilledButton(onPressed: onRetry, child: const Text('Réessayer')),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeedEmpty extends StatelessWidget {
  const _FeedEmpty({this.onExplore, required this.isProvider});

  final VoidCallback? onExplore;
  final bool isProvider;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return ColoredBox(
      color: const Color(0xFF0B0B0B),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  color: palette.gold.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  color: palette.gold,
                  size: 38,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Le feed beauté arrive',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isProvider
                    ? 'Publiez votre première photo ou vidéo depuis votre espace professionnel.'
                    : 'Les professionnels n’ont pas encore publié. En attendant, explorez les meilleures adresses.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white60,
                  fontSize: 12.5,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 22),
              if (onExplore != null)
                FilledButton.icon(
                  onPressed: onExplore,
                  icon: const Icon(Icons.explore_rounded, size: 18),
                  label: const Text('Explorer les salons'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

