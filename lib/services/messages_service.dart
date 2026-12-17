import '../models/message.dart';
import 'api_client.dart';

/// Client ⇄ salon messaging API.
class MessagesService {
  MessagesService({ApiClient? client}) : _client = client ?? apiClient;

  final ApiClient _client;

  Future<List<ConversationSummary>> conversations() async {
    final response = await _client.get('/conversations', auth: true);
    final data = response['data'];
    return [
      if (data is List)
        for (final item in data)
          if (item is Map<String, dynamic>) ConversationSummary.fromJson(item),
    ];
  }

  Future<ConversationSummary> startConversation({
    String? salonId,
    String? clientId,
    String? professionalId,
    String? message,
  }) async {
    final response = await _client.post(
      '/conversations',
      auth: true,
      body: {
        if (salonId != null && salonId.isNotEmpty) 'salonId': salonId,
        if (clientId != null && clientId.isNotEmpty) 'clientId': clientId,
        if (professionalId != null) 'professionalId': professionalId,
        if (message != null && message.trim().isNotEmpty)
          'message': message.trim(),
      },
    );
    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException('Réponse inattendue du serveur.');
    }
    return ConversationSummary.fromJson(data);
  }

  /// Single-use, 60-second ticket used to authenticate the realtime socket.
  Future<String> socketTicket() async {
    final response = await _client.post('/conversations/ws-ticket', auth: true);
    final data = response['data'];
    final ticket = data is Map ? data['ticket'] : null;
    if (ticket is! String || ticket.isEmpty) {
      throw const ApiException('Connexion temps réel indisponible.');
    }
    return ticket;
  }

  /// Marks every incoming message of the thread as read.
  Future<void> markRead(String conversationId) async {
    await _client.post('/conversations/$conversationId/read', auth: true);
  }

  Future<List<ChatMessage>> messages(
    String conversationId, {
    DateTime? after,
  }) async {
    final response = await _client.get(
      '/conversations/$conversationId/messages',
      query: {
        'limit': '200',
        if (after != null) 'after': after.toUtc().toIso8601String(),
      },
      auth: true,
    );
    final data = response['data'];
    final list = data is Map ? data['messages'] : null;
    return [
      if (list is List)
        for (final item in list)
          if (item is Map<String, dynamic>) ChatMessage.fromJson(item),
    ];
  }

  Future<ChatMessage> send(String conversationId, String body) async {
    final response = await _client.post(
      '/conversations/$conversationId/messages',
      auth: true,
      body: {'body': body.trim()},
    );
    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException('Réponse inattendue du serveur.');
    }
    return ChatMessage.fromJson(data);
  }
}
