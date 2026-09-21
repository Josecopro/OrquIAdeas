import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:orquiadeas/core/network/api_client.dart';
import 'package:orquiadeas/core/services/ai_service.dart';
import 'package:orquiadeas/core/services/session.dart';
import 'package:orquiadeas/core/services/voice.dart';
import 'package:orquiadeas/features/chat/data/chat_repository.dart';
import 'package:orquiadeas/features/chat/domain/chat_message.dart';
import 'package:orquiadeas/features/chat/domain/conversation.dart';

/// Repositorio con el backend simulado. Ejercita el camino real:
/// ApiClient -> AiService -> ChatRepository.
ChatRepository _repository(
  Object Function(http.Request request) respond, {
  List<http.Request>? seen,
}) {
  final client = MockClient((http.Request request) async {
    seen?.add(request);
    final result = respond(request);
    if (result is http.Response) {
      return result;
    }
    return http.Response(
      jsonEncode(result),
      200,
      headers: <String, String>{'content-type': 'application/json'},
    );
  });

  return ChatRepository(
    aiService: AiService(
      apiClient: ApiClient(baseUrl: 'http://backend.test', httpClient: client),
    ),
  );
}

void main() {
  test('el id del dispositivo se crea una vez y no cambia', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});

    final first = await Session.deviceId();
    final second = await Session.deviceId();

    expect(first, hasLength(32));
    expect(second, first);
    expect(
      SharedPreferences.getInstance().then((p) => p.getString('device_id')),
      completion(first),
    );
  });

  test('una respuesta sin conversation_id no rompe nada', () async {
    // Pasa cuando Supabase falla: el backend contesta igual, pero el chat no
    // se guardo y no debe quedar apuntando a una conversacion inexistente.
    final repository = _repository(
      (_) => <String, dynamic>{'answer': 'Usa cascarilla seca.'},
    );

    final reply = await repository.ask(
      'Como hago un biofiltro?',
      deviceId: 'a1b2c3d4e5f60718a1b2c3d4e5f60718',
    );

    expect(reply.answer, 'Usa cascarilla seca.');
    expect(reply.conversationId, isNull);
    expect(reply.title, isNull);
  });

  test('el chat nuevo se queda con el id y el titulo del backend', () async {
    final seen = <http.Request>[];
    final repository = _repository(
      (_) => <String, dynamic>{
        'answer': 'Listo.',
        'conversation_id': '3f2504e0-4f89-11d3-9a0c-0305e82c3301',
        'title': 'Como hago un biofiltro?',
      },
      seen: seen,
    );

    final reply = await repository.ask(
      'Como hago un biofiltro?',
      deviceId: 'a1b2c3d4e5f60718a1b2c3d4e5f60718',
    );

    expect(reply.conversationId, '3f2504e0-4f89-11d3-9a0c-0305e82c3301');
    expect(reply.title, 'Como hago un biofiltro?');
    // Sin conversation_id en el cuerpo, el backend abre un chat nuevo.
    expect(
      jsonDecode(seen.single.body) as Map<String, dynamic>,
      isNot(contains('conversation_id')),
    );
  });

  test('los chats recientes se mapean y el titulo vacio tiene respaldo',
      () async {
    final repository = _repository(
      (_) => <String, dynamic>{
        'conversations': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': '3f2504e0-4f89-11d3-9a0c-0305e82c3301',
            'title': 'Carbon activado',
            'updated_at': '2026-09-20T10:00:00Z',
          },
          <String, dynamic>{
            'id': '3f2504e0-4f89-11d3-9a0c-0305e82c3302',
            'title': '   ',
            'updated_at': 'no es una fecha',
          },
        ],
      },
    );

    final conversations = await repository.conversations('a' * 32);

    expect(conversations, hasLength(2));
    expect(conversations.first.title, 'Carbon activado');
    expect(conversations.last.title, 'Nuevo chat');
  });

  test('los mensajes de un chat conservan orden y autor', () async {
    final seen = <http.Request>[];
    final repository = _repository(
      (_) => <String, dynamic>{
        'messages': <Map<String, dynamic>>[
          <String, dynamic>{
            'role': 'user',
            'content': 'Hola',
            'created_at': '2026-09-20T10:00:00Z',
          },
          <String, dynamic>{
            'role': 'assistant',
            'content': 'Hola, en que te ayudo?',
            'created_at': '2026-09-20T10:00:05Z',
          },
        ],
      },
      seen: seen,
    );

    final messages = await repository.messages(
      '3f2504e0-4f89-11d3-9a0c-0305e82c3301',
      deviceId: 'a1b2c3d4e5f60718a1b2c3d4e5f60718',
    );

    expect(
      messages.map((ChatMessage m) => m.author),
      <Author>[Author.user, Author.assistant],
    );
    expect(
      seen.single.url.queryParameters['device_id'],
      'a1b2c3d4e5f60718a1b2c3d4e5f60718',
    );
  });

  test('sin red sale ApiUnavailable, no la excepcion cruda', () {
    // Es lo que separa "revisa tu internet" de volcarle un stack al caficultor.
    final repository = _repository(
      (_) => throw http.ClientException('Connection refused'),
    );

    expect(repository.conversations('a' * 32), throwsA(isA<ApiUnavailable>()));
  });

  test('relativeTime dice cuando fue el ultimo mensaje', () {
    final now = DateTime(2026, 9, 20, 12);
    String ago(Duration d) => relativeTime(now.subtract(d), now: now);

    expect(ago(const Duration(seconds: 30)), 'ahora');
    expect(ago(const Duration(minutes: 5)), 'hace 5 min');
    expect(ago(const Duration(hours: 3)), 'hace 3 h');
    expect(ago(const Duration(days: 1)), 'ayer');
    expect(ago(const Duration(days: 3)), 'hace 3 días');
    expect(ago(const Duration(days: 30)), '21/8/2026');
    // Un reloj adelantado no debe producir "hace -2 min".
    expect(relativeTime(now.add(const Duration(minutes: 2)), now: now), 'ahora');
  });

  test('textoParaVoz deja el Markdown en algo que se pueda leer', () {
    // Lo que el lector diria si no se limpiara: "numeral numeral Biofiltro
    // asterisco asterisco casero asterisco asterisco".
    const respuesta = '''
## Biofiltro **casero**

Necesitas *cascarilla* seca y un balde.

1. Lava la cascarilla.
2. Ponla en capas.

- Revisa el `pH` del agua.
- Mira la [guia de la FNC](https://federaciondecafeteros.org/guia).

---

> El agua debe salir clara.
''';

    final leido = textoParaVoz(respuesta);

    expect(leido, contains('Biofiltro casero'));
    expect(leido, contains('Necesitas cascarilla seca'));
    expect(leido, contains('Lava la cascarilla.'));
    expect(leido, contains('Revisa el pH del agua.'));
    expect(leido, contains('Mira la guia de la FNC.'));
    expect(leido, contains('El agua debe salir clara.'));
    // Ninguna marca de Markdown sobrevive.
    expect(leido, isNot(contains('#')));
    expect(leido, isNot(contains('*')));
    expect(leido, isNot(contains('`')));
    expect(leido, isNot(contains('https://')));
    expect(leido, isNot(contains('---')));
  });

  test('textoParaVoz no parte palabras con guion bajo', () {
    expect(textoParaVoz('Guarda el device_id del telefono.'),
        'Guarda el device_id del telefono.');
    expect(textoParaVoz('Es _muy_ importante.'), 'Es muy importante.');
  });

  test('textoParaVoz se salta los bloques de codigo', () {
    const conCodigo = 'Corre esto:\n\n```bash\nflutter run\n```\n\nY listo.';
    final leido = textoParaVoz(conCodigo);

    expect(leido, contains('Corre esto:'));
    expect(leido, contains('Y listo.'));
    expect(leido, isNot(contains('flutter run')));
  });
}
