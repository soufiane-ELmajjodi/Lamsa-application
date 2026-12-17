import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';
import '../services/api_client.dart';
import '../services/owner_tools_service.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/feature_locked.dart';
import '../widgets/section_header.dart';

/// PRO analytics: booking/revenue KPIs, new clients, popular services and
/// monthly reports; BUSINESS additionally sees employee performance.
class OwnerStatsPage extends StatefulWidget {
  const OwnerStatsPage({
    super.key,
    required this.salonId,
    required this.salonName,
    this.tools,
  });

  final String salonId;
  final String salonName;
  final OwnerToolsService? tools;

  @override
  State<OwnerStatsPage> createState() => _OwnerStatsPageState();
}

class _OwnerStatsPageState extends State<OwnerStatsPage> {
  late final OwnerToolsService _tools = widget.tools ?? ApiOwnerToolsService();
  OwnerStats? _stats;
  List<MonthlyReport> _reports = const [];
  bool _loading = true;
  String? _error;
  int _rangeDays = 30;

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
      final to = DateTime.now();
      final from = to.subtract(Duration(days: _rangeDays - 1));
      final stats = await _tools.stats(widget.salonId, from: from, to: to);
      List<MonthlyReport> reports = const [];
      try {
        reports = await _tools.monthlyReports(widget.salonId);
      } on ApiException {
        reports = const [];
      }
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _reports = reports;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
      await showUpgradeForError(context, error, onUpgraded: _load);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Impossible de charger les statistiques.';
      });
    }
  }

  Future<void> _selectRange(int days) async {
    if (_rangeDays == days) return;
    _rangeDays = days;
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Statistiques')),
      body: SafeArea(
        child: ContentWidth(
          max: 760,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
                    children: [
                      SectionHeader(
                        eyebrow: widget.salonName.toUpperCase(),
                        title: 'Votre performance',
                        subtitle: 'Des chiffres calculés en direct depuis vos réservations.',
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final option in const [
                            (7, '7 jours'),
                            (30, '30 jours'),
                            (90, '90 jours'),
                          ])
                            ChoiceChip(
                              label: Text(option.$2),
                              selected: _rangeDays == option.$1,
                              onSelected: (_) => _selectRange(option.$1),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (_error != null)
                        _Note(text: _error!, color: palette.danger)
                      else if (_stats != null) ...[
                        _MetricGrid(
                          summary: _stats!.summary,
                          premium: _stats!.premium,
                        ),
                        const SizedBox(height: 22),
                        const SectionHeader(
                          eyebrow: 'OFFRE',
                          title: 'Prestations populaires',
                        ),
                        const SizedBox(height: 8),
                        if (_stats!.topServices.isEmpty)
                          const _Note(
                            text: 'Aucune réservation sur cette période.',
                          )
                        else
                          for (final service in _stats!.topServices)
                            _BarRow(
                              label: service.name,
                              value:
                                  '${service.bookings} rés. · ${Formatters.price(service.revenue)}',
                              ratio: _stats!.topServices.isEmpty
                                  ? 0
                                  : service.bookings /
                                        _stats!.topServices.first.bookings,
                            ),
                        const SizedBox(height: 22),
                        const SectionHeader(
                          eyebrow: 'RYTHME',
                          title: 'Réservations par jour',
                        ),
                        const SizedBox(height: 8),
                        _DailyBars(days: _stats!.daily),
                        if (_stats!.employees.isNotEmpty) ...[
                          const SizedBox(height: 22),
                          const SectionHeader(
                            eyebrow: 'ÉQUIPE',
                            title: 'Performance des employés',
                          ),
                          const SizedBox(height: 8),
                          for (final employee in _stats!.employees)
                            _EmployeeRow(employee: employee),
                        ],
                        const SizedBox(height: 22),
                        const SectionHeader(
                          eyebrow: 'RAPPORTS',
                          title: 'Rapports mensuels',
                        ),
                        const SizedBox(height: 8),
                        if (_reports.isEmpty)
                          const _Note(
                            text: 'Les rapports mensuels apparaîtront dès le premier mois d’activité.',
                          )
                        else
                          for (final report in _reports)
                            _MonthlyRow(report: report),
                      ],
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.summary, required this.premium});

  final StatsSummary summary;
  final bool premium;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final items = [
      (
        'Chiffre d’affaires',
        Formatters.price(summary.revenue),
        Icons.payments_outlined,
      ),
      (
        'Réservations',
        '${summary.totalBookings}',
        Icons.event_available_outlined,
      ),
      (
        'Nouveaux clients',
        '${summary.newClients}',
        Icons.person_add_alt_1_outlined,
      ),
      (
        'Panier moyen',
        Formatters.price(summary.averageTicket),
        Icons.receipt_long_outlined,
      ),
      (
        'Clients fidèles',
        '${summary.returningClients}',
        Icons.favorite_border_rounded,
      ),
      (
        'Note moyenne',
        summary.reviewCount == 0
            ? '—'
            : '${summary.rating.toStringAsFixed(1)} (${summary.reviewCount})',
        Icons.star_outline_rounded,
      ),
    ];
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final item in items)
          Container(
            width: 160,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: palette.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(item.$3, size: 18, color: palette.goldDeep),
                const SizedBox(height: 8),
                Text(
                  item.$2,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                Text(
                  item.$1,
                  style: TextStyle(color: palette.muted, fontSize: 10.5),
                ),
              ],
            ),
          ),
        if (premium)
          Container(
            width: 160,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: palette.goldDeep.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: palette.goldDeep.withValues(alpha: 0.25),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.verified_rounded, size: 18, color: palette.goldDeep),
                const SizedBox(height: 8),
                Text(
                  'Premium',
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Visibilité renforcée active',
                  style: TextStyle(color: palette.muted, fontSize: 10),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _BarRow extends StatelessWidget {
  const _BarRow({
    required this.label,
    required this.value,
    required this.ratio,
  });

  final String label;
  final String value;
  final double ratio;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                value,
                style: TextStyle(color: palette.muted, fontSize: 10.5),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: ratio.clamp(0, 1).toDouble(),
              minHeight: 7,
              backgroundColor: palette.surfaceAlt,
              color: palette.goldDeep,
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyBars extends StatelessWidget {
  const _DailyBars({required this.days});

  final List<DailyStat> days;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    if (days.isEmpty) {
      return const _Note(text: 'Aucune réservation sur cette période.');
    }
    final maxBookings = days
        .map((day) => day.bookings)
        .reduce((a, b) => a > b ? a : b);
    return SizedBox(
      height: 120,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final day in days)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      height: maxBookings == 0
                          ? 4
                          : 8 + (72 * day.bookings / maxBookings),
                      decoration: BoxDecoration(
                        color: day.bookings == 0
                            ? palette.border
                            : palette.goldDeep.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      day.date == null ? '' : '${day.date!.day}',
                      style: TextStyle(color: palette.muted, fontSize: 7.5),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EmployeeRow extends StatelessWidget {
  const _EmployeeRow({required this.employee});

  final EmployeeStat employee;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  employee.name,
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${employee.bookings} réservations · '
                  '${formattersRating(employee)}',
                  style: TextStyle(color: palette.muted, fontSize: 10.5),
                ),
              ],
            ),
          ),
          Text(
            Formatters.price(employee.revenue),
            style: TextStyle(
              color: palette.ink,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  String formattersRating(EmployeeStat employee) => employee.reviewCount == 0
      ? 'pas encore d’avis'
      : '${employee.rating.toStringAsFixed(1)} ★';
}

class _MonthlyRow extends StatelessWidget {
  const _MonthlyRow({required this.report});

  final MonthlyReport report;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Text(
            report.label,
            style: TextStyle(
              color: palette.ink,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          const Spacer(),
          Text(
            '${Formatters.price(report.summary.revenue)} · '
            '${report.summary.completedBookings} prestations',
            style: TextStyle(color: palette.muted, fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        text,
        style: TextStyle(color: color ?? palette.muted, fontSize: 12),
      ),
    );
  }
}
