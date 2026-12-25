import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';
import '../services/api_client.dart';
import '../services/owner_service.dart';
import '../services/owner_tools_service.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';
import '../widgets/section_header.dart';

/// BUSINESS: employee accounts with their own login, service assignment and
/// individual weekly schedules.
class OwnerTeamPage extends StatefulWidget {
  const OwnerTeamPage({
    super.key,
    required this.salonId,
    required this.salonName,
    this.services = const [],
    this.salonHours = const [],
    this.tools,
  });

  final String salonId;
  final String salonName;
  final List<OwnerServiceItem> services;
  final List<OwnerHours> salonHours;
  final OwnerToolsService? tools;

  @override
  State<OwnerTeamPage> createState() => _OwnerTeamPageState();
}

class _OwnerTeamPageState extends State<OwnerTeamPage> {
  late final OwnerToolsService _tools = widget.tools ?? ApiOwnerToolsService();
  List<EmployeeInfo> _employees = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final employees = await _tools.employees(widget.salonId);
      if (!mounted) return;
      setState(() {
        _employees = employees;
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
        _error = 'Impossible de charger l’équipe.';
      });
    }
  }

  void _show(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _createEmployee() async {
    final name = TextEditingController();
    final email = TextEditingController();
    final password = TextEditingController();
    final phone = TextEditingController();
    final title = TextEditingController();
    final selectedServices = <String>{};
    var saving = false;
    String? localError;

    try {
      final saved = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        builder: (sheetContext) => StatefulBuilder(
          builder: (sheetContext, setSheetState) => Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Nouveau compte employé',
                    style: Theme.of(sheetContext).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'L’employé se connecte avec cet e-mail et ce mot de passe, '
                    'et voit uniquement ses propres réservations.',
                    style: TextStyle(
                      color: AppPalette.of(sheetContext).muted,
                      fontSize: 11.5,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: name,
                    decoration: const InputDecoration(labelText: 'Nom complet'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Adresse e-mail de connexion',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: password,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Mot de passe',
                      helperText: '8 caractères minimum, avec une lettre et un chiffre.',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Téléphone (facultatif)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: title,
                    decoration: const InputDecoration(
                      labelText: 'Fonction (facultatif)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (widget.services.isNotEmpty) ...[
                    Text(
                      'Prestations réalisées',
                      style: TextStyle(
                        color: AppPalette.of(sheetContext).ink,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final service in widget.services)
                          FilterChip(
                            label: Text(
                              service.name,
                              style: const TextStyle(fontSize: 10.5),
                            ),
                            selected: selectedServices.contains(service.id),
                            onSelected: (value) => setSheetState(() {
                              if (value) {
                                selectedServices.add(service.id);
                              } else {
                                selectedServices.remove(service.id);
                              }
                            }),
                          ),
                      ],
                    ),
                  ],
                  if (localError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      localError!,
                      style: const TextStyle(color: Colors.red, fontSize: 12),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: saving
                        ? null
                        : () async {
                            if (name.text.trim().length < 2 ||
                                !email.text.contains('@') ||
                                password.text.length < 8) {
                              setSheetState(
                                () => localError = 'Renseignez un nom, un e-mail et un mot de passe valides.',
                              );
                              return;
                            }
                            setSheetState(() {
                              saving = true;
                              localError = null;
                            });
                            try {
                              await _tools.createEmployee(
                                widget.salonId,
                                displayName: name.text.trim(),
                                email: email.text.trim(),
                                password: password.text,
                                phone: phone.text.trim().isEmpty
                                    ? null
                                    : phone.text.trim(),
                                title: title.text.trim().isEmpty
                                    ? null
                                    : title.text.trim(),
                                serviceIds: selectedServices.toList(),
                              );
                              if (sheetContext.mounted) {
                                Navigator.of(sheetContext).pop(true);
                              }
                            } on ApiException catch (error) {
                              if (!sheetContext.mounted) return;
                              setSheetState(() {
                                saving = false;
                                localError = error.message;
                              });
                            } catch (_) {
                              if (!sheetContext.mounted) return;
                              setSheetState(() {
                                saving = false;
                                localError = 'Création impossible.';
                              });
                            }
                          },
                    child: Text(saving ? 'Création…' : 'Créer le compte'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      if (saved == true && mounted) {
        await _load();
        if (mounted) _show('Compte employé créé.');
      }
    } finally {
      // Controllers are intentionally left to GC: disposing them here would
      // run while the closing sheet still builds during its exit animation.
    }
  }

  Future<void> _toggleAccount(EmployeeInfo employee, bool active) async {
    try {
      await _tools.updateEmployee(employee.id, isActive: active);
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      _show(
        active
            ? '${employee.displayName} peut de nouveau se connecter.'
            : 'Le compte de ${employee.displayName} est suspendu.',
      );
    } on ApiException catch (error) {
      _show(error.message);
    }
  }

  Future<void> _editSchedule(EmployeeInfo employee) async {
    final source = employee.schedule.isNotEmpty
        ? employee.schedule
        : [
            for (var day = 0; day < 7; day++)
              ScheduleDay(
                dayOfWeek: day,
                isClosed:
                    widget.salonHours
                        .where((item) => item.dayOfWeek == day)
                        .firstOrNull
                        ?.isClosed ??
                    false,
                opensAtMinutes:
                    widget.salonHours
                        .where((item) => item.dayOfWeek == day)
                        .firstOrNull
                        ?.opensAtMinutes ??
                    540,
                closesAtMinutes:
                    widget.salonHours
                        .where((item) => item.dayOfWeek == day)
                        .firstOrNull
                        ?.closesAtMinutes ??
                    1200,
              ),
          ];
    final hours = [...source];
    var saving = false;
    String? scheduleError;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final palette = AppPalette.of(sheetContext);
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Planning de ${employee.displayName}',
                    style: Theme.of(sheetContext).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    employee.schedule.isEmpty
                        ? 'Horaires du salon utilisés par défaut. Enregistrez pour personnaliser.'
                        : 'Ces horaires remplacent ceux du salon pour cet employé.',
                    style: TextStyle(color: palette.muted, fontSize: 11),
                  ),
                  const SizedBox(height: 8),
                  for (final day in hours)
                    _ScheduleRow(
                      day: day,
                      onChange: (updated) => setSheetState(() {
                        final index = hours.indexWhere(
                          (item) => item.dayOfWeek == updated.dayOfWeek,
                        );
                        if (index >= 0) hours[index] = updated;
                      }),
                    ),
                  if (scheduleError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      scheduleError!,
                      style: TextStyle(
                        color: palette.danger,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: saving
                        ? null
                        : () async {
                            final invalid = hours.any(
                              (hour) =>
                                  !hour.isClosed &&
                                  hour.opensAtMinutes >= hour.closesAtMinutes,
                            );
                            if (invalid) {
                              setSheetState(() {
                                scheduleError =
                                    'L’ouverture doit précéder la fermeture.';
                              });
                              return;
                            }
                            setSheetState(() {
                              saving = true;
                              scheduleError = null;
                            });
                            try {
                              await _tools.replaceSchedule(employee.id, hours);
                              if (sheetContext.mounted) {
                                Navigator.of(sheetContext).pop(true);
                              }
                            } on ApiException catch (error) {
                              if (!sheetContext.mounted) return;
                              setSheetState(() {
                                saving = false;
                                scheduleError = error.message;
                              });
                            } catch (_) {
                              if (!sheetContext.mounted) return;
                              setSheetState(() {
                                saving = false;
                                scheduleError = 'Enregistrement impossible.';
                              });
                            }
                          },
                    child: Text(saving ? 'Enregistrement…' : 'Enregistrer'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (saved == true && mounted) {
      await _load();
      if (mounted) _show('Planning enregistré.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Équipe'),
        actions: [
          IconButton(
            tooltip: 'Ajouter un employé',
            onPressed: _loading ? null : _createEmployee,
            icon: const Icon(Icons.person_add_alt_1_outlined),
          ),
        ],
      ),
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
                        title: 'Votre équipe',
                        subtitle: 'Chaque employé possède son propre compte et ne voit que ses réservations.',
                      ),
                      const SizedBox(height: 14),
                      if (_error != null)
                        _Note(text: _error!, color: palette.danger)
                      else if (_employees.isEmpty)
                        const _Note(
                          text: 'Aucun employé pour le moment. Créez un compte pour chaque membre de votre équipe.',
                        )
                      else
                        for (final employee in _employees)
                          _EmployeeCard(
                            employee: employee,
                            onToggle: (value) =>
                                _toggleAccount(employee, value),
                            onSchedule: () => _editSchedule(employee),
                          ),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        onPressed: _loading ? null : _createEmployee,
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.action,
                          foregroundColor: palette.onAction,
                          minimumSize: const Size.fromHeight(50),
                        ),
                        icon: const Icon(
                          Icons.person_add_alt_1_outlined,
                          size: 18,
                        ),
                        label: const Text('Créer un compte employé'),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _EmployeeCard extends StatelessWidget {
  const _EmployeeCard({
    required this.employee,
    required this.onToggle,
    required this.onSchedule,
  });

  final EmployeeInfo employee;
  final ValueChanged<bool> onToggle;
  final VoidCallback onSchedule;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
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
              CircleAvatar(
                radius: 20,
                backgroundColor: palette.goldDeep.withValues(alpha: 0.12),
                child: Text(
                  employee.displayName.isEmpty
                      ? '?'
                      : employee.displayName[0].toUpperCase(),
                  style: TextStyle(
                    color: palette.goldDeep,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      employee.displayName,
                      style: TextStyle(
                        color: palette.ink,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (employee.title != null)
                      Text(
                        employee.title!,
                        style: TextStyle(color: palette.muted, fontSize: 10.5),
                      ),
                  ],
                ),
              ),
              // The owner's own profile row has no login switch: its User
              // account is the owner account, not an employee login.
              if (employee.hasLogin && !employee.isOwner)
                Switch(value: employee.loginEnabled, onChanged: onToggle),
            ],
          ),
          if (employee.hasLogin) ...[
            const SizedBox(height: 6),
            Text(
              employee.email ?? 'Compte sans e-mail',
              style: TextStyle(color: palette.muted, fontSize: 11),
            ),
            Text(
              employee.loginEnabled
                  ? 'Connexion active'
                  : 'Connexion suspendue',
              style: TextStyle(
                color: employee.loginEnabled ? palette.success : palette.danger,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ] else ...[
            const SizedBox(height: 4),
            Text(
              'Sans compte de connexion',
              style: TextStyle(color: palette.muted, fontSize: 10.5),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final service in employee.services)
                _Chip(label: service.name, color: palette.goldDeep),
              if (employee.services.isEmpty)
                _Chip(label: 'Toutes prestations', color: palette.muted),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.schedule_rounded, size: 15, color: palette.muted),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  employee.schedule.isEmpty
                      ? 'Horaires du salon'
                      : 'Planning personnalisé',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: palette.muted, fontSize: 10.5),
                ),
              ),
              TextButton.icon(
                onPressed: onSchedule,
                icon: const Icon(Icons.edit_calendar_outlined, size: 16),
                label: const Text('Planning'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ScheduleRow extends StatelessWidget {
  const _ScheduleRow({required this.day, required this.onChange});

  final ScheduleDay day;
  final ValueChanged<ScheduleDay> onChange;

  static const _labels = [
    'Dimanche',
    'Lundi',
    'Mardi',
    'Mercredi',
    'Jeudi',
    'Vendredi',
    'Samedi',
  ];

  String _time(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
      '${(minutes % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Text(
              _labels[day.dayOfWeek.clamp(0, 6)],
              style: TextStyle(
                color: palette.ink,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (!day.isClosed) ...[
            TextButton(
              onPressed: () async {
                final picked = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay(
                    hour: day.opensAtMinutes ~/ 60,
                    minute: day.opensAtMinutes % 60,
                  ),
                );
                if (picked != null) {
                  onChange(
                    day.copyWith(
                      opensAtMinutes: picked.hour * 60 + picked.minute,
                    ),
                  );
                }
              },
              child: Text(_time(day.opensAtMinutes)),
            ),
            Text('–', style: TextStyle(color: palette.muted)),
            TextButton(
              onPressed: () async {
                final picked = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay(
                    hour: day.closesAtMinutes ~/ 60,
                    minute: day.closesAtMinutes % 60,
                  ),
                );
                if (picked != null) {
                  onChange(
                    day.copyWith(
                      closesAtMinutes: picked.hour * 60 + picked.minute,
                    ),
                  );
                }
              },
              child: Text(_time(day.closesAtMinutes)),
            ),
            const Spacer(),
          ] else
            const Spacer(),
          Switch(
            value: !day.isClosed,
            onChanged: (open) => onChange(day.copyWith(isClosed: !open)),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
        ),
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
