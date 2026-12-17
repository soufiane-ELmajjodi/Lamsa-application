/// Client ⇄ salon conversation summaries and messages.
class ConversationSummary {
  const ConversationSummary({
    required this.id,
    required this.salonId,
    required this.salonName,
    required this.salonCover,
    required this.city,
    required this.clientId,
    required this.clientName,
    required this.updatedAt,
    required this.unreadCount,
    this.professionalName,
    this.lastMessage,
    this.lastMessageSenderId,
    this.lastMessageReadAt,
  });

  final String id;
  final String salonId;
  final String salonName;
  final String salonCover;
  final String city;
  final String clientId;
  final String clientName;
  final String? professionalName;
  final String? lastMessage;
  final String? lastMessageSenderId;
  final DateTime? lastMessageReadAt;
  final DateTime updatedAt;
  final int unreadCount;

  bool lastMessageIsMine(String? userId) =>
      userId != null && lastMessageSenderId == userId;

  bool get lastMessageRead => lastMessageReadAt != null;

  factory ConversationSummary.fromJson(Map<String, dynamic> json) {
    final salon = json['salon'];
    final client = json['client'];
    final professional = json['professional'];
    final last = json['lastMessage'];
    final lastMap = last is Map<String, dynamic> ? last : null;
    return ConversationSummary(
      id: json['id'] as String,
      salonId: salon is Map ? salon['id'] as String? ?? '' : '',
      salonName: salon is Map ? salon['name'] as String? ?? '' : '',
      salonCover: salon is Map ? salon['coverImage'] as String? ?? '' : '',
      city: salon is Map ? salon['city'] as String? ?? '' : '',
      clientId: client is Map ? client['id'] as String? ?? '' : '',
      clientName: client is Map ? client['fullName'] as String? ?? '' : '',
      professionalName: professional is Map
          ? professional['displayName'] as String?
          : null,
      lastMessage: lastMap?['body'] as String?,
      lastMessageSenderId: lastMap?['senderId'] as String?,
      lastMessageReadAt: DateTime.tryParse(lastMap?['readAt'] as String? ?? '')
          ?.toLocal(),
      updatedAt:
          DateTime.tryParse(json['updatedAt'] as String? ?? '')?.toLocal() ??
          DateTime.now(),
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.body,
    required this.createdAt,
    required this.mine,
    this.conversationId = '',
    this.senderId = '',
    this.readAt,
    this.pending = false,
    this.failed = false,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final String body;
  final DateTime createdAt;
  final DateTime? readAt;
  final bool mine;

  /// Optimistic local message while the REST call is in flight.
  final bool pending;

  /// Sending failed; the bubble offers a retry.
  final bool failed;

  bool get isRead => readAt != null;

  factory ChatMessage.fromJson(
    Map<String, dynamic> json, {
    String? currentUserId,
  }) {
    final senderId = json['senderId'] as String? ?? '';
    return ChatMessage(
      id: json['id'] as String,
      conversationId: json['conversationId'] as String? ?? '',
      senderId: senderId,
      body: json['body'] as String? ?? '',
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '')?.toLocal() ??
          DateTime.now(),
      readAt: DateTime.tryParse(json['readAt'] as String? ?? '')?.toLocal(),
      mine:
          json['mine'] == true ||
          (currentUserId != null &&
              currentUserId.isNotEmpty &&
              senderId == currentUserId),
    );
  }

  ChatMessage copyWith({
    String? id,
    String? conversationId,
    String? senderId,
    String? body,
    DateTime? createdAt,
    DateTime? readAt,
    bool? mine,
    bool? pending,
    bool? failed,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      conversationId: conversationId ?? this.conversationId,
      senderId: senderId ?? this.senderId,
      body: body ?? this.body,
      createdAt: createdAt ?? this.createdAt,
      readAt: readAt ?? this.readAt,
      mine: mine ?? this.mine,
      pending: pending ?? this.pending,
      failed: failed ?? this.failed,
    );
  }

  ChatMessage markRead(DateTime at) =>
      readAt == null ? copyWith(readAt: at) : this;
}
