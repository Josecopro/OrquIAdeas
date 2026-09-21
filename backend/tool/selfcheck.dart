// Chequeo minimo: dart run --enable-asserts tool/selfcheck.dart
import '../lib/data/supabase_repository.dart';

void main() {
  assert(normalizeDeviceId('  a1b2c3d4e5f60718a1b2c3d4e5f60718  ') ==
      'a1b2c3d4e5f60718a1b2c3d4e5f60718');
  assert(normalizeDeviceId('9f8e-7d6c-5b4a-3928-1706') ==
      '9f8e-7d6c-5b4a-3928-1706');

  final bad = <String>['', 'corto', 'tiene espacios aqui dentro xx',
      'punto.y.coma;drop', 'x' * 65];
  for (final value in bad) {
    try {
      normalizeDeviceId(value);
      throw StateError('normalizeDeviceId acepto "$value"');
    } on FormatException {
      // esperado
    }
  }

  print('selfcheck OK');
}
