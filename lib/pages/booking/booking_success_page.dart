import 'package:flutter/material.dart' hide Text;

import '../../l10n/app_text.dart';

import '../../models/booking.dart';
import '../../theme/app_layout.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/liquid_glass.dart';
import '../../widgets/premium_widgets.dart';
import '../bookings_page.dart';

class BookingSuccessPage extends StatelessWidget {
  const BookingSuccessPage({super.key, required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: ContentWidth(
          max: 620,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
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
                          Text(
                            Formatters.price(booking.price),
                            style: text.titleSmall?.copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 24),
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            color: palette.goldDeep,
                            size: 17,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            Formatters.fullDate(booking.dateTime),
                            style: text.bodySmall?.copyWith(fontSize: 12),
                          ),
                          const Spacer(),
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
                            Text(
                              booking.professional!.name,
                              style: text.bodySmall?.copyWith(fontSize: 12),
                            ),
                          ],
                        ),
                      ],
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
    );
  }
}
