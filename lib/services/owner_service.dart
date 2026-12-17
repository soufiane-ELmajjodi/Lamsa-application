import 'api_client.dart';

/// A photo stored by the API (URL under /uploads) and linked to a salon.
class SalonPhoto {
  const SalonPhoto({
    required this.id,
    required this.url,
    required this.position,
  });

  final String id;
  final String url;
  final int position;

  factory SalonPhoto.fromJson(Map<String, dynamic> json) => SalonPhoto(
    id: json['id'] as String,
    url: json['url'] as String? ?? '',
    position: (json['position'] as num?)?.toInt() ?? 0,
  );
}

/// A service (prestation) created by the salon owner.
class OwnerServiceItem {
  const OwnerServiceItem({
    required this.id,
    required this.name,
    required this.price,
    required this.durationMinutes,
    required this.isActive,
    this.description,
    this.departmentId,
    this.departmentName,
  });

  final String id;
  final String name;
  final String? description;
  final double price;
  final int durationMinutes;
  final bool isActive;
  final String? departmentId;
  final String? departmentName;

  factory OwnerServiceItem.fromJson(Map<String, dynamic> json) =>
      OwnerServiceItem(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        description: json['description'] as String?,
        price: (json['price'] as num?)?.toDouble() ?? 0,
        durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 30,
        isActive: json['isActive'] as bool? ?? true,
        departmentId: json['departmentId'] as String?,
        departmentName: json['departmentName'] as String?,
      );
}

/// Weekly opening hours of a salon (minutes from midnight).
class OwnerHours {
  const OwnerHours({
    required this.dayOfWeek,
    required this.isClosed,
    required this.opensAtMinutes,
    required this.closesAtMinutes,
  });

  final int dayOfWeek;
  final bool isClosed;
  final int opensAtMinutes;
  final int closesAtMinutes;

  factory OwnerHours.fromJson(Map<String, dynamic> json) => OwnerHours(
    dayOfWeek: (json['dayOfWeek'] as num?)?.toInt() ?? 0,
    isClosed: json['isClosed'] as bool? ?? false,
    opensAtMinutes: (json['opensAtMinutes'] as num?)?.toInt() ?? 540,
    closesAtMinutes: (json['closesAtMinutes'] as num?)?.toInt() ?? 1140,
  );

  Map<String, Object?> toJson() => {
    'dayOfWeek': dayOfWeek,
    'isClosed': isClosed,
    'opensAtMinutes': opensAtMinutes,
    'closesAtMinutes': closesAtMinutes,
  };

  OwnerHours copyWith({
    bool? isClosed,
    int? opensAtMinutes,
    int? closesAtMinutes,
  }) => OwnerHours(
    dayOfWeek: dayOfWeek,
    isClosed: isClosed ?? this.isClosed,
    opensAtMinutes: opensAtMinutes ?? this.opensAtMinutes,
    closesAtMinutes: closesAtMinutes ?? this.closesAtMinutes,
  );
}

/// Staff member as seen by the salon owner (includes inactive members).
class OwnerStaff {
  const OwnerStaff({
    required this.id,
    required this.name,
    required this.role,
    required this.isActive,
  });

  final String id;
  final String name;
  final String role;
  final bool isActive;

  factory OwnerStaff.fromJson(Map<String, dynamic> json) => OwnerStaff(
    id: json['id'] as String,
    name: json['displayName'] as String? ?? '',
    role: json['title'] as String? ?? 'Professionnel',
    isActive: json['isActive'] as bool? ?? true,
  );

  OwnerStaff copyWith({bool? isActive}) => OwnerStaff(
    id: id,
    name: name,
    role: role,
    isActive: isActive ?? this.isActive,
  );
}

class OwnerSalon {
  const OwnerSalon({
    required this.id,
    required this.name,
    required this.slug,
    required this.status,
    required this.address,
    required this.district,
    required this.city,
    required this.timezone,
    required this.staff,
    this.phone,
    this.coverImage,
    this.latitude,
    this.longitude,
    this.ratingAvg = 0,
    this.ratingCount = 0,
    this.images = const [],
    this.businessCategories = const [],
    this.specialties = const [],
  });

  final String id;
  final String name;
  final String slug;
  final String status;
  final String address;
  final String district;
  final String city;
  final String timezone;
  final List<OwnerStaff> staff;
  final String? phone;
  final String? coverImage;
  final double? latitude;
  final double? longitude;
  final double ratingAvg;
  final int ratingCount;
  final List<SalonPhoto> images;
  final List<String> businessCategories;
  final List<String> specialties;

  bool get isApproved => status == 'APPROVED';

  factory OwnerSalon.fromJson(Map<String, dynamic> json) {
    final city = json['city'];
    final staff = json['staff'];
    return OwnerSalon(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      slug: json['slug'] as String? ?? '',
      status: json['status'] as String? ?? 'PENDING',
      address: json['address'] as String? ?? '',
      district: json['district'] as String? ?? '',
      city: city is Map ? city['name'] as String? ?? '' : '',
      timezone: json['timezone'] as String? ?? 'Africa/Casablanca',
      phone: json['phone'] as String?,
      coverImage: json['coverImage'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      ratingAvg: (json['ratingAvg'] as num?)?.toDouble() ?? 0,
      ratingCount: (json['ratingCount'] as num?)?.toInt() ?? 0,
      images: [
        if (json['images'] is List)
          for (final image in json['images'] as List)
            if (image is Map<String, dynamic>) SalonPhoto.fromJson(image),
      ],
      staff: [
        if (staff is List)
          for (final member in staff)
            if (member is Map<String, dynamic>) OwnerStaff.fromJson(member),
      ],
      businessCategories: [
        if (json['businessCategories'] is List)
          for (final category in json['businessCategories'] as List)
            if (category is String) category,
      ],
      specialties: [
        if (json['specialties'] is List)
          for (final specialty in json['specialties'] as List)
            if (specialty is String) specialty,
      ],
    );
  }

  OwnerSalon copyWith({
    List<OwnerStaff>? staff,
    List<String>? businessCategories,
    List<String>? specialties,
    String? phone,
    String? coverImage,
    double? latitude,
    double? longitude,
    List<SalonPhoto>? images,
  }) => OwnerSalon(
    id: id,
    name: name,
    slug: slug,
    status: status,
    address: address,
    district: district,
    city: city,
    timezone: timezone,
    staff: staff ?? this.staff,
    phone: phone,
    coverImage: coverImage,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
    ratingAvg: ratingAvg,
    ratingCount: ratingCount,
    images: images ?? this.images,
    businessCategories: businessCategories ?? this.businessCategories,
    specialties: specialties ?? this.specialties,
  );
}

class OwnerBooking {
  const OwnerBooking({
    required this.id,
    required this.clientName,
    required this.serviceName,
    required this.startAt,
    required this.price,
    required this.status,
    this.clientId = '',
    this.clientPhone,
    this.professionalName,
  });

  final String id;
  final String clientId;
  final String clientName;
  final String serviceName;
  final DateTime startAt;
  final double price;
  final String status;
  final String? clientPhone;
  final String? professionalName;

  bool get isPending => status == 'PENDING';
  bool get isConfirmed => status == 'CONFIRMED';
  bool get isCompleted => status == 'COMPLETED';
  bool get isCancelled =>
      status == 'CANCELLED' || status == 'REJECTED' || status == 'NO_SHOW';

  factory OwnerBooking.fromJson(Map<String, dynamic> json) {
    final client = json['client'];
    final service = json['service'];
    final professional = json['professional'];
    return OwnerBooking(
      id: json['id'] as String,
      clientId: client is Map
          ? client['id'] as String? ?? ''
          : json['clientId'] as String? ?? '',
      clientName: client is Map
          ? client['fullName'] as String? ?? 'Client'
          : 'Client',
      clientPhone: client is Map ? client['phone'] as String? : null,
      serviceName: service is Map ? service['name'] as String? ?? '' : '',
      professionalName: professional is Map
          ? professional['displayName'] as String?
          : null,
      startAt: DateTime.parse(json['startAt'] as String).toLocal(),
      price: (json['totalPrice'] as num?)?.toDouble() ?? 0,
      status: json['status'] as String? ?? 'PENDING',
    );
  }
}

/// Owner-side contract, injected into the provider page so the presentation
/// layer does not depend on HTTP directly (and can be tested with a test double).
abstract class OwnerService {
  Future<List<OwnerSalon>> mySalons();

  Future<OwnerStaff> setStaffActive(String staffId, bool active);

  Future<List<OwnerBooking>> bookings(String salonId, {String? status});

  Future<OwnerBooking> setBookingStatus(String bookingId, String status);

  Future<void> updateSalon(
    String salonId, {
    String? name,
    String? cityName,
    String? address,
    String? phone,
    String? description,
    String? coverImage,
    double? latitude,
    double? longitude,
  });

  Future<List<SalonPhoto>> salonImages(String salonId);

  Future<SalonPhoto> uploadSalonImage(
    String salonId, {
    required List<int> bytes,
    required String filename,
    String? contentType,
    bool cover = false,
    int? position,
  });

  Future<void> deleteSalonImage(String salonId, String imageId);

  Future<void> reorderSalonImage(String salonId, String imageId, int position);

  Future<List<OwnerServiceItem>> services(String salonId);

  Future<OwnerServiceItem> createService(
    String salonId, {
    required String name,
    required double price,
    required int durationMinutes,
    String? description,
    bool isActive = true,
    String? departmentId,
  });

  Future<OwnerServiceItem> updateService(
    String serviceId, {
    String? name,
    double? price,
    int? durationMinutes,
    String? description,
    bool? isActive,
    String? departmentId,
  });

  Future<OwnerServiceItem> setServiceActive(String serviceId, bool isActive);

  Future<List<OwnerHours>> openingHours(String salonId);

  Future<void> saveOpeningHours(String salonId, List<OwnerHours> hours);
}

/// Production implementation backed by the Lamsa API.
class ApiOwnerService implements OwnerService {
  ApiOwnerService({ApiClient? client}) : _client = client ?? apiClient;

  final ApiClient _client;

  @override
  Future<List<OwnerSalon>> mySalons() async {
    final response = await _client.get('/owner/salons', auth: true);
    final data = response['data'];
    return [
      if (data is List)
        for (final item in data)
          if (item is Map<String, dynamic>) OwnerSalon.fromJson(item),
    ];
  }

  /// Activates/deactivates a staff member. The API returns the updated row,
  /// including `displayName`, used for the confirmation message.
  @override
  Future<OwnerStaff> setStaffActive(String staffId, bool active) async {
    final response = await _client.patch(
      '/owner/professionals/$staffId',
      auth: true,
      body: {'isActive': active},
    );
    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException('Réponse inattendue du serveur.');
    }
    return OwnerStaff.fromJson(data);
  }

  @override
  Future<List<OwnerBooking>> bookings(String salonId, {String? status}) async {
    // BASIC includes unlimited reservations: walk every API page instead of
    // silently stopping at the first page.
    final bookings = <OwnerBooking>[];
    var page = 1;
    while (true) {
      final response = await _client.get(
        '/owner/bookings',
        query: {
          'salonId': salonId,
          'page': '$page',
          if (status != null) 'status': status,
          'limit': '100',
        },
        auth: true,
      );
      final data = response['data'];
      final items = [
        if (data is List)
          for (final item in data)
            if (item is Map<String, dynamic>) OwnerBooking.fromJson(item),
      ];
      bookings.addAll(items);
      final meta = response['meta'];
      final totalPages = meta is Map
          ? (meta['totalPages'] as num?)?.toInt() ?? 1
          : 1;
      if (items.length < 100 || page >= totalPages || page >= 50) break;
      page += 1;
    }
    return bookings;
  }

  @override
  Future<OwnerBooking> setBookingStatus(String bookingId, String status) async {
    final response = await _client.patch(
      '/owner/bookings/$bookingId/status',
      auth: true,
      body: {'status': status},
    );
    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException('Réponse inattendue du serveur.');
    }
    return OwnerBooking.fromJson(data);
  }

  @override
  Future<void> updateSalon(
    String salonId, {
    String? name,
    String? cityName,
    String? address,
    String? phone,
    String? description,
    String? coverImage,
    double? latitude,
    double? longitude,
  }) async {
    await _client.patch(
      '/salons/$salonId',
      auth: true,
      body: {
        if (name != null) 'name': name,
        if (cityName != null) 'cityName': cityName,
        if (address != null) 'address': address,
        if (phone != null) 'phone': phone,
        if (description != null) 'description': description,
        if (coverImage != null) 'coverImage': coverImage,
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
      },
    );
  }

  @override
  Future<List<SalonPhoto>> salonImages(String salonId) async {
    final response = await _client.get(
      '/owner/salons/$salonId/images',
      auth: true,
    );
    final data = response['data'];
    return [
      if (data is List)
        for (final item in data)
          if (item is Map<String, dynamic>) SalonPhoto.fromJson(item),
    ];
  }

  @override
  Future<SalonPhoto> uploadSalonImage(
    String salonId, {
    required List<int> bytes,
    required String filename,
    String? contentType,
    bool cover = false,
    int? position,
  }) async {
    final response = await _client.upload(
      '/owner/salons/$salonId/images/upload',
      field: 'file',
      bytes: bytes,
      filename: filename,
      contentType: contentType,
      fields: {
        if (cover) 'cover': 'true',
        if (position != null) 'position': '$position',
      },
    );
    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException('Réponse inattendue du serveur.');
    }
    return SalonPhoto.fromJson(data);
  }

  @override
  Future<void> deleteSalonImage(String salonId, String imageId) async {
    await _client.delete('/owner/salons/$salonId/images/$imageId', auth: true);
  }

  @override
  Future<void> reorderSalonImage(
    String salonId,
    String imageId,
    int position,
  ) async {
    await _client.patch(
      '/owner/salons/$salonId/images/$imageId',
      auth: true,
      body: {'position': position},
    );
  }

  @override
  Future<List<OwnerServiceItem>> services(String salonId) async {
    final response = await _client.get(
      '/owner/salons/$salonId/services',
      auth: true,
    );
    final data = response['data'];
    return [
      if (data is List)
        for (final item in data)
          if (item is Map<String, dynamic>) OwnerServiceItem.fromJson(item),
    ];
  }

  @override
  Future<OwnerServiceItem> createService(
    String salonId, {
    required String name,
    required double price,
    required int durationMinutes,
    String? description,
    bool isActive = true,
    String? departmentId,
  }) async {
    final response = await _client.post(
      '/owner/salons/$salonId/services',
      auth: true,
      body: {
        'name': name,
        'price': price,
        'durationMinutes': durationMinutes,
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
        'isActive': isActive,
        'departmentId': ?departmentId,
      },
    );
    return _serviceFrom(response['data']);
  }

  @override
  Future<OwnerServiceItem> updateService(
    String serviceId, {
    String? name,
    double? price,
    int? durationMinutes,
    String? description,
    bool? isActive,
    String? departmentId,
  }) async {
    final response = await _client.patch(
      '/owner/services/$serviceId',
      auth: true,
      body: {
        if (name != null) 'name': name,
        if (price != null) 'price': price,
        if (durationMinutes != null) 'durationMinutes': durationMinutes,
        if (description != null) 'description': description,
        if (isActive != null) 'isActive': isActive,
        'departmentId': departmentId,
      },
    );
    return _serviceFrom(response['data']);
  }

  @override
  Future<OwnerServiceItem> setServiceActive(
    String serviceId,
    bool isActive,
  ) async {
    final response = await _client.patch(
      '/owner/services/$serviceId/status',
      auth: true,
      body: {'isActive': isActive},
    );
    return _serviceFrom(response['data']);
  }

  @override
  Future<List<OwnerHours>> openingHours(String salonId) async {
    final response = await _client.get(
      '/owner/salons/$salonId/opening-hours',
      auth: true,
    );
    final data = response['data'];
    final hours = data is Map ? data['hours'] : null;
    return [
      if (hours is List)
        for (final item in hours)
          if (item is Map<String, dynamic>) OwnerHours.fromJson(item),
    ];
  }

  @override
  Future<void> saveOpeningHours(String salonId, List<OwnerHours> hours) async {
    await _client.put(
      '/owner/salons/$salonId/opening-hours',
      auth: true,
      body: {
        'hours': [for (final hour in hours) hour.toJson()],
      },
    );
  }

  OwnerServiceItem _serviceFrom(Object? data) {
    if (data is! Map<String, dynamic>) {
      throw const ApiException('Réponse inattendue du serveur.');
    }
    return OwnerServiceItem.fromJson(data);
  }
}
