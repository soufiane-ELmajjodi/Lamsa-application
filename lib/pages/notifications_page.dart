import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/material.dart' as material;

import '../l10n/app_text.dart';
import '../models/app_notification.dart';
import '../services/notifications_service.dart';
import '../state/app_state.dart';
import '../state/notifications_inbox.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/page_back_button.dart';
import '../widgets/premium_widgets.dart';
import 'bookings_page.dart';
import 'chat_page.dart';
import 'coiffeur_page.dart';
import 'conversations_page.dart';
import 'professional_profile_page.dart';
import 'admin_subscriptions_page.dart';

/// Unified notification center: bookings, messages and reviews.
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key, this.service, this.inbox});

  final NotificationsService? service;
  final NotificationsInbox? inbox;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  late final NotificationsService _service =
      widget.service ?? NotificationsService();
  late final NotificationsInbox _inbox = widget.inbox ?? notificationsInbox;

  List<AppNotification> _items = const [];
  StreamSubscription<AppNotification>? _incoming;
  Timer? _reloadDebounce;
  bool _loading = true;
  bool _markingAll = false;
  int _unread = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _inbox.start();
    _inbox.addListener(_onInboxChanged);
    _incoming = _inbox.incoming.listen((_) => _scheduleReload());
    _load();
  }

  @override
  void dispose() {
    _inbox.removeListener(_onInboxChanged);
    _incoming?.cancel();
    _reloadDebounce?.cancel();
    super.dispose();
  }

  void _onInboxChanged() {
    if (!mounted) return;
    if (_unread != _inbox.unreadCount) {
      setState(() => _unread = _inbox.unreadCount);
      _scheduleReload();
    }
  }

  void _scheduleReload() {
    _reloadDebounce?.cancel();
    _reloadDebounce = Timer(
      const Duration(milliseconds: 350),
      () => _load(silent: true),
    );
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      try {
        await _service.sync();
      } catch (_) {
        // Historical backfill is best-effort.
      }
      final result = await _service.list();
      if (!mounted) return;
      setState(() {
        _items = result.items;
        _unread = result.unreadCount;
        _loading = false;
        _error = null;
      });
      _inbox.updateUnreadCount(result.unreadCount);
      // Everything displayed in the center has been consulted: mark it read
      // server-side (history is kept) so the badges drop to zero.
      if (_items.any((item) => !item.isRead)) {
        unawaited(_markVisibleRead());
      }
    } catch (error) {
      if (!mounted || silent) return;
      setState(() {
        _error = error is Exception
            ? '$error'
            : 'Impossible de charger les notifications.';
        _loading = false;
      });
    }
  }

  Future<void> _markVisibleRead() async {
    final ids = [
      for (final item in _items)
        if (!item.isRead) item.id,
    ];
    if (ids.isEmpty) return;
    try {
      final remaining = await _service.markReadBatch(ids);
      if (!mounted) return;
      setState(() {
        _items = [for (final item in _items) item.copyWith(isRead: true)];
        if (remaining != null) _unread = remaining;
      });
      _inbox.updateUnreadCount(_unread);
    } catch (_) {
      // Keep the unread state; tapping an item still retries the ack.
    }
  }

  Future<void> _markAllRead() async {
    if (_unread == 0 || _markingAll) return;
    setState(() => _markingAll = true);
    try {
      await _service.markAllRead();
      if (!mounted) return;
      setState(() {
        _items = [for (final item in _items) item.copyWith(isRead: true)];
        _unread = 0;
        _markingAll = false;
      });
      _inbox.updateUnreadCount(0);
    } catch (_) {
      if (!mounted) return;
      setState(() => _markingAll = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Impossible de marquer comme lu.')),
        );
    }
  }

  Future<void> _open(AppNotification notification) async {
    if (!notification.isRead) {
      try {
        final count = await _service.markRead(notification.id);
        if (!mounted) return;
        setState(() {
          _items = [
            for (final item in _items)
              if (item.id == notification.id)
                item.copyWith(isRead: true)
              else
                item,
          ];
          _unread = count ?? math.max(0, _unread - 1);
        });
        _inbox.updateUnreadCount(_unread);
      } catch (_) {
        // Navigation still works if the read acknowledgement fails.
      }
    }
    if (!mounted) return;
    final destination = _destination(notification);
    if (destination == null) return;
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => destination));
    if (mounted) _scheduleReload();
  }

  Widget? _destination(AppNotification notification) {
    if (notification.isBooking) {
      return appState.user?.isProvider == true
          ? const CoiffeurPage()
          : const BookingsPage();
    }
    if (notification.type == NotificationTypes.message) {
      final conversationId = notification.data['conversationId'];
      if (conversationId is String && conversationId.isNotEmpty) {
        final senderName = notification.data['senderName'];
        return ChatPage(
          conversationId: conversationId,
          title: senderName is String && senderName.isNotEmpty
              ? senderName
              : 'Conversation',
        );
      }
      return const ConversationsPage();
    }
    if (notification.type == NotificationTypes.subscription) {
      return (appState.user?.isAdmin ?? false)
          ? const AdminSubscriptionsPage(initialTab: 2)
          : null;
    }
    if (notification.type == NotificationTypes.subscriptionActive) {
      return null;
    }
    if (notification.type == NotificationTypes.review) {
      final professionalId = notification.data['professionalId'];
      if (professionalId is String && professionalId.isNotEmpty) {
        return ProfessionalProfilePage(professionalId: professionalId);
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: LiquidGlass(
                padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
                child: Row(
                  children: [
                    const PageBackButton(),
                    const SizedBox(width: 2),
                    Expanded(
                      child: Text(
                        'Notifications',
                        style: text.titleLarge?.copyWith(fontSize: 19),
                      ),
                    ),
                    if (_unread > 0)
                      TextButton(
                        onPressed: _markingAll ? null : _markAllRead,
                        child: _markingAll
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Tout lire'),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: ContentWidth(
                max: 860,
                child: RefreshIndicator(
                  onRefresh: () => _load(),
                  child: _buildBody(palette),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(AppPalette palette) {
    if (_loading && _items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _items.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          EmptyState(
            icon: Icons.cloud_off_rounded,
            title: 'Serveur injoignable',
            message: _error!,
            action: FilledButton(
              onPressed: () => _load(),
              child: const Text('Réessayer'),
            ),
          ),
        ],
      );
    }
    if (_items.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: const [
          EmptyState(
            icon: Icons.notifications_none_rounded,
            title: 'Aucune notification',
            message: 'Vos réservations, messages et avis apparaîtront ici en temps réel.',
          ),
        ],
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      itemCount: _items.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 6),
            child: Text(
              _unread > 0
                  ? '$_unread non lue${_unread > 1 ? 's' : ''} · ${_items.length} au total'
                  : '${_items.length} notification${_items.length > 1 ? 's' : ''}',
              style: TextStyle(
                color: palette.muted,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          );
        }
        final item = _items[index - 1];
        return _NotificationTile(notification: item, onTap: () => _open(item));
      },
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final unread = !notification.isRead;
    final style = _styleFor(notification.type, palette);
    // Liquid Glass card: unread notifications get a stronger halo and a soft
    // accent tint, read ones a quieter glass surface.
    return LiquidGlass(
      radius: 20,
      blur: 18,
      glow: unread ? 0.42 : 0.2,
      frost: unread ? 0.14 : 0.08,
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: unread
                  ? palette.gold.withValues(alpha: palette.isDark ? 0.1 : 0.07)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
              border: unread
                  ? Border.all(
                      color: palette.gold.withValues(alpha: 0.4),
                      width: 1,
                    )
                  : null,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: style.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(style.icon, color: style.color, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: material.Text(
                              notification.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.ink,
                                fontSize: 12.5,
                                fontWeight: unread
                                    ? FontWeight.w800
                                    : FontWeight.w700,
                                height: 1.3,
                              ),
                            ),
                          ),
                          if (unread) ...[
                            const SizedBox(width: 6),
                            Container(
                              width: 8,
                              height: 8,
                              margin: const EdgeInsets.only(top: 4),
                              decoration: BoxDecoration(
                                color: palette.gold,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      material.Text(
                        notification.body,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.muted,
                          fontSize: 11,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Text(
                            style.label,
                            style: TextStyle(
                              color: style.color,
                              fontSize: 8.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '· ${Formatters.shortDate(notification.createdAt)}',
                            style: TextStyle(
                              color: palette.muted,
                              fontSize: 9.5,
                            ),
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

  _NotificationStyle _styleFor(String type, AppPalette palette) {
    return switch (type) {
      NotificationTypes.bookingCreated => _NotificationStyle(
        icon: Icons.calendar_month_rounded,
        color: palette.warning,
        label: 'RÉSERVATION',
      ),
      NotificationTypes.bookingConfirmed => _NotificationStyle(
        icon: Icons.verified_rounded,
        color: palette.success,
        label: 'RÉSERVATION',
      ),
      NotificationTypes.bookingRefused => _NotificationStyle(
        icon: Icons.event_busy_rounded,
        color: palette.danger,
        label: 'RÉSERVATION',
      ),
      NotificationTypes.bookingModified => _NotificationStyle(
        icon: Icons.edit_calendar_rounded,
        color: palette.warning,
        label: 'RÉSERVATION',
      ),
      NotificationTypes.message => _NotificationStyle(
        icon: Icons.chat_bubble_outline_rounded,
        color: palette.goldDeep,
        label: 'MESSAGE',
      ),
      NotificationTypes.review => _NotificationStyle(
        icon: Icons.star_rounded,
        color: palette.goldDeep,
        label: 'AVIS',
      ),
      NotificationTypes.subscription => _NotificationStyle(
        icon: Icons.workspace_premium_outlined,
        color: palette.goldDeep,
        label: 'ABONNEMENT',
      ),
      NotificationTypes.subscriptionActive => _NotificationStyle(
        icon: Icons.verified_rounded,
        color: palette.success,
        label: 'ABONNEMENT',
      ),
      _ => _NotificationStyle(
        icon: Icons.notifications_none_rounded,
        color: palette.goldDeep,
        label: 'NOTIFICATION',
      ),
    };
  }
}

class _NotificationStyle {
  const _NotificationStyle({
    required this.icon,
    required this.color,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String label;
}
