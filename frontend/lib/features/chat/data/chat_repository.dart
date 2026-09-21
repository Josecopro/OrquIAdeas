import '../../../core/services/ai_service.dart';
import '../domain/chat_message.dart';

class ChatRepository {
  ChatRepository({AiService? aiService})
      : _aiService = aiService ?? AiService();

  final AiService _aiService;

  Future<String> askAssistant(String query, {required String deviceId}) {
    return _aiService.ask(query, deviceId: deviceId);
  }

  Future<List<ChatMessage>> history(String deviceId) async {
    final rows = await _aiService.history(deviceId);
    return rows
        .map(
          (Map<String, dynamic> row) => ChatMessage(
            author: row['role'] == 'user' ? Author.user : Author.assistant,
            text: (row['content'] ?? '').toString(),
            timestamp:
                DateTime.tryParse((row['created_at'] ?? '').toString()) ??
                    DateTime.now(),
          ),
        )
        .toList(growable: false);
  }
}
