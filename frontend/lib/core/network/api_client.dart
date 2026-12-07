import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// El backend no contesto: sin internet, o dormido. Render apaga el servicio
/// gratuito a los 15 minutos y el arranque en frio pasa de 30 segundos.
class ApiUnavailable implements Exception {
  ApiUnavailable(this.detail);

  final String detail;

  @override
  String toString() => 'ApiUnavailable: $detail';
}

/// El backend contesto, pero con un error. [servicioCaido] distingue "el
/// servicio no funciona ahora" (5xx: el modelo o la base caidos) de una
/// solicitud que el backend rechazo.
class ApiError implements Exception {
  ApiError(this.status, this.detail);

  final int status;
  final String detail;

  bool get servicioCaido => status >= 500;

  @override
  String toString() => 'ApiError $status: $detail';
}

class ApiClient {
  ApiClient({required this.baseUrl, http.Client? httpClient})
      : _httpClient = httpClient ?? http.Client();

  final String baseUrl;
  final http.Client _httpClient;

  /// Una pregunta al modelo puede tardar: al arranque en frio se le suma el
  /// tiempo que el LLM pasa escribiendo la respuesta.
  static const Duration writeTimeout = Duration(seconds: 90);
  static const Duration readTimeout = Duration(seconds: 30);

  Future<Map<String, dynamic>> get(String path) {
    return _send(
      () => _httpClient.get(Uri.parse('$baseUrl$path')),
      readTimeout,
    );
  }

  Future<Map<String, dynamic>> post(
    String path, {
    required Map<String, dynamic> body,
    Map<String, String>? headers,
  }) {
    return _send(
      () => _httpClient.post(
        Uri.parse('$baseUrl$path'),
        headers: <String, String>{
          'Content-Type': 'application/json',
          ...?headers,
        },
        body: jsonEncode(body),
      ),
      writeTimeout,
    );
  }

  Future<Map<String, dynamic>> _send(
    Future<http.Response> Function() request,
    Duration timeout,
  ) async {
    final http.Response response;
    try {
      response = await request().timeout(timeout);
    } on TimeoutException {
      throw ApiUnavailable('sin respuesta en ${timeout.inSeconds}s');
    } on http.ClientException catch (error) {
      // En movil los SocketException llegan envueltos aqui; en web esto es lo
      // unico que hay, porque dart:io no existe.
      throw ApiUnavailable(error.message);
    }

    return _decode(response);
  }

  Map<String, dynamic> _decode(http.Response response) {
    if (response.statusCode >= 400) {
      throw ApiError(response.statusCode, response.body);
    }

    // Un proxy o una pagina de error de Render no es JSON: para el usuario
    // es lo mismo que un servicio caido.
    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException catch (error) {
      throw ApiError(502, 'respuesta que no es JSON: $error');
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiError(502, 'respuesta que no es un objeto JSON');
    }

    return decoded;
  }
}
