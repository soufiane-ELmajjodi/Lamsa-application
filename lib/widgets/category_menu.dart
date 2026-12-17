import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';
import '../models/salon.dart';
import '../theme/app_theme.dart';
import 'service_category_icon.dart';

/// A compact category launcher for the top-right of the feed.
///
/// Closed, it shows only the selected category's fine-line icon. Tapping or
/// hovering opens a dark glass panel listing every category with its label.
class CategoryMenu extends StatefulWidget {
  const CategoryMenu({
    super.key,
    required this.categories,
    required this.selectedSlug,
    required this.onSelected,
  });

  final List<Category> categories;
  final String? selectedSlug;
  final ValueChanged<String?> onSelected;

  @override
  State<CategoryMenu> createState() => _CategoryMenuState();
}

class _CategoryMenuState extends State<CategoryMenu> {
  final MenuController _controller = MenuController();

  Category? get _selected {
    final slug = widget.selectedSlug;
    if (slug == null) return null;
    for (final category in widget.categories) {
      if (category.slug == slug) return category;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    final kind = selected == null
        ? ServiceCategoryKind.all
        : serviceCategoryKindFor(selected.slug, selected.name);
    final label = selected?.name ?? 'Tout';
    final rows = widget.categories.length + 1;
    final panelHeight = (58 + rows * 52 + 10).clamp(140, 320).toDouble();

    return MenuAnchor(
      controller: _controller,
      alignmentOffset: const Offset(0, 8),
      style: const MenuStyle(
        backgroundColor: WidgetStatePropertyAll(Color(0xF21A1A1A)),
        surfaceTintColor: WidgetStatePropertyAll(Colors.transparent),
        shadowColor: WidgetStatePropertyAll(Colors.black54),
        elevation: WidgetStatePropertyAll(22.0),
        padding: WidgetStatePropertyAll(EdgeInsets.zero),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(22)),
            side: BorderSide(color: Colors.white24),
          ),
        ),
      ),
      menuChildren: [
        SizedBox(
          width: 252,
          height: panelHeight,
          child: _CategoryPanel(
            categories: widget.categories,
            selectedSlug: widget.selectedSlug,
            onSelected: (slug) {
              widget.onSelected(slug);
              _controller.close();
            },
            onClose: _controller.close,
          ),
        ),
      ],
      builder: (context, controller, child) {
        return Semantics(
          button: true,
          label: '${context.tr('Catégories')} · ${context.tr(label)}',
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) {
              if (!controller.isOpen) controller.open();
            },
            child: GestureDetector(
              key: const Key('category-menu-toggle'),
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (controller.isOpen) {
                  controller.close();
                } else {
                  controller.open();
                }
              },
              child: Container(
                height: 46,
                padding: const EdgeInsetsDirectional.only(start: 6, end: 8),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.30),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white24),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black45,
                      blurRadius: 18,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ServiceCategoryIcon(
                      kind: kind,
                      size: 34,
                      selected: true,
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: Colors.white70,
                      size: 17,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CategoryPanel extends StatelessWidget {
  const _CategoryPanel({
    required this.categories,
    required this.selectedSlug,
    required this.onSelected,
    required this.onClose,
  });

  final List<Category> categories;
  final String? selectedSlug;
  final ValueChanged<String?> onSelected;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 4),
          child: Row(
            children: [
              Text(
                'Catégories',
                style: text.titleSmall?.copyWith(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: context.tr('Fermer'),
                onPressed: onClose,
                icon: const Icon(
                  Icons.close_rounded,
                  color: Colors.white70,
                  size: 18,
                ),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: Colors.white12),
        const SizedBox(height: 4),
        Expanded(
          child: ListView.builder(
            primary: false,
            padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
            itemCount: categories.length + 1,
            itemBuilder: (context, index) {
              final category = index == 0 ? null : categories[index - 1];
              final slug = category?.slug;
              final selected = selectedSlug == slug;
              final kind = category == null
                  ? ServiceCategoryKind.all
                  : serviceCategoryKindFor(category.slug, category.name);
              final label = category?.name ?? 'Tout';
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Semantics(
                  button: true,
                  selected: selected,
                  label: context.tr(label),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelected(slug),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      height: 48,
                      padding: const EdgeInsetsDirectional.only(
                        start: 8,
                        end: 8,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? palette.accent.withValues(alpha: 0.16)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Row(
                        children: [
                          ServiceCategoryIcon(
                            kind: kind,
                            size: 34,
                            selected: selected,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: selected
                                    ? palette.accent
                                    : Colors.white.withValues(alpha: 0.86),
                                fontSize: 12.5,
                                fontWeight: selected
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                              ),
                            ),
                          ),
                          if (selected)
                            Icon(
                              Icons.check_rounded,
                              color: palette.accent,
                              size: 17,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
