import 'dart:async';

import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../models/booking.dart';
import '../models/professional_registration.dart';
import '../models/salon.dart';
import '../models/user.dart';
import '../services/api_auth_service.dart';
import '../services/api_client.dart';
import '../services/api_salon_repository.dart';
import '../services/auth_service.dart';
import '../services/location_service.dart';
import '../services/salon_repository.dart';
import '../services/social_auth_service.dart';
import '../theme/app_theme.dart' show AppGenderTheme;
import '../theme/theme_controller.dart';

class AppState extends ChangeNotifier {
  AppState({
    AuthService? auth,
    SalonRepository? repository,
    SocialAuthService? socialAuth,
  }) : _auth = auth ?? ApiAuthService(),
       _repository = repository ?? ApiSalonRepository(),
       _socialAuth = socialAuth ?? NativeSocialAuthService();

  final AuthService _auth;
  final SalonRepository _repository;
  final SocialAuthService _socialAuth;

  User? _user;
  String? _selectedCity;
  String? _selectedCategoryId;
  AudienceFilter _audience = AudienceFilter.all;
  double? _userLat;
  double? _userLng;
  bool _isLocating = false;
  bool _isLoading = false;
  String? _loadError;
  bool _isLoadingBookings = false;
  bool _isLoadingTop = false;
  bool _isLoadingFavorites = false;
  bool _sessionReady = false;
  Future<void>? _restoreFuture;
  final List<Booking> _bookings = [];
  final Set<String> _detailedSalons = {};
  final Set<String> _favoriteIds = {};
  final Set<String> _togglingFavorites = {};
  final List<FavoriteSalon> _favorites = [];

  /// Bumped whenever the signed-in account changes, so late responses from a
  /// previous session are discarded instead of overwriting the new state.
  int _sessionEpoch = 0;
  List<TopProfessional> _topProfessionals = const [];

  User? get user => _user;

  /// Only clients book. Anonymous visitors keep the CTA (they sign in or
  /// register as clients); provider accounts must never see a booking action.
  bool get canBook => _user == null || _user!.role == UserRole.client;

  String? get selectedCity => _selectedCity;

  String? get selectedCategoryId => _selectedCategoryId;

  AudienceFilter get audience => _audience;

  List<FavoriteSalon> get favorites => List.unmodifiable(_favorites);

  List<TopProfessional> get topProfessionals =>
      List.unmodifiable(_topProfessionals);

  bool get isLoadingTopProfessionals => _isLoadingTop;

  bool get isLoadingFavorites => _isLoadingFavorites;

  /// True once the local session has been checked (successfully or not).
  bool get sessionReady => _sessionReady;

  /// Starts (or joins) the one session-restore attempt used by the auth gate.
  Future<void> ensureSessionRestored() {
    return _restoreFuture ??= _restoreSessionOnce();
  }

  Future<void> _restoreSessionOnce() async {
    try {
      await restoreSession();
    } catch (_) {
      // A failed restore behaves like a signed-out launch.
    } finally {
      // Never keep the splash up while bookings/favourites load in background.
      _sessionReady = true;
      notifyListeners();
    }
  }

  bool isFavorite(String salonId) => _favoriteIds.contains(salonId);

  double? get userLat => _userLat;

  double? get userLng => _userLng;

  bool get hasUserLocation => _userLat != null && _userLng != null;

  bool get isLocating => _isLocating;

  bool get isLoading => _isLoading;

  String? get loadError => _loadError;

  bool get isLoadingBookings => _isLoadingBookings;

  List<Booking> get bookings => List.unmodifiable(_bookings);

  List<Category> get categories => _repository.categories
      .where((category) => category.serves(_audience.apiValue))
      .toList();

  List<Category> get allCategories => _repository.categories;

  List<String> get cities => _repository.cities;

  List<Salon> get salons => _repository.salons;

  List<ServiceOffer> get serviceOffers => _repository.serviceOffers;

  Salon? salonById(String id) => _repository.byId(id);

  /// Loads the public catalogue (categories, cities, approved salons).
  Future<void> bootstrap() async {
    _isLoading = true;
    _loadError = null;
    notifyListeners();
    try {
      await _repository.load();
      if (_repository is ApiSalonRepository) {
        await loadTopProfessionals();
      }
    } on ApiException catch (error) {
      _loadError = error.message;
    } catch (_) {
      _loadError = 'Impossible de charger les salons pour le moment.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> retry() => bootstrap();

  /// Loads real staff from the best-rated salons for the home page.
  Future<void> loadTopProfessionals() async {
    if (_repository is! ApiSalonRepository) return;
    final salons = [..._repository.salons];
    if (salons.isEmpty) return;
    _isLoadingTop = true;
    notifyListeners();
    salons.sort((a, b) {
      final byRating = b.rating.compareTo(a.rating);
      if (byRating != 0) return byRating;
      return b.reviewCount.compareTo(a.reviewCount);
    });
    final selected = salons.take(4).toList();

    Future<List<TopProfessional>> fromSalon(Salon salon) async {
      try {
        final response = await apiClient.get(
          '/salons/${salon.id}/professionals',
        );
        final data = response['data'];
        return [
          if (data is List)
            for (final item in data)
              if (item is Map<String, dynamic>)
                TopProfessional(
                  id: item['id'] as String,
                  name: item['displayName'] as String? ?? '',
                  role: item['title'] as String? ?? 'Professionnel',
                  salonId: salon.id,
                  salonName: salon.name,
                  city: salon.city,
                  salonRating: salon.rating,
                  salonReviewCount: salon.reviewCount,
                  avatarUrl: item['avatarUrl'] as String?,
                ),
        ];
      } catch (_) {
        return const [];
      }
    }

    final lists = await Future.wait(selected.map(fromSalon));
    _topProfessionals = lists.expand((list) => list).take(6).toList();
    _isLoadingTop = false;
    notifyListeners();
  }

  /// Fetches the full salon (all services, staff, opening hours) and caches it.
  Future<Salon?> ensureSalonDetail(String id) async {
    final cached = _repository.byId(id);
    if (cached != null && _detailedSalons.contains(id)) return cached;
    try {
      final detail = await _repository.fetchDetail(id);
      if (detail != null) {
        _detailedSalons.add(id);
        if (apiClient.isAuthenticated) {
          if (detail.isFavorite) {
            _favoriteIds.add(id);
          } else {
            _favoriteIds.remove(id);
          }
        }
        notifyListeners();
        return detail;
      }
    } catch (_) {
      // Keep whatever the list already gave us.
    }
    return cached ?? _repository.byId(id);
  }

  void selectCity(String? city) {
    if (_selectedCity == city) return;
    _selectedCity = city;
    notifyListeners();
  }

  void selectCategory(String? categoryId) {
    if (_selectedCategoryId == categoryId) return;
    _selectedCategoryId = categoryId;
    notifyListeners();
  }

  /// Selecting an audience also switches the app-wide colour mood:
  /// men → blue, women → pink, all → the neutral Lamsa gold.
  void selectAudience(AudienceFilter value) {
    themeController.setGender(switch (value) {
      AudienceFilter.men => AppGenderTheme.men,
      AudienceFilter.women => AppGenderTheme.women,
      AudienceFilter.all => AppGenderTheme.neutral,
    });
    if (_audience == value) return;
    _audience = value;
    notifyListeners();
  }

  List<Salon> search({String? city, String? categoryId, String? query}) {
    final results = _repository.search(
      city: city ?? _selectedCity,
      categoryId: categoryId ?? _selectedCategoryId,
      query: query,
    );
    if (_audience == AudienceFilter.all) return results;
    return results.where((salon) => salon.serves(_audience.apiValue)).toList();
  }

  Future<bool> locateUser() async {
    if (_isLocating) return false;
    _isLocating = true;
    notifyListeners();
    try {
      final position = await LocationService.getCurrentPosition();
      _userLat = position.latitude;
      _userLng = position.longitude;
      final city = await _cityForPosition(
        position.latitude,
        position.longitude,
      );
      // Keep a manually chosen city if the API could not resolve one.
      if (city != null) _selectedCity = city;
      return true;
    } on LocationServiceException {
      return false;
    } catch (_) {
      return false;
    } finally {
      _isLocating = false;
      notifyListeners();
    }
  }

  /// Restores the client's city at start-up when the permission was already
  /// granted. Never prompts: first-time visitors see the "Me localiser" button.
  Future<void> autoLocateIfPermitted() async {
    if (_selectedCity != null || _isLocating || hasUserLocation) return;
    if (!await LocationService.hasPermission()) return;
    await locateUser();
  }

  /// Asks the backend which Lamsa city contains this GPS position.
  Future<String?> _cityForPosition(double latitude, double longitude) async {
    try {
      final response = await apiClient.get(
        '/geo/locate',
        query: {
          'lat': latitude.toStringAsFixed(6),
          'lng': longitude.toStringAsFixed(6),
        },
      );
      final data = response['data'];
      final city = data is Map ? data['city'] : null;
      if (city is Map && city['name'] is String) {
        return city['name'] as String;
      }
    } catch (_) {
      // Position is still useful for distance sorting even without a city.
    }
    return null;
  }

  Future<void> signIn(String email, String password) async {
    final user = await _auth.signIn(email: email, password: password);
    _sessionEpoch++;
    _user = user;
    _detailedSalons.clear();
    _favoriteIds.clear();
    _favorites.clear();
    _bookings.clear();
    _togglingFavorites.clear();
    notifyListeners();
    await loadBookings();
    await loadFavorites();
  }

  /// Signs in with the native Google sheet. Existing verified accounts get a
  /// session immediately; new identities get back the profile fields to ask.
  Future<SocialAuthResult> signInWithGoogle() async {
    final credential = await _socialAuth.authenticate(SocialProvider.google);
    final result = await _auth.signInWithGoogle(idToken: credential.idToken);
    if (result is SocialSignedIn) await _completeSocialSignIn(result.user);
    return result;
  }

  /// Signs in with the native Apple sheet (same contract as Google).
  Future<SocialAuthResult> signInWithApple() async {
    final credential = await _socialAuth.authenticate(SocialProvider.apple);
    final result = await _auth.signInWithApple(
      identityToken: credential.idToken,
      nonce: credential.nonce,
      fullName: credential.fullName,
    );
    if (result is SocialSignedIn) await _completeSocialSignIn(result.user);
    return result;
  }

  /// Creates the account of a provider-verified identity with the missing
  /// details (role, phone and, for professionals, the business profile).
  Future<User> completeSocialRegistration({
    required SocialRegistrationRequired pending,
    required UserRole role,
    String? phone,
    ProfessionalRegistration? professionalRegistration,
  }) async {
    final user = await _auth.completeSocialRegistration(
      registrationToken: pending.registrationToken,
      role: role,
      phone: phone,
      professionalRegistration: professionalRegistration,
    );
    await _completeSocialSignIn(user);
    return user;
  }

  Future<void> _completeSocialSignIn(User user) async {
    _sessionEpoch++;
    _user = user;
    _detailedSalons.clear();
    _favoriteIds.clear();
    _favorites.clear();
    _bookings.clear();
    _togglingFavorites.clear();
    notifyListeners();
    await bootstrap();
    await loadBookings();
    await loadFavorites();
  }

  /// Updates the signed-in account's name/phone through the API.
  Future<void> updateProfile({required String name, String? phone}) async {
    _user = await _auth.updateProfile(name: name, phone: phone);
    notifyListeners();
  }

  Future<void> uploadAvatar({
    required List<int> bytes,
    required String filename,
    String? contentType,
  }) async {
    _user = await _auth.uploadAvatar(
      bytes: bytes,
      filename: filename,
      contentType: contentType,
    );
    notifyListeners();
  }

  Future<void> removeAvatar() async {
    _user = await _auth.removeAvatar();
    notifyListeners();
  }

  /// Restores the session stored on this device at app start-up.
  Future<void> restoreSession() async {
    final user = await _auth.restoreSession();
    if (user == null) return;
    _sessionEpoch++;
    _user = user;
    notifyListeners();
    // Background loads: the authenticated UI must not wait on them.
    unawaited(loadBookings());
    unawaited(loadFavorites());
  }

  Future<PendingVerification> signUp(
    String name,
    String email,
    String password, {
    UserRole role = UserRole.client,
    VerificationChannel channel = VerificationChannel.email,
    String? phone,
    ProfessionalRegistration? professionalRegistration,
    String? planCode,
  }) async {
    final pending = await _auth.signUp(
      name: name,
      email: email,
      password: password,
      role: role,
      channel: channel,
      phone: phone,
      professionalRegistration: professionalRegistration,
      planCode: planCode,
    );
    if (pending.verifiedUser != null) {
      _user = pending.verifiedUser;
      _detailedSalons.clear();
      notifyListeners();
      await bootstrap();
      await loadBookings();
      await loadFavorites();
    }
    return pending;
  }

  Future<void> verifyEmail({
    required String email,
    required String code,
  }) async {
    _user = await _auth.verifyEmail(email: email, code: code);
    _detailedSalons.clear();
    notifyListeners();
    await bootstrap();
    await loadBookings();
    await loadFavorites();
  }

  Future<int> resendVerification(String email) =>
      _auth.resendVerification(email);

  Future<void> verifyPhone({
    required String phone,
    required String code,
  }) async {
    _user = await _auth.verifyPhone(phone: phone, code: code);
    _detailedSalons.clear();
    notifyListeners();
    await bootstrap();
    await loadBookings();
    await loadFavorites();
  }

  Future<int> resendPhoneVerification(String phone) =>
      _auth.resendPhoneVerification(phone);

  Future<int> requestPasswordReset(String email) =>
      _auth.requestPasswordReset(email);

  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    _user = await _auth.resetPassword(
      email: email,
      code: code,
      newPassword: newPassword,
    );
    _detailedSalons.clear();
    notifyListeners();
    await bootstrap();
    await loadBookings();
    await loadFavorites();
  }

  Future<void> signOut() async {
    // Clear the UI state immediately; the server call is best-effort and must
    // not leave the user staring at the signed-in screens.
    _sessionEpoch++;
    _user = null;
    _detailedSalons.clear();
    _favoriteIds.clear();
    _togglingFavorites.clear();
    _favorites.clear();
    _bookings.clear();
    _isLoadingFavorites = false;
    _isLoadingBookings = false;
    notifyListeners();
    await _auth.signOut();
  }

  /// Loads the signed-in client's favourite salons.
  Future<void> loadFavorites() async {
    if (_user == null || !apiClient.isAuthenticated) {
      _favoriteIds.clear();
      _favorites.clear();
      _isLoadingFavorites = false;
      notifyListeners();
      return;
    }
    final epoch = _sessionEpoch;
    final userId = _user!.id;
    _isLoadingFavorites = true;
    notifyListeners();
    try {
      final response = await apiClient.get(
        '/favorites',
        query: const {'limit': '50'},
        auth: true,
      );
      // Discard responses that belong to a signed-out / previous account.
      if (epoch != _sessionEpoch || _user?.id != userId) return;
      final data = response['data'];
      final items = <FavoriteSalon>[
        if (data is List)
          for (final item in data)
            if (item is Map<String, dynamic>) _favoriteFromJson(item),
      ];
      _favorites
        ..clear()
        ..addAll(items);
      _favoriteIds
        ..clear()
        ..addAll(items.map((favorite) => favorite.salon.id));
    } on ApiException {
      // Keep the current list; the page can be refreshed.
    } finally {
      if (epoch == _sessionEpoch && _user?.id == userId) {
        _isLoadingFavorites = false;
        notifyListeners();
      }
    }
  }

  /// Adds/removes a salon from favourites. Returns the new favourite state.
  Future<bool> toggleFavorite(Salon salon) async {
    if (_user == null || !apiClient.isAuthenticated) {
      throw const ApiException(
        'Connectez-vous pour enregistrer vos salons favoris.',
      );
    }
    // Serialize per salon: a fast double-tap must not POST twice and insert
    // duplicate cards.
    if (!_togglingFavorites.add(salon.id)) {
      return _favoriteIds.contains(salon.id);
    }
    final epoch = _sessionEpoch;
    try {
      final wasFavorite = _favoriteIds.contains(salon.id);
      if (wasFavorite) {
        await apiClient.delete('/salons/${salon.id}/favorite', auth: true);
        if (epoch != _sessionEpoch) return false;
        _favoriteIds.remove(salon.id);
        _favorites.removeWhere((favorite) => favorite.salon.id == salon.id);
      } else {
        await apiClient.post('/salons/${salon.id}/favorite', auth: true);
        if (epoch != _sessionEpoch) return false;
        _favoriteIds.add(salon.id);
        _favorites.removeWhere((favorite) => favorite.salon.id == salon.id);
        _favorites.insert(
          0,
          FavoriteSalon(
            salon: salon.copyWith(isFavorite: true),
            addedAt: DateTime.now(),
          ),
        );
      }
      notifyListeners();
      return !wasFavorite;
    } finally {
      _togglingFavorites.remove(salon.id);
    }
  }

  /// Loads the signed-in client's bookings. No-op when signed out.
  Future<void> loadBookings() async {
    if (_user == null || !apiClient.isAuthenticated) return;
    final epoch = _sessionEpoch;
    final userId = _user!.id;
    _isLoadingBookings = true;
    notifyListeners();
    try {
      final response = await apiClient.get(
        '/bookings/me',
        query: const {'limit': '50'},
        auth: true,
      );
      // Discard responses that belong to a signed-out / previous account.
      if (epoch != _sessionEpoch || _user?.id != userId) return;
      final items = response['data'];
      _bookings
        ..clear()
        ..addAll([
          if (items is List)
            for (final item in items)
              if (item is Map<String, dynamic>) _bookingFromJson(item),
        ]);
    } on ApiException {
      // Keep the list we already have; the page can be refreshed later.
    } finally {
      if (epoch == _sessionEpoch && _user?.id == userId) {
        _isLoadingBookings = false;
        notifyListeners();
      }
    }
  }

  /// Fetches the bookable slots for one day.
  Future<List<AvailabilitySlot>> availability({
    required String salonId,
    required String serviceId,
    String? professionalId,
    required String dateISO,
  }) async {
    final response = await apiClient.get(
      '/availability',
      query: {
        'salonId': salonId,
        'serviceId': serviceId,
        'date': dateISO,
        if (professionalId != null && professionalId.isNotEmpty)
          'professionalId': professionalId,
      },
    );
    final data = response['data'];
    final slots = data is Map ? data['slots'] : null;
    return [
      if (slots is List)
        for (final slot in slots)
          if (slot is Map<String, dynamic>)
            AvailabilitySlot(
              startAtIso: slot['startAt'] as String,
              label: slot['label'] as String? ?? '',
            ),
    ];
  }

  /// Creates the booking server-side and inserts it at the top of the list.
  Future<Booking> createBooking({
    required Salon salon,
    required Service service,
    Professional? professional,
    required String startAtIso,
  }) async {
    final response = await apiClient.post(
      '/bookings',
      auth: true,
      body: {
        'salonId': salon.id,
        'serviceId': service.id,
        'startAt': startAtIso,
        if (professional != null) 'professionalId': professional.id,
      },
    );
    final data = response['data'];
    final booking = data is Map<String, dynamic>
        ? _bookingFromJson(data)
        : Booking(
            id: 'b${DateTime.now().millisecondsSinceEpoch}',
            salon: salon,
            service: service,
            professional: professional,
            dateTime: DateTime.parse(startAtIso).toLocal(),
            status: BookingStatus.pending,
          );
    _bookings.insert(0, booking);
    notifyListeners();
    return booking;
  }

  /// Cancels a booking. The list keeps the booking with its new status.
  Future<void> cancelBooking(String id) async {
    await apiClient.patch('/bookings/$id/cancel', auth: true);
    final index = _bookings.indexWhere((booking) => booking.id == id);
    if (index >= 0) {
      final booking = _bookings[index];
      _bookings[index] = Booking(
        id: booking.id,
        salon: booking.salon,
        service: booking.service,
        professional: booking.professional,
        dateTime: booking.dateTime,
        status: BookingStatus.cancelled,
        originalPrice: booking.originalPrice,
        discountAmount: booking.discountAmount,
      );
      notifyListeners();
    }
  }

  FavoriteSalon _favoriteFromJson(Map<String, dynamic> json) {
    final salonJson = json['salon'] is Map ? json['salon'] as Map : const {};
    final cityJson = salonJson['city'] is Map
        ? salonJson['city'] as Map
        : const {};
    final audience = salonJson['audience'] as String? ?? 'ALL';
    final minPriceRaw = salonJson['minPrice'];

    final salon = Salon(
      id: salonJson['id'] as String? ?? '',
      name: salonJson['name'] as String? ?? '',
      city: cityJson['name'] as String? ?? '',
      district: salonJson['district'] as String? ?? '',
      coverUrl: salonJson['coverImage'] as String? ?? '',
      rating: _toDouble(salonJson['rating']),
      reviewCount: _toInt(salonJson['ratingCount']),
      categoryIds: const [],
      services: const [],
      professionals: const [],
      tags: [
        switch (audience) {
          'MEN' => 'Hommes',
          'WOMEN' => 'Femmes',
          _ => 'Mixte',
        },
      ],
      audience: audience,
      isFavorite: true,
      minPriceOverride: minPriceRaw == null ? null : _toDouble(minPriceRaw),
    );
    final addedAt =
        DateTime.tryParse(json['addedAt'] as String? ?? '') ?? DateTime.now();
    return FavoriteSalon(salon: salon, addedAt: addedAt);
  }

  Booking _bookingFromJson(Map<String, dynamic> json) {
    final salonJson = json['salon'] is Map ? json['salon'] as Map : const {};
    final serviceJson = json['service'] is Map
        ? json['service'] as Map
        : const {};
    final professionalJson = json['professional'] is Map
        ? json['professional'] as Map
        : null;
    final cityJson = salonJson['city'] is Map
        ? salonJson['city'] as Map
        : const {};

    return Booking(
      id: json['id'] as String,
      salon: Salon(
        id: salonJson['id'] as String? ?? '',
        name: salonJson['name'] as String? ?? '',
        city: cityJson['name'] as String? ?? '',
        district: '',
        coverUrl: salonJson['coverImage'] as String? ?? '',
        rating: 0,
        reviewCount: 0,
        categoryIds: const [],
        services: const [],
        professionals: const [],
        tags: const [],
      ),
      service: Service(
        id: serviceJson['id'] as String? ?? '',
        name: serviceJson['name'] as String? ?? '',
        price: _toDouble(json['totalPrice']),
        durationMin: _toInt(serviceJson['durationMinutes']),
        categoryId: '',
      ),
      professional: professionalJson == null
          ? null
          : Professional(
              id: professionalJson['id'] as String? ?? '',
              name: professionalJson['displayName'] as String? ?? '',
              role: 'Professionnel',
              rating: null,
            ),
      dateTime: DateTime.parse(json['startAt'] as String).toLocal(),
      status: _statusFromJson(json['status']),
      originalPrice: json['originalPrice'] == null
          ? null
          : _toDouble(json['originalPrice']),
      discountAmount: _toDouble(json['discountAmount']),
    );
  }

  static double _toDouble(Object? value) => switch (value) {
    final num number => number.toDouble(),
    final String text => double.tryParse(text) ?? 0,
    _ => 0,
  };

  static int _toInt(Object? value) => switch (value) {
    final num number => number.toInt(),
    final String text => int.tryParse(text) ?? 0,
    _ => 0,
  };

  static BookingStatus _statusFromJson(Object? value) => switch (value) {
    'CONFIRMED' => BookingStatus.confirmed,
    'COMPLETED' => BookingStatus.completed,
    'CANCELLED' || 'REJECTED' || 'NO_SHOW' => BookingStatus.cancelled,
    _ => BookingStatus.pending,
  };
}

AppState appState = AppState();
