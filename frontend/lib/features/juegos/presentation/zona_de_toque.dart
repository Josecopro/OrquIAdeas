import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

enum EstiloToque { fuego, burbujas, estrellas }

/// Una chispa de cuatro puntas, centrada en el origen.
Path estrella(double radio) {
  final forma = Path();
  for (var i = 0; i < 8; i++) {
    final angulo = i * pi / 4 - pi / 2;
    final largo = i.isEven ? radio : radio * 0.35;
    final punto = Offset(cos(angulo), sin(angulo)) * largo;
    if (i == 0) {
      forma.moveTo(punto.dx, punto.dy);
    } else {
      forma.lineTo(punto.dx, punto.dy);
    }
  }
  return forma..close();
}

/// Para las partes de "toca muchas veces": mientras esta [activa], un toque
/// en cualquier parte cuenta, y donde cayo el dedo salen particulas.
///
/// Un dedo chiquito falla el boton; aqui no hay boton que fallar. Cada dedo
/// cuenta por su lado, porque los ninos tocan con varios a la vez. Apagada,
/// no se mete en nada: la pantalla funciona como si no estuviera.
class ZonaDeToque extends StatefulWidget {
  const ZonaDeToque({
    super.key,
    required this.activa,
    required this.estilo,
    required this.alTocar,
    required this.etiqueta,
    required this.child,
  });

  final bool activa;
  final EstiloToque estilo;
  final VoidCallback alTocar;

  /// Lo que lee TalkBack: quien explora la pantalla con el dedo no puede
  /// "tocar en cualquier parte".
  final String etiqueta;
  final Widget child;

  @override
  State<ZonaDeToque> createState() => _ZonaDeToqueState();
}

class _Particula {
  _Particula({
    required this.pos,
    required this.vel,
    required this.gravedad,
    required this.vida,
    required this.radio,
    required this.fase,
    required this.estilo,
    this.anillo = false,
  });

  Offset pos;
  Offset vel;
  final double gravedad;
  final double vida;
  final double radio;
  final double fase;
  final EstiloToque estilo;
  final bool anillo;
  double edad = 0;

  double get t => (edad / vida).clamp(0.0, 1.0);
}

/// Con un nino machacando la pantalla con cinco dedos, sin tope se juntan
/// cientos. En un telefono de gama baja se nota.
const int _maximo = 150;

class _ZonaDeToqueState extends State<ZonaDeToque>
    with SingleTickerProviderStateMixin {
  // En initState y no perezoso: crearlo en dispose es ilegal.
  late final Ticker _ticker;
  final ValueNotifier<int> _cuadro = ValueNotifier<int>(0);
  final Random _azar = Random();
  final List<_Particula> _particulas = <_Particula>[];
  Duration _antes = Duration.zero;
  double _t = 0;
  bool _quieta = false;

  /// La mano que dice "toca aqui" se va con el primer toque.
  bool _tocada = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _quieta = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_quieta) {
      _particulas.clear();
    }
    _ajustar();
  }

  @override
  void didUpdateWidget(ZonaDeToque vieja) {
    super.didUpdateWidget(vieja);
    if (widget.activa && !vieja.activa) {
      _tocada = false;
    }
    _ajustar();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _cuadro.dispose();
    super.dispose();
  }

  /// El reloj solo corre si hay algo moviendose: la mano esperando el primer
  /// toque, o particulas en el aire.
  bool get _hayMovimiento =>
      !_quieta && (_particulas.isNotEmpty || (widget.activa && !_tocada));

  void _ajustar() {
    if (_hayMovimiento && !_ticker.isActive) {
      _antes = Duration.zero;
      _ticker.start();
    } else if (!_hayMovimiento && _ticker.isActive) {
      _ticker.stop();
    }
  }

  void _tick(Duration transcurrido) {
    final dt = min((transcurrido - _antes).inMicroseconds / 1e6, 0.05);
    _antes = transcurrido;
    _t += dt;
    for (final p in _particulas) {
      p
        ..edad += dt
        ..vel = p.vel.translate(0, p.gravedad * dt)
        ..pos += p.vel * dt;
    }
    _particulas.removeWhere((_Particula p) => p.edad >= p.vida);
    _cuadro.value++;
    if (!_hayMovimiento) {
      _ticker.stop();
    }
  }

  void _toque(Offset donde) {
    widget.alTocar();
    HapticFeedback.selectionClick();
    if (!_tocada) {
      setState(() => _tocada = true);
    }
    if (!_quieta) {
      _estallar(donde);
    }
    _ajustar();
  }

  void _estallar(Offset donde) {
    final estilo = widget.estilo;
    _particulas.add(
      _Particula(
        pos: donde,
        vel: Offset.zero,
        gravedad: 0,
        vida: 0.35,
        radio: 44,
        fase: 0,
        estilo: estilo,
        anillo: true,
      ),
    );

    // ponytail: cantidades y tamanos a ojo en una pantalla de 360 dp. Si en
    // el telefono se ven chiquitas o tapan el juego, se ajustan aqui.
    final (cuantas, abanico, rapidez, gravedad, vida, tamano) =
        switch (estilo) {
      // Brasas: suben, porque el aire caliente sube.
      EstiloToque.fuego => (
          12,
          2.2,
          (90.0, 200.0),
          -90.0,
          (0.6, 0.9),
          (4.5, 8.0)
        ),
      // Burbujas de jabon: suben despacio, bamboleandose.
      EstiloToque.burbujas => (
          7,
          1.6,
          (50.0, 100.0),
          -20.0,
          (1.0, 1.4),
          (8.0, 16.0)
        ),
      // Chispas: salen para todos lados y caen.
      EstiloToque.estrellas => (
          10,
          2 * pi,
          (120.0, 220.0),
          320.0,
          (0.6, 0.7),
          (6.5, 10.0)
        ),
    };
    for (var i = 0; i < cuantas; i++) {
      final angulo = estilo == EstiloToque.estrellas
          ? i * 2 * pi / cuantas + _azar.nextDouble() * 0.4
          : -pi / 2 + (_azar.nextDouble() - 0.5) * abanico;
      final velocidad = _entre(rapidez);
      _particulas.add(
        _Particula(
          pos: donde,
          vel: Offset(cos(angulo), sin(angulo)) * velocidad,
          gravedad: gravedad,
          vida: _entre(vida),
          radio: _entre(tamano),
          fase: _azar.nextDouble() * 2 * pi,
          estilo: estilo,
        ),
      );
    }
    if (_particulas.length > _maximo) {
      _particulas.removeRange(0, _particulas.length - _maximo);
    }
  }

  double _entre((double, double) rango) =>
      rango.$1 + _azar.nextDouble() * (rango.$2 - rango.$1);

  @override
  Widget build(BuildContext context) {
    final activa = widget.activa;
    return Semantics(
      container: true,
      button: activa,
      label: activa ? widget.etiqueta : null,
      onTap: activa ? widget.alTocar : null,
      child: Listener(
        behavior:
            activa ? HitTestBehavior.opaque : HitTestBehavior.deferToChild,
        onPointerDown:
            activa ? (PointerDownEvent e) => _toque(e.localPosition) : null,
        child: Stack(
          fit: StackFit.passthrough,
          children: <Widget>[
            // Mientras esta activa, los botones de abajo no se enteran: un
            // toque sobre ellos cuenta una vez, no dos.
            AbsorbPointer(absorbing: activa, child: widget.child),
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _Pintor(this, mano: activa && !_tocada),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pintor extends CustomPainter {
  _Pintor(this.z, {required this.mano}) : super(repaint: z._cuadro);

  final _ZonaDeToqueState z;
  final bool mano;

  static final TextPainter _icono = TextPainter(
    text: TextSpan(
      text: String.fromCharCode(Icons.touch_app.codePoint),
      style: TextStyle(
        fontSize: 56,
        fontFamily: Icons.touch_app.fontFamily,
        package: Icons.touch_app.fontPackage,
        color: const Color(0xFF2B6F4C),
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    if (mano) {
      _mano(canvas, Offset(size.width / 2, size.height * 0.55));
    }
    for (final p in z._particulas) {
      if (p.anillo) {
        _anillo(canvas, p);
        continue;
      }
      switch (p.estilo) {
        case EstiloToque.fuego:
          _brasa(canvas, p);
        case EstiloToque.burbujas:
          _burbuja(canvas, p);
        case EstiloToque.estrellas:
          _chispa(canvas, p);
      }
    }
  }

  /// La mano que late en el centro hasta el primer toque: el nino que no lee
  /// entiende "toca aqui".
  void _mano(Canvas canvas, Offset centro) {
    final latido = z._quieta ? 0.0 : (z._t % 1.2) / 1.2;
    if (!z._quieta) {
      canvas.drawCircle(
        centro,
        30 + 34 * latido,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color =
              const Color(0xFF2B6F4C).withValues(alpha: 0.6 * (1 - latido)),
      );
    }
    final escala = z._quieta ? 1.0 : 1 + 0.08 * sin(z._t * 2 * pi / 1.2);
    canvas
      ..save()
      ..translate(centro.dx, centro.dy)
      ..scale(escala)
      ..drawCircle(Offset.zero, 38, Paint()..color = const Color(0xDDFFFFFF));
    _icono.paint(canvas, Offset(-_icono.width / 2, -_icono.height / 2));
    canvas.restore();
  }

  void _anillo(Canvas canvas, _Particula p) {
    final color = switch (p.estilo) {
      EstiloToque.fuego => const Color(0xFFFF9800),
      EstiloToque.burbujas => const Color(0xFF6FB2D6),
      EstiloToque.estrellas => const Color(0xFFFFC107),
    };
    final e = Curves.easeOut.transform(p.t);
    canvas.drawCircle(
      p.pos,
      6 + (p.radio - 6) * e,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4 * (1 - e) + 1
        ..color = color.withValues(alpha: 1 - e),
    );
  }

  /// Amarilla al salir, roja al apagarse, con un halo alrededor.
  void _brasa(Canvas canvas, _Particula p) {
    final t = p.t;
    final color = t < 0.5
        ? Color.lerp(const Color(0xFFFFE082), const Color(0xFFFF9800), t * 2)!
        : Color.lerp(
            const Color(0xFFFF9800), const Color(0xFFD84315), (t - 0.5) * 2)!;
    final radio = p.radio * (1 - t * 0.7);
    canvas
      ..drawCircle(p.pos, radio * 1.9,
          Paint()..color = color.withValues(alpha: 0.25 * (1 - t)))
      ..drawCircle(
          p.pos, radio, Paint()..color = color.withValues(alpha: 1 - t * t));
  }

  /// Una burbuja de jabon: casi transparente, con borde y un brillito; al
  /// final se infla un poco y revienta.
  void _burbuja(Canvas canvas, _Particula p) {
    final t = p.t;
    final revienta = t > 0.85 ? (t - 0.85) / 0.15 : 0.0;
    final radio =
        p.radio * (0.7 + 0.3 * min(1.0, t * 4)) * (1 + 0.4 * revienta);
    final alfa = 1 - revienta;
    final centro = p.pos + Offset(4 * sin(p.edad * 6 + p.fase), 0);
    canvas
      ..drawCircle(
          centro,
          radio,
          Paint()
            ..color = const Color(0xFF8CCBEA).withValues(alpha: 0.25 * alfa))
      ..drawCircle(
        centro,
        radio,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = const Color(0xFF5FA8D3).withValues(alpha: 0.9 * alfa),
      )
      ..drawCircle(
        centro + Offset(-radio * 0.35, -radio * 0.35),
        radio * 0.22,
        Paint()..color = Colors.white.withValues(alpha: 0.9 * alfa),
      );
  }

  void _chispa(Canvas canvas, _Particula p) {
    final t = p.t;
    final escala = (1 - t) * min(1.0, t / 0.12);
    const colores = <Color>[
      Color(0xFFFFD54F),
      Color(0xFFFFB300),
      Color(0xFFCB8C44)
    ];
    canvas
      ..save()
      ..translate(p.pos.dx, p.pos.dy)
      ..rotate(p.edad * 6 + p.fase)
      ..scale(escala)
      ..drawPath(
        estrella(p.radio * 1.6),
        Paint()..color = colores[(p.fase * 10).floor() % colores.length],
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_Pintor viejo) => true;
}
