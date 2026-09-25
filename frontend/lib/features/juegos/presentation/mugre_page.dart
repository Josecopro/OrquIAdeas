import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../../core/services/sonidos.dart';
import '../../../core/services/voice.dart';
import '../domain/reglas.dart';
import 'juegos_page.dart';

const Color _aguaLimpia = Color(0xFF8CCBEA);
const Color _aguaSucia = Color(0xFF7A5230);
// Un cafe claro: el oscuro se perdia contra el carbon.
const Color _mugre = Color(0xFFA0692F);

class MugrePage extends StatefulWidget {
  const MugrePage({super.key, required this.voz});

  final VoiceService voz;

  @override
  State<MugrePage> createState() => _MugrePageState();
}

class _MugrePageState extends State<MugrePage>
    with SingleTickerProviderStateMixin {
  // Se crea en initState y no perezoso: si la pantalla se cierra sin
  // haberlo usado, crearlo en dispose es ilegal.
  late final Ticker _ticker;
  Mugre _juego = Mugre();
  Duration _antes = Duration.zero;

  /// Arranca con un boton por lo mismo que el horno: mientras suena la
  /// instruccion, la mugre ya estaria cayendo.
  bool _empezado = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _empezar() {
    _antes = Duration.zero;
    _ticker.start();
    setState(() => _empezado = true);
  }

  void _tick(Duration ahora) {
    final segundos = min((ahora - _antes).inMicroseconds / 1e6, 0.1);
    _antes = ahora;
    setState(() => _juego.avanzar(segundos));
    if (_juego.terminado) {
      _ticker.stop();
      _resultado();
    }
  }

  void _tocar(Offset donde, Size tamano) {
    if (_empezado && _juego.atrapar(donde, tamano)) {
      HapticFeedback.selectionClick();
      Sonidos.tocar(Sonido.atrapar);
      setState(() {});
    }
  }

  Future<void> _resultado() async {
    final fraccion = _juego.fraccion;
    final total = _juego.atrapadas + _juego.escapadas;
    final otraVez = await mostrarResultado(
      context,
      voz: widget.voz,
      estrellas: estrellas(fraccion),
      titulo: fraccion >= 0.8 ? '¡Agua limpia!' : '¡Buen intento!',
      dato: 'Atrapaste ${_juego.atrapadas} de $total. El carbón está lleno de '
          'huequitos que no se ven. Un solo gramo de carbón activado puede '
          'tener por dentro tanta superficie como una cancha de baloncesto. '
          'Ahí se queda pegada la mugre: eso se llama adsorción.',
      conAgua: true,
    );
    if (!mounted) {
      return;
    }
    if (otraVez) {
      setState(() {
        _juego = Mugre();
        _empezado = false;
      });
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final quedan = max(0, Mugre.duracion - _juego.tiempo).ceil();

    return PantallaDeJuego(
      titulo: 'Atrapa la mugre',
      instruccion: 'El carbón atrapa la mugre del agua. Toca Empezar, y '
          'después toca las manchas de mugre para que se peguen al carbón '
          'antes de que lleguen al fondo.',
      voz: widget.voz,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(Icons.timer_outlined, color: tinta),
                const SizedBox(width: 6),
                Text(
                  '$quedan s',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: tinta,
                  ),
                ),
                const Spacer(),
                const Icon(Icons.check_circle, color: verde),
                const SizedBox(width: 6),
                Text(
                  '${_juego.atrapadas}',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: verdeOscuro,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints limites) {
                    final tamano = limites.biggest;
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (TapDownDetails d) =>
                          _tocar(d.localPosition, tamano),
                      child: CustomPaint(
                        size: tamano,
                        painter: _Tanque(_juego),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_empezado)
              const SizedBox(
                height: 56,
                child: Center(
                  child: Text(
                    'Toca las manchas antes de que lleguen al fondo.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: tinta,
                    ),
                  ),
                ),
              )
            else
              BotonJuego(
                texto: 'Empezar',
                icono: Icons.play_arrow_rounded,
                onPressed: _empezar,
              ),
          ],
        ),
      ),
    );
  }
}

/// El tanque de agua con un grano de carbon enorme, como visto con lupa.
class _Tanque extends CustomPainter {
  _Tanque(this.juego);

  final Mugre juego;

  /// Donde quedan los huecos del grano, en fraccion de su radio. Fijos para
  /// que no bailen de un cuadro a otro.
  static final List<Offset> _poros = () {
    final azar = Random(7);
    return List<Offset>.generate(24, (_) {
      final angulo = azar.nextDouble() * 2 * pi;
      final distancia = sqrt(azar.nextDouble()) * 0.8;
      return Offset(cos(angulo) * distancia, sin(angulo) * distancia);
    });
  }();

  @override
  void paint(Canvas canvas, Size size) {
    // Doce manchas escapadas bastan para dejar el agua cafe del todo.
    final sucia = min(1.0, juego.escapadas / 12);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = Color.lerp(_aguaLimpia, _aguaSucia, sucia)!,
    );

    final centro = Offset(size.width / 2, size.height * 0.55);
    final radio = min(size.width, size.height) * 0.3;
    final grano = Paint()..color = const Color(0xFF2E2A27);
    // Varios circulos encimados: un ovalo liso no parece un pedazo de carbon.
    canvas
      ..drawCircle(centro, radio, grano)
      ..drawCircle(
          centro + Offset(-radio * 0.6, -radio * 0.3), radio * 0.6, grano)
      ..drawCircle(
          centro + Offset(radio * 0.65, radio * 0.2), radio * 0.55, grano)
      ..drawCircle(
          centro + Offset(radio * 0.1, radio * 0.7), radio * 0.5, grano);

    final hueco = Paint()..color = const Color(0xFF55504A);
    final lleno = Paint()..color = _mugre;
    for (var i = 0; i < _poros.length; i++) {
      canvas.drawCircle(
        centro + _poros[i] * radio,
        radio * 0.08,
        i < juego.atrapadas ? lleno : hueco,
      );
    }

    // El borde claro separa la mugre que cae de la que ya esta pegada en un
    // poro, sobre todo cuando pasa por encima del grano.
    final mancha = Paint()..color = _mugre;
    final borde = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    for (final m in juego.manchas) {
      final donde = Offset(m.x * size.width, m.y * size.height);
      canvas
        ..drawCircle(donde, 14, mancha)
        ..drawCircle(donde, 14, borde);
    }
  }

  // El juego se muta en su sitio: no hay forma barata de saber si cambio.
  @override
  bool shouldRepaint(_Tanque oldDelegate) => true;
}
