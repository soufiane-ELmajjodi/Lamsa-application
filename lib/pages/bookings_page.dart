import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/material.dart' as material;

import '../l10n/app_text.dart';

import '../models/booking.dart';
import '../models/user.dart';
import '../services/reviews_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/booking_chat_button.dart';
import '../widgets/editorial_empty.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/page_back_button.dart';
import '../widgets/service_category_icon.dart';
import 'auth/login_page.dart';
import 'salon_detail_page.dart';

enum _Scope { upcoming, past, all }

class BookingsPage extends StatefulWidget {
  const BookingsPage({super.key, this.onExplore});

  final VoidCallback? onExplore;

  @override
  State<BookingsPage> createState() => _BookingsPageState();
}

class _BookingsPageState extends State<BookingsPage>
    with WidgetsBindingObserver {
  _Scope _scope = _Scope.upcoming;
  final _reviewService = ReviewsService();
  final Set<String> _reviewed = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) appState.loadBookings();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      appState.loadBookings();
    }
  }

  List<Booking> _filtered(List<Booking> bookings) {
    final now = DateTime.now();
    return switch (_scope) {
      _Scope.upcoming =>
        bookings
            .where(
              (booking) =>
                  booking.dateTime.isAfter(now) &&
                  (booking.status == BookingStatus.pending ||
                      booking.status == BookingStatus.confirmed),
            )
            .toList()
          ..sort((a, b) => a.dateTime.compareTo(b.dateTime)),
      _Scope.past =>
        bookings
            .where(
              (booking) =>
                  booking.dateTime.isBefore(now) ||
                  booking.status == BookingStatus.completed ||
                  booking.status == BookingStatus.cancelled,
            )
            .toList()
          ..sort((a, b) => b.dateTime.compareTo(a.dateTime)),
      _Scope.all => [
        ...bookings,
      ]..sort((a, b) => b.dateTime.compareTo(a.dateTime)),
    };
  }

  int _countFor(_Scope scope) {
    final now = DateTime.now();
    return switch (scope) {
      _Scope.upcoming =>
        appState.bookings
            .where(
              (booking) =>
                  booking.dateTime.isAfter(now) &&
                  (booking.status == BookingStatus.pending ||
                      booking.status == BookingStatus.confirmed),
            )
            .length,
      _Scope.past =>
        appState.bookings
            .where(
              (booking) =>
                  booking.dateTime.isBefore(now) ||
                  booking.status == BookingStatus.completed ||
                  booking.status == BookingStatus.cancelled,
            )
            .length,
      _Scope.all => appState.bookings.length,
    };
  }

  Future<void> _cancel(Booking booking) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Annuler la réservation ?'),
        content: Text(
          '${booking.service.name} chez ${booking.salon.name} le ${Formatters.fullDate(booking.dateTime)}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Garder'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Annuler'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await appState.cancelBooking(booking.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Réservation annulée.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  Future<void> _leaveReview(Booking booking) async {
    final result = await showModalBottomSheet<_ReviewDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ReviewSheet(
        salonName: booking.salon.name,
        professionalName: booking.professional?.name,
      ),
    );
    if (result == null) return;
    try {
      await _reviewService.create(
        salonId: booking.salon.id,
        bookingId: booking.id,
        rating: result.rating,
        comment: result.comment,
      );
      if (!mounted) return;
      setState(() => _reviewed.add(booking.id));
      unawaited(appState.bootstrap());
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Merci pour votre avis !')),
        );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  void _openSalon(Booking booking) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SalonDetailPage(
          salon: booking.salon,
          heroTag: 'booking-${booking.id}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: appState,
          builder: (context, _) {
            final user = appState.user;
            final bookings = _filtered(appState.bookings);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 0),
                  child: _BookingsHero(
                    user: user,
                    upcomingCount: _countFor(_Scope.upcoming),
                    onRefresh: appState.loadBookings,
                  ),
                ),
                const SizedBox(height: 18),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: LiquidGlass(
                    radius: 18,
                    blur: 16,
                    glow: 0.3,
                    frost: 0.22,
                    padding: const EdgeInsets.all(4),
                    child: Row(
                      children: [
                        for (final scope in _Scope.values)
                          Expanded(
                            child: _ScopeTab(
                              label: switch (scope) {
                                _Scope.upcoming => 'À venir',
                                _Scope.past => 'Passées',
                                _Scope.all => 'Toutes',
                              },
                              count: _countFor(scope),
                              selected: _scope == scope,
                              onTap: () => setState(() => _scope = scope),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: user == null
                      ? SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(
                            16,
                            4,
                            16,
                            24 + bottomInset,
                          ),
                          child: LiquidGlass(
                            radius: 26,
                            blur: 18,
                            glow: 0.4,
                            frost: 0.16,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: EditorialEmpty(
                              icon: Icons.event_available_rounded,
                              eyebrow: 'Votre agenda',
                              title: 'Vos rendez-vous, au même endroit',
                              message: 'Connectez-vous pour retrouver vos réservations et gérer vos créneaux.',
                              primary: FilledButton(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const LoginPage(),
                                  ),
                                ),
                                child: const Text('Se connecter'),
                              ),
                              secondary: TextButton(
                                onPressed: widget.onExplore,
                                child: const Text('Explorer les salons'),
                              ),
                            ),
                          ),
                        )
                      : appState.isLoadingBookings && appState.bookings.isEmpty
                      ? Center(
                          child: CircularProgressIndicator(
                            color: palette.accent,
                          ),
                        )
                      : bookings.isEmpty
                      ? SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(
                            16,
                            4,
                            16,
                            24 + bottomInset,
                          ),
                          child: LiquidGlass(
                            radius: 26,
                            blur: 18,
                            glow: 0.4,
                            frost: 0.16,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: EditorialEmpty(
                              icon: Icons.event_note_outlined,
                              eyebrow: 'Votre agenda',
                              title: 'Aucune réservation',
                              message: _scope == _Scope.upcoming
                                  ? 'Réservez votre prochain moment beauté depuis l’accueil.'
                                  : 'Vos réservations apparaîtront ici.',
                              primary: widget.onExplore == null
                                  ? null
                                  : FilledButton(
                                      onPressed: widget.onExplore,
                                      child: const Text('Explorer les salons'),
                                    ),
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          color: palette.accent,
                          onRefresh: appState.loadBookings,
                          child: ListView.separated(
                            padding: EdgeInsets.fromLTRB(
                              22,
                              6,
                              22,
                              28 + bottomInset,
                            ),
                            itemCount: bookings.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 14),
                            itemBuilder: (context, index) {
                              final booking = bookings[index];
                              return _BookingCard(
                                booking: booking,
                                reviewed: _reviewed.contains(booking.id),
                                showChat: user.role == UserRole.client,
                                onCancel: () => _cancel(booking),
                                onReview: () => _leaveReview(booking),
                                onOpenSalon: () => _openSalon(booking),
                              );
                            },
                          ),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ScopeTab extends StatelessWidget {
  const _ScopeTab({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: context.tr(label),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? palette.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? palette.onAccent : palette.muted,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 5),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? palette.onAccent.withValues(alpha: 0.18)
                        : palette.border,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      color: selected ? palette.onAccent : palette.muted,
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                      height: 1.2,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _BookingsHero extends StatelessWidget {
  const _BookingsHero({
    required this.user,
    required this.upcomingCount,
    required this.onRefresh,
  });

  final User? user;
  final int upcomingCount;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final heroInk = palette.isDark ? palette.ink : Colors.white;
    final heroMuted = palette.isDark ? palette.muted : Colors.white70;
    return LiquidGlass(
      radius: 28,
      blur: 24,
      tinted: true,
      padding: EdgeInsets.zero,
      child: Stack(
        children: [
          Positioned(
            top: -46,
            right: -30,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.accent.withValues(alpha: 0.16),
              ),
            ),
          ),
          Positioned(
            bottom: -54,
            left: -40,
            child: Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.beige.withValues(alpha: 0.14),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    PageBackButton(color: heroInk),
                    Container(
                      width: 22,
                      height: 2,
                      decoration: BoxDecoration(
                        color: palette.accent,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      context.tr('Votre agenda'),
                      style: TextStyle(
                        color: palette.accent,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.4,
                      ),
                    ),
                    const Spacer(),
                    if (user != null)
                      _HeroRefreshButton(
                        onRefresh: onRefresh,
                        palette: palette,
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Mes réservations',
                  style: text.headlineLarge?.copyWith(
                    color: heroInk,
                    fontSize: 34,
                    letterSpacing: -1.2,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  user == null
                      ? 'Connectez-vous pour suivre vos rendez-vous.'
                      : context.tr('Vos rendez-vous, au même endroit'),
                  style: text.bodySmall?.copyWith(
                    color: heroMuted,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 20),
                _HeroStat(
                  count: upcomingCount,
                  label: context.tr('rendez-vous à venir'),
                  palette: palette,
                  heroInk: heroInk,
                  heroMuted: heroMuted,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroRefreshButton extends StatelessWidget {
  const _HeroRefreshButton({required this.onRefresh, required this.palette});

  final Future<void> Function() onRefresh;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final bg = palette.isDark
        ? palette.surfaceAlt
        : Colors.white.withValues(alpha: 0.12);
    final borderColor = palette.isDark
        ? palette.border
        : Colors.white.withValues(alpha: 0.18);
    final iconColor = palette.isDark ? palette.ink : palette.accent;
    return Tooltip(
      message: context.tr('Actualiser'),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          onTap: onRefresh,
          borderRadius: BorderRadius.circular(13),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              border: Border.all(color: borderColor),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(Icons.refresh_rounded, color: iconColor, size: 19),
          ),
        ),
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.count,
    required this.label,
    required this.palette,
    required this.heroInk,
    required this.heroMuted,
  });

  final int count;
  final String label;
  final AppPalette palette;
  final Color heroInk;
  final Color heroMuted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: palette.accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.accent.withValues(alpha: 0.24)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: palette.accent,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.event_available_rounded,
              color: palette.onAccent,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '$count',
            style: TextStyle(
              color: heroInk,
              fontSize: 24,
              fontWeight: FontWeight.w800,
              height: 1,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: heroMuted,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({
    required this.booking,
    required this.reviewed,
    required this.showChat,
    required this.onCancel,
    required this.onReview,
    required this.onOpenSalon,
  });

  final Booking booking;
  final bool reviewed;
  final bool showChat;
  final VoidCallback onCancel;
  final VoidCallback onReview;
  final VoidCallback onOpenSalon;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final statusColor = switch (booking.status) {
      BookingStatus.pending => palette.warning,
      BookingStatus.confirmed => palette.success,
      BookingStatus.completed => palette.goldDeep,
      BookingStatus.cancelled => palette.danger,
    };
    final place = [
      if (booking.salon.district.isNotEmpty) booking.salon.district,
      if (booking.salon.city.isNotEmpty) booking.salon.city,
    ].join(', ');
    final pending = booking.status == BookingStatus.pending;
    final needsReview = booking.status == BookingStatus.completed && !reviewed;

    return LiquidGlass(
      radius: 24,
      blur: 18,
      glow: 0.45,
      frost: 0.12,
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onOpenSalon,
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _DateBlock(
                      date: booking.dateTime,
                      palette: palette,
                      text: text,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  booking.salon.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.titleSmall?.copyWith(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              if (showChat) ...[
                                BookingChatButton(booking: booking),
                                const SizedBox(width: 6),
                              ] else
                                const SizedBox(width: 6),
                              _StatusPill(
                                label: booking.status.label,
                                color: statusColor,
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            place,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(
                              color: palette.muted,
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 13),
                Divider(height: 1, color: palette.border),
                const SizedBox(height: 13),
                Row(
                  children: [
                    ServiceGlyphBadge(
                      kind: serviceKindForName(booking.service.name),
                      size: 40,
                      radius: 13,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            booking.service.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.labelLarge?.copyWith(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (booking.professional != null)
                            Text(
                              booking.professional!.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall?.copyWith(fontSize: 10.5),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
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
                              fontSize: 10,
                              decoration: TextDecoration.lineThrough,
                            ),
                          ),
                        Text(
                          Formatters.price(booking.price),
                          style: text.titleSmall?.copyWith(
                            fontSize: 14,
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
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surfaceAlt,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_today_rounded,
                        color: palette.goldDeep,
                        size: 13,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          Formatters.fullDate(booking.dateTime),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(
                            color: palette.inkSoft,
                            fontSize: 10.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.schedule_rounded,
                        color: palette.muted,
                        size: 13,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        Formatters.time(
                          TimeOfDay.fromDateTime(booking.dateTime),
                        ),
                        style: text.bodySmall?.copyWith(
                          color: palette.inkSoft,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (pending)
                      Expanded(
                        child: OutlinedButton(
                          onPressed: onCancel,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: palette.danger,
                            minimumSize: const Size(0, 42),
                            side: BorderSide(color: palette.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text('Annuler'),
                        ),
                      ),
                    if (needsReview)
                      Expanded(
                        child: FilledButton(
                          onPressed: onReview,
                          style: FilledButton.styleFrom(
                            backgroundColor: palette.action,
                            foregroundColor: palette.onAction,
                            minimumSize: const Size(0, 42),
                          ),
                          child: const Text('Laisser un avis'),
                        ),
                      ),
                    if (pending || needsReview) const SizedBox(width: 8),
                    if (!pending && !needsReview) const Spacer(),
                    TextButton(
                      onPressed: onOpenSalon,
                      style: TextButton.styleFrom(
                        foregroundColor: palette.goldDeep,
                        minimumSize: const Size(0, 42),
                      ),
                      child: const Text('Voir le salon'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DateBlock extends StatelessWidget {
  const _DateBlock({
    required this.date,
    required this.palette,
    required this.text,
  });

  final DateTime date;
  final AppPalette palette;
  final TextTheme text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 58,
      height: 66,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.beigeSoft, palette.surface],
        ),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: palette.border),
      ),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${date.day}',
            style: text.headlineSmall?.copyWith(
              color: palette.ink,
              fontSize: 24,
              height: 1,
            ),
          ),
          const SizedBox(height: 4),
          Container(
            width: 16,
            height: 2,
            decoration: BoxDecoration(
              color: palette.accent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            Formatters.monthShort(date).toUpperCase(),
            style: TextStyle(
              color: palette.accentDeep,
              fontSize: 8.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 9,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewDraft {
  const _ReviewDraft(this.rating, this.comment);
  final int rating;
  final String? comment;
}

class _ReviewSheet extends StatefulWidget {
  const _ReviewSheet({required this.salonName, this.professionalName});

  final String salonName;
  final String? professionalName;

  @override
  State<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<_ReviewSheet> {
  int _rating = 5;
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(
        22,
        14,
        22,
        22 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: palette.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text('Votre avis', style: text.headlineSmall),
          const SizedBox(height: 4),
          material.Text(
            widget.professionalName != null
                ? 'Avis sur ${widget.professionalName} · ${widget.salonName}'
                : widget.salonName,
            style: text.bodySmall?.copyWith(color: palette.muted),
          ),
          const SizedBox(height: 2),
          Text(
            'Publié après votre réservation terminée.',
            style: text.bodySmall?.copyWith(
              color: palette.muted,
              fontSize: 10.5,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  onPressed: () => setState(() => _rating = i),
                  icon: Icon(
                    i <= _rating
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    color: palette.gold,
                    size: 30,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _comment,
            maxLines: 4,
            maxLength: 1000,
            decoration: InputDecoration(
              hintText: context.tr('Partagez votre expérience (facultatif)'),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () =>
                Navigator.of(context)
                    .pop(_ReviewDraft(_rating, _comment.text.trim())),
            child: const Text('Publier mon avis'),
          ),
        ],
      ),
    );
  }
}
