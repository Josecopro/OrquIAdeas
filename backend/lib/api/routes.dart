import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import '../data/supabase_repository.dart';
import 'handlers/chat_handler.dart';

Router buildRouter(ChatHandler chatHandler, SupabaseRepository db) {
  final router = Router();

  router.get('/health', (Request request) {
    return _json(200, <String, dynamic>{'status': 'ok'});
  });

  router.post('/chat', chatHandler.handle);

  router.get('/history', (Request request) async {
    try {
      final deviceId = normalizeDeviceId(
        request.url.queryParameters['device_id'] ?? '',
      );
      return _json(200, <String, dynamic>{
        'messages': await db.history(deviceId),
      });
    } on FormatException catch (error) {
      return _json(400, <String, dynamic>{'error': error.message});
    } catch (error) {
      return _json(500, <String, dynamic>{'error': error.toString()});
    }
  });

  return router;
}

Response _json(int status, Map<String, dynamic> body) {
  return Response(
    status,
    body: jsonEncode(body),
    headers: const <String, String>{'Content-Type': 'application/json'},
  );
}
