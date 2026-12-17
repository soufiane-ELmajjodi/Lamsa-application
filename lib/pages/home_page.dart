import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';

import '../models/salon.dart';
import '../state/app_state.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';
import '../utils/geo.dart';
import '../widgets/app_logo.dart';
import '../widgets/category_card.dart';
import '../widgets/city_picker.dart';
import '../widgets/premium_widgets.dart';
import '../widgets/salon_card.dart';
import '../widgets/section_header.dart';
import 'auth/login_page.dart';
import 'auth/register_page.dart';
import 'booking/booking_flow.dart';
import 'salon_detail_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.onOpenSearch, this.onOpenProfile});

  final VoidCallback? onOpenSearch;
  final VoidCallback? onOpenProfile;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (appState.topProfessionals.isEmpty) appState.loadTopProfessionals();
      // Returning clients who already granted location get their city restored
      // so the home page is scoped to their city without another prompt.
      appState.autoLocateIfPermitted();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        if (appState.isLoading && appState.salons.isEmpty) {
          return const _HomeSkeleton();
        }
        if (appState.loadError != null && appState.salons.isEmpty) {
          return _buildLoadError(context);
        }
        if (!appState.isLoading && appState.salons.isEmpty) {
          return _buildEmptyHome(context);
        }
        return _buildHome(context);
      },
    );
  }

  Widget _buildHome(BuildContext context) {
    final palette = AppPalette.of(context);
    final canBook = appState.canBook;
    // Once a city is known (picker or GPS), the whole home page is scoped to
    // it — the sections below are "near the client", not a national feed.
    final salons = appState.salons.where(_inSelectedCity).toList();
    final featured = _featuredSalons(salons);
    final nearby = _nearbySalons();
    final services = appState.serviceOffers
        .where((offer) => _inSelectedCity(offer.salon))
        .toList();
    final offers = _offers(salons);
    final professionals = appState.topProfessionals.where((professional) {
      final salon = appState.salonById(professional.salonId);
      return salon == null || _inSelectedCity(salon);
    }).toList();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ContentWidth(
          max: 1180,
          child: RefreshIndicator(
            onRefresh: () async {
              await appState.retry();
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
              children: [
                _buildHeader(context),
                const SizedBox(height: 22),
                _buildLocationRow(context),
                const SizedBox(height: 14),
                PremiumSearchBar(onTap: widget.onOpenSearch ?? () {}),
                const SizedBox(height: 22),
                PromoBanner(
                  imageAsset: 'assets/images/salon.jpg',
                  eyebrow: 'L’ART DU SOIN',
                  title: 'Votre rituel beauté\ncommence ici',
                  subtitle: 'Des adresses choisies, des experts passionnés.',
                  actionLabel: 'Explorer les salons',
                  onTap: widget.onOpenSearch ?? () {},
                ),
                const SizedBox(height: 22),
                AudienceTabs(
                  value: appState.audience,
                  onChanged: appState.selectAudience,
                ),
                const SizedBox(height: 26),
                if (appState.selectedCity != null) ...[
                  _buildDiscoverySections(context),
                  const SizedBox(height: 28),
                ],
                if (appState.categories.isNotEmpty) ...[
                  _buildServicesSection(context),
                  const SizedBox(height: 28),
                ],
                if (services.isNotEmpty && canBook) ...[
                  SectionHeader(
                    eyebrow: 'PRESTATIONS',
                    title: 'À réserver maintenant',
                    subtitle: 'Les prestations des adresses disponibles.',
                    onSeeAll: widget.onOpenSearch,
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 176,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: services.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final offer = services[index];
                        return ServiceOfferCard(
                          offer: offer,
                          onTap: () => startBookingFlow(
                            context,
                            offer.salon,
                            service: offer.service,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 28),
                ],
                if (featured.isNotEmpty) ...[
                  SectionHeader(
                    eyebrow: 'SÉLECTION LAMSA',
                    title: 'Adresses en vedette',
                    subtitle: 'Nos coups de cœur du moment.',
                    onSeeAll: widget.onOpenSearch,
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 384,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: featured.length.clamp(0, 5),
                      separatorBuilder: (_, _) => const SizedBox(width: 14),
                      itemBuilder: (context, index) {
                        final salon = featured[index];
                        final tag = 'home-featured-${salon.id}';
                        return SizedBox(
                          width: 310,
                          child: SalonCard(
                            salon: salon,
                            heroTag: tag,
                            isFavorite: appState.isFavorite(salon.id),
                            onFavorite: () => _toggleFavorite(salon),
                            onTap: () => _openSalon(context, salon, tag),
                            onBook: canBook
                                ? () => startBookingFlow(context, salon)
                                : null,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 28),
                ],
                if (professionals.isNotEmpty) ...[
                  SectionHeader(
                    eyebrow: 'EXPERTS',
                    title: 'Top professionnels',
                    subtitle: 'Les équipes des adresses les mieux notées.',
                    onSeeAll: widget.onOpenSearch,
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 176,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: professionals.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final professional = professionals[index];
                        return TopProfessionalCard(
                          professional: professional,
                          onTap: () {
                            final salon = appState.salonById(
                              professional.salonId,
                            );
                            if (salon != null) {
                              _openSalon(
                                context,
                                salon,
                                'top-pro-${professional.id}',
                              );
                            }
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 28),
                ],
                if (offers.isNotEmpty) ...[
                  SectionHeader(
                    eyebrow: 'BONS PLANS',
                    title: 'À petits prix',
                    subtitle: 'La beauté accessible, sans compromis.',
                    onSeeAll: widget.onOpenSearch,
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 148,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: offers.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final salon = offers[index];
                        final tag = 'home-offer-${salon.id}';
                        return SizedBox(
                          width: 320,
                          child: SalonCard(
                            salon: salon,
                            compact: true,
                            heroTag: tag,
                            isFavorite: appState.isFavorite(salon.id),
                            onFavorite: () => _toggleFavorite(salon),
                            onTap: () => _openSalon(context, salon, tag),
                            onBook: canBook
                                ? () => startBookingFlow(context, salon)
                                : null,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 28),
                ],
                if (nearby.isNotEmpty &&
                    (appState.hasUserLocation ||
                        appState.selectedCity != null)) ...[
                  SectionHeader(
                    eyebrow: 'PRÈS DE VOUS',
                    title: 'Autour de ${appState.selectedCity ?? 'vous'}',
                    subtitle: appState.hasUserLocation
                        ? 'Triés par distance réelle.'
                        : 'Activez votre position pour affiner.',
                    onSeeAll: widget.onOpenSearch,
                  ),
                  const SizedBox(height: 14),
                  for (final salon in nearby.take(6)) ...[
                    SalonCard(
                      salon: salon,
                      compact: true,
                      wide: AppLayout.isWide(context),
                      isFavorite: appState.isFavorite(salon.id),
                      distanceOverride: _distanceFor(salon),
                      onFavorite: () => _toggleFavorite(salon),
                      onTap: () =>
                          _openSalon(context, salon, 'home-nearby-${salon.id}'),
                      onBook: canBook
                          ? () => startBookingFlow(context, salon)
                          : null,
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    'LAMSA · L’excellence beauté au Maroc',
                    style: TextStyle(
                      color: palette.muted,
                      fontSize: 10,
                      letterSpacing: 1.2,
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

  /// The three city-scoped discovery rails requested for the home page:
  /// men's barbers, women's hairdressing and massage. Only validated
  /// (APPROVED) salons appear; Google-imported fiches show up here once an
  /// admin approves them.
  static const _discoverySections =
      <({String title, String categoryName, String audience, String subtitle})>[
        (
          title: 'Barbiers homme',
          categoryName: 'Barbe',
          audience: 'MEN',
          subtitle: 'Coupes, barbe et rasage pour hommes.',
        ),
        (
          title: 'Coiffure femme',
          categoryName: 'Coiffure femme',
          audience: 'WOMEN',
          subtitle: 'Brushing, couleur et coiffage.',
        ),
        (
          title: 'Massage & bien-être',
          categoryName: 'Massage',
          audience: 'ALL',
          subtitle: 'Détente, soins et spa.',
        ),
      ];

  Widget _buildDiscoverySections(BuildContext context) {
    final city = appState.selectedCity;
    if (city == null) return const SizedBox.shrink();

    final blocks = <Widget>[];
    for (final section in _discoverySections) {
      // Respect the Men/Women selector: a women-only view should not lead
      // with a men's barber rail (massage stays visible in every view).
      if (appState.audience != AudienceFilter.all &&
          section.audience != 'ALL' &&
          section.audience != appState.audience.apiValue) {
        continue;
      }
      final salons = _sectionSalons(section.categoryName, section.audience);
      if (salons.isEmpty) continue;
      final category = _categoryByName(section.categoryName);
      blocks.add(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              eyebrow: 'À ${city.toUpperCase()}',
              title: section.title,
              subtitle: section.subtitle,
              onSeeAll: category == null
                  ? widget.onOpenSearch
                  : () {
                      appState.selectCategory(category.id);
                      widget.onOpenSearch?.call();
                    },
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 148,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: salons.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final salon = salons[index];
                  final tag = 'home-${section.categoryName}-${salon.id}';
                  return SizedBox(
                    width: 320,
                    child: SalonCard(
                      salon: salon,
                      compact: true,
                      heroTag: tag,
                      isFavorite: appState.isFavorite(salon.id),
                      distanceOverride: _distanceFor(salon),
                      onFavorite: () => _toggleFavorite(salon),
                      onTap: () => _openSalon(context, salon, tag),
                      onBook: !appState.canBook
                          ? null
                          : salon.isBookable
                          ? () => startBookingFlow(context, salon)
                          : () => _openSalon(context, salon, tag),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 28),
          ],
        ),
      );
    }

    if (blocks.isEmpty) return _buildDiscoveryEmpty(context, city);
    return Column(children: blocks);
  }

  Widget _buildDiscoveryEmpty(BuildContext context, String city) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        border: Border.all(color: palette.border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(Icons.travel_explore_rounded, color: palette.goldDeep, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Aucune adresse validée à $city pour ces services pour '
              'l’instant. Nous vérifions chaque établissement avant publication.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: palette.inkSoft, fontSize: 12, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  List<Salon> _sectionSalons(String categoryName, String audience) {
    final category = _categoryByName(categoryName);
    final businessKey = Salon.businessKeyForCategoryName(categoryName);
    final list = appState.salons.where((salon) {
      if (!salon.isActive) return false;
      if (salon.city != appState.selectedCity) return false;
      if (audience != 'ALL' && !salon.serves(audience)) return false;
      if (category != null) return salon.offersCategory(category);
      return businessKey != null &&
          salon.businessCategories.contains(businessKey);
    }).toList();

    double sortRating(Salon salon) =>
        salon.reviewCount > 0 ? salon.rating : (salon.googleRating ?? 0);

    list.sort((a, b) {
      final byRating = sortRating(b).compareTo(sortRating(a));
      if (byRating != 0) return byRating;
      return b.reviewCount.compareTo(a.reviewCount);
    });
    return list;
  }

  Category? _categoryByName(String name) {
    for (final category in appState.allCategories) {
      if (category.name == name) return category;
    }
    return null;
  }

  /// Every service type the app covers, laid out as a responsive grid so the
  /// whole catalogue is visible without horizontal scrolling.
  Widget _buildServicesSection(BuildContext context) {
    final categories = appState.categories;
    if (categories.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          eyebrow: 'NOS SERVICES',
          title: 'Tous les services',
          subtitle: 'Barbier, massage, beauté et bien-être.',
          onSeeAll: widget.onOpenSearch,
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900
                ? 4
                : constraints.maxWidth >= 560
                ? 3
                : 2;
            const gap = 12.0;
            final cardWidth =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final category in categories)
                  SizedBox(
                    width: cardWidth,
                    height: 84,
                    child: CategoryCard(
                      category: category,
                      width: cardWidth,
                      compact: true,
                      selected: appState.selectedCategoryId == category.id,
                      onTap: () {
                        appState.selectCategory(category.id);
                        widget.onOpenSearch?.call();
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildEmptyHome(BuildContext context) {
    final palette = AppPalette.of(context);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ContentWidth(
          max: 1180,
          child: RefreshIndicator(
            onRefresh: appState.retry,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
              children: [
                _buildHeader(context),
                const SizedBox(height: 18),
                _buildLocationRow(context),
                if (appState.categories.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  _buildServicesSection(context),
                ],
                const SizedBox(height: 28),
                NoProfessionalsState(
                  onRefresh: () {
                    appState.retry();
                  },
                  onJoin: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const RegisterPage()),
                  ),
                ),
                const SizedBox(height: 24),
                Center(
                  child: Text(
                    'LAMSA · L’excellence beauté au Maroc',
                    style: TextStyle(
                      color: palette.muted,
                      fontSize: 10,
                      letterSpacing: 1.2,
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

  Widget _buildHeader(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final user = appState.user;
    final firstName = user?.name.trim().split(RegExp(r'\s+')).first;
    final greeting = _greeting();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const AppLogo(showTagline: true),
            const Spacer(),
            AppAvatar(
              label: user?.initials ?? 'L',
              imageUrl: user?.avatarUrl,
              size: 44,
              ring: true,
              onTap: widget.onOpenProfile,
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          '$greeting${firstName != null ? ', $firstName' : ''}',
          style: text.headlineLarge?.copyWith(fontSize: 30),
        ),
        const SizedBox(height: 4),
        Text(
          'Votre prochain moment de beauté commence ici.',
          style: text.bodySmall?.copyWith(color: palette.muted, fontSize: 12.5),
        ),
      ],
    );
  }

  Widget _buildLocationRow(BuildContext context) {
    final palette = AppPalette.of(context);
    final city = appState.selectedCity;
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: () async {
              final picked = await showCityPicker(context, state: appState);
              if (picked != null) appState.selectCity(picked);
            },
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(
                    Icons.location_on_rounded,
                    color: palette.goldDeep,
                    size: 19,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      city ?? 'Choisir une ville',
                      style: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(color: palette.ink, fontSize: 13.5),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 3),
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
        TextButton.icon(
          onPressed: appState.isLocating
              ? null
              : () async {
                  final ok = await appState.locateUser();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        content: Text(
                          ok
                              ? appState.selectedCity != null
                                    ? 'Position activée — ville : ${appState.selectedCity}.'
                                    : 'Position activée — salons triés par distance.'
                              : 'Impossible de récupérer votre position.',
                        ),
                      ),
                    );
                },
          icon: appState.isLocating
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 1.6),
                )
              : const Icon(Icons.my_location_rounded, size: 16),
          label: Text(
            appState.hasUserLocation ? 'Près de moi' : 'Me localiser',
          ),
          style: TextButton.styleFrom(
            foregroundColor: palette.goldDeep,
            textStyle: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
        ),
      ],
    );
  }

  Widget _buildLoadError(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: EmptyState(
          icon: Icons.cloud_off_rounded,
          title: 'Serveur injoignable',
          message:
              appState.loadError ?? 'Vérifiez que l’API Lamsa est démarrée.',
          action: FilledButton(
            onPressed: appState.retry,
            child: const Text('Réessayer'),
          ),
        ),
      ),
    );
  }

  Future<void> _toggleFavorite(Salon salon) async {
    try {
      final added = await appState.toggleFavorite(salon);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              added
                  ? '${salon.name} ajouté aux favoris.'
                  : '${salon.name} retiré des favoris.',
            ),
          ),
        );
    } catch (error) {
      if (!mounted) return;
      final needsLogin = appState.user == null;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('$error'),
            action: needsLogin
                ? SnackBarAction(
                    label: 'Se connecter',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const LoginPage()),
                    ),
                  )
                : null,
          ),
        );
    }
  }

  void _openSalon(BuildContext context, Salon salon, String tag) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SalonDetailPage(salon: salon, heroTag: tag),
      ),
    );
  }

  bool _inSelectedCity(Salon salon) {
    final city = appState.selectedCity;
    return city == null || salon.city == city;
  }

  List<Salon> _featuredSalons(List<Salon> salons) {
    final list = [...salons]
      ..sort((a, b) {
        final byRating = b.rating.compareTo(a.rating);
        if (byRating != 0) return byRating;
        return b.reviewCount.compareTo(a.reviewCount);
      });
    return list;
  }

  List<Salon> _nearbySalons() {
    final list = appState.search().toList()
      ..sort((a, b) => _distanceFor(a).compareTo(_distanceFor(b)));
    return list;
  }

  List<Salon> _offers(List<Salon> salons) {
    final list = salons.where((salon) => salon.minPrice != null).toList()
      ..sort((a, b) => a.minPrice!.compareTo(b.minPrice!));
    return list.take(5).toList();
  }

  double _distanceFor(Salon salon) {
    if (appState.hasUserLocation && salon.hasLocation) {
      return distanceKmBetween(
        appState.userLat!,
        appState.userLng!,
        salon.latitude!,
        salon.longitude!,
      );
    }
    return salon.distanceKm ?? double.infinity;
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Bonjour';
    if (hour < 18) return 'Bel après-midi';
    return 'Bonsoir';
  }
}

class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    Widget box(double height, {double? width, double radius = 18}) => Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: ContentWidth(
          max: 1180,
          child: ListView(
            padding: const EdgeInsets.all(22),
            children: [
              Row(
                children: [
                  box(38, width: 120),
                  const Spacer(),
                  box(44, width: 44, radius: 22),
                ],
              ),
              const SizedBox(height: 24),
              box(28, width: 220),
              const SizedBox(height: 10),
              box(14, width: 280),
              const SizedBox(height: 24),
              box(56, radius: 18),
              const SizedBox(height: 20),
              box(214, radius: 26),
              const SizedBox(height: 22),
              box(44, radius: 16),
              const SizedBox(height: 24),
              Row(
                children: [
                  box(142, width: 146, radius: 22),
                  const SizedBox(width: 12),
                  box(142, width: 146, radius: 22),
                ],
              ),
              const SizedBox(height: 24),
              box(300, radius: 26),
            ],
          ),
        ),
      ),
    );
  }
}
