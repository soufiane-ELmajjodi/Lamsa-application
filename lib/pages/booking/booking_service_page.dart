import 'package:flutter/material.dart' hide Text;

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
                for (final service in services)
                  _ServiceOption(
                    service: service,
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
  });

  final Service service;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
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
                          Text(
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
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      Formatters.price(service.price),
                      style: text.titleSmall?.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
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
