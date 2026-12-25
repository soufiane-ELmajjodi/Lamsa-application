import 'dart:ui';

import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';
import '../theme/app_theme.dart';

/// The service families drawn by [ServiceCategoryIcon].
enum ServiceCategoryKind {
  all,
  haircut,
  beard,
  shaving,
  womensHair,
  color,
  facial,
  massage,
  nails,
  pedicure,
  waxing,
  makeup,
  beauty,
}

ServiceCategoryKind serviceCategoryKindFor(
  String slug,
  String name, {
  ServiceCategoryKind fallback = ServiceCategoryKind.all,
}) {
  final key = '${slug.toLowerCase()} ${name.toLowerCase()}';
  if (key.contains('pedicure') ||
      key.contains('pédicure') ||
      key.contains('foot') ||
      key.contains('pied')) {
    return ServiceCategoryKind.pedicure;
  }
  if (key.contains('rasage') ||
      key.contains('shaving') ||
      key.contains('rase')) {
    return ServiceCategoryKind.shaving;
  }
  if (key.contains('barbe') || key.contains('beard')) {
    return ServiceCategoryKind.beard;
  }
  if (key.contains('maquillage') || key.contains('makeup')) {
    return ServiceCategoryKind.makeup;
  }
  if (key.contains('thssina') ||
      key.contains('beaut') ||
      key.contains('hammam') ||
      key.contains('henn') ||
      key.contains('spa ')) {
    return ServiceCategoryKind.beauty;
  }
  if (key.contains('ongle') ||
      key.contains('nail') ||
      key.contains('manucure')) {
    return ServiceCategoryKind.nails;
  }
  if (key.contains('coiffure') ||
      key.contains('coiffage') ||
      key.contains('brushing') ||
      key.contains('femme') ||
      key.contains('hair')) {
    return ServiceCategoryKind.womensHair;
  }
  if (key.contains('coloration') ||
      key.contains('couleur') ||
      key.contains('color')) {
    return ServiceCategoryKind.color;
  }
  if (key.contains('visage') ||
      key.contains('facial') ||
      key.contains('peau') ||
      key.contains('skin') ||
      key.contains('soin')) {
    return ServiceCategoryKind.facial;
  }
  if (key.contains('massage')) return ServiceCategoryKind.massage;
  if (key.contains('epil') || key.contains('épil') || key.contains('wax')) {
    return ServiceCategoryKind.waxing;
  }
  if (key.contains('coupe') ||
      key.contains('dégradé') ||
      key.contains('degrade') ||
      key.contains('haircut')) {
    return ServiceCategoryKind.haircut;
  }
  return fallback;
}

/// Resolves a free-text service name ("Taille de barbe", "Pédicure"…) to its
/// glyph. Unknown beauty services fall back to the sparkles mark.
ServiceCategoryKind serviceKindForName(String name) =>
    serviceCategoryKindFor('', name, fallback: ServiceCategoryKind.beauty);

Color serviceCategoryColor(ServiceCategoryKind kind) {
  return switch (kind) {
    ServiceCategoryKind.haircut ||
    ServiceCategoryKind.beard ||
    ServiceCategoryKind.shaving => const Color(0xFF3E6B9F), // bleu hommes
    ServiceCategoryKind.womensHair ||
    ServiceCategoryKind.nails ||
    ServiceCategoryKind.pedicure ||
    ServiceCategoryKind.waxing ||
    ServiceCategoryKind.makeup => const Color(0xFFC46A85), // rose femmes
    _ => const Color(0xFFB8934A), // or Lamsa, unisexe
  };
}

/// The glyph colour under the active app theme.
///
/// Neutral keeps the blue/pink/gold family coding; a men/women mood draws every
/// category in the global accent so the whole screen shares one gesture.
Color serviceCategoryDisplayColor(
  AppPalette palette,
  ServiceCategoryKind kind,
) {
  if (!palette.isNeutral) return palette.accent;
  return serviceCategoryColor(kind);
}

/// Dark glass lighting shared by the service icon medallions.
abstract final class _IconGlass {
  static const violet = Color(0xFF8B5CF6);
  static const violetLight = Color(0xFFC4B5FD);
  static const blueLight = Color(0xFFA9CAF5);
  static const roseLight = Color(0xFFF3B8CC);
  static const goldLight = Color(0xFFF6E0A8);
  static const panelTop = Color(0xFF1A1236);
  static const panelMid = Color(0xFF101430);
  static const panelBottom = Color(0xFF0A0E21);
}

/// Light pastel glyph colour that reads on the dark glass medallions. In a
/// men/women mood the global accent is lightened to stay legible on ink.
Color serviceCategoryGlyphColor(
  AppPalette palette,
  ServiceCategoryKind kind,
) {
  if (!palette.isNeutral) {
    return Color.lerp(palette.accent, Colors.white, palette.isDark ? 0.25 : 0.55)!;
  }
  return switch (kind) {
    ServiceCategoryKind.haircut ||
    ServiceCategoryKind.beard ||
    ServiceCategoryKind.shaving => _IconGlass.blueLight,
    ServiceCategoryKind.womensHair ||
    ServiceCategoryKind.nails ||
    ServiceCategoryKind.pedicure ||
    ServiceCategoryKind.waxing ||
    ServiceCategoryKind.makeup => _IconGlass.roseLight,
    _ => _IconGlass.goldLight,
  };
}

/// Premium dark glass medallion carrying a fine-line service glyph.
///
/// Blurred backdrop, translucent ink panel with violet and category-coloured
/// lighting, a thin gradient ring and a soft halo — the same visual family as
/// the dark glass salon and feed cards.
class ServiceCategoryIcon extends StatelessWidget {
  const ServiceCategoryIcon({
    super.key,
    required this.kind,
    this.size = 52,
    this.selected = false,
  });

  final ServiceCategoryKind kind;
  final double size;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final family = serviceCategoryDisplayColor(palette, kind);
    final ringColor = palette.isNeutral ? family : palette.accent;
    final glyphColor = serviceCategoryGlyphColor(palette, kind);
    final border = selected ? 1.6 : 1.1;
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(border),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: selected ? 0.82 : 0.52),
            ringColor.withValues(alpha: selected ? 0.95 : 0.55),
            (palette.isNeutral ? _IconGlass.violet : ringColor).withValues(
              alpha: selected ? 0.80 : 0.42,
            ),
            Colors.white.withValues(alpha: 0.12),
          ],
          stops: const [0.0, 0.34, 0.72, 1.0],
        ),
        boxShadow: [
          BoxShadow(
            color: ringColor.withValues(alpha: selected ? 0.42 : 0.22),
            blurRadius: selected ? 16 : 12,
            spreadRadius: 0.5,
            offset: const Offset(0, 5),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      _IconGlass.panelTop.withValues(alpha: 0.94),
                      _IconGlass.panelMid.withValues(alpha: 0.92),
                      _IconGlass.panelBottom.withValues(alpha: 0.96),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: -size * 0.32,
                left: -size * 0.28,
                child: _IconOrb(
                  size: size * 0.92,
                  color: _IconGlass.violet.withValues(alpha: 0.46),
                ),
              ),
              Positioned(
                bottom: -size * 0.34,
                right: -size * 0.30,
                child: _IconOrb(
                  size: size * 0.96,
                  color: ringColor.withValues(alpha: 0.42),
                ),
              ),
              Positioned(
                top: 1.2,
                left: size * 0.24,
                right: size * 0.24,
                child: IgnorePointer(
                  child: Container(
                    height: 1,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.white.withValues(alpha: 0),
                          Colors.white.withValues(alpha: selected ? 0.6 : 0.42),
                          Colors.white.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(size * 0.20),
                child: CustomPaint(
                  painter: _CategoryGlyphPainter(
                    kind: kind,
                    color: glyphColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IconOrb extends StatelessWidget {
  const _IconOrb({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}

/// A bare fine-line service glyph, for use inside custom containers.
class ServiceGlyph extends StatelessWidget {
  const ServiceGlyph({
    super.key,
    required this.kind,
    this.size = 24,
    this.color,
  });

  final ServiceCategoryKind kind;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _CategoryGlyphPainter(
          kind: kind,
          color: color ?? serviceCategoryGlyphColor(palette, kind),
        ),
      ),
    );
  }
}

/// Rounded-square dark glass badge carrying a service glyph, used in service
/// lists, booking steps and reservation cards.
class ServiceGlyphBadge extends StatelessWidget {
  const ServiceGlyphBadge({
    super.key,
    required this.kind,
    this.size = 42,
    this.radius = 13,
    this.background,
    this.color,
  });

  final ServiceCategoryKind kind;
  final double size;
  final double radius;
  final Color? background;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final family = serviceCategoryDisplayColor(palette, kind);
    final ringColor = palette.isNeutral ? family : palette.accent;
    final glyphColor = color ?? serviceCategoryGlyphColor(palette, kind);
    const border = 1.1;
    final borderRadius = BorderRadius.circular(radius);
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(border),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius + border),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.46),
            ringColor.withValues(alpha: 0.52),
            (palette.isNeutral ? _IconGlass.violetLight : ringColor)
                .withValues(alpha: 0.38),
            Colors.white.withValues(alpha: 0.10),
          ],
          stops: const [0.0, 0.34, 0.72, 1.0],
        ),
        boxShadow: [
          BoxShadow(
            color: ringColor.withValues(alpha: 0.22),
            blurRadius: 10,
            spreadRadius: 0.5,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: background,
                  gradient: background != null
                      ? null
                      : LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            _IconGlass.panelTop.withValues(alpha: 0.94),
                            _IconGlass.panelMid.withValues(alpha: 0.92),
                            _IconGlass.panelBottom.withValues(alpha: 0.96),
                          ],
                        ),
                ),
              ),
              Positioned(
                top: -size * 0.34,
                left: -size * 0.28,
                child: _IconOrb(
                  size: size * 0.9,
                  color: _IconGlass.violet.withValues(alpha: 0.42),
                ),
              ),
              Positioned(
                bottom: -size * 0.38,
                right: -size * 0.30,
                child: _IconOrb(
                  size: size * 0.94,
                  color: ringColor.withValues(alpha: 0.42),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(size * 0.20),
                child: CustomPaint(
                  painter: _CategoryGlyphPainter(
                    kind: kind,
                    color: glyphColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Circular category shortcut with a label below, used in the feed and Explorer.
class ServiceCategoryOrb extends StatelessWidget {
  const ServiceCategoryOrb({
    super.key,
    required this.kind,
    required this.label,
    required this.selected,
    required this.onTap,
    this.dark = false,
    this.size = 52,
  });

  final ServiceCategoryKind kind;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool dark;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final labelColor = selected
        ? palette.accent
        : (dark ? Colors.white : palette.ink);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: SizedBox(
        width: 74,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ServiceCategoryIcon(
                  kind: kind,
                  size: size,
                  selected: selected,
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 24,
                  child: Center(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: labelColor,
                        fontSize: 10,
                        fontWeight: selected
                            ? FontWeight.w800
                            : FontWeight.w600,
                        height: 1.15,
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

class _CategoryGlyphPainter extends CustomPainter {
  _CategoryGlyphPainter({required this.kind, required this.color});

  final ServiceCategoryKind kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.07
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    final soft = Paint()
      ..color = color.withValues(alpha: 0.16)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    Offset p(double x, double y) => Offset(x * s, y * s);
    void line(double x1, double y1, double x2, double y2) =>
        canvas.drawLine(p(x1, y1), p(x2, y2), stroke);
    void dot(double x, double y, double r) =>
        canvas.drawCircle(p(x, y), r * s, fill);
    void ring(double x, double y, double r) =>
        canvas.drawCircle(p(x, y), r * s, stroke);

    Path curve(List<List<double>> points) {
      final path = Path()..moveTo(points.first[0] * s, points.first[1] * s);
      for (var i = 1; i + 2 < points.length; i += 3) {
        path.cubicTo(
          points[i][0] * s,
          points[i][1] * s,
          points[i + 1][0] * s,
          points[i + 1][1] * s,
          points[i + 2][0] * s,
          points[i + 2][1] * s,
        );
      }
      return path;
    }

    Path sparklePath(double x, double y, double r) => Path()
      ..moveTo(x * s, (y - r) * s)
      ..quadraticBezierTo(x * s, y * s, (x + r) * s, y * s)
      ..quadraticBezierTo(x * s, y * s, x * s, (y + r) * s)
      ..quadraticBezierTo(x * s, y * s, (x - r) * s, y * s)
      ..quadraticBezierTo(x * s, y * s, x * s, (y - r) * s);

    void sparkle(double x, double y, double r) =>
        canvas.drawPath(sparklePath(x, y, r), stroke);
    void softSparkle(double x, double y, double r) {
      final path = sparklePath(x, y, r);
      canvas.drawPath(path, soft);
      canvas.drawPath(path, stroke);
    }

    void solidSparkle(double x, double y, double r) =>
        canvas.drawPath(sparklePath(x, y, r), fill);

    switch (kind) {
      case ServiceCategoryKind.all:
        for (final (x, y) in const [
          (0.32, 0.32),
          (0.68, 0.32),
          (0.32, 0.68),
          (0.68, 0.68),
        ]) {
          final tile = RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: p(x, y),
              width: s * 0.22,
              height: s * 0.22,
            ),
            Radius.circular(s * 0.06),
          );
          canvas.drawRRect(tile, soft);
          canvas.drawRRect(tile, stroke);
        }
      case ServiceCategoryKind.haircut:
        canvas.drawCircle(p(0.29, 0.73), 0.095 * s, soft);
        canvas.drawCircle(p(0.71, 0.73), 0.095 * s, soft);
        ring(0.29, 0.73, 0.095);
        ring(0.71, 0.73, 0.095);
        line(0.36, 0.66, 0.85, 0.14);
        line(0.64, 0.66, 0.15, 0.14);
        dot(0.5, 0.46, 0.028);
      case ServiceCategoryKind.beard:
        // Handlebar moustache, the barber's mark for beard grooming.
        final moustache = Path()
          ..moveTo(0.5 * s, 0.37 * s)
          ..cubicTo(
            0.43 * s,
            0.32 * s,
            0.33 * s,
            0.32 * s,
            0.27 * s,
            0.38 * s,
          )
          ..cubicTo(
            0.22 * s,
            0.43 * s,
            0.24 * s,
            0.51 * s,
            0.3 * s,
            0.52 * s,
          )
          ..cubicTo(
            0.34 * s,
            0.53 * s,
            0.36 * s,
            0.49 * s,
            0.39 * s,
            0.46 * s,
          )
          ..cubicTo(
            0.43 * s,
            0.43 * s,
            0.47 * s,
            0.44 * s,
            0.5 * s,
            0.46 * s,
          )
          ..cubicTo(
            0.53 * s,
            0.44 * s,
            0.57 * s,
            0.43 * s,
            0.61 * s,
            0.46 * s,
          )
          ..cubicTo(
            0.64 * s,
            0.49 * s,
            0.66 * s,
            0.53 * s,
            0.7 * s,
            0.52 * s,
          )
          ..cubicTo(
            0.76 * s,
            0.51 * s,
            0.78 * s,
            0.43 * s,
            0.73 * s,
            0.38 * s,
          )
          ..cubicTo(
            0.67 * s,
            0.32 * s,
            0.57 * s,
            0.32 * s,
            0.5 * s,
            0.37 * s,
          )
          ..close();
        canvas.drawPath(moustache, soft);
        canvas.drawPath(moustache, stroke);
      case ServiceCategoryKind.shaving:
        // Barber's straight razor: wide curved blade + pivot + handle.
        final blade = Path()
          ..moveTo(0.4 * s, 0.62 * s)
          ..cubicTo(0.5 * s, 0.48 * s, 0.66 * s, 0.3 * s, 0.84 * s, 0.2 * s)
          ..cubicTo(0.76 * s, 0.42 * s, 0.62 * s, 0.56 * s, 0.46 * s, 0.68 * s)
          ..close();
        canvas.drawPath(blade, soft);
        canvas.drawPath(blade, stroke);
        canvas.drawPath(
          curve([
            const [0.48, 0.64],
            const [0.6, 0.52],
            const [0.72, 0.4],
            const [0.81, 0.29],
          ]),
          stroke,
        );
        final handle = Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.085
          ..strokeCap = StrokeCap.round
          ..isAntiAlias = true;
        canvas.drawLine(p(0.4, 0.62), p(0.16, 0.84), handle);
        ring(0.41, 0.61, 0.03);
      case ServiceCategoryKind.womensHair:
        // Hair brush with a soft handle and fine bristles.
        line(0.16, 0.84, 0.42, 0.58);
        ring(0.15, 0.85, 0.03);
        canvas.save();
        canvas.translate(0.63 * s, 0.37 * s);
        canvas.rotate(-0.6);
        final head = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: 0.32 * s,
            height: 0.17 * s,
          ),
          Radius.circular(0.085 * s),
        );
        canvas.drawRRect(head, soft);
        canvas.drawRRect(head, stroke);
        for (var i = -2; i <= 2; i++) {
          final x = i * 0.06 * s;
          canvas.drawLine(Offset(x, -0.08 * s), Offset(x, -0.15 * s), stroke);
        }
        canvas.drawLine(Offset(-0.16 * s, 0.015 * s), Offset(0.16 * s, 0.015 * s), stroke);
        canvas.restore();
      case ServiceCategoryKind.color:
        final palette = Rect.fromCenter(
          center: p(0.5, 0.55),
          width: s * 0.62,
          height: s * 0.5,
        );
        canvas.drawOval(palette, soft);
        canvas.drawOval(palette, stroke);
        canvas.drawOval(
          Rect.fromCenter(
            center: p(0.4, 0.62),
            width: s * 0.1,
            height: s * 0.08,
          ),
          stroke,
        );
        dot(0.42, 0.39, 0.026);
        dot(0.53, 0.35, 0.026);
        dot(0.64, 0.41, 0.026);
        dot(0.68, 0.51, 0.026);
      case ServiceCategoryKind.facial:
        // Serene face with closed eyes, for facial and skin treatments.
        final face = Rect.fromCenter(
          center: p(0.47, 0.5),
          width: s * 0.46,
          height: s * 0.56,
        );
        canvas.drawOval(face, soft);
        canvas.drawOval(face, stroke);
        canvas.drawPath(
          curve([
            const [0.32, 0.47],
            const [0.35, 0.51],
            const [0.39, 0.51],
            const [0.42, 0.47],
          ]),
          stroke,
        );
        canvas.drawPath(
          curve([
            const [0.52, 0.47],
            const [0.55, 0.51],
            const [0.59, 0.51],
            const [0.62, 0.47],
          ]),
          stroke,
        );
        canvas.drawPath(
          curve([
            const [0.47, 0.52],
            const [0.45, 0.57],
            const [0.46, 0.59],
            const [0.49, 0.59],
          ]),
          stroke,
        );
        canvas.drawPath(
          curve([
            const [0.4, 0.63],
            const [0.43, 0.67],
            const [0.51, 0.67],
            const [0.54, 0.63],
          ]),
          stroke,
        );
        softSparkle(0.8, 0.28, 0.06);
        solidSparkle(0.18, 0.62, 0.035);
      case ServiceCategoryKind.massage:
        final petal = curve([
          const [0.5, 0.18],
          const [0.4, 0.36],
          const [0.4, 0.48],
          const [0.5, 0.6],
          const [0.6, 0.48],
          const [0.6, 0.36],
          const [0.5, 0.18],
        ]);
        canvas.drawPath(petal, soft);
        canvas.drawPath(petal, stroke);
        canvas.drawPath(
          curve([
            const [0.5, 0.6],
            const [0.32, 0.58],
            const [0.23, 0.44],
            const [0.21, 0.3],
            const [0.38, 0.34],
            const [0.46, 0.46],
            const [0.5, 0.6],
          ]),
          stroke,
        );
        canvas.drawPath(
          curve([
            const [0.5, 0.6],
            const [0.68, 0.58],
            const [0.77, 0.44],
            const [0.79, 0.3],
            const [0.62, 0.34],
            const [0.54, 0.46],
            const [0.5, 0.6],
          ]),
          stroke,
        );
        canvas.drawPath(
          curve([
            const [0.22, 0.63],
            const [0.3, 0.8],
            const [0.7, 0.8],
            const [0.78, 0.63],
          ]),
          stroke,
        );
      case ServiceCategoryKind.nails:
        // Open hand with four fingers and a lifted thumb.
        final palm = Path()
          ..moveTo(0.34 * s, 0.5 * s)
          ..lineTo(0.34 * s, 0.7 * s)
          ..quadraticBezierTo(0.34 * s, 0.78 * s, 0.42 * s, 0.78 * s)
          ..lineTo(0.58 * s, 0.78 * s)
          ..quadraticBezierTo(0.66 * s, 0.78 * s, 0.66 * s, 0.7 * s)
          ..lineTo(0.66 * s, 0.5 * s);
        canvas.drawPath(palm, soft);
        canvas.drawPath(palm, stroke);
        for (final (x, top) in const [
          (0.385, 0.35),
          (0.465, 0.28),
          (0.545, 0.3),
          (0.625, 0.36),
        ]) {
          canvas.drawLine(p(x, 0.52), p(x, top), stroke);
        }
        canvas.drawPath(
          curve([
            const [0.34, 0.6],
            const [0.27, 0.58],
            const [0.24, 0.52],
            const [0.28, 0.46],
          ]),
          stroke,
        );
        softSparkle(0.8, 0.27, 0.055);
      case ServiceCategoryKind.waxing:
        // Two elegant legs in profile, feet pointing the same way.
        final back = Path()
          ..moveTo(0.52 * s, 0.14 * s)
          ..cubicTo(0.6 * s, 0.38 * s, 0.58 * s, 0.6 * s, 0.62 * s, 0.74 * s)
          ..quadraticBezierTo(0.78 * s, 0.78 * s, 0.82 * s, 0.82 * s)
          ..quadraticBezierTo(0.82 * s, 0.86 * s, 0.72 * s, 0.86 * s)
          ..quadraticBezierTo(0.64 * s, 0.86 * s, 0.6 * s, 0.82 * s)
          ..cubicTo(0.55 * s, 0.62 * s, 0.56 * s, 0.38 * s, 0.5 * s, 0.14 * s);
        canvas.drawPath(back, soft);
        canvas.drawPath(back, stroke);
        final front = Path()
          ..moveTo(0.34 * s, 0.14 * s)
          ..cubicTo(0.28 * s, 0.38 * s, 0.3 * s, 0.6 * s, 0.34 * s, 0.74 * s)
          ..quadraticBezierTo(0.46 * s, 0.78 * s, 0.5 * s, 0.82 * s)
          ..quadraticBezierTo(0.5 * s, 0.86 * s, 0.4 * s, 0.86 * s)
          ..quadraticBezierTo(0.34 * s, 0.86 * s, 0.32 * s, 0.82 * s)
          ..cubicTo(0.27 * s, 0.62 * s, 0.28 * s, 0.38 * s, 0.4 * s, 0.14 * s);
        canvas.drawPath(front, soft);
        canvas.drawPath(front, stroke);
        // Soft skirt hem keeps the illustration modest and elegant.
        canvas.drawPath(
          curve([
            const [0.3, 0.14],
            const [0.4, 0.09],
            const [0.6, 0.09],
            const [0.7, 0.14],
          ]),
          stroke,
        );
        softSparkle(0.82, 0.3, 0.06);
        solidSparkle(0.18, 0.55, 0.035);
      case ServiceCategoryKind.pedicure:
        {
          // A pair of delicate footprints.
          void footprint(double cx, double cy, double angle, double k) {
            canvas.save();
            canvas.translate(cx * s, cy * s);
            canvas.rotate(angle);
            final sole = Path()
              ..moveTo(-0.055 * k * s, -0.1 * k * s)
              ..cubicTo(
                -0.085 * k * s,
                -0.01 * k * s,
                -0.075 * k * s,
                0.1 * k * s,
                -0.04 * k * s,
                0.15 * k * s,
              )
              ..quadraticBezierTo(
                0,
                0.2 * k * s,
                0.04 * k * s,
                0.15 * k * s,
              )
              ..cubicTo(
                0.075 * k * s,
                0.1 * k * s,
                0.085 * k * s,
                -0.01 * k * s,
                0.055 * k * s,
                -0.1 * k * s,
              );
            canvas.drawPath(sole, soft);
            canvas.drawPath(sole, stroke);
            dot(-0.042 * k, -0.145 * k, 0.023 * k);
            dot(0.018 * k, -0.163 * k, 0.017 * k);
            dot(0.058 * k, -0.138 * k, 0.013 * k);
            canvas.restore();
          }

          footprint(0.37, 0.58, -0.26, 1);
          footprint(0.64, 0.48, 0.26, 0.94);
          softSparkle(0.82, 0.26, 0.055);
        }
      case ServiceCategoryKind.makeup:
        // Lipstick with a slanted bullet and a sparkle.
        final tube = RRect.fromRectAndRadius(
          Rect.fromLTWH(0.38 * s, 0.56 * s, 0.24 * s, 0.27 * s),
          Radius.circular(0.03 * s),
        );
        canvas.drawRRect(tube, soft);
        canvas.drawRRect(tube, stroke);
        line(0.38, 0.63, 0.62, 0.63);
        final bullet = Path()
          ..moveTo(0.42 * s, 0.56 * s)
          ..lineTo(0.42 * s, 0.38 * s)
          ..quadraticBezierTo(0.42 * s, 0.32 * s, 0.48 * s, 0.3 * s)
          ..lineTo(0.58 * s, 0.25 * s)
          ..lineTo(0.58 * s, 0.56 * s);
        canvas.drawPath(bullet, soft);
        canvas.drawPath(bullet, stroke);
        softSparkle(0.79, 0.29, 0.055);
      case ServiceCategoryKind.beauty:
        // A constellation of sparkles for beauty and well-being rituals.
        softSparkle(0.5, 0.44, 0.17);
        solidSparkle(0.76, 0.24, 0.065);
        sparkle(0.72, 0.7, 0.06);
        sparkle(0.24, 0.62, 0.05);
    }
  }

  @override
  bool shouldRepaint(covariant _CategoryGlyphPainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.color != color;
}
