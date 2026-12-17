import 'package:flutter/material.dart' hide Text;

import '../../l10n/app_text.dart';

import '../../theme/app_layout.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/liquid_glass.dart';

class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.showBack = true,
  });

  final String title;
  final String subtitle;
  final Widget child;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final wide = MediaQuery.sizeOf(context).width >= 900;

    final form = SafeArea(
      child: ContentWidth(
        max: 520,
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
          children: [
            if (showBack) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back_rounded),
                  tooltip: context.tr('Retour'),
                ),
              ),
              const SizedBox(height: 8),
            ],
            LiquidGlass(
              radius: 28,
              blur: 24,
              glow: 0.35,
              frost: 0.16,
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AppLogo(showTagline: true),
                  const SizedBox(height: 28),
                  Text(
                    title,
                    style: text.displayMedium?.copyWith(fontSize: 36),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    subtitle,
                    style: text.bodyMedium?.copyWith(
                      color: palette.muted,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 26),
                  child,
                ],
              ),
            ),
          ],
        ),
      ),
    );

    if (!wide) {
      return Scaffold(
        backgroundColor: palette.background,
        body: Stack(
          children: [
            Positioned(
              top: -90,
              right: -80,
              child: Container(
                width: 250,
                height: 250,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      palette.beige.withValues(alpha: 0.5),
                      palette.background.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
            form,
          ],
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          Expanded(
            flex: 5,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset('assets/images/salon.jpg', fit: BoxFit.cover),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x55000000), Color(0xE6000000)],
                    ),
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(34),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const AppLogo(dark: true, showTagline: true),
                        const Spacer(),
                        Text(
                          'L’excellence beauté,\nà portée de main.',
                          style: text.displayMedium?.copyWith(
                            color: Colors.white,
                            fontSize: 38,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Réservez les meilleurs salons et professionnels du Maroc.',
                          style: text.bodyMedium?.copyWith(
                            color: Colors.white70,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 30),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 5,
            child: ColoredBox(color: palette.background, child: form),
          ),
        ],
      ),
    );
  }
}
