import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';

import '../theme/app_theme.dart';
import 'premium_profile_card.dart';

class RatingStars extends StatelessWidget {
  const RatingStars({
    super.key,
    required this.rating,
    this.reviewCount,
    this.size = 14,
    this.showCount = true,
    this.onDark = false,
  });

  final double rating;
  final int? reviewCount;
  final double size;
  final bool showCount;

  /// Forces light text and brand gold for dark glass surfaces.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    if (reviewCount == 0) {
      return Text(
        'Nouveau',
        style: TextStyle(
          color: onDark ? PremiumColors.goldLight : palette.goldDeep,
          fontSize: size,
          fontWeight: FontWeight.w800,
        ),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.star_rounded,
          color: onDark ? PremiumColors.gold : palette.gold,
          size: size + 2,
        ),
        const SizedBox(width: 3),
        Text(
          rating.toStringAsFixed(1),
          style: TextStyle(
            color: onDark ? Colors.white : palette.ink,
            fontSize: size,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (showCount && reviewCount != null) ...[
          const SizedBox(width: 4),
          Text(
            '($reviewCount)',
            style: TextStyle(
              color: onDark
                  ? Colors.white.withValues(alpha: 0.55)
                  : palette.muted,
              fontSize: size - 1,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }
}
