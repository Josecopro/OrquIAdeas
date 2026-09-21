import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import '../env.dart';

/// Cliente del modelo de lenguaje. DeepSeek expone la API de OpenAI.
class DeepSeekClient {
  DeepSeekClient({http.Client? client}) : _client = client ?? _defaultClient();

  /// Permite certificados autofirmados solo con DART_ALLOW_BAD_CERT=true.
  static http.Client _defaultClient() {
    if (env('DART_ALLOW_BAD_CERT') != 'true') {
      return http.Client();
    }
    return IOClient(
      HttpClient()..badCertificateCallback = (cert, host, port) => true,
    );
  }

  final http.Client _client;

  Future<String> generate({required String prompt}) async {
    final apiKey = env('DEEPSEEK_API_KEY');
    if (apiKey.isEmpty) {
      throw Exception('DEEPSEEK_API_KEY is required.');
    }

    final response = await _client.post(
      Uri.parse('https://api.deepseek.com/chat/completions'),
      headers: <String, String>{
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $apiKey',
      },
      body: jsonEncode(<String, dynamic>{
        'model': env('DEEPSEEK_MODEL', 'deepseek-chat'),
        'messages': <Map<String, String>>[
          <String, String>{'role': 'user', 'content': prompt},
        ],
        'temperature': 0.3,
        'max_tokens': 2048,
      }),
    );

    if (response.statusCode >= 400) {
      throw Exception('DeepSeek error: ${response.body}');
    }

    final payload =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final choices = payload['choices'];
    if (choices is List && choices.isNotEmpty) {
      final message = (choices.first as Map<String, dynamic>)['message'];
      if (message is Map<String, dynamic>) {
        final text = (message['content'] ?? '').toString().trim();
        if (text.isNotEmpty) {
          return text;
        }
      }
    }

    return 'No response from DeepSeek model.';
  }
}
