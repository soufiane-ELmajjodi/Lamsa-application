import 'api_client.dart';
import 'owner_tools_service.dart' show ScheduleDay;

/// The logged-in employee's own space: profile, assigned bookings and schedule.
abstract class ProfessionalSelfService {
  Future<SelfProfile> profile();
  Future<List<EmployeeBooking>> bookings({String? status});
  Future<List<ScheduleDay>> schedule();
}

class SelfProfile {
  const SelfProfile({
    required this.id,
    required this.displayName,
    required this.salonName,
    required this.services,
    this.title,
    this.bio,
  });

  factory SelfProfile.fromJson(Map<String, dynamic> json) {
    final professional =
        (json['professional'] as Map?)?.cast<String, dynamic>() ?? const {};
    final salon = (json['salon'] as Map?)?.cast<String, dynamic>() ?? const {};
    return SelfProfile(
      id: professional['id'] as String? ?? '',
      displayName: professional['displayName'] as String? ?? '',
      title: professional['title'] as String?,
      bio: professional['bio'] as String?,
      salonName: salon['name'] as String? ?? '',
      services: [
        if (json['services'] is List)
          for (final item in json['services'] as List)
            if (item is Map) item['name'] as String? ?? '',
      ].where((name) => name.isNotEmpty).toList(),
    );
  }

  final String id;
  final String displayName;
  final String? title;
  final String? bio;
  final String salonName;
  final List<String> services;
}

class EmployeeBooking {
  const EmployeeBooking({
    required this.id,
    required this.startAt,
    required this.status,
    required this.totalPrice,
    required this.serviceName,
    required this.salonName,
    this.clientName,
    this.clientPhone,
  });

  factory EmployeeBooking.fromJson(Map<String, dynamic> json) {
    final service = (json['service'] as Map?)?.cast<String, dynamic>();
    final salon = (json['salon'] as Map?)?.cast<String, dynamic>();
    final client = (json['client'] as Map?)?.cast<String, dynamic>();
    return EmployeeBooking(
      id: json['id'] as String? ?? '',
      startAt: DateTime.tryParse(json['startAt'] as String? ?? '')?.toLocal(),
      status: json['status'] as String? ?? 'PENDING',
      totalPrice: (json['totalPrice'] as num?)?.toDouble() ?? 0,
      serviceName: service?['name'] as String? ?? '',
      salonName: salon?['name'] as String? ?? '',
      clientName: client?['fullName'] as String?,
      clientPhone: client?['phone'] as String?,
    );
  }

  final String id;
  final DateTime? startAt;
  final String status;
  final double totalPrice;
  final String serviceName;
  final String salonName;
  final String? clientName;
  final String? clientPhone;

  String get statusLabel => switch (status) {
    'PENDING' => 'En attente',
    'CONFIRMED' => 'Confirmée',
    'COMPLETED' => 'Terminée',
    'CANCELLED' => 'Annulée',
    'REJECTED' => 'Refusée',
    'NO_SHOW' => 'Absent',
    _ => status,
  };
}

class ApiProfessionalSelfService implements ProfessionalSelfService {
  ApiProfessionalSelfService({ApiClient? client})
    : _client = client ?? apiClient;

  final ApiClient _client;

  static Map<String, dynamic> _map(Object? value) =>
      value is Map ? value.cast<String, dynamic>() : const {};

  @override
  Future<SelfProfile> profile() async {
    final response = await _client.get('/professional/me', auth: true);
    return SelfProfile.fromJson(_map(response['data']));
  }

  @override
  Future<List<EmployeeBooking>> bookings({String? status}) async {
    final response = await _client.get(
      '/professional/bookings',
      auth: true,
      // MyBookingsQuery caps limit at 50 (was 100 → 400 VALIDATION_ERROR).
      query: {'status': ?status, 'limit': '50'},
    );
    final data = response['data'];
    return [
      if (data is List)
        for (final item in data)
          if (item is Map)
            EmployeeBooking.fromJson(item.cast<String, dynamic>()),
    ];
  }

  @override
  Future<List<ScheduleDay>> schedule() async {
    final response = await _client.get('/professional/schedule', auth: true);
    final data = _map(response['data']);
    final hours = data['hours'];
    return [
      if (hours is List)
        for (final item in hours)
          if (item is Map) ScheduleDay.fromJson(item.cast<String, dynamic>()),
    ];
  }
}
