import '../../../core/services/ai_service.dart';
import '../domain/chat_message.dart';
import '../domain/conversation.dart';

/// Lo que devuelve el backend al responder una pregunta.
class ChatReply {
  ChatReply({required this.answer, this.conversationId, this.title});

  final String answer;

  /// Nulo si el backend no pudo guardar: la respuesta llega igual, pero el
  /// chat no queda en la lista de recientes.
  final String? conversationId;
  final String? title;
}

class ChatRepository {
  ChatRepository({AiService? aiService}) : _aiService = aiService ?? AiService();

  final AiService _aiService;

  Future<ChatReply> ask(
    String query, {
    required String deviceId,
    String? conversationId,
  }) async {
    final response = await _aiService.ask(
      query,
      deviceId: deviceId,
      conversationId: conversationId,
    );

    return ChatReply(
      answer: _text(response['answer']) ??
          'No fue posible obtener una respuesta del modelo.',
      conversationId: _text(response['conversation_id']),
      title: _text(response['title']),
    );
  }

  Future<List<Conversation>> conversations(String deviceId) async {
    final rows = await _aiService.conversations(deviceId);
    return rows.map(Conversation.fromJson).toList(growable: false);
  }

  Future<List<ChatMessage>> messages(
    String conversationId, {
    required String deviceId,
  }) async {
    final rows = await _aiService.messages(conversationId, deviceId: deviceId);
    return rows
        .map(
          (Map<String, dynamic> row) => ChatMessage(
            author: row['role'] == 'user' ? Author.user : Author.assistant,
            text: (row['content'] ?? '').toString(),
            timestamp:
                DateTime.tryParse((row['created_at'] ?? '').toString())
                        ?.toLocal() ??
                    DateTime.now(),
          ),
        )
        .toList(growable: false);
  }

  String? _text(Object? value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }
}
