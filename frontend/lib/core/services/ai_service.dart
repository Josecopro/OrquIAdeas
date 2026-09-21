import '../config/app_config.dart';
import '../network/api_client.dart';

class AiService {
  AiService({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient(baseUrl: AppConfig.backendBaseUrl);

  final ApiClient _apiClient;

  /// Manda la pregunta. Sin [conversationId] el backend abre un chat nuevo y
  /// devuelve su id y su titulo.
  Future<Map<String, dynamic>> ask(
    String question, {
    required String deviceId,
    String? conversationId,
  }) {
    return _apiClient.post(
      '/chat',
      body: <String, dynamic>{
        'query': question,
        'device_id': deviceId,
        if (conversationId != null) 'conversation_id': conversationId,
      },
    );
  }

  /// Los chats recientes de este dispositivo.
  Future<List<Map<String, dynamic>>> conversations(String deviceId) async {
    final response = await _apiClient.get(
      _path('/conversations', deviceId),
    );
    return _rows(response['conversations']);
  }

  /// Los mensajes de un chat, en orden.
  Future<List<Map<String, dynamic>>> messages(
    String conversationId, {
    required String deviceId,
  }) async {
    final response = await _apiClient.get(
      _path('/conversations/$conversationId/messages', deviceId),
    );
    return _rows(response['messages']);
  }

  // Uri escapa el device_id en vez de pegarlo crudo en el string.
  String _path(String path, String deviceId) {
    return Uri(
      path: path,
      queryParameters: <String, String>{'device_id': deviceId},
    ).toString();
  }

  List<Map<String, dynamic>> _rows(Object? value) {
    return value is List
        ? value.cast<Map<String, dynamic>>().toList(growable: false)
        : const <Map<String, dynamic>>[];
  }
}
