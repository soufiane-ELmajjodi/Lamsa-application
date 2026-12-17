import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/material.dart' as material;

import '../l10n/app_text.dart';
import '../models/message.dart';
import '../services/api_client.dart';
import '../services/chat_realtime_service.dart';
import '../services/messages_service.dart';
import '../state/app_state.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/salon_image.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({
    super.key,
    required this.conversationId,
    required this.title,
    this.subtitle,
    this.imageUrl,
    this.service,
    this.realtime,
  });

  final String conversationId;
  final String title;
  final String? subtitle;
  final String? imageUrl;
  final MessagesService? service;
  final ChatRealtime? realtime;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> with WidgetsBindingObserver {
  late final MessagesService _service = widget.service ?? MessagesService();
  late final ChatRealtime _realtime = widget.realtime ?? chatRealtime;

  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final List<ChatMessage> _messages = [];

  StreamSubscription<ChatEvent>? _events;
  Timer? _fallback;
  Timer? _readDebounce;
  bool _loading = true;
  bool _sending = false;
  bool _connected = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _connected = _realtime.isConnected;
    _events = _realtime.events.listen(_onEvent);
    _realtime.start();
    _load();
    // Safety net if the socket cannot connect (offline, proxy, web).
    _fallback = Timer.periodic(const Duration(seconds: 12), (_) {
      if (!_realtime.isConnected) _refresh();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _realtime.start();
      _refresh();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _events?.cancel();
    _fallback?.cancel();
    _readDebounce?.cancel();
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final messages = await _service.messages(widget.conversationId);
      if (!mounted) return;
      setState(() {
        final byId = <String, ChatMessage>{
          for (final message in messages) message.id: message,
        };
        for (final local in _messages) {
          if (local.pending || local.failed || !byId.containsKey(local.id)) {
            byId[local.id] = local;
          }
        }
        _messages
          ..clear()
          ..addAll(byId.values)
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
        _loading = false;
      });
      _scrollToBottom(force: true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Impossible de charger les messages.';
        _loading = false;
      });
    }
  }

  Future<void> _refresh() async {
    try {
      final messages = await _service.messages(widget.conversationId);
      if (!mounted || messages.isEmpty) return;
      setState(() {
        final byId = <String, ChatMessage>{
          for (final message in messages) message.id: message,
        };
        for (final local in _messages) {
          if (local.pending || local.failed || !byId.containsKey(local.id)) {
            byId[local.id] = local;
          }
        }
        _messages
          ..clear()
          ..addAll(byId.values)
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      });
      _scrollToBottom();
    } catch (_) {
      // Polling failures stay silent; the next tick retries.
    }
  }

  void _onEvent(ChatEvent event) {
    if (!mounted) return;
    switch (event) {
      case ChatMessageEvent(:final message):
        if (message.conversationId != widget.conversationId) return;
        setState(() {
          if (message.mine) {
            final pendingIndex = _messages.indexWhere(
              (item) => item.pending && item.mine && item.body == message.body,
            );
            if (pendingIndex >= 0) _messages.removeAt(pendingIndex);
          }
          _messages.removeWhere((item) => item.id == message.id);
          _messages.add(message);
          _messages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        });
        if (!message.mine) _scheduleRead();
        _scrollToBottom();
      case ChatReadEvent(:final conversationId, :final readAt):
        if (conversationId != widget.conversationId) return;
        final at = readAt ?? DateTime.now();
        var changed = false;
        setState(() {
          for (var i = 0; i < _messages.length; i++) {
            final message = _messages[i];
            if (message.mine && !message.isRead) {
              _messages[i] = message.markRead(at);
              changed = true;
            }
          }
        });
        if (!changed) return;
      case ChatConnectionEvent(:final connected):
        setState(() => _connected = connected);
        if (connected) _refresh();
      case NotificationRealtimeEvent():
        break;
      case ChatSocketError():
        break;
    }
  }

  void _scheduleRead() {
    _readDebounce?.cancel();
    _readDebounce = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      if (_realtime.isConnected) {
        _realtime.sendRead(widget.conversationId);
      } else {
        unawaited(
          _service.markRead(widget.conversationId).catchError((Object _) {}),
        );
      }
    });
  }

  Future<void> _send() async {
    final body = _controller.text.trim();
    if (body.isEmpty || _sending) return;
    _controller.clear();
    await _sendBody(body);
  }

  Future<void> _sendBody(String body) async {
    if (body.isEmpty) return;
    final local = ChatMessage(
      id: 'local-${DateTime.now().microsecondsSinceEpoch}',
      conversationId: widget.conversationId,
      senderId: appState.user?.id ?? '',
      body: body,
      createdAt: DateTime.now(),
      mine: true,
      pending: true,
    );
    setState(() {
      _messages.add(local);
      _sending = true;
    });
    _scrollToBottom(force: true);
    try {
      final sent = await _service.send(widget.conversationId, body);
      if (!mounted) return;
      setState(() {
        _messages.removeWhere((message) => message.id == local.id);
        if (!_messages.any((message) => message.id == sent.id)) {
          _messages.add(sent);
        }
        _messages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      });
      _scrollToBottom(force: true);
    } on ApiException catch (error) {
      _markFailed(local.id);
      _showMessage(error.message);
    } catch (_) {
      _markFailed(local.id);
      _showMessage('Impossible d’envoyer le message.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _markFailed(String localId) {
    if (!mounted) return;
    setState(() {
      final index = _messages.indexWhere((message) => message.id == localId);
      if (index >= 0) {
        _messages[index] = _messages[index].copyWith(
          pending: false,
          failed: true,
        );
      }
    });
  }

  Future<void> _retry(ChatMessage message) async {
    setState(() => _messages.removeWhere((item) => item.id == message.id));
    await _sendBody(message.body);
  }

  bool get _nearBottom {
    if (!_scroll.hasClients) return true;
    final position = _scroll.position;
    return position.maxScrollExtent - position.pixels < 180;
  }

  void _scrollToBottom({bool force = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      if (!force && !_nearBottom) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _showPrivacyInfo() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Conversation privée'),
        content: const Text(
          'Seuls les participants autorisés de cette conversation peuvent '
          'consulter ces messages. Ils ne sont jamais publiés dans le feed '
          'ni sur votre profil.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Compris'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            _ChatAvatar(title: widget.title, imageUrl: widget.imageUrl),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  material.Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    widget.subtitle ??
                        (_connected ? 'Temps réel' : 'Reconnexion…'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: widget.subtitle == null && !_connected
                          ? palette.warning
                          : palette.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          Tooltip(
            message: _connected ? 'Connecté en temps réel' : 'Reconnexion…',
            child: Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: _connected ? palette.success : palette.warning,
                shape: BoxShape.circle,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Confidentialité',
            onPressed: _showPrivacyInfo,
            icon: const Icon(Icons.lock_outline_rounded, size: 20),
          ),
        ],
      ),
      body: SafeArea(
        child: ContentWidth(
          max: 860,
          child: Column(
            children: [
              Expanded(child: _buildMessages(palette)),
              _buildComposer(palette),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMessages(AppPalette palette) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: _load, child: const Text('Réessayer')),
            ],
          ),
        ),
      );
    }
    if (_messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.forum_outlined, size: 34, color: palette.muted),
              const SizedBox(height: 12),
              Text(
                'Aucun message pour le moment.\nÉcrivez le premier message.',
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.muted, height: 1.5),
              ),
            ],
          ),
        ),
      );
    }

    final items = <Widget>[_PrivacyNote(palette: palette)];
    DateTime? previousDay;
    for (final message in _messages) {
      if (previousDay == null || !_sameDay(previousDay, message.createdAt)) {
        items.add(_DaySeparator(day: message.createdAt));
        previousDay = message.createdAt;
      }
      items.add(
        _MessageBubble(
          key: ValueKey('message-${message.id}'),
          message: message,
          onRetry: message.failed ? () => _retry(message) : null,
        ),
      );
    }
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      children: items,
    );
  }

  Widget _buildComposer(AppPalette palette) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              key: const ValueKey('chat-input'),
              controller: _controller,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.newline,
              decoration: InputDecoration(
                hintText: context.tr('Votre message…'),
                filled: true,
                fillColor: palette.surfaceAlt,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _controller,
            builder: (context, value, _) {
              final canSend = value.text.trim().isNotEmpty && !_sending;
              return IconButton.filled(
                key: const ValueKey('chat-send'),
                onPressed: canSend ? _send : null,
                tooltip: context.tr('Envoyer'),
                style: IconButton.styleFrom(
                  backgroundColor: palette.gold,
                  foregroundColor: palette.onGold,
                  disabledBackgroundColor: palette.surfaceAlt,
                  minimumSize: const Size(46, 46),
                ),
                icon: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send_rounded, size: 20),
              );
            },
          ),
        ],
      ),
    );
  }
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

class _ChatAvatar extends StatelessWidget {
  const _ChatAvatar({required this.title, this.imageUrl});

  final String title;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final url = imageUrl?.trim() ?? '';
    return SizedBox(
      width: 38,
      height: 38,
      child: ClipOval(
        child: url.isEmpty
            ? ColoredBox(
                color: palette.beigeSoft,
                child: Center(
                  child: Text(
                    Formatters.initials(title),
                    style: TextStyle(
                      color: palette.goldDeep,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              )
            : SalonImage(url: url),
      ),
    );
  }
}

class _PrivacyNote extends StatelessWidget {
  const _PrivacyNote({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.lock_outline_rounded, size: 12, color: palette.muted),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              'Conversation privée · réservée aux participants',
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.muted, fontSize: 9.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _DaySeparator extends StatelessWidget {
  const _DaySeparator({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final value = DateTime(day.year, day.month, day.day);
    final difference = today.difference(value).inDays;
    final label = switch (difference) {
      0 => "Aujourd'hui",
      1 => 'Hier',
      _ => Formatters.fullDate(day),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: palette.surfaceAlt,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: palette.border),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: palette.muted,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({super.key, required this.message, this.onRetry});

  final ChatMessage message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final mine = message.mine;
    final maxWidth = math.min(520.0, MediaQuery.sizeOf(context).width * 0.78);
    final time = Formatters.time(TimeOfDay.fromDateTime(message.createdAt));
    final status = _statusLabel(message);

    return Align(
      alignment: mine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Semantics(
        label:
            '${mine ? 'Vous' : 'Interlocuteur'} : ${message.body}. $time${status.isEmpty ? '' : '. $status'}',
        child: Container(
          constraints: BoxConstraints(maxWidth: maxWidth),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          decoration: BoxDecoration(
            color: mine ? palette.gold : palette.surfaceAlt,
            borderRadius: BorderRadiusDirectional.only(
              topStart: const Radius.circular(18),
              topEnd: const Radius.circular(18),
              bottomStart: Radius.circular(mine ? 18 : 4),
              bottomEnd: Radius.circular(mine ? 4 : 18),
            ),
            border: Border.all(color: mine ? palette.gold : palette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              material.Text(
                message.body,
                style: TextStyle(
                  color: mine ? palette.onGold : palette.ink,
                  fontSize: 13.5,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    time,
                    style: TextStyle(
                      color: mine
                          ? palette.onGold.withValues(alpha: 0.62)
                          : palette.muted,
                      fontSize: 9.5,
                    ),
                  ),
                  if (mine) ...[
                    const SizedBox(width: 5),
                    _StatusIcon(message: message, palette: palette),
                  ],
                ],
              ),
              if (message.failed && onRetry != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: InkWell(
                    onTap: onRetry,
                    borderRadius: BorderRadius.circular(6),
                    child: Text(
                      'Non envoyé · Réessayer',
                      style: TextStyle(
                        color: palette.danger,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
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

  String _statusLabel(ChatMessage message) {
    if (message.pending) return 'Envoi en cours';
    if (message.failed) return 'Non envoyé';
    if (message.isRead) return 'Lu';
    return 'Envoyé';
  }
}

class _StatusIcon extends StatelessWidget {
  const _StatusIcon({required this.message, required this.palette});

  final ChatMessage message;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    if (message.pending) {
      return Icon(
        Icons.schedule_rounded,
        size: 12,
        color: palette.onGold.withValues(alpha: 0.6),
      );
    }
    if (message.failed) {
      return Icon(Icons.error_outline_rounded, size: 13, color: palette.danger);
    }
    if (message.isRead) {
      return Tooltip(
        message: 'Lu',
        child: Icon(
          Icons.done_all_rounded,
          size: 14,
          color: palette.onGold,
          semanticLabel: 'Lu',
        ),
      );
    }
    return Tooltip(
      message: 'Envoyé',
      child: Icon(
        Icons.done_rounded,
        size: 14,
        color: palette.onGold.withValues(alpha: 0.62),
        semanticLabel: 'Envoyé',
      ),
    );
  }
}
