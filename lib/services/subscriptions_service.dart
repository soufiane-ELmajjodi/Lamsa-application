import '../models/subscription.dart';
import 'api_client.dart';

/// Professional subscriptions and admin operations.
abstract class SubscriptionsService {
  /// Public plan catalog shown before professional login/sign-up.
  Future<SubscriptionSnapshot> publicPlans();
  Future<SubscriptionSnapshot> mySubscription();
  Future<List<SubscriptionPayment>> payments();
  Future<List<SubscriptionEventInfo>> history();
  Future<SubscriptionPayment> requestPlan(String planId);

  Future<AdminSubscriptionMetrics> adminMetrics();
  Future<List<AdminSubscriptionRow>> adminSubscriptions({
    String? query,
    String? status,
    String? planCode,
  });
  Future<List<SubscriptionPlan>> adminPlans();
  Future<SubscriptionPlan> updatePlan(
    String planId, {
    String? name,
    String? description,
    double? price,
    int? trialDays,
    bool? isActive,
  });
  Future<void> toggleFeature(String planId, String featureKey, bool enabled);
  Future<List<SubscriptionPayment>> adminPayments();
  Future<void> verifyPayment(String paymentId);
  Future<ProfessionalSubscription> adminUpdateSubscription(
    String userId, {
    String? planId,
    String? status,
    int? extendDays,
  });
  Future<ProfessionalSubscription> adminRenew(
    String userId, {
    String? planId,
    int days = 30,
  });
}

class ApiSubscriptionsService implements SubscriptionsService {
  ApiSubscriptionsService({ApiClient? client}) : _client = client ?? apiClient;

  final ApiClient _client;

  @override
  Future<SubscriptionSnapshot> publicPlans() async {
    final response = await _client.get('/subscription-plans');
    return SubscriptionSnapshot.fromJson(_map(response['data']));
  }

  @override
  Future<SubscriptionSnapshot> mySubscription() async {
    final response = await _client.get('/subscriptions/me', auth: true);
    return SubscriptionSnapshot.fromJson(_map(response['data']));
  }

  @override
  Future<List<SubscriptionPayment>> payments() async {
    final response = await _client.get('/subscriptions/payments', auth: true);
    return _list<SubscriptionPayment>(
      response['data'],
      SubscriptionPayment.fromJson,
    );
  }

  @override
  Future<List<SubscriptionEventInfo>> history() async {
    final response = await _client.get('/subscriptions/history', auth: true);
    return _list<SubscriptionEventInfo>(
      response['data'],
      SubscriptionEventInfo.fromJson,
    );
  }

  @override
  Future<SubscriptionPayment> requestPlan(String planId) async {
    final response = await _client.post(
      '/subscriptions/request',
      auth: true,
      body: {'planId': planId},
    );
    return SubscriptionPayment.fromJson(_map(response['data']));
  }

  @override
  Future<AdminSubscriptionMetrics> adminMetrics() async {
    final response = await _client.get(
      '/admin/subscriptions/metrics',
      auth: true,
    );
    return AdminSubscriptionMetrics.fromJson(_map(response['data']));
  }

  @override
  Future<List<AdminSubscriptionRow>> adminSubscriptions({
    String? query,
    String? status,
    String? planCode,
  }) async {
    final response = await _client.get(
      '/admin/subscriptions',
      auth: true,
      query: {
        if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
        if (status != null && status.isNotEmpty) 'status': status,
        if (planCode != null && planCode.isNotEmpty) 'plan': planCode,
      },
    );
    return _list<AdminSubscriptionRow>(
      response['data'],
      AdminSubscriptionRow.fromJson,
    );
  }

  @override
  Future<List<SubscriptionPlan>> adminPlans() async {
    final response = await _client.get('/admin/subscription-plans', auth: true);
    return _list<SubscriptionPlan>(response['data'], SubscriptionPlan.fromJson);
  }

  @override
  Future<SubscriptionPlan> updatePlan(
    String planId, {
    String? name,
    String? description,
    double? price,
    int? trialDays,
    bool? isActive,
  }) async {
    final response = await _client.patch(
      '/admin/subscription-plans/$planId',
      auth: true,
      body: {
        'name': ?name,
        'description': ?description,
        'price': ?price,
        'trialDays': ?trialDays,
        'isActive': ?isActive,
      },
    );
    return SubscriptionPlan.fromJson(_map(response['data']));
  }

  @override
  Future<void> toggleFeature(
    String planId,
    String featureKey,
    bool enabled,
  ) async {
    await _client.put(
      '/admin/subscription-plans/$planId/features/$featureKey',
      auth: true,
      body: {'enabled': enabled},
    );
  }

  @override
  Future<List<SubscriptionPayment>> adminPayments() async {
    final response = await _client.get(
      '/admin/subscription-payments',
      auth: true,
    );
    return _list<SubscriptionPayment>(
      response['data'],
      SubscriptionPayment.fromJson,
    );
  }

  @override
  Future<void> verifyPayment(String paymentId) async {
    await _client.post(
      '/admin/subscription-payments/$paymentId/verify',
      auth: true,
    );
  }

  @override
  Future<ProfessionalSubscription> adminUpdateSubscription(
    String userId, {
    String? planId,
    String? status,
    int? extendDays,
  }) async {
    final response = await _client.patch(
      '/admin/subscriptions/$userId',
      auth: true,
      body: {'planId': ?planId, 'status': ?status, 'extendDays': ?extendDays},
    );
    return ProfessionalSubscription.fromJson(_map(response['data']));
  }

  @override
  Future<ProfessionalSubscription> adminRenew(
    String userId, {
    String? planId,
    int days = 30,
  }) async {
    final response = await _client.post(
      '/admin/subscriptions/$userId/renew',
      auth: true,
      body: {'planId': ?planId, 'days': days},
    );
    return ProfessionalSubscription.fromJson(_map(response['data']));
  }

  static Map<String, dynamic> _map(Object? value) =>
      value is Map ? value.cast<String, dynamic>() : const {};

  static List<T> _list<T>(
    Object? value,
    T Function(Map<String, dynamic>) parse,
  ) => [
    if (value is List)
      for (final item in value)
        if (item is Map) parse(item.cast<String, dynamic>()),
  ];
}
