import 'dart:math';
import 'dart:ui' show Offset, Size;

/// Estrellas de 1 a 3 segun la fraccion bien hecha. Nunca 0: al nino que
/// termino se le reconoce el intento.
int estrellas(double fraccion) => fraccion >= 0.8
    ? 3
    : fraccion >= 0.5
        ? 2
        : 1;

// --- Arma tu filtro ---------------------------------------------------------

/// Las capas del filtro casero. El orden del enum es el orden correcto de
/// abajo hacia arriba: el agua entra por arriba y lo grueso se ataja primero.
enum Capa { tela, carbon, arena, piedras }

/// Que tan clara sale el agua, de 0 a 1: la fraccion de capas que quedaron en
/// su puesto.
double claridad(List<Capa> deAbajoArriba) {
  var bien = 0;
  for (var i = 0; i < deAbajoArriba.length; i++) {
    if (deAbajoArriba[i].index == i) {
      bien++;
    }
  }
  return bien / Capa.values.length;
}

// --- Horno de biochar -------------------------------------------------------

enum EstadoHorno { cocinando, carbon, ceniza }

/// La cascarilla se cocina mientras el aire no llegue arriba. El aire sube
/// solo, con rafagas, y cada toque a la tapa lo baja.
class Horno {
  Horno({Random? azar}) : _azar = azar ?? Random();

  // ponytail: numeros a ojo para un nino de 4 a 7 anos tocando mas o menos
  // una vez por segundo. Si les queda muy dificil o muy facil, se ajustan
  // aqui y en ningun otro lado.
  static const double subida = 0.12;
  static const double rafagasPorSegundo = 0.3;
  static const double rafaga = 0.15;
  static const double porToque = 0.2;
  static const double duracion = 20;

  final Random _azar;
  double aire = 0.2;
  double progreso = 0;

  /// Cuantas rafagas van: la pantalla compara antes y despues de [avanzar]
  /// para saber cuando sonar el viento.
  int rafagas = 0;
  EstadoHorno estado = EstadoHorno.cocinando;

  void avanzar(double segundos) {
    if (estado != EstadoHorno.cocinando) {
      return;
    }
    aire += subida * segundos;
    // La probabilidad escala con el paso: la dificultad no depende de si el
    // telefono pinta a 30 o a 60 cuadros por segundo.
    if (_azar.nextDouble() < rafagasPorSegundo * segundos) {
      aire += rafaga;
      rafagas++;
    }
    progreso = min(1, progreso + segundos / duracion);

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
