import 'package:flutter/material.dart' hide Text;

import '../../l10n/app_text.dart';

import '../../models/booking.dart';
import '../../models/salon.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/liquid_glass.dart';
import '../../widgets/premium_widgets.dart';
import 'booking_datetime_page.dart';
import 'booking_step_scaffold.dart';

class BookingProfessionalPage extends StatefulWidget {
  const BookingProfessionalPage({super.key, required this.draft});

  final BookingDraft draft;

  @override
  State<BookingProfessionalPage> createState() =>
      _BookingProfessionalPageState();
}

class _BookingProfessionalPageState extends State<BookingProfessionalPage> {
  Professional? _selected;

  void _continue() {
    widget.draft.professional = _selected;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BookingDateTimePage(draft: widget.draft),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final professionals = widget.draft.salon.professionals;
    return BookingStepScaffold(
      step: 2,
      title: 'Avec qui ?',
      subtitle: 'Facultatif — laissez le salon choisir pour vous.',
      buttonLabel: 'Continuer',
      onContinue: _continue,
      child: Column(
        children: [
          _ProfessionalOption(
            name: 'Peu importe',
            role: 'Le salon choisira le professionnel idéal',
            avatarLabel: '?',
            selected: _selected == null,
            onTap: () => setState(() => _selected = null),
          ),
          for (final professional in professionals)
            _ProfessionalOption(
              name: professional.name,
              role: professional.role,
              avatarLabel: Formatters.initials(professional.name),
              avatarUrl: professional.avatarUrl,
              rating: professional.rating,
              reviewCount: professional.reviewCount,
              selected: _selected?.id == professional.id,
              onTap: () => setState(() => _selected = professional),
            ),
        ],
      ),
    );
  }
}

class _ProfessionalOption extends StatelessWidget {
  const _ProfessionalOption({
    required this.name,
    required this.role,
    required this.avatarLabel,
    required this.selected,
    required this.onTap,
    this.avatarUrl,
    this.rating,
    this.reviewCount = 0,
  });

  final String name;
  final String role;
  final String avatarLabel;
  final bool selected;
  final VoidCallback onTap;
  final String? avatarUrl;
  final double? rating;
  final int reviewCount;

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
                padding: const EdgeInsets.all(14),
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
                    AppAvatar(
                      label: avatarLabel,
                      imageUrl: avatarUrl,
                      size: 46,
                      ring: selected,
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: text.titleSmall?.copyWith(fontSize: 14),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            role,
                            style: text.bodySmall?.copyWith(
                              color: palette.muted,
                              fontSize: 11.5,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    if (reviewCount > 0 && rating != null) ...[
                      Icon(Icons.star_rounded, color: palette.gold, size: 15),
                      const SizedBox(width: 3),
                      Text(
                        rating!.toStringAsFixed(1),
                        style: TextStyle(
                          color: palette.ink,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Text(
                        '($reviewCount)',
                        style: TextStyle(color: palette.muted, fontSize: 9.5),
                      ),
                    ] else if (reviewCount == 0) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: palette.gold,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'Nouveau',
                          style: TextStyle(
                            color: palette.onGold,
                            fontSize: 8.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 8),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: selected ? palette.ink : Colors.transparent,
                        border: Border.all(
                          color: selected ? palette.ink : palette.muted,
                          width: 1.6,
                        ),
                      ),
                      child: selected
                          ? Icon(
                              Icons.check_rounded,
                              color: palette.isDark
                                  ? palette.background
                                  : Colors.white,
                              size: 14,
                            )
                          : null,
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
