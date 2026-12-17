import 'package:flutter_application_1/services/owner_tools_service.dart';
import 'package:flutter_application_1/services/professional_self_service.dart';

class FakeOwnerToolsService implements OwnerToolsService {
  FakeOwnerToolsService({
    List<OwnerPromotion>? promotions,
    List<DepartmentInfo>? departments,
    List<EmployeeInfo>? employees,
    OwnerStats? stats,
    List<MonthlyReport>? monthly,
    BusinessReport? business,
    List<CityOption>? cities,
  }) : promotionsValue = promotions ?? const [],
       departmentsValue = departments ?? const [],
       employeesValue = employees ?? const [],
       statsValue = stats ?? _defaultStats,
       monthlyValue = monthly ?? const [],
       businessValue = business ?? _defaultBusiness,
       citiesValue = cities ?? const [];

  List<OwnerPromotion> promotionsValue;
  List<DepartmentInfo> departmentsValue;
  List<EmployeeInfo> employeesValue;
  OwnerStats statsValue;
  List<MonthlyReport> monthlyValue;
  BusinessReport businessValue;
  List<CityOption> citiesValue;

  String? createdPromotionTitle;
  String? assignedBookingId;
  String? assignedProfessionalId;
  String? createdEmployeeEmail;
  String? createdBranchName;
  bool branchCreated = false;

  static final OwnerStats _defaultStats = OwnerStats(
    salonId: 'salon-1',
    salonName: 'Salon test',
    premium: true,
    summary: const StatsSummary(
      totalBookings: 12,
      completedBookings: 9,
      cancelledBookings: 1,
      revenue: 1080,
      averageTicket: 120,
      newClients: 4,
      returningClients: 5,
      uniqueClients: 9,
      rating: 4.6,
      reviewCount: 7,
    ),
    topServices: const [
      TopServiceStat(id: 's1', name: 'Coupe femme', bookings: 6, revenue: 720),
    ],
    employees: const [
      EmployeeStat(
        id: 'e1',
        name: 'Karim',
        bookings: 5,
        revenue: 600,
        rating: 4.8,
        reviewCount: 4,
      ),
    ],
    daily: [
      DailyStat(date: DateTime(2026, 12, 1), bookings: 3, revenue: 360),
      DailyStat(date: DateTime(2026, 12, 2), bookings: 5, revenue: 600),
    ],
  );

  static const BusinessReport _defaultBusiness = BusinessReport(
    totalRevenue: 1080,
    totalBookings: 12,
    totalCompleted: 9,
    totalNewClients: 4,
    totalEmployees: 1,
    branches: [
      BranchReport(
        salonId: 'salon-1',
        salonName: 'Salon test',
        summary: StatsSummary(
          totalBookings: 12,
          completedBookings: 9,
          cancelledBookings: 1,
          revenue: 1080,
          averageTicket: 120,
          newClients: 4,
          returningClients: 5,
          uniqueClients: 9,
          rating: 4.6,
          reviewCount: 7,
        ),
        topServices: [
          TopServiceStat(
            id: 's1',
            name: 'Coupe femme',
            bookings: 6,
            revenue: 720,
          ),
        ],
        employees: [
          EmployeeStat(
            id: 'e1',
            name: 'Karim',
            bookings: 5,
            revenue: 600,
            rating: 4.8,
            reviewCount: 4,
          ),
        ],
      ),
    ],
  );

  @override
  Future<List<OwnerPromotion>> promotions(String salonId) async =>
      promotionsValue;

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
    createdPromotionTitle = title;
    final promotion = OwnerPromotion(
      id: 'promo-new',
      title: title,
      description: description,
      kind: kind,
      discountType: discountType,
      value: value,
      startsAt: startsAt,
      endsAt: endsAt,
      isActive: isActive,
      status: 'ACTIVE',
      serviceId: serviceId,
    );
    promotionsValue = [promotion, ...promotionsValue];
    return promotion;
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
    return promotionsValue.firstWhere((item) => item.id == promotionId);
  }

  @override
  Future<void> deletePromotion(String promotionId) async {
    promotionsValue = [
      for (final item in promotionsValue)
        if (item.id != promotionId) item,
    ];
  }

  @override
  Future<List<DepartmentInfo>> departments(String salonId) async =>
      departmentsValue;

  @override
  Future<DepartmentInfo> createDepartment(
    String salonId, {
    required String name,
    String? description,
    bool isActive = true,
  }) async {
    final department = DepartmentInfo(
      id: 'dept-new',
      name: name,
      description: description,
      isActive: isActive,
      serviceCount: 0,
    );
    departmentsValue = [...departmentsValue, department];
    return department;
  }

  @override
  Future<DepartmentInfo> updateDepartment(
    String departmentId, {
    String? name,
    String? description,
    bool? isActive,
  }) async => departmentsValue.firstWhere((item) => item.id == departmentId);

  @override
  Future<void> deleteDepartment(String departmentId) async {
    departmentsValue = [
      for (final item in departmentsValue)
        if (item.id != departmentId) item,
    ];
  }

  @override
  Future<List<EmployeeInfo>> employees(String salonId) async => employeesValue;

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
    createdEmployeeEmail = email;
    final employee = EmployeeInfo(
      id: 'employee-new',
      userId: 'user-new',
      displayName: displayName,
      email: email,
      phone: phone,
      title: title,
      isActive: true,
      hasLogin: true,
      accountActive: true,
      services: [
        for (final serviceId in serviceIds)
          EmployeeServiceInfo(id: serviceId, name: 'Prestation'),
      ],
      schedule: const [],
    );
    employeesValue = [...employeesValue, employee];
    return employee;
  }

  @override
  Future<EmployeeInfo> updateEmployee(
    String professionalId, {
    required bool isActive,
    String? displayName,
    String? title,
  }) async => employeesValue.firstWhere(
    (item) => item.id == professionalId,
    orElse: () => employeesValue.first,
  );

  @override
  Future<List<ScheduleDay>> replaceSchedule(
    String professionalId,
    List<ScheduleDay> hours,
  ) async => hours;

  @override
  Future<void> assignBooking(String bookingId, String professionalId) async {
    assignedBookingId = bookingId;
    assignedProfessionalId = professionalId;
  }

  @override
  Future<OwnerStats> stats(
    String salonId, {
    DateTime? from,
    DateTime? to,
  }) async => statsValue;

  @override
  Future<List<MonthlyReport>> monthlyReports(String salonId) async =>
      monthlyValue;

  @override
  Future<BusinessReport> businessReports(
    String salonId, {
    DateTime? from,
    DateTime? to,
  }) async => businessValue;

  @override
  Future<List<CityOption>> cities() async => citiesValue;

  @override
  Future<void> createBranch({
    required String name,
    required String address,
    required String cityId,
    String? phone,
  }) async {
    createdBranchName = name;
    branchCreated = true;
  }
}

class FakeProfessionalSelfService implements ProfessionalSelfService {
  FakeProfessionalSelfService({
    SelfProfile? profile,
    List<EmployeeBooking>? bookings,
    List<ScheduleDay>? schedule,
  }) : profileValue =
           profile ??
           const SelfProfile(
             id: 'employee-1',
             displayName: 'Karim Employé',
             title: 'Barbier',
             salonName: 'Salon test',
             services: ['Coupe homme'],
           ),
       bookingsValue = bookings ?? const [],
       scheduleValue =
           schedule ??
           [
             for (var day = 0; day < 7; day++)
               ScheduleDay(
                 dayOfWeek: day,
                 isClosed: day == 0,
                 opensAtMinutes: 600,
                 closesAtMinutes: 1080,
               ),
           ];

  SelfProfile profileValue;
  List<EmployeeBooking> bookingsValue;
  List<ScheduleDay> scheduleValue;

  @override
  Future<SelfProfile> profile() async => profileValue;

  @override
  Future<List<EmployeeBooking>> bookings({String? status}) async =>
      bookingsValue;

  @override
  Future<List<ScheduleDay>> schedule() async => scheduleValue;
}
