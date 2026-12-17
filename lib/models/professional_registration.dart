class ProfessionalRegistration {
  const ProfessionalRegistration({
    required this.businessName,
    required this.city,
    required this.address,
    required this.categories,
    required this.specialties,
    this.description,
    this.logoUrl,
    this.latitude,
    this.longitude,
  });

  final String businessName;
  final String city;
  final String address;
  final List<String> categories;
  final List<String> specialties;
  final String? description;
  final String? logoUrl;
  final double? latitude;
  final double? longitude;

  Map<String, Object?> toJson() => {
    'name': businessName,
    'city': city,
    'address': address,
    'businessCategories': categories,
    'specialties': specialties,
    if (description != null && description!.isNotEmpty)
      'description': description,
    if (logoUrl != null && logoUrl!.isNotEmpty) 'coverImage': logoUrl,
    if (latitude != null) 'latitude': latitude,
    if (longitude != null) 'longitude': longitude,
  };
}
