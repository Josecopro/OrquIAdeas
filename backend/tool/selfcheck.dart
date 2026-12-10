// Chequeo minimo: dart run --enable-asserts tool/selfcheck.dart
import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:orquiadeas_backend/api/handlers/chat_handler.dart';
import 'package:orquiadeas_backend/api/json.dart';
import 'package:orquiadeas_backend/data/supabase_repository.dart';

Future<void> main() async {
  _deviceIds();
  _conversationIds();
  _titles();
  await _errores();
  await _baseCaida();
  print('selfcheck OK');
}

/// El detalle tecnico va al log, nunca a la respuesta que ve el usuario.
Future<void> _errores() async {
  final respuesta = errorResponse(
    503,
    Mensajes.chatsNoDisponibles,
    detalle: Exception("Failed host lookup: 'abc.supabase.co'"),
  );
  final cuerpo = await respuesta.readAsString();
  assert(respuesta.statusCode == 503);
  assert(cuerpo.contains('no están disponibles'));
  assert(!cuerpo.contains('supabase') && !cuerpo.contains('Exception'));
}

/// Con claves puestas, aunque el entorno no las tenga.
class _Base extends SupabaseRepository {
  _Base(Future<http.Response> Function(http.Request) responder)
      : super(
          client: MockClient(responder),
          limite: const Duration(milliseconds: 50),
        );

  @override
  bool get isConfigured => true;
}

/// Tener claves no es tener base, y una base colgada no cuelga al backend.
Future<void> _baseCaida() async {
  assert(await _Base((_) async => http.Response('[]', 200)).responde());
  assert(!await _Base((_) async => http.Response('pausado', 540)).responde());
  assert(!await _Base((_) async => throw http.ClientException('sin DNS'))
      .responde());

  final colgada = _Base((_) => Completer<http.Response>().future);
  assert(!await colgada.responde());
  try {
    await colgada.conversations('a1b2c3d4e5f60718');
    throw StateError('no corto la espera');
  } on TimeoutException {
    // esperado
  }
}

void _deviceIds() {
  assert(normalizeDeviceId('  a1b2c3d4e5f60718a1b2c3d4e5f60718  ') ==
      'a1b2c3d4e5f60718a1b2c3d4e5f60718');
  assert(normalizeDeviceId('9f8e-7d6c-5b4a-3928-1706') ==
      '9f8e-7d6c-5b4a-3928-1706');

  _rejects(normalizeDeviceId, <String>[
    '',
    'corto',
    'tiene espacios aqui dentro xx',
    'punto.y.coma;drop',
    'x' * 65,
  ]);
}

void _conversationIds() {
  assert(normalizeConversationId('  3f2504e0-4f89-11d3-9a0c-0305e82c3301  ') ==
      '3f2504e0-4f89-11d3-9a0c-0305e82c3301');

  _rejects(normalizeConversationId, <String>[
    '',
    '3f2504e0-4f89-11d3-9a0c',
    '3f2504e0-4f89-11d3-9a0c-0305e82c3301-extra',
    'zzzzzzzz-4f89-11d3-9a0c-0305e82c3301',
    // Un id de dispositivo no sirve como id de conversacion.
    'a1b2c3d4e5f60718a1b2c3d4e5f60718',
  ]);
}

void _titles() {
  assert(conversationTitle('Como hago un biofiltro?') ==
      'Como hago un biofiltro?');
  // Espacios y saltos de linea colapsan a uno solo.
  assert(conversationTitle('  Como   hago\n un biofiltro? ') ==
      'Como hago un biofiltro?');

  // Mas de 40 caracteres: corta en el espacio anterior, sin partir palabras.
  final long = conversationTitle(
    'Como preparo carbon activado con cascarilla de cafe en la finca',
  );
  assert(long.endsWith('...'), long);
  assert(long.length <= 43, long);
  assert(!long.contains('  '), long);
  assert(long == 'Como preparo carbon activado con...', long);

  // Una sola palabra larguisima no tiene donde cortar: se parte igual.
  final oneWord = conversationTitle('x' * 80);
  assert(oneWord == '${'x' * 40}...', oneWord);
}

void _rejects(String Function(String) parse, List<String> values) {
  for (final value in values) {
    try {
      parse(value);
      throw StateError('acepto "$value"');
    } on FormatException {
      // esperado
    }
  }
}
