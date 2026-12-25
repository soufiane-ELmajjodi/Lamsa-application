import 'api_client.dart';

/// PRO/BUSINESS owner tools: promotions, analytics, employees, departments
/// and extra branches. Kept separate from [OwnerService] so the existing
/// professional dashboard keeps working unchanged on BASIC plans.
abstract class OwnerToolsService {
  Future<List<OwnerPromotion>> promotions(String salonId);
  Future<OwnerPromotion> createPromotion(
    String salonId, {
    required String title,
    String? description,
    required String kind,
    required String discountType,
    required double value,
    required DateTime startsAt,
    required DateTime endsAt,
    String? serviceId,
    bool isActive = true,
  });
  Future<OwnerPromotion> updatePromotion(
    String promotionId, {
    String? title,
    String? description,
    String? kind,
    String? discountType,
    double? value,
    DateTime? startsAt,
    DateTime? endsAt,
    String? serviceId,
    bool? isActive,
  });
  Future<void> deletePromotion(String promotionId);

  Future<List<DepartmentInfo>> departments(String salonId);
  Future<DepartmentInfo> createDepartment(
    String salonId, {
    required String name,
    String? description,
    bool isActive = true,
  });
  Future<DepartmentInfo> updateDepartment(
    String departmentId, {
    String? name,
    String? description,
    bool? isActive,
  });
  Future<void> deleteDepartment(String departmentId);

  Future<List<EmployeeInfo>> employees(String salonId);
  Future<EmployeeInfo> createEmployee(
    String salonId, {
    required String displayName,
    required String email,
    required String password,
    String? phone,
    String? title,
    List<String> serviceIds = const [],
  });
  Future<EmployeeInfo> updateEmployee(
    String professionalId, {
    required bool isActive,
    String? displayName,
    String? title,
  });
  Future<List<ScheduleDay>> replaceSchedule(
    String professionalId,
    List<ScheduleDay> hours,
  );
  Future<void> assignBooking(String bookingId, String professionalId);

  Future<OwnerStats> stats(String salonId, {DateTime? from, DateTime? to});
  Future<List<MonthlyReport>> monthlyReports(String salonId);
  Future<BusinessReport> businessReports(
    String salonId, {
    DateTime? from,
    DateTime? to,
  });
  Future<List<CityOption>> cities();
  Future<void> createBranch({
    required String name,
    required String address,
    required String cityId,
    String? phone,
  });
}

class OwnerPromotion {
  const OwnerPromotion({
    required this.id,
    required this.title,
    required this.kind,
    required this.discountType,
    required this.value,
    required this.startsAt,
    required this.endsAt,
    required this.isActive,
    required this.status,
    this.description,
    this.serviceId,
    this.serviceName,
  });

  factory OwnerPromotion.fromJson(Map<String, dynamic> json) {
    final service = json['service'];
    return OwnerPromotion(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String?,
      kind: json['kind'] as String? ?? 'PROMOTION',
      discountType: json['discountType'] as String? ?? 'PERCENT',
      value: (json['value'] as num?)?.toDouble() ?? 0,
      // API sends UTC instants: convert to local so the date shown/edited
      // matches the local day the owner picked.
      startsAt: DateTime.tryParse(json['startsAt'] as String? ?? '')?.toLocal(),
      endsAt: DateTime.tryParse(json['endsAt'] as String? ?? '')?.toLocal(),
      isActive: json['isActive'] as bool? ?? true,
      status: json['status'] as String? ?? 'INACTIVE',
      serviceId: json['serviceId'] as String?,
      serviceName: service is Map ? service['name'] as String? : null,
    );
  }

  final String id;
  final String title;
  final String? description;
  final String kind;
  final String discountType;
  final double value;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final bool isActive;
  final String status;
  final String? serviceId;
  final String? serviceName;
}

class DepartmentInfo {
  const DepartmentInfo({
    required this.id,
    required this.name,
    required this.serviceCount,
    required this.isActive,
    this.description,
  });

  factory DepartmentInfo.fromJson(Map<String, dynamic> json) => DepartmentInfo(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    description: json['description'] as String?,
    isActive: json['isActive'] as bool? ?? true,
    serviceCount: (json['serviceCount'] as num?)?.toInt() ?? 0,
  );

  final String id;
  final String name;
  final String? description;
  final bool isActive;
  final int serviceCount;
}

class EmployeeServiceInfo {
  const EmployeeServiceInfo({required this.id, required this.name});

  factory EmployeeServiceInfo.fromJson(Map<String, dynamic> json) =>
      EmployeeServiceInfo(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
      );

  final String id;
  final String name;
}

class ScheduleDay {
  const ScheduleDay({
    required this.dayOfWeek,
    required this.isClosed,
    required this.opensAtMinutes,
    required this.closesAtMinutes,
  });

  factory ScheduleDay.fromJson(Map<String, dynamic> json) => ScheduleDay(
    dayOfWeek: (json['dayOfWeek'] as num?)?.toInt() ?? 0,
    isClosed: json['isClosed'] as bool? ?? false,
    opensAtMinutes: (json['opensAtMinutes'] as num?)?.toInt() ?? 540,
    closesAtMinutes: (json['closesAtMinutes'] as num?)?.toInt() ?? 1200,
  );

  final int dayOfWeek;
  final bool isClosed;
  final int opensAtMinutes;
  final int closesAtMinutes;

  Map<String, dynamic> toJson() => {
    'dayOfWeek': dayOfWeek,
    'isClosed': isClosed,
    'opensAtMinutes': opensAtMinutes,
    'closesAtMinutes': closesAtMinutes,
  };

  ScheduleDay copyWith({
    bool? isClosed,
    int? opensAtMinutes,
    int? closesAtMinutes,
  }) => ScheduleDay(
    dayOfWeek: dayOfWeek,
    isClosed: isClosed ?? this.isClosed,
    opensAtMinutes: opensAtMinutes ?? this.opensAtMinutes,
    closesAtMinutes: closesAtMinutes ?? this.closesAtMinutes,
  );
}

class EmployeeInfo {
  const EmployeeInfo({
    required this.id,
    required this.displayName,
    required this.isActive,
    required this.hasLogin,
    required this.services,
    required this.schedule,
    this.userId,
    this.email,
    this.phone,
    this.title,
    this.accountActive,
    this.isOwner = false,
  });

  factory EmployeeInfo.fromJson(Map<String, dynamic> json) => EmployeeInfo(
    id: json['id'] as String? ?? '',
    userId: json['userId'] as String?,
    displayName: json['displayName'] as String? ?? '',
    title: json['title'] as String?,
    email: json['email'] as String?,
    phone: json['phone'] as String?,
    isActive: json['isActive'] as bool? ?? true,
    hasLogin: json['hasLogin'] as bool? ?? false,
    accountActive: json['accountActive'] as bool?,
    isOwner: json['isOwner'] as bool? ?? false,
    services: [
      if (json['services'] is List)
        for (final item in json['services'] as List)
          if (item is Map)
            EmployeeServiceInfo.fromJson(item.cast<String, dynamic>()),
    ],
    schedule: [
      if (json['schedule'] is List)
        for (final item in json['schedule'] as List)
          if (item is Map) ScheduleDay.fromJson(item.cast<String, dynamic>()),
    ],
  );

  final String id;
  final String? userId;
  final String displayName;
  final String? title;
  final String? email;
  final String? phone;
  final bool isActive;
  final bool hasLogin;
  final bool? accountActive;
  final bool isOwner;
  final List<EmployeeServiceInfo> services;
  final List<ScheduleDay> schedule;

  bool get loginEnabled => hasLogin && (accountActive ?? true);
}

class StatsSummary {
  const StatsSummary({
    required this.totalBookings,
    required this.completedBookings,
    required this.cancelledBookings,
    required this.revenue,
    required this.averageTicket,
    required this.newClients,
    required this.returningClients,
    required this.uniqueClients,
    required this.rating,
    required this.reviewCount,
  });

  factory StatsSummary.fromJson(Map<String, dynamic> json) => StatsSummary(
    totalBookings: (json['totalBookings'] as num?)?.toInt() ?? 0,
    completedBookings: (json['completedBookings'] as num?)?.toInt() ?? 0,
    cancelledBookings: (json['cancelledBookings'] as num?)?.toInt() ?? 0,
    revenue: (json['revenue'] as num?)?.toDouble() ?? 0,
    averageTicket: (json['averageTicket'] as num?)?.toDouble() ?? 0,
    newClients: (json['newClients'] as num?)?.toInt() ?? 0,
    returningClients: (json['returningClients'] as num?)?.toInt() ?? 0,
    uniqueClients: (json['uniqueClients'] as num?)?.toInt() ?? 0,
    rating: (json['rating'] as num?)?.toDouble() ?? 0,
    reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
  );

  final int totalBookings;
  final int completedBookings;
  final int cancelledBookings;
  final double revenue;
  final double averageTicket;
  final int newClients;
  final int returningClients;
  final int uniqueClients;
  final double rating;
  final int reviewCount;
}

class TopServiceStat {
  const TopServiceStat({
    required this.id,
    required this.name,
    required this.bookings,
    required this.revenue,
  });

  factory TopServiceStat.fromJson(Map<String, dynamic> json) => TopServiceStat(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    bookings: (json['bookings'] as num?)?.toInt() ?? 0,
    revenue: (json['revenue'] as num?)?.toDouble() ?? 0,
  );

  final String id;
  final String name;
  final int bookings;
  final double revenue;
}

class EmployeeStat {
  const EmployeeStat({
    required this.id,
    required this.name,
    required this.bookings,
    required this.revenue,
    required this.rating,
    required this.reviewCount,
  });

  factory EmployeeStat.fromJson(Map<String, dynamic> json) => EmployeeStat(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    bookings: (json['bookings'] as num?)?.toInt() ?? 0,
    revenue: (json['revenue'] as num?)?.toDouble() ?? 0,
    rating: (json['rating'] as num?)?.toDouble() ?? 0,
    reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
  );

  final String id;
  final String name;
  final int bookings;
  final double revenue;
  final double rating;
  final int reviewCount;
}

class DailyStat {
  const DailyStat({
    required this.date,
    required this.bookings,
    required this.revenue,
  });

  factory DailyStat.fromJson(Map<String, dynamic> json) => DailyStat(
    date: DateTime.tryParse(json['date'] as String? ?? ''),
    bookings: (json['bookings'] as num?)?.toInt() ?? 0,
    revenue: (json['revenue'] as num?)?.toDouble() ?? 0,
  );

  final DateTime? date;
  final int bookings;
  final double revenue;
}

class OwnerStats {
  const OwnerStats({
    required this.salonId,
    required this.salonName,
    required this.premium,
    required this.summary,
    required this.topServices,
    required this.employees,
    required this.daily,
  });

  factory OwnerStats.fromJson(Map<String, dynamic> json) {
    final salon = (json['salon'] as Map?)?.cast<String, dynamic>();
    return OwnerStats(
      salonId: salon?['id'] as String? ?? '',
      salonName: salon?['name'] as String? ?? '',
      premium: json['premium'] as bool? ?? false,
      summary: StatsSummary.fromJson(
        (json['summary'] as Map?)?.cast<String, dynamic>() ?? const {},
      ),
      topServices: [
        if (json['topServices'] is List)
          for (final item in json['topServices'] as List)
            if (item is Map)
              TopServiceStat.fromJson(item.cast<String, dynamic>()),
      ],
      employees: [
        if (json['employees'] is List)
          for (final item in json['employees'] as List)
            if (item is Map)
              EmployeeStat.fromJson(item.cast<String, dynamic>()),
      ],
      daily: [
        if (json['daily'] is List)
          for (final item in json['daily'] as List)
            if (item is Map) DailyStat.fromJson(item.cast<String, dynamic>()),
      ],
    );
  }

  final String salonId;
  final String salonName;
  final bool premium;
  final StatsSummary summary;
  final List<TopServiceStat> topServices;
  final List<EmployeeStat> employees;
  final List<DailyStat> daily;
}

class MonthlyReport {
  const MonthlyReport({
    required this.month,
    required this.label,
    required this.summary,
  });

  factory MonthlyReport.fromJson(Map<String, dynamic> json) => MonthlyReport(
    month: json['month'] as String? ?? '',
    label: json['label'] as String? ?? '',
    summary: StatsSummary.fromJson(json),
  );

  final String month;
  final String label;
  final StatsSummary summary;
}

class BranchReport {
  const BranchReport({
    required this.salonId,
    required this.salonName,
    required this.summary,
    required this.topServices,
    required this.employees,
  });

  factory BranchReport.fromJson(Map<String, dynamic> json) {
    final salon = (json['salon'] as Map?)?.cast<String, dynamic>();
    return BranchReport(
      salonId: salon?['id'] as String? ?? '',
      salonName: salon?['name'] as String? ?? '',
      summary: StatsSummary.fromJson(
        (json['summary'] as Map?)?.cast<String, dynamic>() ?? const {},
      ),
      topServices: [
        if (json['topServices'] is List)
          for (final item in json['topServices'] as List)
            if (item is Map)
              TopServiceStat.fromJson(item.cast<String, dynamic>()),
      ],
      employees: [
        if (json['employees'] is List)
          for (final item in json['employees'] as List)
            if (item is Map)
              EmployeeStat.fromJson(item.cast<String, dynamic>()),
      ],
    );
  }

  final String salonId;
  final String salonName;
  final StatsSummary summary;
  final List<TopServiceStat> topServices;
  final List<EmployeeStat> employees;
}

class BusinessReport {
  const BusinessReport({
    required this.totalRevenue,
    required this.totalBookings,
    required this.totalCompleted,
    required this.totalNewClients,
    required this.totalEmployees,
    required this.branches,
  });

  factory BusinessReport.fromJson(Map<String, dynamic> json) {
    final totals =
        (json['totals'] as Map?)?.cast<String, dynamic>() ?? const {};
    return BusinessReport(
      totalRevenue: (totals['revenue'] as num?)?.toDouble() ?? 0,
      totalBookings: (totals['bookings'] as num?)?.toInt() ?? 0,
      totalCompleted: (totals['completed'] as num?)?.toInt() ?? 0,
      totalNewClients: (totals['newClients'] as num?)?.toInt() ?? 0,
      totalEmployees: (totals['employees'] as num?)?.toInt() ?? 0,
      branches: [
        if (json['branches'] is List)
          for (final item in json['branches'] as List)
            if (item is Map)
              BranchReport.fromJson(item.cast<String, dynamic>()),
      ],
    );
  }

  final double totalRevenue;
  final int totalBookings;
  final int totalCompleted;
  final int totalNewClients;
  final int totalEmployees;
  final List<BranchReport> branches;
}

class CityOption {
  const CityOption({required this.id, required this.name});

  factory CityOption.fromJson(Map<String, dynamic> json) => CityOption(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
  );

  final String id;
  final String name;
}

class ApiOwnerToolsService implements OwnerToolsService {
  ApiOwnerToolsService({ApiClient? client}) : _client = client ?? apiClient;

  final ApiClient _client;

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

  static String _date(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  static String _moment(DateTime value) => value.toUtc().toIso8601String();

  @override
  Future<List<OwnerPromotion>> promotions(String salonId) async {
    final response = await _client.get(
      '/owner/salons/$salonId/promotions',
      auth: true,
    );
    return _list(response['data'], OwnerPromotion.fromJson);
  }

  @override
  Future<OwnerPromotion> createPromotion(
    String salonId, {
    required String title,
    String? description,
    required String kind,
    required String discountType,
    required double value,
    required DateTime startsAt,
    required DateTime endsAt,
    String? serviceId,
    bool isActive = true,
  }) async {
    final response = await _client.post(
      '/owner/salons/$salonId/promotions',
      auth: true,
      body: {
        'title': title,
        'description': ?description,
        'kind': kind,
        'discountType': discountType,
        'value': value,
        'startsAt': _moment(startsAt),
        'endsAt': _moment(endsAt),
        'serviceId': ?serviceId,
        'isActive': isActive,
      },
    );
    return OwnerPromotion.fromJson(_map(response['data']));
  }

  @override
  Future<OwnerPromotion> updatePromotion(
    String promotionId, {
    String? title,
    String? description,
    String? kind,
    String? discountType,
    double? value,
    DateTime? startsAt,
    DateTime? endsAt,
    String? serviceId,
    bool? isActive,
  }) async {
    final response = await _client.patch(
      '/owner/promotions/$promotionId',
      auth: true,
      body: {
        'title': ?title,
        'description': ?description,
        'kind': ?kind,
        'discountType': ?discountType,
        'value': ?value,
        'startsAt': ?(startsAt == null ? null : _moment(startsAt)),
        'endsAt': ?(endsAt == null ? null : _moment(endsAt)),
        'serviceId': serviceId,
        'isActive': ?isActive,
      },
    );
    return OwnerPromotion.fromJson(_map(response['data']));
  }

  @override
  Future<void> deletePromotion(String promotionId) async {
    await _client.delete('/owner/promotions/$promotionId', auth: true);
  }

  @override
  Future<List<DepartmentInfo>> departments(String salonId) async {
    final response = await _client.get(
      '/owner/salons/$salonId/departments',
      auth: true,
    );
    return _list(response['data'], DepartmentInfo.fromJson);
  }

  @override
  Future<DepartmentInfo> createDepartment(
    String salonId, {
    required String name,
    String? description,
    bool isActive = true,
  }) async {
    final response = await _client.post(
      '/owner/salons/$salonId/departments',
      auth: true,
      body: {'name': name, 'description': ?description, 'isActive': isActive},
    );
    return DepartmentInfo.fromJson(_map(response['data']));
  }

  @override
  Future<DepartmentInfo> updateDepartment(
    String departmentId, {
    String? name,
    String? description,
    bool? isActive,
  }) async {
    final response = await _client.patch(
      '/owner/departments/$departmentId',
      auth: true,
      body: {'name': ?name, 'description': ?description, 'isActive': ?isActive},
    );
    return DepartmentInfo.fromJson(_map(response['data']));
  }

  @override
  Future<void> deleteDepartment(String departmentId) async {
    await _client.delete('/owner/departments/$departmentId', auth: true);
  }

  @override
  Future<List<EmployeeInfo>> employees(String salonId) async {
    final response = await _client.get(
      '/owner/salons/$salonId/employees',
      auth: true,
    );
    return _list(response['data'], EmployeeInfo.fromJson);
  }

  @override
  Future<EmployeeInfo> createEmployee(
    String salonId, {
    required String displayName,
    required String email,
    required String password,
    String? phone,
    String? title,
    List<String> serviceIds = const [],
  }) async {
    final response = await _client.post(
      '/owner/salons/$salonId/employees',
      auth: true,
      body: {
        'displayName': displayName,
        'email': email,
        'password': password,
        'phone': ?phone,
        'title': ?title,
        'serviceIds': serviceIds,
      },
    );
    return EmployeeInfo.fromJson(_map(response['data']));
  }

  @override
  Future<EmployeeInfo> updateEmployee(
    String professionalId, {
    required bool isActive,
    String? displayName,
    String? title,
  }) async {
    final response = await _client.patch(
      '/owner/employees/$professionalId',
      auth: true,
      body: {
        'isActive': isActive,
        'displayName': ?displayName,
        'title': ?title,
      },
    );
    return EmployeeInfo.fromJson(_map(response['data']));
  }

  @override
  Future<List<ScheduleDay>> replaceSchedule(
    String professionalId,
    List<ScheduleDay> hours,
  ) async {
    final response = await _client.put(
      '/owner/employees/$professionalId/schedule',
      auth: true,
      body: {
        'hours': [for (final item in hours) item.toJson()],
      },
    );
    return _list(response['data'], ScheduleDay.fromJson);
  }

  @override
  Future<void> assignBooking(String bookingId, String professionalId) async {
    await _client.patch(
      '/owner/bookings/$bookingId/professional',
      auth: true,
      body: {'professionalId': professionalId},
    );
  }

  @override
  Future<OwnerStats> stats(
    String salonId, {
    DateTime? from,
    DateTime? to,
  }) async {
    final response = await _client.get(
      '/owner/salons/$salonId/stats',
      auth: true,
      query: {
        if (from != null) 'from': _date(from),
        if (to != null) 'to': _date(to),
      },
    );
    return OwnerStats.fromJson(_map(response['data']));
  }

  @override
  Future<List<MonthlyReport>> monthlyReports(String salonId) async {
    final response = await _client.get(
      '/owner/salons/$salonId/reports/monthly',
      auth: true,
    );
    final data = _map(response['data']);
    return _list(data['months'], MonthlyReport.fromJson);
  }

  @override
  Future<BusinessReport> businessReports(
    String salonId, {
    DateTime? from,
    DateTime? to,
  }) async {
    final response = await _client.get(
      '/owner/salons/$salonId/reports/business',
      auth: true,
      query: {
        if (from != null) 'from': _date(from),
        if (to != null) 'to': _date(to),
      },
    );
    return BusinessReport.fromJson(_map(response['data']));
  }

  @override
  Future<List<CityOption>> cities() async {
    final response = await _client.get('/cities');
    return _list(response['data'], CityOption.fromJson);
  }

  @override
  Future<void> createBranch({
    required String name,
    required String address,
    required String cityId,
    String? phone,
  }) async {
    await _client.post(
      '/salons',
      auth: true,
      body: {
        'name': name,
        'address': address,
        'cityId': cityId,
        'phone': ?phone,
      },
    );
  }
}
