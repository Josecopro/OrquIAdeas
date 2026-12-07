import 'dart:math';

import 'package:flutter/material.dart';

import '../../domain/filtro.dart';
import '../juegos_page.dart';

typedef DatosMaterial = ({String nombre, Color color, IconData icono});

const Map<Capa, DatosMaterial> materiales = <Capa, DatosMaterial>{
  Capa.piedras: (
    nombre: 'Piedras',
    color: Color(0xFF8F8A80),
    icono: Icons.landscape,
  ),
  Capa.arena: (nombre: 'Arena', color: Color(0xFFE0C58C), icono: Icons.grain),
  Capa.carbon: (
    nombre: 'Carbón',
    color: Color(0xFF2E2A27),
    icono: Icons.hexagon,
  ),
  Capa.tela: (nombre: 'Tela', color: Color(0xFFF3EEE3), icono: Icons.checkroom),
};

const Color aguaSucia = Color(0xFF7A5230);
const Color aguaLimpia = Color(0xFF8CCBEA);
const Color _vidrio = Color(0xFF9DB8C4);

Color letraSobre(Color fondo) =>
    ThemeData.estimateBrightnessForColor(fondo) == Brightness.dark
        ? Colors.white
        : const Color(0xFF3A3531);

/// El color del agua que cae al vaso segun lo que todavia trae.
Color colorDeAgua(Suciedad sale) {
  var color = aguaLimpia;
  if (sale.color) {
    color = Color.lerp(color, const Color(0xFFC89B3C), 0.7)!;
  }
  if (sale.barro) {
    color = Color.lerp(color, aguaSucia, 0.75)!;
  }
  if (sale.polvo) {
    color = Color.lerp(color, const Color(0xFF55575A), 0.55)!;
  }
  return color;
}

/// Lo que se ve dibujado en una capa: lo que atajo, o como se dano.
enum Adorno { hojas, barro, color, polvo, lleno, rota }

/// Un adorno y cuanto hay de el, de 0 a 1: al lavar las piedras, las hojas
/// se van yendo de a poco.
typedef Huella = ({Adorno tipo, double cantidad});

/// Un boton grande de material. En la ronda de la finca el mismo material
/// viene lavado o sin lavar, y el sin lavar se ve manchado.
class BotonMaterial extends StatelessWidget {
  const BotonMaterial({
    super.key,
    required this.pieza,
    required this.onTap,
    this.etiqueta,
    this.apagado = false,
    this.brilla = false,
    this.visto = false,
    this.alto = 56,
  });

  final Pieza pieza;
  final VoidCallback? onTap;
  final String? etiqueta;
  final bool apagado;

  /// La pista despues de dos intentos: este es el que sigue.
  final bool brilla;

  /// En la lupa: ya lo miro.
  final bool visto;
  final double alto;

  @override
  Widget build(BuildContext context) {
    final datos = materiales[pieza.capa]!;
    final letra = letraSobre(datos.color);
    return Semantics(
      button: true,
      enabled: !apagado,
      child: Opacity(
        opacity: apagado ? 0.3 : 1,
        child: Material(
          color: datos.color,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: brilla
                ? const BorderSide(color: acento, width: 4)
                : const BorderSide(color: Color(0x33000000)),
          ),
          elevation: brilla ? 6 : 0,
          shadowColor: acento,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: apagado ? null : onTap,
            child: SizedBox(
              height: alto,
              child: Stack(
                children: <Widget>[
                  if (!pieza.lavada)
                    const Positioned.fill(
                      child: CustomPaint(painter: _Pintitas()),
                    ),
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(datos.icono, color: letra, size: 20),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              etiqueta ?? datos.nombre,
                              maxLines: 2,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: letra,
                                height: 1.1,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (visto)
                    const Positioned(
                      top: 4,
                      right: 4,
                      child: Icon(Icons.check_circle, color: verde, size: 20),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Manchas de tierra de los materiales sin lavar.
class _Pintitas extends CustomPainter {
  const _Pintitas();

  @override
  void paint(Canvas canvas, Size size) {
    final azar = Random(4);
    final pintura = Paint()..color = const Color(0xAA6B4423);
    for (var i = 0; i < 22; i++) {
      canvas.drawCircle(
        Offset(azar.nextDouble() * size.width, azar.nextDouble() * size.height),
        1.5 + azar.nextDouble() * 2.5,
        pintura,
      );
    }
  }

  @override
  bool shouldRepaint(_Pintitas viejo) => false;
}

/// La botella del filtro, boca abajo, con el vaso debajo.
class Botella extends StatefulWidget {
  const Botella({
    super.key,
    required this.puestas,
    this.huellas = const <int, Huella>{},
    this.resaltada,
    this.siguiente,
    this.entrando = false,
    this.vaso = 0,
    this.colorVaso = aguaLimpia,
    this.motasVaso = false,
    this.goteo = false,
    this.olor = false,
    this.onTocarCapa,
  });

  /// De abajo hacia arriba.
  final List<Pieza> puestas;

  /// Lo que se ve en cada capa, por posicion desde abajo.
  final Map<int, Huella> huellas;

  /// La capa por la que va el agua.
  final int? resaltada;

  /// El hueco que se llena con el proximo toque.
  final int? siguiente;

  /// El agua sucia entrando por arriba.
  final bool entrando;

  /// Cuanto se ha llenado el vaso, de 0 a 1.
  final double vaso;
  final Color colorVaso;

  /// Puntitos negros en el vaso: la tela rota.
  final bool motasVaso;

  /// El agua sale gota a gota: las piedras tapadas.
  final bool goteo;

  /// Rayitas de mal olor sobre el vaso: el carbon lleno.
  final bool olor;
  final ValueChanged<int>? onTocarCapa;

  @override
  State<Botella> createState() => _BotellaState();
}

class _BotellaState extends State<Botella> with SingleTickerProviderStateMixin {
  // Solo corre cuando hay algo que mover (la gota lenta o el olor): una
  // botella quieta no gasta bateria.
  late final AnimationController _ciclo = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ajustarCiclo();
  }

  @override
  void didUpdateWidget(Botella vieja) {
    super.didUpdateWidget(vieja);
    _ajustarCiclo();
  }

  void _ajustarCiclo() {
    final quieta = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final mover = (widget.goteo || widget.olor) && !quieta;
    if (mover && !_ciclo.isAnimating) {
      _ciclo.repeat();
    } else if (!mover && _ciclo.isAnimating) {
      _ciclo.stop();
    }
  }

  @override
  void dispose() {
    _ciclo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Expanded(
          flex: 4,
          child: Container(
            width: 170,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: const Color(0x99FFFFFF),
              border: Border.all(color: _vidrio, width: 3),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(6),
                bottom: Radius.circular(26),
              ),
            ),
            child: Column(
              children: <Widget>[
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  height: widget.entrando ? 18 : 0,
                  margin: const EdgeInsets.only(bottom: 3),
                  decoration: BoxDecoration(
                    color: aguaSucia,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                // De arriba hacia abajo, al reves de como se llena.
                for (var i = Capa.values.length - 1; i >= 0; i--)
                  Expanded(child: _capa(i)),
              ],
            ),
          ),
        ),
        Container(
          width: 36,
          height: 10,
          decoration: const BoxDecoration(
            color: _vidrio,
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(6)),
          ),
        ),
        SizedBox(
          height: 20,
          width: 40,
          child: widget.goteo
              ? AnimatedBuilder(
                  animation: _ciclo,
                  builder: (BuildContext context, Widget? _) => Align(
                    alignment: Alignment(0, -1 + 2 * _ciclo.value),
                    child: Icon(
                      Icons.water_drop,
                      size: 12,
                      color: widget.colorVaso,
                    ),
                  ),
                )
              : widget.vaso > 0
                  ? Icon(Icons.water_drop, size: 16, color: widget.colorVaso)
                  : null,
        ),
        Expanded(flex: 1, child: _vaso()),
      ],
    );
  }

  Widget _capa(int posicion) {
    final pieza =
        posicion < widget.puestas.length ? widget.puestas[posicion] : null;

    if (pieza == null) {
      final esLaSiguiente = posicion == widget.siguiente;
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: esLaSiguiente ? acento : const Color(0xFFDCE5E8),
            width: esLaSiguiente ? 2.5 : 1.5,
          ),
        ),
      );
    }

    final datos = materiales[pieza.capa]!;
    final letra = letraSobre(datos.color);
    final resaltada = posicion == widget.resaltada;
    final huella = widget.huellas[posicion];
    final etiqueta = pieza.lavada ? datos.nombre : '${datos.nombre} sin lavar';

    final capa = AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      margin: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        color: datos.color,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: resaltada ? const Color(0xFF3B7EA1) : Colors.transparent,
          width: 3,
        ),
        boxShadow: resaltada
            ? const <BoxShadow>[
                BoxShadow(color: Color(0x993B7EA1), blurRadius: 10),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Stack(
          children: <Widget>[
            if (!pieza.lavada)
              const Positioned.fill(child: CustomPaint(painter: _Pintitas())),
            if (huella != null)
              Positioned.fill(
                child: CustomPaint(
                  painter: _PintorHuella(huella, posicion, pieza.capa),
                ),
              ),
            Center(
              child: FittedBox(
                // Un fondo del color del material detras del nombre: sin el,
                // las hojas o el roto dibujados encima lo tapan.
                child: Container(
                  margin: const EdgeInsets.all(2),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: datos.color.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(datos.icono, color: letra, size: 18),
                      const SizedBox(width: 6),
                      Text(
                        etiqueta,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: letra,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final tocar = widget.onTocarCapa;
    if (tocar == null) {
      return capa;
    }
    return Semantics(
      button: true,
      label: datos.nombre,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => tocar(posicion),
        child: capa,
      ),
    );
  }

  Widget _vaso() {
    return Container(
      width: 110,
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
      decoration: const BoxDecoration(
        border: Border(
          left: BorderSide(color: _vidrio, width: 3),
          right: BorderSide(color: _vidrio, width: 3),
          bottom: BorderSide(color: _vidrio, width: 3),
        ),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned.fill(
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: widget.vaso),
              duration: Duration(milliseconds: widget.vaso > 0 ? 1400 : 200),
              builder: (BuildContext context, double lleno, Widget? _) => Align(
                alignment: Alignment.bottomCenter,
                child: FractionallySizedBox(
                  heightFactor: lleno,
                  widthFactor: 1,
                  child: TweenAnimationBuilder<Color?>(
                    tween: ColorTween(end: widget.colorVaso),
                    duration: const Duration(milliseconds: 600),
                    builder: (BuildContext context, Color? color, Widget? _) =>
                        CustomPaint(
                      painter: _PintorVaso(
                        color ?? widget.colorVaso,
                        widget.motasVaso,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (widget.olor)
            Positioned(
              left: 0,
              right: 0,
              top: -30,
              height: 30,
              child: AnimatedBuilder(
                animation: _ciclo,
                builder: (BuildContext context, Widget? _) => CustomPaint(
                  painter: _PintorOlor(_ciclo.value),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PintorVaso extends CustomPainter {
  const _PintorVaso(this.color, this.motas);

  final Color color;
  final bool motas;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = color);
    if (!motas) {
      return;
    }
    final azar = Random(9);
    final negro = Paint()..color = const Color(0xFF1E1B18);
    for (var i = 0; i < 16; i++) {
      canvas.drawCircle(
        Offset(azar.nextDouble() * size.width, azar.nextDouble() * size.height),
        1 + azar.nextDouble() * 1.5,
        negro,
      );
    }
  }

  @override
  bool shouldRepaint(_PintorVaso viejo) =>
      viejo.color != color || viejo.motas != motas;
}

/// Tres rayitas verdes ondulando: el dibujo de siempre para "huele feo".
class _PintorOlor extends CustomPainter {
  const _PintorOlor(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final pintura = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF6B8E23);
    for (var i = 0; i < 3; i++) {
      final x = size.width * (0.25 + i * 0.25);
      final camino = Path()..moveTo(x, size.height);
      for (var y = size.height; y >= 0; y -= 2) {
        camino.lineTo(
          x + 4 * sin(y / 5 + t * 2 * pi + i),
          y,
        );
      }
      canvas.drawPath(camino, pintura);
    }
  }

  @override
  bool shouldRepaint(_PintorOlor viejo) => viejo.t != t;
}

/// Lo que quedo atajado en una capa, dibujado encima del material.
class _PintorHuella extends CustomPainter {
  const _PintorHuella(this.huella, this.semilla, this.capa);

  final Huella huella;
  final int semilla;
  final Capa capa;

  @override
  void paint(Canvas canvas, Size size) {
    final azar = Random(semilla * 31 + huella.tipo.index);
    Offset punto() =>
        Offset(azar.nextDouble() * size.width, azar.nextDouble() * size.height);

    switch (huella.tipo) {
      case Adorno.hojas:
        final hoja = Paint()..color = const Color(0xFF5E8C31);
        final vena = Paint()
          ..color = const Color(0xFF3D5E1E)
          ..strokeWidth = 1;
        for (var i = 0; i < (8 * huella.cantidad).round(); i++) {
          final centro = punto();
          canvas
            ..save()
            ..translate(centro.dx, centro.dy)
            ..rotate(azar.nextDouble() * pi)
            ..drawOval(
              Rect.fromCenter(center: Offset.zero, width: 16, height: 7),
              hoja,
            )
            ..drawLine(const Offset(-7, 0), const Offset(7, 0), vena)
            ..restore();
        }
      case Adorno.barro:
        final barro = Paint()..color = const Color(0xFF6B4423);
        for (var i = 0; i < (14 * huella.cantidad).round(); i++) {
          canvas.drawCircle(punto(), 2 + azar.nextDouble() * 2.5, barro);
        }
      case Adorno.color:
      case Adorno.lleno:
        // El carbon se ve igual por fuera: lo que cambia es que tiene los
        // huequitos llenos de color.
        final lleno = huella.tipo == Adorno.lleno;
        canvas.drawRect(
          Offset.zero & size,
          Paint()
            ..color = const Color(0xFFC89B3C)
                .withValues(alpha: (lleno ? 0.45 : 0.2) * huella.cantidad),
        );
        final gotas = Paint()..color = const Color(0xFFE0B44C);
        for (var i = 0;
            i < ((lleno ? 20 : 10) * huella.cantidad).round();
            i++) {
          canvas.drawCircle(punto(), 1.5 + azar.nextDouble() * 1.5, gotas);
        }
      case Adorno.polvo:
        final polvo = Paint()..color = const Color(0xFF1E1B18);
        for (var i = 0; i < (20 * huella.cantidad).round(); i++) {
          canvas.drawCircle(punto(), 0.8 + azar.nextDouble() * 1.2, polvo);
        }
      case Adorno.rota:
        if (huella.cantidad <= 0) {
          return;
        }
        // Un roto con bordes de hilachas, al lado del nombre para que se
        // vean los dos.
        final centro = Offset(size.width * 0.8, size.height / 2);
        final roto = Path();
        for (var i = 0; i < 12; i++) {
          final angulo = i * pi / 6;
          final radio = (i.isEven ? 16.0 : 10.0) * huella.cantidad;
          final p = centro +
              Offset(cos(angulo) * radio * 1.4, sin(angulo) * radio * 0.6);
          if (i == 0) {
            roto.moveTo(p.dx, p.dy);
          } else {
            roto.lineTo(p.dx, p.dy);
          }
        }
        canvas.drawPath(
            roto..close(), Paint()..color = const Color(0xFF5B7A8A));
    }
  }

  @override
  bool shouldRepaint(_PintorHuella viejo) =>
      viejo.huella != huella || viejo.capa != capa;
}
