import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';

import '../models/salon.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/editorial_empty.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/salon_image.dart';
import 'auth/login_page.dart';
import 'booking/booking_flow.dart';
import 'salon_detail_page.dart';

class FavoritesPage extends StatefulWidget {
  const FavoritesPage({super.key, this.onExplore});

  final VoidCallback? onExplore;

  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && appState.user != null) appState.loadFavorites();
    });
  }

  Future<void> _toggle(Salon salon) async {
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
            final user = appState.user;
            final favorites = appState.favorites;

            Widget buildTile(Salon salon) {
              final tag = 'favorite-${salon.id}';
              return _FavoriteTile(
                salon: salon,
                heroTag: tag,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        SalonDetailPage(salon: salon, heroTag: tag),
                  ),
                ),
                onFavorite: () => _toggle(salon),
                onBook: appState.canBook
                    ? () => startBookingFlow(context, salon)
                    : null,
              );
            }

            return RefreshIndicator(
              color: palette.accent,
              onRefresh: user == null
                  ? () async {}
                  : appState.loadFavorites,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: _FavoritesHeader(
                      loggedIn: user != null,
                      count: favorites.length,
                      onRefresh: appState.loadFavorites,
                      palette: palette,
                      text: text,
                    ),
                  ),
                  if (user == null)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: EditorialEmpty(
                        icon: Icons.favorite_rounded,
                        eyebrow: 'Votre sélection',
                        title: 'Vos favoris vous attendent',
                        message:
                            'Connectez-vous pour enregistrer vos salons préférés et les retrouver ici.',
                        primary: FilledButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const LoginPage(),
                            ),
                          ),
                          child: const Text('Se connecter'),
                        ),
                        secondary: TextButton(
                          onPressed: widget.onExplore,
                          child: const Text('Explorer les salons'),
                        ),
                      ),
                    )
                  else if (appState.isLoadingFavorites && favorites.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: CircularProgressIndicator(color: palette.accent),
                      ),
                    )
                  else if (favorites.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: EditorialEmpty(
                        icon: Icons.favorite_border_rounded,
                        eyebrow: 'Votre sélection',
                        title: 'Aucun favori',
                        message:
                            'Ajoutez un salon avec le cœur pour le retrouver ici.',
                        primary: FilledButton(
                          onPressed: widget.onExplore,
                          child: const Text('Explorer les salons'),
                        ),
                      ),
                    )
                  else if (favorites.length == 1)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          22,
                          8,
                          22,
                          28 + bottomInset,
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 300),
                            child: AspectRatio(
                              aspectRatio: 0.80,
                              child: buildTile(favorites.first.salon),
                            ),
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        22,
                        8,
                        22,
                        28 + bottomInset,
                      ),
                      sliver: SliverGrid.builder(
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 250,
                              mainAxisSpacing: 14,
                              crossAxisSpacing: 14,
                              childAspectRatio: 0.70,
                            ),
                        itemCount: favorites.length,
                        itemBuilder: (context, index) =>
                            buildTile(favorites[index].salon),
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

class _FavoritesHeader extends StatelessWidget {
  const _FavoritesHeader({
    required this.loggedIn,
    required this.count,
    required this.onRefresh,
    required this.palette,
    required this.text,
  });

  final bool loggedIn;
  final int count;
  final Future<void> Function() onRefresh;
  final AppPalette palette;
  final TextTheme text;

  @override
  Widget build(BuildContext context) {
    final subtitle = !loggedIn
        ? 'Connectez-vous pour retrouver vos adresses.'
        : count == 0
        ? context.tr('Des adresses sélectionnées')
        : '$count · ${context.tr('Des adresses sélectionnées')}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: LiquidGlass(
        padding: const EdgeInsets.fromLTRB(18, 18, 16, 18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionEyebrow(context.tr('Votre sélection')),
                  const SizedBox(height: 10),
                  Text(
                    'Favoris',
                    style: text.headlineLarge?.copyWith(
                      fontSize: 34,
                      letterSpacing: -1.1,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    subtitle,
                    style: text.bodySmall?.copyWith(
                      color: palette.muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            if (loggedIn && count > 0)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 10, top: 2),
                child: SoftIconButton(
                  icon: Icons.refresh_rounded,
                  tooltip: context.tr('Actualiser'),
                  onTap: onRefresh,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FavoriteTile extends StatelessWidget {
  const _FavoriteTile({
    required this.salon,
    required this.heroTag,
    required this.onTap,
    required this.onFavorite,
    this.onBook,
  });

  final Salon salon;
  final String heroTag;
  final VoidCallback onTap;
  final VoidCallback onFavorite;
  final VoidCallback? onBook;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final place = [
      if (salon.district.isNotEmpty) salon.district,
      if (salon.city.isNotEmpty) salon.city,
    ].join(', ');
    final price = salon.minPrice;
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: palette.border),
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: palette.shadow,
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Hero(tag: heroTag, child: SalonImage(url: salon.coverUrl)),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Color(0x88000000)],
                          stops: [0.55, 1],
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      top: 8,
                      start: 8,
                      child: _RatingPill(salon: salon, palette: palette),
                    ),
                    PositionedDirectional(
                      top: 8,
                      end: 8,
                      child: _FavoriteHeart(
                        palette: palette,
                        onTap: onFavorite,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      salon.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall?.copyWith(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      place,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(
                        color: palette.muted,
                        fontSize: 10.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.star_rounded,
                          color: palette.accent,
                          size: 13,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          salon.rating.toStringAsFixed(1),
                          style: TextStyle(
                            color: palette.ink,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (salon.reviewCount > 0)
                          Text(
                            ' (${salon.reviewCount})',
                            style: TextStyle(
                              color: palette.muted,
                              fontSize: 9.5,
                            ),
                          ),
                        const Spacer(),
                        if (price != null)
                          Text(
                            Formatters.price(price),
                            style: TextStyle(
                              color: palette.inkSoft,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        const SizedBox(width: 6),
                        _BookDot(palette: palette, onTap: onBook),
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

class _RatingPill extends StatelessWidget {
  const _RatingPill({required this.salon, required this.palette});

  final Salon salon;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final hasReviews = salon.reviewCount > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.38),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            hasReviews ? Icons.star_rounded : Icons.auto_awesome_rounded,
            color: palette.accent,
            size: 12,
          ),
          const SizedBox(width: 3),
          Text(
            hasReviews ? salon.rating.toStringAsFixed(1) : context.tr('Nouveau'),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _FavoriteHeart extends StatelessWidget {
  const _FavoriteHeart({required this.palette, required this.onTap});

  final AppPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: context.tr('Retirer des favoris'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 31,
          height: 31,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.38),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white24),
          ),
          alignment: Alignment.center,
          child: Icon(
            Icons.favorite_rounded,
            color: palette.accent,
            size: 16,
          ),
        ),
      ),
    );
  }
}

class _BookDot extends StatelessWidget {
  const _BookDot({required this.palette, this.onTap});

  final AppPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (onTap == null) {
      return Icon(
        Icons.arrow_forward_rounded,
        color: palette.muted,
        size: 15,
      );
    }
    return Semantics(
      button: true,
      label: context.tr('Réserver'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: palette.accent,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Icon(
            Icons.event_available_rounded,
            color: palette.onAccent,
            size: 14,
          ),
        ),
      ),
    );
  }
}
