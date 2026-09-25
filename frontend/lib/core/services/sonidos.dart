import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Cada uno es `assets/sonidos/<nombre>.wav`, generado por
/// `tool/sonidos.dart`.
enum Sonido {
  toque,
  atrapar,
  acierto,
  error,
  ganar,
  perder,
  agua,
  viento,
  fuego
}

/// Efectos cortos de los juegos, con el reproductor del propio telefono.
///
/// Un reproductor por efecto, cargado una sola vez y vivo mientras viva la
/// app: cargar el .wav en cada toque sonaria tarde.
class Sonidos {
  Sonidos._();

  /// Las pruebas lo apagan: ahi no hay telefono con que sonar.
  static bool activos = true;

  // ponytail: un solo volumen para todo. Si algun efecto tapa la voz que lee
  // las instrucciones, se baja aqui (0..1).
  static const double _volumen = 0.6;

  static final Map<Sonido, Future<AudioPlayer>> _cargados =
      <Sonido, Future<AudioPlayer>>{};

  /// Carga todos de una vez, para que el primer toque no suene tarde.
  static void preparar() {
    if (!activos) {
      return;
    }
    for (final sonido in Sonido.values) {
      unawaited(
        _cargar(sonido).then<void>(
          (_) {},
          onError: (Object error) => debugPrint('[sonidos] $sonido: $error'),
        ),
      );
    }
  }

  /// Suena y no espera. Un efecto que falla no puede tumbar un juego: el
  /// error se queda en el log.
  static void tocar(Sonido sonido) {
    if (!activos) {
      return;
    }
    unawaited(() async {
      try {
        final reproductor = await _cargar(sonido);
        // Desde el principio aunque el anterior siga sonando: al tapar el
        // horno rapido, cada toque tiene que oirse.
        await reproductor.stop();
        await reproductor.resume();
      } catch (error) {
        debugPrint('[sonidos] $sonido: $error');
      }
    }());
  }

  static Future<AudioPlayer> _cargar(Sonido sonido) =>
      _cargados[sonido] ??= () async {
        final reproductor = AudioPlayer();
        // Sin esto cada efecto le pide el foco de audio al telefono: pausaria
        // la musica de otra app y podria cortar la voz que lee.
        await reproductor.setAudioContext(
          AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers)
              .build(),
        );
        await reproductor.setPlayerMode(PlayerMode.lowLatency);
        await reproductor.setReleaseMode(ReleaseMode.stop);
        await reproductor.setVolume(_volumen);
        await reproductor.setSource(AssetSource('sonidos/${sonido.name}.wav'));
        return reproductor;
      }();
}
