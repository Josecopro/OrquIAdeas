import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/services/sonidos.dart';
import '../../../core/services/voice.dart';
import '../data/progreso_horno.dart';
import 'filtro/filtro_page.dart';
import 'horno_page.dart';
import 'mugre_page.dart';
import 'residuos_page.dart';

const Color verde = Color(0xFF2B6F4C);
const Color verdeOscuro = Color(0xFF184734);
const Color acento = Color(0xFFCB8C44);
const Color tinta = Color(0xFF5C5748);
const Color crema = Color(0xFFF8F5EF);

/// Va en todo juego donde el agua sale "limpia": un nino puede intentarlo en
/// la casa, y el filtro no quita los microbios.
const String avisoAgua = 'Ojo: el agua filtrada todavía puede tener '
    'microbios. Antes de tomarla, un adulto debe hervirla.';

class JuegosPage extends StatefulWidget {
  const JuegosPage({super.key});

  @override
  State<JuegosPage> createState() => _JuegosPageState();
}

class _JuegosPageState extends State<JuegosPage> {
  /// Una sola voz para todos los juegos: configurarla cuesta, y dos voces a la
  /// vez se pisarian.
  final VoiceService _voz = VoiceService();
  int _sacos = 0;

  @override
  void initState() {
    super.initState();
    Sonidos.preparar();
    unawaited(_leerSacos());
  }

  Future<void> _leerSacos() async {
    final sacos = (await ProgresoHorno.leer()).sacos;
    if (mounted) {
      setState(() => _sacos = sacos);
    }
  }

  @override
  void dispose() {
    unawaited(_voz.callar());
    super.dispose();
  }

  Future<void> _abrir(Widget Function(VoiceService voz) juego) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (BuildContext context) => juego(_voz)),
    );
    // Al volver del horno puede haber un saco mas.
    await _leerSacos();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: crema,
      appBar: AppBar(
        title: const Text('Juegos'),
        backgroundColor: verde,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          const Text(
            'Aprende jugando cómo la cascarilla de café ayuda a limpiar el '
            'agua.',
            style: TextStyle(fontSize: 15, color: tinta, height: 1.4),
          ),
          const SizedBox(height: 16),
          _TarjetaJuego(
            titulo: 'Arma tu filtro',
            descripcion: 'Ayuda a Gotita a limpiarse.',
            icono: Icons.water_drop,
            color: const Color(0xFF3B7EA1),
            onTap: () => _abrir((VoiceService voz) => FiltroPage(voz: voz)),
          ),
          _TarjetaJuego(
            titulo: 'Horno de biochar',
            descripcion: _sacos == 0
                ? 'Vuelve carbón la cascarilla.'
                : 'Vuelve carbón la cascarilla. Tienes $_sacos '
                    '${_sacos == 1 ? 'saco' : 'sacos'}.',
            icono: Icons.local_fire_department,
            color: acento,
            onTap: () => _abrir((VoiceService voz) => HornoPage(voz: voz)),
          ),
          _TarjetaJuego(
            titulo: 'Atrapa la mugre',
            descripcion: 'El carbón atrapa la suciedad.',
            icono: Icons.bubble_chart,
            color: const Color(0xFF3A3531),
            onTap: () => _abrir((VoiceService voz) => MugrePage(voz: voz)),
          ),
          _TarjetaJuego(
            titulo: '¿A dónde va?',
            descripcion: 'Ordena lo que sobra en la finca.',
            icono: Icons.recycling,
            color: verde,
            onTap: () => _abrir((VoiceService voz) => ResiduosPage(voz: voz)),
          ),
        ],
      ),
    );
  }
}

class _TarjetaJuego extends StatelessWidget {
  const _TarjetaJuego({
    required this.titulo,
    required this.descripcion,
    required this.icono,
    required this.color,
    required this.onTap,
  });

  final String titulo;
  final String descripcion;
  final IconData icono;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: <Widget>[
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(icono, color: Colors.white, size: 36),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        titulo,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: verdeOscuro,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        descripcion,
                        style: const TextStyle(fontSize: 13.5, color: tinta),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.play_circle_fill, color: verde, size: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Lo comun a los cuatro juegos: la instruccion se oye sola al entrar, se
/// puede volver a oir, y la voz se calla al salir.
class PantallaDeJuego extends StatefulWidget {
  const PantallaDeJuego({
    super.key,
    required this.titulo,
    required this.instruccion,
    required this.voz,
    required this.child,
    this.leerAlEntrar = true,
  });

  final String titulo;

  /// Lo que se dice en voz alta. Quien no sabe leer juega solo con esto.
  final String instruccion;
  final VoiceService voz;
  final Widget child;

  /// Falso cuando el juego decide que decir al entrar despues de cargar algo:
  /// si no, las dos lecturas se pisarian.
  final bool leerAlEntrar;

  @override
  State<PantallaDeJuego> createState() => _PantallaDeJuegoState();
}

class _PantallaDeJuegoState extends State<PantallaDeJuego> {
  @override
  void initState() {
    super.initState();
    if (widget.leerAlEntrar) {
      unawaited(widget.voz.leer(widget.instruccion));
    }
  }

  @override
  void dispose() {
    unawaited(widget.voz.callar());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: crema,
      appBar: AppBar(
        title: Text(widget.titulo),
        backgroundColor: verde,
        foregroundColor: Colors.white,
        actions: <Widget>[
          IconButton(
            tooltip: 'Escuchar otra vez',
            onPressed: () => unawaited(widget.voz.leer(widget.instruccion)),
            icon: const Icon(Icons.volume_up_rounded),
          ),
        ],
      ),
      body: SafeArea(child: widget.child),
    );
  }
}

/// Muestra como le fue y lo dice en voz alta. Devuelve true si quiere jugar
/// otra vez; cerrar la hoja con "atras" cuenta como volver a los juegos.
///
/// [estrellas] en 0 es perder: se ven las tres vacias.
Future<bool> mostrarResultado(
  BuildContext context, {
  required VoiceService voz,
  required int estrellas,
  required String titulo,
  required String dato,
  bool conAgua = false,
}) async {
  Sonidos.tocar(
    estrellas == 3
        ? Sonido.ganar
        : estrellas == 0
            ? Sonido.perder
            : Sonido.acierto,
  );
  unawaited(voz.leer('$titulo $dato${conAgua ? ' $avisoAgua' : ''}'));
  final otraVez = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    // Llega en medio de juegos de tocar rapido: el toque que sigue caeria
    // fuera de la hoja y la cerraria sin dejar ver el resultado ni el aviso
    // de hervir el agua. Se cierra con sus botones, o con "atras".
    isDismissible: false,
    enableDrag: false,
    backgroundColor: crema,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (BuildContext context) => _Resultado(
      estrellas: estrellas,
      titulo: titulo,
      dato: dato,
      conAgua: conAgua,
    ),
  );
  unawaited(voz.callar());
  return otraVez ?? false;
}

class _Resultado extends StatelessWidget {
  const _Resultado({
    required this.estrellas,
    required this.titulo,
    required this.dato,
    required this.conAgua,
  });

  final int estrellas;
  final String titulo;
  final String dato;
  final bool conAgua;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Semantics(
              label: '$estrellas de 3 estrellas',
              child: ExcludeSemantics(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List<Widget>.generate(
                    3,
                    (int i) => Icon(
                      i < estrellas
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      size: 52,
                      color: acento,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              titulo,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: verdeOscuro,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFE7F1EA),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                dato,
                style: const TextStyle(
                  fontSize: 15,
                  color: verdeOscuro,
                  height: 1.4,
                ),
              ),
            ),
            if (conAgua) ...<Widget>[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFDF2E0),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(Icons.warning_amber_rounded, color: Color(0xFFA76A28)),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        avisoAgua,
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xFF5D3B1F),
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: verde,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () => Navigator.of(context).pop(true),
              icon: const Icon(Icons.replay_rounded),
              label: const Text(
                'Jugar otra vez',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text(
                'Otros juegos',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: tinta,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Boton grande de accion, igual en todos los juegos: 56 dp de alto, que un
/// dedo pequeno no falla.
class BotonJuego extends StatelessWidget {
  const BotonJuego({
    super.key,
    required this.texto,
    required this.icono,
    required this.onPressed,
    this.color = verde,
  });

  final String texto;
  final IconData icono;
  final VoidCallback? onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: color,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        onPressed: onPressed,
        icon: Icon(icono),
        label: Text(
          texto,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}
