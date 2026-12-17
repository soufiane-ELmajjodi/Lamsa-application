import '../models/salon.dart';

/// Read interface for the public catalogue.
///
/// The production implementation ([ApiSalonRepository]) loads every profile
/// from the Lamsa API; tests inject an in-memory fake.
abstract class SalonRepository {
  List<Category> get categories;

  List<Salon> get salons;

  List<ServiceOffer> get serviceOffers;

  List<String> get cities;

  /// Fetches the catalogue.
  Future<void> load();

  /// Full salon (all services, staff, opening hours) for the detail/booking flow.
  Future<Salon?> fetchDetail(String id);

  List<Salon> search({String? city, String? categoryId, String? query});

  Salon? byId(String id);
}
