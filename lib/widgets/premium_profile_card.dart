import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart' hide Text;

import '../config/app_config.dart';
import '../l10n/app_text.dart';

/// Gold and blue brand accents used on premium dark profile surfaces.
abstract final class PremiumColors {
  static const goldLight = Color(0xFFF6E0A8);
  static const gold = Color(0xFFE4BE72);
  static const goldDeep = Color(0xFFB8934A);
  static const blueLight = Color(0xFFA9CAF5);
  static const blue = Color(0xFF6FA8EE);
  static const blueDeep = Color(0xFF3E6B9F);
  static const ink = Color(0xFF0B1220);
  static const inkTop = Color(0xFF121C2E);
  static const inkMid = Color(0xFF0C1424);
  static const inkBottom = Color(0xFF0A101C);

  static const goldBlue = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [goldLight, gold, blueLight, blue],
    stops: [0.0, 0.36, 0.68, 1.0],
  );
}

/// Premium dark glass panel: blurred backdrop, deep ink tint, soft gold and
/// blue halos, a lit specular edge and a hairline gradient border.
class DarkGlassCard extends StatelessWidget {
  const DarkGlassCard({
    super.key,
    required this.child,
    this.radius = 28,
    this.padding = const EdgeInsets.all(20),
    this.blur = 26,
    this.margin,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final double blur;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    return Container(
      margin: margin,
      padding: const EdgeInsets.all(1.1),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius + 1.1),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.42),
            PremiumColors.gold.withValues(alpha: 0.36),
            PremiumColors.blue.withValues(alpha: 0.36),
            Colors.white.withValues(alpha: 0.08),
          ],
          stops: const [0.0, 0.34, 0.68, 1.0],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF050912).withValues(alpha: 0.22),
            blurRadius: 34,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: PremiumColors.blue.withValues(alpha: 0.14),
            blurRadius: 28,
            spreadRadius: 0.5,
          ),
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
                        PremiumColors.inkTop.withValues(alpha: 0.92),
                        PremiumColors.inkMid.withValues(alpha: 0.88),
                        PremiumColors.inkBottom.withValues(alpha: 0.93),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: -76,
                right: -58,
                child: IgnorePointer(
                  child: _GlowOrb(
                    size: 210,
                    color: PremiumColors.blue.withValues(alpha: 0.22),
                  ),
                ),
              ),
              Positioned(
                bottom: -86,
                left: -54,
                child: IgnorePointer(
                  child: _GlowOrb(
                    size: 200,
                    color: PremiumColors.gold.withValues(alpha: 0.18),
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
                          Colors.white.withValues(alpha: 0.06),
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
                left: 24,
                right: 24,
                child: IgnorePointer(
                  child: Container(
                    height: 1,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.white.withValues(alpha: 0),
                          Colors.white.withValues(alpha: 0.5),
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

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.size, required this.color});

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

/// Perfectly circular profile image with a thin gold-to-blue gradient ring,
/// dark inner seam, `BoxFit.cover` cropping and a subtle two-tone glow.
class GradientRingAvatar extends StatelessWidget {
  const GradientRingAvatar({
    super.key,
    required this.label,
    this.imageUrl,
    this.size = 76,
    this.ringWidth = 2.4,
    this.gap = 2,
    this.glow = 0.55,
    this.onTap,
  });

  /// Initials shown when there is no photo (or while it loads/fails).
  final String label;
  final String? imageUrl;

  /// Outer diameter of the ring, in logical pixels.
  final double size;
  final double ringWidth;
  final double gap;

  /// 0 disables the halo, 1 is the full subtle glow.
  final double glow;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final inner = (size - (ringWidth + gap) * 2).clamp(8.0, size);
    final hasImage = imageUrl != null && imageUrl!.trim().isNotEmpty;
    final halo = glow.clamp(0.0, 1.0);
    final avatar = Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(ringWidth),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: PremiumColors.goldBlue,
        boxShadow: halo <= 0
            ? null
            : [
                BoxShadow(
                  color: PremiumColors.gold.withValues(alpha: 0.3 * halo),
                  blurRadius: 18,
                  spreadRadius: 0.5,
                  offset: const Offset(-2, -3),
                ),
                BoxShadow(
                  color: PremiumColors.blue.withValues(alpha: 0.3 * halo),
                  blurRadius: 20,
                  spreadRadius: 0.5,
                  offset: const Offset(2, 4),
                ),
              ],
      ),
      child: Container(
        padding: EdgeInsets.all(gap),
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: PremiumColors.ink,
        ),
        child: ClipOval(
          child: SizedBox(
            width: inner,
            height: inner,
            child: hasImage
                ? CachedNetworkImage(
                    imageUrl: AppConfig.mediaUrl(imageUrl!),
                    fit: BoxFit.cover,
                    width: inner,
                    height: inner,
                    fadeInDuration: const Duration(milliseconds: 180),
                    placeholder: (_, _) => _initials(inner),
                    errorWidget: (_, _, _) => _initials(inner),
                  )
                : _initials(inner),
          ),
        ),
      ),
    );
    if (onTap == null) return avatar;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(onTap: onTap, child: avatar),
    );
  }

  Widget _initials(double diameter) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1E2E49), Color(0xFF101A2C)],
        ),
      ),
      child: Center(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.clip,
          style: TextStyle(
            color: PremiumColors.goldLight,
            fontSize: diameter * 0.34,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
  }
}
