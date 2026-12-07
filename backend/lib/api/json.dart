import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';

/// Respuesta JSON. La usan las rutas y el handler de chat.
Response jsonResponse(int status, Map<String, dynamic> body) {
  return Response(
    status,
    body: jsonEncode(body),
    headers: const <String, String>{'Content-Type': 'application/json'},
  );
}

/// Un error para quien usa la app: el detalle tecnico (excepciones, hosts,
/// cuerpos de Supabase o DeepSeek) se queda en el log de Render y nunca sale
/// en la respuesta.
Response errorResponse(int status, String mensaje, {Object? detalle}) {
  if (detalle != null) {
    stderr.writeln('[error $status] $detalle');
  }
  return jsonResponse(status, <String, dynamic>{'error': mensaje});
}

/// Los textos de error que puede ver el usuario, en un solo lugar.
abstract final class Mensajes {
  static const String solicitudInvalida =
      'No pude entender la solicitud. Intenta de nuevo.';
  static const String preguntaVacia = 'Escribe tu pregunta.';
  static const String asistenteNoDisponible =
      'El asistente no está disponible en este momento. Intenta de nuevo en '
      'unos minutos.';
  static const String chatsNoDisponibles =
      'Tus chats guardados no están disponibles en este momento.';
}
