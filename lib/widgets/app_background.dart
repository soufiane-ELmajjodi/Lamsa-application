import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Full-screen, non-interactive backdrop shared by every screen.
///
/// A subtle layered composition — warm base gradient, soft gold/beige glows
/// and a faint dot grid — that gives the app a premium, editorial depth while
/// staying quiet enough to never fight with content. It adapts automatically
/// to the active [AppPalette] (light or dark).
class AppBackground extends StatelessWidget {
  const AppBackground({super.key, this.dotTexture = true});

  /// Whether to draw the faint dot grid texture on top.
  final bool dotTexture;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final isDark = palette.isDark;

    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: palette.background),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    palette.surfaceAlt.withValues(alpha: isDark ? 0.30 : 0.55),
                    palette.background,
                    palette.background,
                  ],
                  stops: const [0, 0.55, 1],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-0.85, -0.95),
                  radius: 1.5,
                  colors: [
                    palette.gold.withValues(alpha: isDark ? 0.11 : 0.13),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.95, 1.05),
                  radius: 1.4,
                  colors: [
                    palette.beige.withValues(alpha: isDark ? 0.10 : 0.15),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          if (dotTexture)
            CustomPaint(
              painter: _DotGridPainter(
                color: palette.ink.withValues(alpha: isDark ? 0.035 : 0.028),
              ),
            ),
        ],
      ),
    );
  }
}

class _DotGridPainter extends CustomPainter {
  const _DotGridPainter({required this.color});

  final Color color;

  static const double _spacing = 30;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (double y = 0; y < size.height; y += _spacing) {
      for (double x = 0; x < size.width; x += _spacing) {
        canvas.drawCircle(Offset(x, y), 1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DotGridPainter oldDelegate) => oldDelegate.color != color;
}
