import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';
import '../services/api_client.dart';
import '../services/owner_service.dart';
import '../services/owner_tools_service.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/section_header.dart';

/// PRO: create and manage promotions and discounts. The API applies the best
/// active offer to every new booking of the targeted service.
class OwnerPromotionsPage extends StatefulWidget {
  const OwnerPromotionsPage({
    super.key,
    required this.salonId,
    required this.salonName,
    this.services = const [],
    this.tools,
  });

  final String salonId;
  final String salonName;
  final List<OwnerServiceItem> services;
  final OwnerToolsService? tools;

  @override
  State<OwnerPromotionsPage> createState() => _OwnerPromotionsPageState();
}

class _OwnerPromotionsPageState extends State<OwnerPromotionsPage> {
  late final OwnerToolsService _tools = widget.tools ?? ApiOwnerToolsService();
  List<OwnerPromotion> _promotions = const [];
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
      final rows = await _tools.promotions(widget.salonId);
      if (!mounted) return;
      setState(() {
        _promotions = rows;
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
        _error = 'Impossible de charger les promotions.';
      });
    }
  }

  void _show(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _edit([OwnerPromotion? promotion]) async {
    final title = TextEditingController(text: promotion?.title ?? '');
    final description = TextEditingController(
      text: promotion?.description ?? '',
    );
    final value = TextEditingController(
      text: promotion == null ? '' : promotion.value.toStringAsFixed(0),
    );
    var kind = promotion?.kind ?? 'PROMOTION';
    var discountType = promotion?.discountType ?? 'PERCENT';
    var serviceId = promotion?.serviceId;
    var startsAt = promotion?.startsAt ?? DateTime.now();
    var endsAt =
        promotion?.endsAt ?? DateTime.now().add(const Duration(days: 7));
    var isActive = promotion?.isActive ?? true;
    String? localError;
    var saving = false;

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
                    promotion == null
                        ? 'Nouvelle promotion'
                        : 'Modifier la promotion',
                    style: Theme.of(sheetContext).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: title,
                    decoration: const InputDecoration(labelText: 'Titre'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: description,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Description (facultatif)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: kind,
                          decoration: const InputDecoration(labelText: 'Type'),
                          items: const [
                            DropdownMenuItem(
                              value: 'PROMOTION',
                              child: Text('Promotion'),
                            ),
                            DropdownMenuItem(
                              value: 'DISCOUNT',
                              child: Text('Réduction'),
                            ),
                          ],
                          onChanged: (v) =>
                              setSheetState(() => kind = v ?? kind),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: discountType,
                          decoration: const InputDecoration(
                            labelText: 'Remise',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'PERCENT',
                              child: Text('Pourcentage'),
                            ),
                            DropdownMenuItem(
                              value: 'FIXED',
                              child: Text('Montant fixe'),
                            ),
                          ],
                          onChanged: (v) => setSheetState(
                            () => discountType = v ?? discountType,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: value,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: discountType == 'PERCENT'
                          ? 'Remise (%)'
                          : 'Remise (DH)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String?>(
                    initialValue: serviceId,
                    decoration: const InputDecoration(
                      labelText: 'Prestation concernée',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Toutes les prestations'),
                      ),
                      for (final service in widget.services)
                        DropdownMenuItem<String?>(
                          value: service.id,
                          child: Text(service.name),
                        ),
                    ],
                    onChanged: (v) => setSheetState(() => serviceId = v),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _DateField(
                          label: 'Début',
                          date: startsAt,
                          onChanged: (date) =>
                              setSheetState(() => startsAt = date),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _DateField(
                          label: 'Fin',
                          date: endsAt,
                          onChanged: (date) =>
                              setSheetState(() => endsAt = date),
                        ),
                      ),
                    ],
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active'),
                    value: isActive,
                    onChanged: (v) => setSheetState(() => isActive = v),
                  ),
                  if (localError != null)
                    Text(
                      localError!,
                      style: const TextStyle(color: Colors.red, fontSize: 12),
                    ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: saving
                        ? null
                        : () async {
                            final parsed = double.tryParse(
                              value.text.trim().replaceAll(',', '.'),
                            );
                            if (title.text.trim().length < 2 ||
                                parsed == null ||
                                parsed <= 0 ||
                                endsAt.isBefore(startsAt)) {
                              setSheetState(
                                () => localError = 'Vérifiez le titre, la remise et les dates.',
                              );
                              return;
                            }
                            setSheetState(() {
                              saving = true;
                              localError = null;
                            });
                            try {
                              if (promotion == null) {
                                await _tools.createPromotion(
                                  widget.salonId,
                                  title: title.text.trim(),
                                  description: description.text.trim(),
                                  kind: kind,
                                  discountType: discountType,
                                  value: parsed,
                                  startsAt: startsAt,
                                  endsAt: endsAt,
                                  serviceId: serviceId,
                                  isActive: isActive,
                                );
                              } else {
                                await _tools.updatePromotion(
                                  promotion.id,
                                  title: title.text.trim(),
                                  description: description.text.trim(),
                                  kind: kind,
                                  discountType: discountType,
                                  value: parsed,
                                  startsAt: startsAt,
                                  endsAt: endsAt,
                                  serviceId: serviceId,
                                  isActive: isActive,
                                );
                              }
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
                                localError = 'Enregistrement impossible.';
                              });
                            }
                          },
                    child: Text(saving ? 'Enregistrement…' : 'Enregistrer'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      if (saved == true && mounted) {
        await _load();
        if (mounted) _show('Promotion enregistrée.');
      }
    } finally {
      // Leave controllers to GC while the bottom sheet closes.
    }
  }

  Future<void> _delete(OwnerPromotion promotion) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer cette promotion ?'),
        content: Text(
          '« ${promotion.title} » ne s’appliquera plus aux nouvelles réservations.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _tools.deletePromotion(promotion.id);
      if (!mounted) return;
      await _load();
      if (mounted) _show('Promotion supprimée.');
    } on ApiException catch (error) {
      _show(error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Promotions & réductions'),
        actions: [
          IconButton(
            tooltip: 'Nouvelle promotion',
            onPressed: _loading ? null : () => _edit(),
            icon: const Icon(Icons.add_rounded),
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
                        title: 'Vos offres',
                        subtitle: 'La meilleure promotion active est appliquée automatiquement au prix des nouvelles réservations.',
                      ),
                      const SizedBox(height: 14),
                      if (_error != null)
                        _Note(text: _error!, color: palette.danger)
                      else if (_promotions.isEmpty)
                        const _Note(
                          text: 'Aucune promotion pour le moment. Créez une remise pour attirer de nouveaux clients.',
                        )
                      else
                        for (final promotion in _promotions)
                          _PromotionCard(
                            promotion: promotion,
                            onEdit: () => _edit(promotion),
                            onDelete: () => _delete(promotion),
                          ),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        onPressed: _loading ? null : () => _edit(),
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.action,
                          foregroundColor: palette.onAction,
                          minimumSize: const Size.fromHeight(50),
                        ),
                        icon: const Icon(Icons.local_offer_outlined, size: 18),
                        label: const Text('Créer une promotion'),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _PromotionCard extends StatelessWidget {
  const _PromotionCard({
    required this.promotion,
    required this.onEdit,
    required this.onDelete,
  });

  final OwnerPromotion promotion;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final (status, color) = switch (promotion.status) {
      'ACTIVE' => ('Active', palette.success),
      'SCHEDULED' => ('Programmée', palette.goldDeep),
      'EXPIRED' => ('Expirée', palette.muted),
      _ => ('Désactivée', palette.muted),
    };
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
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    color: color,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const Spacer(),
              PopupMenuButton<String>(
                onSelected: (value) => value == 'edit' ? onEdit() : onDelete(),
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'edit', child: Text('Modifier')),
                  PopupMenuItem(value: 'delete', child: Text('Supprimer')),
                ],
              ),
            ],
          ),
          Text(
            promotion.title,
            style: TextStyle(
              color: palette.ink,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (promotion.description != null &&
              promotion.description!.isNotEmpty)
            Text(
              promotion.description!,
              style: TextStyle(color: palette.muted, fontSize: 11.5),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                promotion.discountType == 'PERCENT'
                    ? '-${promotion.value.toStringAsFixed(0)} %'
                    : '-${Formatters.price(promotion.value)}',
                style: TextStyle(
                  color: palette.goldDeep,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  promotion.serviceName ?? 'Toutes les prestations',
                  style: TextStyle(color: palette.muted, fontSize: 11.5),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (promotion.startsAt != null && promotion.endsAt != null)
            Text(
              'Du ${Formatters.shortDate(promotion.startsAt!)} au '
              '${Formatters.shortDate(promotion.endsAt!)}',
              style: TextStyle(color: palette.muted, fontSize: 10.5),
            ),
        ],
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.date,
    required this.onChanged,
  });

  final String label;
  final DateTime date;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: () async {
        final now = DateTime.now();
        final initial = DateTime(date.year, date.month, date.day);
        final today = DateTime(now.year, now.month, now.day);
        // initialDate must lie inside [firstDate, lastDate]: editing an old or
        // far-future promotion would otherwise trip the picker's assertions.
        final firstDate = initial.isBefore(today) ? initial : today;
        final maxDate = today.add(const Duration(days: 365));
        final lastDate = initial.isAfter(maxDate) ? initial : maxDate;
        final picked = await showDatePicker(
          context: context,
          initialDate: initial,
          firstDate: firstDate,
          lastDate: lastDate,
        );
        if (picked != null) onChanged(picked);
      },
      child: Column(
        children: [
          Text(label, style: const TextStyle(fontSize: 10)),
          Text(
            Formatters.shortDate(date),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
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
