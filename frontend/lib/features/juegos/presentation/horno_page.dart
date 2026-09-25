import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/services/sonidos.dart';
import '../../../core/services/voice.dart';
import '../domain/reglas.dart';
import 'juegos_page.dart';
import 'zona_de_toque.dart';

const Color _cascarilla = Color(0xFFC89B5E);
const Color _carbon = Color(0xFF1E1B18);
const Color _ceniza = Color(0xFFBDBDBD);

class HornoPage extends StatefulWidget {
  const HornoPage({super.key, required this.voz});

  final VoiceService voz;

  @override
  State<HornoPage> createState() => _HornoPageState();
}

class _HornoPageState extends State<HornoPage>
    with SingleTickerProviderStateMixin {
  // Se crea en initState y no perezoso: si la pantalla se cierra sin
  // haberlo usado, crearlo en dispose es ilegal.
  late final Ticker _ticker;
  Horno _horno = Horno();
  Duration _antes = Duration.zero;

  /// El horno no arranca solo: mientras suena la instruccion el aire ya
  /// estaria subiendo, y el nino perderia antes de entender el juego.
  bool _prendido = false;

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

  void _prender() {
    Sonidos.tocar(Sonido.fuego);
    _antes = Duration.zero;
    _ticker.start();
    setState(() => _prendido = true);
  }

  void _tick(Duration ahora) {
    // Tope de 0.1 s: si el telefono se traba o la app vuelve del fondo, un
    // salto grande quemaria la cascarilla sin que el nino hiciera nada.
    final segundos = min((ahora - _antes).inMicroseconds / 1e6, 0.1);
    _antes = ahora;
    final rafagas = _horno.rafagas;
    setState(() => _horno.avanzar(segundos));
    if (_horno.rafagas != rafagas) {
      Sonidos.tocar(Sonido.viento);
    }
    if (_horno.estado != EstadoHorno.cocinando) {
      _ticker.stop();
      _resultado();
    }
  }

  Future<void> _resultado() async {
    final gano = _horno.estado == EstadoHorno.carbon;
    final otraVez = await mostrarResultado(
      context,
      voz: widget.voz,
      estrellas: gano ? 3 : 0,
      titulo: gano ? '¡Carbón listo!' : '¡Se volvió ceniza!',
      dato: gano
          ? 'Cuando la cascarilla se cocina casi sin aire no se quema: se '
              'vuelve carbón. Eso se llama pirólisis.'
          : 'Entró mucho aire y la cascarilla se quemó. La ceniza no limpia '
              'el agua. ¡Intenta otra vez!',
    );
    if (!mounted) {
      return;
    }
    if (otraVez) {
      setState(() {
        _horno = Horno();
        _prendido = false;
      });
    } else {
      Navigator.of(context).pop();
    }
  }

  void _tapar() {
    if (_prendido) {
      Sonidos.tocar(Sonido.toque);
      setState(_horno.tapar);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PantallaDeJuego(
      titulo: 'Horno de biochar',
      instruccion: 'Vamos a volver carbón la cascarilla. Prende el horno y '
          'toca la pantalla muchas veces para que no entre aire. Si la barra '
          'del aire llega arriba, la cascarilla se quema y queda ceniza.',
      voz: widget.voz,
      // Con el horno prendido, toda la pantalla tapa: un nino que falla el
      // boton por un dedo no deberia quemar la cascarilla.
      child: ZonaDeToque(
        activa: _prendido && _horno.estado == EstadoHorno.cocinando,
        estilo: EstiloToque.estrellas,
        alTocar: _tapar,
        etiqueta: 'Tapar el horno',
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            children: <Widget>[
              const Text(
                'Toca la pantalla para que no entre aire.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: tinta,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Row(
                  children: <Widget>[
                    Expanded(child: _dibujoHorno()),
                    const SizedBox(width: 12),
                    _medidorAire(),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  const Text(
                    'Carbón',
                    style: TextStyle(fontWeight: FontWeight.w800, color: tinta),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: _horno.progreso,
                        minHeight: 14,
                        color: _carbon,
                        backgroundColor: const Color(0xFFE4DFD0),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _prendido
                  ? BotonJuego(
                      texto: '¡Toca en cualquier parte!',
                      icono: Icons.touch_app,
                      onPressed: _tapar,
                    )
                  : BotonJuego(
                      texto: 'Prender el horno',
                      icono: Icons.local_fire_department,
                      color: acento,
                      onPressed: _prender,
                    ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dibujoHorno() {
    final contenido = _horno.estado == EstadoHorno.ceniza
        ? _ceniza
        : Color.lerp(_cascarilla, _carbon, _horno.progreso)!;
    // El fuego titila con el reloj del ticker: sin eso parece una foto.
    final llama = _prendido ? 52 + 8 * sin(_antes.inMilliseconds / 90) : 0.0;

    return Column(
      children: <Widget>[
        // La tapa.
        Container(
          width: 190,
          height: 20,
          decoration: BoxDecoration(
            color: const Color(0xFF4A4541),
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        const SizedBox(height: 3),
        Expanded(
          child: Container(
            width: 170,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF6D6A66),
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(14),
              ),
            ),
            child: Container(
              decoration: BoxDecoration(
                color: contenido,
                borderRadius: BorderRadius.circular(8),
              ),
              alignment: Alignment.center,
              // El aire que se esta colando, mas visible mientras mas hay.
              child: Icon(
                Icons.air,
                size: 64,
                color:
                    Colors.white.withValues(alpha: _prendido ? _horno.aire : 0),
              ),
            ),
          ),
        ),
        SizedBox(
          height: 64,
          child: Center(
            child: Icon(
              Icons.local_fire_department,
              size: llama,
              color: const Color(0xFFE8731C),
            ),
          ),
        ),
      ],
    );
  }

  Widget _medidorAire() {
    return Semantics(
      label: 'Aire',
      value: '${(_horno.aire * 100).round()} por ciento',
      child: ExcludeSemantics(
        child: Column(
          children: <Widget>[
            const Text(
              'Aire',
              style: TextStyle(fontWeight: FontWeight.w800, color: tinta),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: Container(
                width: 40,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFB03A2E),
                    width: 2,
                  ),
                ),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: FractionallySizedBox(
                    heightFactor: _horno.aire,
                    widthFactor: 1,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Color.lerp(
                          const Color(0xFF6AAE6E),
                          const Color(0xFFB03A2E),
                          _horno.aire,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            const Icon(Icons.air, color: tinta),
          ],
        ),
      ),
    );
  }
}
