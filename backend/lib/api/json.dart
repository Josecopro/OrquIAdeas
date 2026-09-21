import 'dart:convert';

import 'package:shelf/shelf.dart';

/// Respuesta JSON. La usan las rutas y el handler de chat.
Response jsonResponse(int status, Map<String, dynamic> body) {
  return Response(
    status,
    body: jsonEncode(body),
    headers: const <String, String>{'Content-Type': 'application/json'},
  );
}
