import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';

import '../models/salon.dart';
import '../state/app_state.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';
import '../widgets/city_picker.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/page_back_button.dart';
import '../widgets/premium_glass.dart';
import '../widgets/premium_profile_card.dart';
import '../widgets/premium_widgets.dart';
import '../widgets/service_category_icon.dart';
import '../widgets/salon_card.dart';
import '../widgets/salon_image.dart';
import 'auth/register_page.dart';
import 'booking/booking_flow.dart';
import 'salon_detail_page.dart';

enum _SortMode {
  recommended('Recommandés'),
  rating('Mieux notés'),
  priceAsc('Prix croissant'),
  priceDesc('Prix décroissant');

  const _SortMode(this.label);
  final String label;
}

class _Filters {
  const _Filters({this.maxPrice, this.sort = _SortMode.recommended});

  final double? maxPrice;
  final _SortMode sort;
}

class SalonsPage extends StatefulWidget {
  const SalonsPage({super.key});

  @override
  State<SalonsPage> createState() => _SalonsPageState();
}

class _SalonsPageState extends State<SalonsPage> {
  final _queryController = TextEditingController();
  String _query = '';
  _Filters _filters = const _Filters();

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _openFilters() async {
    final result = await showModalBottomSheet<_Filters>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _FilterSheet(initial: _filters),
    );
    if (result != null) setState(() => _filters = result);
  }

  List<Salon> _matching() {
    var results = [...appState.search(query: _query)];
    if (_filters.maxPrice != null) {
      results = results
          .where(
            (salon) =>
                salon.minPrice != null && salon.minPrice! <= _filters.maxPrice!,
          )
          .toList();
    }
    return results;
  }

  List<Salon> _sorted(List<Salon> source) {
    final results = [...source];
    switch (_filters.sort) {
      case _SortMode.rating:
        results.sort((a, b) => b.rating.compareTo(a.rating));
      case _SortMode.priceAsc:
        results.sort(
          (a, b) => (a.minPrice ?? double.infinity).compareTo(
            b.minPrice ?? double.infinity,
          ),
        );
      case _SortMode.priceDesc:
        results.sort((a, b) => (b.minPrice ?? 0).compareTo(a.minPrice ?? 0));
      case _SortMode.recommended:
        results.sort((a, b) {
          final byRating = b.rating.compareTo(a.rating);
          if (byRating != 0) return byRating;
          return b.reviewCount.compareTo(a.reviewCount);
        });
    }
    return results;
  }

  List<Salon> _topRated(List<Salon> source) {
    final results = source
        .where((salon) => salon.rating > 0 && salon.reviewCount > 0)
        .toList()
      ..sort((a, b) {
        final byRating = b.rating.compareTo(a.rating);
        if (byRating != 0) return byRating;
        final byReviews = b.reviewCount.compareTo(a.reviewCount);
        if (byReviews != 0) return byReviews;
        return a.name.compareTo(b.name);
      });
    return results.take(8).toList();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: appState,
          builder: (context, _) {
            final matching = _matching();
            final topRated = _topRated(matching);
            final topIds = {for (final salon in topRated) salon.id};
            final others = _sorted(
              matching.where((salon) => !topIds.contains(salon.id)).toList(),
            );
            final filterActive =
                _filters.maxPrice != null ||
                _filters.sort != _SortMode.recommended;
            if (!appState.isLoading && appState.salons.isEmpty) {
              return _buildEmptyCatalog(context);
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: LiquidGlass(
                    padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const PageBackButton(),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Explorer',
                                style: text.headlineMedium?.copyWith(
                                  fontSize: 30,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${matching.length} adresse${matching.length > 1 ? 's' : ''} · ${appState.selectedCity ?? 'partout au Maroc'}',
                                style: text.bodySmall?.copyWith(
                                  color: palette.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _FilterButton(active: filterActive, onTap: _openFilters),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: TextField(
                    controller: _queryController,
                    onChanged: (value) => setState(() => _query = value),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: context.tr('Salon, soin, quartier…'),
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                _queryController.clear();
                                setState(() => _query = '');
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: AudienceTabs(
                    value: appState.audience,
                    onChanged: appState.selectAudience,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 42,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    children: [
                      _CityChip(
                        label: appState.selectedCity ?? 'Toutes les villes',
                        active: appState.selectedCity != null,
                        onTap: () async {
                          final picked = await showCityPicker(
                            context,
                            state: appState,
                          );
                          if (picked != null) appState.selectCity(picked);
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 86,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(left: 16, right: 16),
                    itemCount: appState.categories.length + 1,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return ServiceCategoryOrb(
                          kind: ServiceCategoryKind.all,
                          label: 'Tous les soins',
                          selected: appState.selectedCategoryId == null,
                          onTap: () => appState.selectCategory(null),
                        );
                      }
                      final category = appState.categories[index - 1];
                      return ServiceCategoryOrb(
                        kind: serviceCategoryKindFor(
                          category.slug,
                          category.name,
                        ),
                        label: category.name,
                        selected:
                            appState.selectedCategoryId == category.id,
                        onTap: () => appState.selectCategory(
                          appState.selectedCategoryId == category.id
                              ? null
                              : category.id,
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: appState.isLoading && appState.salons.isEmpty
                      ? const Center(child: CircularProgressIndicator())
                      : matching.isEmpty
                      ? EmptyState(
                          icon: Icons.search_off_rounded,
                          title: 'Aucun résultat',
                          message: 'Essayez un autre mot-clé, une autre ville ou élargissez vos filtres.',
                          action: FilledButton(
                            onPressed: () {
                              _queryController.clear();
                              setState(() {
                                _query = '';
                                _filters = const _Filters();
                              });
                              appState.selectCategory(null);
                              appState.selectCity(null);
                              appState.selectAudience(AudienceFilter.all);
                            },
                            child: const Text('Réinitialiser'),
                          ),
                        )
                      : CustomScrollView(
                          slivers: [
                            if (topRated.isNotEmpty)
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          22,
                                          4,
                                          22,
                                          0,
                                        ),
                                        child: _TopRatedHeader(
                                          count: topRated.length,
                                          palette: palette,
                                          text: text,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      SizedBox(
                                        height: 184,
                                        child: ListView.separated(
                                          scrollDirection: Axis.horizontal,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 22,
                                          ),
                                          itemCount: topRated.length,
                                          separatorBuilder: (_, _) =>
                                              const SizedBox(width: 10),
                                          itemBuilder: (context, index) {
                                            final salon = topRated[index];
                                            final tag = 'top-${salon.id}';
                                            return _TopRatedCard(
                                              salon: salon,
                                              rank: index + 1,
                                              heroTag: tag,
                                              width: AppLayout.isWide(context)
                                                  ? 214
                                                  : 196,
                                              onTap: () =>
                                                  Navigator.of(context).push(
                                                    MaterialPageRoute(
                                                      builder: (_) =>
                                                          SalonDetailPage(
                                                            salon: salon,
                                                            heroTag: tag,
                                                          ),
                                                    ),
                                                  ),
                                            );
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            if (others.isNotEmpty)
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    22,
                                    topRated.isEmpty ? 8 : 14,
                                    22,
                                    10,
                                  ),
                                  child: Row(
                                    children: [
                                      Text(
                                        topRated.isEmpty
                                            ? 'Tous les salons'
                                            : 'Les autres salons',
                                        style: text.titleMedium?.copyWith(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        '${others.length}',
                                        style: text.bodySmall?.copyWith(
                                          color: palette.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            if (others.isNotEmpty)
                              SliverPadding(
                                padding: EdgeInsets.fromLTRB(
                                  22,
                                  0,
                                  22,
                                  28 + bottomInset,
                                ),
                                sliver: SliverLayoutBuilder(
                                  builder: (context, constraints) {
                                    final extent = SalonCard.compactHeight(
                                      context,
                                    );
                                    return SliverGrid.builder(
                                      gridDelegate:
                                          SliverGridDelegateWithMaxCrossAxisExtent(
                                            maxCrossAxisExtent: 560,
                                            mainAxisSpacing: 12,
                                            crossAxisSpacing: 12,
                                            mainAxisExtent: extent,
                                          ),
                                      itemCount: others.length,
                                      itemBuilder: (context, index) {
                                        final salon = others[index];
                                        final tag = 'explore-${salon.id}';
                                        return SalonCard(
                                          salon: salon,
                                          compact: true,
                                          heroTag: tag,
                                          isFavorite: appState.isFavorite(
                                            salon.id,
                                          ),
                                          onFavorite: () =>
                                              _toggleFavorite(salon),
                                          onTap: () =>
                                              Navigator.of(context).push(
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      SalonDetailPage(
                                                        salon: salon,
                                                        heroTag: tag,
                                                      ),
                                                ),
                                              ),
                                          onBook: appState.canBook
                                              ? () => startBookingFlow(
                                                  context,
                                                  salon,
                                                )
                                              : null,
                                        );
                                      },
                                    );
                                  },
                                ),
                              ),
                            if (others.isEmpty && topRated.isNotEmpty)
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    22,
                                    4,
                                    22,
                                    28 + bottomInset,
                                  ),
                                  child: Text(
                                    'Toutes les adresses sont dans la sélection Top Rated.',
                                    style: text.bodySmall?.copyWith(
                                      color: palette.muted,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildEmptyCatalog(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ContentWidth(
          max: 1180,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              22,
              18,
              22,
              28 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              LiquidGlass(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Explorer',
                      style: text.headlineMedium?.copyWith(fontSize: 30),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Des adresses réelles, publiées par leurs propriétaires.',
                      style: text.bodySmall?.copyWith(color: palette.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 26),
              if (appState.loadError != null)
                EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: 'Serveur injoignable',
                  message:
                      appState.loadError ??
                      'Vérifiez que l’API Lamsa est démarrée.',
                  action: FilledButton(
                    onPressed: appState.retry,
                    child: const Text('Réessayer'),
                  ),
                )
              else
                NoProfessionalsState(
                  onRefresh: () {
                    appState.retry();
                  },
                  onJoin: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const RegisterPage()),
                  ),
                ),
            ],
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
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('$error')));
    }
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.active, required this.onTap});

  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Material(
      color: active ? palette.ink : palette.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            border: Border.all(color: active ? palette.ink : palette.border),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(
            Icons.tune_rounded,
            color: active
                ? (palette.isDark ? palette.background : Colors.white)
                : palette.ink,
            size: 20,
          ),
        ),
      ),
    );
  }
}

class _CityChip extends StatelessWidget {
  const _CityChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? palette.beigeSoft : palette.surface,
          border: Border.all(color: active ? palette.beige : palette.border),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? palette.ink : palette.muted,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.initial});

  final _Filters initial;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late double _maxPrice = widget.initial.maxPrice ?? 500;
  late _SortMode _sort = widget.initial.sort;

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
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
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
              const SizedBox(height: 20),
              Row(
                children: [
                  Text('Filtres', style: text.headlineSmall),
                  const Spacer(),
                  TextButton(
                    onPressed: () => setState(() {
                      _maxPrice = 500;
                      _sort = _SortMode.recommended;
                    }),
                    child: const Text('Réinitialiser'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text('Budget maximum', style: text.titleSmall),
              Row(
                children: [
                  Expanded(
                    child: Slider(
                      value: _maxPrice,
                      min: 0,
                      max: 500,
                      divisions: 50,
                      activeColor: palette.ink,
                      inactiveColor: palette.beigeSoft,
                      onChanged: (value) => setState(() => _maxPrice = value),
                    ),
                  ),
                  SizedBox(
                    width: 76,
                    child: Text(
                      _maxPrice >= 500 ? 'Tous' : '${_maxPrice.round()} DH',
                      textAlign: TextAlign.end,
                      style: text.labelLarge?.copyWith(color: palette.ink),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text('Trier par', style: text.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final mode in _SortMode.values)
                    ChoiceChip(
                      label: Text(mode.label),
                      selected: _sort == mode,
                      onSelected: (_) => setState(() => _sort = mode),
                      selectedColor: palette.ink,
                      labelStyle: TextStyle(
                        color: _sort == mode
                            ? (palette.isDark
                                  ? palette.background
                                  : Colors.white)
                            : palette.ink,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                      backgroundColor: palette.surfaceAlt,
                      side: BorderSide(color: palette.border),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(
                  _Filters(
                    maxPrice: _maxPrice >= 500 ? null : _maxPrice,
                    sort: _sort,
                  ),
                ),
                child: const Text('Afficher les résultats'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopRatedHeader extends StatelessWidget {
  const _TopRatedHeader({
    required this.count,
    required this.palette,
    required this.text,
  });

  final int count;
  final AppPalette palette;
  final TextTheme text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: palette.accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: palette.accent.withValues(alpha: 0.18),
            ),
          ),
          alignment: Alignment.center,
          child: Icon(
            Icons.star_rounded,
            color: palette.accent,
            size: 22,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Top Rated',
                style: text.headlineSmall?.copyWith(
                  fontSize: 21,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Les adresses les mieux notées par la communauté.',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(
                  color: palette.muted,
                  fontSize: 10.5,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: palette.surfaceAlt,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: palette.border),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              color: palette.goldDeep,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class _TopRatedCard extends StatelessWidget {
  const _TopRatedCard({
    required this.salon,
    required this.rank,
    required this.heroTag,
    required this.width,
    required this.onTap,
  });

  final Salon salon;
  final int rank;
  final String heroTag;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final location = [
      if (salon.district.isNotEmpty) salon.district,
      if (salon.city.isNotEmpty) salon.city,
    ].join(', ');
    return SizedBox(
      width: width,
      child: PremiumGlassPanel(
        radius: 20,
        glow: 0.7,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Hero(
                        tag: heroTag,
                        child: SalonImage(url: salon.coverUrl),
                      ),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0x99000000)],
                            stops: [0.45, 1],
                          ),
                        ),
                      ),
                      PositionedDirectional(
                        top: 8,
                        start: 8,
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: palette.accent,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.85),
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.28),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '$rank',
                            style: TextStyle(
                              color: palette.onAccent,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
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
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(
                            Icons.place_outlined,
                            color: Colors.white.withValues(alpha: 0.55),
                            size: 11,
                          ),
                          const SizedBox(width: 2),
                          Expanded(
                            child: Text(
                              location,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall?.copyWith(
                                color: Colors.white.withValues(alpha: 0.62),
                                fontSize: 9.5,
                                height: 1.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            color: PremiumColors.gold,
                            size: 13,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            salon.rating.toStringAsFixed(1),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              '${salon.reviewCount} avis',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.55),
                                fontSize: 9,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            color: PremiumColors.goldLight,
                            size: 14,
                          ),
                        ],
                      ),
                    ],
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
