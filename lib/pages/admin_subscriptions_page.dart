import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';
import '../models/subscription.dart';
import '../services/api_client.dart';
import '../services/subscriptions_service.dart';
import '../state/app_state.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../state/notifications_inbox.dart';
import '../widgets/section_header.dart';
import 'notifications_page.dart';

/// Administrator console for subscriptions, manual payments, plans, prices
/// and feature permissions. Every change is enforced by the backend.
class AdminSubscriptionsPage extends StatefulWidget {
  const AdminSubscriptionsPage({super.key, this.service, this.initialTab = 0});

  final int initialTab;

  /// Injectable for tests; defaults to the HTTP-backed implementation.
  final SubscriptionsService? service;

  @override
  State<AdminSubscriptionsPage> createState() => _AdminSubscriptionsPageState();
}

class _AdminSubscriptionsPageState extends State<AdminSubscriptionsPage> {
  late final SubscriptionsService _service =
      widget.service ?? ApiSubscriptionsService();
  final TextEditingController _search = TextEditingController();

  AdminSubscriptionMetrics? _metrics;
  List<AdminSubscriptionRow> _rows = const [];
  List<SubscriptionPlan> _plans = const [];
  List<SubscriptionPayment> _payments = const [];
  List<PlanFeatureInfo> _catalog = const [];
  bool _loading = true;
  String? _error;
  String? _statusFilter;
  String? _planFilter;
  bool _actionBusy = false;

  @override
  void initState() {
    super.initState();
    notificationsInbox.refresh();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<Object>([
        _service.adminMetrics(),
        _service.adminSubscriptions(),
        _service.adminPlans(),
        _service.adminPayments(),
        _service.mySubscription(),
      ]);
      if (!mounted) return;
      setState(() {
        _metrics = results[0] as AdminSubscriptionMetrics;
        _rows = results[1] as List<AdminSubscriptionRow>;
        _plans = results[2] as List<SubscriptionPlan>;
        _payments = results[3] as List<SubscriptionPayment>;
        _catalog = (results[4] as SubscriptionSnapshot).featureCatalog;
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
        _error = 'Impossible de charger l’administration.';
      });
    }
  }

  String _planName(String planId) {
    for (final plan in _plans) {
      if (plan.id == planId) return plan.name;
    }
    for (final row in _rows) {
      final subscription = row.subscription;
      if (subscription != null && subscription.plan.id == planId) {
        return subscription.plan.name;
      }
    }
    return planId;
  }

  String _featureLabel(String key) {
    for (final feature in _catalog) {
      if (feature.key == key) return feature.label;
    }
    return key;
  }

  List<AdminSubscriptionRow> get _filteredRows {
    final query = _search.text.trim().toLowerCase();
    return [
      for (final row in _rows)
        if ((query.isEmpty ||
                row.fullName.toLowerCase().contains(query) ||
                row.email.toLowerCase().contains(query)) &&
            (_statusFilter == null ||
                row.subscription?.status == _statusFilter) &&
            (_planFilter == null || row.subscription?.plan.code == _planFilter))
          row,
    ];
  }

  void _show(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _run(Future<void> Function() action, String success) async {
    if (_actionBusy) return;
    setState(() => _actionBusy = true);
    try {
      await action();
      if (!mounted) return;
      await _load();
      if (mounted) _show(success);
    } on ApiException catch (error) {
      _show(error.message);
    } catch (_) {
      _show('L’opération a échoué.');
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    String action = 'Confirmer',
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(action),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _verifyPayment(SubscriptionPayment payment) async {
    final plan = _planName(payment.planId);
    final confirmed = await _confirm(
      title: 'Vérifier ce paiement ?',
      message:
          'Confirmez que le paiement de ${Formatters.price(payment.amount)} '
          'pour la formule $plan a bien été reçu. L’abonnement sera activé '
          'pour 30 jours.',
      action: 'Marquer comme payé',
    );
    if (!confirmed) return;
    await _run(
      () => _service.verifyPayment(payment.id),
      'Paiement vérifié, abonnement activé.',
    );
  }

  Future<void> _rowAction(AdminSubscriptionRow row, _RowAction action) async {
    final name = row.fullName;
    if (row.subscription == null && action != _RowAction.changePlan) {
      return;
    }
    switch (action) {
      case _RowAction.renew:
        await _run(
          () => _service.adminRenew(row.userId, days: 30),
          'Abonnement de $name renouvelé pour 30 jours.',
        );
      case _RowAction.extend:
        await _run(
          () => _service.adminUpdateSubscription(row.userId, extendDays: 30),
          'Abonnement de $name prolongé de 30 jours.',
        );
      case _RowAction.activate:
        await _run(
          () => _service.adminUpdateSubscription(row.userId, status: 'ACTIVE'),
          'Abonnement de $name activé.',
        );
      case _RowAction.expire:
        if (!await _confirm(
          title: 'Expirer cet abonnement ?',
          message:
              'L’espace professionnel de $name sera bloqué pour les nouvelles '
              'écritures et réservations.',
          action: 'Expirer',
        )) {
          return;
        }
        await _run(
          () => _service.adminUpdateSubscription(row.userId, status: 'EXPIRED'),
          'Abonnement de $name marqué comme expiré.',
        );
      case _RowAction.cancel:
        if (!await _confirm(
          title: 'Annuler cet abonnement ?',
          message:
              'L’abonnement de $name sera annulé mais ses données restent '
              'conservées.',
          action: 'Annuler l’abonnement',
        )) {
          return;
        }
        await _run(
          () =>
              _service.adminUpdateSubscription(row.userId, status: 'CANCELLED'),
          'Abonnement de $name annulé.',
        );
      case _RowAction.changePlan:
        final chosen = await showDialog<SubscriptionPlan>(
          context: context,
          builder: (context) => SimpleDialog(
            title: Text('Changer l’offre de $name'),
            children: [
              for (final plan in _plans)
                SimpleDialogOption(
                  onPressed: () => Navigator.of(context).pop(plan),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(plan.name),
                    subtitle: Text(
                      '${Formatters.price(plan.price)} / mois · 30 jours',
                    ),
                    trailing: Icon(
                      row.subscription?.plan.id == plan.id
                          ? Icons.check_circle_rounded
                          : Icons.chevron_right_rounded,
                    ),
                  ),
                ),
            ],
          ),
        );
        if (chosen == null) return;
        await _run(
          () => _service.adminRenew(row.userId, planId: chosen.id, days: 30),
          '${chosen.name} activé pour $name (30 jours).',
        );
    }
  }

  Future<void> _editPlan(SubscriptionPlan plan) async {
    final name = TextEditingController(text: plan.name);
    final description = TextEditingController(text: plan.description);
    final price = TextEditingController(text: plan.price.toStringAsFixed(0));
    final trial = TextEditingController(text: '${plan.trialDays}');
    var saving = false;
    String? localError;
    try {
      final saved = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text('Modifier ${plan.name}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: name,
                    decoration: const InputDecoration(
                      labelText: 'Nom de l’offre',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: description,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Description'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: price,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Prix mensuel (DH)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: trial,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Jours d’essai',
                    ),
                  ),
                  if (localError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      localError!,
                      style: const TextStyle(color: Colors.red, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving
                    ? null
                    : () => Navigator.of(context).pop(false),
                child: const Text('Annuler'),
              ),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        final parsedPrice = double.tryParse(
                          price.text.trim().replaceAll(',', '.'),
                        );
                        final parsedTrial = int.tryParse(trial.text.trim());
                        if (name.text.trim().length < 2 ||
                            parsedPrice == null ||
                            parsedPrice < 0 ||
                            parsedTrial == null ||
                            parsedTrial < 0 ||
                            parsedTrial > 90) {
                          setDialogState(
                            () => localError = 'Vérifiez le nom, le prix et les jours d’essai.',
                          );
                          return;
                        }
                        setDialogState(() {
                          saving = true;
                          localError = null;
                        });
                        try {
                          await _service.updatePlan(
                            plan.id,
                            name: name.text.trim(),
                            description: description.text.trim(),
                            price: parsedPrice,
                            trialDays: parsedTrial,
                          );
                          if (context.mounted) {
                            Navigator.of(context).pop(true);
                          }
                        } on ApiException catch (error) {
                          if (!context.mounted) return;
                          setDialogState(() {
                            saving = false;
                            localError = error.message;
                          });
                        } catch (_) {
                          if (!context.mounted) return;
                          setDialogState(() {
                            saving = false;
                            localError = 'Enregistrement impossible.';
                          });
                        }
                      },
                child: saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Enregistrer'),
              ),
            ],
          ),
        ),
      );
      if (saved == true && mounted) {
        await _load();
        if (mounted) _show('Offre mise à jour.');
      }
    } finally {
      // Leave controllers to GC while the dialog closes.
    }
  }

  Future<void> _updatePlanActive(SubscriptionPlan plan, bool active) async {
    await _run(
      () => _service.updatePlan(plan.id, isActive: active),
      active
          ? '${plan.name} est de nouveau proposé.'
          : '${plan.name} n’est plus proposé.',
    );
  }

  Future<void> _toggleFeature(
    SubscriptionPlan plan,
    String key,
    bool enabled,
  ) async {
    await _run(
      () => _service.toggleFeature(plan.id, key, enabled),
      enabled
          ? '${_featureLabel(key)} activé pour ${plan.name}.'
          : '${_featureLabel(key)} retiré de ${plan.name}.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = appState.user?.isAdmin ?? false;
    return DefaultTabController(
      length: 4,
      initialIndex: widget.initialTab.clamp(0, 3),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Administration Lamsa'),
          actions: [
            ListenableBuilder(
              listenable: notificationsInbox,
              builder: (context, _) {
                final count = notificationsInbox.unreadCount;
                return IconButton(
                  tooltip: 'Notifications',
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const NotificationsPage(),
                      ),
                    );
                    await notificationsInbox.refresh();
                  },
                  icon: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      const Icon(Icons.notifications_none_rounded),
                      if (count > 0)
                        PositionedDirectional(
                          top: -5,
                          end: -5,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.error,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              count > 99 ? '99+' : '$count',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 8,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
            IconButton(
              tooltip: 'Actualiser',
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Aperçu'),
              Tab(text: 'Abonnements'),
              Tab(text: 'Paiements'),
              Tab(text: 'Offres'),
            ],
          ),
        ),
        body: SafeArea(
          child: !isAdmin
              ? const _AdminOnlyState()
              : _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? _AdminError(message: _error!, onRetry: _load)
              : ContentWidth(
                  max: 900,
                  child: TabBarView(
                    children: [
                      _buildOverview(),
                      _buildSubscriptions(),
                      _buildPayments(),
                      _buildPlans(),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildOverview() {
    final metrics = _metrics;
    final pending = [
      for (final payment in _payments)
        if (payment.status == 'PENDING') payment,
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        const SectionHeader(
          eyebrow: 'REVENUS',
          title: 'Vue d’ensemble',
          subtitle:
              'Les essais gratuits ne sont pas comptés dans le revenu mensuel.',
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _MetricTile(
              label: 'Revenu mensuel (MRR)',
              value: Formatters.price(metrics?.mrr ?? 0),
              icon: Icons.trending_up_rounded,
            ),
            _MetricTile(
              label: 'Abonnés actifs',
              value: '${metrics?.activeSubscriptions ?? 0}',
              icon: Icons.verified_user_outlined,
            ),
            _MetricTile(
              label: 'Abonnements au total',
              value: '${metrics?.totalSubscriptions ?? 0}',
              icon: Icons.groups_outlined,
            ),
            _MetricTile(
              label: 'Paiements en attente',
              value: '${pending.length}',
              icon: Icons.hourglass_bottom_rounded,
            ),
          ],
        ),
        const SizedBox(height: 22),
        const SectionHeader(eyebrow: 'RÉPARTITION', title: 'Par formule'),
        const SizedBox(height: 10),
        for (final plan in _plans)
          _PlanMetricRow(
            plan: plan,
            subscribers: metrics?.subscribersByPlan[plan.code] ?? 0,
          ),
        const SizedBox(height: 22),
        const SectionHeader(
          eyebrow: 'À TRAITER',
          title: 'Paiements en attente',
          subtitle: 'Vérifiez le paiement reçu avant d’activer un abonnement.',
        ),
        const SizedBox(height: 10),
        if (pending.isEmpty)
          const _EmptyNote(text: 'Aucun paiement en attente.')
        else
          for (final payment in pending)
            _PaymentCard(
              payment: payment,
              planName: _planName(payment.planId),
              onVerify: _actionBusy ? null : () => _verifyPayment(payment),
            ),
      ],
    );
  }

  Widget _buildSubscriptions() {
    final rows = _filteredRows;
    final palette = AppPalette.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Rechercher un professionnel…',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () => setState(_search.clear),
                      icon: const Icon(Icons.close_rounded),
                    ),
            ),
          ),
        ),
        SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              for (final status in const [
                null,
                'TRIAL',
                'ACTIVE',
                'PENDING',
                'EXPIRED',
                'CANCELLED',
              ])
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 7),
                  child: FilterChip(
                    label: Text(_statusLabel(status)),
                    selected: _statusFilter == status,
                    onSelected: (_) => setState(() => _statusFilter = status),
                  ),
                ),
              for (final code in const [null, 'BASIC', 'PRO', 'BUSINESS'])
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 7),
                  child: FilterChip(
                    label: Text(code ?? 'Toutes offres'),
                    selected: _planFilter == code,
                    onSelected: (_) => setState(() => _planFilter = code),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: rows.isEmpty
              ? Center(
                  child: Text(
                    'Aucun abonnement ne correspond.',
                    style: TextStyle(color: palette.muted, fontSize: 13),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                  itemCount: rows.length,
                  itemBuilder: (context, index) => _AdminRowCard(
                    row: rows[index],
                    actionBusy: _actionBusy,
                    onAction: _rowAction,
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildPayments() {
    final palette = AppPalette.of(context);
    if (_payments.isEmpty) {
      return Center(
        child: Text(
          'Aucun paiement enregistré.',
          style: TextStyle(color: palette.muted, fontSize: 13),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        for (final payment in _payments)
          _PaymentCard(
            payment: payment,
            planName: _planName(payment.planId),
            onVerify: _actionBusy || payment.status != 'PENDING'
                ? null
                : () => _verifyPayment(payment),
          ),
      ],
    );
  }

  Widget _buildPlans() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        const SectionHeader(
          eyebrow: 'CONFIGURATION',
          title: 'Offres & fonctionnalités',
          subtitle: 'Les prix et permissions s’appliquent immédiatement côté serveur.',
        ),
        const SizedBox(height: 14),
        for (final plan in _plans) ...[
          _AdminPlanCard(
            plan: plan,
            catalog: [
              for (final feature in _catalog)
                if (feature.plan == plan.code) feature,
            ],
            busy: _actionBusy,
            onEdit: () => _editPlan(plan),
            onActiveChanged: (value) => _updatePlanActive(plan, value),
            onToggleFeature: (key, enabled) =>
                _toggleFeature(plan, key, enabled),
          ),
          const SizedBox(height: 14),
        ],
      ],
    );
  }

  static String _statusLabel(String? status) => switch (status) {
    'TRIAL' => 'Essai',
    'ACTIVE' => 'Actifs',
    'PENDING' => 'En attente',
    'EXPIRED' => 'Expirés',
    'CANCELLED' => 'Annulés',
    _ => 'Tous',
  };
}

enum _RowAction { renew, extend, activate, expire, cancel, changePlan }

class _AdminRowCard extends StatelessWidget {
  const _AdminRowCard({
    required this.row,
    required this.actionBusy,
    required this.onAction,
  });

  final AdminSubscriptionRow row;
  final bool actionBusy;
  final void Function(AdminSubscriptionRow, _RowAction) onAction;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final subscription = row.subscription;
    final (status, statusColor) = subscription == null
        ? ('Sans plan', palette.muted)
        : switch (subscription.status) {
            'ACTIVE' => ('Actif', palette.success),
            'TRIAL' => ('Essai', palette.goldDeep),
            'PENDING' => ('Paiement requis', palette.warning),
            'CANCELLED' => ('Annulé', palette.muted),
            _ => ('Expiré', palette.danger),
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.fullName,
                      style: TextStyle(
                        color: palette.ink,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (row.email.isNotEmpty)
                      Text(
                        row.email,
                        style: TextStyle(color: palette.muted, fontSize: 11.5),
                      ),
                  ],
                ),
              ),
              _Tag(label: status, color: statusColor),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _Tag(
                label: subscription?.plan.name ?? 'Aucun plan',
                color: subscription == null ? palette.muted : palette.goldDeep,
              ),
              _Tag(label: status, color: statusColor),
              if (subscription != null)
                _Tag(
                  label: '${subscription.daysLeft} j restants',
                  color: palette.muted,
                ),
              if (subscription != null)
                _Tag(
                  label: '${subscription.availableFeatures.length} fonctions',
                  color: palette.muted,
                ),
            ],
          ),
          if (subscription?.currentPeriodEnd != null) ...[
            const SizedBox(height: 6),
            Text(
              'Échéance : ${Formatters.fullDate(subscription!.currentPeriodEnd!)}',
              style: TextStyle(color: palette.muted, fontSize: 11),
            ),
          ],
          if (subscription != null) ...[
            const SizedBox(height: 4),
            Material(
              type: MaterialType.transparency,
              child: Theme(
                data: Theme.of(context)
                    .copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: const EdgeInsets.only(bottom: 6),
                  dense: true,
                  title: Text(
                    'Fonctionnalités (${subscription.availableFeatures.length})',
                    style: TextStyle(
                      color: palette.ink,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  children: [
                    for (final feature in subscription.availableFeatures)
                      _FeatureLine(
                        label: feature.label,
                        enabled: true,
                        detail: 'Incluse',
                        color: palette,
                      ),
                    for (final feature in subscription.lockedFeatures)
                      _FeatureLine(
                        label: feature.label,
                        enabled: false,
                        detail: feature.plan,
                        color: palette,
                      ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              if (subscription == null)
                FilledButton.tonalIcon(
                  onPressed: actionBusy
                      ? null
                      : () => onAction(row, _RowAction.changePlan),
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: const Text('Attribuer un plan'),
                )
              else ...[
                TextButton(
                  onPressed: actionBusy
                      ? null
                      : () => onAction(row, _RowAction.changePlan),
                  child: const Text('Changer de plan'),
                ),
                TextButton(
                  onPressed: actionBusy
                      ? null
                      : () => onAction(row, _RowAction.renew),
                  child: const Text('Renouveler'),
                ),
                TextButton(
                  onPressed: actionBusy
                      ? null
                      : () => onAction(row, _RowAction.extend),
                  child: const Text('+30 jours'),
                ),
                TextButton(
                  onPressed: actionBusy
                      ? null
                      : () => onAction(
                          row,
                          subscription.active
                              ? _RowAction.expire
                              : _RowAction.activate,
                        ),
                  child: Text(subscription.active ? 'Suspendre' : 'Activer'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _FeatureLine extends StatelessWidget {
  const _FeatureLine({
    required this.label,
    required this.enabled,
    required this.detail,
    required this.color,
  });

  final String label;
  final bool enabled;
  final String detail;
  final AppPalette color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(
            enabled ? Icons.check_circle_rounded : Icons.lock_outline_rounded,
            size: 14,
            color: enabled ? color.success : color.muted,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: enabled ? color.ink : color.muted,
                fontSize: 11,
              ),
            ),
          ),
          Text(
            detail,
            style: TextStyle(
              color: color.muted,
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({
    required this.payment,
    required this.planName,
    required this.onVerify,
  });

  final SubscriptionPayment payment;
  final String planName;
  final VoidCallback? onVerify;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final (status, color) = switch (payment.status) {
      'PAID' => ('Payé', palette.success),
      'PENDING' => ('En attente', palette.warning),
      'FAILED' => ('Échoué', palette.danger),
      'REFUNDED' => ('Remboursé', palette.muted),
      _ => (payment.status, palette.muted),
    };
    final who = payment.professionalName ?? payment.professionalEmail ?? '';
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
              Expanded(
                child: Text(
                  who.isEmpty ? planName : who,
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              _Tag(label: status, color: color),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            '$planName · ${Formatters.price(payment.amount)} · paiement manuel',
            style: TextStyle(color: palette.muted, fontSize: 11.5),
          ),
          if (payment.createdAt != null)
            Text(
              Formatters.fullDate(payment.createdAt!),
              style: TextStyle(color: palette.muted, fontSize: 10.5),
            ),
          if (onVerify != null) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onVerify,
                style: FilledButton.styleFrom(
                  backgroundColor: palette.action,
                  foregroundColor: palette.onAction,
                ),
                icon: const Icon(Icons.verified_outlined, size: 18),
                label: const Text('Vérifier le paiement'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AdminPlanCard extends StatelessWidget {
  const _AdminPlanCard({
    required this.plan,
    required this.catalog,
    required this.busy,
    required this.onEdit,
    required this.onActiveChanged,
    required this.onToggleFeature,
  });

  final SubscriptionPlan plan;
  final List<PlanFeatureInfo> catalog;
  final bool busy;
  final VoidCallback onEdit;
  final ValueChanged<bool> onActiveChanged;
  final void Function(String, bool) onToggleFeature;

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
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan.name,
                      style: TextStyle(
                        color: palette.ink,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${Formatters.price(plan.price)} / mois · '
                      '${plan.trialDays > 0 ? 'essai ${plan.trialDays} j' : 'sans essai'}',
                      style: TextStyle(color: palette.muted, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              Switch(
                value: plan.isActive,
                onChanged: busy ? null : onActiveChanged,
              ),
              IconButton(
                tooltip: 'Modifier l’offre',
                onPressed: busy ? null : onEdit,
                icon: const Icon(Icons.edit_outlined, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'FONCTIONNALITÉS',
            style: TextStyle(
              color: palette.muted,
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 4),
          for (final feature in catalog)
            SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Row(
                children: [
                  Flexible(
                    child: Text(
                      feature.label,
                      style: TextStyle(
                        color: palette.ink,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (feature.comingSoon) ...[
                    const SizedBox(width: 6),
                    _Tag(label: 'Bientôt', color: palette.goldDeep),
                  ],
                ],
              ),
              subtitle: feature.description.isEmpty
                  ? null
                  : Text(
                      feature.description,
                      style: TextStyle(color: palette.muted, fontSize: 10.5),
                    ),
              value: plan.featureKeys.contains(feature.key),
              onChanged: busy
                  ? null
                  : (value) => onToggleFeature(feature.key, value),
            ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.icon,
  });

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
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          Text(label, style: TextStyle(color: palette.muted, fontSize: 10.5)),
        ],
      ),
    );
  }
}

class _PlanMetricRow extends StatelessWidget {
  const _PlanMetricRow({required this.plan, required this.subscribers});

  final SubscriptionPlan plan;
  final int subscribers;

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
          _Tag(label: plan.name, color: palette.goldDeep),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${Formatters.price(plan.price)} / mois',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: palette.muted, fontSize: 11.5),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$subscribers abonné${subscribers > 1 ? 's' : ''}',
            style: TextStyle(
              color: palette.ink,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.color});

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

class _AdminOnlyState extends StatelessWidget {
  const _AdminOnlyState();

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.shield_outlined, size: 42, color: palette.muted),
            const SizedBox(height: 10),
            Text(
              'Cet espace est réservé aux administrateurs Lamsa.',
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.muted, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminError extends StatelessWidget {
  const _AdminError({required this.message, required this.onRetry});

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
