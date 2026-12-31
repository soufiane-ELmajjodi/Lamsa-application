import 'dart:ui';

import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';

import '../theme/app_theme.dart';
import 'liquid_glass.dart';

class NavDestination {
  const NavDestination({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

const appDestinations = <NavDestination>[
  NavDestination(
    icon: Icons.home_outlined,
    activeIcon: Icons.home_rounded,
    label: 'Accueil',
  ),
  NavDestination(
    icon: Icons.explore_outlined,
    activeIcon: Icons.explore_rounded,
    label: 'Découvrir',
  ),
  NavDestination(
    icon: Icons.map_outlined,
    activeIcon: Icons.map_rounded,
    label: 'Carte',
  ),
  NavDestination(
    icon: Icons.favorite_border_rounded,
    activeIcon: Icons.favorite_rounded,
    label: 'Favoris',
  ),
  NavDestination(
    icon: Icons.calendar_month_outlined,
    activeIcon: Icons.calendar_month_rounded,
    label: 'Réservations',
  ),
  NavDestination(
    icon: Icons.chat_bubble_outline_rounded,
    activeIcon: Icons.chat_bubble_rounded,
    label: 'Messages',
  ),
  NavDestination(
    icon: Icons.person_outline_rounded,
    activeIcon: Icons.person_rounded,
    label: 'Profil',
  ),
];

/// Destinations around the floating Accueil orb. Favorites and Messages live
/// in the top header now; Profil stays in the bottom bar.
const _leftNavOrder = [1, 2];
const _rightNavOrder = [4, 6];

class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.favoriteCount = 0,
    this.bookingCount = 0,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final int favoriteCount;
  final int bookingCount;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final narrow = MediaQuery.sizeOf(context).width < 370;
    const barHeight = 70.0;
    const elevation = 18.0;
    const bottomGap = 8.0;
    final homeSize = narrow ? 54.0 : 60.0;

    return SizedBox(
      height: barHeight + elevation + bottomGap + bottomInset,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // The floating glass pill hosts every regular tab. The Home orb sits
          // above it, inside the same hit-test area.
          Positioned(
            left: 14,
            right: 14,
            top: elevation,
            height: barHeight,
            child: LiquidGlass(
              radius: 30,
              blur: 26,
              frost: 0.5,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        for (final pageIndex in _leftNavOrder)
                          Expanded(
                            child: _NavItem(
                              destination: appDestinations[pageIndex],
                              selected: pageIndex == currentIndex,
                              onTap: () => onTap(pageIndex),
                            ),
                          ),
                      ],
                    ),
                  ),
                  SizedBox(width: homeSize + 4),
                  Expanded(
                    child: Row(
                      children: [
                        for (final pageIndex in _rightNavOrder)
                          Expanded(
                            child: _NavItem(
                              destination: appDestinations[pageIndex],
                              selected: pageIndex == currentIndex,
                              badge: pageIndex == 4 ? bookingCount : 0,
                              onTap: () => onTap(pageIndex),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Center(
              child: _HoverLift(
                scale: 1.06,
                lift: 0.045,
                child: _FloatingHomeButton(
                  selected: currentIndex == 0,
                  size: homeSize,
                  onTap: () => onTap(0),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Glass, gender-accented Home orb that floats above the bar.
class _FloatingHomeButton extends StatelessWidget {
  const _FloatingHomeButton({
    required this.selected,
    required this.onTap,
    required this.size,
  });

  final bool selected;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final accent = palette.accent;
    final dark = palette.isDark;
    final fill = selected
        ? LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.alphaBlend(Colors.white.withValues(alpha: 0.2), accent),
              accent,
              Color.alphaBlend(Colors.black.withValues(alpha: 0.16), accent),
            ],
          )
        : LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: dark ? 0.16 : 0.68),
              Color.alphaBlend(
                accent.withValues(alpha: 0.2),
                Colors.white,
              ).withValues(alpha: dark ? 0.1 : 0.46),
              Colors.white.withValues(alpha: dark ? 0.06 : 0.3),
            ],
          );
    final ink = selected ? Colors.white : accent;
    return Semantics(
      button: true,
      selected: selected,
      label: context.tr('Accueil'),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: dark ? 0.38 : 0.84),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: selected ? 0.5 : 0.28),
                blurRadius: selected ? 28 : 20,
                offset: const Offset(0, 10),
              ),
              BoxShadow(
                color: palette.shadow,
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipOval(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                decoration: BoxDecoration(gradient: fill),
                child: Stack(
                  children: [
                    Positioned(
                      top: 1,
                      left: 14,
                      right: 14,
                      child: Container(
                        height: 1,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.white.withValues(alpha: 0),
                              Colors.white.withValues(
                                alpha: selected ? 0.82 : 0.65,
                              ),
                              Colors.white.withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            selected ? Icons.home_rounded : Icons.home_outlined,
                            color: ink,
                            size: size * 0.42,
                          ),
                          const SizedBox(height: 1),
                          Text(
                            'Accueil',
                            style: TextStyle(
                              color: ink,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.1,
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
        ),
      ),
    );
  }
}

class _NavItem extends StatefulWidget {
  const _NavItem({
    required this.destination,
    required this.selected,
    required this.onTap,
    this.badge = 0,
  });

  final NavDestination destination;
  final bool selected;
  final VoidCallback onTap;
  final int badge;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final dark = palette.isDark;
    final accent = palette.accent;
    final selected = widget.selected;
    final hovering = _hovered;
    final highlighted = selected || hovering;
    final capsuleGradient = selected
        ? LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              accent.withValues(alpha: dark ? 0.3 : 0.18),
              accent.withValues(alpha: dark ? 0.18 : 0.1),
            ],
          )
        : hovering
        ? LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: dark ? 0.16 : 0.62),
              Color.alphaBlend(
                accent.withValues(alpha: 0.12),
                Colors.white,
              ).withValues(alpha: dark ? 0.08 : 0.32),
              Colors.white.withValues(alpha: dark ? 0.06 : 0.22),
            ],
          )
        : LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.transparent, Colors.transparent],
          );

    return Semantics(
      button: true,
      selected: selected,
      label: context.tr(widget.destination.label),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(18),
          child: AnimatedSlide(
            offset: hovering ? const Offset(0, -0.045) : Offset.zero,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedScale(
                    key: ValueKey('nav-scale-${widget.destination.label}'),
                    scale: hovering ? 1.08 : 1,
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          width: 44,
                          height: 32,
                          decoration: BoxDecoration(
                            gradient: capsuleGradient,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: selected
                                  ? accent.withValues(alpha: 0.34)
                                  : hovering
                                  ? Colors.white.withValues(
                                      alpha: dark ? 0.28 : 0.76,
                                    )
                                  : Colors.transparent,
                            ),
                            boxShadow: highlighted
                                ? [
                                    BoxShadow(
                                      color: accent.withValues(
                                        alpha: selected ? 0.16 : 0.1,
                                      ),
                                      blurRadius: selected ? 12 : 16,
                                      offset: const Offset(0, 4),
                                    ),
                                  ]
                                : const [],
                          ),
                          alignment: Alignment.center,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              AnimatedOpacity(
                                opacity: hovering ? 1 : 0,
                                duration: const Duration(milliseconds: 180),
                                child: Align(
                                  alignment: Alignment.topCenter,
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Container(
                                      height: 1,
                                      width: 22,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            Colors.white.withValues(alpha: 0),
                                            Colors.white.withValues(
                                              alpha: dark ? 0.4 : 0.9,
                                            ),
                                            Colors.white.withValues(alpha: 0),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Icon(
                                selected
                                    ? widget.destination.activeIcon
                                    : widget.destination.icon,
                                color: highlighted ? accent : palette.inkSoft,
                                size: 22,
                              ),
                            ],
                          ),
                        ),
                        if (widget.badge > 0)
                          Positioned(
                            right: -2,
                            top: -3,
                            child: Container(
                              constraints: const BoxConstraints(
                                minWidth: 16,
                                minHeight: 16,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              decoration: BoxDecoration(
                                color: palette.gold,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                widget.badge > 9 ? '9+' : '${widget.badge}',
                                style: TextStyle(
                                  color: palette.onGold,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.destination.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: highlighted ? accent : palette.inkSoft,
                      fontSize: 8.6,
                      fontWeight: highlighted
                          ? FontWeight.w800
                          : FontWeight.w600,
                      letterSpacing: -0.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Gently lifts and scales its child while a mouse hovers it.
class _HoverLift extends StatefulWidget {
  const _HoverLift({required this.child, this.scale = 1.06, this.lift = 0.04});

  final Widget child;
  final double scale;
  final double lift;

  @override
  State<_HoverLift> createState() => _HoverLiftState();
}

class _HoverLiftState extends State<_HoverLift> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedSlide(
        offset: _hovered ? Offset(0, -widget.lift) : Offset.zero,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        child: AnimatedScale(
          scale: _hovered ? widget.scale : 1,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: widget.child,
        ),
      ),
    );
  }
}
