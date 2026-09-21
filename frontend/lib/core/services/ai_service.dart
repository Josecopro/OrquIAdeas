import '../config/app_config.dart';
import '../network/api_client.dart';

class AiService {
  AiService({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient(baseUrl: AppConfig.backendBaseUrl);

  final ApiClient _apiClient;

  Future<String> ask(String question, {required String deviceId}) async {
    final response = await _apiClient.post(
      '/chat',
      body: {'query': question, 'device_id': deviceId},
    );

    return response['answer']?.toString() ??
        'No fue posible obtener una respuesta del modelo.';
  }

  /// Conversaciones anteriores de este dispositivo.
  Future<List<Map<String, dynamic>>> history(String deviceId) async {
    final response = await _apiClient.get('/history?device_id=$deviceId');
    final messages = response['messages'];
    return messages is List
        ? messages.cast<Map<String, dynamic>>()
        : const <Map<String, dynamic>>[];
  }
}
