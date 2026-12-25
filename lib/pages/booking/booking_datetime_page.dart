import 'package:flutter/material.dart' hide Text;

import '../../l10n/app_text.dart';

import '../../models/booking.dart';
import '../../services/api_client.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/editorial_empty.dart';
import '../../widgets/liquid_glass.dart';
import 'booking_confirm_page.dart';
import 'booking_step_scaffold.dart';

class BookingDateTimePage extends StatefulWidget {
  const BookingDateTimePage({super.key, required this.draft, this.initialDate});

  final BookingDraft draft;

  /// Optional first day to load (used by previews/tests).
  final DateTime? initialDate;

  @override
  State<BookingDateTimePage> createState() => _BookingDateTimePageState();
}

class _BookingDateTimePageState extends State<BookingDateTimePage> {
  DateTime? _date;
  AvailabilitySlot? _slot;
  List<AvailabilitySlot> _slots = const [];
  bool _loadingSlots = false;
  String? _slotsError;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialDate;
    if (initial != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _selectDate(initial);
      });
    }
  }

  List<DateTime> get _days {
    final now = DateTime.now();
    return List.generate(14, (i) => DateTime(now.year, now.month, now.day + i));
  }

  Future<void> _selectDate(DateTime day) async {
    setState(() {
      _date = day;
      _slot = null;
      _slots = const [];
      _slotsError = null;
      _loadingSlots = true;
    });
    final request = ++_request;
    try {
      final slots = await appState.availability(
        salonId: widget.draft.salon.id,
        serviceId: widget.draft.service!.id,
        professionalId: widget.draft.professional?.id,
        dateISO: _isoDate(day),
      );
      if (!mounted || request != _request) return;
      setState(() {
        _slots = slots;
        _loadingSlots = false;
      });
    } on ApiException catch (error) {
      if (!mounted || request != _request) return;
      setState(() {
        _slotsError = error.message;
        _loadingSlots = false;
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() {
        _slotsError = 'Impossible de charger les créneaux.';
        _loadingSlots = false;
      });
    }
  }

  void _continue() {
    final date = _date;
    final slot = _slot;
    if (date == null || slot == null) return;
    widget.draft.date = date;
    widget.draft.time = slot.time;
    widget.draft.startAtIso = slot.startAtIso;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BookingConfirmPage(draft: widget.draft),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return BookingStepScaffold(
      step: 3,
      title: 'Date & heure',
      subtitle: 'Choisissez le moment qui vous convient.',
      buttonLabel: 'Continuer',
      continueEnabled: _slot != null,
      onContinue: _continue,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionEyebrow(context.tr('Date')),
          const SizedBox(height: 10),
          _CalendarCard(
            days: _days,
            selected: _date,
            onSelect: _selectDate,
            palette: palette,
            text: text,
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              SectionEyebrow(context.tr('Heure')),
              const Spacer(),
              if (_date != null && !_loadingSlots && _slots.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: palette.beigeSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${_slots.length} créneaux',
                    style: TextStyle(
                      color: palette.goldDeep,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: _timeContent(palette, text),
          ),
          if (_slot != null && _date != null) ...[
            const SizedBox(height: 18),
            _SelectionSummary(
              date: _date!,
              slot: _slot!,
              service: widget.draft.service?.name,
              professional: widget.draft.professional?.name,
              palette: palette,
              text: text,
            ),
          ],
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: palette.surfaceAlt,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: palette.accent.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    color: palette.accent,
                    size: 15,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'La disponibilité est confirmée par le salon après votre demande.',
                    style: text.bodySmall?.copyWith(
                      color: palette.inkSoft,
                      fontSize: 11,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _timeContent(AppPalette palette, TextTheme text) {
    // Explicit keys are required by AnimatedSwitcher: its default transition
    // keys each FadeTransition from the child's key, so unkeyed states would
    // share one key and collide when the state changes twice quickly
    // (e.g. date prompt -> loading -> slots/error).
    if (_date == null) {
      return _DatePrompt(
        key: const ValueKey('date-prompt'),
        palette: palette,
        text: text,
      );
    }
    if (_loadingSlots) {
      return _SlotsLoading(
        key: const ValueKey('slots-loading'),
        palette: palette,
        text: text,
      );
    }
    if (_slotsError != null) {
      return _SlotsError(
        key: const ValueKey('slots-error'),
        palette: palette,
        text: text,
        message: _slotsError!,
        onRetry: () => _selectDate(_date!),
      );
    }
    if (_slots.isEmpty) {
      return _NoSlots(
        key: const ValueKey('slots-empty'),
        palette: palette,
        text: text,
      );
    }
    final groups = _groupSlots();
    return Column(
      key: const ValueKey('slots'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final group in groups) ...[
          Row(
            children: [
              Container(
                width: 25,
                height: 25,
                decoration: BoxDecoration(
                  color: palette.accent.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Icon(group.icon, color: palette.accent, size: 14),
              ),
              const SizedBox(width: 7),
              Text(
                context.tr(group.label),
                style: TextStyle(
                  color: palette.ink,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final slot in group.slots)
                _SlotChip(
                  label: slot.label,
                  selected: _slot?.startAtIso == slot.startAtIso,
                  onTap: () => setState(() => _slot = slot),
                  palette: palette,
                ),
            ],
          ),
          const SizedBox(height: 16),
        ],
      ],
    );
  }

  List<({String label, IconData icon, List<AvailabilitySlot> slots})>
  _groupSlots() {
    final morning = <AvailabilitySlot>[];
    final afternoon = <AvailabilitySlot>[];
    final evening = <AvailabilitySlot>[];
    for (final slot in _slots) {
      final hour = int.tryParse(slot.label.split(':').first) ?? slot.time.hour;
      if (hour < 12) {
        morning.add(slot);
      } else if (hour < 17) {
        afternoon.add(slot);
      } else {
        evening.add(slot);
      }
    }
    return [
      if (morning.isNotEmpty)
        (label: 'Matin', icon: Icons.wb_sunny_outlined, slots: morning),
      if (afternoon.isNotEmpty)
        (
          label: 'Après-midi',
          icon: Icons.light_mode_outlined,
          slots: afternoon,
        ),
      if (evening.isNotEmpty)
        (label: 'Soir', icon: Icons.nightlight_outlined, slots: evening),
    ];
  }
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _isoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

String _capitalize(String value) =>
    value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';

class _CalendarCard extends StatelessWidget {
  const _CalendarCard({
    required this.days,
    required this.selected,
    required this.onSelect,
    required this.palette,
    required this.text,
  });

  final List<DateTime> days;
  final DateTime? selected;
  final ValueChanged<DateTime> onSelect;
  final AppPalette palette;
  final TextTheme text;

  @override
  Widget build(BuildContext context) {
    final visibleMonth = selected ?? days.first;
    final leading = days.first.weekday - 1;
    final rows = ((leading + days.length) / 7).ceil();
    final monday = DateTime(2026, 1, 5);
    final weekdays = [
      for (var i = 0; i < 7; i++)
        Formatters.weekdayShort(monday.add(Duration(days: i)))
            .replaceAll('.', ''),
    ];
    final today = days.first;
    final todaySelected = selected != null && _sameDay(selected!, today);
    return LiquidGlass(
      radius: 24,
      blur: 20,
      glow: 0.4,
      frost: 0.14,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _capitalize(Formatters.monthYear(visibleMonth)),
                      style: text.headlineSmall?.copyWith(fontSize: 20),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${days.length} jours à réserver',
                      style: text.bodySmall?.copyWith(
                        color: palette.muted,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelect(today),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: todaySelected ? palette.accent : palette.beigeSoft,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: todaySelected ? palette.accent : palette.border,
                    ),
                  ),
                  child: Text(
                    'Aujourd’hui',
                    style: TextStyle(
                      color: todaySelected
                          ? palette.onAccent
                          : palette.goldDeep,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (final label in weekdays)
                Expanded(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        style: TextStyle(
                          color: palette.muted,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 5),
          for (var row = 0; row < rows; row++)
            Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: _dayCell(row * 7 + col - leading, visibleMonth),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _dayCell(int index, DateTime visibleMonth) {
    if (index < 0 || index >= days.length) {
      return const SizedBox(height: 52);
    }
    final date = days[index];
    final today = _sameDay(date, DateTime.now());
    final isSelected = selected != null && _sameDay(selected!, date);
    final otherMonth = date.month != visibleMonth.month;
    return Semantics(
      button: true,
      selected: isSelected,
      label: Formatters.fullDate(date),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelect(date),
        child: SizedBox(
          height: 52,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: isSelected ? palette.accent : Colors.transparent,
                  shape: BoxShape.circle,
                  border: today && !isSelected
                      ? Border.all(
                          color: palette.accent.withValues(alpha: 0.55),
                        )
                      : null,
                ),
                alignment: Alignment.center,
                child: Text(
                  '${date.day}',
                  style: TextStyle(
                    color: isSelected ? palette.onAccent : palette.ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              if (today)
                Container(
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isSelected ? palette.accent : palette.muted,
                    shape: BoxShape.circle,
                  ),
                )
              else if (otherMonth)
                Text(
                  Formatters.monthShort(date).toUpperCase(),
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: 7,
                    fontWeight: FontWeight.w700,
                  ),
                )
              else
                const SizedBox(height: 4),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlotChip extends StatelessWidget {
  const _SlotChip({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.palette,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minWidth: 76),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: selected
                ? palette.accent
                : palette.surface.withValues(
                    alpha: palette.isDark ? 0.14 : 0.55,
                  ),
            border: Border.all(
              color: selected
                  ? palette.accent
                  : palette.border.withValues(alpha: 0.9),
            ),
            borderRadius: BorderRadius.circular(14),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: palette.accent.withValues(alpha: 0.24),
                      blurRadius: 14,
                      offset: const Offset(0, 7),
                    ),
                  ]
                : [
                    BoxShadow(
                      color: palette.shadow.withValues(alpha: 0.5),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: selected ? palette.onAccent : palette.ink,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (selected) ...[
                const SizedBox(width: 5),
                Icon(Icons.check_rounded, color: palette.onAccent, size: 13),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DatePrompt extends StatelessWidget {
  const _DatePrompt({super.key, required this.palette, required this.text});

  final AppPalette palette;
  final TextTheme text;

  @override
  Widget build(BuildContext context) {
    return LiquidGlass(
      radius: 17,
      blur: 16,
      glow: 0.25,
      frost: 0.18,
      padding: const EdgeInsets.all(15),
      child: Row(
        key: const ValueKey('date-prompt'),
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: palette.surface,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.calendar_month_outlined,
              color: palette.accent,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Choisissez une date pour voir les horaires.',
              style: text.bodySmall?.copyWith(
                color: palette.muted,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SlotsLoading extends StatelessWidget {
  const _SlotsLoading({super.key, required this.palette, required this.text});

  final AppPalette palette;
  final TextTheme text;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('slots-loading'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var row = 0; row < 2; row++) ...[
          Row(
            children: [
              for (var index = 0; index < 4; index++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsetsDirectional.only(
                      end: index == 3 ? 0 : 8,
                    ),
                    child: Container(
                      height: 40,
                      decoration: BoxDecoration(
                        color: palette.surfaceAlt,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: palette.border),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 4),
        Row(
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 1.8,
                color: palette.accent,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Recherche des créneaux…',
              style: text.bodySmall?.copyWith(
                color: palette.muted,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SlotsError extends StatelessWidget {
  const _SlotsError({
    super.key,
    required this.palette,
    required this.text,
    required this.message,
    this.onRetry,
  });

  final AppPalette palette;
  final TextTheme text;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return LiquidGlass(
      radius: 17,
      blur: 16,
      glow: 0.25,
      frost: 0.16,
      padding: const EdgeInsets.all(14),
      child: Row(
        key: const ValueKey('slots-error'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline_rounded, color: palette.danger, size: 20),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  message,
                  style: text.bodySmall?.copyWith(
                    color: palette.muted,
                    fontSize: 12,
                  ),
                ),
                if (onRetry != null)
                  TextButton(
                    onPressed: onRetry,
                    child: const Text('Réessayer'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoSlots extends StatelessWidget {
  const _NoSlots({super.key, required this.palette, required this.text});

  final AppPalette palette;
  final TextTheme text;

  @override
  Widget build(BuildContext context) {
    return LiquidGlass(
      radius: 18,
      blur: 16,
      glow: 0.25,
      frost: 0.16,
      padding: const EdgeInsets.all(16),
      child: Row(
        key: const ValueKey('slots-empty'),
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: palette.beigeSoft,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.event_busy_rounded,
              color: palette.goldDeep,
              size: 19,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Aucun créneau disponible',
                  style: text.labelLarge?.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Essayez une autre date.',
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
    );
  }
}

class _SelectionSummary extends StatelessWidget {
  const _SelectionSummary({
    required this.date,
    required this.slot,
    required this.service,
    required this.professional,
    required this.palette,
    required this.text,
  });

  final DateTime date;
  final AvailabilitySlot slot;
  final String? service;
  final String? professional;
  final AppPalette palette;
  final TextTheme text;

  @override
  Widget build(BuildContext context) {
    return LiquidGlass(
      radius: 20,
      blur: 18,
      glow: 0.5,
      frost: 0.18,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: palette.accent,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(Icons.check_rounded, color: palette.onAccent, size: 21),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('Votre créneau'),
                  style: TextStyle(
                    color: palette.goldDeep,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${Formatters.fullDate(date)} · ${slot.label}',
                  style: text.titleSmall?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (service != null || professional != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    [?service, ?professional].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(
                      color: palette.muted,
                      fontSize: 10,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
