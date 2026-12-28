import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/material.dart' as material;
import 'package:flutter_map/flutter_map.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_text.dart';

import '../models/message.dart';
import '../services/api_client.dart';
import '../services/chat_realtime_service.dart';
import '../services/messages_service.dart';
import '../services/owner_service.dart';
import '../services/owner_tools_service.dart';
import '../services/reviews_service.dart';
import '../state/app_state.dart';
import '../state/favorites_inbox.dart';
import '../state/messages_inbox.dart';
import '../state/notifications_inbox.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/city_picker.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/rating_stars.dart';
import '../widgets/salon_image.dart';
import '../widgets/service_category_icon.dart';
import 'chat_page.dart';
import 'conversations_page.dart';
import 'main_shell.dart';
import 'notifications_page.dart';
import 'owner_add_branch_page.dart';
import 'owner_business_reports_page.dart';
import 'owner_departments_page.dart';
import 'owner_location_page.dart';
import 'owner_promotions_page.dart';
import 'owner_stats_page.dart';
import 'owner_team_page.dart';
import 'publish_post_page.dart';

class CoiffeurPage extends StatefulWidget {
  const CoiffeurPage({
    super.key,
    this.service,
    this.tools,
    this.focusBookings = false,
  });

  /// Injectable for tests; defaults to the HTTP-backed implementation.
  final OwnerService? service;

  /// PRO/BUSINESS tools (promotions, stats, team...), injectable for tests.
  final OwnerToolsService? tools;

  /// When opened from the Réservations destination, jump to the section that
  /// lists the salon's customer requests.
  final bool focusBookings;

  @override
  State<CoiffeurPage> createState() => _CoiffeurPageState();
}

class _CoiffeurPageState extends State<CoiffeurPage> {
  static const _ink = Color(0xFF151515);
  static const _muted = Color(0xFF6F6A61);
  static const _green = Color(0xFF2F7D5A);

  final GlobalKey _bookingsKey = GlobalKey();

  /// Accent colours follow the global men/women/neutral mood.
  Color get _accent => AppPalette.of(context).accent;
  Color get _onAccent => AppPalette.of(context).onAccent;

  /// A pale accent wash that stays light on this page's white cards, even in
  /// the app's dark mode.
  Color get _accentSoft =>
      Color.alphaBlend(_accent.withValues(alpha: 0.12), Colors.white);

  /// Deep editorial header, tinted for the active mood.
  List<Color> get _heroGradient => switch (AppPalette.of(context).gender) {
    AppGenderTheme.men => const [Color(0xFF1D2C3D), Color(0xFF35516F)],
    AppGenderTheme.women => const [Color(0xFF35202A), Color(0xFF5D3647)],
    AppGenderTheme.neutral => const [Color(0xFF292737), Color(0xFF403958)],
  };

  late final OwnerService _service;
  late final OwnerToolsService _tools;
  List<OwnerSalon> _salons = const [];
  OwnerSalon? _selected;
  List<OwnerBooking> _bookings = const [];
  List<ConversationSummary> _conversations = const [];
  List<SalonReview> _reviews = const [];
  List<OwnerServiceItem> _services = const [];
  List<OwnerHours> _hours = const [];
  bool _loadingReviews = false;
  bool _loadingServices = false;
  final Set<String> _savingServices = {};
  Timer? _bookingsRefresh;
  String? _bookingFilter;
  bool _loading = true;
  bool _loadingBookings = false;
  bool _uploadingPhotos = false;
  String? _error;
  String? _bookingsError;
  String? _servicesError;
  String? _hoursError;
  String? _reviewsError;
  String? _conversationsError;
  final Set<String> _savingStaff = {};
  final Set<String> _confirmingBookings = {};

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? ApiOwnerService();
    _tools = widget.tools ?? ApiOwnerToolsService();
    notificationsInbox.start();
    messagesInbox.start();
    favoritesInbox.start();
    chatRealtime.start();
    _load();
    // New client reservations must appear without a manual refresh. Silent:
    // the list stays visible instead of flashing a spinner every 15 s.
    _bookingsRefresh = Timer.periodic(const Duration(seconds: 15), (_) {
      final salon = _selected;
      if (mounted && salon != null) _loadBookings(salon, silent: true);
    });
  }

  @override
  void dispose() {
    _bookingsRefresh?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final salons = await _service.mySalons();
      if (!mounted) return;
      setState(() {
        _salons = salons;
        // Keep the branch the owner is working on across refreshes; only fall
        // back to the first salon when it disappeared or nothing was selected.
        final previousId = _selected?.id;
        OwnerSalon? next;
        for (final salon in salons) {
          if (salon.id == previousId) {
            next = salon;
            break;
          }
        }
        _selected = next ?? (salons.isNotEmpty ? salons.first : null);
        _loading = false;
      });
      if (_selected != null) await _loadBookings(_selected!);
      await _loadConversations();
      if (_selected != null) {
        await _loadReviews(_selected!);
        await _loadServices(_selected!);
        await _loadHours(_selected!);
      }
      _focusBookings();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Impossible de charger votre espace professionnel.';
        _loading = false;
      });
    }
  }

  Future<void> _openTeam(OwnerSalon salon) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OwnerTeamPage(
          salonId: salon.id,
          salonName: salon.name,
          services: _services,
          salonHours: _hours,
          tools: _tools,
        ),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _createFirstSalon() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => OwnerAddBranchPage(firstSalon: true, tools: _tools),
      ),
    );
    if (created == true && mounted) {
      await _load();
      await appState.retry();
      _showMessage('Établissement créé. Vous pouvez ajouter vos prestations.');
    }
  }

  /// New customer requests first, then confirmed, then closed bookings.
  /// Within a group, upcoming appointments are soonest-first and closed ones
  /// are most-recent-first.
  static int _bookingRank(String status) => switch (status) {
    'PENDING' => 0,
    'CONFIRMED' => 1,
    'COMPLETED' => 2,
    'CANCELLED' || 'REJECTED' || 'NO_SHOW' => 3,
    _ => 4,
  };

  static int _compareBookings(OwnerBooking a, OwnerBooking b) {
    final rank = _bookingRank(a.status);
    final byRank = rank.compareTo(_bookingRank(b.status));
    if (byRank != 0) return byRank;
    if (rank >= 2) return b.startAt.compareTo(a.startAt);
    return a.startAt.compareTo(b.startAt);
  }

  void _focusBookings() {
    if (!widget.focusBookings) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final sectionContext = _bookingsKey.currentContext;
      if (!mounted || sectionContext == null) return;
      Scrollable.ensureVisible(
        sectionContext,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
        alignment: 0.08,
      );
    });
  }

  int _bookingsRequest = 0;

  Future<void> _loadBookings(OwnerSalon salon, {bool silent = false}) async {
    if (!mounted) return;
    final request = ++_bookingsRequest;
    if (!silent) {
      setState(() {
        _loadingBookings = true;
        _bookingsError = null;
        _bookings = const [];
      });
    }
    try {
      final bookings = await _service.bookings(salon.id);
      if (!mounted || _selected?.id != salon.id || request != _bookingsRequest) {
        return;
      }
      setState(() {
        _bookings = [...bookings]..sort(_compareBookings);
        _loadingBookings = false;
        _bookingsError = null;
      });
    } on ApiException catch (error) {
      if (!mounted || _selected?.id != salon.id || request != _bookingsRequest) {
        return;
      }
      setState(() {
        // A failed background refresh keeps the list already on screen.
        if (!silent || _bookings.isEmpty) _bookingsError = error.message;
        _loadingBookings = false;
      });
    } catch (_) {
      if (!mounted || _selected?.id != salon.id || request != _bookingsRequest) {
        return;
      }
      setState(() {
        if (!silent || _bookings.isEmpty) {
          _bookingsError = 'Impossible de charger les demandes.';
        }
        _loadingBookings = false;
      });
    }
  }

  Future<void> _selectSalon(OwnerSalon salon) async {
    if (salon.id == _selected?.id) return;
    setState(() {
      _selected = salon;
      _reviews = const [];
      _services = const [];
      _hours = const [];
      _reviewsError = null;
      _servicesError = null;
      _hoursError = null;
    });
    await Future.wait([
      _loadBookings(salon),
      _loadReviews(salon),
      _loadServices(salon),
      _loadHours(salon),
    ]);
  }

  Future<void> _toggleStaff(OwnerStaff staff, bool value) async {
    if (_savingStaff.contains(staff.id)) return;
    setState(() => _savingStaff.add(staff.id));
    try {
      final updated = await _service.setStaffActive(staff.id, value);
      if (!mounted) return;
      setState(() {
        final salonIndex = _salons.indexWhere(
          (salon) => salon.id == _selected?.id,
        );
        if (salonIndex >= 0) {
          final salon = _salons[salonIndex];
          final staffIndex = salon.staff.indexWhere(
            (member) => member.id == staff.id,
          );
          if (staffIndex >= 0) {
            final staff = [...salon.staff];
            staff[staffIndex] = updated;
            final updatedSalon = salon.copyWith(staff: staff);
            _salons = [..._salons]..[salonIndex] = updatedSalon;
            _selected = updatedSalon;
          }
        }
      });
      _showMessage(
        '${updated.name} est maintenant ${updated.isActive ? 'actif' : 'inactif'}.',
      );
    } on ApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Impossible de modifier ce professionnel.');
    } finally {
      if (mounted) setState(() => _savingStaff.remove(staff.id));
    }
  }

  Future<void> _changeBookingStatus(
    OwnerBooking booking,
    String status, {
    String? successMessage,
  }) async {
    if (_confirmingBookings.contains(booking.id)) return;
    setState(() => _confirmingBookings.add(booking.id));
    try {
      final updated = await _service.setBookingStatus(booking.id, status);
      if (!mounted) return;
      setState(() {
        // Invalidate any background poll that started before this change so
        // its older snapshot cannot overwrite the new status.
        _bookingsRequest++;
        final index = _bookings.indexWhere((item) => item.id == updated.id);
        if (index >= 0) {
          _bookings = [..._bookings]..[index] = updated;
        }
      });
      _showMessage(successMessage ?? 'Réservation mise à jour.');
    } on ApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Impossible de modifier cette réservation.');
    } finally {
      if (mounted) setState(() => _confirmingBookings.remove(booking.id));
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.focusBookings ? 'Réservations' : 'Espace professionnel',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        centerTitle: false,
        actions: [
          // After a professional sign-up this page is the root route, so
          // there is no back arrow. Give a visible way back to the client
          // home page (bottom nav: home, search, favourites, bookings).
          if (!canPop)
            TextButton.icon(
              onPressed: () => Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(builder: (_) => const MainShell()),
              ),
              icon: const Icon(Icons.home_outlined, size: 18),
              label: Text(context.tr('Accueil')),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          if (_selected != null)
            IconButton(
              tooltip: 'Publier dans le feed',
              onPressed: () async {
                final published = await Navigator.of(context).push<bool>(
                  MaterialPageRoute<bool>(
                    builder: (_) => PublishPostPage(
                      salonId: _selected!.id,
                      salonName: _selected!.name,
                                ),
                  ),
                );
                if (!mounted) return;
                if (published == true && mounted) {
                  _showMessage('Publication ajoutée au feed.');
                }
              },
              icon: const Icon(Icons.add_a_photo_outlined),
            ),
          ListenableBuilder(
            listenable: notificationsInbox,
            builder: (context, _) {
              final unread = notificationsInbox.unreadCount;
              return IconButton(
                tooltip: context.tr('Notifications'),
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const NotificationsPage(),
                    ),
                  );
                  if (mounted && _selected != null) {
                    await _loadBookings(_selected!);
                  }
                },
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(Icons.notifications_none_rounded),
                    if (unread > 0)
                      PositionedDirectional(
                        top: -5,
                        end: -5,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: _accent,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Text(
                            unread > 99 ? '99+' : '$unread',
                            style: TextStyle(
                              color: _onAccent,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(child: ContentWidth(child: _buildBody())),
    );
  }

  Widget _buildBody() {
    if (appState.user == null) {
      return const Center(
        child: Text('Connectez-vous avec un compte professionnel.'),
      );
    }
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return _buildMessage(
        icon: Icons.cloud_off_rounded,
        title: 'Serveur injoignable',
        message: _error!,
        action: FilledButton(onPressed: _load, child: const Text('Réessayer')),
      );
    }
    final salon = _selected;
    if (salon == null) {
      return _buildMessage(
        icon: Icons.storefront_rounded,
        title: 'Aucun établissement',
        message: 'Créez votre premier établissement pour accéder à vos prestations, vos réservations et vos outils professionnels.',
        action: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FilledButton.icon(
              onPressed: _createFirstSalon,
              icon: const Icon(Icons.add_business_outlined, size: 18),
              label: const Text('Créer mon établissement'),
            ),
            TextButton(onPressed: _load, child: const Text('Actualiser')),
          ],
        ),
      );
    }
    final palette = AppPalette.of(context);

    if (widget.focusBookings) {
      return _buildBookingsOnly(salon);
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
        children: [
          _buildSalonCard(salon),
          const SizedBox(height: 14),
          _buildOwnerTools(salon),
          const SizedBox(height: 18),
          _buildLocationSection(salon),
          const SizedBox(height: 18),
          Row(
            key: _bookingsKey,
            children: [
              Expanded(
                child: Text(
                  'Réservations',
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              if (_loadingBookings)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${_bookings.where((item) => item.isPending).length} à confirmer',
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final filter in _bookingFilters)
                  Builder(
                    builder: (context) {
                      final selected = _bookingFilter == filter.status;
                      return Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: FilterChip(
                          label: Text(filter.label),
                          selected: selected,
                          selectedColor: palette.beigeSoft,
                          backgroundColor: palette.surface,
                          side: BorderSide(color: palette.border),
                          labelStyle: TextStyle(
                            color: selected ? _ink : palette.ink,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                          onSelected: (_) =>
                              setState(() => _bookingFilter = filter.status),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _buildBookings(),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Messages',
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              TextButton(
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ConversationsPage(),
                    ),
                  );
                  if (mounted) await _loadConversations();
                },
                child: const Text('Voir tout'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          _buildConversations(salon),
          const SizedBox(height: 22),
          _buildPhotosSection(salon),
          const SizedBox(height: 20),
          _buildServicesSection(salon),
          const SizedBox(height: 20),
          _buildHoursSection(salon),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Professionnels',
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Ajouter un employé',
                visualDensity: VisualDensity.compact,
                onPressed: () => _openTeam(salon),
                icon: const Icon(
                  Icons.person_add_alt_1_outlined,
                  size: 19,
                  color: _ink,
                ),
              ),
              Text(
                '${salon.staff.where((member) => member.isActive).length} actif(s)',
                style: TextStyle(
                  color: palette.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Activez un professionnel pour le rendre visible aux clients.',
            style: TextStyle(color: palette.muted, fontSize: 12.5),
          ),
          const SizedBox(height: 12),
          if (salon.staff.isEmpty)
            _buildEmptyCard('Aucun professionnel dans ce salon.')
          else
            for (final staff in salon.staff) ...[
              _buildStaffCard(staff),
              const SizedBox(height: 10),
            ],
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Avis reçus',
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              RatingStars(
                rating: salon.ratingAvg,
                reviewCount: salon.ratingCount,
                size: 12,
              ),
            ],
          ),
          const SizedBox(height: 8),
          _buildReviews(),
        ],
      ),
    );
  }

  /// When opened from the "Réservations" destination, show only the salon's
  /// customer requests — not the full professional space (hours, services…).
  Widget _buildBookingsOnly(OwnerSalon salon) {
    final palette = AppPalette.of(context);
    final pending = _bookings.where((item) => item.isPending).length;
    return RefreshIndicator(
      onRefresh: () async {
        await _loadBookings(salon);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
        children: [
          LiquidGlass(
            forceLight: true,
            radius: 24,
            blur: 20,
            glow: 0.4,
            frost: 0.16,
            padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Réservations',
                        style: TextStyle(
                          color: _ink,
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Les demandes de rendez-vous de votre salon.',
                        style: TextStyle(color: _muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                if (_loadingBookings)
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: pending > 0
                          ? palette.accent.withValues(alpha: 0.12)
                          : palette.surfaceAlt,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$pending à confirmer',
                      style: TextStyle(
                        color: pending > 0 ? palette.accentDeep : _muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (_salons.length > 1) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: palette.border),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: salon.id,
                  isExpanded: true,
                  dropdownColor: palette.surface,
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  items: [
                    for (final item in _salons)
                      DropdownMenuItem(value: item.id, child: Text(item.name)),
                  ],
                  onChanged: (id) {
                    OwnerSalon? picked;
                    for (final item in _salons) {
                      if (item.id == id) {
                        picked = item;
                        break;
                      }
                    }
                    if (picked != null) _selectSalon(picked);
                  },
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final filter in _bookingFilters)
                  Builder(
                    builder: (context) {
                      final selected = _bookingFilter == filter.status;
                      return Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: FilterChip(
                          label: Text(filter.label),
                          selected: selected,
                          selectedColor: palette.beigeSoft,
                          backgroundColor: palette.surface,
                          side: BorderSide(color: palette.border),
                          labelStyle: TextStyle(
                            color: selected ? _ink : palette.ink,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                          onSelected: (_) =>
                              setState(() => _bookingFilter = filter.status),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _buildBookings(),
        ],
      ),
    );
  }

  Widget _buildSalonCard(OwnerSalon salon) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: _heroGradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: _accentSoft,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Center(
                  child: Text(
                    Formatters.initials(salon.name),
                    style: const TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      salon.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        salon.district,
                        salon.city,
                      ].where((part) => part.isNotEmpty).join(', '),
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: (salon.isApproved ? _green : Colors.orange).withValues(
                    alpha: 0.22,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  salon.isApproved ? 'Salon actif' : 'En attente',
                  style: TextStyle(
                    color: salon.isApproved
                        ? const Color(0xFF9FE1B2)
                        : Colors.orangeAccent,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          if (salon.businessCategories.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final category in salon.businessCategories)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _businessCategoryLabel(category),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (salon.specialties.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Spécialités : ${salon.specialties.join(' · ')}',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ],
          if (_salons.length > 1) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: salon.id,
                  isExpanded: true,
                  dropdownColor: _heroGradient.last,
                  iconEnabledColor: Colors.white54,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  items: [
                    for (final item in _salons)
                      DropdownMenuItem(value: item.id, child: Text(item.name)),
                  ],
                  onChanged: (id) {
                    OwnerSalon? picked;
                    for (final item in _salons) {
                      if (item.id == id) {
                        picked = item;
                        break;
                      }
                    }
                    if (picked != null) _selectSalon(picked);
                  },
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              onPressed: () => _editSalon(salon),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: const Text(
                'Modifier l’établissement',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editSalon(OwnerSalon salon) async {
    final name = TextEditingController(text: salon.name);
    final city = TextEditingController(text: salon.city);
    final address = TextEditingController(text: salon.address);
    final phone = TextEditingController(text: salon.phone ?? '');
    final description = TextEditingController();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Modifier l’établissement',
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: name,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: sheetContext.tr('Nom de l’établissement'),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: city,
                  readOnly: true,
                  onTap: () async {
                    final picked = await showCityPicker(
                      sheetContext,
                      state: appState,
                    );
                    if (picked != null) city.text = picked;
                  },
                  decoration: InputDecoration(
                    labelText: sheetContext.tr('Ville'),
                    suffixIcon: const Icon(Icons.expand_more_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: address,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: sheetContext.tr('Adresse professionnelle'),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: sheetContext.tr('Téléphone'),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: description,
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: sheetContext.tr('Présentation (facultatif)'),
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () => Navigator.of(sheetContext).pop(true),
                  child: Text(sheetContext.tr('Enregistrer')),
                ),
              ],
            ),
          ),
        );
      },
    );
    final nameValue = name.text.trim();
    final cityValue = city.text.trim();
    final addressValue = address.text.trim();
    final phoneValue = phone.text.trim();
    final descriptionValue = description.text.trim();
    name.dispose();
    city.dispose();
    address.dispose();
    phone.dispose();
    description.dispose();
    if (saved != true || !mounted) return;
    try {
      await _service.updateSalon(
        salon.id,
        name: nameValue.isEmpty ? null : nameValue,
        cityName: cityValue.isEmpty ? null : cityValue,
        address: addressValue.isEmpty ? null : addressValue,
        phone: phoneValue,
        description: descriptionValue.isEmpty ? null : descriptionValue,
      );
      await _load();
      await appState.retry();
      _showMessage('Établissement mis à jour.');
    } on ApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Impossible de mettre à jour l’établissement.');
    }
  }

  Widget _buildLocationSection(OwnerSalon salon) {
    final hasLocation = salon.latitude != null && salon.longitude != null;
    if (!hasLocation) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF6E8),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE9C98F)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(
                  Icons.location_off_rounded,
                  color: Color(0xFFB26A00),
                  size: 22,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Localisation obligatoire',
                        style: TextStyle(
                          color: _ink,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Ajoutez la position exacte de votre salon pour apparaître sur la carte.',
                        style: TextStyle(
                          color: _muted,
                          fontSize: 11.5,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => _editLocation(salon),
              icon: const Icon(Icons.map_outlined, size: 18),
              label: const Text('Définir la localisation'),
            ),
          ],
        ),
      );
    }

    final point = LatLng(salon.latitude!, salon.longitude!);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEDECF1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Localisation exacte',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Votre salon apparaît à cette position sur la carte.',
                      style: TextStyle(color: _muted, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => _editLocation(salon),
                child: const Text('Modifier'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              height: 150,
              child: IgnorePointer(
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: point,
                    initialZoom: 16,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.none,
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
                        Marker(
                          point: point,
                          width: 40,
                          height: 40,
                          child: Icon(
                            Icons.location_on_rounded,
                            color: _accent,
                            size: 40,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editLocation(OwnerSalon salon) async {
    final point = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(
        builder: (_) => OwnerLocationPage(
          initial: salon.latitude != null && salon.longitude != null
              ? LatLng(salon.latitude!, salon.longitude!)
              : null,
        ),
      ),
    );
    if (point == null || !mounted) return;
    try {
      await _service.updateSalon(
        salon.id,
        latitude: point.latitude,
        longitude: point.longitude,
      );
      await _load();
      await appState.retry();
      _showMessage('Position enregistrée.');
    } on ApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Impossible d’enregistrer la position.');
    }
  }

  Future<void> _loadServices(OwnerSalon salon) async {
    if (!mounted) return;
    setState(() {
      _loadingServices = true;
      _servicesError = null;
    });
    try {
      final services = await _service.services(salon.id);
      if (!mounted || _selected?.id != salon.id) return;
      setState(() {
        _services = services;
        _servicesError = null;
      });
    } catch (_) {
      // Do not show the "create your first service" CTA on a load failure.
      if (!mounted || _selected?.id != salon.id) return;
      setState(() => _servicesError = 'Impossible de charger vos prestations.');
    } finally {
      if (mounted && _selected?.id == salon.id) {
        setState(() => _loadingServices = false);
      }
    }
  }

  Future<void> _loadHours(OwnerSalon salon) async {
    if (!mounted) return;
    try {
      final hours = await _service.openingHours(salon.id);
      if (!mounted || _selected?.id != salon.id) return;
      setState(() {
        _hours = hours;
        _hoursError = null;
      });
    } catch (_) {
      if (!mounted || _selected?.id != salon.id) return;
      setState(() => _hoursError = 'Impossible de charger vos horaires.');
    }
  }

  Widget _buildServicesSection(OwnerSalon salon) {
    return LiquidGlass(
      forceLight: true,
      radius: 20,
      blur: 18,
      glow: 0.32,
      frost: 0.12,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Prestations',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Vos services visibles par les clients.',
                      style: TextStyle(color: _muted, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              if (_loadingServices)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                TextButton.icon(
                  onPressed: () => _editService(salon, null),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text(
                    'Ajouter',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (_servicesError != null && _services.isEmpty)
            _buildSectionError(_servicesError!, () => _loadServices(salon))
          else if (_services.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _accentSoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.design_services_outlined,
                    color: _accent,
                    size: 28,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Ajoutez votre première prestation pour recevoir des réservations.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _muted,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (salon.specialties.isNotEmpty)
                        FilledButton.tonalIcon(
                          onPressed: () => _generateServices(salon),
                          icon: const Icon(
                            Icons.auto_awesome_rounded,
                            size: 16,
                          ),
                          label: const Text(
                            'Créer depuis mes spécialités',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      TextButton(
                        onPressed: () => _editService(salon, null),
                        child: const Text('Ajouter manuellement'),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else
            for (final service in _services)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _serviceTile(salon, service),
              ),
        ],
      ),
    );
  }

  Widget _serviceTile(OwnerSalon salon, OwnerServiceItem service) {
    final saving = _savingServices.contains(service.id);
    return LiquidGlass(
      forceLight: true,
      radius: 14,
      blur: 12,
      glow: 0.18,
      frost: 0.12,
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: saving ? null : () => _editService(salon, service),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                ServiceGlyphBadge(
                  kind: serviceKindForName(service.name),
                  size: 38,
                  radius: 12,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        service.name,
                        style: TextStyle(
                          color: service.isActive ? _ink : _muted,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${Formatters.price(service.price)} · '
                        '${Formatters.duration(service.durationMinutes)}',
                        style: const TextStyle(color: _muted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                if (saving)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Semantics(
                    label: context.tr('Activer ou désactiver ${service.name}'),
                    child: Switch(
                      value: service.isActive,
                      activeTrackColor: const Color(0xFF9FE1B2),
                      onChanged: (value) => _toggleService(service, value),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _toggleService(OwnerServiceItem service, bool active) async {
    if (_savingServices.contains(service.id)) return;
    setState(() => _savingServices.add(service.id));
    try {
      final updated = await _service.setServiceActive(service.id, active);
      if (!mounted) return;
      setState(() {
        _services = [
          for (final item in _services)
            if (item.id == updated.id) updated else item,
        ];
      });
      await appState.retry();
    } on ApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Impossible de modifier la prestation.');
    } finally {
      if (mounted) setState(() => _savingServices.remove(service.id));
    }
  }

  Future<void> _editService(OwnerSalon salon, OwnerServiceItem? service) async {
    List<DepartmentInfo> departments = const [];
    try {
      departments = await _tools.departments(salon.id);
    } catch (_) {}
    if (!mounted) return;
    // The sheet owns its text controllers and disposes them with its route so
    // the closing animation never rebuilds a disposed controller.
    final form = await showModalBottomSheet<_ServiceFormData>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) =>
          _ServiceEditorSheet(service: service, departments: departments),
    );
    if (form == null || !mounted) return;

    try {
      if (service == null) {
        await _service.createService(
          salon.id,
          name: form.name,
          description: form.description,
          price: form.price,
          durationMinutes: form.durationMinutes,
          isActive: true,
          departmentId: form.departmentId,
        );
      } else {
        await _service.updateService(
          service.id,
          name: form.name,
          description: form.description,
          price: form.price,
          durationMinutes: form.durationMinutes,
          departmentId: form.departmentId,
        );
      }
      await _loadServices(salon);
      await appState.retry();
      _showMessage('Prestation enregistrée.');
    } on ApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Impossible d’enregistrer la prestation.');
    }
  }

  Future<void> _generateServices(OwnerSalon salon) async {
    final specialties = salon.specialties
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toSet()
        .toList();
    if (specialties.isEmpty) return;

    final form = await showDialog<_GenerateServicesData>(
      context: context,
      builder: (dialogContext) => const _GenerateServicesDialog(),
    );
    if (form == null || !mounted) return;

    setState(() => _loadingServices = true);
    var created = 0;
    try {
      for (final name in specialties) {
        await _service.createService(
          salon.id,
          name: name,
          price: form.price,
          durationMinutes: form.durationMinutes,
          isActive: true,
        );
        created += 1;
      }
      await _loadServices(salon);
      await appState.retry();
      _showMessage(
        created == 1 ? 'Prestation créée.' : '$created prestations créées.',
      );
    } on ApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Impossible de créer les prestations.');
    } finally {
      if (mounted) setState(() => _loadingServices = false);
    }
  }

  Widget _buildHoursSection(OwnerSalon salon) {
    final sorted = [..._hours]
      ..sort((a, b) => a.dayOfWeek.compareTo(b.dayOfWeek));
    return LiquidGlass(
      forceLight: true,
      radius: 20,
      blur: 18,
      glow: 0.32,
      frost: 0.12,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Horaires d’ouverture',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Les clients réservent dans ces créneaux.',
                      style: TextStyle(color: _muted, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => _editHours(salon),
                child: const Text('Modifier'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (_hoursError != null && sorted.isEmpty)
            _buildSectionError(_hoursError!, () => _loadHours(salon))
          else if (sorted.isEmpty)
            const Text(
              'Horaires non renseignés.',
              style: TextStyle(color: _muted, fontSize: 12),
            )
          else
            for (final hour in sorted)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _editHours(salon),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.42),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.66),
                    ),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 46,
                        child: Text(
                          _dayLabel(hour.dayOfWeek),
                          style: const TextStyle(
                            color: _ink,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          _hoursRangeLabel(hour),
                          style: TextStyle(
                            color: hour.isClosed ? _muted : _ink,
                            fontSize: 12,
                            fontWeight: hour.isClosed
                                ? FontWeight.w500
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: hour.isClosed
                              ? _muted.withValues(alpha: 0.5)
                              : _green,
                          boxShadow: hour.isClosed
                              ? null
                              : [
                                  BoxShadow(
                                    color: _green.withValues(alpha: 0.35),
                                    blurRadius: 6,
                                  ),
                                ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  String _dayLabel(int dayOfWeek) =>
      const ['Dim', 'Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam'][dayOfWeek % 7];

  String _hhmm(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
      '${(minutes % 60).toString().padLeft(2, '0')}';

  String _hoursRangeLabel(OwnerHours hour) {
    if (hour.isClosed) return 'Fermé';
    if (hour.opensAtMinutes <= 0 && hour.closesAtMinutes >= 24 * 60) {
      return '24h/24';
    }
    return '${_hhmm(hour.opensAtMinutes)} – ${_hhmm(hour.closesAtMinutes)}';
  }

  /// The Material time picker only understands 00:00–23:59. A closing time
  /// of 24:00 (end of day) is opened as 00:00 and mapped back on confirm.
  TimeOfDay _hoursPickerTime(int minutes, {required bool closing}) {
    final total = minutes.clamp(0, 24 * 60);
    if (closing && total >= 24 * 60) {
      return const TimeOfDay(hour: 0, minute: 0);
    }
    return TimeOfDay(hour: (total ~/ 60) % 24, minute: total % 60);
  }

  int _minutesFromPicker(TimeOfDay time, {required bool closing}) {
    final minutes = time.hour * 60 + time.minute;
    // Picking 00:00 as the closing time means the end of the day (24:00).
    if (closing && minutes == 0) return 24 * 60;
    return minutes;
  }

  Future<void> _editHours(OwnerSalon salon) async {
    final drafts =
        _hours.isEmpty
              ? [
                  for (var day = 0; day < 7; day++)
                    OwnerHours(
                      dayOfWeek: day,
                      isClosed: false,
                      opensAtMinutes: 9 * 60,
                      closesAtMinutes: 19 * 60,
                    ),
                ]
              : [for (final hour in _hours) hour.copyWith()]
          ..sort((a, b) => a.dayOfWeek.compareTo(b.dayOfWeek));

    String? hoursError;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Horaires d’ouverture',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Définissez vos jours et heures de réservation.',
                        style: TextStyle(
                          color: Theme.of(context).textTheme.bodySmall?.color,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 14),
                      for (var index = 0; index < drafts.length; index++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 42,
                                child: Text(
                                  _dayLabel(drafts[index].dayOfWeek),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: drafts[index].isClosed
                                    ? Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                        child: Text(
                                          context.tr('Fermé'),
                                          style: TextStyle(
                                            color: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.color,
                                            fontSize: 12,
                                          ),
                                        ),
                                      )
                                    : Row(
                                        children: [
                                          TextButton(
                                            onPressed: () async {
                                              final picked =
                                                  await showTimePicker(
                                                    context: context,
                                                    initialTime: _hoursPickerTime(
                                                      drafts[index]
                                                          .opensAtMinutes,
                                                      closing: false,
                                                    ),
                                                  );
                                              if (picked == null) return;
                                              setSheetState(() {
                                                hoursError = null;
                                                drafts[index] = drafts[index]
                                                    .copyWith(
                                                      opensAtMinutes:
                                                          _minutesFromPicker(
                                                            picked,
                                                            closing: false,
                                                          ),
                                                    );
                                              });
                                            },
                                            child: Text(
                                              _hhmm(
                                                drafts[index].opensAtMinutes,
                                              ),
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            '–',
                                            style: TextStyle(
                                              color: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.color,
                                            ),
                                          ),
                                          TextButton(
                                            onPressed: () async {
                                              final picked =
                                                  await showTimePicker(
                                                    context: context,
                                                    initialTime: _hoursPickerTime(
                                                      drafts[index]
                                                          .closesAtMinutes,
                                                      closing: true,
                                                    ),
                                                  );
                                              if (picked == null) return;
                                              setSheetState(() {
                                                hoursError = null;
                                                drafts[index] = drafts[index]
                                                    .copyWith(
                                                      closesAtMinutes:
                                                          _minutesFromPicker(
                                                            picked,
                                                            closing: true,
                                                          ),
                                                    );
                                              });
                                            },
                                            child: Text(
                                              _hhmm(
                                                drafts[index].closesAtMinutes,
                                              ),
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                              Switch(
                                value: !drafts[index].isClosed,
                                activeTrackColor: const Color(0xFF9FE1B2),
                                onChanged: (open) => setSheetState(() {
                                  hoursError = null;
                                  drafts[index] = drafts[index].copyWith(
                                    isClosed: !open,
                                  );
                                }),
                              ),
                            ],
                          ),
                        ),
                      if (hoursError != null) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            hoursError!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () {
                          for (final hour in drafts) {
                            if (!hour.isClosed &&
                                hour.opensAtMinutes >= hour.closesAtMinutes) {
                              setSheetState(() {
                                hoursError =
                                    'L’ouverture doit précéder la fermeture.';
                              });
                              return;
                            }
                          }
                          Navigator.of(context).pop(true);
                        },
                        child: Text(context.tr('Enregistrer')),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    if (saved != true || !mounted) return;

    try {
      await _service.saveOpeningHours(salon.id, drafts);
      await _loadHours(salon);
      await appState.retry();
      _showMessage('Horaires enregistrés.');
    } on ApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Impossible d’enregistrer les horaires.');
    }
  }

  Widget _buildPhotosSection(OwnerSalon salon) {
    final photos = salon.images;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEDECF1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Photos',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Couverture, logo et réalisations.',
                      style: TextStyle(color: _muted, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              if (_uploadingPhotos)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                TextButton.icon(
                  onPressed: () => _pickSalonPhotos(salon),
                  icon: const Icon(
                    Icons.add_photo_alternate_outlined,
                    size: 18,
                  ),
                  label: const Text(
                    'Ajouter',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (photos.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _accentSoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                'Aucune photo pour le moment. Ajoutez votre première photo.',
                style: TextStyle(color: _muted, fontSize: 12.5, height: 1.4),
              ),
            )
          else
            SizedBox(
              height: 104,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: photos.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) =>
                    _photoTile(salon, photos[index], index),
              ),
            ),
        ],
      ),
    );
  }

  Widget _photoTile(OwnerSalon salon, SalonPhoto photo, int index) {
    final isCover = salon.coverImage == photo.url;
    return GestureDetector(
      onTap: () => _openPhotoActions(salon, photo, index),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: 104,
          child: Stack(
            fit: StackFit.expand,
            children: [
              SalonImage(url: photo.url, icon: Icons.photo_outlined),
              if (isCover)
                PositionedDirectional(
                  top: 6,
                  start: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _accentSoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Couverture',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 8.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              PositionedDirectional(
                bottom: 6,
                end: 6,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: const BoxDecoration(
                    color: Colors.black45,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.more_horiz_rounded,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickSalonPhotos(OwnerSalon salon) async {
    if (_uploadingPhotos) return;
    final remaining = 12 - salon.images.length;
    if (remaining <= 0) {
      _showMessage('Maximum 12 photos par salon.');
      return;
    }
    final List<XFile> files;
    try {
      files = await ImagePicker().pickMultiImage(imageQuality: 85);
    } catch (_) {
      _showMessage('Impossible de sélectionner des photos.');
      return;
    }
    if (files.isEmpty || !mounted) return;

    setState(() => _uploadingPhotos = true);
    var uploaded = 0;
    try {
      for (final file in files.take(remaining)) {
        final bytes = await file.readAsBytes();
        if (!mounted) return;
        await _service.uploadSalonImage(
          salon.id,
          bytes: bytes,
          filename: file.name,
          contentType: file.mimeType ?? _mimeFor(file.name),
          cover: salon.images.isEmpty && uploaded == 0,
        );
        uploaded += 1;
      }
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      await appState.retry();
      _showMessage(
        uploaded == 1 ? 'Photo ajoutée.' : '$uploaded photos ajoutées.',
      );
    } on ApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Impossible d’ajouter les photos.');
    } finally {
      if (mounted) setState(() => _uploadingPhotos = false);
    }
  }

  String _mimeFor(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  Future<void> _openPhotoActions(
    OwnerSalon salon,
    SalonPhoto photo,
    int index,
  ) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_back_outlined),
              title: const Text('Définir comme couverture'),
              onTap: () => Navigator.of(sheetContext).pop('cover'),
            ),
            if (index > 0)
              ListTile(
                leading: const Icon(Icons.arrow_back_rounded),
                title: const Text('Reculer'),
                onTap: () => Navigator.of(sheetContext).pop('left'),
              ),
            if (index < salon.images.length - 1)
              ListTile(
                leading: const Icon(Icons.arrow_forward_rounded),
                title: const Text('Avancer'),
                onTap: () => Navigator.of(sheetContext).pop('right'),
              ),
            ListTile(
              leading: const Icon(
                Icons.delete_outline_rounded,
                color: Color(0xFFB3261E),
              ),
              title: const Text(
                'Supprimer',
                style: TextStyle(color: Color(0xFFB3261E)),
              ),
              onTap: () => Navigator.of(sheetContext).pop('delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;

    try {
      switch (action) {
        case 'cover':
          await _service.updateSalon(salon.id, coverImage: photo.url);
        case 'left':
          final previous = salon.images[index - 1];
          await _service.reorderSalonImage(
            salon.id,
            photo.id,
            previous.position,
          );
          await _service.reorderSalonImage(
            salon.id,
            previous.id,
            photo.position,
          );
        case 'right':
          final next = salon.images[index + 1];
          await _service.reorderSalonImage(salon.id, photo.id, next.position);
          await _service.reorderSalonImage(salon.id, next.id, photo.position);
        case 'delete':
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Supprimer cette photo ?'),
              content: const Text('Cette action est définitive.'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Annuler'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('Supprimer'),
                ),
              ],
            ),
          );
          if (confirmed != true || !mounted) return;
          await _service.deleteSalonImage(salon.id, photo.id);
      }
      await _load();
      await appState.retry();
      _showMessage('Photos mises à jour.');
    } on ApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Impossible de modifier les photos.');
    }
  }

  String _businessCategoryLabel(String category) => switch (category) {
    'barber' => 'Barber / Barbier',
    'hairdresser' => 'Coiffure',
    'beauty' => 'Beauté / Esthétique',
    'massage' => 'Massage & Bien-être',
    'spa' => 'Spa & Hammam',
    'facial' => 'Soins du visage',
    'nails' => 'Manucure & Pédicure',
    'lashes_brows' => 'Beauté du regard',
    'body' => 'Soins du corps',
    'other' => 'Autres services',
    _ => category,
  };

  List<_OwnerTool> _ownerTools(OwnerSalon salon) => [
    _OwnerTool(
      title: 'Promotions',
      subtitle: 'Offres et réductions',
      icon: Icons.local_offer_outlined,
      builder: () => OwnerPromotionsPage(
        salonId: salon.id,
        salonName: salon.name,
        services: _services,
        tools: _tools,
      ),
    ),
    _OwnerTool(
      title: 'Statistiques',
      subtitle: 'Clients et prestations',
      icon: Icons.insights_rounded,
      builder: () => OwnerStatsPage(
        salonId: salon.id,
        salonName: salon.name,
        tools: _tools,
      ),
    ),
    _OwnerTool(
      title: 'Équipe',
      subtitle: 'Comptes employés',
      icon: Icons.groups_outlined,
      builder: () => OwnerTeamPage(
        salonId: salon.id,
        salonName: salon.name,
        services: _services,
        salonHours: _hours,
        tools: _tools,
      ),
    ),
    _OwnerTool(
      title: 'Départements',
      subtitle: 'Organiser les services',
      icon: Icons.account_tree_outlined,
      builder: () => OwnerDepartmentsPage(
        salonId: salon.id,
        salonName: salon.name,
        tools: _tools,
      ),
    ),
    _OwnerTool(
      title: 'Rapports business',
      subtitle: 'Toutes vos branches',
      icon: Icons.assessment_outlined,
      builder: () => OwnerBusinessReportsPage(
        salonId: salon.id,
        salonName: salon.name,
        tools: _tools,
      ),
    ),
    _OwnerTool(
      title: 'Nouvelle branche',
      subtitle: 'Multi-établissements',
      icon: Icons.add_business_outlined,
      builder: () => OwnerAddBranchPage(tools: _tools),
      reloadAfter: true,
    ),
  ];

  Widget _buildOwnerTools(OwnerSalon salon) {
    final palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Outils professionnels',
          style: TextStyle(
            color: palette.ink,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Tous les outils sont inclus gratuitement.',
          style: TextStyle(color: palette.muted, fontSize: 11),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final tool in _ownerTools(salon)) _ownerToolTile(tool),
          ],
        ),
      ],
    );
  }

  Widget _ownerToolTile(_OwnerTool tool) {
    // The card always has a white surface, so use fixed readable ink colours
    // instead of dark-mode palette tokens (which turn light).
    const cardInk = Color(0xFF151515);
    const cardGold = Color(0xFF8C6B2F);
    return SizedBox(
      width: 160,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _openTool(tool),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cardGold.withValues(alpha: 0.28)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(tool.icon, size: 18, color: cardGold),
                    const Spacer(),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 12,
                      color: cardGold,
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                Text(
                  tool.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: cardInk,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  tool.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: cardGold, fontSize: 9.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openTool(_OwnerTool tool) async {
    final created = await Navigator.of(context)
        .push<bool>(MaterialPageRoute<bool>(builder: (_) => tool.builder()));
    if (tool.reloadAfter && mounted) {
      await _load();
    } else if (created == true && mounted) {
      await _load();
    }
  }

  Future<void> _assignBooking(OwnerBooking booking) async {
    final salon = _selected;
    if (salon == null) return;
    final staff = salon.staff.where((member) => member.isActive).toList();
    if (staff.isEmpty) {
      _showMessage('Aucun employé actif à qui assigner cette réservation.');
      return;
    }
    final chosen = await showModalBottomSheet<OwnerStaff>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Text(
              'Assigner la réservation',
              style: Theme.of(sheetContext).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              '${booking.clientName} · ${booking.serviceName}',
              style: const TextStyle(color: _muted, fontSize: 11.5),
            ),
            const SizedBox(height: 8),
            for (final member in staff)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  radius: 18,
                  backgroundColor: _accentSoft,
                  child: Text(
                    Formatters.initials(member.name),
                    style: TextStyle(
                      color: _accent,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                title: Text(member.name),
                subtitle: Text(member.role),
                trailing: booking.professionalName == member.name
                    ? const Icon(Icons.check_circle_rounded, size: 18)
                    : null,
                onTap: () => Navigator.of(sheetContext).pop(member),
              ),
          ],
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    try {
      await _tools.assignBooking(booking.id, chosen.id);
      await _loadBookings(salon);
      _showMessage('Réservation assignée à ${chosen.name}.');
    } on ApiException catch (error) {
      _showMessage(error.message);
    }
  }

  Widget _buildStaffCard(OwnerStaff staff) {
    final saving = _savingStaff.contains(staff.id);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: staff.isActive ? Colors.white : const Color(0xFFF7F6FA),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFEDECF1)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 21,
            backgroundColor: staff.isActive
                ? _accentSoft
                : const Color(0xFFF1F0F4),
            child: Text(
              Formatters.initials(staff.name),
              style: TextStyle(
                color: staff.isActive ? _accent : _muted,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  staff.name,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  staff.isActive
                      ? '${staff.role} · visible par les clients'
                      : '${staff.role} · masqué',
                  style: TextStyle(
                    color: staff.isActive ? _green : _muted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            child: saving
                ? const SizedBox(
                    key: ValueKey('saving'),
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Semantics(
                    key: ValueKey('switch-${staff.id}-${staff.isActive}'),
                    label: context.tr('Activer ou désactiver ${staff.name}'),
                    child: Switch(
                      value: staff.isActive,
                      activeTrackColor: const Color(0xFF9FE1B2),
                      onChanged: (value) => _toggleStaff(staff, value),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  static const _bookingFilters = <({String? status, String label})>[
    (status: null, label: 'Toutes'),
    (status: 'PENDING', label: 'À confirmer'),
    (status: 'CONFIRMED', label: 'Confirmées'),
    (status: 'COMPLETED', label: 'Terminées'),
    (status: 'CANCELLED', label: 'Annulées'),
  ];

  List<OwnerBooking> get _visibleBookings {
    final filter = _bookingFilter;
    if (filter == null) return _bookings;
    if (filter == 'CANCELLED') {
      return _bookings.where((item) => item.isCancelled).toList();
    }
    return _bookings.where((item) => item.status == filter).toList();
  }

  Future<void> _callClient(String? phone) async {
    final number = phone?.trim() ?? '';
    if (number.isEmpty) return;
    try {
      final opened = await launchUrl(Uri.parse('tel:$number'));
      if (!opened && mounted) _showMessage('Impossible d’appeler ce numéro.');
    } catch (_) {
      if (mounted) _showMessage('Impossible d’appeler ce numéro.');
    }
  }

  /// Salon owners/professionals may message a client who booked with them.
  Future<void> _messageClient(OwnerBooking booking) async {
    final salon = _selected;
    final clientId = booking.clientId;
    if (salon == null || clientId.isEmpty) {
      _showMessage('Conversation indisponible pour ce client.');
      return;
    }
    try {
      final conversation = await MessagesService().startConversation(
        salonId: salon.id,
        clientId: clientId,
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChatPage(
            conversationId: conversation.id,
            title: conversation.clientName,
            subtitle: conversation.salonName,
          ),
        ),
      );
      if (mounted) await _loadConversations();
    } on ApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Impossible d’ouvrir la conversation.');
    }
  }

  Widget _buildBookings() {
    if (_loadingBookings) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_bookingsError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _bookingsError!,
            style: const TextStyle(color: _muted, fontSize: 12.5),
          ),
          TextButton(
            onPressed: () {
              final salon = _selected;
              if (salon != null) _loadBookings(salon);
            },
            child: const Text('Réessayer'),
          ),
        ],
      );
    }
    final bookings = _visibleBookings;
    if (bookings.isEmpty) {
      return _buildEmptyCard(
        _bookingFilter == null
            ? 'Aucune réservation pour le moment.'
            : 'Aucune réservation dans ce filtre.',
      );
    }
    return Column(
      children: [
        for (final booking in bookings)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _buildBookingCard(booking),
          ),
      ],
    );
  }

  Widget _buildBookingCard(OwnerBooking booking) {
    final busy = _confirmingBookings.contains(booking.id);
    final statusColor = switch (booking.status) {
      'PENDING' => const Color(0xFFB26A00),
      'CONFIRMED' => _green,
      'COMPLETED' => const Color(0xFF3F5F8F),
      _ => const Color(0xFF9A3B3B),
    };
    final statusLabel = switch (booking.status) {
      'PENDING' => 'En attente',
      'CONFIRMED' => 'Confirmée',
      'COMPLETED' => 'Terminée',
      _ => 'Annulée',
    };
    return LiquidGlass(
      forceLight: true,
      radius: 18,
      blur: 16,
      glow: 0.32,
      frost: 0.12,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 21,
                backgroundColor: const Color(0xFFF8E6DD),
                child: Text(
                  Formatters.initials(booking.clientName),
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.clientName,
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      booking.professionalName == null
                          ? booking.serviceName
                          : '${booking.serviceName} · ${booking.professionalName}',
                      style: const TextStyle(color: _muted, fontSize: 11),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              Text(
                '${Formatters.fullDate(booking.startAt)} · '
                '${Formatters.time(TimeOfDay.fromDateTime(booking.startAt))}',
                style: const TextStyle(color: _muted, fontSize: 10.5),
              ),
              Text(
                Formatters.price(booking.price),
                style: const TextStyle(
                  color: _ink,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          if ((booking.clientPhone ?? '').trim().isNotEmpty ||
              booking.clientId.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                if ((booking.clientPhone ?? '').trim().isNotEmpty)
                  InkWell(
                    onTap: busy ? null : () => _callClient(booking.clientPhone),
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.phone_outlined, size: 14, color: _accent),
                          const SizedBox(width: 5),
                          Text(
                            booking.clientPhone!,
                            style: TextStyle(
                              color: _accent,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (booking.clientId.isNotEmpty)
                  InkWell(
                    onTap: () => _messageClient(booking),
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 14,
                            color: _accent,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Message',
                            style: TextStyle(
                              color: _accent,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (booking.isPending || booking.isConfirmed) ...[
            const SizedBox(height: 10),
            if (busy)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (booking.isPending)
                    _bookingAction(
                      label: 'Confirmer',
                      filled: true,
                      onPressed: () => _changeBookingStatus(
                        booking,
                        'CONFIRMED',
                        successMessage:
                            'Réservation confirmée pour ${booking.clientName}.',
                      ),
                    ),
                  if (booking.isPending)
                    _bookingAction(
                      label: 'Refuser',
                      onPressed: () => _changeBookingStatus(
                        booking,
                        'REJECTED',
                        successMessage:
                            'Réservation refusée pour ${booking.clientName}.',
                      ),
                    ),
                  if (booking.isConfirmed)
                    _bookingAction(
                      label: 'Terminer',
                      filled: true,
                      onPressed: () => _changeBookingStatus(
                        booking,
                        'COMPLETED',
                        successMessage:
                            'Prestation terminée pour ${booking.clientName}.',
                      ),
                    ),
                  if (booking.isConfirmed)
                    _bookingAction(
                      label: 'Annuler',
                      onPressed: () => _changeBookingStatus(
                        booking,
                        'CANCELLED',
                        successMessage:
                            'Réservation annulée pour ${booking.clientName}.',
                      ),
                    ),
                  if (_selected?.staff.isNotEmpty ?? false)
                    _bookingAction(
                      label: 'Assigner',
                      onPressed: () => _assignBooking(booking),
                    ),
                ],
              ),
          ],
        ],
      ),
    );
  }

  Widget _bookingAction({
    required String label,
    required VoidCallback onPressed,
    bool filled = false,
  }) {
    final style = ButtonStyle(
      visualDensity: VisualDensity.compact,
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 14),
      ),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
    if (filled) {
      return ElevatedButton(
        onPressed: onPressed,
        style: style.copyWith(
          backgroundColor: WidgetStatePropertyAll(_accent),
          foregroundColor: WidgetStatePropertyAll(_onAccent),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      );
    }
    return OutlinedButton(
      onPressed: onPressed,
      style: style,
      child: Text(
        label,
        style: const TextStyle(
          color: _ink,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Future<void> _loadConversations() async {
    if (!mounted) return;
    try {
      final conversations = await MessagesService().conversations();
      if (!mounted) return;
      setState(() {
        _conversations = conversations;
        _conversationsError = null;
      });
      messagesInbox.updateUnreadCount(
        conversations.fold(0, (sum, item) => sum + item.unreadCount),
      );
    } catch (_) {
      // Messaging is optional on the dashboard; bookings still render.
      if (!mounted) return;
      setState(
        () => _conversationsError = 'Impossible de charger les messages.',
      );
    }
  }

  Widget _buildSectionError(String message, VoidCallback? onRetry) {
    return Row(
      children: [
        Expanded(
          child: Text(
            message,
            style: const TextStyle(color: _muted, fontSize: 12.5),
          ),
        ),
        if (onRetry != null)
          TextButton(onPressed: onRetry, child: const Text('Réessayer')),
      ],
    );
  }

  Widget _buildConversations(OwnerSalon salon) {
    final items = _conversations
        .where((conversation) => conversation.salonId == salon.id)
        .take(3)
        .toList();
    if (_conversationsError != null && items.isEmpty) {
      return _buildSectionError(_conversationsError!, _loadConversations);
    }
    if (items.isEmpty) {
      return _buildEmptyCard('Aucune conversation pour le moment.');
    }
    return Column(
      children: [
        for (final conversation in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ChatPage(
                        conversationId: conversation.id,
                        title: conversation.clientName,
                        subtitle: conversation.salonName,
                      ),
                    ),
                  );
                  if (mounted) await _loadConversations();
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border.all(color: const Color(0xFFEDECF1)),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: _accentSoft,
                        child: Text(
                          Formatters.initials(conversation.clientName),
                          style: TextStyle(
                            color: _accent,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            material.Text(
                              conversation.clientName,
                              style: const TextStyle(
                                color: _ink,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            material.Text(
                              conversation.lastMessage ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _muted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (conversation.unreadCount > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _accent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${conversation.unreadCount}',
                            style: TextStyle(
                              color: _onAccent,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _loadReviews(OwnerSalon salon) async {
    if (!mounted) return;
    setState(() {
      _loadingReviews = true;
      _reviewsError = null;
    });
    try {
      final reviews = await ReviewsService().forSalon(salon.id, limit: 5);
      if (!mounted || _selected?.id != salon.id) return;
      setState(() {
        _reviews = reviews;
        _reviewsError = null;
      });
    } catch (_) {
      // Reviews are secondary; show a retry row instead of "no reviews".
      if (!mounted || _selected?.id != salon.id) return;
      setState(() => _reviewsError = 'Impossible de charger les avis.');
    } finally {
      if (mounted && _selected?.id == salon.id) {
        setState(() => _loadingReviews = false);
      }
    }
  }

  Widget _buildReviews() {
    if (_loadingReviews) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (_reviewsError != null && _reviews.isEmpty) {
      final salon = _selected;
      return _buildSectionError(
        _reviewsError!,
        salon == null ? null : () => _loadReviews(salon),
      );
    }
    if (_reviews.isEmpty) {
      return _buildEmptyCard('Aucun avis pour le moment.');
    }
    return Column(
      children: [
        for (final review in _reviews)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFEDECF1)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          review.authorName,
                          style: const TextStyle(
                            color: _ink,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      RatingStars(rating: review.rating.toDouble(), size: 12),
                    ],
                  ),
                  if ((review.comment ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      review.comment!,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    Formatters.fullDate(review.createdAt),
                    style: const TextStyle(color: _muted, fontSize: 9.5),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyCard(String message) {
    return LiquidGlass(
      forceLight: true,
      radius: 18,
      blur: 16,
      glow: 0.28,
      frost: 0.2,
      padding: const EdgeInsets.all(18),
      child: Text(
        message,
        style: const TextStyle(
          color: Color(0xFF6F6C7A),
          fontSize: 13,
          height: 1.4,
        ),
      ),
    );
  }

  Widget _buildMessage({
    required IconData icon,
    required String title,
    required String message,
    required Widget action,
  }) {
    final palette = AppPalette.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: palette.muted, size: 52),
            const SizedBox(height: 14),
            Text(
              title,
              style: TextStyle(
                color: palette.ink,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.muted, fontSize: 13.5),
            ),
            const SizedBox(height: 20),
            action,
          ],
        ),
      ),
    );
  }
}


class _ServiceFormData {
  const _ServiceFormData({
    required this.name,
    required this.description,
    required this.price,
    required this.durationMinutes,
    this.departmentId,
  });

  final String name;
  final String description;
  final double price;
  final int durationMinutes;
  final String? departmentId;
}

/// Create/edit service sheet. Owns its text controllers so they live exactly
/// as long as the route (including the closing animation).
class _ServiceEditorSheet extends StatefulWidget {
  const _ServiceEditorSheet({required this.service, required this.departments});

  final OwnerServiceItem? service;
  final List<DepartmentInfo> departments;

  @override
  State<_ServiceEditorSheet> createState() => _ServiceEditorSheetState();
}

class _ServiceEditorSheetState extends State<_ServiceEditorSheet> {
  late final TextEditingController _name = TextEditingController(
    text: widget.service?.name ?? '',
  );
  late final TextEditingController _description = TextEditingController(
    text: widget.service?.description ?? '',
  );
  late final TextEditingController _price = TextEditingController(
    text: widget.service == null
        ? ''
        : widget.service!.price.toStringAsFixed(0),
  );
  late final TextEditingController _duration = TextEditingController(
    text: '${widget.service?.durationMinutes ?? 30}',
  );
  late String? _departmentId = widget.service?.departmentId;
  String? _formError;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _price.dispose();
    _duration.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    final price = double.tryParse(_price.text.trim().replaceAll(',', '.'));
    final duration = int.tryParse(_duration.text.trim());
    if (name.length < 2 ||
        price == null ||
        price <= 0 ||
        duration == null ||
        duration < 5) {
      setState(() {
        _formError = 'Renseignez un nom, un prix et une durée valides.';
      });
      return;
    }
    Navigator.of(context).pop(
      _ServiceFormData(
        name: name,
        description: _description.text,
        price: price,
        durationMinutes: duration,
        departmentId: _departmentId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = widget.service;
    final departments = widget.departments;
    final missingDepartment =
        _departmentId != null &&
        !departments.any((department) => department.id == _departmentId);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              service == null
                  ? 'Nouvelle prestation'
                  : 'Modifier la prestation',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: context.tr('Nom de la prestation'),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _description,
              minLines: 1,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: context.tr('Description (facultatif)'),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _price,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: context.tr('Prix (DH)'),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _duration,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: context.tr('Durée (minutes)'),
                    ),
                  ),
                ),
              ],
            ),
            if (departments.isNotEmpty) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: _departmentId,
                decoration: InputDecoration(
                  labelText: context.tr('Département'),
                ),
                items: [
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text(context.tr('Aucun département')),
                  ),
                  if (missingDepartment)
                    DropdownMenuItem<String?>(
                      value: _departmentId,
                      child: Text(_departmentId!),
                    ),
                  for (final department in departments)
                    DropdownMenuItem<String?>(
                      value: department.id,
                      child: Text(department.name),
                    ),
                ],
                onChanged: (value) => setState(() => _departmentId = value),
              ),
            ],
            if (_formError != null) ...[
              const SizedBox(height: 12),
              Text(
                _formError!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _submit,
              child: Text(context.tr('Enregistrer')),
            ),
          ],
        ),
      ),
    );
  }
}

class _GenerateServicesData {
  const _GenerateServicesData({
    required this.price,
    required this.durationMinutes,
  });

  final double price;
  final int durationMinutes;
}

class _GenerateServicesDialog extends StatefulWidget {
  const _GenerateServicesDialog();

  @override
  State<_GenerateServicesDialog> createState() =>
      _GenerateServicesDialogState();
}

class _GenerateServicesDialogState extends State<_GenerateServicesDialog> {
  final _price = TextEditingController(text: '100');
  final _duration = TextEditingController(text: '30');
  String? _error;

  @override
  void dispose() {
    _price.dispose();
    _duration.dispose();
    super.dispose();
  }

  void _submit() {
    final price = double.tryParse(_price.text.trim().replaceAll(',', '.'));
    final duration = int.tryParse(_duration.text.trim());
    if (price == null || price <= 0 || duration == null || duration < 5) {
      setState(() => _error = 'Renseignez un prix et une durée valides.');
      return;
    }
    Navigator.of(context).pop(
      _GenerateServicesData(price: price, durationMinutes: duration),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.tr('Créer depuis mes spécialités')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr(
              'Une prestation par spécialité sera créée. Vous pourrez ajuster chaque tarif ensuite.',
            ),
            style: const TextStyle(fontSize: 12.5, height: 1.4),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: context.tr('Tarif de départ (DH)'),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _duration,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: context.tr('Durée (minutes)'),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(context.tr('Créer')),
        ),
      ],
    );
  }
}

class _OwnerTool {
  const _OwnerTool({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.builder,
    this.reloadAfter = false,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Widget Function() builder;
  final bool reloadAfter;
}
