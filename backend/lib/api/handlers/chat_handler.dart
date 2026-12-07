import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';

import '../../ai/llm_client.dart';
import '../../data/supabase_repository.dart';
import '../../env.dart';
import '../../models/chat_request.dart';
import '../json.dart';

/// Cuantos turnos previos se le mandan al modelo como contexto.
const int _contextMessages = 10;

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
        return errorResponse(400, Mensajes.preguntaVacia);
      }

      final deviceId = payload.deviceId.isEmpty
          ? ''
          : normalizeDeviceId(payload.deviceId);
      final requested = payload.conversationId.isEmpty
          ? ''
          : normalizeConversationId(payload.conversationId);

      // El historial es un extra: si Supabase falla, la respuesta igual sale.
      // Por eso conversationId se queda vacio en vez de reventar la peticion.
      var conversationId = '';
      var title = '';
      var context = const <Map<String, String>>[];

      if (deviceId.isNotEmpty && _db.isConfigured) {
        try {
          // La cuenta se crea sola con el primer mensaje del dispositivo.
          await _db.upsertDevice(deviceId);
          if (requested.isEmpty) {
            title = conversationTitle(payload.query);
            conversationId = await _db.createConversation(
              deviceId: deviceId,
              title: title,
            );
          } else {
            conversationId = requested;
            context = _asTurns(
              await _db.messages(
                conversationId,
                deviceId,
                limit: _contextMessages,
              ),
            );
          }
        } catch (error) {
          stderr.writeln('[chat] History not loaded: $error');
          conversationId = '';
          title = '';
        }
      }

      stdout.writeln('[chat] Calling DeepSeek');
      final answer = await _llm.generate(
        messages: <Map<String, String>>[
          ...context,
          <String, String>{'role': 'user', 'content': payload.query},
        ],
      );

      if (conversationId.isNotEmpty) {
        try {
          await _db.saveMessage(
            conversationId: conversationId,
            deviceId: deviceId,
            role: 'user',
            content: payload.query,
          );
          await _db.saveMessage(
            conversationId: conversationId,
            deviceId: deviceId,
            role: 'assistant',
            content: answer,
          );
          await _db.touchConversation(conversationId);
        } catch (error) {
          stderr.writeln('[chat] History not saved: $error');
        }
      }

      return jsonResponse(200, <String, dynamic>{
        'provider': 'deepseek',
        'model': env('DEEPSEEK_MODEL', 'deepseek-chat'),
        'answer': answer,
        if (conversationId.isNotEmpty) 'conversation_id': conversationId,
        if (title.isNotEmpty) 'title': title,
      });
    } on FormatException catch (error) {
      return errorResponse(400, Mensajes.solicitudInvalida, detalle: error);
    } catch (error) {
      // Lo unico que puede tumbar /chat es el modelo: la base ya se aguanta
      // arriba.
      return errorResponse(503, Mensajes.asistenteNoDisponible,
          detalle: '[chat] $error');
    }
  }

  /// Filas de Supabase -> turnos como los espera la API del modelo.
  List<Map<String, String>> _asTurns(List<Map<String, dynamic>> rows) {
    return rows
        .map((Map<String, dynamic> row) => <String, String>{
              'role': row['role'].toString(),
              'content': (row['content'] ?? '').toString(),
            })
        .toList(growable: false);
  }
}

/// Titulo del chat en la lista de recientes: la pregunta recortada sin cortar
/// una palabra por la mitad.
String conversationTitle(String query) {
  const int maxLength = 40;
  final clean = query.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (clean.isEmpty) {
    return 'Nuevo chat';
  }
  if (clean.length <= maxLength) {
    return clean;
  }

  final cut = clean.substring(0, maxLength);
  final lastSpace = cut.lastIndexOf(' ');
  final trimmed = lastSpace > maxLength ~/ 2 ? cut.substring(0, lastSpace) : cut;
  return '${trimmed.trimRight()}...';
}
