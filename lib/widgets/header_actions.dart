import 'dart:ui';

import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';
import '../theme/app_theme.dart';

enum HeaderGlyphKind { search, bell, favorite, message, refresh, store }

/// A fine-line white glyph inside a floating liquid-glass circle.
class HeaderGlassButton extends StatelessWidget {
  const HeaderGlassButton({
    super.key,
    required this.kind,
    required this.label,
    required this.onTap,
    this.badgeCount = 0,
  });

  final HeaderGlyphKind kind;
  final String label;
  final VoidCallback? onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final accent = palette.accent;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.38),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.24),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                      BoxShadow(
                        color: accent.withValues(alpha: 0.2),
                        blurRadius: 18,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Colors.white.withValues(alpha: 0.26),
                              Colors.white.withValues(alpha: 0.08),
                              accent.withValues(alpha: 0.16),
                            ],
                          ),
                        ),
                        child: Stack(
                          children: [
                            Positioned(
                              top: 1,
                              left: 10,
                              right: 10,
                              child: Container(
                                height: 1,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Colors.white.withValues(alpha: 0),
                                      Colors.white.withValues(alpha: 0.75),
                                      Colors.white.withValues(alpha: 0),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Center(
                              child: CustomPaint(
                                size: const Size.square(21),
                                painter: _HeaderGlyphPainter(kind: kind),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (badgeCount > 0)
                  PositionedDirectional(
                    top: -2,
                    end: -2,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 16),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: const Color(0xFF151515),
                          width: 1.2,
                        ),
                      ),
                      child: Text(
                        badgeCount > 99 ? '99+' : '$badgeCount',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: palette.onAccent,
                          fontSize: 8.5,
                          fontWeight: FontWeight.w900,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderGlyphPainter extends CustomPainter {
  const _HeaderGlyphPainter({required this.kind});

  final HeaderGlyphKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.075
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    Offset p(double x, double y) => Offset(x * s, y * s);
    void line(double x1, double y1, double x2, double y2) =>
        canvas.drawLine(p(x1, y1), p(x2, y2), paint);

    switch (kind) {
      case HeaderGlyphKind.search:
        canvas.drawCircle(p(0.44, 0.44), 0.25 * s, paint);
        line(0.62, 0.62, 0.80, 0.80);
      case HeaderGlyphKind.bell:
        final bell = Path()
          ..moveTo(0.27 * s, 0.63 * s)
          ..cubicTo(0.30 * s, 0.57 * s, 0.31 * s, 0.51 * s, 0.31 * s, 0.44 * s)
          ..cubicTo(0.31 * s, 0.29 * s, 0.40 * s, 0.20 * s, 0.50 * s, 0.20 * s)
          ..cubicTo(0.60 * s, 0.20 * s, 0.69 * s, 0.29 * s, 0.69 * s, 0.44 * s)
          ..cubicTo(0.69 * s, 0.51 * s, 0.70 * s, 0.57 * s, 0.73 * s, 0.63 * s)
          ..cubicTo(0.74 * s, 0.66 * s, 0.72 * s, 0.68 * s, 0.68 * s, 0.68 * s)
          ..lineTo(0.32 * s, 0.68 * s)
          ..cubicTo(0.28 * s, 0.68 * s, 0.26 * s, 0.66 * s, 0.27 * s, 0.63 * s)
          ..close();
        canvas.drawPath(bell, paint);
        final clapper = Path()
          ..moveTo(0.43 * s, 0.76 * s)
          ..cubicTo(0.44 * s, 0.80 * s, 0.56 * s, 0.80 * s, 0.57 * s, 0.76 * s);
        canvas.drawPath(clapper, paint);
      case HeaderGlyphKind.message:
        final plane = Path()
          ..moveTo(0.18 * s, 0.5 * s)
          ..lineTo(0.82 * s, 0.22 * s)
          ..lineTo(0.58 * s, 0.8 * s)
          ..lineTo(0.47 * s, 0.58 * s)
          ..close();
        canvas.drawPath(plane, paint);
        line(0.47, 0.58, 0.82, 0.22);
      case HeaderGlyphKind.favorite:
        final heart = Path()
          ..moveTo(0.5 * s, 0.78 * s)
          ..cubicTo(0.42 * s, 0.70 * s, 0.22 * s, 0.56 * s, 0.22 * s, 0.40 * s)
          ..cubicTo(0.22 * s, 0.28 * s, 0.31 * s, 0.22 * s, 0.39 * s, 0.22 * s)
          ..cubicTo(0.45 * s, 0.22 * s, 0.49 * s, 0.26 * s, 0.5 * s, 0.31 * s)
          ..cubicTo(0.51 * s, 0.26 * s, 0.55 * s, 0.22 * s, 0.61 * s, 0.22 * s)
          ..cubicTo(0.69 * s, 0.22 * s, 0.78 * s, 0.28 * s, 0.78 * s, 0.40 * s)
          ..cubicTo(0.78 * s, 0.56 * s, 0.58 * s, 0.70 * s, 0.5 * s, 0.78 * s)
          ..close();
        canvas.drawPath(heart, paint);
      case HeaderGlyphKind.store:
        final roof = Path()
          ..moveTo(0.22 * s, 0.36 * s)
          ..lineTo(0.50 * s, 0.20 * s)
          ..lineTo(0.78 * s, 0.36 * s);
        canvas.drawPath(roof, paint);
        line(0.26, 0.36, 0.74, 0.36);
        line(0.30, 0.44, 0.30, 0.76);
        line(0.70, 0.44, 0.70, 0.76);
        line(0.30, 0.76, 0.70, 0.76);
        line(0.50, 0.76, 0.50, 0.58);
        line(0.44, 0.58, 0.56, 0.58);
      case HeaderGlyphKind.refresh:
        final top = Path()
          ..moveTo(0.30 * s, 0.42 * s)
          ..cubicTo(0.33 * s, 0.25 * s, 0.52 * s, 0.18 * s, 0.68 * s, 0.28 * s)
          ..cubicTo(0.74 * s, 0.32 * s, 0.77 * s, 0.37 * s, 0.78 * s, 0.44 * s);
        canvas.drawPath(top, paint);
        line(0.78, 0.44, 0.68, 0.40);
        line(0.78, 0.44, 0.72, 0.32);
        final bottom = Path()
          ..moveTo(0.70 * s, 0.58 * s)
          ..cubicTo(0.67 * s, 0.75 * s, 0.48 * s, 0.82 * s, 0.32 * s, 0.72 * s)
          ..cubicTo(0.26 * s, 0.68 * s, 0.23 * s, 0.63 * s, 0.22 * s, 0.56 * s);
        canvas.drawPath(bottom, paint);
        line(0.22, 0.56, 0.32, 0.60);
        line(0.22, 0.56, 0.28, 0.68);
    }
  }

  @override
  bool shouldRepaint(covariant _HeaderGlyphPainter oldDelegate) =>
      oldDelegate.kind != kind;
}
