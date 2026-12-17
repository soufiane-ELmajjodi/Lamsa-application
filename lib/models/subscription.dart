// Plan, feature and subscription models mirrored from the API.

class PlanFeatureInfo {
  const PlanFeatureInfo({
    required this.key,
    required this.label,
    required this.description,
    required this.plan,
    this.enabled = false,
    this.comingSoon = false,
  });

  factory PlanFeatureInfo.fromJson(Map<String, dynamic> json) =>
      PlanFeatureInfo(
        key: json['key'] as String? ?? '',
        label: json['label'] as String? ?? '',
        description: json['description'] as String? ?? '',
        plan: json['plan'] as String? ?? 'BASIC',
        enabled: json['enabled'] as bool? ?? false,
        comingSoon: json['comingSoon'] as bool? ?? false,
      );

  final String key;
  final String label;
  final String description;
  final String plan;
  final bool enabled;
  final bool comingSoon;
}

class SubscriptionPlan {
  const SubscriptionPlan({
    required this.id,
    required this.code,
    required this.name,
    required this.description,
    required this.price,
    required this.currency,
    required this.interval,
    required this.trialDays,
    required this.rank,
    required this.isActive,
    required this.featureKeys,
  });

  factory SubscriptionPlan.fromJson(Map<String, dynamic> json) =>
      SubscriptionPlan(
        id: json['id'] as String? ?? '',
        code: json['code'] as String? ?? '',
        name: json['name'] as String? ?? '',
        description: json['description'] as String? ?? '',
        price: (json['price'] as num?)?.toDouble() ?? 0,
        currency: json['currency'] as String? ?? 'MAD',
        interval: json['interval'] as String? ?? 'MONTH',
        trialDays: (json['trialDays'] as num?)?.toInt() ?? 7,
        rank: (json['rank'] as num?)?.toInt() ?? 1,
        isActive: json['isActive'] as bool? ?? true,
        featureKeys: [
          for (final key in (json['features'] as List? ?? const []))
            if (key is String) key,
        ],
      );

  final String id;
  final String code;
  final String name;
  final String description;
  final double price;
  final String currency;
  final String interval;
  final int trialDays;
  final int rank;
  final bool isActive;
  final List<String> featureKeys;
}

class ProfessionalSubscription {
  const ProfessionalSubscription({
    required this.id,
    required this.status,
    required this.active,
    required this.plan,
    required this.startedAt,
    required this.trialEndsAt,
    required this.currentPeriodEnd,
    required this.cancelledAt,
    required this.daysLeft,
    required this.availableFeatures,
    required this.lockedFeatures,
  });

  factory ProfessionalSubscription.fromJson(
    Map<String, dynamic> json,
  ) => ProfessionalSubscription(
    id: json['id'] as String? ?? '',
    status: json['status'] as String? ?? 'EXPIRED',
    active: json['active'] as bool? ?? false,
    plan: SubscriptionPlan.fromJson(
      (json['plan'] as Map?)?.cast<String, dynamic>() ?? const {},
    ),
    startedAt: DateTime.tryParse(json['startedAt'] as String? ?? ''),
    trialEndsAt: DateTime.tryParse(json['trialEndsAt'] as String? ?? ''),
    currentPeriodEnd: DateTime.tryParse(
      json['currentPeriodEnd'] as String? ?? '',
    ),
    cancelledAt: DateTime.tryParse(json['cancelledAt'] as String? ?? ''),
    daysLeft: (json['daysLeft'] as num?)?.toInt() ?? 0,
    availableFeatures: [
      for (final item in (json['availableFeatures'] as List? ?? const []))
        if (item is Map) PlanFeatureInfo.fromJson(item.cast<String, dynamic>()),
    ],
    lockedFeatures: [
      for (final item in (json['lockedFeatures'] as List? ?? const []))
        if (item is Map) PlanFeatureInfo.fromJson(item.cast<String, dynamic>()),
    ],
  );

  final String id;
  final String status;
  final bool active;
  final SubscriptionPlan plan;
  final DateTime? startedAt;
  final DateTime? trialEndsAt;
  final DateTime? currentPeriodEnd;
  final DateTime? cancelledAt;
  final int daysLeft;
  final List<PlanFeatureInfo> availableFeatures;
  final List<PlanFeatureInfo> lockedFeatures;

  bool get isTrial => status == 'TRIAL';
  bool get isPending => status == 'PENDING';
  bool get isExpired => status == 'EXPIRED';
  bool get isCancelled => status == 'CANCELLED';

  bool hasFeature(String key) =>
      availableFeatures.any((feature) => feature.key == key);
}

class SubscriptionSnapshot {
  const SubscriptionSnapshot({
    required this.subscription,
    required this.plans,
    required this.featureCatalog,
  });

  factory SubscriptionSnapshot.fromJson(Map<String, dynamic> json) =>
      SubscriptionSnapshot(
        subscription: json['subscription'] is Map
            ? ProfessionalSubscription.fromJson(
                (json['subscription'] as Map).cast<String, dynamic>(),
              )
            : null,
        plans: [
          for (final item in (json['plans'] as List? ?? const []))
            if (item is Map)
              SubscriptionPlan.fromJson(item.cast<String, dynamic>()),
        ],
        featureCatalog: [
          for (final item in (json['featureCatalog'] as List? ?? const []))
            if (item is Map)
              PlanFeatureInfo.fromJson(item.cast<String, dynamic>()),
        ],
      );

  final ProfessionalSubscription? subscription;
  final List<SubscriptionPlan> plans;
  final List<PlanFeatureInfo> featureCatalog;
}

class SubscriptionPayment {
  const SubscriptionPayment({
    required this.id,
    required this.planId,
    required this.amount,
    required this.currency,
    required this.status,
    required this.provider,
    required this.createdAt,
    this.professionalName,
    this.professionalEmail,
  });

  factory SubscriptionPayment.fromJson(Map<String, dynamic> json) {
    final professional = (json['professional'] as Map?)
        ?.cast<String, dynamic>();
    return SubscriptionPayment(
      id: json['id'] as String? ?? '',
      planId: json['planId'] as String? ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      currency: json['currency'] as String? ?? 'MAD',
      status: json['status'] as String? ?? 'PENDING',
      provider: json['provider'] as String? ?? 'MANUAL',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
      professionalName: professional?['fullName'] as String?,
      professionalEmail: professional?['email'] as String?,
    );
  }

  final String id;
  final String planId;
  final double amount;
  final String currency;
  final String status;
  final String provider;
  final DateTime? createdAt;
  final String? professionalName;
  final String? professionalEmail;
}

class SubscriptionEventInfo {
  const SubscriptionEventInfo({
    required this.id,
    required this.type,
    required this.createdAt,
    this.fromPlanId,
    this.toPlanId,
  });

  factory SubscriptionEventInfo.fromJson(Map<String, dynamic> json) =>
      SubscriptionEventInfo(
        id: json['id'] as String? ?? '',
        type: json['type'] as String? ?? '',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
        fromPlanId: json['fromPlanId'] as String?,
        toPlanId: json['toPlanId'] as String?,
      );

  final String id;
  final String type;
  final DateTime? createdAt;
  final String? fromPlanId;
  final String? toPlanId;
}

class AdminSubscriptionRow {
  const AdminSubscriptionRow({
    required this.userId,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.subscription,
  });

  factory AdminSubscriptionRow.fromJson(Map<String, dynamic> json) =>
      AdminSubscriptionRow(
        userId: json['userId'] as String? ?? '',
        fullName: json['fullName'] as String? ?? '',
        email: json['email'] as String? ?? '',
        phone: json['phone'] as String?,
        subscription: json['subscription'] is Map
            ? ProfessionalSubscription.fromJson(
                (json['subscription'] as Map).cast<String, dynamic>(),
              )
            : null,
      );

  final String userId;
  final String fullName;
  final String email;
  final String? phone;
  final ProfessionalSubscription? subscription;
}

class AdminSubscriptionMetrics {
  const AdminSubscriptionMetrics({
    required this.mrr,
    required this.currency,
    required this.activeSubscriptions,
    required this.subscribersByPlan,
    required this.totalSubscriptions,
  });

  factory AdminSubscriptionMetrics.fromJson(Map<String, dynamic> json) =>
      AdminSubscriptionMetrics(
        mrr: (json['mrr'] as num?)?.toDouble() ?? 0,
        currency: json['currency'] as String? ?? 'MAD',
        activeSubscriptions:
            (json['activeSubscriptions'] as num?)?.toInt() ?? 0,
        subscribersByPlan: {
          for (final entry
              in (json['subscribersByPlan'] as Map? ?? const {}).entries)
            entry.key.toString(): (entry.value as num?)?.toInt() ?? 0,
        },
        totalSubscriptions: (json['totalSubscriptions'] as num?)?.toInt() ?? 0,
      );

  final double mrr;
  final String currency;
  final int activeSubscriptions;
  final Map<String, int> subscribersByPlan;
  final int totalSubscriptions;
}
