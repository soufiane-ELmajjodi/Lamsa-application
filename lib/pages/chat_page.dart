import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/material.dart' as material;
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_config.dart';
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
  final ImagePicker _picker = ImagePicker();
  final Map<String, _OutgoingAttachment> _outgoing = {};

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
      if (!mounted) return;
      setState(() {
        // A successful refresh recovers from an earlier load error (offline
        // open, socket reconnect, fallback poller).
        _error = null;
        _loading = false;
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
              (item) =>
                  item.pending && item.mine && _matchesPending(item, message),
            );
            if (pendingIndex >= 0) {
              _outgoing.remove(_messages[pendingIndex].id);
              _messages.removeAt(pendingIndex);
            }
          }
          _messages.removeWhere((item) => item.id == message.id);
          _messages.add(message);
          _messages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        });
        if (!message.mine) _scheduleRead();
        _scrollToBottom();
      case ChatReadEvent(:final conversationId, :final readerId, :final readAt):
        if (conversationId != widget.conversationId) return;
        // Only the *other* side reading makes my own messages "read".
        if (readerId == appState.user?.id) return;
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
      case MessagesUnreadEvent():
        break;
      case FavoritesUnseenEvent():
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
    final outgoing = _outgoing[message.id];
    setState(() => _messages.removeWhere((item) => item.id == message.id));
    if (outgoing != null) {
      _outgoing.remove(message.id);
      await _sendAttachment(outgoing);
      return;
    }
    if (message.attachment != null) return;
    await _sendBody(message.body);
  }

  bool _matchesPending(ChatMessage local, ChatMessage remote) {
    final localAttachment = local.attachment;
    final remoteAttachment = remote.attachment;
    if (remoteAttachment != null) {
      return localAttachment != null &&
          localAttachment.url.isEmpty &&
          localAttachment.name == remoteAttachment.name &&
          localAttachment.kind == remoteAttachment.kind;
    }
    return localAttachment == null && local.body == remote.body;
  }

  Future<void> _sendAttachment(_OutgoingAttachment outgoing) async {
    final localId = 'local-${DateTime.now().microsecondsSinceEpoch}';
    final kind = _attachmentKind(outgoing.contentType, outgoing.filename);
    final local = ChatMessage(
      id: localId,
      conversationId: widget.conversationId,
      senderId: appState.user?.id ?? '',
      body: outgoing.caption ?? '',
      createdAt: DateTime.now(),
      mine: true,
      pending: true,
      localBytes: outgoing.bytes,
      attachment: ChatAttachment(
        url: '',
        name: outgoing.filename,
        contentType: outgoing.contentType,
        kind: kind,
        size: outgoing.bytes.length,
      ),
    );
    _outgoing[localId] = outgoing;
    setState(() {
      _messages.add(local);
      _sending = true;
    });
    _scrollToBottom(force: true);
    try {
      final sent = await _service.sendAttachment(
        widget.conversationId,
        bytes: outgoing.bytes,
        filename: outgoing.filename,
        contentType: outgoing.contentType,
        body: outgoing.caption,
      );
      if (!mounted) return;
      _outgoing.remove(localId);
      setState(() {
        _messages.removeWhere((message) => message.id == localId);
        if (!_messages.any((message) => message.id == sent.id)) {
          _messages.add(sent);
        }
        _messages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      });
      _scrollToBottom(force: true);
    } on ApiException catch (error) {
      _markFailed(localId);
      _showMessage(error.message);
    } catch (_) {
      _markFailed(localId);
      _showMessage('Impossible d’envoyer le fichier.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _openAttachmentSheet() async {
    final choice = await showModalBottomSheet<_AttachmentChoice>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  'Partager',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
            ListTile(
              key: const ValueKey('attach-photo'),
              leading: const Icon(Icons.photo_outlined),
              title: const Text('Photo'),
              onTap: () => Navigator.of(context).pop(_AttachmentChoice.photo),
            ),
            ListTile(
              key: const ValueKey('attach-video'),
              leading: const Icon(Icons.videocam_outlined),
              title: const Text('Vidéo'),
              onTap: () => Navigator.of(context).pop(_AttachmentChoice.video),
            ),
            ListTile(
              key: const ValueKey('attach-pdf'),
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: const Text('PDF'),
              onTap: () => Navigator.of(context).pop(_AttachmentChoice.pdf),
            ),
            ListTile(
              key: const ValueKey('attach-file'),
              leading: const Icon(Icons.attach_file_rounded),
              title: const Text('Autre fichier'),
              onTap: () => Navigator.of(context).pop(_AttachmentChoice.file),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case _AttachmentChoice.photo:
        await _pickMedia(ImageSource.gallery, video: false);
      case _AttachmentChoice.video:
        await _pickMedia(ImageSource.gallery, video: true);
      case _AttachmentChoice.pdf:
        await _pickDocument(pdfOnly: true);
      case _AttachmentChoice.file:
        await _pickDocument(pdfOnly: false);
    }
  }

  Future<void> _pickMedia(ImageSource source, {required bool video}) async {
    try {
      final XFile? picked = video
          ? await _picker.pickVideo(source: source, maxDuration: const Duration(minutes: 5))
          : await _picker.pickImage(
              source: source,
              imageQuality: 88,
              maxWidth: 2048,
            );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      final filename = picked.name.isNotEmpty
          ? picked.name
          : (video ? 'video.mp4' : 'photo.jpg');
      final contentType = _inferContentType(
        filename,
        provided: picked.mimeType,
        fallback: video ? 'video/mp4' : 'image/jpeg',
      );
      await _queueAttachment(bytes, filename, contentType);
    } catch (_) {
      if (mounted) _showMessage('Impossible de sélectionner ce fichier.');
    }
  }

  Future<void> _pickDocument({required bool pdfOnly}) async {
    try {
      final file = await FilePicker.pickFile(
        type: pdfOnly ? FileType.custom : FileType.any,
        allowedExtensions: pdfOnly ? const ['pdf'] : null,
      );
      if (file == null || !mounted) return;
      final size = await file.length();
      if (!mounted) return;
      if (size != null && size > 60 * 1024 * 1024) {
        _showMessage('Le fichier dépasse 60 Mo.');
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      final filename = file.name.isNotEmpty
          ? file.name
          : (pdfOnly ? 'document.pdf' : 'fichier');
      final contentType = _inferContentType(filename, fallback: 'application/octet-stream');
      await _queueAttachment(bytes, filename, contentType);
    } catch (_) {
      if (mounted) _showMessage('Impossible de sélectionner ce fichier.');
    }
  }

  Future<void> _queueAttachment(
    Uint8List bytes,
    String filename,
    String contentType,
  ) async {
    if (bytes.isEmpty) {
      _showMessage('Le fichier est vide.');
      return;
    }
    final kind = _attachmentKind(contentType, filename);
    final maxMb = switch (kind) {
      'VIDEO' => 60,
      'IMAGE' => 8,
      _ => 25,
    };
    if (bytes.length > maxMb * 1024 * 1024) {
      _showMessage('Le fichier dépasse $maxMb Mo.');
      return;
    }
    final caption = _controller.text.trim();
    if (caption.isNotEmpty) _controller.clear();
    await _sendAttachment(
      _OutgoingAttachment(
        bytes: bytes,
        filename: filename,
        contentType: contentType,
        caption: caption.isEmpty ? null : caption,
      ),
    );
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
          IconButton(
            key: const ValueKey('chat-attach'),
            onPressed: _sending ? null : _openAttachmentSheet,
            tooltip: context.tr('Joindre un fichier'),
            icon: const Icon(Icons.attach_file_rounded, size: 22),
            color: palette.goldDeep,
            style: IconButton.styleFrom(
              minimumSize: const Size(42, 46),
              padding: EdgeInsets.zero,
            ),
          ),
          const SizedBox(width: 2),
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
    final attachment = message.attachment;
    final semanticBody = [
      if (attachment != null) attachment.label,
      if (message.body.trim().isNotEmpty) message.body,
    ].join(', ');

    return Align(
      alignment: mine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Semantics(
        label:
            '${mine ? 'Vous' : 'Interlocuteur'} : $semanticBody. $time${status.isEmpty ? '' : '. $status'}',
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
              if (attachment != null) ...[
                _AttachmentView(
                  attachment: attachment,
                  localBytes: message.localBytes,
                  mine: mine,
                  palette: palette,
                ),
                if (message.body.trim().isNotEmpty) const SizedBox(height: 8),
              ],
              if (message.body.trim().isNotEmpty ||
                  attachment == null)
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

enum _AttachmentChoice { photo, video, pdf, file }

class _OutgoingAttachment {
  const _OutgoingAttachment({
    required this.bytes,
    required this.filename,
    required this.contentType,
    this.caption,
  });

  final Uint8List bytes;
  final String filename;
  final String contentType;
  final String? caption;
}

String _attachmentKind(String contentType, String filename) {
  final mime = contentType.toLowerCase();
  final ext = filename.contains('.')
      ? filename.substring(filename.lastIndexOf('.')).toLowerCase()
      : '';
  if (mime.startsWith('image/') ||
      const {'.jpg', '.jpeg', '.png', '.webp', '.gif'}.contains(ext)) {
    return 'IMAGE';
  }
  if (mime.startsWith('video/') ||
      const {'.mp4', '.mov', '.webm'}.contains(ext)) {
    return 'VIDEO';
  }
  if (mime == 'application/pdf' || ext == '.pdf') return 'PDF';
  return 'FILE';
}

String _inferContentType(
  String filename, {
  String? provided,
  String fallback = 'application/octet-stream',
}) {
  final given = (provided ?? '').split(';').first.trim().toLowerCase();
  if (given.isNotEmpty && given != 'application/octet-stream') {
    // Keep image/video/PDF types; generic types are refined from the extension.
    if (given.startsWith('image/') ||
        given.startsWith('video/') ||
        given == 'application/pdf' ||
        given.startsWith('application/vnd.') ||
        given.startsWith('application/msword') ||
        given == 'text/plain' ||
        given == 'text/csv' ||
        given == 'application/zip' ||
        given == 'application/rtf') {
      return given;
    }
  }
  final lower = filename.toLowerCase();
  final ext = lower.contains('.') ? lower.substring(lower.lastIndexOf('.')) : '';
  return switch (ext) {
    '.jpg' || '.jpeg' => 'image/jpeg',
    '.png' => 'image/png',
    '.webp' => 'image/webp',
    '.gif' => 'image/gif',
    '.mp4' => 'video/mp4',
    '.mov' => 'video/quicktime',
    '.webm' => 'video/webm',
    '.pdf' => 'application/pdf',
    '.doc' => 'application/msword',
    '.docx' =>
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    '.xls' => 'application/vnd.ms-excel',
    '.xlsx' =>
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    '.ppt' => 'application/vnd.ms-powerpoint',
    '.pptx' =>
      'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    '.txt' => 'text/plain',
    '.csv' => 'text/csv',
    '.zip' => 'application/zip',
    '.rar' => 'application/vnd.rar',
    '.7z' => 'application/x-7z-compressed',
    '.rtf' => 'application/rtf',
    _ => fallback,
  };
}

String _formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes o';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} Ko';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} Mo';
}

class _AttachmentView extends StatelessWidget {
  const _AttachmentView({
    required this.attachment,
    required this.mine,
    required this.palette,
    this.localBytes,
  });

  final ChatAttachment attachment;
  final Uint8List? localBytes;
  final bool mine;
  final AppPalette palette;

  Future<void> _openFile(BuildContext context) async {
    final raw = attachment.url.trim();
    if (raw.isEmpty) return;
    final uri = Uri.parse(AppConfig.mediaUrl(raw));
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('Impossible d’ouvrir ce fichier.')),
          );
      }
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Impossible d’ouvrir ce fichier.')),
        );
    }
  }

  void _openImage(BuildContext context) {
    final url = attachment.url.trim();
    if (url.isEmpty) return;
    showDialog<void>(
      context: context,
      barrierColor: Colors.black,
      builder: (context) => GestureDetector(
        onTap: () => Navigator.of(context).pop(),
        child: Scaffold(
          backgroundColor: Colors.black,
          body: SafeArea(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Center(
                  child: InteractiveViewer(
                    maxScale: 4,
                    child: CachedNetworkImage(
                      imageUrl: AppConfig.mediaUrl(url),
                      fit: BoxFit.contain,
                      placeholder: (_, _) => const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      ),
                      errorWidget: (_, _, _) => const Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white54,
                        size: 48,
                      ),
                    ),
                  ),
                ),
                PositionedDirectional(
                  top: 8,
                  end: 8,
                  child: IconButton(
                    tooltip: 'Fermer',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    if (attachment.isImage && attachment.url.isNotEmpty) {
      return GestureDetector(
        onTap: () => _openImage(context),
        child: ClipRRect(
          borderRadius: radius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 240,
              maxHeight: 280,
              minWidth: 140,
              minHeight: 100,
            ),
            child: CachedNetworkImage(
              imageUrl: AppConfig.mediaUrl(attachment.url),
              fit: BoxFit.cover,
              placeholder: (_, _) => Container(
                width: 180,
                height: 140,
                color: palette.surfaceAlt,
                child: const Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ),
              errorWidget: (_, _, _) => Container(
                width: 180,
                height: 120,
                color: palette.surfaceAlt,
                alignment: Alignment.center,
                child: Icon(
                  Icons.broken_image_outlined,
                  color: palette.muted,
                ),
              ),
            ),
          ),
        ),
      );
    }
    if (attachment.isImage && localBytes != null) {
      return ClipRRect(
        borderRadius: radius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 240,
            maxHeight: 280,
            minWidth: 140,
            minHeight: 100,
          ),
          child: Image.memory(
            localBytes!,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _fileTile(context, radius),
          ),
        ),
      );
    }
    return _fileTile(context, radius);
  }

  Widget _fileTile(BuildContext context, BorderRadius radius) {
    final background = mine
        ? palette.onGold.withValues(alpha: 0.12)
        : palette.surface;
    final foreground = mine ? palette.onGold : palette.ink;
    final muted = mine
        ? palette.onGold.withValues(alpha: 0.72)
        : palette.muted;
    final icon = switch (attachment.kind.toUpperCase()) {
      'IMAGE' => Icons.image_outlined,
      'VIDEO' => Icons.play_circle_fill_rounded,
      'PDF' => Icons.picture_as_pdf_rounded,
      _ => Icons.insert_drive_file_outlined,
    };
    final title = switch (attachment.kind.toUpperCase()) {
      'VIDEO' => 'Vidéo',
      'PDF' => 'Document PDF',
      _ => attachment.name,
    };
    final canOpen = attachment.url.trim().isNotEmpty;
    final tile = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: background,
        borderRadius: radius,
        border: Border.all(
          color: mine
              ? palette.onGold.withValues(alpha: 0.25)
              : palette.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: foreground, size: 26),
          const SizedBox(width: 9),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                material.Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: material.TextStyle(
                    color: foreground,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  attachment.kind.toUpperCase() == 'FILE'
                      ? _formatFileSize(attachment.size)
                      : '${attachment.name} · ${_formatFileSize(attachment.size)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: muted, fontSize: 9.5),
                ),
              ],
            ),
          ),
          if (canOpen) ...[
            const SizedBox(width: 6),
            Icon(Icons.open_in_new_rounded, color: muted, size: 15),
          ],
        ],
      ),
    );
    if (!canOpen) return tile;
    return InkWell(
      onTap: () => _openFile(context),
      borderRadius: radius,
      child: tile,
    );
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
