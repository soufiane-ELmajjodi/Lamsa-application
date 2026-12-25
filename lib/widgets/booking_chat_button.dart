import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';
import '../models/booking.dart';
import '../pages/chat_page.dart';
import '../services/api_client.dart';
import '../services/chat_realtime_service.dart';
import '../services/messages_service.dart';
import '../theme/app_theme.dart';
import 'liquid_glass.dart';

/// Opens (or creates) the private conversation tied to a booking's salon and
/// professional, then navigates to the chat thread.
class BookingChatButton extends StatefulWidget {
  const BookingChatButton({
    super.key,
    required this.booking,
    this.service,
    this.realtime,
    this.expanded = false,
    this.onOpen,
  });

  final Booking booking;
  final MessagesService? service;
  final ChatRealtime? realtime;

  /// Full-width pill with label when true, compact round icon otherwise.
  final bool expanded;

  /// Optional hook invoked right after the conversation is resolved.
  final VoidCallback? onOpen;

  @override
  State<BookingChatButton> createState() => _BookingChatButtonState();
}

class _BookingChatButtonState extends State<BookingChatButton> {
  late final MessagesService _service = widget.service ?? MessagesService();
  bool _loading = false;

  String get _label => widget.booking.professional != null
      ? 'Contacter le professionnel'
      : 'Contacter le salon';

  Future<void> _openChat() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final conversation = await _service.startConversation(
        salonId: widget.booking.salon.id,
        professionalId: widget.booking.professional?.id,
      );
      if (!mounted) return;
      widget.onOpen?.call();
      final booking = widget.booking;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChatPage(
            conversationId: conversation.id,
            title: booking.professional?.name ?? booking.salon.name,
            subtitle: booking.professional != null
                ? booking.salon.name
                : [
                    if (booking.salon.district.isNotEmpty)
                      booking.salon.district,
                    if (booking.salon.city.isNotEmpty) booking.salon.city,
                  ].join(', '),
            imageUrl: booking.salon.coverUrl,
            service: _service,
            realtime: widget.realtime,
          ),
        ),
      );
    } on ApiException catch (error) {
      if (mounted) _showError(error.message);
    } catch (_) {
      if (mounted) _showError('Impossible d’ouvrir la conversation.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final spinner = SizedBox(
      width: 16,
      height: 16,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        color: palette.goldDeep,
      ),
    );

    if (widget.expanded) {
      return Semantics(
        button: true,
        label: context.tr(_label),
        child: LiquidGlass(
          radius: 18,
          blur: 18,
          glow: 0.32,
          frost: 0.12,
          padding: EdgeInsets.zero,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: ValueKey('booking-chat-${widget.booking.id}'),
              onTap: _loading ? null : _openChat,
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_loading)
                      spinner
                    else
                      Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 18,
                        color: palette.goldDeep,
                      ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.ink,
                          fontSize: 12.5,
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
      );
    }

    return Tooltip(
      message: context.tr(_label),
      child: Semantics(
        button: true,
        label: context.tr(_label),
        child: Material(
          color: palette.beigeSoft,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey('booking-chat-${widget.booking.id}'),
            customBorder: const CircleBorder(),
            onTap: _loading ? null : _openChat,
            child: SizedBox(
              width: 32,
              height: 32,
              child: Center(
                child: _loading
                    ? spinner
                    : Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 16,
                        color: palette.goldDeep,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
