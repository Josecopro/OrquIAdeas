import 'dart:math';
import 'dart:ui' show Offset, Size;

/// Estrellas de 1 a 3 segun la fraccion bien hecha. Nunca 0: al nino que
/// termino se le reconoce el intento.
int estrellas(double fraccion) => fraccion >= 0.8
    ? 3
    : fraccion >= 0.5
        ? 2
        : 1;

// --- Horno de biochar -------------------------------------------------------

enum EstadoHorno { cocinando, carbon, ceniza }

/// El dia en que se cocina. Cada uno se desbloquea al ganar el anterior.
// ponytail: numeros a ojo para un nino de 4 a 7 anos tocando mas o menos una
// vez por segundo. Si les queda muy dificil o muy facil, se ajustan aqui y en
// ningun otro lado.
enum DiaHorno {
  calmo('Día calmo', 0.3, 0.15, 20),
  ventoso('Día con viento', 0.5, 0.18, 22),
  // La cascarilla mojada tarda mas en volverse carbon: hay que aguantar mas.
  lluvia('Día de lluvia', 0.35, 0.15, 30);

  const DiaHorno(
      this.nombre, this.rafagasPorSegundo, this.rafaga, this.duracion);

  final String nombre;
  final double rafagasPorSegundo;
  final double rafaga;
  final double duracion;

  DiaHorno? get siguiente =>
      index + 1 < values.length ? values[index + 1] : null;
}

/// La cascarilla se cocina mientras el aire no llegue arriba. El aire sube
/// solo, con rafagas, y cada toque a la tapa lo baja.
class Horno {
  Horno({this.dia = DiaHorno.calmo, Random? azar}) : _azar = azar ?? Random();

  static const double subida = 0.12;
  static const double porToque = 0.2;

  /// Segundos entre que se anuncia una rafaga y que pega: lo que tiene el
  /// nino para verla venir y tapar.
  static const double aviso = 1;

  final DiaHorno dia;
  final Random _azar;
  double aire = 0.2;
  double progreso = 0;
  double? _llegaEn;

  /// Cuantas rafagas se han anunciado: la pantalla compara antes y despues de
  /// [avanzar] para sonar el viento cuando se ve venir, no cuando ya pego.
  int rafagas = 0;
  EstadoHorno estado = EstadoHorno.cocinando;

  /// De 0 (recien anunciada) a 1 (pegando). Nula si no viene ninguna.
  double? get avisoRafaga {
    final llega = _llegaEn;
    return llega == null ? null : 1 - llega / aviso;
  }

  void avanzar(double segundos) {
    if (estado != EstadoHorno.cocinando) {
      return;
    }
    aire += subida * segundos;
    final llega = _llegaEn;
    if (llega != null) {
      if (llega <= segundos) {
        aire += dia.rafaga;
        _llegaEn = null;
      } else {
        _llegaEn = llega - segundos;
      }
      // La probabilidad escala con el paso: la dificultad no depende de si el
      // telefono pinta a 30 o a 60 cuadros por segundo.
    } else if (_azar.nextDouble() < dia.rafagasPorSegundo * segundos) {
      _llegaEn = aviso;
      rafagas++;
    }
    progreso = min(1, progreso + segundos / dia.duracion);

    if (aire >= 1) {
      aire = 1;
      estado = EstadoHorno.ceniza;
    } else if (progreso >= 1) {
      estado = EstadoHorno.carbon;
    }
  }

  void tapar() {
    if (estado == EstadoHorno.cocinando) {
      aire = max(0, aire - porToque);
    }
  }
}

// --- Atrapa la mugre --------------------------------------------------------

/// Una mancha de mugre cayendo por el agua, en coordenadas de 0 a 1.
class Mancha {
  Mancha(this.x, this.y, this.velocidad);

  final double x;
  double y;
  final double velocidad;
}

/// Caen manchas desde arriba; las que se tocan se pegan al carbon y las que
/// llegan al fondo ensucian el agua.
class Mugre {
  Mugre({Random? azar}) : _azar = azar ?? Random();

  static const double duracion = 30;
  static const double cadaCuanto = 1.2;

  /// En dp, no en fraccion de pantalla: el dedo mide lo mismo en cualquier
  /// telefono. 32 es mas que la mancha dibujada, para que un dedo pequeno
  /// no falle por poco.
  static const double radioToque = 32;

  final Random _azar;
  final List<Mancha> manchas = <Mancha>[];
  double tiempo = 0;
  double _paraLaSiguiente = 0;
  int atrapadas = 0;
  int escapadas = 0;

  bool get terminado => tiempo >= duracion;

  /// Lo que se atrapo de lo que alcanzo a pasar. Lo que seguia cayendo cuando
  /// se acabo el tiempo no cuenta ni a favor ni en contra.
  double get fraccion {
    final total = atrapadas + escapadas;
    return total == 0 ? 1 : atrapadas / total;
  }

  void avanzar(double segundos) {
    if (terminado) {
      return;
    }
    tiempo += segundos;
    _paraLaSiguiente -= segundos;
    if (_paraLaSiguiente <= 0) {
      _paraLaSiguiente += cadaCuanto;
      manchas.add(
        Mancha(
          0.1 + _azar.nextDouble() * 0.8,
          0,
          0.12 + _azar.nextDouble() * 0.08,
        ),
      );
    }
    for (final mancha in manchas) {
      mancha.y += mancha.velocidad * segundos;
    }
    final antes = manchas.length;
    manchas.removeWhere((Mancha m) => m.y >= 1);
    escapadas += antes - manchas.length;
  }

  /// Atrapa la mancha mas cercana al [toque], si hay una al alcance del dedo.
  bool atrapar(Offset toque, Size tamano) {
    Mancha? cercana;
    var mejor = radioToque;
    for (final mancha in manchas) {
      final distancia =
          (Offset(mancha.x * tamano.width, mancha.y * tamano.height) - toque)
              .distance;
      if (distancia <= mejor) {
        mejor = distancia;
        cercana = mancha;
      }
    }
    if (cercana == null || terminado) {
      return false;
    }
    manchas.remove(cercana);
    atrapadas++;
    return true;
  }
}
