import 'dart:ui';

import 'package:flutter/material.dart' hide Text;

import '../theme/app_theme.dart';

/// A translucent, blurred glass panel with a lit gradient border.
///
/// Used as the Lamsa page-header surface. The accent follows the active
/// gender mood automatically (blue for men, pink for women, gold otherwise).
class LiquidGlass extends StatelessWidget {
  const LiquidGlass({
    super.key,
    required this.child,
    this.radius = 26,
    this.blur = 22,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.tinted = false,
    this.frost = 0,
    this.glow = 1,
    this.forceLight = false,
  });

  final Widget child;
  final double radius;
  final double blur;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;

  /// Dark-tinted glass for headers that carry white text (bookings hero).
  final bool tinted;

  /// Extra milkiness (0–1) for surfaces that float over arbitrary content and
  /// must keep their labels readable, such as the bottom navigation.
  final double frost;

  /// Strength of the accent halo. Lower it for cards repeated in long lists.
  final double glow;

  /// Keeps the glass light even in dark mode, for surfaces that host dark text.
  final bool forceLight;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final accent = palette.accent;
    final dark = forceLight ? false : palette.isDark;
    final halo = glow.clamp(0.0, 2.0);

    final fill = tinted && !dark
        ? LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              palette.ink.withValues(alpha: 0.82),
              Color.alphaBlend(
                accent.withValues(alpha: 0.2),
                palette.ink,
              ).withValues(alpha: 0.76),
              palette.ink.withValues(alpha: 0.7),
            ],
          )
        : LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: dark ? 0.11 : 0.42),
              Color.alphaBlend(
                accent.withValues(alpha: dark ? 0.12 : 0.08),
                Colors.white,
              ).withValues(alpha: dark ? 0.06 : 0.24),
              Colors.white.withValues(alpha: dark ? 0.04 : 0.14),
            ],
          );

    final border = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Colors.white.withValues(alpha: dark ? 0.38 : 0.95),
        accent.withValues(alpha: dark ? 0.52 : 0.5),
        Colors.white.withValues(alpha: dark ? 0.08 : 0.35),
      ],
      stops: const [0, 0.48, 1],
    );

    return Container(
      margin: margin,
      padding: const EdgeInsets.all(1.2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius + 1.2),
        gradient: border,
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: (dark ? 0.3 : 0.24) * halo),
            blurRadius: 34,
            spreadRadius: 0.5,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: palette.shadow,
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Stack(
            children: [
              Positioned.fill(
                child: DecoratedBox(decoration: BoxDecoration(gradient: fill)),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        stops: const [0, 0.42, 0.72, 1],
                        colors: [
                          Colors.white.withValues(alpha: dark ? 0.05 : 0.16),
                          Colors.white.withValues(alpha: dark ? 0.01 : 0.03),
                          Colors.white.withValues(alpha: 0),
                          Colors.white.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (frost > 0)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: (dark ? Colors.black : Colors.white).withValues(
                          alpha: frost.clamp(0.0, 1.0),
                        ),
                      ),
                    ),
                  ),
                ),
              PositionedDirectional(
                top: -52,
                end: -38,
                child: IgnorePointer(
                  child: Container(
                    width: 156,
                    height: 156,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          accent.withValues(alpha: (dark ? 0.28 : 0.22) * halo),
                          accent.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              PositionedDirectional(
                bottom: -64,
                start: -42,
                child: IgnorePointer(
                  child: Container(
                    width: 150,
                    height: 150,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          Colors.white.withValues(alpha: dark ? 0.1 : 0.34),
                          Colors.white.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              PositionedDirectional(
                top: 0,
                start: 20,
                end: 20,
                child: IgnorePointer(
                  child: Container(
                    height: 1,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.white.withValues(alpha: 0),
                          Colors.white.withValues(alpha: dark ? 0.42 : 0.88),
                          Colors.white.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(padding: padding, child: child),
            ],
          ),
        ),
      ),
    );
  }
}
