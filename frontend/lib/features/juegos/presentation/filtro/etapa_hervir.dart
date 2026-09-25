import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../../core/services/sonidos.dart';
import '../../domain/filtro.dart';
import '../juegos_page.dart';
import '../zona_de_toque.dart';
import 'botella.dart';
import 'filtro_page.dart';
import 'gotita.dart';

enum _Fase { pregunta, contando, olla, lista }

/// Etapa 5: el agua filtrada todavia no se toma. La lupa le muestra los
/// microbios a Gotita, y la olla hirviendo se los quita.
class EtapaHervir extends StatefulWidget {
  const EtapaHervir({super.key, required this.guia});

  final Guia guia;

  @override
  State<EtapaHervir> createState() => _EtapaHervirState();
}

class _EtapaHervirState extends State<EtapaHervir>
    with SingleTickerProviderStateMixin {
  // Se crea en initState y no perezoso: si la pantalla se cierra sin
  // haberlo usado, crearlo en dispose es ilegal.
  late final Ticker _ticker;
  final Olla _olla = Olla();
  Duration _antes = Duration.zero;
  double _t = 0;
  _Fase _fase = _Fase.pregunta;
  bool _prendido = false;
  int _errores = 0;

  /// Lo que dice al empezar a hervir. Es la parte de seguridad ("al menos un
  /// minuto"): el final espera a que termine en vez de cortarla.
  Future<void>? _dichoHervir;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.guia.narrar(
        '¡Quedé clarita! ¿Ya me puedes tomar?',
        animo: Animo.feliz,
      );
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  Future<void> _responder({required bool dijoSi}) async {
    if (_fase != _Fase.pregunta) {
      return;
    }
    final guia = widget.guia;
    setState(() => _fase = _Fase.contando);
    if (dijoSi) {
      _errores++;
      Sonidos.tocar(Sonido.error);
      await guia.narrar(
        '¡Espera! Mírame con la lupa.',
        animo: Animo.sorprendida,
        reaccion: Reaccion.sacudida,
      );
    } else {
      Sonidos.tocar(Sonido.acierto);
      await guia.narrar(
        '¡Muy bien! Mírame con la lupa.',
        animo: Animo.feliz,
        reaccion: Reaccion.salto,
      );
    }
    guia.gotita(
      microbios: Olla.microbiosAlEmpezar,
      animo: Animo.sorprendida,
      reaccion: Reaccion.revelarMicrobios,
    );
    await guia.narrar(
      '¡Tengo microbios! Son tan chiquitos que el filtro no los ataja.',
      minimo: const Duration(milliseconds: 2500),
    );
    await guia.narrar(
      'El calor los mata. Pídele a un adulto que me hierva: el agua hirviendo '
      'quema.',
      animo: Animo.normal,
    );
    if (!mounted) {
      return;
    }
    setState(() => _fase = _Fase.olla);
    _antes = Duration.zero;
    _ticker.start();
    guia
      ..gotita(mirar: const Offset(0.5, 1))
      ..toqueEnPantalla(
        (
          estilo: EstiloToque.fuego,
          alTocar: _avivar,
          etiqueta: 'Avivar el fuego',
        ),
      );
    await guia.narrar(
      '¡Toca la pantalla muchas veces para avivar el fuego!',
    );
  }

  void _avivar() {
    if (_fase != _Fase.olla || _olla.hirviendo) {
      return;
    }
    if (!_prendido) {
      _prendido = true;
      Sonidos.tocar(Sonido.fuego);
    } else {
      Sonidos.tocar(Sonido.toque);
    }
    setState(_olla.calentar);
  }

  void _tick(Duration transcurrido) {
    final dt = min((transcurrido - _antes).inMicroseconds / 1e6, 0.1);
    _antes = transcurrido;
    _t += dt;

    final hervia = _olla.hirviendo;
    final microbios = _olla.microbios;
    _olla.avanzar(dt);

    if (!hervia && _olla.hirviendo) {
      widget.guia.toqueEnPantalla(null);
      Sonidos.tocar(Sonido.agua);
      _dichoHervir = widget.guia.narrar(
        '¡Está hirviendo! Que hierva con burbujas grandes al menos un minuto.',
        animo: Animo.feliz,
      );
    }
    if (_olla.microbios != microbios) {
      Sonidos.tocar(Sonido.atrapar);
      widget.guia.gotita(microbios: _olla.microbios);
    }
    if (_olla.lista && _fase == _Fase.olla) {
      _fase = _Fase.lista;
      _terminar();
    }
    setState(() {});
  }

  Future<void> _terminar() async {
    final guia = widget.guia;
    await _dichoHervir;
    if (!mounted) {
      return;
    }
    _ticker.stop();
    Sonidos.tocar(Sonido.acierto);
    guia.gotita(
      animo: Animo.feliz,
      reaccion: Reaccion.limpiarse,
      mirar: Offset.zero,
    );
    await guia.narrar(
      '¡Chao, microbios! Se deja enfriar tapada y ya se puede tomar.',
      minimo: const Duration(milliseconds: 2500),
    );
    guia.listo(_errores);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: _fase == _Fase.pregunta || _fase == _Fase.contando
          ? _pregunta()
          : _laOlla(),
    );
  }

  Widget _pregunta() {
    final activa = _fase == _Fase.pregunta;
    return Column(
      children: <Widget>[
        const Expanded(
          child: Center(
            child: FittedBox(
              child: Icon(Icons.local_drink, size: 170, color: aguaLimpia),
            ),
          ),
        ),
        BotonJuego(
          texto: 'Sí, ya se puede',
          icono: Icons.check_rounded,
          color: const Color(0xFF3B7EA1),
          onPressed: activa ? () => _responder(dijoSi: true) : null,
        ),
        const SizedBox(height: 10),
        BotonJuego(
          texto: 'No, primero hay que hervirla',
          icono: Icons.local_fire_department,
          onPressed: activa ? () => _responder(dijoSi: false) : null,
        ),
      ],
    );
  }

  Widget _laOlla() {
    return Column(
      children: <Widget>[
        // Sin detector propio: mientras calienta, toda la pantalla es el
        // boton (ZonaDeToque, desde FiltroPage).
        Expanded(
          child: CustomPaint(
            size: Size.infinite,
            painter: _PintorOlla(
              calor: _olla.calor,
              t: _t,
              prendido: _prendido,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            const Icon(Icons.thermostat, color: Color(0xFFB03A2E)),
            const SizedBox(width: 8),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: _olla.calor,
                  minHeight: 14,
                  color: Color.lerp(
                    const Color(0xFFFFB74D),
                    const Color(0xFFB03A2E),
                    _olla.calor,
                  ),
                  backgroundColor: const Color(0xFFE4DFD0),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        BotonJuego(
          texto: _olla.hirviendo ? '¡Hirviendo!' : '¡Toca en cualquier parte!',
          icono:
              _olla.hirviendo ? Icons.local_fire_department : Icons.touch_app,
          color: acento,
          onPressed: _olla.hirviendo ? null : _avivar,
        ),
      ],
    );
  }
}

/// Una olla sobre un fogon de lena: burbujas y vapor segun el calor.
class _PintorOlla extends CustomPainter {
  const _PintorOlla({
    required this.calor,
    required this.t,
    required this.prendido,
  });

  final double calor;
  final double t;
  final bool prendido;

  @override
  void paint(Canvas canvas, Size size) {
    final ancho = min(size.width * 0.7, size.height * 0.95);
    final alto = ancho * 0.55;
    final centroX = size.width / 2;
    final boca = size.height * 0.42;
    final olla = Rect.fromLTWH(centroX - ancho / 2, boca, ancho, alto);

    // Vapor, cuando ya esta caliente.
    if (calor > 0.5) {
      final vapor = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..color =
            Colors.white.withValues(alpha: min(1.0, (calor - 0.5) * 2) * 0.8);
      for (var i = 0; i < 3; i++) {
        final x = centroX + (i - 1) * ancho * 0.25;
        final camino = Path()..moveTo(x, boca - 6);
        for (var y = 0.0; y < boca * 0.8; y += 3) {
          camino.lineTo(x + 7 * sin(y / 9 - t * 3 + i * 2), boca - 6 - y);
        }
        canvas.drawPath(camino, vapor);
      }
    }

    // Lena y fuego debajo.
    final suelo = olla.bottom + ancho * 0.28;
    final lena = Paint()
      ..strokeWidth = ancho * 0.07
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF6B4423);
    canvas
      ..drawLine(
        Offset(centroX - ancho * 0.3, suelo),
        Offset(centroX + ancho * 0.25, suelo - ancho * 0.05),
        lena,
      )
      ..drawLine(
        Offset(centroX + ancho * 0.3, suelo),
        Offset(centroX - ancho * 0.25, suelo - ancho * 0.05),
        lena,
      );
    if (prendido) {
      for (var i = 0; i < 3; i++) {
        final titila = 0.85 + 0.15 * sin(t * 12 + i * 2);
        final alto =
            ancho * (0.1 + 0.18 * calor) * titila * (i == 1 ? 1.2 : 0.9);
        final x = centroX + (i - 1) * ancho * 0.16;
        _llama(canvas, Offset(x, suelo - ancho * 0.04), alto,
            const Color(0xFFE8731C));
        _llama(canvas, Offset(x, suelo - ancho * 0.04), alto * 0.55,
            const Color(0xFFFFD54F));
      }
    }

    // La olla.
    final cuerpo = RRect.fromRectAndCorners(
      olla,
      bottomLeft: Radius.circular(ancho * 0.12),
      bottomRight: Radius.circular(ancho * 0.12),
    );
    canvas
      ..drawRRect(cuerpo, Paint()..color = const Color(0xFF5F6B73))
      ..drawRect(
        Rect.fromLTWH(olla.left + ancho * 0.08, olla.top + alto * 0.2,
            ancho * 0.08, alto * 0.6),
        Paint()..color = const Color(0x33FFFFFF),
      );
    for (final lado in <double>[-1, 1]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(centroX + lado * (ancho / 2 + ancho * 0.05),
                boca + alto * 0.25),
            width: ancho * 0.12,
            height: alto * 0.14,
          ),
          const Radius.circular(4),
        ),
        Paint()..color = const Color(0xFF3F484E),
      );
    }

    // El agua, con burbujas que crecen con el calor.
    final agua =
        Rect.fromLTWH(olla.left, boca - alto * 0.1, ancho, alto * 0.22);
    canvas.drawOval(agua, Paint()..color = aguaLimpia);
    canvas.drawOval(
      agua,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = const Color(0xFF3F484E),
    );
    if (calor > 0.25) {
      final azar = Random(5);
      final burbuja = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white;
      final cuantas = (4 + calor * 10).round();
      for (var i = 0; i < cuantas; i++) {
        final x = agua.left + agua.width * (0.15 + azar.nextDouble() * 0.7);
        final y =
            agua.center.dy + agua.height * (azar.nextDouble() - 0.5) * 0.5;
        final latido = (sin(t * (5 + calor * 6) + i * 1.7) + 1) / 2;
        final radio = (2 + calor * (calor >= 1 ? 9 : 4)) * latido;
        canvas.drawCircle(Offset(x, y), radio, burbuja);
      }
    }
  }

  void _llama(Canvas canvas, Offset base, double alto, Color color) {
    final ancho = alto * 0.55;
    canvas.drawPath(
      Path()
        ..moveTo(base.dx, base.dy - alto)
        ..quadraticBezierTo(
            base.dx + ancho, base.dy - alto * 0.3, base.dx, base.dy)
        ..quadraticBezierTo(
            base.dx - ancho, base.dy - alto * 0.3, base.dx, base.dy - alto)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_PintorOlla viejo) =>
      viejo.calor != calor || viejo.t != t || viejo.prendido != prendido;
}
