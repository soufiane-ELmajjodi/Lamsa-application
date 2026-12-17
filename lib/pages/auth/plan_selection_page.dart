import 'package:flutter/material.dart' hide Text;

import '../../l10n/app_text.dart';
import '../../models/subscription.dart';
import '../../models/user.dart';
import '../../services/api_client.dart';
import '../../services/subscriptions_service.dart';
import '../../theme/app_layout.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import 'login_page.dart';
import 'register_page.dart';

/// Public plan chooser shown before professional login / sign-up.
class PlanSelectionPage extends StatefulWidget {
  const PlanSelectionPage({super.key, this.service});

  final SubscriptionsService? service;

  @override
  State<PlanSelectionPage> createState() => _PlanSelectionPageState();
}

class _PlanSelectionPageState extends State<PlanSelectionPage> {
  late final SubscriptionsService _service =
      widget.service ?? ApiSubscriptionsService();
  SubscriptionSnapshot? _snapshot;
  SubscriptionPlan? _selected;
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
      final snapshot = await _service.publicPlans();
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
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
        _error = 'Impossible de charger les formules.';
      });
    }
  }

  String _featureLabel(PlanFeatureInfo feature) => feature.label;

  PlanFeatureInfo? _featureFor(String key) {
    for (final feature
        in _snapshot?.featureCatalog ?? const <PlanFeatureInfo>[]) {
      if (feature.key == key) return feature;
    }
    return null;
  }

  void _continueRegistration() {
    final plan = _selected;
    if (plan == null) return;
    final trial = plan.trialDays > 0
        ? 'essai gratuit ${plan.trialDays} jours'
        : 'paiement requis';
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RegisterPage(
          initialRole: UserRole.provider,
          planCode: plan.code,
          planLabel:
              '${plan.name} · ${Formatters.price(plan.price)}/mois · $trial',
        ),
      ),
    );
  }

  void _openLogin() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const LoginPage()));
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: const Text('Choisir ma formule'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: ContentWidth(
          max: 760,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? _ErrorState(message: _error!, onRetry: _load)
              : Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                        children: [
                          Text(
                            'Votre espace professionnel commence ici',
                            style: TextStyle(
                              color: palette.ink,
                              fontSize: 27,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.6,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Choisissez votre formule avant de créer votre compte. '
                            'Basic inclut 7 jours d’essai gratuit ; Pro s’active '
                            'après validation du paiement.',
                            style: TextStyle(
                              color: palette.muted,
                              fontSize: 13,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: palette.goldDeep.withValues(alpha: 0.09),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: palette.goldDeep.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.hourglass_top_rounded,
                                  size: 18,
                                  color: palette.goldDeep,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Essai gratuit de 7 jours avec Basic, toutes les fonctionnalités incluses. '
                                    'Pro nécessite un paiement validé dès l’inscription.',
                                    style: TextStyle(
                                      color: palette.inkSoft,
                                      fontSize: 11,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          for (final plan in _snapshot!.plans) ...[
                            _PlanChoiceCard(
                              plan: plan,
                              features: plan.featureKeys
                                  .map(_featureFor)
                                  .whereType<PlanFeatureInfo>()
                                  .toList(),
                              selected: _selected?.id == plan.id,
                              onTap: () => setState(() => _selected = plan),
                              featureLabel: _featureLabel,
                              palette: palette,
                            ),
                            const SizedBox(height: 12),
                          ],
                          const SizedBox(height: 4),
                          TextButton(
                            onPressed: _openLogin,
                            child: Text(
                              'J’ai déjà un compte · Se connecter',
                              style: TextStyle(
                                color: palette.goldDeep,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            'Votre formule actuelle reste inchangée si vous vous connectez.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: palette.muted,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                      decoration: BoxDecoration(
                        color: palette.background,
                        border: Border(top: BorderSide(color: palette.border)),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_selected != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                'Formule ${_selected!.name} sélectionnée · '
                                '${Formatters.price(_selected!.price)}/mois '
                                '${_selected!.trialDays > 0 ? 'après l’essai' : 'après paiement'}',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: palette.muted,
                                  fontSize: 10.5,
                                ),
                              ),
                            ),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: _selected == null
                                  ? null
                                  : _continueRegistration,
                              style: FilledButton.styleFrom(
                                backgroundColor: palette.action,
                                foregroundColor: palette.onAction,
                                minimumSize: const Size.fromHeight(52),
                              ),
                              child: Text(
                                _selected == null
                                    ? 'Choisissez une formule'
                                    : 'Créer mon compte ${_selected!.name}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _PlanChoiceCard extends StatelessWidget {
  const _PlanChoiceCard({
    required this.plan,
    required this.features,
    required this.selected,
    required this.onTap,
    required this.featureLabel,
    required this.palette,
  });

  final SubscriptionPlan plan;
  final List<PlanFeatureInfo> features;
  final bool selected;
  final VoidCallback onTap;
  final String Function(PlanFeatureInfo) featureLabel;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final highlight = selected || plan.code == 'PRO';
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: selected
                ? palette.goldDeep.withValues(alpha: 0.06)
                : palette.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: selected ? palette.goldDeep : palette.border,
              width: selected ? 1.6 : 1,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: palette.shadow.withValues(alpha: 0.1),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                plan.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.ink,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                ),
                              ),
                            ),
                            if (plan.code == 'PRO' && !selected) ...[
                              const SizedBox(width: 7),
                              _Badge(
                                label: 'Populaire',
                                color: palette.goldDeep,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          plan.description,
                          style: TextStyle(
                            color: palette.muted,
                            fontSize: 11.5,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        Formatters.price(plan.price),
                        style: TextStyle(
                          color: palette.ink,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                        ),
                      ),
                      Text(
                        '/ mois',
                        style: TextStyle(color: palette.muted, fontSize: 10),
                      ),
                    ],
                  ),
                  const SizedBox(width: 6),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? palette.goldDeep : Colors.transparent,
                      border: Border.all(
                        color: selected ? palette.goldDeep : palette.border,
                      ),
                    ),
                    child: selected
                        ? Icon(
                            Icons.check_rounded,
                            size: 15,
                            color: palette.onGold,
                          )
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _Badge(
                    label: plan.trialDays > 0
                        ? 'Essai ${plan.trialDays} jours'
                        : 'Paiement requis',
                    color: plan.trialDays > 0
                        ? palette.success
                        : palette.warning,
                  ),
                  _Badge(
                    label: '${features.length} fonctionnalités',
                    color: palette.muted,
                  ),
                  if (!plan.isActive)
                    _Badge(label: 'Indisponible', color: palette.danger),
                ],
              ),
              if (features.isNotEmpty) ...[
                const SizedBox(height: 8),
                Material(
                  type: MaterialType.transparency,
                  child: Theme(
                    data: Theme.of(context)
                        .copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      childrenPadding: const EdgeInsets.only(bottom: 2),
                      dense: true,
                      title: Text(
                        'Voir les fonctionnalités incluses',
                        style: TextStyle(
                          color: highlight ? palette.goldDeep : palette.ink,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      children: [
                        for (final feature in features)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 5),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.check_circle_rounded,
                                  size: 14,
                                  color: palette.success,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    featureLabel(feature),
                                    style: TextStyle(
                                      color: palette.inkSoft,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                                if (feature.comingSoon)
                                  _Badge(
                                    label: 'Bientôt',
                                    color: palette.goldDeep,
                                  ),
                              ],
                            ),
                          ),
                      ],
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

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 40, color: palette.muted),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.muted, fontSize: 13),
            ),
            const SizedBox(height: 14),
            FilledButton(onPressed: onRetry, child: const Text('Réessayer')),
          ],
        ),
      ),
    );
  }
}
