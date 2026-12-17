import 'package:flutter/material.dart' hide Text;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_text.dart';

import '../../models/booking.dart';
import '../../services/api_client.dart';
import '../../state/app_state.dart';
import '../../theme/app_layout.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/liquid_glass.dart';
import '../../widgets/premium_widgets.dart';
import '../../widgets/rating_stars.dart';
import 'booking_success_page.dart';

class BookingConfirmPage extends StatefulWidget {
  const BookingConfirmPage({super.key, required this.draft});

  final BookingDraft draft;

  @override
  State<BookingConfirmPage> createState() => _BookingConfirmPageState();
}

class _BookingConfirmPageState extends State<BookingConfirmPage> {
  bool _submitting = false;

  Future<void> _confirm() async {
    final draft = widget.draft;
    final startAt = draft.startAtIso;
    if (startAt == null || _submitting) return;

    setState(() => _submitting = true);
    try {
      final booking = await appState.createBooking(
        salon: draft.salon,
        service: draft.service!,
        professional: draft.professional,
        startAtIso: startAt,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => BookingSuccessPage(booking: booking)),
      );
    } on ApiException catch (error) {
      _showError(error.message);
    } catch (_) {
      _showError('Impossible d’enregistrer la réservation pour le moment.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openDirections() async {
    final salon = widget.draft.salon;
    if (!salon.hasLocation) return;
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination='
      '${salon.latitude},${salon.longitude}',
    );
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened) _showError('Impossible d’ouvrir la carte.');
    } catch (_) {
      _showError('Impossible d’ouvrir la carte.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final draft = widget.draft;
    final service = draft.service!;

    return Scaffold(
      body: SafeArea(
        child: ContentWidth(
          max: 820,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: LiquidGlass(
                  radius: 24,
                  blur: 20,
                  glow: 0.4,
                  frost: 0.16,
                  padding: const EdgeInsets.fromLTRB(6, 6, 16, 6),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                      const Spacer(),
                      Text(
                        'VÉRIFICATION',
                        style: text.labelSmall?.copyWith(
                          color: palette.goldDeep,
                          letterSpacing: 1.6,
                          fontSize: 9,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
                  children: [
                    Text(
                      'Presque terminé',
                      style: text.headlineMedium?.copyWith(fontSize: 30),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Vérifiez les informations avant de confirmer votre demande.',
                      style: text.bodyMedium?.copyWith(color: palette.muted),
                    ),
                    const SizedBox(height: 22),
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
                                label: Formatters.initials(draft.salon.name),
                                size: 46,
                                ring: true,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      draft.salon.name,
                                      style: text.titleSmall?.copyWith(
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      [draft.salon.district, draft.salon.city]
                                          .where((part) => part.isNotEmpty)
                                          .join(', '),
                                      style: text.bodySmall?.copyWith(
                                        color: palette.muted,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              RatingStars(
                                rating: draft.salon.rating,
                                showCount: false,
                                size: 11,
                              ),
                            ],
                          ),
                          const Divider(height: 26),
                          _SummaryRow(label: 'Prestation', value: service.name),
                          _SummaryRow(
                            label: 'Professionnel',
                            value: draft.professional?.name ?? 'Peu importe',
                          ),
                          _SummaryRow(
                            label: 'Date',
                            value:
                                '${Formatters.fullDate(draft.date!)} · ${Formatters.time(draft.time!)}',
                          ),
                          _SummaryRow(
                            label: 'Durée',
                            value: Formatters.duration(service.durationMin),
                          ),
                          const Divider(height: 26),
                          Row(
                            children: [
                              Text(
                                'Total',
                                style: text.labelLarge?.copyWith(fontSize: 13),
                              ),
                              const Spacer(),
                              Text(
                                Formatters.price(service.price),
                                style: text.headlineSmall?.copyWith(
                                  fontSize: 25,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (draft.salon.hasLocation) ...[
                      const SizedBox(height: 16),
                      LiquidGlass(
                        radius: 20,
                        blur: 18,
                        glow: 0.3,
                        frost: 0.12,
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Localisation',
                                        style: text.titleSmall?.copyWith(
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        [
                                              draft.salon.address,
                                              draft.salon.district,
                                              draft.salon.city,
                                            ]
                                            .where((part) => part.isNotEmpty)
                                            .join(', '),
                                        style: text.bodySmall?.copyWith(
                                          color: palette.muted,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: _openDirections,
                                  icon: const Icon(
                                    Icons.directions_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('Itinéraire'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: SizedBox(
                                height: 150,
                                child: IgnorePointer(
                                  child: _SalonPreviewMap(
                                    point: LatLng(
                                      draft.salon.latitude!,
                                      draft.salon.longitude!,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: palette.beigeSoft,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.hourglass_top_rounded,
                            color: palette.goldDeep,
                            size: 19,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Votre demande sera envoyée au salon. Vous serez notifié dès la confirmation du créneau.',
                              style: text.bodySmall?.copyWith(
                                color: palette.inkSoft,
                                fontSize: 11.5,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Aucun paiement n’est demandé maintenant.',
                      textAlign: TextAlign.center,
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
        ),
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: SafeArea(
          top: false,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: LiquidGlass(
                radius: 22,
                blur: 20,
                glow: 0.35,
                frost: 0.24,
                padding: const EdgeInsets.all(8),
                child: FilledButton(
                  onPressed: _submitting ? null : _confirm,
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.action,
                    foregroundColor: palette.onAction,
                  ),
                  child: _submitting
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: palette.onAction,
                          ),
                        )
                      : Text('Confirmer — ${Formatters.price(service.price)}'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: TextStyle(color: palette.muted, fontSize: 12),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: palette.ink,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Read-only map preview of the salon's exact position.
class _SalonPreviewMap extends StatelessWidget {
  const _SalonPreviewMap({required this.point});

  final LatLng point;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return FlutterMap(
      options: MapOptions(
        initialCenter: point,
        initialZoom: 16,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.none,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.lhla9.app',
        ),
        MarkerLayer(
          markers: [
            Marker(
              point: point,
              width: 40,
              height: 40,
              child: Icon(
                Icons.location_on_rounded,
                color: palette.accent,
                size: 40,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
