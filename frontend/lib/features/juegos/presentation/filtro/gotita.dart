import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

enum Animo { triste, normal, feliz, sorprendida }

enum Reaccion {
  aparecer,
  salto,
  sacudida,
  limpiarse,
  ensuciarse,
  revelarMicrobios,
  celebrar,
}

/// Una reaccion con su numero de vez: dos saltos seguidos tienen que verse
/// los dos, y comparar solo el tipo no notaria el segundo.
typedef Gesto = ({Reaccion tipo, int vez});

/// La gota que guia "Arma tu filtro".
///
/// Todo lo que hace sale de sus parametros: quien la usa dice como esta
/// ([barro], [microbios], [animo], [hablando], [mirar]) y que haga un [gesto],
/// y ella se encarga de moverse. Respira, parpadea, mueve la boca mientras la
/// voz lee y reacciona; con "quitar animaciones" en el telefono se queda
/// quieta y solo cambia de cara y de color.
class Gotita extends StatefulWidget {
  const Gotita({
    super.key,
    this.tamano = 88,
    this.barro = 0,
    this.microbios = 0,
    this.animo = Animo.normal,
    this.hablando = false,
    this.mirar = Offset.zero,
    this.gesto,
  });

  final double tamano;

  /// 0 limpia, 1 llena de barro.
  final double barro;

  /// Cuantos microbios se le ven, de 0 a 4.
  final int microbios;
  final Animo animo;
  final bool hablando;

  /// Hacia donde mira y senala, de -1 a 1 en cada eje. Cero es de frente.
  final Offset mirar;
  final Gesto? gesto;

  @override
  State<Gotita> createState() => _GotitaState();
}

// --- La cara de cada animo ----------------------------------------------------

typedef _Cara = ({
  double sonrisa,
  double apertura,
  double ancho,
  double ceja,
  double cejaAlto,
  double parpado,
  double mejillas,
  double ojosGrandes,
  double periodo,
  double amplitud,
});

const Map<Animo, _Cara> _caras = <Animo, _Cara>{
  Animo.triste: (
    sonrisa: -0.8,
    apertura: 0,
    ancho: 0.22,
    ceja: 1,
    cejaAlto: 0,
    parpado: 0.18,
    mejillas: 0,
    ojosGrandes: 0,
    periodo: 3.2,
    amplitud: 1.5,
  ),
  Animo.normal: (
    sonrisa: 0.5,
    apertura: 0,
    ancho: 0.24,
    ceja: 0,
    cejaAlto: 0,
    parpado: 0,
    mejillas: 0.3,
    ojosGrandes: 0,
    periodo: 2.4,
    amplitud: 3,
  ),
  Animo.feliz: (
    sonrisa: 1,
    apertura: 0.55,
    ancho: 0.3,
    ceja: 0,
    cejaAlto: 0,
    parpado: 0,
    mejillas: 0.85,
    ojosGrandes: 0,
    periodo: 1.8,
    amplitud: 3,
  ),
  Animo.sorprendida: (
    sonrisa: 0,
    apertura: 0.75,
    ancho: 0.12,
    ceja: 0,
    cejaAlto: 0.15,
    parpado: 0,
    mejillas: 0.15,
    ojosGrandes: 1,
    periodo: 2.4,
    amplitud: 2,
  ),
};

double _l(double a, double b, double t) => a + (b - a) * t;

_Cara _mezclar(_Cara a, _Cara b, double t) => (
      sonrisa: _l(a.sonrisa, b.sonrisa, t),
      apertura: _l(a.apertura, b.apertura, t),
      ancho: _l(a.ancho, b.ancho, t),
      ceja: _l(a.ceja, b.ceja, t),
      cejaAlto: _l(a.cejaAlto, b.cejaAlto, t),
      parpado: _l(a.parpado, b.parpado, t),
      mejillas: _l(a.mejillas, b.mejillas, t),
      ojosGrandes: _l(a.ojosGrandes, b.ojosGrandes, t),
      periodo: _l(a.periodo, b.periodo, t),
      amplitud: _l(a.amplitud, b.amplitud, t),
    );

double _entre(double t, double desde, double hasta) =>
    ((t - desde) / (hasta - desde)).clamp(0.0, 1.0);

// --- Colores ------------------------------------------------------------------

const Color _agua = Color(0xFF7FC8F0);
const Color _aguaSombra = Color(0xFF3B8FC4);
const Color _barro = Color(0xFF8B5A2B);
const Color _barroSombra = Color(0xFF5E3B1A);
const Color _linea = Color(0xFF263545);
const Color _interiorBoca = Color(0xFF7A2E3A);
const Color _lengua = Color(0xFFE77B8B);
const Color _microbio = Color(0xFF7BC043);
const Color _microbioBorde = Color(0xFF3F7A1F);

/// Donde viven los microbios, en radios desde el centro de la panza: en el
/// borde, lejos de la cara.
const List<Offset> _sitiosMicrobios = <Offset>[
  Offset(-0.74, 0.55),
  Offset(0.72, 0.6),
  Offset(-0.42, -1.0),
  Offset(0.36, -1.38),
];

// --- Particulas ---------------------------------------------------------------

enum _Tipo { barro, chispa, lagrima, gota, proyectil, salpicon, puff }

class _Particula {
  _Particula({
    required this.tipo,
    required this.pos,
    this.vel = Offset.zero,
    this.gravedad = 0,
    required this.vida,
    this.retraso = 0,
    required this.radio,
    required this.color,
    this.destino,
  }) : desde = pos;

  final _Tipo tipo;
  Offset pos;
  Offset vel;
  final double gravedad;
  final double vida;
  final double retraso;
  final double radio;
  final Color color;
  final Offset desde;
  final Offset? destino;
  double edad = 0;

  double get t => ((edad - retraso) / vida).clamp(0.0, 1.0);
  bool get activa => edad >= retraso;
  bool get muerta => edad - retraso >= vida;
}

// --- La pose de un cuadro -----------------------------------------------------

class _Pose {
  double dx = 0;
  double dy = 0;
  double sx = 1;
  double sy = 1;
  double giro = 0;
  double escala = 1;
  double cierre = 0;
  double ojosFelices = 0;
  Offset pupila = Offset.zero;
  late _Cara cara;
  double apertura = 0;
  double brazoDer = pi / 2 - 0.75;
  double brazoIzq = pi / 2 + 0.75;
  double barro = 0;
  double brillo = -1;
  double sudor = -1;
  double lupa = -1;
  final List<double> microbios = List<double>.filled(4, 0);
}

class _GotitaState extends State<Gotita> with SingleTickerProviderStateMixin {
  // Se crea en initState y no perezoso: si la pantalla se cierra sin
  // haberlo usado, crearlo en dispose es ilegal.
  late final Ticker _ticker;
  final ValueNotifier<int> _cuadro = ValueNotifier<int>(0);
  final Random _azar = Random();
  final List<_Particula> _particulas = <_Particula>[];

  Duration _ultimo = Duration.zero;
  double _t = 0;
  double _faseRespira = 0;
  bool _quieta = false;

  // Desde donde y hacia donde va cada transicion. La meta se guarda aparte y
  // no se lee de widget: en didUpdateWidget widget ya es el nuevo, y la pose
  // de ese momento saldria con la meta nueva sin transicion.
  late _Cara _caraDesde = _caras[widget.animo]!;
  late _Cara _caraHasta = _caraDesde;
  double _caraInicio = -1;

  late double _barroDesde = widget.barro;
  late double _barroHasta = widget.barro;
  double _barroInicio = 0;
  double _barroDuracion = 0.5;

  Offset _mirar = Offset.zero;
  double _habla = 0;

  Reaccion? _reaccion;
  double _reaccionInicio = 0;

  double _proximoParpadeo = 1.5;
  double _parpadeo = -10;
  bool _parpadeoDoble = false;
  double _proximaLagrima = 1.2;
  double _proximoGoteo = 0.8;

  final List<double?> _microbioDesde = List<double?>.filled(4, null);
  final List<double?> _microbioHasta = List<double?>.filled(4, null);

  double get _r => widget.tamano * 0.2;
  Offset get _suelo =>
      Offset(widget.tamano / 2, widget.tamano * _altoRelativo * 0.92);

  /// Todo lo que se mide en dp se escala: la Gotita grande de la portada
  /// salta mas alto que la chiquita de la burbuja.
  double get _k => widget.tamano / 88;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    for (var i = 0; i < widget.microbios.clamp(0, 4); i++) {
      _microbioDesde[i] = -1;
    }
    final gesto = widget.gesto;
    if (gesto != null) {
      _empezarReaccion(gesto.tipo);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _quieta = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_quieta) {
      _ticker.stop();
      _particulas.clear();
    } else if (!_ticker.isActive) {
      _ultimo = Duration.zero;
      _ticker.start();
    }
  }

  @override
  void didUpdateWidget(Gotita viejo) {
    super.didUpdateWidget(viejo);
    final gesto = widget.gesto;
    final gestoNuevo =
        gesto != null && (viejo.gesto == null || viejo.gesto!.vez != gesto.vez);
    if (gestoNuevo) {
      _empezarReaccion(gesto.tipo);
    }

    if (widget.animo != viejo.animo) {
      _caraDesde = _caraAhora();
      _caraHasta = _caras[widget.animo]!;
      _caraInicio = _t;
      if (widget.animo == Animo.triste) {
        _proximaLagrima = _t + 1.2;
      }
    }

    if (widget.barro != viejo.barro) {
      // Al limpiarse, el color cambia despues de la sacudida, no antes: si
      // no, el barro que sale volando saldria de una gota ya limpia.
      final tipo = gestoNuevo ? gesto.tipo : null;
      _barroDesde = _barroAhora();
      _barroHasta = widget.barro;
      _barroInicio = _t +
          switch (tipo) {
            Reaccion.limpiarse => 0.55,
            Reaccion.ensuciarse => 0.2,
            _ => 0,
          };
      _barroDuracion = switch (tipo) {
        Reaccion.limpiarse => 0.7,
        Reaccion.ensuciarse => 0.4,
        _ => 0.5,
      };
    }

    final antes = viejo.microbios.clamp(0, 4);
    final ahora = widget.microbios.clamp(0, 4);
    if (ahora > antes) {
      final revelar = gestoNuevo && gesto.tipo == Reaccion.revelarMicrobios;
      for (var k = antes; k < ahora; k++) {
        _microbioDesde[k] = _t + (revelar ? 0.15 : 0) + 0.08 * (k - antes);
        _microbioHasta[k] = null;
      }
    } else if (ahora < antes) {
      for (var k = ahora; k < antes; k++) {
        _microbioHasta[k] = _t;
        _puff(_aMundo(_sitiosMicrobios[k], _pose()));
      }
    }
    _cuadro.value++;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _cuadro.dispose();
    super.dispose();
  }

  _Cara _caraAhora() {
    final e =
        Curves.easeOut.transform(_entre(_t, _caraInicio, _caraInicio + 0.25));
    return _mezclar(_caraDesde, _caraHasta, _quieta ? 1 : e);
  }

  double _barroAhora() {
    if (_quieta) {
      return _barroHasta;
    }
    final e = Curves.easeInOut.transform(
      _entre(_t, _barroInicio, _barroInicio + _barroDuracion),
    );
    return _l(_barroDesde, _barroHasta, e);
  }

  void _tick(Duration transcurrido) {
    final dt = min((transcurrido - _ultimo).inMicroseconds / 1e6, 0.05);
    _ultimo = transcurrido;
    _t += dt;

    final cara = _caraAhora();
    _faseRespira += dt * 2 * pi / cara.periodo;
    _mirar += (widget.mirar - _mirar) * min(1.0, dt * 6);
    final hablaMeta = widget.hablando ? 1.0 : 0.0;
    _habla += (hablaMeta - _habla) * min(1.0, dt * 10);

    if (_t >= _proximoParpadeo) {
      _parpadeo = _t;
      if (!_parpadeoDoble && _azar.nextDouble() < 0.2) {
        _parpadeoDoble = true;
        _proximoParpadeo = _t + 0.3;
      } else {
        _parpadeoDoble = false;
        _proximoParpadeo = _t + 2.5 + _azar.nextDouble() * 2.5;
      }
    }

    if (widget.animo == Animo.triste && _t >= _proximaLagrima) {
      _proximaLagrima = _t + 4 + _azar.nextDouble() * 2;
      _particulas.add(
        _Particula(
          tipo: _Tipo.lagrima,
          pos: _aMundo(const Offset(-0.36, 0.2), _pose()),
          vel: Offset(0, 10 * _k),
          gravedad: 50 * _k,
          vida: 0.7,
          radio: 2.4 * _k,
          color: const Color(0xFFB9E4FA),
        ),
      );
    }

    if (_barroAhora() > 0.5 && _t >= _proximoGoteo) {
      _proximoGoteo = _t + 3;
      _particulas.add(
        _Particula(
          tipo: _Tipo.gota,
          pos: _aMundo(const Offset(0, 0.95), _pose()),
          vel: Offset(0, 5 * _k),
          gravedad: 220 * _k,
          vida: 0.6,
          radio: 2.2 * _k,
          color: _barro,
        ),
      );
    }

    final nuevas = <_Particula>[];
    for (final p in _particulas) {
      p.edad += dt;
      if (!p.activa) {
        continue;
      }
      if (p.tipo == _Tipo.proyectil) {
        final q = Curves.easeIn.transform(p.t);
        p.pos = Offset.lerp(p.desde, p.destino, q)!;
        if (p.muerta) {
          nuevas.addAll(_salpicar(p.destino!));
        }
        continue;
      }
      p.vel = p.vel.translate(0, p.gravedad * dt);
      p.pos += p.vel * dt;
    }
    _particulas
      ..removeWhere((_Particula p) => p.muerta)
      ..addAll(nuevas);

    _cuadro.value++;
  }

  void _empezarReaccion(Reaccion tipo) {
    _reaccion = tipo;
    _reaccionInicio = _t;
    if (_quieta) {
      return;
    }
    switch (tipo) {
      case Reaccion.salto:
        _chispas(4, retraso: 0.25);
      case Reaccion.celebrar:
        _chispas(6, retraso: 0.35);
      case Reaccion.limpiarse:
        // El barro sale volando solo si habia barro que sacudirse.
        if (_barroAhora() > 0.1) {
          _lanzarBarro();
        }
        _chispas(5, retraso: 1.25);
      case Reaccion.ensuciarse:
        _tirarBarro();
      case Reaccion.aparecer:
      case Reaccion.sacudida:
      case Reaccion.revelarMicrobios:
        break;
    }
  }

  // --- Particulas de cada reaccion ------------------------------------------

  void _chispas(int cuantas, {required double retraso}) {
    final centro = _suelo.translate(0, -1.4 * _r);
    for (var i = 0; i < cuantas; i++) {
      final angulo =
          -pi / 2 + (i - (cuantas - 1) / 2) * 0.75 + _azar.nextDouble() * 0.3;
      final distancia = (1.9 + _azar.nextDouble() * 0.5) * _r;
      _particulas.add(
        _Particula(
          tipo: _Tipo.chispa,
          pos: centro + Offset(cos(angulo), sin(angulo)) * distancia,
          vida: 0.45,
          retraso: retraso + i * 0.04,
          radio: (4 + _azar.nextDouble() * 2) * _k,
          color: i.isEven ? const Color(0xFFFFD54F) : Colors.white,
        ),
      );
    }
  }

  /// La sacudida de perrito mojado: el barro sale para los lados y para
  /// arriba, y cae.
  void _lanzarBarro() {
    for (var i = 0; i < 14; i++) {
      final angulo = -pi + _azar.nextDouble() * pi;
      final velocidad = (80 + _azar.nextDouble() * 80) * _k;
      final lugar = Offset(cos(angulo) * 0.9, sin(angulo) * 0.9 - 0.2);
      _particulas.add(
        _Particula(
          tipo: _Tipo.barro,
          pos: _aMundo(lugar, _pose()),
          vel: Offset(cos(angulo), sin(angulo) - 0.3) * velocidad,
          gravedad: 400 * _k,
          vida: 0.7,
          retraso: 0.15 + i * 0.035,
          radio: (1.5 + _azar.nextDouble() * 1.5) * _k,
          color: i % 3 == 0 ? _barroSombra : _barro,
        ),
      );
    }
  }

  /// Tres pegotes de barro que llegan volando y se aplastan contra ella.
  void _tirarBarro() {
    for (var i = 0; i < 3; i++) {
      final angulo = -pi * (0.15 + 0.35 * i) + _azar.nextDouble() * 0.2;
      final destino = _aMundo(
        Offset(cos(angulo) * 0.55, sin(angulo) * 0.55 - 0.3),
        _pose(),
      );
      _particulas.add(
        _Particula(
          tipo: _Tipo.proyectil,
          pos: destino + Offset(cos(angulo), sin(angulo)) * 60 * _k,
          destino: destino,
          vida: 0.22,
          retraso: i * 0.1,
          radio: 4.5 * _k,
          color: _barro,
        ),
      );
    }
  }

  List<_Particula> _salpicar(Offset donde) =>
      List<_Particula>.generate(6, (int i) {
        final angulo = i * pi / 3 + _azar.nextDouble() * 0.5;
        return _Particula(
          tipo: _Tipo.salpicon,
          pos: donde,
          vel: Offset(cos(angulo), sin(angulo)) * 40 * _k,
          gravedad: 120 * _k,
          vida: 0.3,
          radio: 1.4 * _k,
          color: _barroSombra,
        );
      });

  void _puff(Offset donde) {
    if (_quieta) {
      return;
    }
    for (var i = 0; i < 6; i++) {
      final angulo = i * pi / 3;
      _particulas.add(
        _Particula(
          tipo: _Tipo.puff,
          pos: donde,
          vel: Offset(cos(angulo), sin(angulo)) * 48 * _k,
          vida: 0.25,
          retraso: 0.08,
          radio: 1.8 * _k,
          color: const Color(0xFFB7E08A),
        ),
      );
    }
  }

  // --- La pose ----------------------------------------------------------------

  /// Un punto de la gota (en radios desde el centro de la panza) llevado a
  /// la pantalla con la pose del cuadro.
  Offset _aMundo(Offset local, _Pose p) {
    final x = local.dx * _r;
    final y = local.dy * _r;
    final rx = x * cos(p.giro) - y * sin(p.giro);
    final ry = x * sin(p.giro) + y * cos(p.giro);
    return _suelo +
        Offset(p.dx, p.dy) +
        Offset(rx * p.sx * p.escala, (ry - _r) * p.sy * p.escala);
  }

  /// Un salto completo en [u] segundos desde que empezo: se agacha, sube
  /// estirandose, cae, se aplasta y rebota hasta quedar quieta.
  ({double dy, double sx, double sy, double brazos, double felices}) _salto(
    double u,
    double alto,
  ) {
    const quieta = (dy: 0.0, sx: 1.0, sy: 1.0, brazos: 0.0, felices: 0.0);
    if (u < 0) {
      return quieta;
    }
    final felices = u > 0.05 && u < 0.7 ? 1.0 : 0.0;
    if (u < 0.09) {
      final e = Curves.easeOut.transform(u / 0.09);
      return (
        dy: 0,
        sx: 1 + 0.12 * e,
        sy: 1 - 0.15 * e,
        brazos: e,
        felices: felices
      );
    }
    if (u < 0.31) {
      final q = (u - 0.09) / 0.22;
      final estira = min(1.0, q * 3);
      return (
        dy: -alto * Curves.easeOutCubic.transform(q),
        sx: _l(1.12, 0.93, estira),
        sy: _l(0.85, 1.1, estira),
        brazos: 1,
        felices: felices,
      );
    }
    if (u < 0.49) {
      final q = (u - 0.31) / 0.18;
      return (
        dy: -alto * (1 - Curves.easeInCubic.transform(q)),
        sx: _l(0.93, 1, q),
        sy: _l(1.1, 1, q),
        brazos: 1,
        felices: felices,
      );
    }
    if (u < 0.57) {
      final q = (u - 0.49) / 0.08;
      return (
        dy: 0,
        sx: _l(1, 1.08, q),
        sy: _l(1, 0.9, q),
        brazos: 1 - q,
        felices: felices
      );
    }
    if (u < 0.8) {
      final e = Curves.elasticOut.transform((u - 0.57) / 0.23);
      return (
        dy: 0,
        sx: _l(1.08, 1, e),
        sy: _l(0.9, 1, e),
        brazos: 0,
        felices: felices
      );
    }
    return quieta;
  }

  _Pose _pose() {
    final p = _Pose()
      ..cara = _caraAhora()
      ..barro = _barroAhora()
      ..pupila = _quieta ? widget.mirar : _mirar;

    for (var k = 0; k < 4; k++) {
      p.microbios[k] = _escalaMicrobio(k);
    }

    if (_quieta) {
      p.apertura = p.cara.apertura;
      p.cierre = p.cara.parpado;
      _senalar(p);
      return p;
    }

    // Respira.
    final respira = sin(_faseRespira);
    p
      ..dy = -p.cara.amplitud * _k * (respira * 0.5 + 0.5)
      ..sy = 1 + 0.03 * respira
      ..sx = 1 - 0.03 * respira;

    // Parpadea.
    final u = _t - _parpadeo;
    final parpadeo = u < 0.08
        ? u / 0.08
        : u < 0.2
            ? 1 - (u - 0.08) / 0.12
            : 0.0;
    p.cierre = max(p.cara.parpado, parpadeo);

    // Habla: la boca se abre y se cierra con un poco de azar, para que no
    // parezca un metronomo.
    final boca = 0.25 + 0.35 * sin(_t * 2 * pi * 4 + 0.8 * sin(_t * 7.3)).abs();
    p.apertura = max(p.cara.apertura, _habla * boca);

    _senalar(p);

    final r = _reaccion;
    if (r != null) {
      _aplicarReaccion(r, _t - _reaccionInicio, p);
    }
    return p;
  }

  /// Si mira hacia algun lado, el brazo de ese lado senala para alla.
  void _senalar(_Pose p) {
    final mirar = _quieta ? widget.mirar : _mirar;
    final fuerza = min(1.0, mirar.distance);
    if (fuerza < 0.05) {
      return;
    }
    final angulo = atan2(mirar.dy, mirar.dx.abs() < 0.05 ? 0.05 : mirar.dx);
    if (mirar.dx >= 0) {
      p.brazoDer = _l(p.brazoDer, angulo, fuerza);
    } else {
      p.brazoIzq = _l(p.brazoIzq, angulo, fuerza);
    }
  }

  void _brazosArriba(_Pose p, double cuanto) {
    p
      ..brazoDer = _l(p.brazoDer, -pi / 2 + 0.55, cuanto)
      ..brazoIzq = _l(p.brazoIzq, -pi / 2 - 0.55, cuanto);
  }

  void _aplicarSalto(_Pose p, double u, double alto) {
    final s = _salto(u, alto);
    p
      ..dy += s.dy
      ..sx *= s.sx
      ..sy *= s.sy
      ..ojosFelices = max(p.ojosFelices, s.felices);
    _brazosArriba(p, s.brazos);
  }

  void _aplicarReaccion(Reaccion tipo, double u, _Pose p) {
    switch (tipo) {
      case Reaccion.aparecer:
        p.escala = u < 0.7 ? Curves.elasticOut.transform(u / 0.7) : 1;
        // Saluda con la mano derecha, entrando y saliendo suave.
        final peso = min(_entre(u, 0.3, 0.5), 1 - _entre(u, 1.7, 1.9));
        final ola = -pi / 2 + 0.35 + 0.44 * sin(2 * pi * 3 * (u - 0.3));
        p.brazoDer = _l(p.brazoDer, ola, peso);
      case Reaccion.salto:
        _aplicarSalto(p, u, 20 * _k);
      case Reaccion.sacudida:
        if (u < 0.42) {
          final q = u / 0.42;
          final vaiven = sin(6 * pi * q) * (1 - q);
          p
            ..dx += 7 * _k * vaiven
            ..giro += 0.105 * vaiven;
        }
        if (u < 0.6) {
          p.sudor = u / 0.6;
        }
      case Reaccion.limpiarse:
        if (u < 0.12) {
          final e = Curves.easeOut.transform(u / 0.12);
          p
            ..sx *= 1 + 0.1 * e
            ..sy *= 1 - 0.12 * e;
        } else if (u < 0.72) {
          final q = (u - 0.12) / 0.6;
          final fuerza = sin(pi * q);
          final w = 2 * pi * 5 * (u - 0.12);
          final vuelta = 1 - _entre(u, 0.12, 0.2);
          p
            ..sx *= 1 + 0.1 * vuelta
            ..sy *= 1 - 0.12 * vuelta
            ..giro += 0.175 * sin(w) * fuerza
            ..dx += 4 * _k * cos(w) * fuerza;
        }
        if (u >= 0.9 && u < 1.35) {
          p.brillo = (u - 0.9) / 0.45;
        }
        _aplicarSalto(p, u - 1.0, 20 * _k);
      case Reaccion.ensuciarse:
        // Un respingo por cada pegote que le llega.
        for (final llega in <double>[0.22, 0.32, 0.42]) {
          final q = _entre(u, llega, llega + 0.12);
          if (q > 0 && q < 1) {
            final golpe = sin(pi * q) * 0.07;
            p
              ..sx *= 1 + golpe
              ..sy *= 1 - golpe;
          }
        }
      case Reaccion.revelarMicrobios:
        if (u < 0.75) {
          p.lupa = u / 0.6;
        }
        if (u >= 0.6 && u < 1.1) {
          p.dx += 2 * _k * sin(2 * pi * 12 * u);
        }
      case Reaccion.celebrar:
        if (u < 0.7) {
          final q = u / 0.7;
          p
            ..dy += -34 * _k * sin(pi * q)
            ..giro += 2 * pi * Curves.easeInOutCubic.transform(q)
            ..ojosFelices = 1;
          _brazosArriba(p, 1);
        } else {
          // Aterriza con el mismo rebote del salto.
          _aplicarSalto(p, u - 0.7 + 0.49, 20 * _k);
          p.ojosFelices = u < 1.6 ? 1 : 0;
        }
    }
  }

  double _escalaMicrobio(int k) {
    final desde = _microbioDesde[k];
    final hasta = _microbioHasta[k];
    if (desde == null) {
      return 0;
    }
    if (hasta != null) {
      if (_quieta) {
        return 0;
      }
      final q = (_t - hasta) / 0.2;
      if (q >= 1) {
        return 0;
      }
      return q < 0.4 ? 1 + q : 1.4 * (1 - (q - 0.4) / 0.6);
    }
    if (_quieta) {
      return 1;
    }
    return Curves.easeOutBack.transform(_entre(_t, desde, desde + 0.25));
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(widget.tamano, widget.tamano * _altoRelativo),
          painter: _Pintor(this),
        ),
      ),
    );
  }
}

/// Alto del lienzo sobre el ancho: arriba queda aire para saltar y para los
/// brazos arriba.
const double _altoRelativo = 1.2;

class _Pintor extends CustomPainter {
  _Pintor(this.g) : super(repaint: g._cuadro);

  final _GotitaState g;

  @override
  void paint(Canvas canvas, Size size) {
    final p = g._pose();
    final r = g._r;
    final suelo = g._suelo;

    canvas
      ..save()
      ..translate(suelo.dx + p.dx, suelo.dy + p.dy)
      ..scale(p.sx * p.escala, p.sy * p.escala)
      ..translate(0, -r)
      ..rotate(p.giro);

    final cuerpo = _cuerpo(r);
    final color = Color.lerp(_agua, _barro, p.barro)!;
    final sombra = Color.lerp(_aguaSombra, _barroSombra, p.barro)!;
    final borde = Color.lerp(sombra, Colors.black, 0.25)!;

    _brazo(canvas, r, Offset(0.9 * r, 0.1 * r), p.brazoDer, borde, color);
    _brazo(canvas, r, Offset(-0.9 * r, 0.1 * r), p.brazoIzq, borde, color);

    canvas.drawPath(
      cuerpo,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color.lerp(color, Colors.white, 0.25)!,
            color,
            sombra
          ],
          stops: const <double>[0, 0.55, 1],
        ).createShader(Rect.fromLTRB(-r, -2 * r, r, r)),
    );

    canvas
      ..save()
      ..clipPath(cuerpo);
    _manchas(canvas, r, p.barro);
    // El brillo que la recorre en diagonal cuando queda limpia.
    if (p.brillo >= 0) {
      final x = _l(-2.2 * r, 2.2 * r, Curves.easeInOut.transform(p.brillo));
      canvas
        ..save()
        ..translate(x, -0.5 * r)
        ..rotate(0.5);
      final banda = Rect.fromLTWH(-0.35 * r, -3 * r, 0.7 * r, 6 * r);
      canvas
        ..drawRect(
          banda,
          Paint()
            ..shader = const LinearGradient(
              colors: <Color>[
                Color(0x00FFFFFF),
                Color(0xCCFFFFFF),
                Color(0x00FFFFFF)
              ],
            ).createShader(banda),
        )
        ..restore();
    }
    canvas.restore();

    canvas.drawPath(
      cuerpo,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.5, 0.07 * r)
        ..color = borde,
    );

    // Reflejo de gota de agua: se apaga con el barro.
    final reflejo = Paint()
      ..color = Colors.white.withValues(alpha: 0.55 * (1 - p.barro * 0.6));
    canvas
      ..save()
      ..translate(-0.52 * r, -0.72 * r)
      ..rotate(-0.6)
      ..drawOval(
          Rect.fromCenter(
              center: Offset.zero, width: 0.22 * r, height: 0.5 * r),
          reflejo)
      ..restore()
      ..drawCircle(Offset(-0.32 * r, -1.2 * r), 0.07 * r, reflejo);

    _cara(canvas, r, p, color);
    _microbios(canvas, r, p);

    if (p.sudor >= 0) {
      final y = _l(-0.95 * r, -0.4 * r, Curves.easeIn.transform(p.sudor));
      _gotaForma(
        canvas,
        Offset(1.02 * r, y),
        0.13 * r,
        const Color(0xFFCDEFFF)
            .withValues(alpha: 1 - max(0, p.sudor - 0.7) / 0.3),
      );
    }
    canvas.restore();

    if (p.lupa >= 0 && p.lupa <= 1.25) {
      _lupa(canvas, r, suelo, p);
    }

    for (final particula in g._particulas) {
      if (particula.activa) {
        _particula(canvas, particula);
      }
    }
  }

  /// La gota: una punta arriba y una panza redonda abajo, con el centro de la
  /// panza en el origen.
  Path _cuerpo(double r) {
    const inicio = -0.2;
    return Path()
      ..moveTo(0, -2.05 * r)
      ..cubicTo(0.3 * r, -1.55 * r, 0.98 * r, -1.0 * r, 0.98 * r, -0.2 * r)
      ..arcTo(
        Rect.fromCircle(center: Offset.zero, radius: r),
        inicio,
        pi - 2 * inicio,
        false,
      )
      ..cubicTo(-0.98 * r, -1.0 * r, -0.3 * r, -1.55 * r, 0, -2.05 * r)
      ..close();
  }

  void _brazo(Canvas canvas, double r, Offset hombro, double angulo,
      Color borde, Color mano) {
    final direccion = Offset(cos(angulo), sin(angulo));
    final punta = hombro + direccion * 0.78 * r;
    final codo =
        (hombro + punta) / 2 + Offset(-direccion.dy, direccion.dx) * 0.12 * r;
    canvas
      ..drawPath(
        Path()
          ..moveTo(hombro.dx, hombro.dy)
          ..quadraticBezierTo(codo.dx, codo.dy, punta.dx, punta.dy),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.12 * r
          ..strokeCap = StrokeCap.round
          ..color = borde,
      )
      ..drawCircle(punta, 0.13 * r, Paint()..color = mano)
      ..drawCircle(
        punta,
        0.13 * r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.05 * r
          ..color = borde,
      );
  }

  /// Pintitas de barro, siempre en el mismo sitio: si cambiaran cada cuadro
  /// parecerian hormigas.
  void _manchas(Canvas canvas, double r, double barro) {
    if (barro < 0.15) {
      return;
    }
    final azar = Random(11);
    final pintura = Paint()
      ..color = _barroSombra.withValues(alpha: min(1.0, barro * 1.2));
    final cuantas = (barro * 8).round();
    for (var i = 0; i < cuantas; i++) {
      final angulo = azar.nextDouble() * 2 * pi;
      final distancia = 0.35 + azar.nextDouble() * 0.55;
      final sitio = Offset(
          cos(angulo) * distancia * r, sin(angulo) * distancia * r - 0.2 * r);
      // Lejos de la cara, para que la mugre no le tape los ojos.
      if (sitio.dy > -0.55 * r &&
          sitio.dy < 0.6 * r &&
          sitio.dx.abs() < 0.62 * r) {
        continue;
      }
      canvas.drawCircle(sitio, (0.07 + azar.nextDouble() * 0.07) * r, pintura);
    }
  }

  void _cara(Canvas canvas, double r, _Pose p, Color cuerpo) {
    final cara = p.cara;
    final linea = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 0.08 * r
      ..color = _linea;

    // Cachetes.
    if (cara.mejillas > 0.02) {
      final rosado = Paint()
        ..color =
            const Color(0xFFFF8FA3).withValues(alpha: 0.55 * cara.mejillas);
      for (final lado in <double>[-1, 1]) {
        canvas.drawOval(
          Rect.fromCenter(
              center: Offset(lado * 0.62 * r, 0.22 * r),
              width: 0.34 * r,
              height: 0.2 * r),
          rosado,
        );
      }
    }

    final grande = 1 + 0.18 * cara.ojosGrandes;
    final rx = 0.22 * r * grande;
    final ry = 0.28 * r * grande;
    for (final lado in <double>[-1, 1]) {
      final centro = Offset(lado * 0.36 * r, -0.12 * r);
      if (p.ojosFelices > 0.5) {
        // Ojos de ^ ^.
        canvas.drawPath(
          Path()
            ..moveTo(centro.dx - rx, centro.dy + 0.06 * r)
            ..quadraticBezierTo(centro.dx, centro.dy - 0.34 * r, centro.dx + rx,
                centro.dy + 0.06 * r),
          linea,
        );
      } else {
        _ojo(canvas, r, centro, rx, ry, p, cuerpo);
      }

      // Cejas: solo cuando dicen algo (triste, sorprendida).
      if (cara.ceja.abs() > 0.05 || cara.cejaAlto > 0.02) {
        final alto = centro.dy - ry - 0.13 * r - cara.cejaAlto * r;
        final adentro =
            Offset(centro.dx - lado * 0.14 * r, alto - 0.12 * r * cara.ceja);
        final afuera =
            Offset(centro.dx + lado * 0.2 * r, alto + 0.06 * r * cara.ceja);
        canvas.drawLine(adentro, afuera, linea..strokeWidth = 0.07 * r);
        linea.strokeWidth = 0.08 * r;
      }
    }

    _boca(canvas, r, p, linea);
  }

  void _ojo(Canvas canvas, double r, Offset centro, double rx, double ry,
      _Pose p, Color cuerpo) {
    final ojo = Rect.fromCenter(center: centro, width: 2 * rx, height: 2 * ry);
    final pupila = centro +
        Offset(p.pupila.dx.clamp(-1.0, 1.0) * 0.08 * r,
            p.pupila.dy.clamp(-1.0, 1.0) * 0.1 * r);
    canvas
      ..drawOval(ojo, Paint()..color = Colors.white)
      ..drawCircle(pupila, 0.14 * r, Paint()..color = _linea)
      ..drawCircle(pupila + Offset(-0.05 * r, -0.06 * r), 0.05 * r,
          Paint()..color = Colors.white);

    // El parpado baja desde arriba del color del cuerpo.
    if (p.cierre > 0.02) {
      final baja = ojo.top + 2 * ry * min(1.0, p.cierre);
      canvas
        ..save()
        ..clipPath(Path()..addOval(ojo.inflate(0.5)))
        ..drawRect(
          Rect.fromLTRB(ojo.left - 1, ojo.top - 1, ojo.right + 1, baja),
          Paint()..color = Color.lerp(cuerpo, Colors.black, 0.08)!,
        )
        ..drawLine(
          Offset(ojo.left, baja),
          Offset(ojo.right, baja),
          Paint()
            ..strokeWidth = 0.06 * r
            ..color = _linea,
        )
        ..restore();
    }
    canvas.drawOval(
      ojo,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.04 * r
        ..color = _linea.withValues(alpha: 0.6),
    );
  }

  void _boca(Canvas canvas, double r, _Pose p, Paint linea) {
    final cara = p.cara;
    final y0 = 0.36 * r;
    final w =
        cara.ancho * r * (1 + 0.3 * p.apertura * (cara.ancho < 0.15 ? 1 : 0));
    final s = cara.sonrisa;
    final esquina = y0 - s * 0.09 * r;
    final arriba = y0 + s * 0.12 * r;

    if (p.apertura < 0.06) {
      canvas.drawPath(
        Path()
          ..moveTo(-w, esquina)
          ..quadraticBezierTo(0, arriba, w, esquina),
        linea,
      );
      return;
    }

    final abajo = arriba + p.apertura * 0.5 * r;
    // Sin sonrisa ni puchero, la boca abierta es una "o": con las curvas de
    // sonrisa saldria un triangulito.
    final boca = s.abs() < 0.3
        ? (Path()
          ..addOval(
            Rect.fromCenter(
              center: Offset(0, y0 + p.apertura * 0.12 * r),
              width: 2 * w,
              height: max(0.1 * r, p.apertura * 0.42 * r),
            ),
          ))
        : (Path()
          ..moveTo(-w, esquina)
          ..quadraticBezierTo(0, arriba - 0.04 * r, w, esquina)
          ..quadraticBezierTo(0, abajo + 0.1 * r, -w, esquina)
          ..close());
    canvas
      ..drawPath(boca, Paint()..color = _interiorBoca)
      ..save()
      ..clipPath(boca)
      ..drawOval(
        Rect.fromCenter(
            center: Offset(0, abajo + 0.02 * r),
            width: w * 1.1,
            height: 0.22 * r),
        Paint()..color = _lengua,
      )
      ..restore()
      ..drawPath(boca, linea..strokeWidth = 0.06 * r);
  }

  void _microbios(Canvas canvas, double r, _Pose p) {
    final t = g._t;
    for (var k = 0; k < 4; k++) {
      final escala = p.microbios[k];
      if (escala <= 0.01) {
        continue;
      }
      final base = _sitiosMicrobios[k];
      final baile = g._quieta
          ? Offset.zero
          : Offset(1.5 * g._k * sin(t * 2 * pi * 1.5 + k * 1.7),
              1.2 * g._k * cos(t * 2 * pi * 1.2 + k));
      canvas
        ..save()
        ..translate(base.dx * r + baile.dx, base.dy * r + baile.dy)
        ..rotate(g._quieta ? 0 : 0.26 * sin(t * 2 * pi * 1.8 + k * 2))
        ..scale(escala);
      final radio = 0.17 * r;
      final patas = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.04 * r
        ..strokeCap = StrokeCap.round
        ..color = _microbioBorde;
      for (var i = 0; i < 6; i++) {
        final a = i * pi / 3 + (g._quieta ? 0 : 0.2 * sin(t * 12 + i));
        canvas.drawLine(
          Offset(cos(a), sin(a)) * radio,
          Offset(cos(a), sin(a)) * radio * 1.45,
          patas,
        );
      }
      canvas
        ..drawCircle(Offset.zero, radio, Paint()..color = _microbio)
        ..drawCircle(Offset.zero, radio, patas)
        ..drawCircle(Offset(-0.35 * radio, -0.15 * radio), 0.16 * radio,
            Paint()..color = _linea)
        ..drawCircle(Offset(0.35 * radio, -0.15 * radio), 0.16 * radio,
            Paint()..color = _linea)
        ..restore();
    }
  }

  void _lupa(Canvas canvas, double r, Offset suelo, _Pose p) {
    final avance = Curves.easeInOut.transform(min(1.0, p.lupa));
    final centro = suelo + Offset(_l(-1.9 * r, 1.9 * r, avance), -1.3 * r);
    final alfa = p.lupa > 1 ? 1 - (p.lupa - 1) / 0.25 : 1.0;
    final radio = 0.85 * r;
    final aro = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.16 * r
      ..color = const Color(0xFF8D6E4A).withValues(alpha: alfa);
    final mango = centro + Offset(cos(pi / 4), sin(pi / 4)) * radio;
    canvas
      ..drawLine(
        mango,
        mango + Offset(cos(pi / 4), sin(pi / 4)) * 0.8 * r,
        Paint()
          ..strokeWidth = 0.24 * r
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF5D4037).withValues(alpha: alfa),
      )
      ..drawCircle(centro, radio,
          Paint()..color = Colors.white.withValues(alpha: 0.25 * alfa))
      ..drawCircle(centro, radio, aro);
  }

  void _particula(Canvas canvas, _Particula p) {
    final t = p.t;
    switch (p.tipo) {
      case _Tipo.chispa:
        final escala = sin(pi * t);
        canvas
          ..save()
          ..translate(p.pos.dx, p.pos.dy)
          ..rotate(t * pi / 2)
          ..scale(escala)
          ..drawPath(_estrella(p.radio), Paint()..color = p.color)
          ..restore();
      case _Tipo.lagrima:
      case _Tipo.gota:
        _gotaForma(canvas, p.pos, p.radio,
            p.color.withValues(alpha: 1 - max(0, t - 0.7) / 0.3));
      case _Tipo.barro:
      case _Tipo.salpicon:
      case _Tipo.proyectil:
        canvas.drawCircle(
            p.pos,
            p.radio,
            Paint()
              ..color = p.color.withValues(alpha: 1 - max(0, t - 0.6) / 0.4));
      case _Tipo.puff:
        canvas.drawCircle(p.pos, p.radio * (1 - t * 0.5),
            Paint()..color = p.color.withValues(alpha: 1 - t));
    }
  }

  Path _estrella(double radio) {
    final estrella = Path();
    for (var i = 0; i < 8; i++) {
      final angulo = i * pi / 4 - pi / 2;
      final largo = i.isEven ? radio : radio * 0.35;
      final punto = Offset(cos(angulo), sin(angulo)) * largo;
      if (i == 0) {
        estrella.moveTo(punto.dx, punto.dy);
      } else {
        estrella.lineTo(punto.dx, punto.dy);
      }
    }
    return estrella..close();
  }

  void _gotaForma(Canvas canvas, Offset centro, double radio, Color color) {
    canvas.drawPath(
      Path()
        ..moveTo(centro.dx, centro.dy - 2 * radio)
        ..quadraticBezierTo(centro.dx + radio * 1.1, centro.dy - 0.2 * radio,
            centro.dx, centro.dy + radio)
        ..quadraticBezierTo(centro.dx - radio * 1.1, centro.dy - 0.2 * radio,
            centro.dx, centro.dy - 2 * radio)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_Pintor viejo) => true;
}

/// Confeti sobre toda la pantalla para el final. Cada vez que [vez] cambia,
/// cae una tanda.
class Confeti extends StatefulWidget {
  const Confeti({super.key, required this.vez});

  final int vez;

  @override
  State<Confeti> createState() => _ConfetiState();
}

class _ConfetiState extends State<Confeti> with SingleTickerProviderStateMixin {
  static const List<Color> _colores = <Color>[
    Color(0xFF2B6F4C),
    Color(0xFFCB8C44),
    Color(0xFF3B7EA1),
    Color(0xFFFF8FA3),
    Color(0xFFFFD54F),
  ];

  // Se crea en initState y no perezoso: si la pantalla se cierra sin
  // haberlo usado, crearlo en dispose es ilegal.
  late final Ticker _ticker;
  final ValueNotifier<int> _cuadro = ValueNotifier<int>(0);
  final Random _azar = Random();
  List<({Offset pos, Offset vel, double giro, double fase, Color color})>
      _piezas = const <({
    Offset pos,
    Offset vel,
    double giro,
    double fase,
    Color color
  })>[];
  double _edad = 0;
  Duration _ultimo = Duration.zero;
  Size _tamano = Size.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void didUpdateWidget(Confeti viejo) {
    super.didUpdateWidget(viejo);
    if (widget.vez != viejo.vez &&
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      _lanzar();
    }
  }

  void _lanzar() {
    _piezas = List.generate(
      50,
      (int i) => (
        pos: Offset(
            _azar.nextDouble() * _tamano.width, -20 - _azar.nextDouble() * 80),
        vel: Offset(
            -40 + _azar.nextDouble() * 80, 60 + _azar.nextDouble() * 120),
        giro: _azar.nextDouble() * pi,
        fase: _azar.nextDouble() * 2 * pi,
        color: _colores[i % _colores.length],
      ),
    );
    _edad = 0;
    _ultimo = Duration.zero;
    if (_ticker.isActive) {
      _ticker.stop();
    }
    _ticker.start();
  }

  void _tick(Duration transcurrido) {
    final dt = min((transcurrido - _ultimo).inMicroseconds / 1e6, 0.05);
    _ultimo = transcurrido;
    _edad += dt;
    if (_edad > 2.2) {
      _ticker.stop();
      _piezas = const <({
        Offset pos,
        Offset vel,
        double giro,
        double fase,
        Color color
      })>[];
    } else {
      _piezas =
          <({Offset pos, Offset vel, double giro, double fase, Color color})>[
        for (final p in _piezas)
          (
            pos: p.pos +
                p.vel * dt +
                Offset(18 * sin(_edad * 4 + p.fase) * dt, 0),
            vel: p.vel.translate(0, 300 * dt),
            giro: p.giro + dt * 5,
            fase: p.fase,
            color: p.color,
          ),
      ];
    }
    _cuadro.value++;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _cuadro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints limites) {
          _tamano = limites.biggest;
          return CustomPaint(size: _tamano, painter: _PintorConfeti(this));
        },
      ),
    );
  }
}

class _PintorConfeti extends CustomPainter {
  _PintorConfeti(this.c) : super(repaint: c._cuadro);

  final _ConfetiState c;

  @override
  void paint(Canvas canvas, Size size) {
    final alfa = c._edad > 1.7 ? max(0.0, 1 - (c._edad - 1.7) / 0.5) : 1.0;
    for (final p in c._piezas) {
      canvas
        ..save()
        ..translate(p.pos.dx, p.pos.dy)
        ..rotate(p.giro)
        // Aleteo: se ve de canto y de frente, como papel que cae.
        ..scale(cos(c._edad * 8 + p.fase), 1)
        ..drawRect(
          const Rect.fromLTWH(-3, -5, 6, 10),
          Paint()..color = p.color.withValues(alpha: alfa),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_PintorConfeti viejo) => true;
}
