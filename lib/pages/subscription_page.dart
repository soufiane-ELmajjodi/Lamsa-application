import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';
import '../models/subscription.dart';
import '../services/api_client.dart';
import '../services/subscriptions_service.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/section_header.dart';

/// Professional subscription: current plan, feature access, plan comparison
/// and the manual payment-verification history.
class SubscriptionPage extends StatefulWidget {
  const SubscriptionPage({super.key, this.service});

  /// Injectable for tests; defaults to the HTTP-backed implementation.
  final SubscriptionsService? service;

  @override
  State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends State<SubscriptionPage> {
  late final SubscriptionsService _service =
      widget.service ?? ApiSubscriptionsService();

  SubscriptionSnapshot? _snapshot;
  List<SubscriptionPayment> _payments = const [];
  List<SubscriptionEventInfo> _events = const [];
  bool _loading = true;
  String? _error;
  String? _requestingPlanId;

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
        _service.mySubscription(),
        _service.payments(),
        _service.history(),
      ]);
      if (!mounted) return;
      setState(() {
        _snapshot = results[0] as SubscriptionSnapshot;
        _payments = results[1] as List<SubscriptionPayment>;
        _events = results[2] as List<SubscriptionEventInfo>;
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
        _error = 'Impossible de charger votre abonnement.';
      });
    }
  }

  SubscriptionPayment? get _pendingPayment {
    for (final payment in _payments) {
      if (payment.status == 'PENDING') return payment;
    }
    return null;
  }

  String _planName(String planId) {
    for (final plan in _snapshot?.plans ?? const <SubscriptionPlan>[]) {
      if (plan.id == planId) return plan.name;
    }
    return planId;
  }

  String _featureLabel(String key) {
    for (final feature
        in _snapshot?.featureCatalog ?? const <PlanFeatureInfo>[]) {
      if (feature.key == key) return feature.label;
    }
    return key;
  }

  Future<void> _requestPlan(SubscriptionPlan plan) async {
    if (_requestingPlanId != null) return;
    if (_pendingPayment != null) {
      _show(
        'Une demande est déjà en attente de validation. '
        'Contactez l’administration si besoin.',
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Choisir ${plan.name} ?'),
        content: Text(
          'Formule ${plan.name} à ${Formatters.price(plan.price)} par mois. '
          'Le paiement est vérifié manuellement par l’équipe Lamsa : votre '
          'abonnement sera activé dès validation. Aucun prélèvement '
          'automatique n’est effectué.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Envoyer la demande'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _requestingPlanId = plan.id);
    try {
      await _service.requestPlan(plan.id);
      await _load();
      if (!mounted) return;
      _show('Demande envoyée. En attente de validation par l’administration.');
    } on ApiException catch (error) {
      _show(error.message);
    } catch (_) {
      _show('Impossible d’envoyer la demande pour le moment.');
    } finally {
      if (mounted) setState(() => _requestingPlanId = null);
    }
  }

  void _show(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mon abonnement'),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: ContentWidth(
          max: 760,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? _ErrorState(message: _error!, onRetry: _load)
              : RefreshIndicator(onRefresh: _load, child: _buildContent()),
        ),
      ),
    );
  }

  Widget _buildContent() {
    final snapshot = _snapshot!;
    final subscription = snapshot.subscription;
    final pending = _pendingPayment;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
      children: [
        if (subscription != null)
          _SubscriptionHero(subscription: subscription)
        else
          _NoSubscriptionCard(onChoose: () => _scrollHint()),
        if (pending != null) ...[
          const SizedBox(height: 12),
          _PendingPaymentCard(
            payment: pending,
            planName: _planName(pending.planId),
          ),
        ],
        if (subscription != null && !subscription.active) ...[
          const SizedBox(height: 12),
          _ExpiredNotice(subscription: subscription),
        ],
        const SizedBox(height: 26),
        const SectionHeader(
          eyebrow: 'OFFRES',
          title: 'Choisissez votre formule',
          subtitle:
              'Un abonnement indépendant pour chaque compte professionnel.',
        ),
        const SizedBox(height: 12),
        for (final plan in snapshot.plans) ...[
          _PlanCard(
            plan: plan,
            subscription: subscription,
            featureLabels: [
              for (final key in plan.featureKeys) _featureLabel(key),
            ],
            pendingPlanId: pending?.planId,
            requesting: _requestingPlanId == plan.id,
            busy: _requestingPlanId != null,
            onChoose: () => _requestPlan(plan),
          ),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 12),
        const SectionHeader(
          eyebrow: 'INCLUS',
          title: 'Vos fonctionnalités',
          subtitle: 'Ce que votre abonnement débloque aujourd’hui.',
        ),
        const SizedBox(height: 12),
        if (subscription != null)
          _FeaturesCard(
            available: subscription.availableFeatures,
            locked: [
              for (final feature in subscription.lockedFeatures)
                if (feature.plan != 'BUSINESS' ||
                    subscription.plan.code == 'BUSINESS')
                  feature,
            ],
          ),
        const SizedBox(height: 24),
        const SectionHeader(
          eyebrow: 'PAIEMENTS',
          title: 'Historique des paiements',
          subtitle: 'Les paiements sont vérifiés manuellement.',
        ),
        const SizedBox(height: 12),
        if (_payments.isEmpty)
          const _EmptyNote(text: 'Aucun paiement enregistré pour le moment.')
        else
          for (final payment in _payments)
            _PaymentTile(payment: payment, planName: _planName(payment.planId)),
        const SizedBox(height: 24),
        const SectionHeader(
          eyebrow: 'ACTIVITÉ',
          title: 'Historique de l’abonnement',
        ),
        const SizedBox(height: 12),
        if (_events.isEmpty)
          const _EmptyNote(text: 'Aucun événement pour le moment.')
        else
          for (final event in _events)
            _EventTile(event: event, planName: _planName),
      ],
    );
  }

  void _scrollHint() {
    _show('Choisissez une formule ci-dessous pour envoyer une demande.');
  }
}

class _SubscriptionHero extends StatelessWidget {
  const _SubscriptionHero({required this.subscription});

  final ProfessionalSubscription subscription;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final plan = subscription.plan;
    final (statusLabel, statusColor) = _statusStyle(palette, subscription);
    final subtitle = switch (subscription.status) {
      'TRIAL' =>
        'Essai gratuit · ${subscription.daysLeft} jour${subscription.daysLeft > 1 ? 's' : ''} restant${subscription.daysLeft > 1 ? 's' : ''}',
      'ACTIVE' =>
        'Actif · ${subscription.daysLeft} jour${subscription.daysLeft > 1 ? 's' : ''} restant${subscription.daysLeft > 1 ? 's' : ''}',
      'CANCELLED' => 'Abonnement annulé',
      'PENDING' => 'Paiement requis pour activer votre formule',
      _ => 'Abonnement expiré',
    };
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.ink, palette.inkSoft],
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: palette.shadow.withValues(alpha: 0.22),
            blurRadius: 30,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'VOTRE FORMULE',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.8,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: statusColor.withValues(alpha: 0.5)),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  plan.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                  ),
                ),
              ),
              Text(
                '${Formatters.price(plan.price)} / mois',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.82),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.8),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (subscription.currentPeriodEnd != null) ...[
            const SizedBox(height: 4),
            Text(
              subscription.active
                  ? 'Échéance le ${Formatters.fullDate(subscription.currentPeriodEnd!)}'
                  : 'Fin le ${Formatters.fullDate(subscription.currentPeriodEnd!)}',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.6),
                fontSize: 11.5,
              ),
            ),
          ],
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _HeroPill(
                icon: Icons.check_circle_rounded,
                label: subscription.active
                    ? '${subscription.availableFeatures.length} fonctions actives'
                    : '${subscription.availableFeatures.length} fonctions incluses',
              ),
              _HeroPill(
                icon: Icons.lock_outline_rounded,
                label: '${subscription.lockedFeatures.length} verrouillées',
              ),
              if (plan.trialDays > 0)
                _HeroPill(
                  icon: Icons.hourglass_top_rounded,
                  label: '${plan.trialDays} j d’essai',
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white70),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _NoSubscriptionCard extends StatelessWidget {
  const _NoSubscriptionCard({required this.onChoose});

  final VoidCallback onChoose;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return LiquidGlass(
      radius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Aucun abonnement',
            style: TextStyle(
              color: palette.ink,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Choisissez une formule pour activer votre espace professionnel.',
            style: TextStyle(color: palette.muted, fontSize: 12.5),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: onChoose,
            child: const Text('Découvrir les offres'),
          ),
        ],
      ),
    );
  }
}

class _PendingPaymentCard extends StatelessWidget {
  const _PendingPaymentCard({required this.payment, required this.planName});

  final SubscriptionPayment payment;
  final String planName;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.warning.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.warning.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.schedule_rounded, color: palette.warning, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Demande en attente de validation',
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Formule $planName · ${Formatters.price(payment.amount)}. '
                  'L’administration vérifie le paiement avant l’activation.',
                  style: TextStyle(color: palette.muted, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ExpiredNotice extends StatelessWidget {
  const _ExpiredNotice({required this.subscription});

  final ProfessionalSubscription subscription;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.danger.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, color: palette.danger, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              subscription.isPending
                  ? 'Votre formule est réservée. Réglez le paiement puis attendez la validation de l’administration pour activer vos outils.'
                  : subscription.isCancelled
                  ? 'Votre abonnement est annulé. Choisissez une formule pour réactiver votre espace.'
                  : 'Votre abonnement a expiré. Les nouvelles réservations et les modifications sont bloquées jusqu’au renouvellement.',
              style: TextStyle(
                color: palette.ink,
                fontSize: 12.5,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.subscription,
    required this.featureLabels,
    required this.pendingPlanId,
    required this.requesting,
    required this.busy,
    required this.onChoose,
  });

  final SubscriptionPlan plan;
  final ProfessionalSubscription? subscription;
  final List<String> featureLabels;
  final String? pendingPlanId;
  final bool requesting;
  final bool busy;
  final VoidCallback onChoose;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final current = subscription?.plan.id == plan.id;
    final currentActive = current && (subscription?.active ?? false);
    final pending = pendingPlanId == plan.id;
    final preview = featureLabels.take(5).toList();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: current ? palette.accent : palette.border,
          width: current ? 1.6 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: palette.shadow.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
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
                        Text(
                          plan.name,
                          style: TextStyle(
                            color: palette.ink,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                        if (current) ...[
                          const SizedBox(width: 8),
                          _MiniTag(label: 'Actuelle', color: palette.accent),
                        ],
                      ],
                    ),
                    if (plan.description.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        plan.description,
                        style: TextStyle(
                          color: palette.muted,
                          fontSize: 12,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    Formatters.price(plan.price),
                    style: TextStyle(
                      color: palette.ink,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                  Text(
                    '/ mois',
                    style: TextStyle(color: palette.muted, fontSize: 10.5),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _MiniTag(
                label: plan.trialDays > 0
                    ? 'Essai ${plan.trialDays} j'
                    : 'Paiement requis',
                color: plan.trialDays > 0 ? palette.goldDeep : palette.warning,
              ),
              _MiniTag(
                label: '${plan.featureKeys.length} fonctions',
                color: palette.muted,
              ),
              if (!plan.isActive)
                _MiniTag(label: 'Indisponible', color: palette.danger),
            ],
          ),
          if (preview.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final label in preview)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(
                  children: [
                    Icon(Icons.check_rounded, size: 15, color: palette.success),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(
                          color: palette.inkSoft,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (featureLabels.length > preview.length)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  '+ ${featureLabels.length - preview.length} autres fonctionnalités',
                  style: TextStyle(color: palette.muted, fontSize: 11),
                ),
              ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: currentActive
                ? OutlinedButton(
                    onPressed: null,
                    child: const Text('Votre offre actuelle'),
                  )
                : FilledButton(
                    onPressed: busy || !plan.isActive || pending
                        ? null
                        : onChoose,
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.action,
                      foregroundColor: palette.onAction,
                      minimumSize: const Size.fromHeight(46),
                    ),
                    child: requesting
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: palette.onAction,
                            ),
                          )
                        : Text(
                            pending
                                ? 'Demande en attente'
                                : current
                                ? 'Renouveler ${plan.name}'
                                : 'Choisir ${plan.name}',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _FeaturesCard extends StatelessWidget {
  const _FeaturesCard({required this.available, required this.locked});

  final List<PlanFeatureInfo> available;
  final List<PlanFeatureInfo> locked;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final feature in available)
            _FeatureRow(feature: feature, enabled: true, color: palette),
          if (locked.isNotEmpty) ...[
            const SizedBox(height: 8),
            Divider(color: palette.border, height: 1),
            const SizedBox(height: 8),
            for (final feature in locked)
              _FeatureRow(feature: feature, enabled: false, color: palette),
          ],
        ],
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({
    required this.feature,
    required this.enabled,
    required this.color,
  });

  final PlanFeatureInfo feature;
  final bool enabled;
  final AppPalette color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            enabled ? Icons.check_circle_rounded : Icons.lock_outline_rounded,
            size: 17,
            color: enabled ? color.success : color.muted,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        feature.label,
                        style: TextStyle(
                          color: enabled ? color.ink : color.muted,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (feature.comingSoon) ...[
                      const SizedBox(width: 6),
                      _MiniTag(label: 'Bientôt', color: color.goldDeep),
                    ],
                  ],
                ),
                if (feature.description.isNotEmpty)
                  Text(
                    feature.description,
                    style: TextStyle(color: color.muted, fontSize: 10.8),
                  ),
              ],
            ),
          ),
          if (!enabled)
            Text(
              feature.plan,
              style: TextStyle(
                color: color.muted,
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
        ],
      ),
    );
  }
}

class _PaymentTile extends StatelessWidget {
  const _PaymentTile({required this.payment, required this.planName});

  final SubscriptionPayment payment;
  final String planName;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final (label, color) = switch (payment.status) {
      'PAID' => ('Payé', palette.success),
      'PENDING' => ('En attente', palette.warning),
      'FAILED' => ('Échoué', palette.danger),
      'REFUNDED' => ('Remboursé', palette.muted),
      _ => (payment.status, palette.muted),
    };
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
          Icon(Icons.receipt_long_outlined, size: 18, color: palette.goldDeep),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$planName · ${Formatters.price(payment.amount)}',
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (payment.createdAt != null)
                  Text(
                    Formatters.fullDate(payment.createdAt!),
                    style: TextStyle(color: palette.muted, fontSize: 10.5),
                  ),
              ],
            ),
          ),
          _MiniTag(label: label, color: color),
        ],
      ),
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile({required this.event, required this.planName});

  final SubscriptionEventInfo event;
  final String Function(String) planName;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final label = switch (event.type) {
      'TRIAL_STARTED' => 'Essai gratuit démarré',
      'PAYMENT_REQUESTED' => 'Demande de paiement envoyée',
      'PLAN_ACTIVATED' => 'Abonnement activé',
      'ADMIN_UPDATED' => 'Mise à jour par l’administration',
      'ADMIN_RENEWAL' => 'Renouvellement administrateur',
      'CANCELLED' => 'Abonnement annulé',
      'PENDING' => 'Paiement requis',
      'EXPIRED' => 'Abonnement expiré',
      _ => event.type,
    };
    final plans = [
      if (event.fromPlanId != null) planName(event.fromPlanId!),
      if (event.toPlanId != null) planName(event.toPlanId!),
    ].where((name) => name.isNotEmpty).toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.history_rounded, size: 16, color: palette.muted),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (plans.isNotEmpty)
                  Text(
                    plans.join(' → '),
                    style: TextStyle(color: palette.muted, fontSize: 10.5),
                  ),
              ],
            ),
          ),
          if (event.createdAt != null)
            Text(
              Formatters.shortDate(event.createdAt!),
              style: TextStyle(color: palette.muted, fontSize: 10.5),
            ),
        ],
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote({required this.text});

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

(String, Color) _statusStyle(
  AppPalette palette,
  ProfessionalSubscription subscription,
) {
  return switch (subscription.status) {
    'ACTIVE' => ('Actif', palette.success),
    'TRIAL' => ('Essai', palette.gold),
    'PENDING' => ('En attente', palette.warning),
    'CANCELLED' => ('Annulé', palette.muted),
    _ => ('Expiré', palette.danger),
  };
}
