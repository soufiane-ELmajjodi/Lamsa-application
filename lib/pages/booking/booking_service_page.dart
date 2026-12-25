import 'package:flutter/material.dart' hide Text;
import 'package:flutter/material.dart' as material;

import '../../l10n/app_text.dart';

import '../../models/booking.dart';
import '../../models/salon.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/liquid_glass.dart';
import '../../widgets/premium_widgets.dart';
import '../../widgets/service_category_icon.dart';
import 'booking_datetime_page.dart';
import 'booking_professional_page.dart';
import 'booking_step_scaffold.dart';

class BookingServicePage extends StatefulWidget {
  const BookingServicePage({super.key, required this.draft});

  final BookingDraft draft;

  @override
  State<BookingServicePage> createState() => _BookingServicePageState();
}

class _BookingServicePageState extends State<BookingServicePage> {
  Service? _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.draft.service;
  }

  void _continue() {
    final service = _selected;
    if (service == null) return;
    widget.draft.service = service;
    final next = widget.draft.salon.professionals.isEmpty
        ? MaterialPageRoute(
            builder: (_) => BookingDateTimePage(draft: widget.draft),
          )
        : MaterialPageRoute(
            builder: (_) => BookingProfessionalPage(draft: widget.draft),
          );
    Navigator.of(context).push(next);
  }

  /// Clicking a promotion selects its service (the targeted one, or the first
  /// eligible service for a salon-wide offer) and goes straight to the next
  /// booking step.
  void _reservePromotion(SalonPromotion promotion) {
    Service? target;
    for (final service in widget.draft.salon.services) {
      if (promotion.appliesTo(service.id) &&
          promotion.discountFor(service.price) > 0) {
        target = service;
        break;
      }
    }
    if (target == null || !mounted) return;
    setState(() => _selected = target);
    _continue();
  }

  @override
  Widget build(BuildContext context) {
    final salon = widget.draft.salon;
    final services = salon.services;
    return BookingStepScaffold(
      step: 1,
      title: 'Choisissez votre soin',
      subtitle: '${salon.name} · ${salon.district}, ${salon.city}',
      buttonLabel: 'Continuer',
      continueEnabled: _selected != null,
      onContinue: _continue,
      child: services.isEmpty
          ? const EmptyState(
              icon: Icons.content_cut_rounded,
              title: 'Aucune prestation',
              message: 'Ce salon n’a pas encore publié ses prestations.',
            )
          : Column(
              children: [
                if (salon.promotions.isNotEmpty) ...[
                  _PromotionBanner(
                    promotions: salon.promotions,
                    services: services,
                    onReserve: _reservePromotion,
                  ),
                  const SizedBox(height: 12),
                ],
                for (final service in services)
                  _ServiceOption(
                    service: service,
                    promotion: bestPromotionFor(
                      salon.promotions,
                      service.id,
                      service.price,
                    ),
                    selected: _selected?.id == service.id,
                    onTap: () => setState(() => _selected = service),
                  ),
              ],
            ),
    );
  }
}

class _ServiceOption extends StatelessWidget {
  const _ServiceOption({
    required this.service,
    required this.selected,
    required this.onTap,
    this.promotion,
  });

  final Service service;
  final SalonPromotion? promotion;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final offer = promotion;
    return Semantics(
      button: true,
      selected: selected,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: LiquidGlass(
          radius: 20,
          blur: 16,
          glow: 0.35,
          frost: 0.1,
          padding: EdgeInsets.zero,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(20),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: selected
                      ? palette.accent.withValues(
                          alpha: palette.isDark ? 0.16 : 0.06,
                        )
                      : Colors.transparent,
                  border: Border.all(
                    color: selected
                        ? palette.accent.withValues(alpha: 0.26)
                        : Colors.transparent,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    selected
                        ? Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: palette.ink,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.check_rounded,
                              color: palette.isDark
                                  ? palette.background
                                  : Colors.white,
                              size: 19,
                            ),
                          )
                        : ServiceGlyphBadge(
                            kind: serviceKindForName(service.name),
                            size: 40,
                            radius: 12,
                          ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          material.Text(
                            service.name,
                            style: text.titleSmall?.copyWith(fontSize: 14),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            Formatters.duration(service.durationMin),
                            style: text.bodySmall?.copyWith(
                              color: palette.muted,
                              fontSize: 11.5,
                            ),
                          ),
                          if (offer != null) ...[
                            const SizedBox(height: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: palette.gold.withValues(
                                  alpha: palette.isDark ? 0.24 : 0.14,
                                ),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.local_offer_rounded,
                                    color: palette.goldDeep,
                                    size: 10,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: material.Text(
                                      '${offer.title} · ${offer.valueLabel}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: palette.goldDeep,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (offer != null) ...[
                          Text(
                            Formatters.price(offer.priceFor(service.price)),
                            style: text.titleSmall?.copyWith(
                              color: palette.goldDeep,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            Formatters.price(service.price),
                            style: text.bodySmall?.copyWith(
                              color: palette.muted,
                              fontSize: 10.5,
                              decoration: TextDecoration.lineThrough,
                            ),
                          ),
                        ] else
                          Text(
                            Formatters.price(service.price),
                            style: text.titleSmall?.copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                      ],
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

/// Lists the salon's running promotions above the services to book.
class _PromotionBanner extends StatelessWidget {
  const _PromotionBanner({
    required this.promotions,
    required this.services,
    required this.onReserve,
  });

  final List<SalonPromotion> promotions;
  final List<Service> services;
  final ValueChanged<SalonPromotion> onReserve;

  String _scopeLabel(BuildContext context, SalonPromotion promotion) {
    if (promotion.serviceId == null) {
      return context.tr('Offre valable sur toutes les prestations');
    }
    String? name;
    for (final service in services) {
      if (service.id == promotion.serviceId) {
        name = service.name;
        break;
      }
    }
    final base = context.tr('Offre valable sur cette prestation');
    return name == null ? base : '$base : $name';
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            palette.gold.withValues(alpha: palette.isDark ? 0.22 : 0.14),
            palette.beigeSoft,
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.gold.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.local_offer_rounded,
                color: palette.goldDeep,
                size: 14,
              ),
              const SizedBox(width: 6),
              Text(
                'Promotion en cours',
                style: text.labelSmall?.copyWith(
                  color: palette.goldDeep,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
          for (final promotion in promotions) ...[
            const SizedBox(height: 6),
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: ValueKey('promotion-reserve-${promotion.id}'),
                onTap: () => onReserve(promotion),
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 4,
                    horizontal: 2,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            material.Text(
                              promotion.title,
                              style: text.titleSmall?.copyWith(fontSize: 13.5),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _scopeLabel(context, promotion),
                              style: text.bodySmall?.copyWith(
                                color: palette.muted,
                                fontSize: 11,
                              ),
                            ),
                            if (promotion.description != null &&
                                promotion.description!.trim().isNotEmpty) ...[
                              const SizedBox(height: 2),
                              material.Text(
                                promotion.description!.trim(),
                                style: text.bodySmall?.copyWith(
                                  color: palette.inkSoft,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: palette.gold,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              promotion.valueLabel,
                              style: TextStyle(
                                color: palette.onGold,
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Réserver',
                                style: text.labelSmall?.copyWith(
                                  color: palette.goldDeep,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(
                                Icons.arrow_forward_rounded,
                                color: palette.goldDeep,
                                size: 13,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
