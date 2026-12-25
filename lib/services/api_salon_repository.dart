import 'package:flutter/material.dart';

import '../models/salon.dart';
import 'api_client.dart';
import 'salon_repository.dart';

/// Catalogue backed by the Lamsa API.
///
/// The public screens read the catalogue synchronously from the cache loaded by
/// [load]; the detail screen (and the booking flow) refresh a single salon so
/// services, staff and opening hours are complete.
class ApiSalonRepository implements SalonRepository {
  ApiSalonRepository({ApiClient? client}) : _client = client ?? apiClient;

  static const _palette = <({Color accent, Color tint})>[
    (accent: Color(0xFF8068C9), tint: Color(0xFFECE7FA)),
    (accent: Color(0xFFC97B9B), tint: Color(0xFFF8E4EE)),
    (accent: Color(0xFF4CAF7D), tint: Color(0xFFE3F0E8)),
    (accent: Color(0xFFC98A4B), tint: Color(0xFFF8EDDD)),
    (accent: Color(0xFF5B8DEF), tint: Color(0xFFE6EEFC)),
    (accent: Color(0xFFE06C6C), tint: Color(0xFFFBE7E7)),
  ];

  final ApiClient _client;

  List<Category> _categories = const [];
  List<Salon> _salons = const [];
  List<ServiceOffer> _serviceOffers = const [];
  List<String> _cities = const [];

  @override
  List<Category> get categories => _categories;

  @override
  List<Salon> get salons => _salons;

  @override
  List<ServiceOffer> get serviceOffers => _serviceOffers;

  @override
  List<String> get cities => _cities;

  @override
  Salon? byId(String id) {
    for (final salon in _salons) {
      if (salon.id == id) return salon;
    }
    return null;
  }

  @override
  List<Salon> search({String? city, String? categoryId, String? query}) {
    var result = _salons;
    if (city != null && city.isNotEmpty) {
      result = result.where((s) => s.city == city).toList();
    }
    if (categoryId != null && categoryId.isNotEmpty) {
      result = result.where((s) => s.categoryIds.contains(categoryId)).toList();
    }
    if (query != null && query.trim().isNotEmpty) {
      final q = query.trim().toLowerCase();
      result = result.where((s) {
        final matchesName = s.name.toLowerCase().contains(q);
        final matchesDistrict = s.district.toLowerCase().contains(q);
        final matchesService = s.services.any(
          (service) => service.name.toLowerCase().contains(q),
        );
        return matchesName || matchesDistrict || matchesService;
      }).toList();
    }
    return result;
  }

  @override
  Future<void> load() async {
    final responses = await Future.wait([
      _client.get('/categories'),
      _client.get('/cities'),
      _client.get('/salons', query: const {'limit': '100'}),
      _client.get('/services'),
    ]);

    final categoriesJson = _asList(responses[0]['data']);
    final citiesJson = _asList(responses[1]['data']);
    final salonsJson = _asList(responses[2]['data']);
    final serviceOffersJson = _asList(responses[3]['data']);

    _categories = [
      for (var i = 0; i < categoriesJson.length; i++)
        _categoryFromJson(categoriesJson[i], i),
    ];
    _cities = [
      for (final city in citiesJson)
        if (city['name'] is String) city['name'] as String,
    ];
    _salons = [for (final salon in salonsJson) _salonFromJson(salon)];
    _serviceOffers = [
      for (final offer in serviceOffersJson) _serviceOfferFromJson(offer),
    ];
  }

  @override
  Future<Salon?> fetchDetail(String id) async {
    // auth: true so the API can include `isFavorite` for signed-in users;
    // anonymous calls simply send no Authorization header.
    final response = await _client.get('/salons/$id', auth: true);
    final data = response['data'];
    if (data is! Map<String, dynamic>) return byId(id);
    final salon = _salonFromJson(data, detail: true);
    final index = _salons.indexWhere((existing) => existing.id == salon.id);
    if (index >= 0) {
      _salons = [..._salons]..[index] = salon;
    } else {
      _salons = [..._salons, salon];
    }
    return salon;
  }

  static List<Map<String, dynamic>> _asList(Object? value) => [
    if (value is List)
      for (final item in value)
        if (item is Map<String, dynamic>) item,
  ];

  static Category _categoryFromJson(Map<String, dynamic> json, int index) {
    final palette = _palette[index % _palette.length];
    return Category(
      id: json['id'] as String,
      slug: json['slug'] as String? ?? '',
      name: json['name'] as String? ?? '',
      subtitle: _categorySubtitle(json['name'] as String? ?? ''),
      icon: _categoryIcon(json['icon'] as String?),
      accent: palette.accent,
      tint: palette.tint,
      audience: json['audience'] as String? ?? 'ALL',
      salonCount: _asInt(json['salonCount']) ?? 0,
    );
  }

  static Professional _professionalFromJson(Map<String, dynamic> staff) {
    final reviewCount = (staff['reviewCount'] as num?)?.toInt() ?? 0;
    final rating = _asDouble(staff['rating']);
    return Professional(
      id: staff['id'] as String,
      name: staff['displayName'] as String? ?? '',
      role: staff['title'] as String? ?? 'Professionnel',
      rating: reviewCount > 0 ? rating : null,
      reviewCount: reviewCount,
      avatarUrl: staff['avatarUrl'] as String?,
      bio: staff['bio'] as String?,
    );
  }

  static Salon _salonFromJson(
    Map<String, dynamic> json, {
    bool detail = false,
  }) {
    final services = [
      for (final service in _asList(json['services']))
        _serviceFromJson(service),
    ];
    final professionals = [
      for (final staff in _asList(json['staff']))
        _professionalFromJson(staff),
    ];
    final rating = _asDouble(json['rating']) ?? 0;
    final audience = json['audience'] as String? ?? 'ALL';
    final audiences = switch (audience) {
      'MEN' => ['Hommes'],
      'WOMEN' => ['Femmes'],
      _ => ['Mixte'],
    };
    final hours = detail
        ? [
            for (final day in _asList(json['openingHours']))
              OpeningHour(
                dayOfWeek: _asInt(day['dayOfWeek']) ?? 0,
                isClosed: day['isClosed'] == true,
                opensAtMinutes: _asInt(day['opensAtMinutes']) ?? 540,
                closesAtMinutes: _asInt(day['closesAtMinutes']) ?? 1200,
              ),
          ]
        : const <OpeningHour>[];
    final gallery = detail
        ? [
            for (final image in _asList(json['images']))
              if (image['url'] is String) image['url'] as String,
          ]
        : const <String>[];

    return Salon(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      city: (json['city'] as Map?)?['name'] as String? ?? '',
      district: json['district'] as String? ?? '',
      coverUrl: json['coverImage'] as String? ?? '',
      latitude: _asDouble(json['latitude']),
      longitude: _asDouble(json['longitude']),
      rating: rating,
      reviewCount: _asInt(json['reviewCount']) ?? 0,
      categoryIds: {
        for (final service in services)
          if (service.categoryId.isNotEmpty) service.categoryId,
      }.toList(),
      services: services,
      professionals: professionals,
      tags: [
        ...audiences,
        if (_asDouble(json['minPrice']) case final price?)
          'Dès ${price.round()} DH',
      ],
      isPopular: rating >= 4.5,
      openingHours: detail ? _openingHours(json['openingHours']) : '',
      description: json['description'] as String?,
      address: json['address'] as String? ?? '',
      phone: json['phone'] as String?,
      gallery: gallery,
      hours: hours,
      status: json['status'] as String? ?? 'APPROVED',
      audience: audience,
      isFavorite: detail && json['isFavorite'] == true,
      source: json['source'] as String? ?? 'LHLA9',
      googleMapsUrl: json['googleMapsUrl'] as String?,
      googleRating: _asDouble(json['googleRating']),
      googleRatingCount: _asInt(json['googleRatingCount']) ?? 0,
      businessCategories: [
        for (final category
            in (json['businessCategories'] as List?) ?? const [])
          if (category is String) category,
      ],
      promotions: [
        for (final promotion in _asList(json['promotions']))
          SalonPromotion.fromJson(promotion),
      ],
    );
  }

  static Service _serviceFromJson(Map<String, dynamic> json) {
    final category = json['category'];
    return Service(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      price: _asDouble(json['price']) ?? 0,
      durationMin: _asInt(json['durationMinutes']) ?? 30,
      categoryId:
          (category is Map ? category['id'] as String? : null) ??
          json['categoryId'] as String? ??
          '',
    );
  }

  ServiceOffer _serviceOfferFromJson(Map<String, dynamic> json) {
    final service = _serviceFromJson(json);
    final salonId = json['salonId'] as String? ?? '';
    Salon? salon = byId(salonId);
    if (salon == null) {
      final salonJson = json['salon'];
      if (salonJson is! Map<String, dynamic>) {
        throw const FormatException('Prestation sans salon associé.');
      }
      salon = _salonFromJson(salonJson);
    }
    return ServiceOffer(service: service, salon: salon);
  }

  static double? _asDouble(Object? value) => switch (value) {
    final num number => number.toDouble(),
    final String text => double.tryParse(text),
    _ => null,
  };

  static int? _asInt(Object? value) => switch (value) {
    final num number => number.toInt(),
    final String text => int.tryParse(text),
    _ => null,
  };

  static String _openingHours(Object? raw) {
    final days = _asList(raw);
    final open = [
      for (final day in days)
        if (day['isClosed'] != true) day,
    ];
    if (open.isEmpty) return 'Fermé';
    var earliest = 24 * 60;
    var latest = 0;
    for (final day in open) {
      final opens = _asInt(day['opensAtMinutes']) ?? 9 * 60;
      final closes = _asInt(day['closesAtMinutes']) ?? 19 * 60;
      if (opens < earliest) earliest = opens;
      if (closes > latest) latest = closes;
    }
    if (earliest <= 0 && latest >= 24 * 60) return '24h/24';
    return '${_hhmm(earliest)} – ${_hhmm(latest)}';
  }

  static String _hhmm(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

  static String _categorySubtitle(String name) => switch (name) {
    'Coupe' => 'Coupes & dégradés',
    'Barbe' => 'Barbe & rasage',
    'Coiffure femme' => 'Brushing & coiffage',
    'Coloration' => 'Couleur & mèches',
    'Soins visage' => 'Soins du visage',
    'Massage' => 'Détente & bien-être',
    'Onglerie' => 'Manucure & pédicure',
    'Épilation' => 'Épilation & cire',
    _ => 'Prestations',
  };

  static IconData _categoryIcon(String? icon) => switch (icon) {
    'content_cut' => Icons.content_cut_rounded,
    'face_retouching_natural' => Icons.face_retouching_natural_rounded,
    'face_3' => Icons.face_3_rounded,
    'palette' => Icons.palette_rounded,
    'spa' => Icons.spa_rounded,
    'self_improvement' => Icons.self_improvement_rounded,
    'brush' => Icons.brush_rounded,
    'auto_fix_high' => Icons.auto_fix_high_rounded,
    _ => Icons.content_cut_rounded,
  };
}
