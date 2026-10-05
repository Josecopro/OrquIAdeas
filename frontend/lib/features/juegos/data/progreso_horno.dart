import 'package:shared_preferences/shared_preferences.dart';

import '../domain/reglas.dart';

/// Hasta que dia llego el nino en el Horno y cuantos sacos de carbon lleva:
/// lo que hace que valga la pena volver a jugar.
class ProgresoHorno {
  ProgresoHorno._();

  static const String _dia = 'horno_dia';
  static const String _sacos = 'horno_sacos';

  /// El dia mas alto desbloqueado; calmo si nunca gano o si lo guardado ya
  /// no es un dia (se renombro).
  static Future<({DiaHorno desbloqueado, int sacos})> leer() async {
    final prefs = await SharedPreferences.getInstance();
    return (
      desbloqueado:
          DiaHorno.values.asNameMap()[prefs.getString(_dia)] ?? DiaHorno.calmo,
      sacos: prefs.getInt(_sacos) ?? 0,
    );
  }

  /// Suma un saco y abre el dia siguiente a [dia]. Devuelve el dia que se
  /// acaba de abrir, o nulo si ya estaba abierto.
  static Future<DiaHorno?> ganar(DiaHorno dia) async {
    final prefs = await SharedPreferences.getInstance();
    final antes = await leer();
    await prefs.setInt(_sacos, antes.sacos + 1);
    final siguiente = dia.siguiente;
    if (siguiente == null || siguiente.index <= antes.desbloqueado.index) {
      return null;
    }
    await prefs.setString(_dia, siguiente.name);
    return siguiente;
  }
}
