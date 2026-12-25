import 'dart:ui';

import 'package:flutter/material.dart' hide Text;

import '../theme/app_theme.dart';

/// Violet and blue lighting palette shared by the premium dark glass cards.
abstract final class GlassColors {
  static const violet = Color(0xFF8B5CF6);
  static const violetLight = Color(0xFFC4B5FD);
  static const indigo = Color(0xFF6366F1);
  static const blue = Color(0xFF4F9DF7);
  static const blueLight = Color(0xFF7DD3FC);
  static const panelTop = Color(0xFF171034);
  static const panelMid = Color(0xFF0F1330);
  static const panelBottom = Color(0xFF0A0E21);
  static const seam = Color(0xFF0B0E20);
}

/// Premium dark glass panel shared by the feed profile card and every salon
/// card: blurred backdrop, translucent deep-violet panel, violet and blue
/// gradient lighting, a thin subtle gradient border and a soft two-tone glow.
class PremiumGlassPanel extends StatelessWidget {
  const PremiumGlassPanel({
    super.key,
    required this.child,
    this.radius = 22,
    this.padding = EdgeInsets.zero,
    this.blur = 18,
    this.glow = 1,
    this.selected = false,
    this.margin,
    this.borderWidth = defaultBorderWidth,
    this.borderOpacity = defaultBorderOpacity,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final double blur;

  /// Scales the outer violet/blue halo. 0 disables it, 1 is the default.
  final double glow;

  /// Highlights the gradient border with the active palette accent.
  final bool selected;
  final EdgeInsetsGeometry? margin;

  /// Thickness of the hairline gradient border around the panel.
  final double borderWidth;

  /// Scales the border and highlight opacity. Lower values keep the edge of
  /// the glass barely-there while the panel itself stays translucent.
  final double borderOpacity;

  /// Hairline default used by the salon cards.
  static const double defaultBorderWidth = 0.8;
  static const double defaultBorderOpacity = 0.55;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final halo = glow.clamp(0.0, 1.5);
    final edge = borderWidth.clamp(0.3, 3.0);
    // Selected cards keep a readable accent edge even with the subtle default.
    final edgeAlpha = (selected ? 0.95 : borderOpacity).clamp(0.0, 1.5);
    final borderRadius = BorderRadius.circular(radius);
    final accentBorder = selected ? palette.accent : null;
    return Container(
      margin: margin,
      padding: EdgeInsets.all(edge),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius + edge),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.52 * edgeAlpha),
            (accentBorder ?? GlassColors.violetLight).withValues(
              alpha: 0.55 * edgeAlpha,
            ),
            (accentBorder ?? GlassColors.blue).withValues(
              alpha: 0.52 * edgeAlpha,
            ),
            Colors.white.withValues(alpha: 0.10 * edgeAlpha),
          ],
          stops: const [0.0, 0.32, 0.68, 1.0],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.36),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
          if (halo > 0) ...[
            BoxShadow(
              color: GlassColors.violet.withValues(alpha: 0.26 * halo),
              blurRadius: 22,
              spreadRadius: 0.5,
              offset: const Offset(-4, 8),
            ),
            BoxShadow(
              color: GlassColors.blue.withValues(alpha: 0.22 * halo),
              blurRadius: 24,
              spreadRadius: 0.5,
              offset: const Offset(6, 10),
            ),
          ],
        ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Stack(
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        GlassColors.panelTop.withValues(alpha: 0.90),
                        GlassColors.panelMid.withValues(alpha: 0.88),
                        GlassColors.panelBottom.withValues(alpha: 0.93),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: -68,
                left: -46,
                child: IgnorePointer(
                  child: _GlassOrb(
                    size: 156,
                    color: GlassColors.violet.withValues(alpha: 0.38),
                  ),
                ),
              ),
              Positioned(
                top: -76,
                right: -52,
                child: IgnorePointer(
                  child: _GlassOrb(
                    size: 164,
                    color: GlassColors.blue.withValues(alpha: 0.32),
                  ),
                ),
              ),
              Positioned(
                bottom: -82,
                right: 30,
                child: IgnorePointer(
                  child: _GlassOrb(
                    size: 144,
                    color: GlassColors.indigo.withValues(alpha: 0.20),
                  ),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        stops: const [0.0, 0.42, 1.0],
                        colors: [
                          Colors.white.withValues(alpha: 0.07),
                          Colors.white.withValues(alpha: 0),
                          Colors.white.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 18,
                right: 18,
                child: IgnorePointer(
                  child: Container(
                    height: 1,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.white.withValues(alpha: 0),
                          Colors.white.withValues(
                            alpha: 0.48 * edgeAlpha.clamp(0.0, 1.0),
                          ),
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

class _GlassOrb extends StatelessWidget {
  const _GlassOrb({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
        ),
      ),
    );
  }
}
