import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';

import '../theme/app_theme.dart';

class RatingStars extends StatelessWidget {
  const RatingStars({
    super.key,
    required this.rating,
    this.reviewCount,
    this.size = 14,
    this.showCount = true,
  });

  final double rating;
  final int? reviewCount;
  final double size;
  final bool showCount;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    if (reviewCount == 0) {
      return Text(
        'Nouveau',
        style: TextStyle(
          color: palette.goldDeep,
          fontSize: size,
          fontWeight: FontWeight.w800,
        ),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.star_rounded, color: palette.gold, size: size + 2),
        const SizedBox(width: 3),
        Text(
          rating.toStringAsFixed(1),
          style: TextStyle(
            color: palette.ink,
            fontSize: size,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (showCount && reviewCount != null) ...[
          const SizedBox(width: 4),
          Text(
            '($reviewCount)',
            style: TextStyle(
              color: palette.muted,
              fontSize: size - 1,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }
}
