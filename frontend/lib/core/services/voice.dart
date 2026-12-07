import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Idiomas de voz que se prueban, en orden. Los usuarios son caficultores
/// colombianos: una voz en ingles leyendo espanol no se entiende.
const List<String> _idiomas = <String>['es-CO', 'es-MX', 'es-US', 'es-ES'];

/// Deja el Markdown en algo que se pueda leer en voz alta.
///
/// Las respuestas del modelo vienen en Markdown porque la pantalla las pinta
/// con flutter_markdown_plus. Sin limpiarlas, el lector dice "asterisco
/// asterisco biofiltro asterisco asterisco".
String textoParaVoz(String markdown) {
  var texto = markdown;

  // Un bloque de codigo leido en voz alta no le sirve a nadie.
  texto = texto.replaceAll(RegExp(r'```[\s\S]*?```'), ' ');
  texto = texto.replaceAllMapped(RegExp(r'`([^`]*)`'), (m) => m[1] ?? '');

  // De un enlace se lee el texto, nunca la URL.
  texto = texto.replaceAllMapped(
    RegExp(r'!?\[([^\]]*)\]\([^)]*\)'),
    (m) => m[1] ?? '',
  );

  // Marcas que solo existen al principio de la linea.
  texto = texto.replaceAll(
      RegExp(r'^[ \t]*([-*_])\1{2,}[ \t]*$', multiLine: true), ' ');
  texto = texto.replaceAll(RegExp(r'^[ \t]*#{1,6}[ \t]*', multiLine: true), '');
  texto = texto.replaceAll(RegExp(r'^[ \t]*>[ \t]?', multiLine: true), '');
  texto = texto.replaceAll(RegExp(r'^[ \t]*[-*+][ \t]+', multiLine: true), '');
  texto =
      texto.replaceAll(RegExp(r'^[ \t]*\d+[.)][ \t]+', multiLine: true), '');

  // Enfasis. El guion bajo solo cuenta pegado a un borde de palabra, para no
  // partir nombres como device_id.
  texto = texto.replaceAll(RegExp(r'\*{1,3}'), '');
  texto = texto.replaceAllMapped(
    RegExp(r'(?<![\w])_{1,3}([^_\n]+)_{1,3}(?![\w])'),
    (m) => m[1] ?? '',
  );

  texto = texto.replaceAll(RegExp(r'[ \t]+'), ' ');
  texto = texto.replaceAll(RegExp(r'\n{2,}'), '\n');
  return texto.trim();
}

/// Dictado y lectura en voz alta, los dos con lo que trae el propio telefono.
/// No hay servicio remoto detras: ni clave, ni costo, ni viaje al backend.
class VoiceService {
  VoiceService({SpeechToText? speech, FlutterTts? tts})
      : _speech = speech ?? SpeechToText(),
        _tts = tts ?? FlutterTts();

  final SpeechToText _speech;
  final FlutterTts _tts;

  bool _listo = false;
  bool _vozLista = false;

  /// Solo en web: la lectura en curso, que se completa cuando el navegador
  /// avisa que termino, fallo o se corto.
  Completer<void>? _sonando;
  String? _idiomaDictado;
  VoidCallback? _alDejarDeEscuchar;

  bool get escuchando => _speech.isListening;

  /// Arranca el reconocedor. Devuelve false si el telefono no puede escuchar:
  /// sin servicios de reconocimiento, o con el permiso de microfono negado.
  ///
  /// Se llama al tocar el microfono y no al abrir la app: `initialize` pide el
  /// permiso, y pedirlo antes de que el usuario haya mostrado interes es la
  /// forma mas rapida de que lo niegue.
  Future<bool> preparar() async {
    if (_listo) {
      return true;
    }

    _listo = await _speech.initialize(
      onError: (error) => debugPrint('[voz] ${error.errorMsg}'),
      // `done` llega tanto si entendio algo como si el usuario se quedo
      // callado. Sin escucharlo, un dictado vacio deja la pantalla diciendo
      // "escuchando" para siempre.
      onStatus: (estado) {
        if (estado == SpeechToText.doneStatus) {
          final callback = _alDejarDeEscuchar;
          _alDejarDeEscuchar = null;
          callback?.call();
        }
      },
    );
    if (!_listo) {
      return false;
    }

    _idiomaDictado = await _buscarIdiomaDictado();
    return true;
  }

  /// [onTexto] llega varias veces mientras se habla: la ultima con
  /// `esFinal` en true. [onFin] avisa de que el reconocedor se apago, con o
  /// sin haber entendido nada, para que la pantalla no quede en "escuchando".
  Future<void> escuchar({
    required void Function(String texto, bool esFinal) onTexto,
    required VoidCallback onFin,
  }) async {
    _alDejarDeEscuchar = onFin;
    await _speech.listen(
      onResult: (resultado) =>
          onTexto(resultado.recognizedWords, resultado.finalResult),
      listenOptions: SpeechListenOptions(
        localeId: _idiomaDictado,
        partialResults: true,
        cancelOnError: true,
        // Tres segundos de silencio, no dos: quien piensa la frase mientras la
        // dice se come los cortes a mitad de idea.
        pauseFor: const Duration(seconds: 3),
        listenFor: const Duration(seconds: 30),
      ),
    );
  }

  /// Corta el dictado y devuelve lo que se haya entendido hasta ahora.
  Future<String> dejarDeEscuchar() async {
    _alDejarDeEscuchar = null;
    await _speech.stop();
    return _speech.lastRecognizedWords.trim();
  }

  /// Lee el texto y **no vuelve hasta que termina**, o hasta que [callar] o
  /// otra lectura lo corten.
  ///
  /// Esperar aqui, en vez de avisar por callback, es lo que hace que tocar el
  /// altavoz de un mensaje mientras suena otro no deje el primero marcado como
  /// si siguiera sonando: quien llama compara contra su propio indice cuando
  /// esto vuelve.
  Future<void> leer(String markdown) async {
    if (!_vozLista) {
      _vozLista = await _configurarVoz();
    }

    final texto = textoParaVoz(markdown);
    if (texto.isEmpty) {
      return;
    }
    await _tts.stop();
    if (!kIsWeb) {
      await _tts.speak(texto);
      return;
    }

    // flutter_tts en web tiene dos trampas que dejaban un juego colgado para
    // siempre. stop() avisa el corte por evento, un momento despues, y un
    // speak() que llega antes de ese aviso se ignora sin error. Y speak() no
    // vuelve nunca si la lectura se corta o falla. Por eso se espera el aviso
    // del corte, y la lectura vuelve con lo que pase primero: el fin, el
    // error, o un tope por si el navegador no avisa nada.
    await _sonando?.future
        .timeout(const Duration(milliseconds: 500), onTimeout: () {});
    final fin = _sonando = Completer<void>();
    await Future.any(<Future<void>>[_tts.speak(texto), fin.future]).timeout(
      Duration(milliseconds: 4000 + 120 * texto.length),
      onTimeout: () {},
    );
  }

  void _seAcabo() {
    final sonando = _sonando;
    if (sonando != null && !sonando.isCompleted) {
      sonando.complete();
    }
  }

  Future<void> callar() => _tts.stop();

  /// El primer idioma espanol que el reconocedor tenga instalado. Sin esto, un
  /// telefono configurado en ingles transcribe fonetica en vez de palabras.
  Future<String?> _buscarIdiomaDictado() async {
    final disponibles = await _speech.locales();
    for (final preferido in _idiomas) {
      for (final locale in disponibles) {
        if (locale.localeId.replaceAll('_', '-').toLowerCase() ==
            preferido.toLowerCase()) {
          return locale.localeId;
        }
      }
    }
    for (final locale in disponibles) {
      if (locale.localeId.toLowerCase().startsWith('es')) {
        return locale.localeId;
      }
    }
    return null;
  }

  /// Devuelve false si no encontro voz en espanol, para volver a buscarla en
  /// la proxima lectura: Chrome carga sus voces despues de abrir la pagina, y
  /// la primera lectura las encuentra vacias.
  Future<bool> _configurarVoz() async {
    var espanol = false;
    for (final idioma in _idiomas) {
      if (await _tts.isLanguageAvailable(idioma) == true) {
        await _tts.setLanguage(idioma);
        espanol = true;
        break;
      }
    }
    if (kIsWeb) {
      _tts
        ..setCompletionHandler(_seAcabo)
        ..setCancelHandler(_seAcabo)
        ..setErrorHandler((Object? _) => _seAcabo());
    }
    // ponytail: velocidad normal de la plataforma. Si los caficultores dicen
    // que va rapido, este es el numero que se baja (0.5 = normal, 0..1).
    await _tts.setSpeechRate(0.5);
    // Sin esto, speak() vuelve en cuanto empieza a sonar y la pantalla no
    // sabria nunca cuando se acabo la lectura.
    await _tts.awaitSpeakCompletion(true);
    return espanol;
  }
}
