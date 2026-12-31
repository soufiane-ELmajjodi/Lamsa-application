import 'dart:async';

import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';

import 'package:flutter/services.dart';

import '../models/app_notification.dart';
import '../models/booking.dart';
import '../services/chat_realtime_service.dart';
import '../services/feed_service.dart';
import '../services/owner_service.dart';
import '../state/app_state.dart';
import '../state/favorites_inbox.dart';
import '../state/messages_inbox.dart';
import '../state/notifications_inbox.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';
import '../widgets/app_bottom_nav.dart';
import 'bookings_page.dart';
import 'coiffeur_page.dart';
import 'conversations_page.dart';
import 'discover_page.dart';
import 'favorites_page.dart';
import 'feed_home_page.dart';
import 'map_page.dart';
import 'profile_page.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key, this.feedService});

  /// Injectable for widget tests; defaults to the HTTP-backed service.
  final FeedService? feedService;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int _index = 0;

  /// Providers have no personal bookings; their Réservations destination shows
  /// the salon's pending customer requests instead.
  final OwnerService _ownerService = ApiOwnerService();
  int _providerPendingCount = 0;
  StreamSubscription<AppNotification>? _notificationSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The app root for signed-in users: keep the realtime inbox warm.
    chatRealtime.start();
    notificationsInbox.start();
    messagesInbox.start();
    favoritesInbox.start();
    _notificationSubscription = notificationsInbox.incoming.listen((
      notification,
    ) {
      if (notification.isBooking) _refreshProviderPendingCount();
    });
    _refreshProviderPendingCount();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      chatRealtime.start();
      notificationsInbox.refresh();
      messagesInbox.refresh();
      favoritesInbox.refresh();
      _refreshProviderPendingCount();
    }
  }

  Future<void> _refreshProviderPendingCount() async {
    if (!(appState.user?.isProvider ?? false)) {
      if (mounted && _providerPendingCount != 0) {
        setState(() => _providerPendingCount = 0);
      }
      return;
    }
    try {
      final salons = await _ownerService.mySalons();
      var pending = 0;
      for (final salon in salons) {
        final bookings = await _ownerService.bookings(
          salon.id,
          status: 'PENDING',
        );
        pending += bookings.where((booking) => booking.isPending).length;
      }
      if (mounted && pending != _providerPendingCount) {
        setState(() => _providerPendingCount = pending);
      }
    } catch (_) {
      // Keep the last known count; the professional space shows the details.
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notificationSubscription?.cancel();
    chatRealtime.stop();
    notificationsInbox.stop();
    messagesInbox.stop();
    favoritesInbox.stop();
    super.dispose();
  }

  void _select(int index) {
    if (index == _index) return;
    HapticFeedback.selectionClick();
    // Providers cannot book, so their personal "Mes réservations" list is
    // always empty. Their customers' requests live in the professional
    // space: open it straight from the Réservations destination.
    if (index == 4 && (appState.user?.isProvider ?? false)) {
      Navigator.of(context)
          .push(
            MaterialPageRoute<void>(
              builder: (_) => const CoiffeurPage(focusBookings: true),
            ),
          )
          .then((_) {
            if (mounted) _refreshProviderPendingCount();
          });
      return;
    }
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final useRail = AppLayout.useRail(context);

    final pages = <Widget>[
      FeedHomePage(
        onOpenSearch: () => _select(1),
        onOpenFavorites: () => _select(3),
        onOpenMessages: () => _select(5),
        service: widget.feedService,
      ),
      DiscoverPage(
        active: _index == 1,
        onOpenBookings: () => _select(4),
        onOpenProfile: () => _select(6),
      ),
      MapPage(active: _index == 2, onExplore: () => _select(1)),
      FavoritesPage(onExplore: () => _select(1), active: _index == 3),
      BookingsPage(onExplore: () => _select(1)),
      _MessagesTab(active: _index == 5),
      const ProfilePage(),
    ];

    final body = ContentWidth(
      max: 1180,
      child: IndexedStack(index: _index, children: pages),
    );

    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        // Clients see their upcoming bookings; providers see the number of
        // customer requests waiting for confirmation.
        final upcoming = (appState.user?.isProvider ?? false)
            ? _providerPendingCount
            : appState.bookings
                  .where(
                    (booking) =>
                        booking.status == BookingStatus.pending ||
                        booking.status == BookingStatus.confirmed,
                  )
                  .length;
        return Scaffold(
          extendBody: true,
          body: useRail
              ? Row(
                  children: [
                    _PremiumRail(
                      index: _index,
                      onSelect: _select,
                      palette: palette,
                    ),
                    VerticalDivider(width: 1, color: palette.border),
                    Expanded(child: body),
                  ],
                )
              : body,
          bottomNavigationBar: useRail
              ? null
              : AppBottomNav(
                  currentIndex: switch (_index) {
                    3 || 5 => 0,
                    _ => _index,
                  },
                  onTap: _select,
                  favoriteCount: appState.favorites.length,
                  bookingCount: upcoming,
                ),
        );
      },
    );
  }
}

class _PremiumRail extends StatelessWidget {
  const _PremiumRail({
    required this.index,
    required this.onSelect,
    required this.palette,
  });

  final int index;
  final ValueChanged<int> onSelect;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 88,
      color: palette.surface,
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 20),
            Text(
              'L',
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(color: palette.ink, fontSize: 30),
            ),
            const SizedBox(height: 24),
            for (var i = 0; i < appDestinations.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Semantics(
                  button: true,
                  selected: i == index,
                  label: context.tr(appDestinations[i].label),
                  child: InkWell(
                    onTap: () => onSelect(i),
                    borderRadius: BorderRadius.circular(16),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      width: 54,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: i == index
                            ? palette.beigeSoft
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            i == index
                                ? appDestinations[i].activeIcon
                                : appDestinations[i].icon,
                            color: i == index ? palette.ink : palette.muted,
                            size: 22,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            appDestinations[i].label,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: i == index ? palette.ink : palette.muted,
                              fontSize: 8.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            const Spacer(),
          ],
        ),
      ),
    );
  }
}

class _MessagesTab extends StatelessWidget {
  const _MessagesTab({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    // Built on demand so the chat API is not hit for an offstage tab.
    return active ? const ConversationsPage() : const SizedBox.shrink();
  }
}
