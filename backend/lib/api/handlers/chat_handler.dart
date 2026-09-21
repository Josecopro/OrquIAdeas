import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';

import '../../ai/llm_client.dart';
import '../../data/supabase_repository.dart';
import '../../env.dart';
import '../../models/chat_request.dart';

class ChatHandler {
  ChatHandler({DeepSeekClient? llm, SupabaseRepository? db})
      : _llm = llm ?? DeepSeekClient(),
        _db = db ?? SupabaseRepository();

  final DeepSeekClient _llm;
  final SupabaseRepository _db;

  Future<Response> handle(Request request) async {
    try {
      final body = await request.readAsString();
      final payload =
          ChatRequest.fromJson(jsonDecode(body) as Map<String, dynamic>);

      if (payload.query.isEmpty) {
        return _json(400, <String, dynamic>{
          'error': 'The field query is required.',
        });
      }

      final deviceId = payload.deviceId.isEmpty
          ? ''
          : normalizeDeviceId(payload.deviceId);

      stdout.writeln('[chat] Calling DeepSeek');
      final answer = await _llm.generate(prompt: _buildPrompt(payload.query));

      if (deviceId.isNotEmpty && _db.isConfigured) {
        // El historial es un extra: si Supabase falla, la respuesta igual sale.
        try {
          // La cuenta se crea sola con el primer mensaje del dispositivo.
          await _db.upsertDevice(deviceId);
          await _db.saveMessage(
              deviceId: deviceId, role: 'user', content: payload.query);
          await _db.saveMessage(
              deviceId: deviceId, role: 'assistant', content: answer);
        } catch (error) {
          stderr.writeln('[chat] History not saved: $error');
        }
      }

      return _json(200, <String, dynamic>{
        'provider': 'deepseek',
        'model': env('DEEPSEEK_MODEL', 'deepseek-chat'),
        'answer': answer,
      });
    } on FormatException catch (error) {
      return _json(400, <String, dynamic>{'error': error.message});
    } catch (error) {
      stderr.writeln('[chat] Error: $error');
      return _json(500, <String, dynamic>{'error': error.toString()});
    }
  }

  String _buildPrompt(String query) {
    return '''
Eres un asistente experto en aprovechamiento sostenible de cascarilla de cafe.
Responde de forma practica para pequenos caficultores.
Pregunta del usuario: $query
''';
  }
}

Response _json(int status, Map<String, dynamic> body) {
  return Response(
    status,
    body: jsonEncode(body),
    headers: const <String, String>{'Content-Type': 'application/json'},
  );
}
