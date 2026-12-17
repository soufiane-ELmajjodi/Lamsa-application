import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';

import '../models/salon.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'rating_stars.dart';
import 'salon_image.dart';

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

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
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
      child: Material(
        color: palette.surface,
        borderRadius: BorderRadius.circular(26),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: palette.border),
              borderRadius: BorderRadius.circular(26),
              boxShadow: [
                BoxShadow(
                  color: palette.shadow,
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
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
        _cover(context, height: 178, showBadge: true),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: _details(context, roomy: false),
        ),
      ],
    );
  }

  Widget _buildWide(BuildContext context) {
    return SizedBox(
      height: 238,
      child: Row(
        children: [
          SizedBox(
            width: 260,
            child: _cover(context, height: 238, showBadge: true),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              child: _details(context, roomy: true),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompact(BuildContext context) {
    return SizedBox(
      height: 144,
      child: Row(
        children: [
          SizedBox(
            width: 124,
            child: _cover(context, height: 144, showBadge: false),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    salon.name,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    _locationText(),
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(fontSize: 11),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 5),
                  _ratingIndicator(context, size: 11.5),
                  const Spacer(),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          salon.minPrice == null
                              ? 'Prix sur demande'
                              : 'dès ${Formatters.price(salon.minPrice!)}',
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: AppPalette.of(context).ink,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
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
    final palette = AppPalette.of(context);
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
                  fontSize: roomy ? 22 : 18,
                  letterSpacing: -0.4,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (_favorite)
              Icon(Icons.favorite_rounded, color: palette.gold, size: 18),
          ],
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            Icon(Icons.location_on_outlined, color: palette.muted, size: 14),
            const SizedBox(width: 3),
            Expanded(
              child: Text(
                _locationText(),
                style: text.bodySmall?.copyWith(fontSize: 12),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            _ratingIndicator(context, size: 12),
          ],
        ),
        const SizedBox(height: 12),
        _serviceChips(context),
        if (roomy) const Spacer() else const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (salon.minPrice != null) ...[
                    Text(
                      'À PARTIR DE',
                      style: text.labelSmall?.copyWith(
                        color: palette.muted,
                        letterSpacing: 1.1,
                        fontSize: 8.5,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      Formatters.price(salon.minPrice!),
                      style: text.titleMedium?.copyWith(
                        fontSize: roomy ? 20 : 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ] else
                    Text(
                      'Prix sur demande',
                      style: text.titleSmall?.copyWith(
                        color: palette.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
            _bookArea(context),
          ],
        ),
      ],
    );
  }

  /// Google-imported fiches have no Lamsa reviews yet: show their Google
  /// rating explicitly instead of passing it off as a first-party rating.
  Widget _ratingIndicator(BuildContext context, {required double size}) {
    final palette = AppPalette.of(context);
    final googleRating = salon.googleRating;
    if (salon.reviewCount == 0 && googleRating != null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.star_rounded, color: palette.gold, size: size + 2),
          const SizedBox(width: 2),
          Text(
            googleRating.toStringAsFixed(1),
            style: TextStyle(
              color: palette.ink,
              fontSize: size - 0.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 3),
          Text(
            'Google',
            style: TextStyle(
              color: palette.muted,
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
    );
  }

  /// An imported place without services cannot be booked yet; show its
  /// provenance instead of a dead "Réserver" button.
  Widget _bookArea(BuildContext context, {bool compact = false}) {
    if (salon.isGoogleImported && !salon.isBookable) {
      final palette = AppPalette.of(context);
      return Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 9 : 12,
          vertical: compact ? 6 : 8,
        ),
        decoration: BoxDecoration(
          color: palette.surfaceAlt,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: palette.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.map_outlined,
              color: palette.goldDeep,
              size: compact ? 12 : 14,
            ),
            const SizedBox(width: 4),
            Text(
              'Google Maps',
              style: TextStyle(
                color: palette.goldDeep,
                fontSize: compact ? 10 : 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
    }
    if (onBook == null) return const SizedBox.shrink();
    return _bookPill(context, compact: compact);
  }

  Widget _cover(
    BuildContext context, {
    required double height,
    required bool showBadge,
  }) {
    final palette = AppPalette.of(context);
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
              left: 12,
              top: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white24),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.local_fire_department_rounded,
                      color: palette.gold,
                      size: 14,
                    ),
                    const SizedBox(width: 4),
                    const Text(
                      'Populaire',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (onFavorite != null)
            Positioned(
              right: 12,
              top: 12,
              child: _FavoriteButton(active: _favorite, onTap: onFavorite!),
            ),
          if (!showBadge) const SizedBox.shrink(),
        ],
      ),
    );
  }

  Widget _serviceChips(BuildContext context) {
    final palette = AppPalette.of(context);
    final services = salon.services.take(3).toList();
    if (services.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final service in services)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: palette.surfaceAlt,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              service.name,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: palette.inkSoft,
                fontSize: 10.5,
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
        backgroundColor: palette.action,
        foregroundColor: palette.onAction,
        minimumSize: Size(0, compact ? 34 : 42),
        padding: EdgeInsets.symmetric(horizontal: compact ? 13 : 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: TextStyle(
          fontSize: compact ? 11 : 12.5,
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
    final palette = AppPalette.of(context);
    return Semantics(
      button: true,
      label: context.tr(active ? 'Retirer des favoris' : 'Ajouter aux favoris'),
      child: Material(
        color: Colors.black.withValues(alpha: 0.38),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(
              active ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: active ? palette.gold : Colors.white,
              size: 18,
            ),
          ),
        ),
      ),
    );
  }
}
