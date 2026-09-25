import 'package:shared_preferences/shared_preferences.dart';

import '../domain/filtro.dart';

/// La etapa por la que va "Arma tu filtro". El juego dura unos cinco minutos
/// y un nino se levanta a la mitad: la proxima vez sigue donde iba.
class ProgresoFiltro {
  ProgresoFiltro._();

  static const String _clave = 'filtro_etapa';

  /// Nula si nunca jugo, o si lo guardado ya no es una etapa (se renombro).
  static Future<Etapa?> leer() async {
    final prefs = await SharedPreferences.getInstance();
    return Etapa.values.asNameMap()[prefs.getString(_clave)];
  }

  static Future<void> guardar(Etapa etapa) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_clave, etapa.name);
  }

  static Future<void> borrar() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_clave);
  }
}
