import 'package:flutter/material.dart' hide Text;
import 'package:flutter/material.dart' as material;

import '../../l10n/app_text.dart';

import '../../models/booking.dart';
import '../../theme/app_layout.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/booking_chat_button.dart';
import '../../widgets/liquid_glass.dart';
import '../../widgets/premium_widgets.dart';
import '../bookings_page.dart';

class BookingSuccessPage extends StatelessWidget {
  const BookingSuccessPage({
    super.key,
    required this.booking,
    this.promotionTitle,
  });

  final Booking booking;

  /// Title of the promotion applied when the booking was created.
  final String? promotionTitle;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: ContentWidth(
          max: 620,
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 48).clamp(
                    0.0,
                    double.infinity,
                  ),
                ),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                const Spacer(),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.4, end: 1),
                  duration: const Duration(milliseconds: 650),
                  curve: Curves.easeOutBack,
                  builder: (context, value, child) => Transform.scale(
                    scale: value,
                    child: Opacity(opacity: value.clamp(0, 1), child: child),
                  ),
                  child: Container(
                    width: 104,
                    height: 104,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [palette.beige, palette.gold],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: palette.gold.withValues(alpha: 0.35),
                          blurRadius: 34,
                          offset: const Offset(0, 14),
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.check_rounded,
                      color: palette.onGold,
                      size: 52,
                    ),
                  ),
                ),
                const SizedBox(height: 26),
                Text(
                  'Demande envoyée',
                  textAlign: TextAlign.center,
                  style: text.displayMedium?.copyWith(fontSize: 34),
                ),
                const SizedBox(height: 8),
                Text(
                  'Votre créneau est réservé en attente de confirmation par le salon.',
                  textAlign: TextAlign.center,
                  style: text.bodyMedium?.copyWith(
                    color: palette.muted,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 24),
                LiquidGlass(
                  radius: 24,
                  blur: 20,
                  glow: 0.4,
                  frost: 0.14,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          AppAvatar(
                            label: Formatters.initials(booking.salon.name),
                            size: 44,
                            ring: true,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  booking.salon.name,
                                  style: text.titleSmall?.copyWith(
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  booking.service.name,
                                  style: text.bodySmall?.copyWith(
                                    color: palette.muted,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (booking.hasDiscount)
                                Text(
                                  Formatters.price(
                                    booking.originalPrice ??
                                        booking.price + booking.discountAmount,
                                  ),
                                  style: text.bodySmall?.copyWith(
                                    color: palette.muted,
                                    fontSize: 10.5,
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                ),
                              Text(
                                Formatters.price(booking.price),
                                style: text.titleSmall?.copyWith(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: booking.hasDiscount
                                      ? palette.goldDeep
                                      : null,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (booking.hasDiscount) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: palette.gold.withValues(
                              alpha: palette.isDark ? 0.16 : 0.10,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.local_offer_rounded,
                                color: palette.goldDeep,
                                size: 14,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: (promotionTitle ?? '').trim().isEmpty
                                    ? Text(
                                        'Promotion appliquée',
                                        style: text.labelMedium?.copyWith(
                                          color: palette.goldDeep,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      )
                                    : material.Text(
                                        promotionTitle!.trim(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: text.labelMedium?.copyWith(
                                          color: palette.goldDeep,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '-${Formatters.price(booking.discountAmount)}',
                                style: text.labelMedium?.copyWith(
                                  color: palette.goldDeep,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const Divider(height: 24),
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            color: palette.goldDeep,
                            size: 17,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              Formatters.fullDate(booking.dateTime),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall?.copyWith(fontSize: 12),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.schedule_rounded,
                            color: palette.goldDeep,
                            size: 17,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            Formatters.time(
                              TimeOfDay.fromDateTime(booking.dateTime),
                            ),
                            style: text.bodySmall?.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      if (booking.professional != null) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Icon(
                              Icons.person_outline_rounded,
                              color: palette.goldDeep,
                              size: 17,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                booking.professional!.name,
                                style: text.bodySmall?.copyWith(fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 14),
                      BookingChatButton(booking: booking, expanded: true),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: palette.beigeSoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    'Statut : en attente de confirmation',
                    style: text.labelMedium?.copyWith(
                      color: palette.goldDeep,
                      fontSize: 11.5,
                    ),
                  ),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: () {
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const BookingsPage()),
                      (route) => route.isFirst,
                    );
                  },
                  child: const Text('Voir mes réservations'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () =>
                      Navigator.of(context).popUntil((route) => route.isFirst),
                  child: const Text('Retour à l’accueil'),
                ),
              ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
