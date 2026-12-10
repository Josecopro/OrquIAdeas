import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import '../data/supabase_repository.dart';
import '../env.dart';
import 'handlers/chat_handler.dart';
import 'json.dart';

Router buildRouter(ChatHandler chatHandler, SupabaseRepository db) {
  final router = Router();

  router.get('/health', (Request request) async {
    // Un deploy sin claves, o con Supabase pausado, arranca igual: esto dice si
    // de verdad sirve. Siempre es 200: sin base el chat responde, y un error
    // aqui haria que Render reinicie un servicio que esta sano.
    return jsonResponse(200, <String, dynamic>{
      'status': 'ok',
      'llm': env('DEEPSEEK_API_KEY').isNotEmpty,
      'db': await db.responde(),
    });
  });

  router.post('/chat', chatHandler.handle);

  // Los chats recientes del dispositivo, para la lista lateral de la app.
  router.get('/conversations', (Request request) {
    return _guard(() async => <String, dynamic>{
          'conversations': await db.conversations(_deviceId(request)),
        });
  });

  router.get('/conversations/<id>/messages', (Request request, String id) {
    return _guard(() async => <String, dynamic>{
          'messages': await db.messages(
            normalizeConversationId(id),
            _deviceId(request),
          ),
        });
  });

  return router;
}

String _deviceId(Request request) {
  return normalizeDeviceId(request.url.queryParameters['device_id'] ?? '');
}

/// Los endpoints de lectura fallan igual: id malo -> 400, lo demas -> 503,
/// porque casi siempre es Supabase caido.
Future<Response> _guard(Future<Map<String, dynamic>> Function() body) async {
  try {
    return jsonResponse(200, await body());
  } on FormatException catch (error) {
    return errorResponse(400, Mensajes.solicitudInvalida, detalle: error);
  } catch (error) {
    return errorResponse(503, Mensajes.chatsNoDisponibles, detalle: error);
  }
}
