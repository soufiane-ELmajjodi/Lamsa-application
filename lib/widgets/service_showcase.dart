import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';
import '../models/salon.dart';
import '../theme/app_theme.dart';

/// One photo card of the welcome service showcase.
class ShowcaseService {
  const ShowcaseService({required this.label, required this.asset});

  /// French source label, translated by the app `Text` shim.
  final String label;
  final String asset;
}

/// Women's service photos shown in the "Pour elle" section.
const showcaseWomenServices = <ShowcaseService>[
  ShowcaseService(
    label: 'Soins du visage',
    asset: 'assets/images/service_soins_visage_femme.jpg',
  ),
  ShowcaseService(
    label: 'Manucure',
    asset: 'assets/images/service_manucure.jpg',
  ),
  ShowcaseService(
    label: 'Nail art',
    asset: 'assets/images/service_nail_art.jpg',
  ),
  ShowcaseService(
    label: 'Vernis',
    asset: 'assets/images/service_vernis.jpg',
  ),
  ShowcaseService(
    label: 'Pédicure',
    asset: 'assets/images/service_pedicure.jpg',
  ),
  ShowcaseService(
    label: 'Soins des mains',
    asset: 'assets/images/service_soins_mains.jpg',
  ),
];

/// Men's service photos shown in the "Pour lui" section.
const showcaseMenServices = <ShowcaseService>[
  ShowcaseService(
    label: 'Coiffure',
    asset: 'assets/images/service_coiffure_homme.jpg',
  ),
  ShowcaseService(
    label: 'Dégradé',
    asset: 'assets/images/service_degrade.jpg',
  ),
  ShowcaseService(
    label: 'Taille de barbe',
    asset: 'assets/images/service_barbe.jpg',
  ),
  ShowcaseService(
    label: 'Soins du visage',
    asset: 'assets/images/service_soins_visage_homme.jpg',
  ),
  ShowcaseService(
    label: 'Manucure masculine',
    asset: 'assets/images/service_manucure_homme.jpg',
  ),
];

/// Rounded photo rail for the welcome page: realistic service images for
/// women or men, switched by the same Homme/Femme filter as the rest of the
/// app (`AudienceFilter`).
class ServiceShowcase extends StatelessWidget {
  const ServiceShowcase({
    super.key,
    required this.audience,
    required this.onAudienceChanged,
    this.cardHeight = 168,
    this.onServiceTap,
    this.showHeader = true,
    this.titleColor = Colors.white,
  });

  /// Active app audience. `all` displays the women's section by default.
  final AudienceFilter audience;
  final ValueChanged<AudienceFilter> onAudienceChanged;
  final double cardHeight;
  final ValueChanged<ShowcaseService>? onServiceTap;
  final bool showHeader;
  final Color titleColor;

  bool get _isMen => audience == AudienceFilter.men;

  /// The two-way Homme/Femme selection actually displayed by the filter.
  AudienceFilter get activeAudience =>
      _isMen ? AudienceFilter.men : AudienceFilter.women;

  List<ShowcaseService> get services =>
      _isMen ? showcaseMenServices : showcaseWomenServices;

  @override
  Widget build(BuildContext context) {
    final mood = AppPalette.darkFor(
      _isMen ? AppGenderTheme.men : AppGenderTheme.women,
    );
    final accent = mood.accent;
    final cardWidth = (cardHeight * 0.72).clamp(92.0, 124.0);
    final radius = cardHeight >= 140 ? 20.0 : 16.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showHeader) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _isMen ? 'Pour lui' : 'Pour elle',
                      style: TextStyle(
                        color: accent,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.7,
                        shadows: const [
                          Shadow(color: Color(0x99000000), blurRadius: 8),
                        ],
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _isMen ? 'Coiffure & soins' : 'Beauté & soins',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: titleColor,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                        shadows: const [
                          Shadow(
                            color: Color(0xAA000000),
                            blurRadius: 12,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _GenderFilter(
                value: activeAudience,
                accent: accent,
                onAccent: mood.onAccent,
                onChanged: onAudienceChanged,
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        SizedBox(
          height: cardHeight,
          child: KeyedSubtree(
            key: const ValueKey('service-showcase-rail'),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              layoutBuilder: (current, previous) => Stack(
                fit: StackFit.expand,
                children: [
                  ...previous,
                  ?current,
                ],
              ),
              child: ListView.separated(
                // A new audience starts the rail from the first service again.
                key: ValueKey(
                  'service-showcase-list-${activeAudience.apiValue}',
                ),
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: services.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final service = services[index];
                  return _ServicePhotoCard(
                    service: service,
                    width: cardWidth,
                    radius: radius,
                    accent: accent,
                    compact: cardHeight < 120,
                    onTap: onServiceTap == null
                        ? null
                        : () => onServiceTap!(service),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _GenderFilter extends StatelessWidget {
  const _GenderFilter({
    required this.value,
    required this.accent,
    required this.onAccent,
    required this.onChanged,
  });

  final AudienceFilter value;
  final Color accent;
  final Color onAccent;
  final ValueChanged<AudienceFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.24),
          width: 0.9,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _GenderPill(
            key: const ValueKey('showcase-filter-women'),
            label: 'Femmes',
            selected: value == AudienceFilter.women,
            accent: accent,
            onAccent: onAccent,
            onTap: () => onChanged(AudienceFilter.women),
          ),
          _GenderPill(
            key: const ValueKey('showcase-filter-men'),
            label: 'Hommes',
            selected: value == AudienceFilter.men,
            accent: accent,
            onAccent: onAccent,
            onTap: () => onChanged(AudienceFilter.men),
          ),
        ],
      ),
    );
  }
}

class _GenderPill extends StatelessWidget {
  const _GenderPill({
    super.key,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onAccent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final Color onAccent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? accent : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? onAccent : Colors.white70,
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }
}

class _ServicePhotoCard extends StatelessWidget {
  const _ServicePhotoCard({
    required this.service,
    required this.width,
    required this.radius,
    required this.accent,
    required this.compact,
    this.onTap,
  });

  final ShowcaseService service;
  final double width;
  final double radius;
  final Color accent;
  final bool compact;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            service.asset,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const ColoredBox(
              color: Color(0xFF1E1B18),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x00000000),
                  Color(0x12000000),
                  Color(0xE0000000),
                ],
                stops: [0.0, 0.45, 1.0],
              ),
            ),
          ),
          Positioned(
            left: 10,
            right: 10,
            bottom: compact ? 8 : 10,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 16,
                  height: 2.4,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                SizedBox(height: compact ? 4 : 6),
                Text(
                  service.label,
                  maxLines: compact ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: compact ? 10 : 11.5,
                    fontWeight: FontWeight.w800,
                    height: 1.18,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return Semantics(
      button: onTap != null,
      label: service.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: width,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.42),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
              BoxShadow(
                color: accent.withValues(alpha: 0.20),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.26),
              width: 0.9,
            ),
          ),
          child: content,
        ),
      ),
    );
  }
}
