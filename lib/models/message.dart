import 'dart:typed_data';

/// File shared inside a chat message (photo, video, PDF or any document).
class ChatAttachment {
  const ChatAttachment({
    required this.url,
    required this.name,
    required this.contentType,
    required this.kind,
    this.size = 0,
  });

  final String url;
  final String name;
  final String contentType;

  /// IMAGE, VIDEO, PDF or FILE.
  final String kind;
  final int size;

  bool get isImage => kind.toUpperCase() == 'IMAGE';
  bool get isVideo => kind.toUpperCase() == 'VIDEO';
  bool get isPdf => kind.toUpperCase() == 'PDF';

  /// Short label used in conversation previews and notifications.
  String get label => switch (kind.toUpperCase()) {
    'IMAGE' => 'Photo',
    'VIDEO' => 'Vidéo',
    'PDF' => 'PDF',
    _ => name.isEmpty ? 'Fichier' : name,
  };

  String get preview {
    final prefix = switch (kind.toUpperCase()) {
      'IMAGE' => 'Photo',
      'VIDEO' => 'Vidéo',
      'PDF' => 'PDF',
      _ => 'Fichier',
    };
    return name.isEmpty ? '[$prefix]' : '[$prefix] $name';
  }

  factory ChatAttachment.fromJson(Map<String, dynamic> json) {
    return ChatAttachment(
      url: json['url'] as String? ?? '',
      name: json['name'] as String? ?? 'fichier',
      contentType: json['contentType'] as String? ?? 'application/octet-stream',
      kind: json['kind'] as String? ?? 'FILE',
      size: (json['size'] as num?)?.toInt() ?? 0,
    );
  }
}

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
    this.lastAttachment,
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
  final ChatAttachment? lastAttachment;
  final DateTime updatedAt;
  final int unreadCount;

  /// Text of the last message, or a readable label when it only carries a file.
  String? get lastMessagePreview {
    final body = lastMessage?.trim() ?? '';
    if (body.isNotEmpty) return body;
    return lastAttachment?.preview;
  }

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
      lastAttachment: lastMap?['attachment'] is Map
          ? ChatAttachment.fromJson(
              (lastMap!['attachment'] as Map).cast<String, dynamic>(),
            )
          : null,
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
    this.attachment,
    this.localBytes,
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

  /// Optional file attached to the message (image, video, PDF, document).
  final ChatAttachment? attachment;

  /// Bytes of a locally picked attachment while it is uploading (not persisted).
  final Uint8List? localBytes;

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
      attachment: json['attachment'] is Map
          ? ChatAttachment.fromJson(
              (json['attachment'] as Map).cast<String, dynamic>(),
            )
          : null,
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
    ChatAttachment? attachment,
    Uint8List? localBytes,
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
      attachment: attachment ?? this.attachment,
      localBytes: localBytes ?? this.localBytes,
      mine: mine ?? this.mine,
      pending: pending ?? this.pending,
      failed: failed ?? this.failed,
    );
  }

  ChatMessage markRead(DateTime at) =>
      readAt == null ? copyWith(readAt: at) : this;
}
