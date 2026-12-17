import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart' hide Text;

import '../config/app_config.dart';
import '../l10n/app_text.dart';

import '../models/salon.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'service_category_icon.dart';

/// Circular avatar with initials fallback and an optional gold ring.
class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    required this.label,
    this.imageUrl,
    this.size = 48,
    this.ring = false,
    this.onTap,
  });

  final String label;
  final String? imageUrl;
  final double size;
  final bool ring;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final avatar = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: palette.beigeSoft,
        border: ring ? Border.all(color: palette.gold, width: 2) : null,
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: imageUrl != null && imageUrl!.isNotEmpty
          ? CachedNetworkImage(
              imageUrl: AppConfig.mediaUrl(imageUrl!),
              fit: BoxFit.cover,
              width: size,
              height: size,
              errorWidget: (_, _, _) => _initials(palette),
            )
          : _initials(palette),
    );
    if (onTap == null) return avatar;
    return GestureDetector(onTap: onTap, child: avatar);
  }

  Widget _initials(AppPalette palette) {
    return Text(
      label,
      style: TextStyle(
        color: palette.goldDeep,
        fontSize: size * 0.34,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.2,
      ),
    );
  }
}

/// Empty/error state with an optional call to action.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: palette.beigeSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: palette.goldDeep, size: 32),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: text.headlineSmall?.copyWith(fontSize: 21),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(color: palette.muted),
            ),
            if (action != null) ...[const SizedBox(height: 22), action!],
          ],
        ),
      ),
    );
  }
}

/// Empty catalogue state shown when no real professional is listed yet.
class NoProfessionalsState extends StatelessWidget {
  const NoProfessionalsState({super.key, this.onRefresh, this.onJoin});

  final VoidCallback? onRefresh;
  final VoidCallback? onJoin;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(26, 34, 26, 28),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [palette.beigeSoft, palette.surface],
        ),
        border: Border.all(color: palette.border),
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: palette.shadow,
            blurRadius: 26,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [palette.gold, palette.beige],
              ),
              boxShadow: [
                BoxShadow(
                  color: palette.gold.withValues(alpha: 0.28),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Icon(
              Icons.storefront_rounded,
              color: palette.onGold,
              size: 40,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'LA COMMUNAUTÉ LAMSA',
            style: text.labelSmall?.copyWith(
              color: palette.goldDeep,
              letterSpacing: 1.8,
              fontSize: 9,
            ),
          ),
          const SizedBox(height: 10),
          Semantics(
            header: true,
            label: context.tr('Aucun professionnel disponible pour le moment.'),
            child: ExcludeSemantics(
              child: Text(
                'Aucun professionnel\ndisponible pour le moment.',
                textAlign: TextAlign.center,
                style: text.headlineSmall?.copyWith(fontSize: 24, height: 1.15),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Semantics(
            label: context.tr(
              'Soyez le premier à rejoindre notre communauté !',
            ),
            child: ExcludeSemantics(
              child: Text(
                'Soyez le premier à rejoindre notre communauté !',
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(
                  color: palette.muted,
                  height: 1.5,
                ),
              ),
            ),
          ),
          if (onRefresh != null || onJoin != null) ...[
            const SizedBox(height: 22),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                if (onRefresh != null)
                  OutlinedButton.icon(
                    onPressed: onRefresh,
                    icon: const Icon(Icons.refresh_rounded, size: 17),
                    label: const Text('Actualiser'),
                  ),
                if (onJoin != null)
                  FilledButton.icon(
                    onPressed: onJoin,
                    icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                    label: const Text('Créer un compte'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Tappable search field used on the home screen.
class PremiumSearchBar extends StatelessWidget {
  const PremiumSearchBar({
    super.key,
    required this.onTap,
    this.hint = 'Rechercher un salon, un soin…',
  });

  final VoidCallback onTap;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            border: Border.all(color: palette.border),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: palette.shadow,
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              Icon(Icons.search_rounded, color: palette.goldDeep, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  hint,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: palette.muted, fontSize: 13.5),
                ),
              ),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: palette.ink,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.tune_rounded,
                  color: palette.isDark ? palette.background : Colors.white,
                  size: 17,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Large editorial banner used at the top of the home page.
class PromoBanner extends StatelessWidget {
  const PromoBanner({
    super.key,
    required this.imageAsset,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.eyebrow = 'OFFRE DU MOMENT',
    this.actionLabel = 'Découvrir',
  });

  final String imageAsset;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String eyebrow;
  final String actionLabel;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Material(
      color: palette.ink,
      borderRadius: BorderRadius.circular(26),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 214,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(imageAsset, fit: BoxFit.cover),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [Color(0x33000000), Color(0xE6000000)],
                    stops: [0.1, 0.9],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: palette.gold,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        eyebrow,
                        style: TextStyle(
                          color: palette.onGold,
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      title,
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(
                            color: Colors.white,
                            fontSize: 27,
                            height: 1.05,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: Colors.white70, fontSize: 12.5),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Text(
                          actionLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            decoration: TextDecoration.underline,
                            decorationColor: Colors.white54,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Horizontal service card (home "services populaires").
class ServiceOfferCard extends StatelessWidget {
  const ServiceOfferCard({
    super.key,
    required this.offer,
    required this.onTap,
  });

  final ServiceOffer offer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          width: 190,
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            border: Border.all(color: palette.border),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ServiceGlyphBadge(
                kind: serviceKindForName(offer.service.name),
                size: 40,
                radius: 13,
              ),
              const SizedBox(height: 12),
              Text(
                offer.service.name,
                style: text.titleSmall?.copyWith(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                offer.salon.name,
                style: text.bodySmall?.copyWith(fontSize: 10.5),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: Formatters.price(offer.service.price),
                            style: text.labelMedium?.copyWith(
                              color: palette.ink,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          TextSpan(
                            text:
                                ' · ${Formatters.duration(offer.service.durationMin)}',
                            style: text.bodySmall?.copyWith(fontSize: 10),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.arrow_outward_rounded,
                    color: palette.goldDeep,
                    size: 16,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact professional card (home "top professionnels").
class TopProfessionalCard extends StatelessWidget {
  const TopProfessionalCard({
    super.key,
    required this.professional,
    required this.onTap,
  });

  final TopProfessional professional;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          width: 178,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            border: Border.all(color: palette.border),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AppAvatar(
                    label: Formatters.initials(professional.name),
                    imageUrl: professional.avatarUrl,
                    size: 46,
                    ring: true,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                professional.name,
                style: text.titleSmall?.copyWith(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                professional.role,
                style: text.bodySmall?.copyWith(fontSize: 10.5),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              Text(
                professional.salonName,
                style: text.bodySmall?.copyWith(
                  color: palette.goldDeep,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Premium segmented control for the Men / Women / All filter.
class AudienceTabs extends StatelessWidget {
  const AudienceTabs({super.key, required this.value, required this.onChanged});

  final AudienceFilter value;
  final ValueChanged<AudienceFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          for (final filter in AudienceFilter.values)
            Expanded(
              child: GestureDetector(
                // Make the whole segment tappable, including its empty
                // space, not just the label.
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(filter),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: value == filter
                        ? palette.accent
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    filter.label,
                    style: TextStyle(
                      color: value == filter
                          ? palette.onAccent
                          : palette.muted,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Small star + rating row used in dark headers.
class GoldRating extends StatelessWidget {
  const GoldRating({super.key, required this.rating, this.reviewCount});

  final double rating;
  final int? reviewCount;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.star_rounded, color: palette.gold, size: 15),
        const SizedBox(width: 3),
        Text(
          rating.toStringAsFixed(1),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (reviewCount != null) ...[
          const SizedBox(width: 3),
          Text(
            '($reviewCount)',
            style: const TextStyle(color: Colors.white60, fontSize: 11),
          ),
        ],
      ],
    );
  }
}
