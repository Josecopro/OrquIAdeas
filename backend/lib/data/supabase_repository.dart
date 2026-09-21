import 'dart:convert';

import 'package:http/http.dart' as http;

import '../env.dart';

/// Acceso a Supabase por su API REST (PostgREST): sin driver de Postgres.
class SupabaseRepository {
  SupabaseRepository({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  String get _url => env('SUPABASE_URL');

  // La service_role key evita depender de las policies; si no esta, usa la publishable.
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

  /// Registra el dispositivo si es nuevo. El dispositivo es la cuenta.
  Future<void> upsertDevice(String deviceId) async {
    await _send(
      'POST',
      '/rest/v1/devices?on_conflict=device_id',
      headers: <String, String>{'Prefer': 'resolution=ignore-duplicates'},
      body: <String, dynamic>{'device_id': deviceId},
    );
  }

  Future<void> saveMessage({
    required String deviceId,
    required String role,
    required String content,
  }) async {
    await _send(
      'POST',
      '/rest/v1/messages',
      body: <String, dynamic>{
        'device_id': deviceId,
        'role': role,
        'content': content,
      },
    );
  }

  /// Ultimos mensajes del dispositivo, en orden cronologico.
  Future<List<Map<String, dynamic>>> history(
    String deviceId, {
    int limit = 50,
  }) async {
    final response = await _send(
      'GET',
      '/rest/v1/messages?device_id=eq.${Uri.encodeComponent(deviceId)}'
          '&select=role,content,created_at&order=created_at.desc&limit=$limit',
    );

    final rows = jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
    return rows.reversed.cast<Map<String, dynamic>>().toList(growable: false);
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

    final response =
        await http.Response.fromStream(await _client.send(request));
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
