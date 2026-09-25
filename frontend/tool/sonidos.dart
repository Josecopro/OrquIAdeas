// Genera los efectos de sonido de los juegos en assets/sonidos/.
//
//   cd frontend && dart run tool/sonidos.dart
//
// Se sintetizan en vez de bajarlos de internet: no hay licencia que revisar y
// cambiar un sonido es cambiar un numero aqui. Los .wav generados van al repo.
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

const int _muestras = 22050;

void main() {
  final sonidos = <String, List<double>>{
    // Un "pop" corto: tocar un material, tapar el horno.
    'toque': _mezcla(0.1, (s) => s.tono(0, 0.1, 520, 260, caida: 45)),
    // Sube de tono: la mugre se va para adentro del carbon.
    'atrapar': _mezcla(0.18, (s) => s.tono(0, 0.18, 300, 1000, caida: 18)),
    'acierto': _mezcla(0.5, (s) {
      s.tono(0, 0.35, 784, 784, caida: 9, brillo: 0.3);
      s.tono(0.09, 0.4, 1047, 1047, caida: 8, brillo: 0.3);
    }),
    // Grave y suave: equivocarse no debe asustar a un nino.
    'error': _mezcla(0.42, (s) {
      s.tono(0, 0.2, 196, 196, caida: 6, brillo: 0.5);
      s.tono(0.17, 0.25, 147, 147, caida: 6, brillo: 0.5);
    }),
    'ganar': _mezcla(0.9, (s) {
      const notas = <double>[523, 659, 784];
      for (var i = 0; i < notas.length; i++) {
        s.tono(i * 0.1, 0.3, notas[i], notas[i], caida: 8, brillo: 0.4);
      }
      s.tono(0.3, 0.6, 1047, 1047, caida: 4, brillo: 0.4);
    }),
    'perder': _mezcla(0.95, (s) {
      s.tono(0, 0.24, 392, 392, caida: 5, brillo: 0.5);
      s.tono(0.22, 0.24, 349, 349, caida: 5, brillo: 0.5);
      s.tono(0.44, 0.5, 311, 262, caida: 4, brillo: 0.5);
    }),
    // Chorro de agua con burbujas; dura lo que se llena el vaso.
    'agua': _mezcla(1.7, (s) {
      s.ruido(0, 1.7, 900, 900, volumen: 2, entrada: 0.1, salida: 0.4);
      final azar = Random(3);
      for (var i = 0; i < 16; i++) {
        final f = 400 + azar.nextDouble() * 500;
        s.tono(azar.nextDouble() * 1.5, 0.08, f, f * 1.6,
            caida: 30, volumen: 0.6);
      }
    }),
    // La rafaga que se cuela en el horno.
    'viento': _mezcla(0.7, (s) {
      s.ruido(0, 0.7, 300, 1500, volumen: 1, entrada: 0.35, salida: 0.35);
    }),
    // "Fuum": el horno prende.
    'fuego': _mezcla(0.6, (s) {
      s.ruido(0, 0.6, 250, 250, volumen: 1, entrada: 0.02, salida: 0.5);
      s.tono(0, 0.4, 80, 50, caida: 7, volumen: 0.8);
    }),
  };

  final carpeta = Directory('assets/sonidos')..createSync(recursive: true);
  for (final MapEntry(key: nombre, value: onda) in sonidos.entries) {
    final archivo = File('${carpeta.path}/$nombre.wav')
      ..writeAsBytesSync(_wav(onda));
    stdout.writeln('${archivo.path}  ${archivo.lengthSync()} bytes');
  }
}

List<double> _mezcla(double segundos, void Function(_Pista s) componer) {
  final pista = _Pista(List<double>.filled((segundos * _muestras).ceil(), 0));
  componer(pista);
  // Todos al mismo pico: ninguno suena mucho mas duro que los otros.
  final pico = pista.onda.map((double m) => m.abs()).reduce(max);
  return pista.onda.map((double m) => m / pico * 0.8).toList();
}

class _Pista {
  _Pista(this.onda);

  final List<double> onda;

  /// Una nota que va de [desde] a [hasta] Hz y se apaga sola. [brillo] suma
  /// armonicos: sin ellos una nota pura suena a pitido de examen de oido.
  void tono(
    double inicio,
    double duracion,
    double desde,
    double hasta, {
    required double caida,
    double brillo = 0,
    double volumen = 1,
  }) {
    final primera = (inicio * _muestras).round();
    final total = (duracion * _muestras).round();
    var fase = 0.0;
    for (var i = 0; i < total && primera + i < onda.length; i++) {
      final t = i / _muestras;
      final f = desde * pow(hasta / desde, i / total);
      fase += 2 * pi * f / _muestras;
      // 5 ms de entrada y 30 de salida: sin ellas, la nota empieza o se corta
      // con un clic.
      final envolvente = min(1.0, t / 0.005) *
          min(1.0, (duracion - t) / 0.03) *
          exp(-t * caida);
      final muestra =
          sin(fase) + brillo * sin(2 * fase) + brillo * brillo * sin(3 * fase);
      onda[primera + i] += volumen * envolvente * muestra;
    }
  }

  /// Ruido filtrado: agua, viento, fuego. El filtro va de [desde] a [hasta]
  /// Hz y vuelve, para que suene a algo que se mueve.
  void ruido(
    double inicio,
    double duracion,
    double desde,
    double hasta, {
    required double volumen,
    required double entrada,
    required double salida,
  }) {
    final azar = Random(7);
    final primera = (inicio * _muestras).round();
    final total = (duracion * _muestras).round();
    var filtrado = 0.0;
    for (var i = 0; i < total && primera + i < onda.length; i++) {
      final t = i / _muestras;
      final corte = desde + (hasta - desde) * sin(pi * i / total);
      final alfa = 1 - exp(-2 * pi * corte / _muestras);
      filtrado += alfa * (azar.nextDouble() * 2 - 1 - filtrado);
      final envolvente =
          min(1.0, t / entrada) * min(1.0, (duracion - t) / salida);
      onda[primera + i] += volumen * envolvente * filtrado;
    }
  }
}

/// PCM de 16 bits, mono. WAV y no MP3: el MP3 trae un silencio al principio
/// que haria sonar tarde el toque.
Uint8List _wav(List<double> onda) {
  final datos = ByteData(44 + onda.length * 2);
  void texto(int en, String s) {
    for (var i = 0; i < s.length; i++) {
      datos.setUint8(en + i, s.codeUnitAt(i));
    }
  }

  texto(0, 'RIFF');
  datos.setUint32(4, 36 + onda.length * 2, Endian.little);
  texto(8, 'WAVE');
  texto(12, 'fmt ');
  datos
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, _muestras, Endian.little)
    ..setUint32(28, _muestras * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  texto(36, 'data');
  datos.setUint32(40, onda.length * 2, Endian.little);
  for (var i = 0; i < onda.length; i++) {
    datos.setInt16(44 + i * 2, (onda[i] * 32767).round(), Endian.little);
  }
  return datos.buffer.asUint8List();
}
