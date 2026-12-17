import 'package:flutter_application_1/models/subscription.dart';
import 'package:flutter_application_1/services/subscriptions_service.dart';

PlanFeatureInfo fakeFeature(
  String key,
  String label,
  String plan, {
  bool comingSoon = false,
}) => PlanFeatureInfo(
  key: key,
  label: label,
  description: 'Description $label',
  plan: plan,
  enabled: false,
  comingSoon: comingSoon,
);

List<PlanFeatureInfo> fakeFeatureCatalog() => [
  fakeFeature('profile_management', 'Profil professionnel', 'BASIC'),
  fakeFeature('services_management', 'Prestations & prix', 'BASIC'),
  fakeFeature('portfolio_photos', 'Photos du portfolio', 'BASIC'),
  fakeFeature('reservations', 'Réservations illimitées', 'BASIC'),
  fakeFeature('calendar', 'Calendrier', 'BASIC'),
  fakeFeature('reviews', 'Avis & notes', 'BASIC'),
  fakeFeature('standard_visibility', 'Visibilité standard', 'BASIC'),
  fakeFeature('video_portfolio', 'Portfolio vidéo', 'PRO'),
  fakeFeature('promotions', 'Promotions & réductions', 'PRO'),
  fakeFeature('advanced_stats', 'Statistiques avancées', 'PRO'),
  fakeFeature('premium_visibility', 'Visibilité premium', 'PRO'),
  fakeFeature('monthly_reports', 'Rapports mensuels', 'PRO'),
  fakeFeature('staff_management', 'Gestion de l’équipe', 'BUSINESS'),
  fakeFeature('employee_accounts', 'Comptes employés', 'BUSINESS'),
  fakeFeature('employee_schedules', 'Plannings employés', 'BUSINESS'),
  fakeFeature('employee_stats', 'Statistiques employés', 'BUSINESS'),
  fakeFeature('business_reports', 'Rapports business', 'BUSINESS'),
  fakeFeature('multi_branch', 'Multi-établissements', 'BUSINESS'),
  fakeFeature('departments', 'Départements', 'BUSINESS'),
];

SubscriptionPlan fakePlan({
  String code = 'PRO',
  String name = 'Pro',
  double price = 99,
  int rank = 2,
  int trialDays = 7,
  bool isActive = true,
  List<String>? features,
}) => SubscriptionPlan(
  id: 'plan_${code.toLowerCase()}',
  code: code,
  name: name,
  description: 'La formule $name pour les professionnels.',
  price: price,
  currency: 'MAD',
  interval: 'MONTH',
  trialDays: trialDays,
  rank: rank,
  isActive: isActive,
  featureKeys:
      features ??
      switch (code) {
        'BASIC' => [
          'profile_management',
          'services_management',
          'portfolio_photos',
          'reservations',
          'calendar',
          'reviews',
          'standard_visibility',
        ],
        'BUSINESS' => [
          'profile_management',
          'services_management',
          'portfolio_photos',
          'reservations',
          'calendar',
          'reviews',
          'standard_visibility',
          'video_portfolio',
          'promotions',
          'advanced_stats',
          'premium_visibility',
          'monthly_reports',
          'staff_management',
          'employee_accounts',
          'employee_schedules',
          'employee_stats',
          'business_reports',
          'multi_branch',
          'departments',
        ],
        _ => [
          'profile_management',
          'services_management',
          'portfolio_photos',
          'reservations',
          'calendar',
          'reviews',
          'standard_visibility',
          'video_portfolio',
          'promotions',
        ],
      },
);

List<SubscriptionPlan> fakePlans() => [
  fakePlan(code: 'BASIC', name: 'Basic', price: 49, rank: 1),
  fakePlan(code: 'PRO', name: 'Pro', price: 99, rank: 2),
];

ProfessionalSubscription fakeSubscription({
  String status = 'TRIAL',
  SubscriptionPlan? plan,
  int daysLeft = 5,
  bool? active,
}) {
  final chosen = plan ?? fakePlan();
  final catalog = fakeFeatureCatalog();
  final enabled = chosen.featureKeys.toSet();
  return ProfessionalSubscription(
    id: 'sub_1',
    status: status,
    active: active ?? (status == 'TRIAL' || status == 'ACTIVE'),
    plan: chosen,
    startedAt: DateTime(2026, 11, 1),
    trialEndsAt: DateTime(2026, 11, 8),
    currentPeriodEnd: DateTime(2026, 11, 8),
    cancelledAt: status == 'CANCELLED' ? DateTime(2026, 11, 7) : null,
    daysLeft: daysLeft,
    availableFeatures: [
      for (final feature in catalog)
        if (enabled.contains(feature.key))
          PlanFeatureInfo(
            key: feature.key,
            label: feature.label,
            description: feature.description,
            plan: feature.plan,
            enabled: true,
            comingSoon: feature.comingSoon,
          ),
    ],
    lockedFeatures: [
      for (final feature in catalog)
        if (!enabled.contains(feature.key)) feature,
    ],
  );
}

SubscriptionSnapshot fakeSnapshot({
  ProfessionalSubscription? subscription,
  List<SubscriptionPlan>? plans,
}) => SubscriptionSnapshot(
  subscription: subscription ?? fakeSubscription(),
  plans: plans ?? fakePlans(),
  featureCatalog: fakeFeatureCatalog(),
);

SubscriptionPayment fakePayment({
  String id = 'pay_1',
  String planId = 'plan_basic',
  double amount = 49,
  String status = 'PENDING',
  DateTime? createdAt,
  String? professionalName,
  String? professionalEmail,
}) => SubscriptionPayment(
  id: id,
  planId: planId,
  amount: amount,
  currency: 'MAD',
  status: status,
  provider: 'MANUAL',
  createdAt: createdAt ?? DateTime(2026, 11, 2),
  professionalName: professionalName,
  professionalEmail: professionalEmail,
);

SubscriptionEventInfo fakeEvent({
  String id = 'evt_1',
  String type = 'TRIAL_STARTED',
}) => SubscriptionEventInfo(
  id: id,
  type: type,
  createdAt: DateTime(2026, 11, 1),
  toPlanId: 'plan_pro',
);

AdminSubscriptionRow fakeAdminRow({
  String userId = 'user_1',
  String fullName = 'Amine Tazi',
  String email = 'amine@salon.ma',
  ProfessionalSubscription? subscription,
}) => AdminSubscriptionRow(
  userId: userId,
  fullName: fullName,
  email: email,
  phone: '0612345678',
  subscription: subscription ?? fakeSubscription(),
);

class FakeSubscriptionsService implements SubscriptionsService {
  FakeSubscriptionsService({
    SubscriptionSnapshot? snapshot,
    List<SubscriptionPayment>? payments,
    List<SubscriptionEventInfo>? events,
    AdminSubscriptionMetrics? metrics,
    List<AdminSubscriptionRow>? rows,
    List<SubscriptionPlan>? plans,
    List<SubscriptionPayment>? adminPayments,
  }) : snapshotValue = snapshot ?? fakeSnapshot(),
       paymentsValue = payments ?? const [],
       eventsValue = events ?? const [],
       metricsValue =
           metrics ??
           const AdminSubscriptionMetrics(
             mrr: 0,
             currency: 'MAD',
             activeSubscriptions: 0,
             subscribersByPlan: {'BASIC': 0, 'PRO': 0, 'BUSINESS': 0},
             totalSubscriptions: 0,
           ),
       rowsValue = rows ?? const [],
       plansValue = plans ?? fakePlans(),
       adminPaymentsValue = adminPayments ?? const [];

  SubscriptionSnapshot snapshotValue;
  List<SubscriptionPayment> paymentsValue;
  List<SubscriptionEventInfo> eventsValue;
  AdminSubscriptionMetrics metricsValue;
  List<AdminSubscriptionRow> rowsValue;
  List<SubscriptionPlan> plansValue;
  List<SubscriptionPayment> adminPaymentsValue;

  String? lastRequestedPlanId;
  String? verifiedPaymentId;
  String? updatedUserId;
  String? updatedPlanId;
  String? updatedStatus;
  int? updatedExtendDays;
  String? renewedUserId;
  String? renewedPlanId;
  String? toggledPlanId;
  String? toggledFeatureKey;
  bool? toggledEnabled;
  bool updatePlanCalled = false;

  @override
  Future<SubscriptionSnapshot> publicPlans() async => snapshotValue;

  @override
  Future<SubscriptionSnapshot> mySubscription() async => snapshotValue;

  @override
  Future<List<SubscriptionPayment>> payments() async => paymentsValue;

  @override
  Future<List<SubscriptionEventInfo>> history() async => eventsValue;

  @override
  Future<SubscriptionPayment> requestPlan(String planId) async {
    lastRequestedPlanId = planId;
    final plan = plansValue.firstWhere((item) => item.id == planId);
    final payment = fakePayment(planId: planId, amount: plan.price);
    paymentsValue = [payment, ...paymentsValue];
    return payment;
  }

  @override
  Future<AdminSubscriptionMetrics> adminMetrics() async => metricsValue;

  @override
  Future<List<AdminSubscriptionRow>> adminSubscriptions({
    String? query,
    String? status,
    String? planCode,
  }) async => rowsValue;

  @override
  Future<List<SubscriptionPlan>> adminPlans() async => plansValue;

  @override
  Future<SubscriptionPlan> updatePlan(
    String planId, {
    String? name,
    String? description,
    double? price,
    int? trialDays,
    bool? isActive,
  }) async {
    updatePlanCalled = true;
    final index = plansValue.indexWhere((plan) => plan.id == planId);
    if (index < 0) return plansValue.first;
    final current = plansValue[index];
    final updated = SubscriptionPlan(
      id: current.id,
      code: current.code,
      name: name ?? current.name,
      description: description ?? current.description,
      price: price ?? current.price,
      currency: current.currency,
      interval: current.interval,
      trialDays: trialDays ?? current.trialDays,
      rank: current.rank,
      isActive: isActive ?? current.isActive,
      featureKeys: current.featureKeys,
    );
    plansValue = [...plansValue]..[index] = updated;
    return updated;
  }

  @override
  Future<void> toggleFeature(
    String planId,
    String featureKey,
    bool enabled,
  ) async {
    toggledPlanId = planId;
    toggledFeatureKey = featureKey;
    toggledEnabled = enabled;
  }

  @override
  Future<List<SubscriptionPayment>> adminPayments() async => adminPaymentsValue;

  @override
  Future<void> verifyPayment(String paymentId) async {
    verifiedPaymentId = paymentId;
    adminPaymentsValue = [
      for (final payment in adminPaymentsValue)
        payment.id == paymentId
            ? fakePayment(
                id: payment.id,
                planId: payment.planId,
                amount: payment.amount,
                status: 'PAID',
              )
            : payment,
    ];
  }

  @override
  Future<ProfessionalSubscription> adminUpdateSubscription(
    String userId, {
    String? planId,
    String? status,
    int? extendDays,
  }) async {
    updatedUserId = userId;
    updatedPlanId = planId;
    updatedStatus = status;
    updatedExtendDays = extendDays;
    return snapshotValue.subscription ?? fakeSubscription();
  }

  @override
  Future<ProfessionalSubscription> adminRenew(
    String userId, {
    String? planId,
    int days = 30,
  }) async {
    renewedUserId = userId;
    renewedPlanId = planId;
    return snapshotValue.subscription ?? fakeSubscription();
  }
}
