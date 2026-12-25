import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';

import '../models/salon.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'premium_glass.dart';
import 'premium_profile_card.dart';
import 'rating_stars.dart';
import 'salon_image.dart';

/// Compact salon card on a premium dark glass panel: blurred backdrop,
/// translucent violet panel, violet/blue lighting, hairline gradient border
/// and a soft two-tone glow. All the original information and actions
/// (favorite, rating, price, Google Maps provenance, booking) are kept.
class SalonCard extends StatelessWidget {
  const SalonCard({
    super.key,
    required this.salon,
    required this.onTap,
    this.onBook,
    this.compact = false,
    this.wide = false,
    this.heroTag,
    this.distanceOverride,
    this.onFavorite,
    this.isFavorite,
  });

  final Salon salon;
  final VoidCallback onTap;

  /// Null hides the booking CTA (provider accounts cannot book).
  final VoidCallback? onBook;
  final bool compact;
  final bool wide;
  final String? heroTag;
  final double? distanceOverride;
  final VoidCallback? onFavorite;
  final bool? isFavorite;

  bool get _favorite => isFavorite ?? salon.isFavorite;

  static const double _radius = 20;
  static const double _compactBaseHeight = 112;

  /// Total height of the compact horizontal card (including its glass
  /// border). It grows lightly with the user's text scale so labels stay
  /// readable and never overflow.
  static double compactHeight(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return _compactBaseHeight + ((scale - 1).clamp(0.0, 0.6) * 30);
  }

  @override
  Widget build(BuildContext context) {
    final note = salon.reviewCount > 0
        ? context.tr('Note ${salon.rating.toStringAsFixed(1)} sur 5.')
        : salon.googleRating != null
        ? context.tr(
            'Note Google ${salon.googleRating!.toStringAsFixed(1)} sur 5.',
          )
        : context.tr('Nouveau salon.');
    return Semantics(
      container: true,
      button: true,
      onTap: onTap,
      label: '${salon.name}. ${_locationText()}. $note',
      child: PremiumGlassPanel(
        radius: _radius,
        glow: compact ? 0.65 : 0.8,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(_radius),
            child: compact
                ? _buildCompact(context)
                : wide
                ? _buildWide(context)
                : _buildFull(context),
          ),
        ),
      ),
    );
  }

  Widget _buildFull(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _cover(context, height: 132, showBadge: true),
        Padding(
          padding: const EdgeInsets.fromLTRB(13, 11, 13, 12),
          child: _details(context, roomy: false),
        ),
      ],
    );
  }

  Widget _buildWide(BuildContext context) {
    return SizedBox(
      height: 152,
      child: Row(
        children: [
          SizedBox(
            width: 156,
            child: _cover(context, height: 152, showBadge: true),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: _details(context, roomy: true),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompact(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final height =
        compactHeight(context) - PremiumGlassPanel.defaultBorderWidth * 2;
    return SizedBox(
      height: height,
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: _cover(context, height: height, showBadge: false),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    salon.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleSmall?.copyWith(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.1,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _locationText(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.64),
                      fontSize: 10.5,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 3),
                  _ratingIndicator(context, size: 10.5),
                  const Spacer(),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          salon.minPrice == null
                              ? 'Prix sur demande'
                              : 'dès ${Formatters.price(salon.minPrice!)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.labelMedium?.copyWith(
                            color: salon.minPrice == null
                                ? Colors.white.withValues(alpha: 0.62)
                                : PremiumColors.goldLight,
                            fontSize: salon.minPrice == null ? 10.5 : 11.5,
                            fontWeight: FontWeight.w800,
                            height: 1.15,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      _bookArea(context, compact: true),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _details(BuildContext context, {required bool roomy}) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                salon.name,
                style: text.titleLarge?.copyWith(
                  color: Colors.white,
                  fontSize: roomy ? 19 : 16.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (_favorite)
              const Icon(
                Icons.favorite_rounded,
                color: PremiumColors.gold,
                size: 16,
              ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Icon(
              Icons.location_on_outlined,
              color: Colors.white.withValues(alpha: 0.55),
              size: 13,
            ),
            const SizedBox(width: 3),
            Expanded(
              child: Text(
                _locationText(),
                style: text.bodySmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.66),
                  fontSize: 11.5,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            _ratingIndicator(context, size: roomy ? 11.5 : 11),
          ],
        ),
        const SizedBox(height: 9),
        _serviceChips(context),
        if (roomy) const Spacer() else const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (salon.minPrice != null) ...[
                    Text(
                      'À PARTIR DE',
                      style: text.labelSmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.52),
                        letterSpacing: 1.0,
                        fontSize: 8,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      Formatters.price(salon.minPrice!),
                      style: text.titleMedium?.copyWith(
                        color: PremiumColors.goldLight,
                        fontSize: roomy ? 18 : 15.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ] else
                    Text(
                      'Prix sur demande',
                      style: text.titleSmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.62),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
            _bookArea(context, compact: !roomy),
          ],
        ),
      ],
    );
  }

  /// Google-imported fiches have no Lamsa reviews yet: show their Google
  /// rating explicitly instead of passing it off as a first-party rating.
  Widget _ratingIndicator(BuildContext context, {required double size}) {
    final googleRating = salon.googleRating;
    if (salon.reviewCount == 0 && googleRating != null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.star_rounded, color: PremiumColors.gold, size: size + 2),
          const SizedBox(width: 2),
          Text(
            googleRating.toStringAsFixed(1),
            style: TextStyle(
              color: Colors.white,
              fontSize: size - 0.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 3),
          Text(
            'Google',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.55),
              fontSize: size - 2.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      );
    }
    return RatingStars(
      rating: salon.rating,
      reviewCount: salon.reviewCount,
      size: size,
      onDark: true,
    );
  }

  /// An imported place without services cannot be booked yet; show its
  /// provenance instead of a dead "Réserver" button.
  Widget _bookArea(BuildContext context, {bool compact = false}) {
    if (salon.isGoogleImported && !salon.isBookable) {
      return Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 10,
          vertical: compact ? 5 : 7,
        ),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.map_outlined,
              color: PremiumColors.goldLight,
              size: compact ? 12 : 14,
            ),
            const SizedBox(width: 4),
            Text(
              'Google Maps',
              style: TextStyle(
                color: PremiumColors.goldLight,
                fontSize: compact ? 9.5 : 10.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
    }
    if (onBook == null) return const SizedBox.shrink();
    // A salon without any published service cannot be booked yet: show a
    // passive "Bientôt" pill instead of a dead booking button.
    if (!salon.isBookable) return _soonPill(compact: compact);
    return _bookPill(context, compact: compact);
  }

  Widget _soonPill({bool compact = false}) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 5 : 7,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.schedule_rounded,
            color: PremiumColors.goldLight,
            size: compact ? 12 : 13,
          ),
          const SizedBox(width: 4),
          Text(
            'Bientôt',
            style: TextStyle(
              color: PremiumColors.goldLight,
              fontSize: compact ? 9.5 : 10.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _cover(
    BuildContext context, {
    required double height,
    required bool showBadge,
  }) {
    final image = SalonImage(url: salon.coverUrl);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          heroTag == null ? image : Hero(tag: heroTag!, child: image),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Color(0x99000000)],
                stops: [0.45, 1],
              ),
            ),
          ),
          if (showBadge && salon.isPopular)
            Positioned(
              left: 10,
              top: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4.5,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.48),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.22),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.local_fire_department_rounded,
                      color: PremiumColors.goldLight,
                      size: 12,
                    ),
                    const SizedBox(width: 3),
                    const Text(
                      'Populaire',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (onFavorite != null)
            Positioned(
              right: 9,
              top: 9,
              child: _FavoriteButton(active: _favorite, onTap: onFavorite!),
            ),
        ],
      ),
    );
  }

  Widget _serviceChips(BuildContext context) {
    final services = salon.services.take(3).toList();
    if (services.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 5,
      runSpacing: 5,
      children: [
        for (final service in services)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
            ),
            child: Text(
              service.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Colors.white.withValues(alpha: 0.88),
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0,
              ),
            ),
          ),
      ],
    );
  }

  Widget _bookPill(BuildContext context, {bool compact = false}) {
    final palette = AppPalette.of(context);
    return FilledButton(
      onPressed: onBook,
      style: FilledButton.styleFrom(
        backgroundColor: palette.accent,
        foregroundColor: palette.onAccent,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        minimumSize: Size(0, compact ? 28 : 34),
        padding: EdgeInsets.symmetric(horizontal: compact ? 11 : 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
        textStyle: TextStyle(
          fontSize: compact ? 10.5 : 11.5,
          fontWeight: FontWeight.w800,
        ),
      ),
      child: const Text('Réserver'),
    );
  }

  String _locationText() {
    final base = [
      salon.district,
      salon.city,
    ].where((part) => part.isNotEmpty).join(', ');
    final distance = distanceOverride ?? salon.distanceKm;
    if (distance == null || !distance.isFinite || distance <= 0) return base;
    final km = distance < 10
        ? distance.toStringAsFixed(1)
        : distance.round().toString();
    return '$base · $km km';
  }
}

class _FavoriteButton extends StatelessWidget {
  const _FavoriteButton({required this.active, required this.onTap});

  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: context.tr(active ? 'Retirer des favoris' : 'Ajouter aux favoris'),
      child: Material(
        color: Colors.black.withValues(alpha: 0.42),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Padding(
            padding: const EdgeInsets.all(6.5),
            child: Icon(
              active ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: active ? PremiumColors.gold : Colors.white,
              size: 16,
            ),
          ),
        ),
      ),
    );
  }
}
