import 'dart:async';

import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';
import '../models/message.dart';
import '../services/api_client.dart';
import '../services/chat_realtime_service.dart';
import '../services/messages_service.dart';
import '../state/app_state.dart';
import '../state/messages_inbox.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/editorial_empty.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/page_back_button.dart';
import '../widgets/salon_image.dart';
import 'chat_page.dart';

/// All conversations of the signed-in user (client or salon side).
class ConversationsPage extends StatefulWidget {
  const ConversationsPage({
    super.key,
    this.service,
    this.realtime,
    this.inbox,
  });

  final MessagesService? service;
  final ChatRealtime? realtime;
  final MessagesInbox? inbox;

  @override
  State<ConversationsPage> createState() => _ConversationsPageState();
}

class _ConversationsPageState extends State<ConversationsPage> {
  late final MessagesService _service = widget.service ?? MessagesService();
  late final ChatRealtime _realtime = widget.realtime ?? chatRealtime;
  late final MessagesInbox _inbox = widget.inbox ?? messagesInbox;
  List<ConversationSummary> _conversations = const [];
  StreamSubscription<ChatEvent>? _events;
  Timer? _refreshDebounce;
  final _searchController = TextEditingController();
  String _search = '';
  bool _loading = true;
  bool _connected = false;
  String? _error;
  bool _authExpired = false;

  @override
  void initState() {
    super.initState();
    _connected = _realtime.isConnected;
    _events = _realtime.events.listen(_onEvent);
    _realtime.start();
    _load();
  }

  @override
  void dispose() {
    _events?.cancel();
    _refreshDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onEvent(ChatEvent event) {
    switch (event) {
      case ChatMessageEvent():
      case ChatReadEvent():
        _refreshDebounce?.cancel();
        _refreshDebounce = Timer(
          const Duration(milliseconds: 350),
          () => _load(silent: true),
        );
      case ChatConnectionEvent(:final connected):
        if (mounted) setState(() => _connected = connected);
        if (connected) _load(silent: true);
      case NotificationRealtimeEvent():
        break;
      case MessagesUnreadEvent():
        break;
      case FavoritesUnseenEvent():
        break;
      case ChatSocketError():
        break;
    }
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
        _authExpired = false;
      });
    }
    try {
      final conversations = await _service.conversations();
      if (!mounted) return;
      setState(() {
        _conversations = conversations;
        _loading = false;
        _error = null;
        _authExpired = false;
      });
      _inbox.updateUnreadCount(
        conversations.fold(0, (sum, item) => sum + item.unreadCount),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      if (silent) return;
      setState(() {
        _error = error.message;
        _authExpired = error.isUnauthorized;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || silent) return;
      setState(() {
        _error = 'Impossible de charger les conversations.';
        _authExpired = false;
        _loading = false;
      });
    }
  }

  List<ConversationSummary> get _visibleConversations {
    final query = _search.trim().toLowerCase();
    if (query.isEmpty) return _conversations;
    return _conversations.where((conversation) {
      final title = _title(conversation).toLowerCase();
      final subtitle = _subtitle(conversation).toLowerCase();
      final last = (conversation.lastMessagePreview ?? '').toLowerCase();
      return title.contains(query) ||
          subtitle.contains(query) ||
          last.contains(query);
    }).toList();
  }

  int get _unreadCount => _conversations.fold(
    0,
    (sum, conversation) => sum + conversation.unreadCount,
  );

  bool _iAmClient(ConversationSummary conversation) =>
      conversation.clientId == appState.user?.id;

  String _title(ConversationSummary conversation) => _iAmClient(conversation)
      ? conversation.salonName
      : conversation.clientName;

  String _subtitle(ConversationSummary conversation) => _iAmClient(conversation)
      ? conversation.city
      : [
          if (conversation.salonName.isNotEmpty) conversation.salonName,
          if (conversation.city.isNotEmpty) conversation.city,
        ].join(' · ');

  Future<void> _open(ConversationSummary conversation) async {
    final clientSide = _iAmClient(conversation);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatPage(
          conversationId: conversation.id,
          title: _title(conversation),
          subtitle: _subtitle(conversation),
          imageUrl: clientSide ? conversation.salonCover : null,
        ),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final canPop = Navigator.of(context).canPop();
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final visible = _visibleConversations;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ContentWidth(
          max: 860,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: LiquidGlass(
                  padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (canPop) const PageBackButton(),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SectionEyebrow(context.tr('Vos échanges')),
                            const SizedBox(height: 10),
                            Text(
                              'Messages',
                              style: text.headlineLarge?.copyWith(
                                fontSize: 32,
                                letterSpacing: -1,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  _conversations.length == 1
                                      ? '1 conversation'
                                      : '${_conversations.length} conversations',
                                  style: text.bodySmall?.copyWith(
                                    color: palette.muted,
                                    fontSize: 11.5,
                                  ),
                                ),
                                if (_unreadCount > 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: palette.accent,
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                                    child: Text(
                                      _unreadCount == 1
                                          ? '1 non lu'
                                          : '$_unreadCount non lus',
                                      style: TextStyle(
                                        color: palette.onAccent,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                _ConnectionLabel(
                                  connected: _connected,
                                  palette: palette,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      SoftIconButton(
                        icon: Icons.refresh_rounded,
                        tooltip: context.tr('Actualiser'),
                        onTap: () => _load(),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: LiquidGlass(
                  radius: 20,
                  blur: 18,
                  glow: 0.35,
                  frost: 0.2,
                  padding: EdgeInsets.zero,
                  child: TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _search = value),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: context.tr('Rechercher une conversation…'),
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _search.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _search = '');
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: RefreshIndicator(
                  color: palette.accent,
                  onRefresh: () => _load(),
                  child: _buildBody(palette, text, visible, bottomInset),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    AppPalette palette,
    TextTheme text,
    List<ConversationSummary> visible,
    double bottomInset,
  ) {
    if (_loading && _conversations.isEmpty) {
      return ListView(
        padding: const EdgeInsets.only(top: 80),
        children: [
          Center(child: CircularProgressIndicator(color: palette.accent)),
        ],
      );
    }
    if (_error != null) {
      return ListView(
        padding: EdgeInsets.only(top: 12, bottom: 30 + bottomInset),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LiquidGlass(
              radius: 24,
              blur: 18,
              glow: 0.4,
              frost: 0.16,
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: EditorialEmpty(
                icon: _authExpired
                    ? Icons.lock_outline_rounded
                    : Icons.cloud_off_rounded,
                eyebrow: 'Vos échanges',
                title: _authExpired ? 'Session expirée' : 'Serveur injoignable',
                message: _authExpired
                    ? 'Reconnectez-vous pour retrouver vos messages.'
                    : _error!,
                primary: _authExpired
                    ? FilledButton(
                        onPressed: appState.signOut,
                        child: const Text('Se connecter'),
                      )
                    : FilledButton(
                        onPressed: () => _load(),
                        child: const Text('Réessayer'),
                      ),
              ),
            ),
          ),
        ],
      );
    }
    if (visible.isEmpty) {
      final searching = _search.trim().isNotEmpty;
      return ListView(
        padding: EdgeInsets.only(top: 12, bottom: 30 + bottomInset),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LiquidGlass(
              radius: 24,
              blur: 18,
              glow: 0.4,
              frost: 0.16,
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: EditorialEmpty(
                icon: searching
                    ? Icons.search_off_rounded
                    : Icons.forum_outlined,
                eyebrow: 'Vos échanges',
                title: searching ? 'Aucun résultat' : 'Aucune conversation',
                message: searching ? 'Essayez un autre mot-clé.' : 'Les échanges avec les salons et vos clients apparaîtront ici.',
              ),
            ),
          ),
        ],
      );
    }
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(22, 8, 22, 28 + bottomInset),
      itemCount: visible.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final conversation = visible[index];
        return _ConversationCard(
          conversation: conversation,
          title: _title(conversation),
          subtitle: _subtitle(conversation),
          clientSide: _iAmClient(conversation),
          mineLast: conversation.lastMessageIsMine(appState.user?.id),
          onTap: () => _open(conversation),
        );
      },
    );
  }
}

class _ConnectionLabel extends StatelessWidget {
  const _ConnectionLabel({required this.connected, required this.palette});

  final bool connected;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: connected ? palette.success : palette.warning,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          connected ? 'Temps réel' : 'Reconnexion…',
          style: TextStyle(
            color: palette.muted,
            fontSize: 9.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _ConversationCard extends StatelessWidget {
  const _ConversationCard({
    required this.conversation,
    required this.title,
    required this.subtitle,
    required this.clientSide,
    required this.mineLast,
    required this.onTap,
  });

  final ConversationSummary conversation;
  final String title;
  final String subtitle;
  final bool clientSide;
  final bool mineLast;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final unread = conversation.unreadCount > 0;
    final preview = conversation.lastMessagePreview == null
        ? subtitle
        : '${mineLast ? 'Vous : ' : ''}${conversation.lastMessagePreview}';
    final time = _timeLabel(conversation.updatedAt);
    return LiquidGlass(
      radius: 20,
      blur: 16,
      glow: unread ? 0.7 : 0.35,
      frost: unread ? 0.16 : 0.08,
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: palette.beigeSoft,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: clientSide
                          ? SalonImage(url: conversation.salonCover)
                          : Center(
                              child: Text(
                                Formatters.initials(conversation.clientName),
                                style: TextStyle(
                                  color: palette.goldDeep,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                    ),
                    if (unread)
                      PositionedDirectional(
                        top: -2,
                        end: -2,
                        child: Container(
                          width: 11,
                          height: 11,
                          decoration: BoxDecoration(
                            color: palette.accent,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: palette.surface,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.titleSmall?.copyWith(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            time,
                            style: TextStyle(
                              color: palette.muted,
                              fontSize: 9.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          if (mineLast) ...[
                            Icon(
                              conversation.lastMessageRead
                                  ? Icons.done_all_rounded
                                  : Icons.done_rounded,
                              size: 13,
                              color: conversation.lastMessageRead
                                  ? palette.accent
                                  : palette.muted,
                              semanticLabel: conversation.lastMessageRead
                                  ? 'Lu'
                                  : 'Envoyé',
                            ),
                            const SizedBox(width: 3),
                          ],
                          Expanded(
                            child: Text(
                              preview,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: unread ? palette.ink : palette.muted,
                                fontSize: 11.5,
                                fontWeight: unread
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                              ),
                            ),
                          ),
                          if (unread) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: palette.accent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${conversation.unreadCount}',
                                style: TextStyle(
                                  color: palette.onAccent,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                ),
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
      ),
    );
  }

  static String _timeLabel(DateTime date) {
    final now = DateTime.now();
    final sameDay =
        date.year == now.year && date.month == now.month && date.day == now.day;
    if (sameDay) {
      return Formatters.time(TimeOfDay.fromDateTime(date));
    }
    return Formatters.shortDate(date);
  }
}
