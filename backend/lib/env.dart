import 'dart:io';

/// Lee una variable del entorno del proceso y, si no existe, del archivo .env.
String env(String key, [String fallback = '']) {
  final fromProcess = Platform.environment[key]?.trim();
  if (fromProcess != null && fromProcess.isNotEmpty) {
    return _unquote(fromProcess);
  }

  final fromFile = _dotEnv()[key];
  return (fromFile == null || fromFile.isEmpty) ? fallback : fromFile;
}

String _unquote(String value) {
  if (value.length >= 2 &&
      ((value.startsWith("'") && value.endsWith("'")) ||
          (value.startsWith('"') && value.endsWith('"')))) {
    return value.substring(1, value.length - 1);
  }
  return value;
}

Map<String, String>? _cache;

Map<String, String> _dotEnv() {
  if (_cache != null) {
    return _cache!;
  }

  final values = <String, String>{};
  for (final path in const <String>['.env', 'backend/.env']) {
    final file = File(path);
    if (!file.existsSync()) {
      continue;
    }

    for (final rawLine in file.readAsLinesSync()) {
      final line = rawLine.trim();
      final separator = line.indexOf('=');
      if (line.isEmpty || line.startsWith('#') || separator <= 0) {
        continue;
      }
      values[line.substring(0, separator).trim()] =
          _unquote(line.substring(separator + 1).trim());
    }

    if (values.isNotEmpty) {
      break;
    }
  }

  return _cache = values;
}
