import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../env.dart';

/// Acceso a Supabase por su API REST (PostgREST): sin driver de Postgres.
class SupabaseRepository {
  SupabaseRepository({
    http.Client? client,
    this.limite = const Duration(seconds: 5),
  }) : _client = client ?? http.Client();

  final http.Client _client;

  /// Cuanto se espera cada llamada. El historial es un extra: una base colgada
  /// no puede dejar esperando la respuesta del modelo.
  final Duration limite;

  String get _url => env('SUPABASE_URL');

  // La service_role key ignora RLS; si no esta, cae a la publishable.
  String get _key => env(
        'SUPABASE_SERVICE_ROLE_KEY',
        env('SUPABASE_PUBLISHABLE_KEY'),
      );

  bool get isConfigured => _url.isNotEmpty && _key.isNotEmpty;

  Map<String, String> get _headers => <String, String>{
        'Content-Type': 'application/json',
        'apikey': _key,
        'Authorization': 'Bearer $_key',
      };

  /// Si la base contesta de verdad. Tener claves no basta: con el proyecto
  /// pausado siguen ahi. Espera menos que [limite] porque Render consulta
  /// /health y da por caido al servicio que tarda 5 segundos.
  Future<bool> responde() async {
    if (!isConfigured) {
      return false;
    }
    try {
      await _send('GET', '/rest/v1/devices?select=device_id&limit=1')
          .timeout(const Duration(seconds: 3));
      return true;
    } catch (error) {
      stderr.writeln('[health] Supabase no responde: $error');
      return false;
    }
  }

  /// Registra el dispositivo si es nuevo. El dispositivo es la cuenta.
  Future<void> upsertDevice(String deviceId) async {
    await _send(
      'POST',
      '/rest/v1/devices?on_conflict=device_id',
      headers: const <String, String>{'Prefer': 'resolution=ignore-duplicates'},
      body: <String, dynamic>{'device_id': deviceId},
    );
  }

  /// Abre un chat nuevo y devuelve su id.
  Future<String> createConversation({
    required String deviceId,
    required String title,
  }) async {
    final response = await _send(
      'POST',
      '/rest/v1/conversations',
      headers: const <String, String>{'Prefer': 'return=representation'},
      body: <String, dynamic>{'device_id': deviceId, 'title': title},
    );

    final rows = _rows(response);
    if (rows.isEmpty) {
      throw Exception('Supabase no devolvio la conversacion creada.');
    }
    return rows.first['id'].toString();
  }

  /// Los chats recientes del dispositivo, del mas nuevo al mas viejo.
  Future<List<Map<String, dynamic>>> conversations(
    String deviceId, {
    int limit = 30,
  }) async {
    final response = await _send(
      'GET',
      '/rest/v1/conversations?device_id=eq.${Uri.encodeComponent(deviceId)}'
          '&select=id,title,updated_at&order=updated_at.desc&limit=$limit',
    );
    return _rows(response);
  }

  /// Mensajes de un chat, en orden cronologico. Filtra tambien por device_id:
  /// un id de conversacion ajeno no devuelve nada.
  Future<List<Map<String, dynamic>>> messages(
    String conversationId,
    String deviceId, {
    int limit = 100,
  }) async {
    final response = await _send(
      'GET',
      '/rest/v1/messages'
          '?conversation_id=eq.${Uri.encodeComponent(conversationId)}'
          '&device_id=eq.${Uri.encodeComponent(deviceId)}'
          '&select=role,content,created_at&order=created_at.desc&limit=$limit',
    );
    // Se piden los ultimos (desc) y se voltean: con asc+limit saldrian los
    // primeros, que no es lo que se quiere ver al abrir un chat largo.
    return _rows(response).reversed.toList(growable: false);
  }

  Future<void> saveMessage({
    required String conversationId,
    required String deviceId,
    required String role,
    required String content,
  }) async {
    await _send(
      'POST',
      '/rest/v1/messages',
      body: <String, dynamic>{
        'conversation_id': conversationId,
        'device_id': deviceId,
        'role': role,
        'content': content,
      },
    );
  }

  /// Sube el chat al principio de la lista de recientes.
  Future<void> touchConversation(String conversationId) async {
    await _send(
      'PATCH',
      '/rest/v1/conversations?id=eq.${Uri.encodeComponent(conversationId)}',
      body: <String, dynamic>{
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
    );
  }

  List<Map<String, dynamic>> _rows(http.Response response) {
    final rows = jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
    return rows.cast<Map<String, dynamic>>().toList(growable: false);
  }

  Future<http.Response> _send(
    String method,
    String path, {
    Map<String, String>? headers,
    Map<String, dynamic>? body,
  }) async {
    if (!isConfigured) {
      throw Exception('SUPABASE_URL and a Supabase key are required.');
    }

    final request = http.Request(method, Uri.parse('$_url$path'))
      ..headers.addAll(<String, String>{..._headers, ...?headers});
    if (body != null) {
      request.body = jsonEncode(body);
    }

    final response = await _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(limite);
    if (response.statusCode >= 400) {
      throw Exception('Supabase error ${response.statusCode}: ${response.body}');
    }
    return response;
  }
}

/// El id del dispositivo lo genera la app: hex, letras o guiones.
final RegExp _deviceIdPattern = RegExp(r'^[a-zA-Z0-9-]{16,64}$');

String normalizeDeviceId(String raw) {
  final value = raw.trim();
  if (!_deviceIdPattern.hasMatch(value)) {
    throw FormatException('Id de dispositivo invalido: $raw');
  }
  return value;
}

/// El id de conversacion lo genera Postgres: uuid.
final RegExp _uuidPattern = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}'
  r'-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

String normalizeConversationId(String raw) {
  final value = raw.trim();
  if (!_uuidPattern.hasMatch(value)) {
    throw FormatException('Id de conversacion invalido: $raw');
  }
  return value;
}
