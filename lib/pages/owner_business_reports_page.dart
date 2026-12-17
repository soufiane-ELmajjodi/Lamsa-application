import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';
import '../services/api_client.dart';
import '../services/owner_tools_service.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/feature_locked.dart';
import '../widgets/section_header.dart';

/// BUSINESS: consolidated performance across every branch and employee.
class OwnerBusinessReportsPage extends StatefulWidget {
  const OwnerBusinessReportsPage({
    super.key,
    required this.salonId,
    required this.salonName,
    this.tools,
  });

  final String salonId;
  final String salonName;
  final OwnerToolsService? tools;

  @override
  State<OwnerBusinessReportsPage> createState() =>
      _OwnerBusinessReportsPageState();
}

class _OwnerBusinessReportsPageState extends State<OwnerBusinessReportsPage> {
  late final OwnerToolsService _tools = widget.tools ?? ApiOwnerToolsService();
  BusinessReport? _report;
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
      final report = await _tools.businessReports(
        widget.salonId,
        from: from,
        to: to,
      );
      if (!mounted) return;
      setState(() {
        _report = report;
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
        _error = 'Impossible de charger les rapports business.';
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
      appBar: AppBar(title: const Text('Rapports business')),
      body: SafeArea(
        child: ContentWidth(
          max: 800,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
                    children: [
                      const SectionHeader(
                        eyebrow: 'MULTI-ÉTABLISSEMENTS',
                        title: 'Vue consolidée',
                        subtitle: 'Chiffres de tous vos établissements et de chaque employé.',
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final option in const [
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
                      else if (_report != null) ...[
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            _Metric(
                              label: 'Chiffre d’affaires',
                              value: Formatters.price(_report!.totalRevenue),
                              icon: Icons.payments_outlined,
                            ),
                            _Metric(
                              label: 'Réservations',
                              value: '${_report!.totalBookings}',
                              icon: Icons.event_available_outlined,
                            ),
                            _Metric(
                              label: 'Nouveaux clients',
                              value: '${_report!.totalNewClients}',
                              icon: Icons.person_add_alt_1_outlined,
                            ),
                            _Metric(
                              label: 'Employés actifs',
                              value: '${_report!.totalEmployees}',
                              icon: Icons.groups_outlined,
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        for (final branch in _report!.branches) ...[
                          _BranchCard(branch: branch),
                          const SizedBox(height: 12),
                        ],
                      ],
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value, required this.icon});

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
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
          Icon(icon, size: 18, color: palette.goldDeep),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              color: palette.ink,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(label, style: TextStyle(color: palette.muted, fontSize: 10.5)),
        ],
      ),
    );
  }
}

class _BranchCard extends StatelessWidget {
  const _BranchCard({required this.branch});

  final BranchReport branch;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.storefront_outlined,
                color: palette.goldDeep,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  branch.salonName,
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                Formatters.price(branch.summary.revenue),
                style: TextStyle(
                  color: palette.ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${branch.summary.totalBookings} réservations · '
            '${branch.summary.completedBookings} terminées · '
            '${branch.summary.newClients} nouveaux clients',
            style: TextStyle(color: palette.muted, fontSize: 10.5),
          ),
          if (branch.topServices.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Top prestations',
              style: TextStyle(
                color: palette.muted,
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 4),
            for (final service in branch.topServices)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        service.name,
                        style: TextStyle(
                          color: palette.inkSoft,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                    Text(
                      '${service.bookings}',
                      style: TextStyle(color: palette.muted, fontSize: 11),
                    ),
                  ],
                ),
              ),
          ],
          if (branch.employees.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Performance employés',
              style: TextStyle(
                color: palette.muted,
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 4),
            for (final employee in branch.employees)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        employee.name,
                        style: TextStyle(
                          color: palette.inkSoft,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                    Text(
                      '${employee.bookings} rés. · ${Formatters.price(employee.revenue)}',
                      style: TextStyle(color: palette.muted, fontSize: 10.5),
                    ),
                  ],
                ),
              ),
          ],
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
