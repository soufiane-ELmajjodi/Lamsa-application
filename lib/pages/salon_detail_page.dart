import 'package:flutter/material.dart' hide Text;
import 'package:flutter/material.dart' as material;

import '../l10n/app_text.dart';

import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/salon.dart';
import '../models/user.dart';
import '../services/api_client.dart';
import '../services/messages_service.dart';
import '../services/reviews_service.dart';
import '../state/app_state.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/geo.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/premium_profile_card.dart';
import '../widgets/premium_widgets.dart';
import '../widgets/rating_stars.dart';
import '../widgets/service_category_icon.dart';
import 'professional_profile_page.dart';
import '../widgets/salon_image.dart';
import '../widgets/section_header.dart';
import 'auth/login_page.dart';
import 'booking/booking_flow.dart';
import 'chat_page.dart';

class SalonDetailPage extends StatefulWidget {
  const SalonDetailPage({super.key, required this.salon, this.heroTag});

  final Salon salon;
  final String? heroTag;

  @override
  State<SalonDetailPage> createState() => _SalonDetailPageState();
}

class _SalonDetailPageState extends State<SalonDetailPage> {
  final _reviewsService = ReviewsService();
  List<SalonReview> _reviews = const [];
  bool _loadingReviews = true;
  List<({String label, String startAt})> _slots = const [];
  bool _favoriteBusy = false;

  Salon get salon => appState.salonById(widget.salon.id) ?? widget.salon;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final detail = await appState.ensureSalonDetail(widget.salon.id);
    if (!mounted) return;
    final resolved = detail ?? widget.salon;
    await Future.wait([_loadReviews(), _loadSlots(resolved)]);
  }

  void _openGallery(List<String> images, int initialIndex) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black,
      builder: (dialogContext) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: _GalleryViewer(images: images, initialIndex: initialIndex),
      ),
    );
  }

  Future<void> _loadReviews() async {
    try {
      final reviews = await _reviewsService.forSalon(widget.salon.id, limit: 5);
      if (!mounted) return;
      setState(() {
        _reviews = reviews;
        _loadingReviews = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingReviews = false);
    }
  }

  Future<void> _loadSlots(Salon resolved) async {
    final service = resolved.services.isNotEmpty
        ? resolved.services.first
        : null;
    if (service == null) return;
    final now = DateTime.now();
    for (var offset = 0; offset < 2; offset++) {
      final day = now.add(Duration(days: offset));
      final iso =
          '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
      try {
        final slots = await appState.availability(
          salonId: resolved.id,
          serviceId: service.id,
          dateISO: iso,
        );
        if (!mounted) return;
        if (slots.isNotEmpty) {
          setState(() {
            _slots = slots
                .take(8)
                .map((slot) => (label: slot.label, startAt: slot.startAtIso))
                .toList();
          });
          return;
        }
      } catch (_) {
        // Try the next day.
      }
    }
  }

  Future<void> _toggleFavorite() async {
    if (_favoriteBusy) return;
    setState(() => _favoriteBusy = true);
    try {
      final added = await appState.toggleFavorite(salon);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              added ? 'Ajouté à vos favoris.' : 'Retiré de vos favoris.',
            ),
          ),
        );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('$error'),
            action: appState.user == null
                ? SnackBarAction(
                    label: 'Se connecter',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const LoginPage()),
                    ),
                  )
                : null,
          ),
        );
    } finally {
      if (mounted) setState(() => _favoriteBusy = false);
    }
  }

  Future<void> _share() async {
    final rating = salon.reviewCount > 0
        ? ' · ${salon.rating.toStringAsFixed(1)}★ sur Lamsa'
        : ' sur Lamsa';
    await Clipboard.setData(
      ClipboardData(
        text: '${salon.name} — ${salon.district}, ${salon.city}$rating',
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Adresse copiée dans le presse-papiers.')),
      );
  }

  Future<void> _call() async {
    // Only clients may call a salon/professional. Providers use the app to
    // receive bookings, not to call other providers.
    if (appState.user?.role == UserRole.provider) {
      _showSnack(
        context.tr('Seuls les clients peuvent appeler les professionnels.'),
      );
      return;
    }
    final phone = salon.phone;
    if (phone == null || phone.isEmpty) return;
    final uri = Uri.parse('tel:$phone');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Impossible d’appeler ce numéro.')),
        );
    }
  }

  Future<void> _openInMaps() async {
    final googleUrl = salon.googleMapsUrl;
    final Uri uri;
    if (googleUrl != null && googleUrl.startsWith('http')) {
      uri = Uri.parse(googleUrl);
    } else if (salon.hasLocation) {
      uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${salon.latitude},${salon.longitude}',
      );
    } else {
      return;
    }
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossible d’ouvrir la carte.')),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible d’ouvrir la carte.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final images = salon.allImages;

    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        return Scaffold(
          bottomNavigationBar: _buildBottomBar(context),
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 330,
                pinned: true,
                stretch: true,
                backgroundColor: palette.background,
                foregroundColor: Colors.white,
                leading: _CircleButton(
                  icon: Icons.arrow_back_rounded,
                  onTap: () => Navigator.of(context).maybePop(),
                ),
                actions: [
                  _CircleButton(icon: Icons.ios_share_rounded, onTap: _share),
                  const SizedBox(width: 8),
                  _CircleButton(
                    icon: appState.isFavorite(salon.id)
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: appState.isFavorite(salon.id)
                        ? palette.gold
                        : Colors.white,
                    onTap: _toggleFavorite,
                  ),
                  const SizedBox(width: 12),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  stretchModes: const [StretchMode.zoomBackground],
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      widget.heroTag == null
                          ? SalonImage(url: salon.coverUrl)
                          : Hero(
                              tag: widget.heroTag!,
                              child: SalonImage(url: salon.coverUrl),
                            ),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color(0x77000000),
                              Colors.transparent,
                              Color(0xE6000000),
                            ],
                            stops: [0, 0.35, 1],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 22,
                        right: 22,
                        bottom: 22,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                _StatusPill(
                                  label: salon.isActive
                                      ? 'Salon actif'
                                      : 'En attente',
                                  color: salon.isActive
                                      ? const Color(0xFF7BC59A)
                                      : palette.warning,
                                ),
                                const SizedBox(width: 8),
                                if (salon.isPopular)
                                  _StatusPill(
                                    label: 'Populaire',
                                    color: palette.gold,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              salon.name,
                              style: text.displayMedium?.copyWith(
                                color: Colors.white,
                                fontSize: 34,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Icon(
                                  Icons.location_on_rounded,
                                  color: Colors.white70,
                                  size: 15,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    _locationText(),
                                    style: text.bodySmall?.copyWith(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                GoldRating(
                                  rating: salon.rating,
                                  reviewCount: salon.reviewCount,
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
              SliverToBoxAdapter(
                child: ContentWidth(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 22, 22, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildQuickActions(context),
                        if (salon.description != null &&
                            salon.description!.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          Text(
                            salon.description!,
                            style: text.bodyMedium?.copyWith(
                              color: palette.muted,
                              height: 1.55,
                            ),
                          ),
                        ],
                        if (_slots.isNotEmpty && appState.canBook) ...[
                          const SizedBox(height: 26),
                          SectionHeader(
                            eyebrow: 'DISPONIBILITÉS',
                            title: 'Prochains créneaux',
                            subtitle: 'Réservez directement votre moment.',
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 44,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: _slots.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 10),
                              // Liquid Glass slot pills.
                              itemBuilder: (context, index) => LiquidGlass(
                                radius: 20,
                                blur: 14,
                                glow: 0.22,
                                frost: 0.12,
                                padding: EdgeInsets.zero,
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: () => startBookingFlow(
                                      context,
                                      salon,
                                      service: salon.services.isNotEmpty
                                          ? salon.services.first
                                          : null,
                                    ),
                                    borderRadius: BorderRadius.circular(20),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                      ),
                                      child: Center(
                                        child: Text(
                                          _slots[index].label,
                                          style: TextStyle(
                                            color: palette.ink,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                        if (images.isNotEmpty) ...[
                          const SizedBox(height: 26),
                          SectionHeader(
                            eyebrow: 'GALERIE',
                            title: 'L’ambiance',
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 166,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: images.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 12),
                              itemBuilder: (context, index) => GestureDetector(
                                onTap: () => _openGallery(images, index),
                                // Each photo sits inside a Liquid Glass frame.
                                child: LiquidGlass(
                                  radius: 22,
                                  blur: 14,
                                  glow: 0.24,
                                  frost: 0.06,
                                  padding: const EdgeInsets.all(4),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(18),
                                    child: SizedBox(
                                      width: 210,
                                      child: SalonImage(url: images[index]),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 28),
                        SectionHeader(
                          eyebrow: 'PRESTATIONS',
                          title: 'Services & tarifs',
                          subtitle: salon.services.isEmpty
                              ? null
                              : '${salon.services.length} soins disponibles',
                        ),
                        const SizedBox(height: 12),
                        if (salon.services.isEmpty)
                          LiquidGlass(
                            radius: 20,
                            blur: 16,
                            glow: 0.24,
                            frost: 0.08,
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.design_services_outlined,
                                  color: palette.goldDeep,
                                  size: 22,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Aucune prestation',
                                        style: text.labelLarge,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Ce salon n’a pas encore publié ses prestations.',
                                        style: text.bodySmall?.copyWith(
                                          color: palette.muted,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          for (final service in salon.services)
                            _ServiceTile(
                              service: service,
                              promotion: bestPromotionFor(
                                salon.promotions,
                                service.id,
                                service.price,
                              ),
                              onTap: appState.canBook
                                  ? () => startBookingFlow(
                                      context,
                                      salon,
                                      service: service,
                                    )
                                  : null,
                            ),
                        if (salon.professionals.isNotEmpty) ...[
                          const SizedBox(height: 28),
                          SectionHeader(
                            eyebrow: 'ÉQUIPE',
                            title: 'Professionnels',
                            subtitle:
                                '${salon.professionals.length} expert(s) à votre écoute',
                          ),
                          const SizedBox(height: 6),
                          if (salon.professionals.any((item) => item.isNew))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                'Les nouveaux talents sont signalés par un badge « Nouveau ».',
                                style: text.bodySmall?.copyWith(
                                  color: palette.muted,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          const SizedBox(height: 6),
                          SizedBox(
                            height: 154,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: salon.professionals.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 12),
                              itemBuilder: (context, index) {
                                final professional = salon.professionals[index];
                                return Semantics(
                                  button: true,
                                  label:
                                      'Voir le profil de ${professional.name}',
                                  // Premium dark glass professional card.
                                  child: SizedBox(
                                    width: 138,
                                    child: DarkGlassCard(
                                      radius: 20,
                                      blur: 14,
                                      padding: EdgeInsets.zero,
                                      child: Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                          onTap: () {
                                            Navigator.of(context).push(
                                              MaterialPageRoute<void>(
                                                builder: (_) =>
                                                    ProfessionalProfilePage(
                                                      professionalId:
                                                          professional.id,
                                                      initialName:
                                                          professional.name,
                                                      initialAvatarUrl:
                                                          professional
                                                              .avatarUrl,
                                                    ),
                                              ),
                                            );
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.all(12),
                                            child: Column(
                                              children: [
                                                GradientRingAvatar(
                                                  label: Formatters.initials(
                                                    professional.name,
                                                  ),
                                                  imageUrl:
                                                      professional.avatarUrl,
                                                  size: 48,
                                                  ringWidth: 2,
                                                  glow: 0.5,
                                                ),
                                                const SizedBox(height: 8),
                                                material.Text(
                                                  professional.name,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  textAlign: TextAlign.center,
                                                  style: text.labelLarge
                                                      ?.copyWith(
                                                        color: Colors.white,
                                                        fontSize: 11.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                ),
                                                const SizedBox(height: 1),
                                                material.Text(
                                                  professional.role,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  textAlign: TextAlign.center,
                                                  style: text.bodySmall
                                                      ?.copyWith(
                                                        color: Colors.white
                                                            .withValues(
                                                              alpha: 0.62,
                                                            ),
                                                        fontSize: 9.5,
                                                      ),
                                                ),
                                                const Spacer(),
                                                if (professional.reviewCount >
                                                    0)
                                                  RatingStars(
                                                    rating:
                                                        professional.rating ??
                                                        0,
                                                    reviewCount: professional
                                                        .reviewCount,
                                                    size: 10,
                                                    onDark: true,
                                                  )
                                                else
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 8,
                                                          vertical: 2,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color:
                                                          PremiumColors.gold,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            20,
                                                          ),
                                                    ),
                                                    child: const Text(
                                                      'Nouveau',
                                                      style: TextStyle(
                                                        color:
                                                            PremiumColors.ink,
                                                        fontSize: 8.5,
                                                        fontWeight:
                                                            FontWeight.w900,
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                        const SizedBox(height: 28),
                        _buildHours(context),
                        const SizedBox(height: 28),
                        _buildLocation(context),
                        const SizedBox(height: 28),
                        _buildReviews(context),
                        const SizedBox(height: 100),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildQuickActions(BuildContext context) {
    final palette = AppPalette.of(context);
    // Natural one-line height of a label (adapts to the user's text scale).
    final labelHeight = MediaQuery.textScalerOf(context).scale(16);
    // Fixed inner height shared by the four pills: same dimensions as the
    // original icon-over-label layout (20 icon + 5 gap + label + 13 padding
    // top and bottom), so every pill keeps the same height on every screen.
    final pillInnerHeight = 13 + 20 + 5 + labelHeight + 13;

    Widget action(IconData icon, String label, VoidCallback onTap) {
      return Expanded(
        // Liquid Glass pill for each quick action (Itinéraire, Appeler,
        // Message, Partager): translucent frosted surface with a lit border.
        child: LiquidGlass(
          radius: 18,
          blur: 18,
          glow: 0.32,
          frost: 0.14,
          padding: EdgeInsets.zero,
          // The Stack in LiquidGlass gives loose constraints: the SizedBox
          // fills the pill and the Center places the icon + label block in
          // the exact middle, both horizontally and vertically.
          child: SizedBox(
            height: pillInnerHeight,
            width: double.infinity,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(18),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Icon(icon, color: palette.goldDeep, size: 20),
                        const SizedBox(height: 5),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.center,
                          child: Text(
                            label,
                            maxLines: 1,
                            softWrap: false,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: palette.ink,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        if (salon.hasLocation) ...[
          action(Icons.directions_rounded, 'Itinéraire', _openInMaps),
          const SizedBox(width: 10),
        ],
        if (salon.phone != null &&
            salon.phone!.isNotEmpty &&
            appState.user?.role != UserRole.provider) ...[
          action(Icons.call_outlined, 'Appeler', _call),
          const SizedBox(width: 10),
        ],
        if (appState.user?.role != UserRole.provider) ...[
          action(Icons.chat_bubble_outline_rounded, 'Message', _message),
          const SizedBox(width: 10),
        ],
        action(Icons.ios_share_rounded, 'Partager', _share),
      ],
    );
  }

  Future<void> _message() async {
    var user = appState.user;
    if (user == null) {
      final signedIn = await Navigator.of(context)
          .push<bool>(MaterialPageRoute(builder: (_) => const LoginPage()));
      if (signedIn != true || !mounted) return;
      user = appState.user;
    }
    if (user == null) return;
    if (user.role == UserRole.provider) return;
    try {
      final conversation = await MessagesService().startConversation(
        salonId: salon.id,
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChatPage(
            conversationId: conversation.id,
            title: salon.name,
            subtitle: salon.city,
            imageUrl: salon.coverUrl,
          ),
        ),
      );
    } on ApiException catch (error) {
      _showSnack(error.message);
    } catch (_) {
      _showSnack('Impossible d’ouvrir la conversation.');
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _buildHours(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final today = DateTime.now().weekday % 7;
    final hours = salon.hours;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          eyebrow: 'HORAIRES',
          title: 'Quand nous trouver',
          subtitle: salon.openingHours.isEmpty
              ? 'Horaires non renseignés'
              : salon.openingHours == 'Fermé'
              ? 'Fermé'
              : 'Ouvert ${salon.openingHours}',
        ),
        const SizedBox(height: 12),
        // "Quand nous trouver" on a Liquid Glass panel.
        LiquidGlass(
          radius: 22,
          blur: 20,
          glow: 0.32,
          frost: 0.14,
          padding: const EdgeInsets.all(16),
          child: hours.isEmpty
              ? Text(
                  salon.openingHours.isEmpty
                      ? 'Horaires non renseignés.'
                      : salon.openingHours,
                  style: text.bodyMedium?.copyWith(color: palette.muted),
                )
              : Column(
                  children: [
                    for (final day in hours)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 48,
                              child: Text(
                                day.shortLabel,
                                style: text.labelMedium?.copyWith(
                                  color: day.dayOfWeek == today
                                      ? palette.goldDeep
                                      : palette.ink,
                                  fontWeight: day.dayOfWeek == today
                                      ? FontWeight.w900
                                      : FontWeight.w600,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                day.hoursLabel,
                                style: text.bodySmall?.copyWith(
                                  color: day.isClosed
                                      ? palette.muted
                                      : palette.inkSoft,
                                  fontWeight: day.dayOfWeek == today
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                            if (day.dayOfWeek == today)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.beigeSoft,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  'Aujourd’hui',
                                  style: TextStyle(
                                    color: palette.goldDeep,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildLocation(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(eyebrow: 'ADRESSE', title: 'Nous rendre visite'),
        const SizedBox(height: 12),
        // "Nous rendre visite" on a Liquid Glass panel (map clipped by glass).
        LiquidGlass(
          radius: 22,
          blur: 20,
          glow: 0.32,
          frost: 0.14,
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (salon.hasLocation)
                SizedBox(height: 190, child: _SalonMap(salon: salon)),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      color: palette.goldDeep,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            salon.address.isEmpty
                                ? _locationText()
                                : salon.address,
                            style: text.bodyMedium?.copyWith(
                              color: palette.ink,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            _locationText(),
                            style: text.bodySmall?.copyWith(
                              color: palette.muted,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (salon.hasLocation)
                      TextButton(
                        onPressed: _openInMaps,
                        child: const Text('Itinéraire'),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildReviews(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          eyebrow: 'AVIS',
          title: 'Ils en parlent',
          subtitle: salon.reviewCount == 0
              ? 'Pas encore d’avis'
              : '${salon.reviewCount} avis vérifiés',
        ),
        const SizedBox(height: 12),
        // Reviews panel on Liquid Glass.
        LiquidGlass(
          radius: 22,
          blur: 20,
          glow: 0.32,
          frost: 0.14,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (salon.reviewCount > 0) ...[
                Row(
                  children: [
                    Text(
                      salon.rating.toStringAsFixed(1),
                      style: text.displayMedium?.copyWith(fontSize: 40),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RatingStars(
                          rating: salon.rating,
                          reviewCount: salon.reviewCount,
                          size: 13,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Note globale du salon',
                          style: text.bodySmall?.copyWith(fontSize: 11),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              if (_loadingReviews)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_reviews.isEmpty)
                Text(
                  'Aucun avis pour le moment. Soyez le premier à partager votre expérience.',
                  style: text.bodySmall?.copyWith(color: palette.muted),
                )
              else
                for (final review in _reviews.take(3)) ...[
                  const Divider(height: 24),
                  Row(
                    children: [
                      AppAvatar(
                        label: Formatters.initials(review.authorName),
                        size: 38,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              review.authorName,
                              style: text.labelLarge?.copyWith(fontSize: 12.5),
                            ),
                            Text(
                              Formatters.shortDate(review.createdAt),
                              style: text.bodySmall?.copyWith(fontSize: 10),
                            ),
                          ],
                        ),
                      ),
                      RatingStars(
                        rating: review.rating.toDouble(),
                        showCount: false,
                        size: 11,
                      ),
                    ],
                  ),
                  if (review.comment != null &&
                      review.comment!.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      review.comment!,
                      style: text.bodyMedium?.copyWith(
                        color: palette.inkSoft,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    final palette = AppPalette.of(context);
    final googleOnly = salon.isGoogleImported && !salon.isBookable;
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.border)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  googleOnly
                      ? 'SOURCE'
                      : salon.minPrice == null
                      ? 'TARIF'
                      : 'À PARTIR DE',
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: 8.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                Text(
                  googleOnly
                      ? 'Google Maps'
                      : salon.minPrice == null
                      ? 'Sur devis'
                      : Formatters.price(salon.minPrice!),
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontSize: 19),
                ),
              ],
            ),
            const SizedBox(width: 16),
            Expanded(
              child: googleOnly
                  ? FilledButton(
                      onPressed: _openInMaps,
                      style: FilledButton.styleFrom(
                        backgroundColor: palette.action,
                        foregroundColor: palette.onAction,
                        minimumSize: const Size.fromHeight(52),
                      ),
                      child: const Text('Voir sur Google Maps'),
                    )
                  : !appState.canBook || !salon.isBookable
                  ? Container(
                      height: 52,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: palette.surfaceAlt,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: palette.border),
                      ),
                      child: Text(
                        appState.canBook
                            ? 'Prestations bientôt disponibles'
                            : 'Réservation réservée aux clients',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: palette.muted,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  : FilledButton(
                      onPressed: () => startBookingFlow(context, salon),
                      style: FilledButton.styleFrom(
                        backgroundColor: palette.action,
                        foregroundColor: palette.onAction,
                        minimumSize: const Size.fromHeight(52),
                      ),
                      child: const Text('Réserver maintenant'),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  String _locationText() {
    final base = [
      salon.district,
      salon.city,
    ].where((part) => part.isNotEmpty).join(', ');
    if (appState.hasUserLocation && salon.hasLocation) {
      final km = distanceKmBetween(
        appState.userLat!,
        appState.userLng!,
        salon.latitude!,
        salon.longitude!,
      );
      return '$base · ${km < 10 ? km.toStringAsFixed(1) : km.round()} km';
    }
    return base;
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.onTap,
    this.color = Colors.white,
  });

  final IconData icon;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Material(
        color: Colors.black.withValues(alpha: 0.35),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(icon, color: color, size: 20),
          ),
        ),
      ),
    );
  }
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({required this.service, this.promotion, this.onTap});

  final Service service;
  final SalonPromotion? promotion;

  /// Null for provider accounts: services are shown as information only.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      // Service & price row on a Liquid Glass surface.
      child: LiquidGlass(
        radius: 20,
        blur: 16,
        glow: 0.24,
        frost: 0.08,
        padding: EdgeInsets.zero,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Row(
                children: [
                  ServiceGlyphBadge(
                    kind: serviceKindForName(service.name),
                    size: 40,
                    radius: 12,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          service.name,
                          style: text.titleSmall?.copyWith(fontSize: 13.5),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          Formatters.duration(service.durationMin),
                          style: text.bodySmall?.copyWith(fontSize: 11),
                        ),
                        if (promotion != null) ...[
                          const SizedBox(height: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: palette.gold.withValues(
                                alpha: palette.isDark ? 0.24 : 0.14,
                              ),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.local_offer_rounded,
                                  color: palette.goldDeep,
                                  size: 10,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: material.Text(
                                    '${promotion!.title} · ${promotion!.valueLabel}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: palette.goldDeep,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (promotion != null) ...[
                        Text(
                          Formatters.price(
                            promotion!.priceFor(service.price),
                          ),
                          style: text.titleSmall?.copyWith(
                            color: palette.goldDeep,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          Formatters.price(service.price),
                          style: text.bodySmall?.copyWith(
                            color: palette.muted,
                            fontSize: 10,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                      ] else
                        Text(
                          Formatters.price(service.price),
                          style: text.titleSmall?.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                    ],
                  ),
                  if (onTap != null) ...[
                    const SizedBox(width: 8),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: palette.goldDeep,
                      size: 13,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SalonMap extends StatelessWidget {
  const _SalonMap({required this.salon});

  final Salon salon;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final point = LatLng(salon.latitude!, salon.longitude!);
    return FlutterMap(
      options: MapOptions(
        initialCenter: point,
        initialZoom: 15,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.lhla9.app',
        ),
        MarkerLayer(
          markers: [
            Marker(
              point: point,
              width: 44,
              height: 44,
              child: Container(
                decoration: BoxDecoration(
                  color: palette.ink,
                  shape: BoxShape.circle,
                  border: Border.all(color: palette.gold, width: 3),
                ),
                child: Icon(
                  Icons.storefront_rounded,
                  color: palette.isDark ? palette.background : Colors.white,
                  size: 20,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _GalleryViewer extends StatefulWidget {
  const _GalleryViewer({required this.images, required this.initialIndex});

  final List<String> images;
  final int initialIndex;

  @override
  State<_GalleryViewer> createState() => _GalleryViewerState();
}

class _GalleryViewerState extends State<_GalleryViewer> {
  late final PageController _controller = PageController(
    initialPage: widget.initialIndex,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        PageView.builder(
          controller: _controller,
          itemCount: widget.images.length,
          itemBuilder: (_, index) => InteractiveViewer(
            minScale: 1,
            maxScale: 4,
            child: Center(
              child: SalonImage(url: widget.images[index], fit: BoxFit.contain),
            ),
          ),
        ),
        PositionedDirectional(
          top: 40,
          end: 12,
          child: IconButton.filled(
            tooltip: tr(context, 'Fermer'),
            style: IconButton.styleFrom(backgroundColor: Colors.black54),
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, color: Colors.white),
          ),
        ),
      ],
    );
  }
}
