import 'package:flutter/material.dart' hide Text;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../l10n/app_text.dart';

import '../models/salon.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/city_picker.dart';
import '../widgets/editorial_empty.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/premium_glass.dart';
import '../widgets/premium_profile_card.dart';
import '../widgets/salon_image.dart';
import 'booking/booking_flow.dart';
import 'salon_detail_page.dart';

/// Interactive city map of salons and their professionals.
class MapPage extends StatefulWidget {
  const MapPage({super.key, this.onExplore, this.active = true});

  final VoidCallback? onExplore;

  /// Whether this page is the visible tab. Fitting the camera while the map is
  /// offstage can leave the tile layer on the old camera, so fit on activation.
  final bool active;

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  final MapController _mapController = MapController();
  late final PageController _pageController = PageController(
    viewportFraction: 0.88,
  );
  String? _selectedId;
  String? _lastKey;
  final Map<String, Salon> _details = {};
  final Set<String> _loadingDetails = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && appState.salons.isEmpty && !appState.isLoading) {
        appState.bootstrap();
      }
      if (widget.active) _fitVisible();
    });
  }

  @override
  void didUpdateWidget(covariant MapPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _fitVisible();
      });
    }
  }

  Future<void> _loadDetail(Salon salon) async {
    final known = _details[salon.id];
    if (known != null && known.professionals.isNotEmpty) return;
    if (!_loadingDetails.add(salon.id)) return;
    try {
      final detail = await appState.ensureSalonDetail(salon.id);
      if (detail != null && mounted) {
        setState(() => _details[salon.id] = detail);
      }
    } finally {
      _loadingDetails.remove(salon.id);
    }
  }

  void _fitVisible() {
    final salons = _salonsFor(appState.selectedCity);
    if (salons.isEmpty) return;
    _fitToSalons(salons);
  }

  @override
  void dispose() {
    _mapController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  List<Salon> _salonsFor(String? city) {
    final wanted = city?.trim().toLowerCase();
    return appState.salons
        .where(
          (salon) =>
              salon.hasLocation &&
              (wanted == null || salon.city.trim().toLowerCase() == wanted),
        )
        .toList();
  }

  void _fitToSalons(List<Salon> salons) {
    if (salons.isEmpty) return;
    final points = [
      for (final salon in salons)
        LatLng(salon.latitude!, salon.longitude!),
    ];
    if (points.length == 1) {
      _mapController.move(points.first, 14.5);
      return;
    }
    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(points),
        padding: const EdgeInsets.fromLTRB(44, 176, 44, 250),
      ),
    );
  }

  void _syncSelection(List<Salon> salons) {
    final key =
        '${appState.selectedCity}|${salons.map((salon) => salon.id).join(',')}';
    if (key == _lastKey) return;
    _lastKey = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (salons.isEmpty) {
        if (_selectedId != null) setState(() => _selectedId = null);
        return;
      }
      if (_pageController.hasClients) _pageController.jumpToPage(0);
      setState(() => _selectedId = salons.first.id);
      _loadDetail(salons.first);
      if (widget.active) _fitToSalons(salons);
    });
  }

  void _onMarkerTap(Salon salon, int index) {
    setState(() => _selectedId = salon.id);
    _loadDetail(salon);
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }
    if (salon.hasLocation) {
      _mapController.move(
        LatLng(salon.latitude!, salon.longitude!),
        14.5,
      );
    }
  }

  void _onPageChanged(List<Salon> salons, int index) {
    final salon = salons[index];
    if (_selectedId != salon.id) {
      setState(() => _selectedId = salon.id);
    }
    _loadDetail(salon);
    if (salon.hasLocation) {
      _mapController.move(
        LatLng(salon.latitude!, salon.longitude!),
        14.5,
      );
    }
  }

  Future<void> _pickCity() async {
    final picked = await showCityPicker(context, state: appState);
    if (picked == null || !mounted) return;
    appState.selectCity(picked);
  }

  void _openSalon(Salon salon) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SalonDetailPage(
          salon: salon,
          heroTag: 'map-${salon.id}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final navInset = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: palette.background,
      body: ListenableBuilder(
        listenable: appState,
        builder: (context, _) {
          final salons = _salonsFor(appState.selectedCity);
          _syncSelection(salons);
          return Stack(
            fit: StackFit.expand,
            children: [
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: const LatLng(31.7917, -7.0926),
                  initialZoom: 5.4,
                  minZoom: 4,
                  maxZoom: 18,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                  ),
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.lhla9.app',
                  ),
                  MarkerLayer(
                    markers: [
                      for (var index = 0; index < salons.length; index++)
                        Marker(
                          point: LatLng(
                            salons[index].latitude!,
                            salons[index].longitude!,
                          ),
                          width: 58,
                          height: 58,
                          child: _MapMarker(
                            salon: salons[index],
                            selected: salons[index].id == _selectedId,
                            onTap: () => _onMarkerTap(salons[index], index),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: _MapTopPanel(
                      count: salons.length,
                      city: appState.selectedCity,
                      palette: palette,
                      onPickCity: _pickCity,
                      onClearCity: () => appState.selectCity(null),
                      onFit: () => _fitToSalons(salons),
                    ),
                  ),
                ),
              ),
              if (appState.isLoading && salons.isEmpty)
                Center(
                  child: CircularProgressIndicator(color: palette.accent),
                )
              else if (salons.isEmpty)
                Positioned.fill(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 150, 24, 30),
                      child: Material(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(24),
                        child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            border: Border.all(color: palette.border),
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: palette.shadow,
                                blurRadius: 26,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: EditorialEmpty(
                            icon: Icons.map_outlined,
                            eyebrow: 'Carte',
                            title: 'Aucune adresse sur la carte',
                            message:
                                'Aucun salon géolocalisé dans cette ville pour le moment.',
                            primary: appState.selectedCity == null
                                ? null
                                : FilledButton(
                                    onPressed: () => appState.selectCity(null),
                                    child: const Text('Toutes les villes'),
                                  ),
                            secondary: widget.onExplore == null
                                ? null
                                : TextButton(
                                    onPressed: widget.onExplore,
                                    child: const Text('Explorer les salons'),
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              else
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 12 + navInset,
                  height: 150,
                  child: PageView.builder(
                    controller: _pageController,
                    onPageChanged: (index) => _onPageChanged(salons, index),
                    itemCount: salons.length,
                    itemBuilder: (context, index) {
                      final salon = _details[salons[index].id] ?? salons[index];
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: _MapSalonCard(
                          salon: salon,
                          selected: salon.id == _selectedId,
                          onOpen: () => _openSalon(salon),
                          onBook: appState.canBook && salon.isBookable
                              ? () => startBookingFlow(context, salon)
                              : null,
                        ),
                      );
                    },
                  ),
                ),
              if (salons.isNotEmpty)
                Positioned(
                  left: 14,
                  bottom: 170 + navInset,
                  child: Text(
                    '© OpenStreetMap',
                    style: TextStyle(
                      color: palette.muted,
                      fontSize: 8,
                      fontWeight: FontWeight.w600,
                      shadows: const [
                        Shadow(color: Colors.white70, blurRadius: 3),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _MapTopPanel extends StatelessWidget {
  const _MapTopPanel({
    required this.count,
    required this.city,
    required this.palette,
    required this.onPickCity,
    required this.onClearCity,
    required this.onFit,
  });

  final int count;
  final String? city;
  final AppPalette palette;
  final VoidCallback onPickCity;
  final VoidCallback onClearCity;
  final VoidCallback onFit;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return LiquidGlass(
      radius: 24,
      blur: 24,
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Carte',
                      style: text.headlineSmall?.copyWith(
                        fontSize: 27,
                        letterSpacing: -0.6,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$count · ${city ?? context.tr('Tout le Maroc')}',
                      style: text.bodySmall?.copyWith(
                        color: palette.muted,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              SoftIconButton(
                icon: Icons.my_location_rounded,
                tooltip: context.tr('Recentrer'),
                onTap: onFit,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Flexible(
                child: Material(
                  color: palette.surfaceAlt,
                  borderRadius: BorderRadius.circular(13),
                  child: InkWell(
                    onTap: onPickCity,
                    borderRadius: BorderRadius.circular(13),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: 11,
                        end: 7,
                        top: 9,
                        bottom: 9,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.map_outlined,
                            color: palette.goldDeep,
                            size: 15,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              city ?? 'Toutes les villes',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.ink,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (city != null)
                            GestureDetector(
                              onTap: onClearCity,
                              child: Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  start: 5,
                                ),
                                child: Icon(
                                  Icons.close_rounded,
                                  color: palette.muted,
                                  size: 14,
                                ),
                              ),
                            )
                          else
                            Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: palette.muted,
                              size: 16,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.tr('Touchez un point pour voir le salon'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: text.bodySmall?.copyWith(
                    color: palette.muted,
                    fontSize: 9.5,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MapSalonCard extends StatelessWidget {
  const _MapSalonCard({
    required this.salon,
    required this.selected,
    required this.onOpen,
    this.onBook,
  });

  final Salon salon;
  final bool selected;
  final VoidCallback onOpen;
  final VoidCallback? onBook;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final place = [
      if (salon.district.isNotEmpty) salon.district,
      if (salon.city.isNotEmpty) salon.city,
    ].join(', ');
    final pros = salon.professionals
        .take(2)
        .map((professional) => professional.name)
        .where((name) => name.isNotEmpty)
        .join(' · ');
    final price = salon.minPrice;
    return PremiumGlassPanel(
      radius: 20,
      glow: selected ? 1.0 : 0.65,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(20),
          child: Row(
            children: [
              SizedBox(
                width: 96,
                height: double.infinity,
                child: Hero(
                  tag: 'map-${salon.id}',
                  child: SalonImage(url: salon.coverUrl),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 9, 10, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              salon.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.titleSmall?.copyWith(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.1,
                                height: 1.15,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          _MapRating(salon: salon),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        place,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.62),
                          fontSize: 9.5,
                          height: 1.2,
                        ),
                      ),
                      if (pros.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            const Icon(
                              Icons.person_outline_rounded,
                              color: PremiumColors.goldLight,
                              size: 11,
                            ),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                pros,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: PremiumColors.goldLight,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  height: 1.2,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const Spacer(),
                      Row(
                        children: [
                          if (price != null)
                            Expanded(
                              child: Text(
                                Formatters.price(price),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.titleSmall?.copyWith(
                                  color: PremiumColors.goldLight,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            )
                          else
                            const Spacer(),
                          TextButton(
                            onPressed: onOpen,
                            style: TextButton.styleFrom(
                              foregroundColor: PremiumColors.goldLight,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              minimumSize: const Size(0, 28),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                              ),
                              textStyle: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            child: const Text('Voir'),
                          ),
                          if (onBook != null)
                            FilledButton(
                              onPressed: onBook,
                              style: FilledButton.styleFrom(
                                backgroundColor: palette.accent,
                                foregroundColor: palette.onAccent,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                minimumSize: const Size(0, 28),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                textStyle: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              child: const Text('Réserver'),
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
    );
  }
}

class _MapRating extends StatelessWidget {
  const _MapRating({required this.salon});

  final Salon salon;

  @override
  Widget build(BuildContext context) {
    final hasReviews = salon.reviewCount > 0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          hasReviews ? Icons.star_rounded : Icons.auto_awesome_rounded,
          color: PremiumColors.gold,
          size: 12,
        ),
        const SizedBox(width: 2),
        Text(
          hasReviews ? salon.rating.toStringAsFixed(1) : context.tr('Nouveau'),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _MapMarker extends StatelessWidget {
  const _MapMarker({
    required this.salon,
    required this.selected,
    required this.onTap,
  });

  final Salon salon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Semantics(
      button: true,
      label: '${salon.name} · ${salon.rating.toStringAsFixed(1)}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedScale(
          scale: selected ? 1.08 : 1,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: selected ? palette.accent : Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipOval(
              child: SizedBox(
                width: 42,
                height: 42,
                child: SalonImage(url: salon.coverUrl),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
