import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/services/sonidos.dart';
import '../../../core/services/voice.dart';
import '../domain/reglas.dart';
import 'juegos_page.dart';

enum _Caneca { carbon, abono, reciclaje, peligroso }

// Emojis y no iconos de Material: un nino que no lee reconoce un banano, no
// una hoja estilizada.
const Map<_Caneca, ({String nombre, String emoji, Color color})> _canecas =
    <_Caneca, ({String nombre, String emoji, Color color})>{
  _Caneca.carbon: (nombre: 'Carbón', emoji: '🔥', color: Color(0xFF3A3531)),
  _Caneca.abono: (nombre: 'Abono', emoji: '🌱', color: Color(0xFF5E7F2A)),
  _Caneca.reciclaje: (
    nombre: 'Reciclaje',
    emoji: '♻️',
    color: Color(0xFF3B7EA1),
  ),
  _Caneca.peligroso: (
    nombre: 'Peligroso',
    emoji: '⚠️',
    color: Color(0xFFB03A2E),
  ),
};

typedef _Residuo = ({
  String nombre,
  String conArticulo,
  String emoji,
  _Caneca caneca,
  String porque,
});

const List<_Residuo> _residuos = <_Residuo>[
  (
    nombre: 'Cascarilla de café',
    conArticulo: 'la cascarilla de café',
    emoji: '☕',
    caneca: _Caneca.carbon,
    porque: 'La cascarilla seca se vuelve carbón para filtros.',
  ),
  (
    nombre: 'Tusa de maíz',
    conArticulo: 'la tusa de maíz',
    emoji: '🌽',
    caneca: _Caneca.carbon,
    porque: 'La tusa seca también se vuelve carbón.',
  ),
  (
    nombre: 'Pulpa de café',
    conArticulo: 'la pulpa de café',
    emoji: '🍒',
    caneca: _Caneca.abono,
    porque: 'Con la pulpa, las lombrices hacen abono.',
  ),
  (
    nombre: 'Cáscara de plátano',
    conArticulo: 'la cáscara de plátano',
    emoji: '🍌',
    caneca: _Caneca.abono,
    porque: 'Las cáscaras se pudren y alimentan la tierra.',
  ),
  (
    nombre: 'Botella plástica',
    conArticulo: 'la botella plástica',
    emoji: '🥤',
    caneca: _Caneca.reciclaje,
    porque: 'El plástico no se pudre: se lava y se recicla.',
  ),
  (
    nombre: 'Lata',
    conArticulo: 'la lata',
    emoji: '🥫',
    caneca: _Caneca.reciclaje,
    porque: 'La lata se funde y se vuelve a usar.',
  ),
  (
    nombre: 'Pila',
    conArticulo: 'la pila',
    emoji: '🔋',
    caneca: _Caneca.peligroso,
    porque: 'Tiene químicos que dañan el agua. Va a un punto de recolección.',
  ),
  (
    nombre: 'Envase de veneno',
    conArticulo: 'el envase de veneno',
    emoji: '☠️',
    caneca: _Caneca.peligroso,
    porque: 'Nunca lo toques. Un adulto lo lava tres veces y lo devuelve.',
  ),
];

class ResiduosPage extends StatefulWidget {
  const ResiduosPage({super.key, required this.voz});

  final VoiceService voz;

  @override
  State<ResiduosPage> createState() => _ResiduosPageState();
}

class _ResiduosPageState extends State<ResiduosPage> {
  List<_Residuo> _ronda = List<_Residuo>.of(_residuos)..shuffle();
  int _i = 0;
  int _errores = 0;

  /// Sube con cada error: cambia la llave de la animacion y la tarjeta tiembla.
  int _sacudidas = 0;

  /// Mientras suena el porque de un acierto: un segundo toque saltaria un
  /// residuo sin que el nino lo viera.
  bool _ocupado = false;
  bool _bien = false;
  String? _mensaje;

  _Residuo get _actual => _ronda[_i];

  String get _pregunta => '¿Dónde va ${_actual.conArticulo}?';

  Future<void> _elegir(_Caneca caneca) async {
    if (_ocupado) {
      return;
    }
    if (caneca != _actual.caneca) {
      Sonidos.tocar(Sonido.error);
      setState(() {
        _errores++;
        _sacudidas++;
        _mensaje = 'Ahí no. ¡Prueba otra caneca!';
      });
      unawaited(widget.voz.leer(_mensaje!));
      return;
    }

    Sonidos.tocar(Sonido.acierto);
    setState(() {
      _ocupado = true;
      _bien = true;
      _mensaje = _actual.porque;
    });
    // Lo que dure lo mas largo: sin voz en el telefono, la palomita igual se
    // alcanza a ver. Si la voz falla, el juego sigue: sin el catchError el
    // nino se queda para siempre en el mismo residuo.
    await Future.wait(<Future<void>>[
      widget.voz.leer(_actual.porque).catchError((Object _) {}),
      Future<void>.delayed(const Duration(milliseconds: 1500)),
    ]);
    if (!mounted) {
      return;
    }
    if (_i == _ronda.length - 1) {
      await _resultado();
      return;
    }
    setState(() {
      _i++;
      _ocupado = false;
      _bien = false;
      _mensaje = null;
    });
    unawaited(widget.voz.leer(_pregunta));
  }

  Future<void> _resultado() async {
    final otraVez = await mostrarResultado(
      context,
      voz: widget.voz,
      estrellas: estrellas(1 - min(_errores, _ronda.length) / _ronda.length),
      titulo: '¡Finca ordenada!',
      dato: 'Casi nada es basura: la cascarilla se vuelve carbón, la pulpa '
          'se vuelve abono y el plástico se recicla. Lo peligroso lo recoge '
          'un adulto.',
    );
    if (!mounted) {
      return;
    }
    if (!otraVez) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _ronda = List<_Residuo>.of(_residuos)..shuffle();
      _i = 0;
      _errores = 0;
      _sacudidas = 0;
      _ocupado = false;
      _bien = false;
      _mensaje = null;
    });
    unawaited(widget.voz.leer(_pregunta));
  }

  @override
  Widget build(BuildContext context) {
    return PantallaDeJuego(
      titulo: '¿A dónde va?',
      // Se arma con el residuo de turno: "Escuchar otra vez" repite la
      // pregunta que el nino tiene en pantalla, no la del primero.
      instruccion: 'Ayuda a ordenar la finca: toca la caneca donde va cada '
          'cosa. $_pregunta',
      voz: widget.voz,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          children: <Widget>[
            Text(
              '${_i + 1} de ${_ronda.length}',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: tinta,
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: TweenAnimationBuilder<double>(
                key: ValueKey<int>(_sacudidas),
                tween: Tween<double>(begin: _sacudidas == 0 ? 1 : 0, end: 1),
                duration: const Duration(milliseconds: 450),
                builder: (BuildContext context, double t, Widget? child) =>
                    Transform.translate(
                  offset: Offset(sin(t * pi * 6) * 14 * (1 - t), 0),
                  child: child,
                ),
                child: _tarjeta(),
              ),
            ),
            const SizedBox(height: 14),
            for (var fila = 0; fila < 2; fila++) ...<Widget>[
              if (fila == 1) const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  for (var col = 0; col < 2; col++) ...<Widget>[
                    if (col == 1) const SizedBox(width: 10),
                    Expanded(
                      child: _boton(_Caneca.values[fila * 2 + col]),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _tarjeta() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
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
              child: Text(_actual.emoji, style: const TextStyle(fontSize: 88)),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _actual.nombre,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: verdeOscuro,
            ),
          ),
          if (_mensaje != null) ...<Widget>[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  _bien ? Icons.check_circle : Icons.cancel,
                  color: _bien ? verde : const Color(0xFFB03A2E),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    _mensaje!,
                    style: const TextStyle(
                      fontSize: 15,
                      color: tinta,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _boton(_Caneca caneca) {
    final datos = _canecas[caneca]!;
    return Material(
      color: datos.color,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _elegir(caneca),
        child: SizedBox(
          height: 88,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(datos.emoji, style: const TextStyle(fontSize: 30)),
              const SizedBox(height: 4),
              Text(
                datos.nombre,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
