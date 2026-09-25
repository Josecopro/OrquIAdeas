import 'dart:math';

import 'package:flutter/material.dart';

import '../../../../core/services/sonidos.dart';
import '../../domain/filtro.dart';
import '../juegos_page.dart';
import 'botella.dart';
import 'filtro_page.dart';
import 'gotita.dart';

/// Hacia donde mira Gotita (arriba a la izquierda) para ver lo de abajo.
const Offset _haciaAbajo = Offset(0.6, 0.9);

/// Los botones en el orden en que el agua los encuentra: de arriba abajo.
const List<Capa> _deArribaAbajo = <Capa>[
  Capa.piedras,
  Capa.arena,
  Capa.carbon,
  Capa.tela,
];

Widget _botones(
  Widget Function(Capa capa) boton,
) =>
    Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (var fila = 0; fila < 2; fila++) ...<Widget>[
          if (fila == 1) const SizedBox(height: 8),
          Row(
            children: <Widget>[
              for (var col = 0; col < 2; col++) ...<Widget>[
                if (col == 1) const SizedBox(width: 8),
                Expanded(child: boton(_deArribaAbajo[fila * 2 + col])),
              ],
            ],
          ),
        ],
      ],
    );

// --- Etapa 1: la lupa -----------------------------------------------------------

const Map<Capa, String> _comoEs = <Capa, String>{
  Capa.piedras: 'Las piedras dejan huecos grandes: el agua pasa, pero las '
      'hojas y los palitos se quedan.',
  Capa.arena: 'La arena tiene granitos chiquitos con huecos chiquitos: ahí '
      'se queda el barro.',
  Capa.carbon: 'El carbón de cascarilla está lleno de huequitos: ahí se '
      'pegan el color y el mal olor.',
  Capa.tela: 'La tela tiene hilos muy juntitos: ataja el polvito negro que '
      'suelta el carbón.',
};

class EtapaLupa extends StatefulWidget {
  const EtapaLupa({super.key, required this.guia});

  final Guia guia;

  @override
  State<EtapaLupa> createState() => _EtapaLupaState();
}

class _EtapaLupaState extends State<EtapaLupa> {
  final Set<Capa> _vistas = <Capa>{};
  Capa? _actual;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.guia.narrar(
        'Primero conozcamos los materiales. Toca cada uno para verlo con la '
        'lupa.',
        animo: Animo.normal,
      );
    });
  }

  Future<void> _mirar(Capa capa) async {
    final guia = widget.guia;
    Sonidos.tocar(Sonido.toque);
    final nueva = _vistas.add(capa);
    setState(() => _actual = capa);
    guia.gotita(mirar: _haciaAbajo);
    await guia.narrar(
      _comoEs[capa]!,
      animo: nueva ? Animo.sorprendida : Animo.normal,
      minimo: const Duration(seconds: 2),
    );
    if (!mounted || _actual != capa) {
      return;
    }
    if (nueva && _vistas.length == Capa.values.length) {
      Sonidos.tocar(Sonido.acierto);
      await guia.narrar(
        '¡Ya los conoces todos! Toca Siguiente.',
        animo: Animo.feliz,
        reaccion: Reaccion.salto,
      );
    } else {
      guia.gotita(animo: Animo.normal);
    }
  }

  @override
  Widget build(BuildContext context) {
    final actual = _actual;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        children: <Widget>[
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              switchInCurve: Curves.easeOutBack,
              transitionBuilder: (Widget hijo, Animation<double> a) =>
                  ScaleTransition(
                scale: Tween<double>(begin: 0.6, end: 1).animate(a),
                child: FadeTransition(opacity: a, child: hijo),
              ),
              child: _Lupa(key: ValueKey<Capa?>(actual), capa: actual),
            ),
          ),
          const SizedBox(height: 10),
          _botones(
            (Capa capa) => BotonMaterial(
              pieza: (capa: capa, lavada: true),
              visto: _vistas.contains(capa),
              onTap: () => _mirar(capa),
            ),
          ),
          const SizedBox(height: 10),
          BotonJuego(
            texto: 'Siguiente',
            icono: Icons.arrow_forward_rounded,
            onPressed: _vistas.length == Capa.values.length
                ? () => widget.guia.listo(0)
                : null,
          ),
        ],
      ),
    );
  }
}

class _Lupa extends StatelessWidget {
  const _Lupa({super.key, required this.capa});

  final Capa? capa;

  @override
  Widget build(BuildContext context) {
    final capa = this.capa;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints limites) {
        final lado =
            min(limites.maxWidth, limites.maxHeight - 30).clamp(80.0, 230.0);
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            SizedBox(
              width: lado,
              height: lado,
              child: CustomPaint(painter: _PintorLupa(capa)),
            ),
            const SizedBox(height: 4),
            Text(
              capa == null ? 'Toca un material' : materiales[capa]!.nombre,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: verdeOscuro,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// El material visto de cerca, dentro de la lupa. Todo dibujado a mano con
/// azar de semilla fija: la misma lupa se ve igual cada vez.
class _PintorLupa extends CustomPainter {
  const _PintorLupa(this.capa);

  final Capa? capa;

  @override
  void paint(Canvas canvas, Size size) {
    final lente = size.width * 0.4;
    final centro = Offset(size.width * 0.44, size.height * 0.44);

    // El mango, detras del aro.
    final mango = centro + Offset(cos(pi / 4), sin(pi / 4)) * lente;
    canvas.drawLine(
      mango,
      mango + Offset(cos(pi / 4), sin(pi / 4)) * lente * 0.55,
      Paint()
        ..strokeWidth = lente * 0.2
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF5D4037),
    );

    canvas
      ..save()
      ..clipPath(
          Path()..addOval(Rect.fromCircle(center: centro, radius: lente)))
      ..translate(centro.dx - lente, centro.dy - lente);
    _material(canvas, 2 * lente);
    canvas.restore();

    canvas
      ..drawCircle(
        centro,
        lente,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = lente * 0.12
          ..color = const Color(0xFF8D6E4A),
      )
      ..drawArc(
        Rect.fromCircle(center: centro, radius: lente * 0.8),
        pi * 1.1,
        pi * 0.35,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = lente * 0.06
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: 0.6),
      );
  }

  void _material(Canvas canvas, double s) {
    final azar = Random(capa?.index ?? 9);
    final todo = Rect.fromLTWH(0, 0, s, s);
    switch (capa) {
      case null:
        canvas.drawRect(todo, Paint()..color = const Color(0xFFE7F1EA));
        final lupa = Icons.search;
        final texto = TextPainter(
          text: TextSpan(
            text: String.fromCharCode(lupa.codePoint),
            style: TextStyle(
              fontSize: s * 0.4,
              fontFamily: lupa.fontFamily,
              package: lupa.fontPackage,
              color: const Color(0xFFB5C9BC),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        texto.paint(
            canvas, Offset((s - texto.width) / 2, (s - texto.height) / 2));
      case Capa.piedras:
        canvas.drawRect(todo, Paint()..color = const Color(0xFFBFE3F5));
        const piedras = <(double, double, double)>[
          (0.2, 0.25, 0.2),
          (0.62, 0.2, 0.22),
          (0.35, 0.62, 0.23),
          (0.8, 0.6, 0.2),
          (0.05, 0.75, 0.16),
          (0.55, 0.95, 0.18),
        ];
        for (final (x, y, radio) in piedras) {
          final c = Offset(x * s, y * s);
          canvas
            ..drawOval(
              Rect.fromCenter(
                  center: c, width: radio * s * 2.1, height: radio * s * 1.7),
              Paint()..color = const Color(0xFF9A958B),
            )
            ..drawOval(
              Rect.fromCenter(
                  center: c.translate(-radio * s * 0.3, -radio * s * 0.3),
                  width: radio * s * 0.7,
                  height: radio * s * 0.4),
              Paint()..color = const Color(0x55FFFFFF),
            );
        }
        // Una hoja atorada entre dos piedras: lo grande se queda aqui.
        canvas
          ..save()
          ..translate(0.44 * s, 0.33 * s)
          ..rotate(-0.5)
          ..drawOval(
            Rect.fromCenter(
                center: Offset.zero, width: 0.34 * s, height: 0.14 * s),
            Paint()..color = const Color(0xFF6A9A36),
          )
          ..drawLine(
            Offset(-0.17 * s, 0),
            Offset(0.17 * s, 0),
            Paint()
              ..strokeWidth = 0.012 * s
              ..color = const Color(0xFF3D5E1E),
          )
          ..restore()
          ..drawLine(
            Offset(0.58 * s, 0.44 * s),
            Offset(0.82 * s, 0.36 * s),
            Paint()
              ..strokeWidth = 0.025 * s
              ..strokeCap = StrokeCap.round
              ..color = const Color(0xFF6B4423),
          );
      case Capa.arena:
        canvas.drawRect(todo, Paint()..color = const Color(0xFFBFE3F5));
        final grano = Paint()..color = const Color(0xFFE0C58C);
        final borde = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.008 * s
          ..color = const Color(0xFFB89A5C);
        final radio = 0.055 * s;
        for (var fila = 0; fila * radio * 1.75 < s + radio; fila++) {
          for (var col = 0; col * radio * 2.1 < s + radio; col++) {
            final c = Offset(
              col * radio * 2.1 + (fila.isOdd ? radio * 1.05 : 0),
              fila * radio * 1.75,
            );
            final r = radio * (0.85 + azar.nextDouble() * 0.2);
            canvas
              ..drawCircle(c, r, grano)
              ..drawCircle(c, r, borde);
          }
        }
        // Barro atrapado en los huecos entre granitos.
        final barro = Paint()..color = const Color(0xFF6B4423);
        for (var i = 0; i < 14; i++) {
          canvas.drawCircle(
            Offset(azar.nextDouble() * s, azar.nextDouble() * s),
            0.018 * s,
            barro,
          );
        }
      case Capa.carbon:
        canvas.drawRect(todo, Paint()..color = const Color(0xFF2E2A27));
        final poro = Paint()..color = const Color(0xFF4F4943);
        final atrapado = Paint()..color = const Color(0xFFE0B44C);
        for (var i = 0; i < 70; i++) {
          final c = Offset(azar.nextDouble() * s, azar.nextDouble() * s);
          final r = (0.012 + azar.nextDouble() * 0.04) * s;
          canvas.drawCircle(c, r, poro);
          // Algunos huequitos ya tienen color pegado adentro.
          if (i % 4 == 0) {
            canvas.drawCircle(c, r * 0.5, atrapado);
          }
        }
      case Capa.tela:
        canvas.drawRect(todo, Paint()..color = const Color(0xFF9FB7C2));
        final hilo = Paint()
          ..strokeWidth = 0.07 * s
          ..color = const Color(0xFFF3EEE3);
        final sombra = Paint()
          ..strokeWidth = 0.07 * s
          ..color = const Color(0xFFDCD2BF);
        final paso = 0.11 * s;
        for (var y = paso / 2; y < s; y += paso) {
          canvas.drawLine(Offset(0, y), Offset(s, y), hilo);
        }
        // Tejido: el hilo vertical pasa por encima de uno y por debajo del
        // siguiente.
        var columna = 0;
        for (var x = paso / 2; x < s; x += paso) {
          var fila = 0;
          for (var y = 0.0; y < s; y += paso) {
            if ((fila + columna).isEven) {
              canvas.drawLine(Offset(x, y), Offset(x, y + paso), sombra);
            }
            fila++;
          }
          columna++;
        }
        final polvo = Paint()..color = const Color(0xFF1E1B18);
        for (var i = 0; i < 10; i++) {
          canvas.drawCircle(
            Offset(
              ((azar.nextInt(9) + 0.0) * paso) + paso,
              ((azar.nextInt(9) + 0.0) * paso) + paso,
            ),
            0.016 * s,
            polvo,
          );
        }
    }
  }

  @override
  bool shouldRepaint(_PintorLupa viejo) => viejo.capa != capa;
}

// --- Etapa 2: ¿quien la atrapa? ---------------------------------------------

typedef _Cosa = ({
  String nombre,
  String pregunta,
  Capa capa,
  String porque,
  String? emoji,
  IconData? icono,
  Color? color,
});

/// En el orden en que el agua las va soltando, de arriba abajo.
const List<_Cosa> _cosas = <_Cosa>[
  (
    nombre: 'Hojas',
    pregunta: '¿Qué capa ataja las hojas?',
    capa: Capa.piedras,
    porque: '¡Sí! Las hojas son grandes: las atajan las piedras.',
    emoji: '🍂',
    icono: null,
    color: null,
  ),
  (
    nombre: 'Bichitos',
    pregunta: '¿Qué capa ataja los bichitos?',
    capa: Capa.piedras,
    porque: '¡Sí! Los bichitos no caben entre las piedras.',
    emoji: '🐛',
    icono: null,
    color: null,
  ),
  (
    nombre: 'Barro',
    pregunta: '¿Qué capa ataja el barro?',
    capa: Capa.arena,
    porque: '¡Sí! El barro se queda entre los granitos de arena.',
    emoji: null,
    icono: Icons.water_drop,
    color: Color(0xFF7A5230),
  ),
  (
    nombre: 'Color café',
    pregunta: '¿Qué capa atrapa el color café del agua?',
    capa: Capa.carbon,
    porque: '¡Sí! El color se pega en los huequitos del carbón.',
    emoji: null,
    icono: Icons.local_drink,
    color: Color(0xFFC89B3C),
  ),
  (
    nombre: 'Mal olor',
    pregunta: '¿Qué capa atrapa el mal olor?',
    capa: Capa.carbon,
    porque: '¡Sí! El carbón también atrapa el mal olor.',
    emoji: '👃',
    icono: null,
    color: null,
  ),
  (
    nombre: 'Polvito negro',
    pregunta: '¿Qué capa ataja el polvito negro del carbón?',
    capa: Capa.tela,
    porque: '¡Sí! La tela ataja el polvito que suelta el carbón.',
    emoji: null,
    icono: Icons.grain,
    color: Color(0xFF1E1B18),
  ),
];

const Map<Capa, String> _pistas = <Capa, String>{
  Capa.piedras: 'Mmm, no. Pista: es algo grande. ¿Quién ataja lo grande?',
  Capa.arena: 'Mmm, no. Pista: busca la de los granitos.',
  Capa.carbon: 'Mmm, no. Pista: busca el de los huequitos.',
  Capa.tela: 'Mmm, no. Pista: busca la de los hilos.',
};

class EtapaAtrapa extends StatefulWidget {
  const EtapaAtrapa({super.key, required this.guia});

  final Guia guia;

  @override
  State<EtapaAtrapa> createState() => _EtapaAtrapaState();
}

class _EtapaAtrapaState extends State<EtapaAtrapa> {
  int _i = 0;
  int _errores = 0;
  bool _ocupado = true;
  bool _bien = false;

  _Cosa get _cosa => _cosas[_i];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final guia = widget.guia;
      await guia.narrar(
        'Ahora dime: ¿qué capa atrapa cada cosa?',
        animo: Animo.normal,
      );
      if (!mounted) {
        return;
      }
      setState(() => _ocupado = false);
      await guia.narrar(_cosa.pregunta);
    });
  }

  Future<void> _elegir(Capa capa) async {
    if (_ocupado) {
      return;
    }
    final guia = widget.guia;
    if (capa != _cosa.capa) {
      Sonidos.tocar(Sonido.error);
      setState(() => _errores++);
      await guia.narrar(
        _pistas[_cosa.capa]!,
        animo: Animo.triste,
        reaccion: Reaccion.sacudida,
      );
      return;
    }

    Sonidos.tocar(Sonido.acierto);
    setState(() {
      _ocupado = true;
      _bien = true;
    });
    await guia.narrar(
      _cosa.porque,
      animo: Animo.feliz,
      reaccion: Reaccion.salto,
      minimo: const Duration(milliseconds: 1800),
    );
    if (!mounted) {
      return;
    }
    if (_i == _cosas.length - 1) {
      await guia.narrar(
        '¡Muy bien! Ya sabes qué hace cada capa.',
        animo: Animo.feliz,
        reaccion: Reaccion.salto,
      );
      guia.listo(_errores);
      return;
    }
    setState(() {
      _i++;
      _bien = false;
      _ocupado = false;
    });
    await guia.narrar(_cosa.pregunta, animo: Animo.normal);
  }

  @override
  Widget build(BuildContext context) {
    final cosa = _cosa;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        children: <Widget>[
          Text(
            '${_i + 1} de ${_cosas.length}',
            style: const TextStyle(fontWeight: FontWeight.w800, color: tinta),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: TweenAnimationBuilder<double>(
              key: ValueKey<int>(_errores),
              tween: Tween<double>(begin: _errores == 0 ? 1 : 0, end: 1),
              duration: const Duration(milliseconds: 450),
              builder: (BuildContext context, double t, Widget? hijo) =>
                  Transform.translate(
                offset: Offset(sin(t * pi * 6) * 14 * (1 - t), 0),
                child: hijo,
              ),
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: _bien ? verde : const Color(0xFFE4DFD0),
                    width: _bien ? 4 : 1.5,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Flexible(
                      child: FittedBox(
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: cosa.emoji != null
                              ? Text(
                                  cosa.emoji!,
                                  style: const TextStyle(fontSize: 80),
                                )
                              : Icon(cosa.icono, size: 90, color: cosa.color),
                        ),
                      ),
                    ),
                    Text(
                      cosa.nombre,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: verdeOscuro,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _botones(
            (Capa capa) => BotonMaterial(
              pieza: (capa: capa, lavada: true),
              onTap: () => _elegir(capa),
            ),
          ),
        ],
      ),
    );
  }
}
