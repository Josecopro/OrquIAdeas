import 'package:flutter/material.dart';

import '../../../core/services/sonidos.dart';
import '../../../core/services/voice.dart';
import '../domain/reglas.dart';
import 'juegos_page.dart';

const Map<Capa, ({String nombre, Color color, IconData icono})> _material =
    <Capa, ({String nombre, Color color, IconData icono})>{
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

const Color _aguaSucia = Color(0xFF7A5230);
const Color _aguaLimpia = Color(0xFF8CCBEA);

Color _letraSobre(Color fondo) =>
    ThemeData.estimateBrightnessForColor(fondo) == Brightness.dark
        ? Colors.white
        : const Color(0xFF3A3531);

class FiltroPage extends StatefulWidget {
  const FiltroPage({super.key, required this.voz});

  final VoiceService voz;

  @override
  State<FiltroPage> createState() => _FiltroPageState();
}

class _FiltroPageState extends State<FiltroPage> {
  final List<Capa> _puestas = <Capa>[];
  bool _vertida = false;

  /// Los botones se barajan: en orden fijo, el nino que los toca de izquierda
  /// a derecha acierta o falla siempre igual, sin pensar.
  List<Capa> _botones = List<Capa>.of(Capa.values)..shuffle();

  bool get _lleno => _puestas.length == Capa.values.length;

  void _vaciar() {
    setState(() {
      _puestas.clear();
      _vertida = false;
      _botones = List<Capa>.of(Capa.values)..shuffle();
    });
  }

  Future<void> _resultado() async {
    // La hoja del resultado tapa el vaso: primero hay que alcanzar a ver de
    // que color salio el agua, que es lo que ensena el juego.
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (!mounted) {
      return;
    }
    final c = claridad(_puestas);
    final otraVez = await mostrarResultado(
      context,
      voz: widget.voz,
      estrellas: estrellas(c),
      titulo: c == 1 ? '¡Agua clara!' : 'El agua sale turbia',
      dato: c == 1
          ? 'Las piedras atajan la basura grande, la arena la pequeña, el '
              'carbón de cascarilla atrapa colores y olores, y la tela no '
              'deja salir el carbón.'
          : 'Pista: lo más grande va arriba y lo más fino abajo.',
      conAgua: true,
    );
    if (!mounted) {
      return;
    }
    if (otraVez) {
      _vaciar();
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PantallaDeJuego(
      titulo: 'Arma tu filtro',
      instruccion: 'Vamos a armar un filtro para limpiar el agua. Toca los '
          'materiales uno por uno: el primero que toques queda abajo. '
          'Cuando estén todos, toca Echar agua.',
      voz: widget.voz,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          children: <Widget>[
            const Text(
              'El primero que toques queda abajo.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: tinta,
              ),
            ),
            const SizedBox(height: 10),
            Expanded(child: _botella()),
            const SizedBox(height: 12),
            for (var fila = 0; fila < 2; fila++) ...<Widget>[
              Row(
                children: <Widget>[
                  for (var col = 0; col < 2; col++) ...<Widget>[
                    if (col == 1) const SizedBox(width: 10),
                    Expanded(child: _botonMaterial(_botones[fila * 2 + col])),
                  ],
                ],
              ),
              const SizedBox(height: 10),
            ],
            Row(
              children: <Widget>[
                if (_puestas.isNotEmpty && !_vertida) ...<Widget>[
                  SizedBox(
                    height: 56,
                    child: OutlinedButton(
                      onPressed: _vaciar,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: tinta,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text(
                        'Vaciar',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: BotonJuego(
                    texto: 'Echar agua',
                    icono: Icons.water_drop,
                    color: const Color(0xFF3B7EA1),
                    onPressed: _lleno && !_vertida
                        ? () {
                            Sonidos.tocar(Sonido.agua);
                            setState(() => _vertida = true);
                          }
                        : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _botonMaterial(Capa capa) {
    final material = _material[capa]!;
    final usado = _puestas.contains(capa);
    final letra = _letraSobre(material.color);
    return Opacity(
      opacity: usado ? 0.3 : 1,
      child: Material(
        color: material.color,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0x33000000)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: usado || _vertida
              ? null
              : () {
                  Sonidos.tocar(Sonido.toque);
                  setState(() => _puestas.add(capa));
                },
          child: SizedBox(
            height: 56,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(material.icono, color: letra),
                const SizedBox(width: 8),
                Text(
                  material.nombre,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: letra,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _botella() {
    return Column(
      children: <Widget>[
        Expanded(
          flex: 4,
          child: Container(
            width: 160,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: const Color(0x99FFFFFF),
              border: Border.all(color: const Color(0xFF9DB8C4), width: 3),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(6),
                bottom: Radius.circular(26),
              ),
            ),
            child: Column(
              children: <Widget>[
                // El agua sucia entra por arriba.
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  height: _vertida ? 22 : 0,
                  margin: const EdgeInsets.only(bottom: 3),
                  decoration: BoxDecoration(
                    color: _aguaSucia,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                // De arriba hacia abajo, al reves de como se llena.
                for (var i = Capa.values.length - 1; i >= 0; i--)
                  Expanded(child: _hueco(i)),
              ],
            ),
          ),
        ),
        // La boca de la botella, boca abajo.
        Container(
          width: 36,
          height: 12,
          decoration: const BoxDecoration(
            color: Color(0xFF9DB8C4),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(6)),
          ),
        ),
        SizedBox(
          height: 22,
          child: _vertida
              ? const Icon(Icons.water_drop, size: 18, color: _aguaLimpia)
              : null,
        ),
        Expanded(flex: 1, child: _vaso()),
      ],
    );
  }

  Widget _hueco(int posicion) {
    final puesto = posicion < _puestas.length ? _puestas[posicion] : null;
    final esElSiguiente = posicion == _puestas.length;

    if (puesto == null) {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: esElSiguiente ? acento : const Color(0xFFDCE5E8),
            width: esElSiguiente ? 2.5 : 1.5,
          ),
        ),
      );
    }

    final material = _material[puesto]!;
    final letra = _letraSobre(material.color);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        color: material.color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Center(
        child: FittedBox(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(material.icono, color: letra, size: 18),
              const SizedBox(width: 6),
              Text(
                material.nombre,
                style: TextStyle(fontWeight: FontWeight.w800, color: letra),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _vaso() {
    final color = Color.lerp(_aguaSucia, _aguaLimpia, claridad(_puestas))!;
    return Container(
      width: 110,
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
      decoration: const BoxDecoration(
        border: Border(
          left: BorderSide(color: Color(0xFF9DB8C4), width: 3),
          right: BorderSide(color: Color(0xFF9DB8C4), width: 3),
          bottom: BorderSide(color: Color(0xFF9DB8C4), width: 3),
        ),
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: _vertida ? 1 : 0),
        duration: Duration(milliseconds: _vertida ? 1800 : 200),
        onEnd: () {
          if (_vertida) {
            _resultado();
          }
        },
        builder: (BuildContext context, double lleno, Widget? _) => Align(
          alignment: Alignment.bottomCenter,
          child: FractionallySizedBox(
            heightFactor: lleno,
            widthFactor: 1,
            child: ColoredBox(color: color),
          ),
        ),
      ),
    );
  }
}
