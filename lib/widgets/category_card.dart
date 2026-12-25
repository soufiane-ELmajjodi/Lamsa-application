import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';

import '../models/salon.dart';
import '../theme/app_theme.dart';
import 'service_category_icon.dart';

class CategoryCard extends StatelessWidget {
  const CategoryCard({
    super.key,
    required this.category,
    required this.onTap,
    this.selected = false,
    this.width,
    this.compact = false,
  });

  final Category category;
  final VoidCallback onTap;
  final bool selected;

  /// Fixed width in horizontal lists; null stretches to the parent constraints
  /// so the card can sit in a responsive grid.
  final double? width;

  /// Row layout (icon beside the label) for the home-page services grid.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    // The selected card is always dark with white text (palette.ink turns
    // light in dark mode and would give light-on-light text).
    const selectedSurface = Color(0xFF151515);
    final nameColor = selected ? Colors.white : palette.ink;
    final subtitleColor = selected ? Colors.white70 : palette.muted;

    final iconCircle = ServiceCategoryIcon(
      kind: serviceCategoryKindFor(category.slug, category.name),
      size: compact ? 40 : 44,
      selected: selected,
    );
    final name = Text(
      category.name,
      style: text.titleSmall?.copyWith(
        color: nameColor,
        fontSize: compact ? 12.5 : 13.5,
        fontWeight: FontWeight.w800,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    final subtitle = Text(
      category.subtitle,
      style: text.bodySmall?.copyWith(
        color: subtitleColor,
        fontSize: compact ? 10 : 10.5,
        height: 1.25,
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );

    return Semantics(
      button: true,
      label: '${context.tr(category.name)}, ${context.tr(category.subtitle)}',
      child: Material(
        color: selected ? selectedSurface : palette.surface,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Container(
            width: width ?? 146,
            padding: EdgeInsets.all(compact ? 12 : 14),
            decoration: BoxDecoration(
              border: Border.all(
                color: selected ? selectedSurface : palette.border,
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: compact
                ? Row(
                    children: [
                      iconCircle,
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [name, const SizedBox(height: 2), subtitle],
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      iconCircle,
                      const Spacer(),
                      name,
                      const SizedBox(height: 2),
                      subtitle,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
