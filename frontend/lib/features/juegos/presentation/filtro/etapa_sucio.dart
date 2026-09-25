import 'package:flutter/material.dart';

import '../../../../core/services/sonidos.dart';
import '../../domain/filtro.dart';
import '../juegos_page.dart';
import '../zona_de_toque.dart';
import 'botella.dart';
import 'filtro_page.dart';
import 'gotita.dart';

typedef _Problema = ({
  Capa capa,
  Adorno huella,
  int toques,
  EstiloToque estilo,
  String etiqueta,
  String sintoma,
  String pista,
  String arreglo,
  String leccion,
});

/// Lo que le pasa a un filtro despues de semanas de uso, cada cosa con lo que
/// se ve en el vaso y la capa que hay que atender.
const List<_Problema> _problemas = <_Problema>[
  (
    capa: Capa.piedras,
    huella: Adorno.hojas,
    toques: 5,
    // Lavar hace burbujas de jabon; lo nuevo, chispas.
    estilo: EstiloToque.burbujas,
    etiqueta: 'Lavar las piedras',
    sintoma: '¡El agua sale muy despacito! ¿Qué capa se tapó? Tócala.',
    pista: 'Mmm, no. Pista: ¿qué capa ataja las hojas?',
    arreglo: 'Hay que sacar las hojas y lavar las piedras. ¡Toca la pantalla '
        'para lavarlas!',
    leccion: 'Las hojas se acumulan arriba. Cuando el agua salga despacio, se '
        'lavan las piedras.',
  ),
  (
    capa: Capa.carbon,
    huella: Adorno.lleno,
    toques: 3,
    estilo: EstiloToque.estrellas,
    etiqueta: 'Cambiar el carbón',
    sintoma: '¡El agua sale amarillita y huele feo! ¿Qué capa ya no atrapa? '
        'Tócala.',
    pista: 'Mmm, no. Pista: ¿qué capa atrapa el mal olor?',
    arreglo: 'El carbón se llenó de mugre. ¡Toca la pantalla para cambiarlo '
        'por nuevo!',
    leccion: 'El carbón se llena y deja de atrapar. Hay que cambiarlo: ¡se '
        'hace con cascarilla en el horno!',
  ),
  (
    capa: Capa.tela,
    huella: Adorno.rota,
    toques: 3,
    estilo: EstiloToque.estrellas,
    etiqueta: 'Cambiar la tela',
    sintoma: '¡Salen puntitos negros! ¿Qué capa se rompió? Tócala.',
    pista: 'Mmm, no. Pista: ¿qué capa ataja el polvito negro?',
    arreglo: 'La tela se rompió. ¡Toca la pantalla para cambiarla por una '
        'nueva!',
    leccion: 'Una tela rota deja pasar el polvito del carbón. Por eso se '
        'cambia.',
  ),
];

enum _Fase { contando, buscando, arreglando }

/// Etapa 6: el mantenimiento. Un filtro no dura para siempre.
class EtapaSucio extends StatefulWidget {
  const EtapaSucio({super.key, required this.guia});

  final Guia guia;

  @override
  State<EtapaSucio> createState() => _EtapaSucioState();
}

class _EtapaSucioState extends State<EtapaSucio> {
  int _i = 0;
  _Fase _fase = _Fase.contando;
  int _toques = 0;
  int _errores = 0;
  bool _arreglado = false;

  _Problema get _problema => _problemas[_i];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      widget.guia.gotita(
        barro: 0.6,
        animo: Animo.sorprendida,
        reaccion: Reaccion.ensuciarse,
      );
      await widget.guia.narrar(
        'Pasaron varias semanas usando el filtro, y algo anda mal...',
        minimo: const Duration(seconds: 2),
      );
      await _presentar();
    });
  }

  Future<void> _presentar() async {
    if (!mounted) {
      return;
    }
    setState(() {
      _fase = _Fase.buscando;
      _toques = 0;
      _arreglado = false;
    });
    widget.guia.gotita(mirar: const Offset(0.6, 0.9));
    await widget.guia.narrar(_problema.sintoma, animo: Animo.triste);
  }

  Future<void> _tocar(int posicion) async {
    final guia = widget.guia;
    final capa = filtroCorrecto[posicion].capa;
    switch (_fase) {
      case _Fase.contando:
        return;
      case _Fase.buscando:
        if (capa != _problema.capa) {
          Sonidos.tocar(Sonido.error);
          _errores++;
          await guia.narrar(
            _problema.pista,
            animo: Animo.triste,
            reaccion: Reaccion.sacudida,
          );
          return;
        }
        Sonidos.tocar(Sonido.acierto);
        setState(() => _fase = _Fase.arreglando);
        guia.toqueEnPantalla(
          (
            estilo: _problema.estilo,
            alTocar: _arreglarUnPoco,
            etiqueta: _problema.etiqueta,
          ),
        );
        await guia.narrar(
          _problema.arreglo,
          animo: Animo.normal,
          reaccion: Reaccion.salto,
        );
      case _Fase.arreglando:
        // Aqui cuenta toda la pantalla (_arreglarUnPoco), no la capa.
        return;
    }
  }

  void _arreglarUnPoco() {
    if (_fase != _Fase.arreglando || _toques >= _problema.toques) {
      return;
    }
    Sonidos.tocar(Sonido.toque);
    setState(() => _toques++);
    if (_toques == _problema.toques) {
      widget.guia.toqueEnPantalla(null);
      _arreglar();
    }
  }

  Future<void> _arreglar() async {
    final guia = widget.guia;
    Sonidos.tocar(Sonido.acierto);
    setState(() {
      _fase = _Fase.contando;
      _arreglado = true;
    });
    guia.gotita(
      barro: 0,
      animo: Animo.feliz,
      reaccion: Reaccion.limpiarse,
      mirar: Offset.zero,
    );
    await guia.narrar(
      _problema.leccion,
      minimo: const Duration(milliseconds: 2400),
    );
    if (!mounted) {
      return;
    }
    if (_i == _problemas.length - 1) {
      guia.listo(_errores);
      return;
    }
    setState(() => _i++);
    guia.gotita(
      barro: 0.6,
      animo: Animo.sorprendida,
      reaccion: Reaccion.ensuciarse,
    );
    await guia.narrar(
      'Pasó más tiempo...',
      minimo: const Duration(milliseconds: 1200),
    );
    await _presentar();
  }

  @override
  Widget build(BuildContext context) {
    final problema = _problema;
    final posicion = filtroCorrecto.indexWhere(
      (Pieza p) => p.capa == problema.capa,
    );
    final queda = _arreglado ? 0.0 : 1 - _toques / problema.toques;
    final sano = _arreglado;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        children: <Widget>[
          Expanded(
            child: Botella(
              puestas: filtroCorrecto,
              huellas: <int, Huella>{
                if (queda > 0)
                  posicion: (tipo: problema.huella, cantidad: queda),
              },
              resaltada: _fase == _Fase.arreglando ? posicion : null,
              vaso: problema.capa == Capa.piedras && !sano ? 0.3 : 1,
              colorVaso: sano
                  ? aguaLimpia
                  : switch (problema.capa) {
                      Capa.carbon => const Color(0xFFD9B75A),
                      Capa.tela => Color.lerp(
                          aguaLimpia,
                          const Color(0xFF55575A),
                          0.25,
                        )!,
                      _ => aguaLimpia,
                    },
              goteo: problema.capa == Capa.piedras && !sano,
              olor: problema.capa == Capa.carbon && !sano,
              motasVaso: problema.capa == Capa.tela && !sano,
              onTocarCapa: _tocar,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 40,
            child: _fase == _Fase.arreglando
                ? Row(
                    children: <Widget>[
                      const Icon(Icons.cleaning_services, color: verde),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: _toques / problema.toques,
                            minHeight: 14,
                            color: verde,
                            backgroundColor: const Color(0xFFE4DFD0),
                          ),
                        ),
                      ),
                    ],
                  )
                : Center(
                    child: Text(
                      '${_i + 1} de ${_problemas.length}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: tinta,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
