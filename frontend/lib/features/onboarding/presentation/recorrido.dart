import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/services/voice.dart';

const Color _verde = Color(0xFF2B6F4C);
const Color _verdeOscuro = Color(0xFF184734);
const Color _acento = Color(0xFFCB8C44);
const Color _tinta = Color(0xFF5C5748);

/// Una parada del recorrido. Sin [foco] la tarjeta sale en el centro.
class Paso {
  const Paso({
    this.foco,
    required this.titulo,
    required this.texto,
    this.icono,
  });

  final GlobalKey? foco;
  final String titulo;
  final String texto;

  /// Para lo que no esta en pantalla todavia, como el parlante de una
  /// respuesta: se dibuja en la tarjeta.
  final IconData? icono;
}

/// La guia de inicio encima de la pantalla real: oscurece todo y deja
/// iluminado, en un circulo, el control del que se esta hablando.
///
/// Un paso cuyo [Paso.foco] no esta dibujado (un telefono sin microfono, un
/// chat que ya tiene mensajes) se salta solo.
class Recorrido extends StatefulWidget {
  const Recorrido({
    super.key,
    required this.pasos,
    required this.voz,
    required this.alTerminar,
  });

  final List<Paso> pasos;

  /// Cada paso se lee en voz alta: el usuario puede no leer comodo.
  final VoiceService voz;
  final VoidCallback alTerminar;

  @override
  State<Recorrido> createState() => _RecorridoState();
}

class _RecorridoState extends State<Recorrido>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulso = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );
  int _i = -1;
  Rect? _hueco;

  @override
  void initState() {
    super.initState();
    // Los controles se miden despues del primer cuadro: antes no tienen
    // tamano.
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_ir(0)));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulso.stop();
    } else if (!_pulso.isAnimating) {
      unawaited(_pulso.repeat());
    }
  }

  @override
  void dispose() {
    _pulso.dispose();
    super.dispose();
  }

  // ponytail: se mide al entrar a cada paso. Si se gira el telefono a la
  // mitad, el circulo queda corrido hasta el siguiente paso.
  Rect? _medir(GlobalKey foco) {
    final suyo = foco.currentContext?.findRenderObject();
    final mio = context.findRenderObject();
    if (suyo is! RenderBox || !suyo.hasSize || mio is! RenderBox) {
      return null;
    }
    return mio.globalToLocal(suyo.localToGlobal(Offset.zero)) & suyo.size;
  }

  Future<void> _ir(int desde) async {
    for (var i = desde; i < widget.pasos.length; i++) {
      final foco = widget.pasos[i].foco;
      final donde = foco?.currentContext;
      if (donde != null) {
        // En un telefono bajito el control puede estar debajo del borde (la
        // tarjeta de juegos): se trae a la vista antes de medirlo.
        await Scrollable.ensureVisible(
          donde,
          alignment: 0.5,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 250),
        );
        // La posicion nueva existe recien despues del siguiente cuadro.
        await WidgetsBinding.instance.endOfFrame;
      }
      if (!mounted) {
        return;
      }
      final hueco = foco == null ? null : _medir(foco);
      if (foco != null && hueco == null) {
        continue;
      }
      setState(() {
        _i = i;
        _hueco = hueco;
      });
      final paso = widget.pasos[i];
      // Sin voz en el telefono la guia sigue: la tarjeta ya lo dice.
      unawaited(
        widget.voz
            .leer('${paso.titulo}. ${paso.texto}')
            .catchError((Object _) {}),
      );
      return;
    }
    _terminar();
  }

  void _terminar() {
    unawaited(widget.voz.callar().catchError((Object _) {}));
    widget.alTerminar();
  }

  bool get _esUltimo {
    for (var i = _i + 1; i < widget.pasos.length; i++) {
      final foco = widget.pasos[i].foco;
      if (foco == null || _medir(foco) != null) {
        return false;
      }
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final quieto = MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints limites) {
        return Stack(
          children: <Widget>[
            // Se come los toques: a la mitad de la guia no se manda nada.
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {},
                child: TweenAnimationBuilder<Rect?>(
                  // Sin foco, un hueco vacio en el centro: el circulo se
                  // cierra ahi en vez de desaparecer de golpe.
                  tween: RectTween(
                    end: _hueco ??
                        Rect.fromCenter(
                          center: limites.biggest.center(Offset.zero),
                          width: 0,
                          height: 0,
                        ),
                  ),
                  duration: quieto
                      ? Duration.zero
                      : const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  builder: (BuildContext context, Rect? hueco, _) =>
                      CustomPaint(painter: _Velo(hueco, _pulso)),
                ),
              ),
            ),
            if (_i >= 0) _tarjeta(limites.biggest),
          ],
        );
      },
    );
  }

  Widget _tarjeta(Size pantalla) {
    final paso = widget.pasos[_i];
    final tarjeta = _Tarjeta(
      paso: paso,
      indice: _i,
      total: widget.pasos.length,
      ultimo: _esUltimo,
      alSaltar: _terminar,
      alSeguir: () => unawaited(_ir(_i + 1)),
    );
    final hueco = _hueco?.inflate(_Velo.margen);
    if (hueco == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(width: double.infinity, child: tarjeta),
        ),
      );
    }
    // Del lado donde haya mas espacio, para no tapar lo que se senala.
    return hueco.top > pantalla.height - hueco.bottom
        ? Positioned(
            left: 16,
            right: 16,
            bottom: pantalla.height - hueco.top + 16,
            child: tarjeta,
          )
        : Positioned(
            left: 16,
            right: 16,
            top: hueco.bottom + 16,
            child: tarjeta,
          );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({
    required this.paso,
    required this.indice,
    required this.total,
    required this.ultimo,
    required this.alSaltar,
    required this.alSeguir,
  });

  final Paso paso;
  final int indice;
  final int total;
  final bool ultimo;
  final VoidCallback alSaltar;
  final VoidCallback alSeguir;

  @override
  Widget build(BuildContext context) {
    final icono = paso.icono;
    return Semantics(
      liveRegion: true,
      child: Material(
        color: Colors.white,
        elevation: 6,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 14, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (icono != null) ...<Widget>[
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: const BoxDecoration(
                      color: Color(0xFFE7F1EA),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icono, color: _verde, size: 28),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              Text(
                paso.titulo,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: _verdeOscuro,
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(
                  paso.texto,
                  style: const TextStyle(
                    fontSize: 15,
                    color: _tinta,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  for (var i = 0; i < total; i++)
                    Container(
                      margin: const EdgeInsets.only(right: 4),
                      width: i == indice ? 14 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: i == indice ? _verde : const Color(0xFFCFD9CF),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              // Wrap y no Row: con la letra grande del telefono, los botones
              // bajan de renglon en vez de salirse de la tarjeta.
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 4,
                children: <Widget>[
                  if (!ultimo)
                    TextButton(
                      onPressed: alSaltar,
                      style: TextButton.styleFrom(
                        foregroundColor: _tinta,
                        minimumSize: const Size(48, 48),
                      ),
                      child: const Text(
                        'Saltar',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  FilledButton(
                    onPressed: alSeguir,
                    style: FilledButton.styleFrom(
                      backgroundColor: _verde,
                      minimumSize: const Size(48, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      ultimo ? '¡Empezar!' : 'Siguiente',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// El fondo oscuro con el hueco. El hueco es el control inflado [margen], con
/// esquinas de la mitad del lado corto: un boton queda en un circulo y el
/// campo de texto en una pildora.
class _Velo extends CustomPainter {
  _Velo(this.hueco, this.pulso) : super(repaint: pulso);

  static const double margen = 8;

  final Rect? hueco;
  final Animation<double> pulso;

  RRect _redondo(Rect r) =>
      RRect.fromRectAndRadius(r, Radius.circular(r.shortestSide / 2));

  @override
  void paint(Canvas canvas, Size size) {
    final velo = Path()..addRect(Offset.zero & size);
    final pintura = Paint()..color = const Color(0xB3141A16);
    final r = hueco;
    if (r == null || r.isEmpty) {
      canvas.drawPath(velo, pintura);
      return;
    }
    velo
      ..addRRect(_redondo(r.inflate(margen)))
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(velo, pintura);
    final p = pulso.value;
    canvas.drawRRect(
      _redondo(r.inflate(margen + 2 + 8 * p)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = _acento.withValues(alpha: 1 - p),
    );
    canvas.drawRRect(
      _redondo(r.inflate(margen)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = _acento,
    );
  }

  @override
  bool shouldRepaint(_Velo viejo) => viejo.hueco != hueco;
}
