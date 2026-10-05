import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/services/sonidos.dart';
import '../../../core/services/voice.dart';
import '../data/progreso_horno.dart';
import '../domain/reglas.dart';
import 'filtro/filtro_page.dart';
import 'filtro/gotita.dart';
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

const String _instruccion = '¡Volvamos carbón la cascarilla! Prende el '
    'horno y toca la pantalla para que no entre aire. Si ves venir el viento, '
    '¡tapa rápido!';

const Map<DiaHorno, IconData> _iconos = <DiaHorno, IconData>{
  DiaHorno.calmo: Icons.wb_sunny_rounded,
  DiaHorno.ventoso: Icons.air,
  DiaHorno.lluvia: Icons.umbrella_rounded,
};

/// Lo que dice Gotita al elegir el dia: quien no lee sabe asi que cambia.
const Map<DiaHorno, String> _queTrae = <DiaHorno, String>{
  DiaHorno.calmo: 'Día calmo: casi no hay viento.',
  DiaHorno.ventoso: '¡Día con viento! Vienen más ráfagas.',
  DiaHorno.lluvia: 'Día de lluvia: la cascarilla está mojada y tarda más en '
      'volverse carbón.',
};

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

  DiaHorno _dia = DiaHorno.calmo;
  DiaHorno _desbloqueado = DiaHorno.calmo;
  int _sacos = 0;

  String _burbuja = _instruccion;
  bool _hablando = false;

  /// Sube con cada narracion: la que termina tarde no le cierra la boca a la
  /// que ya empezo.
  int _turno = 0;
  Animo _animo = Animo.normal;
  Gesto? _gesto;
  int _gestos = 0;
  int _confeti = 0;

  // Cada aviso de Gotita una sola vez por partida: repetido cansa y tapa la
  // voz del siguiente.
  bool _dijoViento = false;
  bool _dijoQuema = false;
  bool _dijoMitad = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _gesto = (tipo: Reaccion.aparecer, vez: ++_gestos);
    unawaited(_narrar(_instruccion));
    unawaited(_cargar());
  }

  Future<void> _cargar() async {
    final progreso = await ProgresoHorno.leer();
    if (mounted) {
      setState(() {
        _desbloqueado = progreso.desbloqueado;
        _dia = progreso.desbloqueado;
        _sacos = progreso.sacos;
      });
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  Future<void> _narrar(String texto, {Animo? animo, Reaccion? reaccion}) async {
    if (!mounted) {
      return;
    }
    final turno = ++_turno;
    setState(() {
      _burbuja = texto;
      _hablando = true;
      _animo = animo ?? _animo;
      if (reaccion != null) {
        _gesto = (tipo: reaccion, vez: ++_gestos);
      }
    });
    // Sin voz en el telefono el juego sigue: la burbuja ya lo dice.
    await widget.voz.leer(texto).catchError((Object _) {});
    if (mounted && turno == _turno) {
      setState(() => _hablando = false);
    }
  }

  void _elegir(DiaHorno dia) {
    Sonidos.tocar(Sonido.toque);
    if (dia.index > _desbloqueado.index) {
      unawaited(_narrar('Gana el día anterior para abrir este.'));
      return;
    }
    setState(() => _dia = dia);
    unawaited(_narrar(_queTrae[dia]!));
  }

  void _prender() {
    Sonidos.tocar(Sonido.fuego);
    _antes = Duration.zero;
    _dijoViento = false;
    _dijoQuema = false;
    _dijoMitad = false;
    setState(() {
      _horno = Horno(dia: _dia);
      _prendido = true;
      _animo = Animo.normal;
    });
    _ticker.start();
  }

  void _tick(Duration ahora) {
    // Tope de 0.1 s: si el telefono se traba o la app vuelve del fondo, un
    // salto grande quemaria la cascarilla sin que el nino hiciera nada.
    final segundos = min((ahora - _antes).inMicroseconds / 1e6, 0.1);
    _antes = ahora;
    final rafagas = _horno.rafagas;
    setState(() => _horno.avanzar(segundos));
    if (_horno.estado != EstadoHorno.cocinando) {
      _ticker.stop();
      unawaited(_resultado());
      return;
    }
    if (_horno.rafagas != rafagas) {
      Sonidos.tocar(Sonido.viento);
      if (!_dijoViento) {
        _dijoViento = true;
        unawaited(
          _narrar(
            '¡Ahí viene el viento! ¡Tapa!',
            reaccion: Reaccion.sacudida,
          ),
        );
      }
    }
    if (_horno.aire > 0.75 && !_dijoQuema) {
      _dijoQuema = true;
      unawaited(_narrar('¡Se está quemando! ¡Rápido!'));
    }
    if (_horno.progreso >= 0.5 && !_dijoMitad) {
      _dijoMitad = true;
      unawaited(
        _narrar(
          '¡Ya vamos por la mitad!',
          animo: Animo.feliz,
          reaccion: Reaccion.salto,
        ),
      );
    }
  }

  Future<void> _resultado() async {
    final gano = _horno.estado == EstadoHorno.carbon;
    final nuevo = gano ? await ProgresoHorno.ganar(_dia) : null;
    if (!mounted) {
      return;
    }
    setState(() {
      _turno++;
      _hablando = false;
      _animo = gano ? Animo.feliz : Animo.triste;
      _gesto = (
        tipo: gano ? Reaccion.celebrar : Reaccion.sacudida,
        vez: ++_gestos,
      );
      if (gano) {
        _sacos++;
        _confeti++;
        if (nuevo != null) {
          _desbloqueado = nuevo;
          _dia = nuevo;
        }
      }
    });
    final otraVez = await mostrarResultado(
      context,
      voz: widget.voz,
      estrellas: gano ? 3 : 0,
      titulo: gano ? '¡Carbón listo!' : '¡Se volvió ceniza!',
      dato: gano
          ? 'Cuando la cascarilla se cocina casi sin aire no se quema: se '
              'vuelve carbón. Eso se llama pirólisis. Ganaste un saco de '
              'carbón.${nuevo == null ? '' : ' ¡Desbloqueaste el '
                  '${nuevo.nombre.toLowerCase()}!'}'
          : 'Entró mucho aire y la cascarilla se quemó. La ceniza no limpia '
              'el agua. ¡Intenta otra vez!',
    );
    if (!mounted) {
      return;
    }
    if (otraVez) {
      setState(() {
        _horno = Horno(dia: _dia);
        _prendido = false;
        _animo = Animo.normal;
      });
      unawaited(_narrar('¡Otra vez! Elige el día y prende el horno.'));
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
    final cocinando = _prendido && _horno.estado == EstadoHorno.cocinando;
    return PantallaDeJuego(
      titulo: 'Horno de biochar',
      instruccion: _instruccion,
      voz: widget.voz,
      leerAlEntrar: false,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            // Con el horno prendido, toda la pantalla tapa: un nino que falla
            // el boton por un dedo no deberia quemar la cascarilla.
            child: ZonaDeToque(
              activa: cocinando,
              estilo: EstiloToque.estrellas,
              alTocar: _tapar,
              etiqueta: 'Tapar el horno',
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 16, 16),
                child: Column(
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Gotita(
                          tamano: 72,
                          // Se asusta sola cuando el aire esta alto, sin
                          // esperar a que hable.
                          animo: cocinando && _horno.aire > 0.7
                              ? Animo.sorprendida
                              : _animo,
                          hablando: _hablando,
                          mirar: const Offset(0.6, 0.6),
                          gesto: _gesto,
                        ),
                        const SizedBox(width: 4),
                        Expanded(child: Burbuja(texto: _burbuja)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: Row(
                        children: <Widget>[
                          const SizedBox(width: 8),
                          Expanded(child: _dibujoHorno()),
                          const SizedBox(width: 12),
                          _medidorAire(),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Row(
                        children: <Widget>[
                          const Text(
                            'Carbón',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: tinta,
                            ),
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
                    ),
                    const SizedBox(height: 12),
                    if (!_prendido) ...<Widget>[
                      _dias(),
                      const SizedBox(height: 12),
                    ],
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: _prendido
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
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(child: Confeti(vez: _confeti)),
        ],
      ),
    );
  }

  /// Los sacos ganados y los tres dias, con candado los que faltan.
  Widget _dias() {
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Column(
        children: <Widget>[
          Semantics(
            label: 'Tienes $_sacos sacos de carbón',
            child: ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  const Icon(Icons.inventory_2_rounded, color: acento),
                  const SizedBox(width: 6),
                  Text(
                    'Sacos de carbón: $_sacos',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: tinta,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              for (final dia in DiaHorno.values)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: _botonDia(dia),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _botonDia(DiaHorno dia) {
    final abierto = dia.index <= _desbloqueado.index;
    final elegido = dia == _dia;
    final color = elegido ? Colors.white : (abierto ? tinta : _ceniza);
    return Semantics(
      button: true,
      selected: elegido,
      label: abierto ? dia.nombre : '${dia.nombre}, con candado',
      child: ExcludeSemantics(
        child: Material(
          color: elegido ? acento : Colors.white,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _elegir(dia),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Column(
                children: <Widget>[
                  Icon(abierto ? _iconos[dia] : Icons.lock, color: color),
                  const SizedBox(height: 2),
                  Text(
                    dia.nombre,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _dibujoHorno() {
    final contenido = _horno.estado == EstadoHorno.ceniza
        ? _ceniza
        : Color.lerp(_cascarilla, _carbon, _horno.progreso)!;
    // Con "quitar animaciones" el humo y el fuego se quedan quietos; el juego
    // sigue, solo que sin titilar.
    final quieto = MediaQuery.disableAnimationsOf(context);
    final t = quieto ? 0.0 : _antes.inMicroseconds / 1e6;
    // El fuego titila con el reloj del ticker: sin eso parece una foto.
    final llama = _prendido ? 42 + 6 * sin(t * 1000 / 90) : 0.0;
    final rafaga = _horno.avisoRafaga;

    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        Column(
          children: <Widget>[
            // Humo, olla y fuego van en proporcion y no en alto fijo: antes de
            // prender, el selector de dias le deja poco espacio al horno.
            Expanded(
              flex: 2,
              child: SizedBox(
                width: 190,
                child: _prendido
                    ? CustomPaint(
                        painter: _Humo(
                          t: t,
                          progreso: _horno.progreso,
                          aire: _horno.aire,
                        ),
                      )
                    : null,
              ),
            ),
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
              flex: 6,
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
                  // Se encoge si el telefono es bajito, en vez de desbordar.
                  child: FittedBox(
                    child: Icon(
                      Icons.air,
                      size: 64,
                      color: Colors.white
                          .withValues(alpha: _prendido ? _horno.aire : 0),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 3,
              child: FittedBox(
                child: Icon(
                  Icons.local_fire_department,
                  size: llama,
                  color: const Color(0xFFE8731C),
                ),
              ),
            ),
          ],
        ),
        // La rafaga que viene: entra por la derecha y llega al horno justo
        // cuando pega, para que el nino alcance a tapar antes.
        if (rafaga != null)
          Align(
            alignment: Alignment(1.3 - 1.3 * rafaga, -0.55),
            child: ExcludeSemantics(
              child: Icon(
                Icons.air,
                size: 56,
                color: const Color(0xFF3B7EA1)
                    .withValues(alpha: 0.4 + 0.6 * rafaga),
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

/// El humo sobre la tapa dice como va el horno: blanco y espeso al empezar
/// (sale el agua), delgado cuando el carbon esta casi listo, y gris oscuro
/// cuando entra mucho aire y la cascarilla se esta quemando.
class _Humo extends CustomPainter {
  _Humo({required this.t, required this.progreso, required this.aire});

  final double t;
  final double progreso;
  final double aire;

  @override
  void paint(Canvas canvas, Size size) {
    final quemando = ((aire - 0.6) / 0.4).clamp(0.0, 1.0);
    final color = Color.lerp(
      Color.lerp(Colors.white, const Color(0xFFD8D8D8), progreso),
      const Color(0xFF4A4541),
      quemando,
    )!;
    final espeso = 1 - 0.6 * progreso + 0.5 * quemando;
    for (var i = 0; i < 5; i++) {
      final fase = (t * 0.6 + i / 5) % 1;
      final centro = Offset(
        size.width / 2 + (i - 2) * 14 + sin(t * 2 + i) * 8 * fase,
        size.height * (1 - fase),
      );
      canvas.drawCircle(
        centro,
        (5 + 10 * fase) * espeso,
        Paint()
          ..color = color.withValues(alpha: (1 - fase) * min(1, 0.9 * espeso)),
      );
    }
  }

  @override
  bool shouldRepaint(_Humo viejo) =>
      viejo.t != t || viejo.progreso != progreso || viejo.aire != aire;
}
