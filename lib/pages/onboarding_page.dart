import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';

import '../theme/app_theme.dart';
import '../theme/theme_controller.dart';
import '../widgets/app_logo.dart';
import 'main_shell.dart';

class _Slide {
  const _Slide({
    required this.image,
    required this.eyebrow,
    required this.title,
    required this.message,
  });

  final String image;
  final String eyebrow;
  final String title;
  final String message;
}

const _slides = <_Slide>[
  _Slide(
    image: 'assets/images/barber.jpg',
    eyebrow: 'TROUVEZ VOTRE STYLE',
    title: 'Les meilleurs\nbarbiers près de vous',
    message: 'Découvrez des adresses sélectionnées, comparez les services et réservez en quelques secondes.',
  ),
  _Slide(
    image: 'assets/images/salon.jpg',
    eyebrow: 'UNE EXPÉRIENCE SANS ATTENTE',
    title: 'Réservez le créneau\nqui vous ressemble',
    message: 'Choisissez votre soin, votre professionnel et votre horaire. Confirmation immédiate, zéro appel.',
  ),
  _Slide(
    image: 'assets/images/beauty.jpg',
    eyebrow: 'VOTRE BEAUTÉ, VOTRE RITUEL',
    title: 'Des soins d’exception,\nà votre rythme',
    message: 'Suivez vos rendez-vous, retrouvez vos adresses favorites et laissez-vous inspirer.',
  ),
];

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key, this.onFinished});

  /// Used by the auth gate; when null the legacy navigation is kept.
  final VoidCallback? onFinished;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  int _index = 0;

  Future<void> _finish() async {
    await AppPrefs.setOnboardingSeen();
    if (!mounted) return;
    if (widget.onFinished != null) {
      widget.onFinished!();
      return;
    }
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (_, _, _) => const MainShell(),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  void _next() {
    if (_index == _slides.length - 1) {
      _finish();
      return;
    }
    setState(() => _index++);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final slide = _slides[_index];
    return Scaffold(
      backgroundColor: palette.isDark ? palette.background : palette.ink,
      body: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 500),
            child: Image.asset(
              slide.image,
              key: ValueKey(slide.image),
              fit: BoxFit.cover,
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x66000000),
                  Color(0x22000000),
                  Color(0xF20B0B0B),
                ],
                stops: [0, 0.45, 1],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const AppLogo(dark: true),
                      const Spacer(),
                      TextButton(
                        onPressed: _finish,
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white70,
                        ),
                        child: const Text(
                          'Passer',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 540),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          slide.eyebrow,
                          style: TextStyle(
                            color: palette.gold,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2.2,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          slide.title,
                          style: Theme.of(context).textTheme.displayMedium
                              ?.copyWith(
                                color: Colors.white,
                                fontSize: 36,
                                height: 1.06,
                              ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          slide.message,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: Colors.white70,
                                fontSize: 13.5,
                                height: 1.5,
                              ),
                        ),
                        const SizedBox(height: 28),
                        Row(
                          children: [
                            for (var i = 0; i < _slides.length; i++)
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
                            const Spacer(),
                            FilledButton(
                              onPressed: _next,
                              style: FilledButton.styleFrom(
                                backgroundColor: palette.gold,
                                foregroundColor: palette.onGold,
                                minimumSize: const Size(0, 56),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 26,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _index == _slides.length - 1
                                        ? 'Commencer'
                                        : 'Suivant',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 18,
                                  ),
                                ],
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
          ),
        ],
      ),
    );
  }
}
