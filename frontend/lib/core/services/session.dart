import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// La cuenta es el dispositivo: un id aleatorio que se crea solo la primera
/// vez que se abre la app y se guarda en el telefono. No hay login.
class Session {
  Session._();

  static const String _deviceIdKey = 'device_id';

  static String? _cached;

  static Future<String> deviceId() async {
    if (_cached != null) {
      return _cached!;
    }

    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_deviceIdKey);
    if (existing != null && existing.isNotEmpty) {
      return _cached = existing;
    }

    final created = _generate();
    await prefs.setString(_deviceIdKey, created);
    return _cached = created;
  }

  /// 32 caracteres hex desde el generador seguro del sistema.
  static String _generate() {
    final random = Random.secure();
    return List<String>.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }
}
