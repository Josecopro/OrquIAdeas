import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../../../core/services/voice.dart';
import '../../data/progreso_filtro.dart';
import '../../domain/filtro.dart';
import '../../domain/reglas.dart';
import '../juegos_page.dart';
import '../zona_de_toque.dart';
import 'etapa_armar.dart';
import 'etapa_conocer.dart';
import 'etapa_hervir.dart';
import 'etapa_sucio.dart';
import 'gotita.dart';

typedef Narrar = Future<void> Function(
  String texto, {
  Animo? animo,
  Reaccion? reaccion,
  Duration minimo,
});

typedef MoverGotita = void Function({
  double? barro,
  int? microbios,
  Animo? animo,
  Reaccion? reaccion,
  Offset? mirar,
});

/// Una parte de "toca muchas veces": que hace cada toque y como se ve.
typedef ModoToque = ({
  EstiloToque estilo,
  VoidCallback alTocar,
  String etiqueta,
});

/// Lo que una etapa puede hacer: hablar por boca de Gotita, cambiarla,
/// volver toda la pantalla un boton, y avisar que termino.
class Guia {
  const Guia({
    required this.narrar,
    required this.gotita,
    required this.toqueEnPantalla,
    required this.listo,
  });

  final Narrar narrar;
  final MoverGotita gotita;

  /// Con un modo, un toque en cualquier parte de la pantalla cuenta; nulo lo
  /// apaga.
  final void Function(ModoToque? modo) toqueEnPantalla;
  final void Function(int errores) listo;
}

const Map<Etapa, String> _nombres = <Etapa, String>{
  Etapa.lupa: 'La lupa',
  Etapa.atrapa: '¿Quién la atrapa?',
  Etapa.armar: 'Arma el filtro',
  Etapa.finca: 'Materiales de la finca',
  Etapa.hervir: 'Hervir',
  Etapa.sucio: 'Filtro sucio',
};

const String _repaso = '1. Piedras arriba, luego arena, carbón y tela '
    'abajo.\n2. Lava la arena y el carbón antes de usarlos.\n3. El agua '
    'filtrada se hierve antes de tomarla.\n4. Lava las piedras y cambia el '
    'carbón cuando se ensucien.';

/// "Arma tu filtro": unos cinco minutos en seis etapas, con Gotita contando
/// el por que de cada cosa.
class FiltroPage extends StatefulWidget {
  const FiltroPage({super.key, required this.voz});

  final VoiceService voz;

  @override
  State<FiltroPage> createState() => _FiltroPageState();
}

class _FiltroPageState extends State<FiltroPage> {
  bool _cargando = true;
  bool _terminado = false;
  Etapa? _etapa;
  Etapa? _guardada;

  String _burbuja = '';
  bool _hablando = false;

  /// Sube con cada narracion: la que termina tarde no le cierra la boca a la
  /// que ya empezo.
  int _turno = 0;

  double _barro = 1;
  int _microbios = 0;
  Animo _animo = Animo.triste;
  Offset _mirar = Offset.zero;
  Gesto? _gesto;
  int _gestos = 0;

  int _errores = 0;
  int _confeti = 0;
  ModoToque? _modoToque;

  late final Guia _guia = Guia(
    narrar: _narrar,
    gotita: _moverGotita,
    toqueEnPantalla: _toqueEnPantalla,
    listo: _listo,
  );

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final guardada = await ProgresoFiltro.leer();
    if (!mounted) {
      return;
    }
    setState(() {
      _guardada = guardada;
      _cargando = false;
      _barro = _barroAlEntrar(guardada ?? Etapa.lupa);
      _animo = guardada == null ? Animo.triste : Animo.normal;
      _gesto = (tipo: Reaccion.aparecer, vez: ++_gestos);
    });
    unawaited(
      _narrar(
        guardada == null
            ? '¡Hola! Soy Gotita. Llovió mucho y me llené de barro, hojas y '
                'mal olor. ¿Me ayudas a limpiarme?'
            : '¡Hola otra vez! ¿Seguimos donde íbamos?',
      ),
    );
  }

  /// Hasta armar el filtro, Gotita sigue sucia; de ahi en adelante ya salio
  /// limpia del filtro.
  double _barroAlEntrar(Etapa etapa) =>
      etapa.index <= Etapa.armar.index ? 1 : 0;

  Future<void> _narrar(
    String texto, {
    Animo? animo,
    Reaccion? reaccion,
    Duration minimo = const Duration(milliseconds: 1500),
  }) async {
    if (!mounted) {
      return;
    }
    final turno = ++_turno;
    setState(() {
      _burbuja = texto;
      _hablando = true;
    });
    _moverGotita(animo: animo, reaccion: reaccion);

    final voz = widget.voz
        .leer(texto)
        // Sin voz en el telefono el juego sigue: la burbuja ya lo dice.
        .catchError((Object _) {})
        .whenComplete(() {
      if (mounted && turno == _turno) {
        setState(() => _hablando = false);
      }
    });
    await Future.wait(<Future<void>>[voz, Future<void>.delayed(minimo)]);
  }

  void _moverGotita({
    double? barro,
    int? microbios,
    Animo? animo,
    Reaccion? reaccion,
    Offset? mirar,
  }) {
    if (!mounted) {
      return;
    }
    setState(() {
      _barro = barro ?? _barro;
      _microbios = microbios ?? _microbios;
      _animo = animo ?? _animo;
      _mirar = mirar ?? _mirar;
      if (reaccion != null) {
        _gesto = (tipo: reaccion, vez: ++_gestos);
      }
    });
  }

  void _toqueEnPantalla(ModoToque? modo) {
    if (mounted) {
      setState(() => _modoToque = modo);
    }
  }

  void _entrar(Etapa etapa) {
    setState(() {
      // Ninguna etapa deja la pantalla tocable a la siguiente.
      _modoToque = null;
      _etapa = etapa;
      _barro = _barroAlEntrar(etapa);
      _microbios = 0;
      _animo = etapa.index <= Etapa.armar.index ? Animo.triste : Animo.normal;
      _mirar = Offset.zero;
    });
    // Se guarda al entrar, no al salir: si el nino se va a la mitad de una
    // etapa, vuelve a esa misma.
    unawaited(ProgresoFiltro.guardar(etapa));
  }

  void _desdeCero() {
    _errores = 0;
    _entrar(Etapa.lupa);
  }

  void _listo(int errores) {
    if (!mounted) {
      return;
    }
    _errores += errores;
    final siguiente = _etapa!.index + 1;
    if (siguiente < Etapa.values.length) {
      _entrar(Etapa.values[siguiente]);
    } else {
      unawaited(_final());
    }
  }

  Future<void> _final() async {
    unawaited(ProgresoFiltro.borrar());
    setState(() {
      _terminado = true;
      _etapa = null;
      _modoToque = null;
      _confeti++;
    });
    _moverGotita(
      barro: 0,
      microbios: 0,
      animo: Animo.feliz,
      reaccion: Reaccion.celebrar,
      mirar: Offset.zero,
    );
    await _narrar(
      '¡Lo lograste! Ya sabes armar y cuidar un filtro.',
      minimo: const Duration(milliseconds: 2500),
    );
    if (!mounted) {
      return;
    }
    final otraVez = await mostrarResultado(
      context,
      voz: widget.voz,
      estrellas: estrellas(max(0, 1 - _errores / 10)),
      titulo: '¡Eres experto en filtros!',
      dato: _repaso,
      conAgua: true,
    );
    if (!mounted) {
      return;
    }
    if (otraVez) {
      setState(() => _terminado = false);
      _desdeCero();
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final etapa = _etapa;
    return PantallaDeJuego(
      titulo: 'Arma tu filtro',
      instruccion: _burbuja,
      voz: widget.voz,
      leerAlEntrar: false,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: _cargando
                ? const SizedBox.shrink()
                : etapa == null
                    ? _portada()
                    : _zona(_enEtapa(etapa)),
          ),
          Positioned.fill(child: Confeti(vez: _confeti)),
        ],
      ),
    );
  }

  Widget _zona(Widget hijo) {
    final modo = _modoToque;
    return ZonaDeToque(
      activa: modo != null,
      estilo: modo?.estilo ?? EstiloToque.estrellas,
      alTocar: modo?.alTocar ?? () {},
      etiqueta: modo?.etiqueta ?? '',
      child: hijo,
    );
  }

  Widget _gotita(double tamano) => Gotita(
        tamano: tamano,
        barro: _barro,
        microbios: _microbios,
        animo: _animo,
        hablando: _hablando,
        mirar: _mirar,
        gesto: _gesto,
      );

  /// La entrada, el "¿seguimos?" y la celebracion final: Gotita grande en
  /// el centro.
  Widget _portada() {
    final guardada = _guardada;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        children: <Widget>[
          Expanded(child: Center(child: _gotita(170))),
          Burbuja(texto: _burbuja, grande: true),
          const SizedBox(height: 16),
          if (!_terminado) ...<Widget>[
            if (guardada == null)
              BotonJuego(
                texto: '¡Vamos!',
                icono: Icons.play_arrow_rounded,
                onPressed: () => _entrar(Etapa.lupa),
              )
            else ...<Widget>[
              BotonJuego(
                texto: 'Seguir',
                icono: Icons.play_arrow_rounded,
                onPressed: () => _entrar(guardada),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: _desdeCero,
                child: const Text(
                  'Empezar de nuevo',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: tinta,
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _enEtapa(Etapa etapa) {
    return Column(
      children: <Widget>[
        _Progreso(etapa: etapa),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 16, 0),
          child: Row(
            children: <Widget>[
              _gotita(76),
              const SizedBox(width: 4),
              Expanded(child: Burbuja(texto: _burbuja)),
            ],
          ),
        ),
        Expanded(
          child: KeyedSubtree(
            key: ValueKey<Etapa>(etapa),
            child: switch (etapa) {
              Etapa.lupa => EtapaLupa(guia: _guia),
              Etapa.atrapa => EtapaAtrapa(guia: _guia),
              Etapa.armar => EtapaArmar(guia: _guia, conSinLavar: false),
              Etapa.finca => EtapaArmar(guia: _guia, conSinLavar: true),
              Etapa.hervir => EtapaHervir(guia: _guia),
              Etapa.sucio => EtapaSucio(guia: _guia),
            },
          ),
        ),
      ],
    );
  }
}

/// Seis rayitas arriba: cuanto falta. Con el nombre de la etapa, para el
/// papa que mira por encima del hombro.
class _Progreso extends StatelessWidget {
  const _Progreso({required this.etapa});

  final Etapa etapa;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Etapa ${etapa.index + 1} de ${Etapa.values.length}: '
          '${_nombres[etapa]}',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Row(
            children: <Widget>[
              for (final e in Etapa.values) ...<Widget>[
                if (e != Etapa.values.first) const SizedBox(width: 4),
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    height: 6,
                    decoration: BoxDecoration(
                      color: e.index < etapa.index
                          ? verde
                          : e == etapa
                              ? acento
                              : const Color(0xFFE4DFD0),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 10),
              Text(
                _nombres[etapa]!,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: tinta,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// El globo de lo que dice Gotita: el mismo texto que lee la voz.
class Burbuja extends StatelessWidget {
  const Burbuja({super.key, required this.texto, this.grande = false});

  final String texto;
  final bool grande;

  @override
  Widget build(BuildContext context) {
    // Contenedor propio: sin el, la region viva sube a toda la etapa, el
    // lector repite la pantalla entera en cada frase y, en web, los botones
    // de la etapa dejan de ser botones.
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        width: grande ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE4DFD0)),
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Text(
            texto,
            key: ValueKey<String>(texto),
            textAlign: grande ? TextAlign.center : TextAlign.start,
            style: TextStyle(
              fontSize: grande ? 17 : 15,
              fontWeight: FontWeight.w700,
              color: verdeOscuro,
              height: 1.3,
            ),
          ),
        ),
      ),
    );
  }
}
