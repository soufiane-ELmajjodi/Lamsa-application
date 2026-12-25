import 'package:flutter/material.dart';

class Category {
  const Category({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.tint,
    this.audience = 'ALL',
    this.salonCount = 0,
    this.slug = '',
  });

  final String id;
  final String slug;
  final String name;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final Color tint;

  /// MEN, WOMEN or ALL — used by the Men/Women selector.
  final String audience;

  /// Number of public salons currently offering this service type.
  final int salonCount;

  bool serves(String audienceFilter) {
    if (audienceFilter == 'ALL') return true;
    return audience == audienceFilter || audience == 'ALL';
  }
}

class Service {
  const Service({
    required this.id,
    required this.name,
    required this.price,
    required this.durationMin,
    required this.categoryId,
  });

  final String id;
  final String name;
  final double price;
  final int durationMin;
  final String categoryId;
}

class Professional {
  const Professional({
    required this.id,
    required this.name,
    required this.role,
    required this.rating,
    this.reviewCount = 0,
    this.avatarUrl,
    this.bio,
  });

  final String id;
  final String name;
  final String role;
  final double? rating;
  final int reviewCount;
  final String? avatarUrl;
  final String? bio;

  bool get isNew => reviewCount == 0;

  Professional copyWith({
    String? id,
    String? name,
    String? role,
    double? rating,
    int? reviewCount,
    String? avatarUrl,
    String? bio,
  }) {
    return Professional(
      id: id ?? this.id,
      name: name ?? this.name,
      role: role ?? this.role,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      bio: bio ?? this.bio,
    );
  }
}

class OpeningHour {
  const OpeningHour({
    required this.dayOfWeek,
    required this.isClosed,
    required this.opensAtMinutes,
    required this.closesAtMinutes,
  });

  /// 0 = Sunday … 6 = Saturday (matches the API).
  final int dayOfWeek;
  final bool isClosed;
  final int opensAtMinutes;
  final int closesAtMinutes;

  String get shortLabel {
    const labels = ['Dim', 'Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam'];
    return labels[dayOfWeek % 7];
  }

  String get hoursLabel {
    if (isClosed) return 'Fermé';
    if (opensAtMinutes <= 0 && closesAtMinutes >= 24 * 60) return '24h/24';
    String hhmm(int minutes) =>
        '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
    return '${hhmm(opensAtMinutes)} – ${hhmm(closesAtMinutes)}';
  }
}

/// Active promotion published by a salon, shown to clients while booking.
class SalonPromotion {
  const SalonPromotion({
    required this.id,
    required this.title,
    required this.discountType,
    required this.value,
    this.description,
    this.serviceId,
    this.kind = 'PROMOTION',
    this.startsAt,
    this.endsAt,
  });

  factory SalonPromotion.fromJson(Map<String, dynamic> json) {
    final value = json['value'];
    return SalonPromotion(
      id: json['id'] as String? ?? '',
      serviceId: json['serviceId'] as String?,
      title: json['title'] as String? ?? '',
      description: json['description'] as String?,
      kind: json['kind'] as String? ?? 'PROMOTION',
      discountType: json['discountType'] as String? ?? 'PERCENT',
      value: switch (value) {
        final num number => number.toDouble(),
        final String text => double.tryParse(text) ?? 0,
        _ => 0,
      },
      startsAt: DateTime.tryParse(json['startsAt'] as String? ?? ''),
      endsAt: DateTime.tryParse(json['endsAt'] as String? ?? ''),
    );
  }

  final String id;

  /// Null when the offer covers the whole salon.
  final String? serviceId;
  final String title;
  final String? description;
  final String kind;

  /// `PERCENT` or `FIXED`.
  final String discountType;
  final double value;
  final DateTime? startsAt;
  final DateTime? endsAt;

  bool get isPercent => discountType.toUpperCase() == 'PERCENT';

  bool appliesTo(String id) => serviceId == null || serviceId == id;

  bool isRunningAt(DateTime moment) {
    final at = moment.toUtc();
    if (startsAt != null && startsAt!.toUtc().isAfter(at)) return false;
    if (endsAt != null && !endsAt!.toUtc().isAfter(at)) return false;
    return true;
  }

  /// Discount amount for [price], mirroring the server-side rounding.
  double discountFor(double price) {
    final raw = isPercent ? price * value / 100 : value;
    final capped = raw > price ? price : raw;
    return (capped * 100).round() / 100;
  }

  double priceFor(double price) {
    final result = price - discountFor(price);
    return result < 0 ? 0 : (result * 100).round() / 100;
  }

  /// Short label such as `-12 %` or `-20 DH`.
  String get valueLabel {
    final rounded = value == value.roundToDouble()
        ? value.round().toString()
        : value.toStringAsFixed(2);
    return isPercent ? '-$rounded %' : '-$rounded DH';
  }
}

/// Best running promotion for one service, using the same tie-break as the
/// API: the largest discount wins, and a service-specific offer wins ties
/// over a salon-wide offer.
SalonPromotion? bestPromotionFor(
  List<SalonPromotion> promotions,
  String serviceId,
  double price, {
  DateTime? at,
}) {
  final moment = (at ?? DateTime.now()).toUtc();
  SalonPromotion? best;
  var bestAmount = 0.0;
  for (final promotion in promotions) {
    if (!promotion.appliesTo(serviceId)) continue;
    if (!promotion.isRunningAt(moment)) continue;
    final amount = promotion.discountFor(price);
    if (amount > bestAmount ||
        (amount == bestAmount &&
            best != null &&
            best.serviceId == null &&
            promotion.serviceId != null)) {
      best = promotion;
      bestAmount = amount;
    }
  }
  if (best == null || bestAmount <= 0) return null;
  return best;
}

class Salon {
  const Salon({
    required this.id,
    required this.name,
    required this.city,
    required this.district,
    required this.coverUrl,
    this.latitude,
    this.longitude,
    required this.rating,
    required this.reviewCount,
    required this.categoryIds,
    required this.services,
    required this.professionals,
    required this.tags,
    this.isPopular = false,
    this.distanceKm,
    this.openingHours = '',
    this.description,
    this.address = '',
    this.phone,
    this.gallery = const [],
    this.hours = const [],
    this.status = 'APPROVED',
    this.audience = 'ALL',
    this.isFavorite = false,
    this.minPriceOverride,
    this.source = 'LHLA9',
    this.googleMapsUrl,
    this.googleRating,
    this.googleRatingCount = 0,
    this.businessCategories = const [],
    this.promotions = const [],
  });

  final String id;
  final String name;
  final String city;
  final String district;
  final String coverUrl;
  final double? latitude;
  final double? longitude;
  final double rating;
  final int reviewCount;
  final List<String> categoryIds;
  final List<Service> services;
  final List<Professional> professionals;
  final List<String> tags;
  final bool isPopular;
  final double? distanceKm;
  final String openingHours;
  final String? description;
  final String address;
  final String? phone;
  final List<String> gallery;

  /// Full weekly schedule, available from the detail endpoint.
  final List<OpeningHour> hours;
  final String status;

  /// MEN, WOMEN or ALL.
  final String audience;
  final bool isFavorite;

  /// Price shown when only a summary was loaded (favourites endpoint).
  final double? minPriceOverride;

  /// "LAMSA" for registered salons, "GOOGLE" for places imported from
  /// Google Maps. Google ratings are kept separate from Lamsa reviews.
  final String source;
  final String? googleMapsUrl;
  final double? googleRating;
  final int googleRatingCount;
  final List<String> businessCategories;

  /// Running promotions returned by the salon detail endpoint.
  final List<SalonPromotion> promotions;

  bool get isActive => status == 'APPROVED';

  bool get isGoogleImported => source == 'GOOGLE';

  /// Whether the card can lead to a real Lamsa booking (a service exists).
  bool get isBookable => services.isNotEmpty || minPriceOverride != null;

  /// Business-category codes (`barber`, `hairdresser`, `massage`…) used by
  /// imported fiches that have no Lamsa services yet.
  static const _businessKeyByCategoryName = <String, String>{
    'Barbe': 'barber',
    'Coupe': 'barber',
    'Coiffure femme': 'hairdresser',
    'Coloration': 'hairdresser',
    'Massage': 'massage',
    'Soins visage': 'facial',
    'Onglerie': 'nails',
    'Épilation': 'beauty',
  };

  static String? businessKeyForCategoryName(String name) =>
      _businessKeyByCategoryName[name];

  bool offersCategory(Category category) {
    if (categoryIds.contains(category.id)) return true;
    final key = businessKeyForCategoryName(category.name);
    return key != null && businessCategories.contains(key);
  }

  bool get hasLocation => latitude != null && longitude != null;

  double? get minPrice {
    if (minPriceOverride != null) return minPriceOverride;
    if (services.isEmpty) return null;
    var min = services.first.price;
    for (final s in services) {
      if (s.price < min) min = s.price;
    }
    return min;
  }

  bool serves(String audienceFilter) {
    if (audienceFilter == 'ALL') return true;
    return audience == audienceFilter || audience == 'ALL';
  }

  List<String> get allImages {
    final images = <String>{
      coverUrl,
      ...gallery,
    }.where((url) => url.isNotEmpty);
    return images.toList();
  }

  Salon copyWith({
    bool? isFavorite,
    List<Professional>? professionals,
    double? rating,
    int? reviewCount,
    double? minPriceOverride,
    List<SalonPromotion>? promotions,
  }) {
    return Salon(
      id: id,
      name: name,
      city: city,
      district: district,
      coverUrl: coverUrl,
      latitude: latitude,
      longitude: longitude,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      categoryIds: categoryIds,
      services: services,
      professionals: professionals ?? this.professionals,
      tags: tags,
      isPopular: isPopular,
      distanceKm: distanceKm,
      openingHours: openingHours,
      description: description,
      address: address,
      phone: phone,
      gallery: gallery,
      hours: hours,
      status: status,
      audience: audience,
      isFavorite: isFavorite ?? this.isFavorite,
      minPriceOverride: minPriceOverride ?? this.minPriceOverride,
      source: source,
      googleMapsUrl: googleMapsUrl,
      googleRating: googleRating,
      googleRatingCount: googleRatingCount,
      businessCategories: businessCategories,
      promotions: promotions ?? this.promotions,
    );
  }
}

/// Audience filter used by the home/catalogue selector.
enum AudienceFilter {
  all('ALL', 'Tous'),
  men('MEN', 'Hommes'),
  women('WOMEN', 'Femmes');

  const AudienceFilter(this.apiValue, this.label);

  final String apiValue;
  final String label;
}

class FavoriteSalon {
  const FavoriteSalon({required this.salon, required this.addedAt});

  final Salon salon;
  final DateTime addedAt;
}

/// A service shown on the home page with the salon that offers it.
class ServiceOffer {
  const ServiceOffer({required this.service, required this.salon});

  final Service service;
  final Salon salon;
}

/// A staff member surfaced on the home page, with the salon they belong to.
class TopProfessional {
  const TopProfessional({
    required this.id,
    required this.name,
    required this.role,
    required this.salonId,
    required this.salonName,
    required this.city,
    required this.salonRating,
    required this.salonReviewCount,
    this.avatarUrl,
  });

  final String id;
  final String name;
  final String role;
  final String salonId;
  final String salonName;
  final String city;
  final double salonRating;
  final int salonReviewCount;
  final String? avatarUrl;
}
