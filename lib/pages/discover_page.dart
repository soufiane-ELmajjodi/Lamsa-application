import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';
import '../models/salon.dart';
import '../services/api_client.dart';
import '../state/app_state.dart';
import '../state/notifications_inbox.dart';
import '../theme/app_theme.dart';
import '../utils/geo.dart';
import '../widgets/city_picker.dart';
import '../widgets/rating_stars.dart';
import '../widgets/salon_image.dart';
import 'notifications_page.dart';
import 'salon_detail_page.dart';
import 'salons_page.dart';

/// Quick filters above the "Salons disponibles maintenant" list.
enum DiscoverQuickFilter {
  availableNow('Disponible maintenant', Icons.schedule_rounded),
  nearby('Près de vous', Icons.near_me_rounded),
  topRated('Meilleures notes', Icons.star_rounded);

  const DiscoverQuickFilter(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Sort orders offered by the advanced filter sheet.
enum DiscoverSort {
  recommended('Recommandés'),
  rating('Mieux notés'),
  priceAsc('Prix croissant'),
  priceDesc('Prix décroissant');

  const DiscoverSort(this.label);

  final String label;
}

/// Advanced filters applied to the discovery results.
class DiscoverFilters {
  const DiscoverFilters({
    this.minRating,
    this.maxPrice,
    this.sort = DiscoverSort.recommended,
  });

  final double? minRating;
  final double? maxPrice;
  final DiscoverSort sort;

  bool get isActive =>
      minRating != null || maxPrice != null || sort != DiscoverSort.recommended;

  int get activeCount =>
      (minRating != null ? 1 : 0) +
      (maxPrice != null ? 1 : 0) +
      (sort != DiscoverSort.recommended ? 1 : 0);

  DiscoverFilters copyWith({
    double? minRating,
    double? maxPrice,
    DiscoverSort? sort,
    bool clearMinRating = false,
    bool clearMaxPrice = false,
  }) {
    return DiscoverFilters(
      minRating: clearMinRating ? null : (minRating ?? this.minRating),
      maxPrice: clearMaxPrice ? null : (maxPrice ?? this.maxPrice),
      sort: sort ?? this.sort,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DiscoverFilters &&
      other.minRating == minRating &&
      other.maxPrice == maxPrice &&
      other.sort == sort;

  @override
  int get hashCode => Object.hash(minRating, maxPrice, sort);
}

/// One of the eight pastel category cards of the discovery page.
class DiscoverCategory {
  const DiscoverCategory({
    required this.id,
    required this.label,
    required this.icon,
    required this.background,
    required this.accent,
  });

  final String id;
  final String label;
  final IconData icon;

  /// Soft pastel used on the card in light mode.
  final Color background;

  /// Saturated companion for the icon and dark-mode tint.
  final Color accent;
}

const discoverCategories = <DiscoverCategory>[
  DiscoverCategory(
    id: 'coiffure-homme',
    label: 'Coiffure homme',
    icon: Icons.content_cut_rounded,
    background: Color(0xFFE4EDFB),
    accent: Color(0xFF3E6B9F),
  ),
  DiscoverCategory(
    id: 'coiffure-femme',
    label: 'Coiffure femme',
    icon: Icons.face_3_rounded,
    background: Color(0xFFFBE6EE),
    accent: Color(0xFFB0576F),
  ),
  DiscoverCategory(
    id: 'barbier',
    label: 'Barbier',
    icon: Icons.cut_rounded,
    background: Color(0xFFF1E8DA),
    accent: Color(0xFF8A6A3E),
  ),
  DiscoverCategory(
    id: 'spa-hammam',
    label: 'Spa & Hammam',
    icon: Icons.spa_rounded,
    background: Color(0xFFE1F0EC),
    accent: Color(0xFF3F7D6A),
  ),
  DiscoverCategory(
    id: 'beaute-esthetique',
    label: 'Beauté & Esthétique',
    icon: Icons.auto_awesome_rounded,
    background: Color(0xFFEFE8F8),
    accent: Color(0xFF7A5A9C),
  ),
  DiscoverCategory(
    id: 'onglerie',
    label: 'Onglerie',
    icon: Icons.brush_rounded,
    background: Color(0xFFFDEDE2),
    accent: Color(0xFFB2683F),
  ),
  DiscoverCategory(
    id: 'massage',
    label: 'Massage',
    icon: Icons.self_improvement_rounded,
    background: Color(0xFFE8F0E0),
    accent: Color(0xFF5E7D4F),
  ),
  DiscoverCategory(
    id: 'epilation',
    label: 'Épilation',
    icon: Icons.auto_fix_high_rounded,
    background: Color(0xFFF7F0DC),
    accent: Color(0xFF9A7B2E),
  ),
];

// ----------------------------------------------------------------- helpers
String _normalize(String value) {
  var text = value.toLowerCase();
  const replacements = <String, String>{
    'à': 'a',
    'â': 'a',
    'ä': 'a',
    'á': 'a',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'î': 'i',
    'ï': 'i',
    'í': 'i',
    'ô': 'o',
    'ö': 'o',
    'ó': 'o',
    'ù': 'u',
    'û': 'u',
    'ü': 'u',
    'ú': 'u',
    'ç': 'c',
    'œ': 'oe',
    '’': "'",
  };
  replacements.forEach((from, to) => text = text.replaceAll(from, to));
  return text;
}

bool _hasWord(Set<String> words, String haystack, String word) {
  if (word.contains(' ')) return ' $haystack '.contains(' $word ');
  return words.contains(word);
}

/// Whether [salon] belongs to one of the discovery categories.
bool salonMatchesDiscoverCategory(
  Salon salon,
  String categoryId,
  List<Category> allCategories,
) {
  final categoryNames = <String>{
    for (final category in allCategories)
      if (salon.categoryIds.contains(category.id) ||
          salon.services.any((s) => s.categoryId == category.id))
        _normalize(category.name),
  };
  final business = salon.businessCategories.map(_normalize).toSet();
  final text = _normalize(
    [
      salon.name,
      salon.district,
      salon.city,
      salon.description ?? '',
      ...salon.tags,
      ...salon.services.map((service) => service.name),
    ].join(' '),
  );
  final words = RegExp(r'[a-z0-9]+')
      .allMatches(text)
      .map((match) => match.group(0)!)
      .toSet();
  bool anyWord(String word) => _hasWord(words, text, word);
  bool anyCategoryNames(Iterable<String> needles) =>
      categoryNames.any((name) => needles.any(name.contains));

  switch (categoryId) {
    case 'coiffure-homme':
      return anyCategoryNames(['coupe', 'coiffure homme']) ||
          ((business.contains('hairdresser') || business.contains('barber')) &&
              salon.audience != 'WOMEN') ||
          anyWord('degrade') ||
          anyWord('fade') ||
          anyWord('coiffure homme') ||
          anyWord('coiffeur homme');
    case 'coiffure-femme':
      return anyCategoryNames(['coiffure femme', 'coloration']) ||
          (business.contains('hairdresser') && salon.audience == 'WOMEN') ||
          anyWord('brushing') ||
          anyWord('coloration') ||
          anyWord('balayage') ||
          anyWord('meches') ||
          anyWord('coiffure femme') ||
          anyWord('coiffeuse');
    case 'barbier':
      return anyCategoryNames(['barbe']) ||
          business.contains('barber') ||
          anyWord('barbier') ||
          anyWord('barber') ||
          anyWord('rasage') ||
          anyWord('barbe') ||
          anyWord('shave') ||
          anyWord('beard');
    case 'spa-hammam':
      return business.contains('spa') ||
          anyWord('spa') ||
          anyWord('hammam') ||
          anyWord('sauna');
    case 'beaute-esthetique':
      return anyCategoryNames(['soins visage', 'visage']) ||
          business.contains('beauty') ||
          business.contains('facial') ||
          business.contains('lashes_brows') ||
          anyWord('esthetique') ||
          anyWord('beaute') ||
          anyWord('visage') ||
          anyWord('maquillage') ||
          anyWord('soin') ||
          anyWord('soins') ||
          anyWord('cils') ||
          anyWord('sourcils');
    case 'onglerie':
      return anyCategoryNames(['onglerie']) ||
          business.contains('nails') ||
          anyWord('manucure') ||
          anyWord('pedicure') ||
          anyWord('ongle') ||
          anyWord('ongles') ||
          anyWord('nail') ||
          anyWord('vernis');
    case 'massage':
      return anyCategoryNames(['massage']) ||
          business.contains('massage') ||
          anyWord('massage') ||
          anyWord('massages');
    case 'epilation':
      return anyCategoryNames(['epilation']) ||
          anyWord('epilation') ||
          anyWord('wax') ||
          anyWord('cire');
  }
  return true;
}

bool _matchesQuery(Salon salon, String query) {
  final normalized = _normalize(query.trim());
  if (normalized.isEmpty) return true;
  final haystack = _normalize(
    [
      salon.name,
      salon.city,
      salon.district,
      salon.address,
      salon.description ?? '',
      ...salon.tags,
      ...salon.businessCategories,
      ...salon.services.map((service) => service.name),
    ].join(' '),
  );
  final terms = normalized.split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
  return terms.every(haystack.contains);
}

/// Distance between the user and [salon] in kilometres, when both positions
/// are known.
double? resolveSalonDistanceKm(
  Salon salon, {
  double? userLat,
  double? userLng,
}) {
  if (salon.distanceKm != null) return salon.distanceKm;
  if (userLat != null && userLng != null && salon.hasLocation) {
    return distanceKmBetween(
      userLat,
      userLng,
      salon.latitude!,
      salon.longitude!,
    );
  }
  return null;
}

String formatDistanceKm(double km) {
  final value = km < 10 ? km.toStringAsFixed(1) : km.round().toString();
  return '$value km';
}

OpeningHour? _todayHours(Salon salon, DateTime moment) {
  if (salon.hours.isEmpty) return null;
  // Dart: Monday = 1 … Sunday = 7. API: Sunday = 0 … Saturday = 6.
  final day = moment.weekday % 7;
  for (final hour in salon.hours) {
    if (hour.dayOfWeek == day) return hour;
  }
  return null;
}

bool _isWithin(OpeningHour hour, int minutes) {
  if (hour.isClosed) return false;
  if (hour.opensAtMinutes <= hour.closesAtMinutes) {
    return minutes >= hour.opensAtMinutes && minutes < hour.closesAtMinutes;
  }
  return minutes >= hour.opensAtMinutes || minutes < hour.closesAtMinutes;
}

/// A salon is available now when its schedule says it is open; before the
/// schedule detail is loaded, a bookable salon (services / price) counts.
bool isSalonAvailableNow(Salon salon, {DateTime? now}) {
  if (salon.hours.isNotEmpty) {
    final moment = now ?? DateTime.now();
    final today = _todayHours(salon, moment);
    if (today == null) return false;
    return _isWithin(today, moment.hour * 60 + moment.minute);
  }
  return salon.services.isNotEmpty ||
      salon.minPrice != null ||
      salon.minPriceOverride != null;
}

/// Hours / availability line shown on the discovery cards.
({bool? isOpen, String label}) salonAvailabilityLabel(
  Salon salon, {
  DateTime? now,
}) {
  if (salon.hours.isNotEmpty) {
    final moment = now ?? DateTime.now();
    final today = _todayHours(salon, moment);
    if (today == null || today.isClosed) return (isOpen: false, label: 'Fermé');
    final open = _isWithin(today, moment.hour * 60 + moment.minute);
    return (
      isOpen: open,
      label: open
          ? 'Ouvert · ${today.hoursLabel}'
          : 'Fermé · ${today.hoursLabel}',
    );
  }
  if (salon.openingHours.isNotEmpty) {
    return (isOpen: null, label: salon.openingHours);
  }
  final bookable =
      salon.services.isNotEmpty ||
      salon.minPrice != null ||
      salon.minPriceOverride != null;
  return (isOpen: null, label: bookable ? 'Disponible' : 'Voir les horaires');
}

/// "Coupe", "Coiffure femme"… label displayed on the discovery cards.
String salonCategoryLabelFor(Salon salon, List<Category> allCategories) {
  for (final category in allCategories) {
    if (salon.categoryIds.contains(category.id)) return category.name;
  }
  for (final service in salon.services) {
    for (final category in allCategories) {
      if (category.id == service.categoryId) return category.name;
    }
  }
  const businessLabels = <String, String>{
    'barber': 'Barbier',
    'hairdresser': 'Coiffure',
    'beauty': 'Beauté & Esthétique',
    'massage': 'Massage',
    'spa': 'Spa & Hammam',
    'facial': 'Soins visage',
    'nails': 'Onglerie',
    'lashes_brows': 'Beauté & Esthétique',
    'body': 'Soins du corps',
  };
  for (final key in salon.businessCategories) {
    final label = businessLabels[key];
    if (label != null) return label;
  }
  return 'Salon';
}

int _compareByRating(Salon a, Salon b) {
  final byRating = b.rating.compareTo(a.rating);
  if (byRating != 0) return byRating;
  final byReviews = b.reviewCount.compareTo(a.reviewCount);
  if (byReviews != 0) return byReviews;
  return a.name.toLowerCase().compareTo(b.name.toLowerCase());
}

int _compareByPriceAsc(Salon a, Salon b) {
  final pa = a.minPrice ?? double.infinity;
  final pb = b.minPrice ?? double.infinity;
  final byPrice = pa.compareTo(pb);
  return byPrice != 0 ? byPrice : _compareByRating(a, b);
}

int _compareByPriceDesc(Salon a, Salon b) {
  final pa = a.minPrice ?? -1;
  final pb = b.minPrice ?? -1;
  final byPrice = pb.compareTo(pa);
  return byPrice != 0 ? byPrice : _compareByRating(a, b);
}

/// Filters, searches and sorts the catalogue for the Découvrir page.
List<Salon> queryDiscoverSalons({
  required List<Salon> salons,
  required List<Category> allCategories,
  String query = '',
  String? categoryId,
  DiscoverFilters filters = const DiscoverFilters(),
  Set<DiscoverQuickFilter> quickFilters = const <DiscoverQuickFilter>{},
  String? city,
  AudienceFilter audience = AudienceFilter.all,
  double? userLat,
  double? userLng,
  DateTime? now,
}) {
  final results = <Salon>[];
  for (final salon in salons) {
    if (city != null && city.isNotEmpty && salon.city != city) continue;
    if (!salon.serves(audience.apiValue)) continue;
    if (!_matchesQuery(salon, query)) continue;
    if (categoryId != null &&
        !salonMatchesDiscoverCategory(salon, categoryId, allCategories)) {
      continue;
    }
    if (filters.minRating != null && salon.rating < filters.minRating!) {
      continue;
    }
    if (filters.maxPrice != null) {
      final price = salon.minPrice;
      if (price == null || price > filters.maxPrice!) continue;
    }
    if (quickFilters.contains(DiscoverQuickFilter.availableNow) &&
        !isSalonAvailableNow(salon, now: now)) {
      continue;
    }
    results.add(salon);
  }

  final explicitSort =
      filters.sort == DiscoverSort.priceAsc ||
      filters.sort == DiscoverSort.priceDesc;
  final nearby =
      !explicitSort &&
      quickFilters.contains(DiscoverQuickFilter.nearby) &&
      userLat != null &&
      userLng != null;
  final topRated =
      !explicitSort && quickFilters.contains(DiscoverQuickFilter.topRated);
  results.sort((a, b) {
    if (nearby) {
      final da = resolveSalonDistanceKm(a, userLat: userLat, userLng: userLng);
      final db = resolveSalonDistanceKm(b, userLat: userLat, userLng: userLng);
      if (da != null && db != null) {
        final byDistance = da.compareTo(db);
        if (byDistance != 0) return byDistance;
      } else if (da != null) {
        return -1;
      } else if (db != null) {
        return 1;
      }
      return _compareByRating(a, b);
    }
    if (topRated) return _compareByRating(a, b);
    return switch (filters.sort) {
      DiscoverSort.recommended || DiscoverSort.rating => _compareByRating(a, b),
      DiscoverSort.priceAsc => _compareByPriceAsc(a, b),
      DiscoverSort.priceDesc => _compareByPriceDesc(a, b),
    };
  });
  return results;
}

// -------------------------------------------------------------------- page
/// « Découvrir » — search-first discovery tab: localisation, categories,
/// promotional banner, top salons and salons available now. All data comes
/// from the existing Lamsa catalogue, favourites and location services.
class DiscoverPage extends StatefulWidget {
  const DiscoverPage({
    super.key,
    this.active = true,
    this.onOpenBookings,
    this.onOpenProfile,
  });

  /// True while the tab is visible (avoids detail requests when offstage).
  final bool active;
  final VoidCallback? onOpenBookings;
  final VoidCallback? onOpenProfile;

  @override
  State<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends State<DiscoverPage> {
  final _searchController = TextEditingController();
  final _availableSectionKey = GlobalKey();
  final _requestedDetails = <String>{};

  String _query = '';
  String? _categoryId;
  DiscoverFilters _filters = const DiscoverFilters();
  final Set<DiscoverQuickFilter> _quickFilters = {};
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    if (widget.active) _scheduleAutoLocate();
  }

  @override
  void didUpdateWidget(covariant DiscoverPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _scheduleAutoLocate();
  }

  void _scheduleAutoLocate() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      try {
        await appState.autoLocateIfPermitted();
      } catch (_) {
        // Location is optional; the city picker stays available.
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  List<Salon> _results() {
    return queryDiscoverSalons(
      salons: appState.salons,
      allCategories: appState.allCategories,
      query: _query,
      categoryId: _categoryId,
      filters: _filters,
      quickFilters: _quickFilters,
      city: appState.selectedCity,
      audience: appState.audience,
      userLat: appState.userLat,
      userLng: appState.userLng,
    );
  }

  /// Fetches the schedule of the visible salons once (best effort) so the
  /// cards can show real opening hours / "Ouvert" instead of a fallback.
  void _requestDetails(List<Salon> salons) {
    if (!widget.active) return;
    final ids = <String>[];
    for (final salon in salons) {
      if (salon.hours.isEmpty && _requestedDetails.add(salon.id)) {
        ids.add(salon.id);
      }
    }
    if (ids.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      for (final id in ids) {
        unawaited(appState.ensureSalonDetail(id));
      }
    });
  }

  Future<void> _openLocationSheet() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _LocationSheet(
        city: appState.selectedCity,
        hasLocation: appState.hasUserLocation,
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'locate') {
      await _locateMe();
    } else if (choice == 'city') {
      final picked = await showCityPicker(context, state: appState);
      if (picked != null) appState.selectCity(picked);
    }
  }

  Future<void> _locateMe() async {
    if (_locating) return;
    setState(() => _locating = true);
    final ok = await appState.locateUser();
    if (!mounted) return;
    setState(() => _locating = false);
    _showMessage(
      ok
          ? 'Position mise à jour.'
          : 'Localisation indisponible pour le moment.',
    );
  }

  Future<void> _toggleQuickFilter(DiscoverQuickFilter filter) async {
    if (filter == DiscoverQuickFilter.nearby &&
        !_quickFilters.contains(filter) &&
        !appState.hasUserLocation) {
      setState(() => _locating = true);
      final ok = await appState.locateUser();
      if (!mounted) return;
      setState(() => _locating = false);
      if (!ok) {
        _showMessage('Activez la localisation pour trier par distance.');
        return;
      }
    }
    setState(() {
      if (!_quickFilters.add(filter)) _quickFilters.remove(filter);
    });
  }

  Future<void> _openFilters() async {
    final result = await showModalBottomSheet<DiscoverFilters>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DiscoverFilterSheet(initial: _filters),
    );
    if (result != null) {
      setState(() {
        _filters = result;
        if (result.sort == DiscoverSort.priceAsc ||
            result.sort == DiscoverSort.priceDesc) {
          // An explicit price sort overrides the quick sort chips.
          _quickFilters.remove(DiscoverQuickFilter.topRated);
          _quickFilters.remove(DiscoverQuickFilter.nearby);
        }
      });
    }
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _categoryId = null;
      _filters = const DiscoverFilters();
      _quickFilters.clear();
    });
  }

  void _openAllSalons() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const SalonsPage()));
  }

  void _scrollToAvailable() {
    final target = _availableSectionKey.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _openSalon(Salon salon) async {
    final detailed = await appState.ensureSalonDetail(salon.id) ?? salon;
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SalonDetailPage(salon: detailed)),
    );
  }

  Future<void> _toggleFavorite(Salon salon) async {
    try {
      await appState.toggleFavorite(salon);
    } on ApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Action impossible pour le moment.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: appState,
          builder: (context, _) {
            final results = _results();
            final best = [...results]..sort(_compareByRating);
            final bestShown = best.take(6).toList();
            final availableShown = results.take(8).toList();
            _requestDetails([...bestShown.take(4), ...availableShown.take(4)]);

            final city = appState.selectedCity;
            final locationLabel = (city != null && city.isNotEmpty)
                ? city
                : appState.hasUserLocation
                ? 'Ma position'
                : 'Choisir une ville';

            return RefreshIndicator(
              color: palette.accent,
              onRefresh: appState.bootstrap,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.only(bottom: bottomInset + 122),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
                    child: _DiscoverHeader(
                      locationLabel: locationLabel,
                      locating: _locating,
                      onLocationTap: _openLocationSheet,
                      onBookings: widget.onOpenBookings,
                      onProfile: widget.onOpenProfile,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: _SearchRow(
                      controller: _searchController,
                      query: _query,
                      activeFilters: _filters.activeCount,
                      onChanged: (value) => setState(() => _query = value),
                      onClear: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                      onOpenFilters: _openFilters,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _CategoriesRail(
                    selectedId: _categoryId,
                    onTap: (category) => setState(() {
                      _categoryId = _categoryId == category.id
                          ? null
                          : category.id;
                    }),
                  ),
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: _PromoBanner(onTap: _scrollToAvailable),
                  ),
                  const SizedBox(height: 24),
                  _SectionHeader(
                    title: 'Les meilleurs salons près de vous',
                    actionLabel: 'Voir tout',
                    onAction: _openAllSalons,
                    actionKey: const ValueKey('discover-see-all'),
                  ),
                  const SizedBox(height: 12),
                  if (appState.isLoading && appState.salons.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 36),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (appState.salons.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: _EmptyResults(
                        message: 'Aucun salon disponible pour le moment.',
                      ),
                    )
                  else if (bestShown.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: _EmptyResults(
                        message: 'Aucun salon ne correspond à votre recherche.',
                        onReset: _resetFilters,
                      ),
                    )
                  else
                    _BestSalonsRail(
                      salons: bestShown,
                      allCategories: appState.allCategories,
                      isFavorite: appState.isFavorite,
                      onFavorite: _toggleFavorite,
                      onOpen: _openSalon,
                      userLat: appState.userLat,
                      userLng: appState.userLng,
                    ),
                  const SizedBox(height: 26),
                  Padding(
                    key: _availableSectionKey,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Salons disponibles maintenant',
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final filter in DiscoverQuickFilter.values)
                              _QuickFilterChip(
                                key: ValueKey('discover-quick-${filter.name}'),
                                filter: filter,
                                selected: _quickFilters.contains(filter),
                                loading:
                                    _locating &&
                                    filter == DiscoverQuickFilter.nearby,
                                onTap: () => _toggleQuickFilter(filter),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (availableShown.isEmpty && appState.salons.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: _EmptyResults(
                        message: 'Aucun salon ne correspond à votre recherche.',
                        onReset: _resetFilters,
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: _AvailableSalonsList(
                        salons: availableShown,
                        allCategories: appState.allCategories,
                        isFavorite: appState.isFavorite,
                        onFavorite: _toggleFavorite,
                        onOpen: _openSalon,
                        userLat: appState.userLat,
                        userLng: appState.userLng,
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ header
class _DiscoverHeader extends StatelessWidget {
  const _DiscoverHeader({
    required this.locationLabel,
    required this.locating,
    required this.onLocationTap,
    required this.onBookings,
    required this.onProfile,
  });

  final String locationLabel;
  final bool locating;
  final VoidCallback onLocationTap;
  final VoidCallback? onBookings;
  final VoidCallback? onProfile;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Row(
      children: [
        Expanded(
          child: Semantics(
            button: true,
            label: 'Localisation',
            child: Material(
              color: palette.surface,
              borderRadius: BorderRadius.circular(22),
              child: InkWell(
                key: const ValueKey('discover-location-button'),
                onTap: onLocationTap,
                borderRadius: BorderRadius.circular(22),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(8, 8, 10, 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: palette.border),
                    boxShadow: [
                      BoxShadow(
                        color: palette.shadow.withValues(alpha: 0.35),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: palette.accent.withValues(alpha: 0.13),
                        ),
                        alignment: Alignment.center,
                        child: locating
                            ? SizedBox(
                                width: 17,
                                height: 17,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: palette.accent,
                                ),
                              )
                            : Icon(
                                Icons.location_on_outlined,
                                color: palette.accent,
                                size: 20,
                              ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Localisation',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.muted,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.2,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              locationLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.ink,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: palette.muted,
                        size: 19,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        _CircleActionButton(
          key: const ValueKey('discover-action-bookings'),
          icon: Icons.calendar_month_outlined,
          label: 'Réservations',
          onTap: onBookings,
        ),
        const SizedBox(width: 6),
        _NotificationsAction(),
        const SizedBox(width: 6),
        _CircleActionButton(
          key: const ValueKey('discover-action-profile'),
          icon: Icons.person_outline_rounded,
          label: 'Profil',
          onTap: onProfile,
        ),
      ],
    );
  }
}

class _NotificationsAction extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: notificationsInbox,
      builder: (context, _) {
        final count = notificationsInbox.unreadCount;
        return _CircleActionButton(
          key: const ValueKey('discover-action-notifications'),
          icon: Icons.notifications_none_rounded,
          label: 'Notifications',
          badge: count,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const NotificationsPage()),
          ),
        );
      },
    );
  }
}

class _CircleActionButton extends StatelessWidget {
  const _CircleActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Tooltip(
      message: context.tr(label),
      child: Semantics(
        button: true,
        label: context.tr(label),
        child: Material(
          color: palette.surface,
          shape: CircleBorder(side: BorderSide(color: palette.border)),
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: 42,
              height: 42,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Center(child: Icon(icon, size: 19, color: palette.inkSoft)),
                  if (badge > 0)
                    Positioned(
                      top: -2,
                      right: -2,
                      child: Container(
                        constraints: const BoxConstraints(
                          minWidth: 17,
                          minHeight: 17,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: palette.accent,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: palette.surface,
                            width: 1.4,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          badge > 9 ? '9+' : '$badge',
                          style: TextStyle(
                            color: palette.onAccent,
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchRow extends StatelessWidget {
  const _SearchRow({
    required this.controller,
    required this.query,
    required this.activeFilters,
    required this.onChanged,
    required this.onClear,
    required this.onOpenFilters,
  });

  final TextEditingController controller;
  final String query;
  final int activeFilters;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final VoidCallback onOpenFilters;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final radius = BorderRadius.circular(22);
    return Row(
      children: [
        Expanded(
          child: TextField(
            key: const ValueKey('discover-search-field'),
            controller: controller,
            onChanged: onChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: context.tr('Rechercher un salon, une prestation...'),
              hintStyle: TextStyle(
                color: palette.muted,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
              prefixIcon: Icon(
                Icons.search_rounded,
                color: palette.goldDeep,
                size: 22,
              ),
              suffixIcon: query.isEmpty
                  ? null
                  : IconButton(
                      key: const ValueKey('discover-search-clear'),
                      tooltip: context.tr('Effacer'),
                      onPressed: onClear,
                      icon: Icon(
                        Icons.close_rounded,
                        size: 19,
                        color: palette.muted,
                      ),
                    ),
              filled: true,
              fillColor: palette.surface,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 16),
              border: OutlineInputBorder(
                borderRadius: radius,
                borderSide: BorderSide(color: palette.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: radius,
                borderSide: BorderSide(color: palette.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: radius,
                borderSide: BorderSide(color: palette.accent, width: 1.4),
              ),
            ),
            style: TextStyle(color: palette.ink, fontSize: 13.5),
          ),
        ),
        const SizedBox(width: 8),
        _FilterButton(activeCount: activeFilters, onTap: onOpenFilters),
      ],
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.activeCount, required this.onTap});

  final int activeCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final active = activeCount > 0;
    return Tooltip(
      message: context.tr('Filtres'),
      child: Semantics(
        button: true,
        label: context.tr('Filtres'),
        child: Material(
          color: active ? palette.accent : palette.surface,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            key: const ValueKey('discover-filter-button'),
            onTap: onTap,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: active ? palette.accent : palette.border,
                ),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Center(
                    child: Icon(
                      Icons.tune_rounded,
                      size: 20,
                      color: active ? palette.onAccent : palette.inkSoft,
                    ),
                  ),
                  if (active)
                    Positioned(
                      top: -5,
                      right: -5,
                      child: Container(
                        width: 19,
                        height: 19,
                        decoration: BoxDecoration(
                          color: palette.ink,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: palette.surface,
                            width: 1.4,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '$activeCount',
                          style: TextStyle(
                            color: palette.surface,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------------------- categories
class _CategoriesRail extends StatelessWidget {
  const _CategoriesRail({required this.selectedId, required this.onTap});

  final String? selectedId;
  final ValueChanged<DiscoverCategory> onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 110,
      child: ListView.separated(
        key: const ValueKey('discover-categories-rail'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        itemCount: discoverCategories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final category = discoverCategories[index];
          return _DiscoverCategoryCard(
            category: category,
            selected: selectedId == category.id,
            onTap: () => onTap(category),
          );
        },
      ),
    );
  }
}

class _DiscoverCategoryCard extends StatelessWidget {
  const _DiscoverCategoryCard({
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final DiscoverCategory category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final background = palette.isDark
        ? Color.alphaBlend(
            category.accent.withValues(alpha: 0.2),
            palette.surface,
          )
        : category.background;
    return Semantics(
      button: true,
      selected: selected,
      label: context.tr(category.label),
      child: GestureDetector(
        key: ValueKey('discover-category-${category.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          width: 104,
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
          decoration: BoxDecoration(
            color: selected ? category.accent : background,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: selected
                  ? category.accent
                  : palette.border.withValues(alpha: 0.7),
              width: selected ? 1.4 : 0.9,
            ),
            boxShadow: [
              BoxShadow(
                color: selected
                    ? category.accent.withValues(alpha: 0.28)
                    : palette.shadow.withValues(alpha: 0.12),
                blurRadius: selected ? 18 : 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected
                      ? Colors.white.withValues(alpha: 0.22)
                      : Colors.white.withValues(
                          alpha: palette.isDark ? 0.1 : 0.72,
                        ),
                ),
                alignment: Alignment.center,
                child: Icon(
                  category.icon,
                  size: 20,
                  color: selected ? Colors.white : category.accent,
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Center(
                  child: Text(
                    category.label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? Colors.white : palette.ink,
                      fontSize: 10.8,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                      letterSpacing: -0.1,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ banner
class _PromoBanner extends StatelessWidget {
  const _PromoBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final accent = palette.accent;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF181614), Color(0xFF27231D)],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -46,
            top: -58,
            child: Container(
              width: 190,
              height: 190,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    accent.withValues(alpha: 0.6),
                    accent.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            right: 42,
            bottom: 14,
            child: Transform.rotate(
              angle: -0.35,
              child: Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.1),
                    width: 1.2,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 18, 20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              'BONS PLANS LAMSA',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: accent,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.6,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Prenez soin de vous, à prix doux.',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20.5,
                          fontWeight: FontWeight.w800,
                          height: 1.16,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        'Découvrez les salons et offres sélectionnés près de chez vous.',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.72),
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Semantics(
                  button: true,
                  label: 'Découvrir les offres',
                  child: Material(
                    color: accent,
                    shape: const CircleBorder(),
                    child: InkWell(
                      key: const ValueKey('discover-promo-arrow'),
                      onTap: onTap,
                      customBorder: const CircleBorder(),
                      child: SizedBox(
                        width: 52,
                        height: 52,
                        child: Icon(
                          Icons.arrow_forward_rounded,
                          color: palette.onAccent,
                          size: 24,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------- section header
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    this.actionLabel,
    this.onAction,
    this.actionKey,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Key? actionKey;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              key: actionKey,
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: palette.accentDeep,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(actionLabel!),
                  const SizedBox(width: 1),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: palette.accentDeep,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------- favorites
class _FavoriteHeart extends StatelessWidget {
  const _FavoriteHeart({super.key, required this.active, required this.onTap});

  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      label: active ? 'Retirer des favoris' : 'Ajouter aux favoris',
      child: Material(
        color: Colors.white.withValues(alpha: 0.93),
        shape: const CircleBorder(),
        elevation: 0,
        shadowColor: Colors.black26,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 38,
            height: 38,
            child: Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                transitionBuilder: (child, animation) =>
                    ScaleTransition(scale: animation, child: child),
                child: Icon(
                  active
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  key: ValueKey(active),
                  size: 19,
                  color: active
                      ? const Color(0xFFD2556F)
                      : const Color(0xFF2B2723),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------------- best salons rail
class _BestSalonsRail extends StatelessWidget {
  const _BestSalonsRail({
    required this.salons,
    required this.allCategories,
    required this.isFavorite,
    required this.onFavorite,
    required this.onOpen,
    this.userLat,
    this.userLng,
  });

  final List<Salon> salons;
  final List<Category> allCategories;
  final bool Function(String salonId) isFavorite;
  final ValueChanged<Salon> onFavorite;
  final ValueChanged<Salon> onOpen;
  final double? userLat;
  final double? userLng;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final cardWidth = math.min(272.0, math.max(238.0, screenWidth * 0.72));
    return SizedBox(
      height: 248,
      child: ListView.separated(
        key: const ValueKey('discover-best-rail'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        itemCount: salons.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final salon = salons[index];
          return _BestSalonCard(
            key: ValueKey('discover-best-card-${salon.id}'),
            salon: salon,
            width: cardWidth,
            categoryLabel: salonCategoryLabelFor(salon, allCategories),
            distanceKm: resolveSalonDistanceKm(
              salon,
              userLat: userLat,
              userLng: userLng,
            ),
            favorite: isFavorite(salon.id),
            onFavorite: () => onFavorite(salon),
            onTap: () => onOpen(salon),
          );
        },
      ),
    );
  }
}

class _BestSalonCard extends StatelessWidget {
  const _BestSalonCard({
    super.key,
    required this.salon,
    required this.width,
    required this.categoryLabel,
    required this.distanceKm,
    required this.favorite,
    required this.onFavorite,
    required this.onTap,
  });

  final Salon salon;
  final double width;
  final String categoryLabel;
  final double? distanceKm;
  final bool favorite;
  final VoidCallback onFavorite;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final availability = salonAvailabilityLabel(salon);
    final statusColor = switch (availability.isOpen) {
      true => palette.success,
      false => palette.danger,
      null => palette.accent,
    };
    return SizedBox(
      width: width,
      height: 248,
      child: Material(
        color: palette.surface,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: palette.border.withValues(alpha: 0.8)),
              boxShadow: [
                BoxShadow(
                  color: palette.shadow.withValues(alpha: 0.35),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 126,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      SalonImage(url: salon.coverUrl),
                      const Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0x14000000), Color(0x00000000)],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 10,
                        right: 10,
                        child: _FavoriteHeart(
                          key: ValueKey('discover-favorite-${salon.id}'),
                          active: favorite,
                          onTap: onFavorite,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          salon.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                height: 1.2,
                              ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          categoryLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.muted,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            RatingStars(
                              rating: salon.rating,
                              reviewCount: salon.reviewCount,
                              size: 12,
                            ),
                            const Spacer(),
                            if (distanceKm != null)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.near_me_rounded,
                                    size: 12,
                                    color: palette.accentDeep,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    formatDistanceKm(distanceKm!),
                                    style: TextStyle(
                                      color: palette.inkSoft,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              )
                            else
                              Flexible(
                                child: Text(
                                  salon.city,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: palette.muted,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const Spacer(),
                        Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: statusColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                availability.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.muted,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------- quick filters
class _QuickFilterChip extends StatelessWidget {
  const _QuickFilterChip({
    super.key,
    required this.filter,
    required this.selected,
    required this.onTap,
    this.loading = false,
  });

  final DiscoverQuickFilter filter;
  final bool selected;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: context.tr(filter.label),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? palette.accent : palette.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? palette.accent : palette.border,
              width: selected ? 1.2 : 1,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: palette.accent.withValues(alpha: 0.25),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (loading)
                SizedBox(
                  width: 13,
                  height: 13,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.8,
                    color: selected ? palette.onAccent : palette.accent,
                  ),
                )
              else
                Icon(
                  filter.icon,
                  size: 14,
                  color: selected ? palette.onAccent : palette.accentDeep,
                ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  filter.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? palette.onAccent : palette.inkSoft,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------------- available cards
class _AvailableSalonsList extends StatelessWidget {
  const _AvailableSalonsList({
    required this.salons,
    required this.allCategories,
    required this.isFavorite,
    required this.onFavorite,
    required this.onOpen,
    this.userLat,
    this.userLng,
  });

  final List<Salon> salons;
  final List<Category> allCategories;
  final bool Function(String salonId) isFavorite;
  final ValueChanged<Salon> onFavorite;
  final ValueChanged<Salon> onOpen;
  final double? userLat;
  final double? userLng;

  @override
  Widget build(BuildContext context) {
    Widget card(Salon salon) => _AvailableSalonCard(
      key: ValueKey('discover-available-card-${salon.id}'),
      salon: salon,
      categoryLabel: salonCategoryLabelFor(salon, allCategories),
      distanceKm: resolveSalonDistanceKm(
        salon,
        userLat: userLat,
        userLng: userLng,
      ),
      favorite: isFavorite(salon.id),
      onFavorite: () => onFavorite(salon),
      onTap: () => onOpen(salon),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 760) {
          final cardWidth = (constraints.maxWidth - 16) / 2;
          return Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              for (final salon in salons)
                SizedBox(width: cardWidth, child: card(salon)),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < salons.length; i++) ...[
              if (i > 0) const SizedBox(height: 16),
              card(salons[i]),
            ],
          ],
        );
      },
    );
  }
}

class _AvailableSalonCard extends StatelessWidget {
  const _AvailableSalonCard({
    super.key,
    required this.salon,
    required this.categoryLabel,
    required this.distanceKm,
    required this.favorite,
    required this.onFavorite,
    required this.onTap,
  });

  final Salon salon;
  final String categoryLabel;
  final double? distanceKm;
  final bool favorite;
  final VoidCallback onFavorite;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final availability = salonAvailabilityLabel(salon);
    final statusColor = switch (availability.isOpen) {
      true => const Color(0xFF8FD3A8),
      false => const Color(0xFFF0A0A0),
      null => const Color(0xFFE6D3A7),
    };
    final place = [
      salon.district,
      salon.city,
    ].where((part) => part.isNotEmpty).join(', ');
    final minPrice = salon.minPrice;
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(26),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: palette.border.withValues(alpha: 0.85)),
            boxShadow: [
              BoxShadow(
                color: palette.shadow.withValues(alpha: 0.35),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 188,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    SalonImage(url: salon.coverUrl),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x1F000000),
                            Color(0x00000000),
                            Color(0x33000000),
                            Color(0xC7000000),
                          ],
                          stops: [0, 0.35, 0.62, 1],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 12,
                      left: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.42),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.18),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: statusColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              availability.label,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 12,
                      right: 12,
                      child: _FavoriteHeart(
                        key: ValueKey('discover-favorite-${salon.id}'),
                        active: favorite,
                        onTap: onFavorite,
                      ),
                    ),
                    Positioned(
                      left: 14,
                      right: 14,
                      bottom: 12,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.22),
                              ),
                            ),
                            child: Text(
                              categoryLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            salon.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                color: Color(0xFFF2CB6B),
                                size: 16,
                              ),
                              const SizedBox(width: 4),
                              if (salon.reviewCount > 0) ...[
                                Text(
                                  salon.rating.toStringAsFixed(1),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  '(${salon.reviewCount})',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.7),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ] else
                                Text(
                                  'Nouveau',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.85),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              const Spacer(),
                              if (distanceKm != null)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.near_me_rounded,
                                      color: Colors.white70,
                                      size: 13,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      formatDistanceKm(distanceKm!),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 14,
                          color: palette.muted,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            place,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.muted,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (minPrice != null) ...[
                          const SizedBox(width: 8),
                          Text(
                            'Dès ${minPrice.round()} DH',
                            style: TextStyle(
                              color: palette.accentDeep,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _InfoPill(
                            icon: Icons.schedule_rounded,
                            label: availability.label,
                          ),
                        ),
                        if (salon.services.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: _InfoPill(
                              icon: Icons.auto_awesome_rounded,
                              label: salon.services.first.name,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: palette.surfaceAlt.withValues(alpha: palette.isDark ? 0.8 : 0.7),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: palette.accentDeep),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.inkSoft,
                fontSize: 10.8,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------- empty state
class _EmptyResults extends StatelessWidget {
  const _EmptyResults({required this.message, this.onReset});

  final String message;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.search_off_rounded, size: 28, color: palette.muted),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.muted,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
          if (onReset != null) ...[
            const SizedBox(height: 8),
            TextButton(
              key: const ValueKey('discover-reset-filters'),
              onPressed: onReset,
              child: const Text('Réinitialiser'),
            ),
          ],
        ],
      ),
    );
  }
}

// ----------------------------------------------------------- location sheet
class _LocationSheet extends StatelessWidget {
  const _LocationSheet({required this.city, required this.hasLocation});

  final String? city;
  final bool hasLocation;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Localisation',
                style: text.headlineSmall?.copyWith(fontSize: 22),
              ),
              const SizedBox(height: 4),
              Text(
                city ?? (hasLocation ? 'Ma position' : 'Choisir une ville'),
                style: text.bodySmall?.copyWith(color: palette.muted),
              ),
              const SizedBox(height: 16),
              _LocationOption(
                key: const ValueKey('discover-locate-me'),
                icon: Icons.my_location_rounded,
                title: 'Me localiser',
                subtitle: 'Utiliser votre position actuelle',
                onTap: () => Navigator.of(context).pop('locate'),
              ),
              const SizedBox(height: 10),
              _LocationOption(
                key: const ValueKey('discover-choose-city'),
                icon: Icons.location_city_outlined,
                title: 'Choisir une ville',
                subtitle: 'Parmi les villes du Maroc',
                onTap: () => Navigator.of(context).pop('city'),
              ),
              const SizedBox(height: 4),
            ],
          ),
        ),
      ),
    );
  }
}

class _LocationOption extends StatelessWidget {
  const _LocationOption({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Material(
      color: palette.surfaceAlt.withValues(alpha: palette.isDark ? 0.75 : 0.6),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.accent.withValues(alpha: 0.14),
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 19, color: palette.accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: palette.ink,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      style: TextStyle(color: palette.muted, fontSize: 11),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: palette.muted, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ filter sheet
class _DiscoverFilterSheet extends StatefulWidget {
  const _DiscoverFilterSheet({required this.initial});

  final DiscoverFilters initial;

  @override
  State<_DiscoverFilterSheet> createState() => _DiscoverFilterSheetState();
}

class _DiscoverFilterSheetState extends State<_DiscoverFilterSheet> {
  late DiscoverFilters _draft;

  @override
  void initState() {
    super.initState();
    _draft = widget.initial;
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.86,
      ),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Filtres',
                      style: text.headlineSmall?.copyWith(fontSize: 22),
                    ),
                  ),
                  TextButton(
                    key: const ValueKey('discover-filter-reset'),
                    onPressed: () =>
                        setState(() => _draft = const DiscoverFilters()),
                    child: const Text('Réinitialiser'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _FilterGroup(
                title: 'Note minimale',
                children: [
                  _FilterOption(
                    key: const ValueKey('filter-rating-all'),
                    label: 'Tous',
                    selected: _draft.minRating == null,
                    onTap: () => setState(
                      () => _draft = _draft.copyWith(clearMinRating: true),
                    ),
                  ),
                  for (final rating in const [3.0, 4.0, 4.5])
                    _FilterOption(
                      key: ValueKey('filter-rating-$rating'),
                      label:
                          '${rating.toStringAsFixed(rating == 4.5 ? 1 : 0).replaceAll('.', ',')}★ +',
                      selected: _draft.minRating == rating,
                      onTap: () => setState(
                        () => _draft = _draft.copyWith(minRating: rating),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              _FilterGroup(
                title: 'Prix maximum',
                children: [
                  _FilterOption(
                    key: const ValueKey('filter-price-all'),
                    label: 'Tous',
                    selected: _draft.maxPrice == null,
                    onTap: () => setState(
                      () => _draft = _draft.copyWith(clearMaxPrice: true),
                    ),
                  ),
                  for (final price in const [100.0, 200.0, 300.0, 500.0])
                    _FilterOption(
                      key: ValueKey('filter-price-${price.round()}'),
                      label: '≤ ${price.round()} DH',
                      selected: _draft.maxPrice == price,
                      onTap: () => setState(
                        () => _draft = _draft.copyWith(maxPrice: price),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              _FilterGroup(
                title: 'Trier par',
                children: [
                  for (final sort in DiscoverSort.values)
                    _FilterOption(
                      key: ValueKey('filter-sort-${sort.name}'),
                      label: sort.label,
                      selected: _draft.sort == sort,
                      onTap: () =>
                          setState(() => _draft = _draft.copyWith(sort: sort)),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              FilledButton(
                key: const ValueKey('discover-filter-apply'),
                onPressed: () => Navigator.of(context).pop(_draft),
                child: const Text('Appliquer'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterGroup extends StatelessWidget {
  const _FilterGroup({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: palette.ink,
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: children),
      ],
    );
  }
}

class _FilterOption extends StatelessWidget {
  const _FilterOption({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? palette.accent : palette.surfaceAlt,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? palette.accent : palette.border,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? palette.onAccent : palette.inkSoft,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}
