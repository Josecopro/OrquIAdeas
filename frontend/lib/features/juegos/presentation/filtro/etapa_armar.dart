import 'package:flutter/material.dart';

import '../../../../core/services/sonidos.dart';
import '../../domain/filtro.dart';
import '../juegos_page.dart';
import 'botella.dart';
import 'filtro_page.dart';
import 'gotita.dart';

const Map<Capa, String> _laCapa = <Capa, String>{
  Capa.piedras: 'las piedras',
  Capa.arena: 'la arena',
  Capa.carbon: 'el carbón',
  Capa.tela: 'la tela',
};

const Map<Capa, String> _laCapaAlInicio = <Capa, String>{
  Capa.piedras: 'Las piedras',
  Capa.arena: 'La arena',
  Capa.carbon: 'El carbón',
  Capa.tela: 'La tela',
};

/// Lo que dice Gotita en cada paso del agua.
String _queda(Paso paso, List<Pieza> puestas) {
  final capa = paso.posicion == null ? null : puestas[paso.posicion!].capa;
  return switch (paso.evento) {
    Evento.atajaHojas => 'Las piedras atajan las hojas y los palitos.',
    Evento.atajaBarro => 'La arena ataja el barro.',
    Evento.atrapaColor => 'El carbón atrapa el color y el mal olor.',
    Evento.atajaPolvo => 'La tela ataja el polvito negro del carbón.',
    Evento.seTapaConHojas => '¡Oh, no! Las hojas taparon ${_laCapa[capa]}.',
    Evento.seTapaConBarro => '¡Oh, no! El barro tapó la tela.',
    Evento.carbonTapado => '¡Oh, no! El barro le tapó los huequitos al carbón.',
    Evento.sueltaTierra => '¡Oh, no! La arena sin lavar soltó tierrita.',
    Evento.sueltaPolvo =>
      '¡Oh, no! El carbón sin lavar soltó mucho polvo negro.',
    Evento.nada =>
      '${_laCapaAlInicio[capa]}: aquí ya no quedaba nada que atajar.',
    Evento.saleBarro => 'El agua salió con barro.',
    Evento.saleColor => 'El agua salió café y con mal olor.',
    Evento.salePolvo => 'Salió polvito negro con el agua.',
  };
}

/// El por que de lo que salio mal, que es lo que el juego quiere ensenar. Si
/// la tierra la trajo la arena sin lavar, el carbon tapado no es culpa del
/// orden: no se dice "la arena va encima" cuando ya esta encima.
List<String> _porques(List<Paso> pasos) {
  final hubo = pasos.map((Paso p) => p.evento).toSet();
  return <String>[
    if (hubo.contains(Evento.sueltaTierra))
      'Por eso la arena se lava antes de ponerla.',
    if (hubo.contains(Evento.sueltaPolvo))
      'Por eso el carbón se lava antes de ponerlo.',
    if (hubo.contains(Evento.seTapaConHojas))
      'Por eso las piedras van arriba: atajan lo grande primero.',
    if (hubo.contains(Evento.carbonTapado) &&
        !hubo.contains(Evento.sueltaTierra))
      'Por eso la arena va encima del carbón: le quita el barro antes.',
    if (hubo.contains(Evento.seTapaConBarro))
      'La arena tiene que atajar el barro antes de que llegue a la tela.',
    if (hubo.contains(Evento.salePolvo) && !hubo.contains(Evento.sueltaPolvo))
      'Por eso la tela va debajo del carbón: ataja su polvito.',
  ];
}

Adorno? _huellaDe(Evento evento) => switch (evento) {
      Evento.atajaHojas || Evento.seTapaConHojas => Adorno.hojas,
      Evento.atajaBarro ||
      Evento.carbonTapado ||
      Evento.seTapaConBarro =>
        Adorno.barro,
      Evento.atrapaColor => Adorno.color,
      Evento.atajaPolvo => Adorno.polvo,
      _ => null,
    };

/// Hacia donde mira Gotita (arriba a la izquierda) para ver la botella.
const Offset _haciaLaBotella = Offset(0.6, 0.9);

/// Etapas 3 y 4: armar el filtro y ver el agua bajar capa por capa. Con
/// [conSinLavar], la arena y el carbon vienen tambien sin lavar.
class EtapaArmar extends StatefulWidget {
  const EtapaArmar({super.key, required this.guia, required this.conSinLavar});

  final Guia guia;
  final bool conSinLavar;

  @override
  State<EtapaArmar> createState() => _EtapaArmarState();
}

class _EtapaArmarState extends State<EtapaArmar> {
  final List<Pieza> _puestas = <Pieza>[];
  late List<Pieza> _botones = _barajar();
  final Map<int, Huella> _huellas = <int, Huella>{};
  bool _vertiendo = false;
  bool _entrando = false;
  int? _resaltada;
  double _vaso = 0;
  Color _colorVaso = aguaLimpia;

  /// Intentos fallidos: al segundo, el material que sigue brilla.
  int _fallos = 0;

  List<Pieza> _barajar() => <Pieza>[
        for (final capa in Capa.values) (capa: capa, lavada: true),
        if (widget.conSinLavar) ...<Pieza>[
          (capa: Capa.arena, lavada: false),
          (capa: Capa.carbon, lavada: false),
        ],
      ]..shuffle();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.guia.narrar(
        widget.conSinLavar
            ? 'Ahora con materiales de la finca. ¡Ojo! Algunos están sin lavar.'
            : 'Ahora arma el filtro. El primero que toques queda abajo.',
        animo: Animo.normal,
      );
    });
  }

  /// El que va en el hueco que sigue, si hasta ahora va bien; nulo si ya se
  /// equivoco y hay que vaciar.
  Pieza? get _correcta {
    for (var i = 0; i < _puestas.length; i++) {
      if (_puestas[i] != filtroCorrecto[i]) {
        return null;
      }
    }
    return _puestas.length < filtroCorrecto.length
        ? filtroCorrecto[_puestas.length]
        : null;
  }

  void _poner(Pieza pieza) {
    Sonidos.tocar(Sonido.toque);
    setState(() => _puestas.add(pieza));
  }

  void _vaciar() {
    setState(() {
      _puestas.clear();
      _huellas.clear();
      _vertiendo = false;
      _entrando = false;
      _resaltada = null;
      _vaso = 0;
      _botones = _barajar();
    });
  }

  Future<void> _verter() async {
    final guia = widget.guia;
    final r = recorrido(_puestas);
    setState(() {
      _vertiendo = true;
      _entrando = true;
    });
    Sonidos.tocar(Sonido.agua);
    guia.gotita(mirar: _haciaLaBotella);
    await guia.narrar(
      '¡Mira el agua bajar!',
      animo: Animo.sorprendida,
      minimo: const Duration(milliseconds: 1200),
    );

    for (final paso in r.pasos.where((Paso p) => p.posicion != null)) {
      if (!mounted) {
        return;
      }
      final bueno = eventosBuenos.contains(paso.evento);
      final malo = !bueno && paso.evento != Evento.nada;
      setState(() {
        _resaltada = paso.posicion;
        final huella = _huellaDe(paso.evento);
        if (huella != null) {
          _huellas[paso.posicion!] = (tipo: huella, cantidad: 1);
        }
      });
      Sonidos.tocar(malo ? Sonido.error : Sonido.agua);
      await guia.narrar(
        _queda(paso, _puestas),
        animo: bueno
            ? Animo.feliz
            : malo
                ? Animo.triste
                : Animo.normal,
        reaccion: bueno
            ? Reaccion.salto
            : malo
                ? Reaccion.sacudida
                : null,
        minimo: const Duration(milliseconds: 2200),
      );
    }
    if (!mounted) {
      return;
    }

    setState(() {
      _resaltada = null;
      _entrando = false;
      _vaso = 1;
      _colorVaso = colorDeAgua(r.sale);
    });
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (!mounted) {
      return;
    }

    if (r.sale.limpia) {
      Sonidos.tocar(Sonido.acierto);
      guia.gotita(
        barro: 0,
        animo: Animo.feliz,
        reaccion: Reaccion.limpiarse,
        mirar: Offset.zero,
      );
      await guia.narrar(
        widget.conSinLavar
            ? '¡Agua clara! Con todo lavado y en orden, el filtro funciona.'
            : '¡Agua clara! ¡Mírame, quedé limpiecita!',
        minimo: const Duration(milliseconds: 2400),
      );
      guia.listo(_fallos);
      return;
    }

    for (final paso in r.pasos.where((Paso p) => p.posicion == null)) {
      if (!mounted) {
        return;
      }
      await guia.narrar(_queda(paso, _puestas), animo: Animo.triste);
    }
    // En la ronda de la finca Gotita ya estaba limpia: el agua sucia la
    // vuelve a ensuciar.
    if (widget.conSinLavar) {
      guia.gotita(barro: 0.6, reaccion: Reaccion.ensuciarse);
    }
    for (final porque in _porques(r.pasos).take(2)) {
      if (!mounted) {
        return;
      }
      await guia.narrar(porque,
          animo: Animo.normal, minimo: const Duration(seconds: 2));
    }
    if (!mounted) {
      return;
    }
    _fallos++;
    guia.gotita(mirar: Offset.zero);
    await guia.narrar(
      _fallos >= 2
          ? '¡Intentémoslo otra vez! Te ayudo: toca el que brilla.'
          : '¡Intentémoslo otra vez!',
      animo: Animo.normal,
    );
    if (mounted) {
      _vaciar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final alto = widget.conSinLavar ? 46.0 : 56.0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        children: <Widget>[
          Expanded(
            child: Botella(
              puestas: _puestas,
              huellas: _huellas,
              resaltada: _resaltada,
              siguiente: _vertiendo ? null : _puestas.length,
              entrando: _entrando,
              vaso: _vaso,
              colorVaso: _colorVaso,
            ),
          ),
          const SizedBox(height: 10),
          for (var fila = 0; fila < _botones.length; fila += 2) ...<Widget>[
            Row(
              children: <Widget>[
                for (var col = 0; col < 2; col++) ...<Widget>[
                  if (col == 1) const SizedBox(width: 8),
                  Expanded(child: _boton(_botones[fila + col], alto)),
                ],
              ],
            ),
            const SizedBox(height: 8),
          ],
          Row(
            children: <Widget>[
              if (_puestas.isNotEmpty && !_vertiendo) ...<Widget>[
                SizedBox(
                  height: 56,
                  child: OutlinedButton(
                    onPressed: _vaciar,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: tinta,
                      side: BorderSide(
                        // Ya se equivoco y la pista no puede ayudar: lo que
                        // sigue es vaciar.
                        color: _fallos >= 2 &&
                                _correcta == null &&
                                _puestas.length < 4
                            ? acento
                            : const Color(0xFFCFC8B8),
                        width: 2,
                      ),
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
                  onPressed:
                      _puestas.length == Capa.values.length && !_vertiendo
                          ? _verter
                          : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _boton(Pieza pieza, double alto) {
    final usada = _puestas.any((Pieza p) => p.capa == pieza.capa);
    final nombre = materiales[pieza.capa]!.nombre;
    final dobles = widget.conSinLavar &&
        (pieza.capa == Capa.arena || pieza.capa == Capa.carbon);
    return BotonMaterial(
      pieza: pieza,
      alto: alto,
      etiqueta: !dobles
          ? null
          : pieza.lavada
              ? (pieza.capa == Capa.arena ? 'Arena lavada' : 'Carbón lavado')
              : '$nombre sin lavar',
      apagado: usada || _vertiendo || _puestas.length == Capa.values.length,
      brilla: pieza == _correctaSiBrilla,
      onTap: () => _poner(pieza),
    );
  }

  Pieza? get _correctaSiBrilla =>
      _fallos >= 2 && !_vertiendo ? _correcta : null;
}
