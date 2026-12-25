import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/material.dart' as material;

import '../config/app_config.dart';
import '../l10n/app_text.dart';
import '../models/feed_post.dart';
import '../utils/formatters.dart';
import 'premium_glass.dart';
import 'premium_profile_card.dart';

/// Premium dark glass profile card overlaid at the bottom of a feed post.
///
/// Shows the author's circular avatar with a glowing violet-blue ring, a gold
/// crown "Pro" badge, the author and salon names, the caption and the
/// theme/price footer. Tapping the profile opens the salon like before.
class PostProfileCard extends StatelessWidget {
  const PostProfileCard({
    super.key,
    required this.post,
    required this.onOpenSalon,
  });

  final FeedPost post;
  final VoidCallback onOpenSalon;

  static const double radius = 24;

  @override
  Widget build(BuildContext context) {
    final authorName = post.author.name.isEmpty
        ? post.salon.name
        : post.author.name;
    final caption = post.caption;
    final hasCaption = caption != null && caption.isNotEmpty;
    final hasFooter = post.theme != null || post.salon.minPrice != null;

    return PremiumGlassPanel(
      key: const ValueKey('post-profile-card'),
      radius: radius,
      blur: 22,
      glow: 1.15,
      borderWidth: 1.2,
      borderOpacity: 1,
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              key: const ValueKey('post-profile-open'),
              onTap: onOpenSalon,
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    _GlowAvatar(
                      label: Formatters.initials(authorName),
                      imageUrl: post.author.avatarUrl,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: material.Text(
                                  authorName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const material.TextStyle(
                                    color: Colors.white,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.1,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 7),
                              const _ProBadge(),
                            ],
                          ),
                          const SizedBox(height: 3),
                          material.Text(
                            '${post.salon.name} · ${post.salon.city}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.68),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              letterSpacing: 0.15,
                              height: 1.25,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (hasCaption) ...[
            const SizedBox(height: 10),
            material.Text(
              caption,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: material.TextStyle(
                color: Colors.white.withValues(alpha: 0.92),
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.1,
                height: 1.45,
              ),
            ),
          ],
          if (hasFooter) ...[
            const SizedBox(height: 11),
            Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: post.theme == null
                        ? const SizedBox.shrink()
                        : _themeChip(post.theme!),
                  ),
                ),
                if (post.salon.minPrice != null) ...[
                  const SizedBox(width: 10),
                  Text(
                    'dès ${post.salon.minPrice!.round()} DH',
                    maxLines: 1,
                    style: const TextStyle(
                      color: PremiumColors.goldLight,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _themeChip(String theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            GlassColors.violet.withValues(alpha: 0.32),
            GlassColors.blue.withValues(alpha: 0.26),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Text(
        _themeLabel(theme),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  static String _themeLabel(String theme) {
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

/// Circular avatar with a glowing violet-to-blue gradient ring and a
/// `BoxFit.cover` photo crop, falling back to the author's initials.
class _GlowAvatar extends StatelessWidget {
  const _GlowAvatar({required this.label, this.imageUrl});

  final String label;
  final String? imageUrl;

  static const double _size = 54;

  @override
  Widget build(BuildContext context) {
    const ringWidth = 2.2;
    const gap = 2.0;
    final inner = _size - (ringWidth + gap) * 2;
    final hasImage = imageUrl != null && imageUrl!.trim().isNotEmpty;
    return Container(
      key: const ValueKey('post-profile-avatar'),
      width: _size,
      height: _size,
      padding: const EdgeInsets.all(ringWidth),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            GlassColors.blueLight,
            GlassColors.violet,
            GlassColors.blue,
            GlassColors.violetLight,
          ],
          stops: [0.0, 0.38, 0.72, 1.0],
        ),
        boxShadow: [
          BoxShadow(
            color: GlassColors.violet.withValues(alpha: 0.55),
            blurRadius: 16,
            spreadRadius: 0.5,
            offset: const Offset(-2, -2),
          ),
          BoxShadow(
            color: GlassColors.blue.withValues(alpha: 0.50),
            blurRadius: 18,
            spreadRadius: 0.5,
            offset: const Offset(2, 3),
          ),
        ],
      ),
      child: Container(
        padding: const EdgeInsets.all(gap),
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: GlassColors.seam,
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
  }

  Widget _initials(double diameter) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2A2360), Color(0xFF131A38)],
        ),
      ),
      child: Center(
        child: material.Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.clip,
          style: TextStyle(
            color: GlassColors.violetLight,
            fontSize: diameter * 0.34,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
  }
}

/// Gold crown plus "Pro" pill for professional authors.
class _ProBadge extends StatelessWidget {
  const _ProBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('post-profile-pro-badge'),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            PremiumColors.gold.withValues(alpha: 0.28),
            PremiumColors.goldDeep.withValues(alpha: 0.16),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: PremiumColors.gold.withValues(alpha: 0.55)),
        boxShadow: [
          BoxShadow(
            color: PremiumColors.gold.withValues(alpha: 0.22),
            blurRadius: 10,
            spreadRadius: 0.5,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _CrownGlyph(key: ValueKey('post-profile-crown'), size: 11),
          const SizedBox(width: 3.5),
          const material.Text(
            'Pro',
            style: material.TextStyle(
              color: PremiumColors.goldLight,
              fontSize: 9.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.4,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _CrownGlyph extends StatelessWidget {
  const _CrownGlyph({super.key, this.size = 11});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 0.86,
      child: const CustomPaint(painter: _CrownPainter()),
    );
  }
}

class _CrownPainter extends CustomPainter {
  const _CrownPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          PremiumColors.goldLight,
          PremiumColors.gold,
          PremiumColors.goldDeep,
        ],
      ).createShader(Offset.zero & size);
    final body = Path()
      ..moveTo(w * 0.12, h * 0.74)
      ..lineTo(w * 0.05, h * 0.24)
      ..lineTo(w * 0.31, h * 0.48)
      ..lineTo(w * 0.50, h * 0.08)
      ..lineTo(w * 0.69, h * 0.48)
      ..lineTo(w * 0.95, h * 0.24)
      ..lineTo(w * 0.88, h * 0.74)
      ..close();
    canvas.drawPath(body, paint);
    final base = RRect.fromRectAndRadius(
      Rect.fromLTRB(w * 0.10, h * 0.80, w * 0.90, h * 0.96),
      Radius.circular(h * 0.07),
    );
    canvas.drawRRect(base, paint);
  }

  @override
  bool shouldRepaint(covariant _CrownPainter oldDelegate) => false;
}
