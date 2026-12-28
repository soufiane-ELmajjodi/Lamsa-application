import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:video_player/video_player.dart';

import '../../l10n/app_text.dart';
import '../../models/user.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/service_showcase.dart';
import 'login_page.dart';
import 'register_page.dart';

/// First page after opening the app (logged out): an animated, full-screen
/// welcome reel for clients and professionals, before Login/Sign Up.
class AuthLandingPage extends StatefulWidget {
  const AuthLandingPage({super.key});

  @override
  State<AuthLandingPage> createState() => _AuthLandingPageState();
}

class _ReelSlide {
  const _ReelSlide({
    required this.title,
    required this.subtitle,
    required this.image,
    required this.video,
  });

  final String title;
  final String subtitle;
  final String image;
  final String video;
}

const _welcomePhrases = <String>[
  'Bienvenue dans l’univers Lamssa ✨',
  'Révélez votre beauté, prenez soin de vous.',
  'Votre beauté mérite le meilleur.',
  'Trouvez votre expert beauté en quelques secondes.',
];

const _clientSlides = <_ReelSlide>[
  _ReelSlide(
    title: 'Votre style,\nà portée de main',
    subtitle:
        'Barbiers, coiffeurs, spas : les meilleures adresses autour de vous.',
    image: 'assets/images/beauty.jpg',
    video: 'assets/videos/client_style.mp4',
  ),
  _ReelSlide(
    title: 'Massage &\ndétente',
    subtitle: 'Relâchez les tensions. Réservez un massage relaxant près de chez vous.',
    image: 'assets/images/massage.jpg',
    video: 'assets/videos/client_massage.mp4',
  ),
  _ReelSlide(
    title: 'Réservez\nen un geste',
    subtitle: 'Choisissez le créneau qui vous ressemble. Confirmation immédiate, zéro appel.',
    image: 'assets/images/massage_stones.jpg',
    video: 'assets/videos/client_booking.mp4',
  ),
];

const _proSlides = <_ReelSlide>[
  _ReelSlide(
    title: 'Votre salon,\nau premier plan',
    subtitle: 'Publiez vos créations, remplissez votre agenda et recevez vos clients.',
    image: 'assets/images/barber.jpg',
    video: 'assets/videos/pro_reception.mp4',
  ),
];

class _AuthLandingPageState extends State<AuthLandingPage>
    with WidgetsBindingObserver {
  UserRole _role = UserRole.client;
  int _index = 0;
  int _phraseIndex = 0;
  late PageController _controller;
  VideoPlayerController? _video;
  bool _videoReady = false;
  bool _reduceMotion = false;
  Timer? _phraseTimer;
  Timer? _reelTimer;

  List<_ReelSlide> get _slides =>
      _role == UserRole.client ? _clientSlides : _proSlides;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = PageController();
    _initVideo();
    _startTimers();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce == _reduceMotion) return;
    _reduceMotion = reduce;
    if (_reduceMotion) {
      _phraseTimer?.cancel();
      _reelTimer?.cancel();
      _video?.pause();
      _video?.dispose();
      _video = null;
      _videoReady = false;
    } else {
      _startTimers();
      if (_video == null) _initVideo();
    }
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _phraseTimer?.cancel();
      _reelTimer?.cancel();
      _video?.pause();
    } else if (state == AppLifecycleState.resumed && !_reduceMotion) {
      _startTimers();
      _video?.play();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _phraseTimer?.cancel();
    _reelTimer?.cancel();
    _video?.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _startTimers() {
    _phraseTimer?.cancel();
    _reelTimer?.cancel();
    if (_reduceMotion) return;
    _phraseTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted) return;
      setState(
        () => _phraseIndex = (_phraseIndex + 1) % _welcomePhrases.length,
      );
    });
    _startReelTimer();
  }

  void _startReelTimer() {
    _reelTimer?.cancel();
    if (_reduceMotion || _slides.length < 2) return;
    _reelTimer = Timer.periodic(const Duration(seconds: 7), (_) {
      if (!mounted || !_controller.hasClients) return;
      final next = (_index + 1) % _slides.length;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  Future<void> _initVideo() async {
    if (_reduceMotion) return;
    final old = _video;
    _video = null;
    _videoReady = false;
    await old?.dispose();
    // didChangeDependencies may have enabled "reduce motion" while the old
    // controller was disposing.
    if (!mounted || _reduceMotion) return;
    final slide = _slides[_index];
    final controller = VideoPlayerController.asset(slide.video);
    _video = controller;
    try {
      await controller.initialize();
      if (!mounted || _video != controller) return;
      if (_reduceMotion) {
        _video = null;
        await controller.dispose();
        return;
      }
      await controller.setLooping(true);
      await controller.setVolume(0);
      await controller.play();
      if (!mounted || _video != controller) return;
      setState(() => _videoReady = true);
    } catch (_) {
      // The photo underneath remains a graceful fallback.
      if (mounted && _video == controller) setState(() => _videoReady = false);
    }
  }

  void _switchRole(UserRole role) {
    if (_role == role) return;
    _video?.dispose();
    _video = null;
    _videoReady = false;
    _controller.dispose();
    _controller = PageController();
    setState(() {
      _role = role;
      _index = 0;
    });
    _startTimers();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initVideo());
  }

  void _onPageChanged(int index) {
    setState(() => _index = index);
    _initVideo();
    _startReelTimer();
  }

  void _open(Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  void _openShowcaseService(ShowcaseService service) {
    // The showcase is a client discovery teaser: tapping a service opens the
    // client registration flow with the current role.
    _open(RegisterPage(initialRole: _role));
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final slides = _slides;
    final slide = slides[_index.clamp(0, slides.length - 1)];
    final isClient = _role == UserRole.client;
    final eyebrow = isClient
        ? 'CLIENTS · BARBIERS, COIFFEURS, MASSAGES & SPAS'
        : 'PROFESSIONNELS · DÉVELOPPEZ VOTRE SALON';
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final compact = MediaQuery.sizeOf(context).height < 640;

    final loginButton = OutlinedButton(
      onPressed: () => _open(const LoginPage()),
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        side: const BorderSide(color: Colors.white54),
        minimumSize: Size.fromHeight(compact ? 48 : 54),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
      ),
      child: const Text('Se connecter'),
    );
    final registerButton = FilledButton(
      onPressed: () => _open(RegisterPage(initialRole: _role)),
      style: FilledButton.styleFrom(
        backgroundColor: palette.gold,
        foregroundColor: palette.onGold,
        minimumSize: Size.fromHeight(compact ? 48 : 54),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
      ),
      child: const Text('Créer un compte'),
    );

    return Scaffold(
      backgroundColor: Colors.black,
      body: Semantics(
        container: true,
        label: 'Bienvenue sur Lamssa',
        child: Stack(
          fit: StackFit.expand,
          children: [
            ExcludeSemantics(
              child: PageView.builder(
                key: ValueKey(_role),
                controller: _controller,
                scrollDirection: Axis.vertical,
                itemCount: slides.length,
                onPageChanged: _onPageChanged,
                itemBuilder: (context, index) {
                  final item = slides[index];
                  return _ReelBackground(
                    image: item.image,
                    video: index == _index ? _video : null,
                    videoReady: index == _index && _videoReady,
                  );
                },
              ),
            ),
            const _ReelGradient(),
            SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  compact ? 8 : 12,
                  16,
                  compact ? 12 : 18,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: _AnimatedLogo(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _RoleToggle(role: _role, onChanged: _switchRole),
                      ],
                    ),
                    if (isClient) ...[
                      SizedBox(height: compact ? 10 : 14),
                      Expanded(
                        child: Align(
                          alignment: Alignment.topLeft,
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              // Header (eyebrow + title) + gap.
                              const chrome = 48.0;
                              final cardHeight =
                                  (constraints.maxHeight - chrome).clamp(
                                    0.0,
                                    170.0,
                                  );
                              if (cardHeight < 64) {
                                return const SizedBox.shrink();
                              }
                              return ListenableBuilder(
                                listenable: appState,
                                builder: (context, _) => ServiceShowcase(
                                  audience: appState.audience,
                                  onAudienceChanged: appState.selectAudience,
                                  cardHeight: cardHeight,
                                  onServiceTap: _openShowcaseService,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ] else
                      const Spacer(),
                    Align(
                      alignment: Alignment.bottomLeft,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 620),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              eyebrow,
                              style: TextStyle(
                                color: palette.gold,
                                fontSize: compact ? 9 : 9.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.7,
                              ),
                            ),
                            SizedBox(height: compact ? 8 : 10),
                            AnimatedSize(
                              duration: const Duration(milliseconds: 320),
                              alignment: Alignment.topLeft,
                              curve: Curves.easeOutCubic,
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 460),
                                switchInCurve: Curves.easeOutCubic,
                                switchOutCurve: Curves.easeInCubic,
                                transitionBuilder: (child, animation) {
                                  final offset = Tween<Offset>(
                                    begin: const Offset(0, 0.08),
                                    end: Offset.zero,
                                  ).animate(animation);
                                  return FadeTransition(
                                    opacity: animation,
                                    child: SlideTransition(
                                      position: offset,
                                      child: child,
                                    ),
                                  );
                                },
                                child: Text(
                                  _welcomePhrases[_phraseIndex],
                                  key: ValueKey(_phraseIndex),
                                  style: Theme.of(context)
                                      .textTheme
                                      .displayMedium
                                      ?.copyWith(
                                        color: Colors.white,
                                        fontSize: compact ? 25 : 31,
                                        height: 1.08,
                                      ),
                                ),
                              ),
                            ),
                            SizedBox(height: compact ? 10 : 12),
                            Text(
                              slide.subtitle,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.76),
                                fontSize: compact ? 12 : 13,
                                height: compact ? 1.42 : 1.5,
                              ),
                            ),
                            SizedBox(height: compact ? 12 : 16),
                            Row(
                              children: [
                                for (var i = 0; i < slides.length; i++)
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 240),
                                    margin: const EdgeInsets.only(right: 7),
                                    width: i == _index ? 26 : 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: i == _index
                                          ? palette.gold
                                          : Colors.white30,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                              ],
                            ),
                            SizedBox(height: compact ? 14 : 20),
                            if (wide)
                              Row(
                                children: [
                                  Expanded(child: loginButton),
                                  const SizedBox(width: 10),
                                  Expanded(child: registerButton),
                                ],
                              )
                            else ...[
                              registerButton,
                              SizedBox(height: compact ? 7 : 9),
                              loginButton,
                            ],
                            SizedBox(height: compact ? 8 : 10),
                            Text(
                              isClient
                                  ? 'Compte client · inscription immédiate par e-mail ou téléphone.'
                                  : 'Compte professionnel · inscription immédiate par e-mail ou téléphone.',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.48),
                                fontSize: 10,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnimatedLogo extends StatefulWidget {
  const _AnimatedLogo();

  @override
  State<_AnimatedLogo> createState() => _AnimatedLogoState();
}

class _AnimatedLogoState extends State<_AnimatedLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<double> _scale;
  late final Animation<double> _line;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..forward();
    _fade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.55, curve: Curves.easeOut),
    );
    _scale = Tween<double>(begin: 0.9, end: 1).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0, 0.7, curve: Curves.easeOutBack),
      ),
    );
    _line = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.35, 1, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return FadeTransition(
      opacity: _fade,
      child: ScaleTransition(
        scale: _scale,
        alignment: Alignment.centerLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLogo(dark: true),
            const SizedBox(height: 7),
            AnimatedBuilder(
              animation: _line,
              builder: (context, _) => Container(
                width: 42 * _line.value,
                height: 2,
                decoration: BoxDecoration(
                  color: palette.gold,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReelBackground extends StatelessWidget {
  const _ReelBackground({
    required this.image,
    required this.video,
    required this.videoReady,
  });

  final String image;
  final VideoPlayerController? video;
  final bool videoReady;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'Aperçu beauté Lamssa',
      child: ExcludeSemantics(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(image, fit: BoxFit.cover),
            if (videoReady && video != null)
              FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: SizedBox(
                  width: video!.value.size.width,
                  height: video!.value.size.height,
                  child: VideoPlayer(video!),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ReelGradient extends StatelessWidget {
  const _ReelGradient();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xD9000000),
            Color(0x22000000),
            Color(0x15000000),
            Color(0xF0000000),
          ],
          stops: [0, 0.28, 0.5, 1],
        ),
      ),
    );
  }
}

class _RoleToggle extends StatelessWidget {
  const _RoleToggle({required this.role, required this.onChanged});

  final UserRole role;
  final ValueChanged<UserRole> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.38),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _RoleTab(
            label: 'Client',
            selected: role == UserRole.client,
            color: palette.gold,
            onTap: () => onChanged(UserRole.client),
          ),
          _RoleTab(
            label: 'Professionnel',
            selected: role == UserRole.provider,
            color: palette.gold,
            onTap: () => onChanged(UserRole.provider),
          ),
        ],
      ),
    );
  }
}

class _RoleTab extends StatelessWidget {
  const _RoleTab({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? color : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? const Color(0xFF151515) : Colors.white70,
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }
}
