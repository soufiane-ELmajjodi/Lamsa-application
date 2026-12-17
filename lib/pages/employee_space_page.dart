import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';
import '../services/api_client.dart';
import '../services/owner_tools_service.dart';
import '../services/professional_self_service.dart';
import '../state/app_state.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/initials.dart';
import '../widgets/section_header.dart';

/// Dedicated space for an employee login (Role.PROFESSIONAL). Employees see
/// only their own assigned bookings and schedule — never the owner's tools.
class EmployeeSpacePage extends StatefulWidget {
  const EmployeeSpacePage({super.key, this.service});

  final ProfessionalSelfService? service;

  @override
  State<EmployeeSpacePage> createState() => _EmployeeSpacePageState();
}

class _EmployeeSpacePageState extends State<EmployeeSpacePage> {
  late final ProfessionalSelfService _service =
      widget.service ?? ApiProfessionalSelfService();
  SelfProfile? _profile;
  List<EmployeeBooking> _bookings = const [];
  List<ScheduleDay> _schedule = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<Object>([
        _service.profile(),
        _service.bookings(),
        _service.schedule(),
      ]);
      if (!mounted) return;
      setState(() {
        _profile = results[0] as SelfProfile;
        _bookings = results[1] as List<EmployeeBooking>;
        _schedule = results[2] as List<ScheduleDay>;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Impossible de charger votre espace employé.';
      });
    }
  }

  Future<void> _signOut() async {
    await appState.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mon espace'),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'Se déconnecter',
            onPressed: _signOut,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: ContentWidth(
          max: 700,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: palette.muted, fontSize: 13),
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _load,
                          child: const Text('Réessayer'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
                    children: [
                      _ProfileCard(profile: _profile!),
                      const SizedBox(height: 22),
                      SectionHeader(
                        eyebrow: 'MES RENDEZ-VOUS',
                        title: 'Réservations assignées',
                        subtitle: '${_bookings.length} réservation(s) à venir',
                      ),
                      const SizedBox(height: 10),
                      if (_bookings.isEmpty)
                        _Note(text: 'Aucune réservation ne vous est assignée.')
                      else
                        for (final booking in _bookings)
                          _BookingCard(booking: booking),
                      const SizedBox(height: 22),
                      const SectionHeader(
                        eyebrow: 'MES HORAIRES',
                        title: 'Planning de la semaine',
                      ),
                      const SizedBox(height: 10),
                      _ScheduleCard(hours: _schedule),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.profile});

  final SelfProfile profile;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.ink, palette.inkSoft],
        ),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: Colors.white.withValues(alpha: 0.12),
                child: Text(
                  initialsOf(profile.displayName),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.displayName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${profile.title ?? 'Équipe'} · ${profile.salonName}',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.75),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (profile.services.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final service in profile.services)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      service,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({required this.booking});

  final EmployeeBooking booking;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final statusColor = switch (booking.status) {
      'CONFIRMED' => palette.success,
      'PENDING' => palette.goldDeep,
      'COMPLETED' => palette.muted,
      _ => palette.danger,
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Text(
                booking.startAt == null ? '—' : '${booking.startAt!.day}',
                style: TextStyle(
                  color: palette.ink,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (booking.startAt != null)
                Text(
                  Formatters.monthShort(booking.startAt!),
                  style: TextStyle(color: palette.muted, fontSize: 9.5),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  booking.serviceName,
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (booking.startAt != null)
                  Text(
                    '${Formatters.weekdayShort(booking.startAt!)} · '
                    '${TimeOfDay.fromDateTime(booking.startAt!).format(context)}',
                    style: TextStyle(color: palette.muted, fontSize: 11),
                  ),
                if (booking.clientName != null)
                  Text(
                    booking.clientName!,
                    style: TextStyle(color: palette.inkSoft, fontSize: 11),
                  ),
                Text(
                  Formatters.price(booking.totalPrice),
                  style: TextStyle(
                    color: palette.goldDeep,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Text(
              booking.statusLabel,
              style: TextStyle(
                color: statusColor,
                fontSize: 9,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({required this.hours});

  final List<ScheduleDay> hours;

  static const _labels = [
    'Dimanche',
    'Lundi',
    'Mardi',
    'Mercredi',
    'Jeudi',
    'Vendredi',
    'Samedi',
  ];

  String _minuteLabel(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
      '${(minutes % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        children: [
          for (final day in hours)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 86,
                    child: Text(
                      _labels[day.dayOfWeek.clamp(0, 6)],
                      style: TextStyle(
                        color: palette.ink,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    day.isClosed
                        ? 'Repos'
                        : '${_minuteLabel(day.opensAtMinutes)} – '
                              '${_minuteLabel(day.closesAtMinutes)}',
                    style: TextStyle(color: palette.muted, fontSize: 11),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(text, style: TextStyle(color: palette.muted, fontSize: 12)),
    );
  }
}
