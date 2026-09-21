#!/usr/bin/env bash
# Levanta el backend local y corre la app contra el.
#
#   ./run-dev.sh            en el navegador
#   ./run-dev.sh movil      en el telefono conectado por USB
#
# Para probar contra el backend de produccion no hace falta este script:
# basta `cd frontend && flutter run`.
set -euo pipefail

TARGET="${1:-web}"
case "$TARGET" in
  web|movil) ;;
  *) echo "Uso: $0 [web|movil]" >&2; exit 1 ;;
esac

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKEND_DIR="$ROOT_DIR/backend"
FRONTEND_DIR="$ROOT_DIR/frontend"

BACKEND_PORT="${BACKEND_PORT:-8080}"
WEB_PORT="${WEB_PORT:-8081}"
ADB="$(command -v adb || echo "${ANDROID_HOME:-$HOME/Android/Sdk}/platform-tools/adb")"

if [ ! -f "$BACKEND_DIR/.env" ]; then
  echo "Falta backend/.env. Copia backend/.env.example a backend/.env y completa las claves." >&2
  exit 1
fi

DEVICE=""
if [ "$TARGET" = "movil" ]; then
  if [ ! -x "$ADB" ]; then
    echo "No encuentro adb. Instala platform-tools del SDK de Android." >&2
    exit 1
  fi
  DEVICE="$("$ADB" devices | awk '$2 == "device" { print $1; exit }')"
  if [ -z "$DEVICE" ]; then
    echo "No hay ningun telefono conectado." >&2
    echo "  1. Enchufalo por USB." >&2
    echo "  2. Ajustes > Opciones de desarrollador > Depuracion por USB." >&2
    echo "  3. Acepta el aviso que sale en la pantalla del telefono." >&2
    echo "  Comprueba con: $ADB devices" >&2
    exit 1
  fi
  echo "==> Telefono: $DEVICE"
fi

BACKEND_PID=""
cleanup() {
  if [ -n "$DEVICE" ]; then
    "$ADB" -s "$DEVICE" reverse --remove "tcp:$BACKEND_PORT" 2>/dev/null || true
  fi
  if [ -n "$BACKEND_PID" ] && kill -0 "$BACKEND_PID" 2>/dev/null; then
    echo "==> Deteniendo backend (pid $BACKEND_PID)..."
    kill "$BACKEND_PID" 2>/dev/null || true
    wait "$BACKEND_PID" 2>/dev/null || true
  fi
}
trap cleanup EXIT INT TERM

# Si algo ya escucha en el puerto, el health check de mas abajo daria por
# bueno *ese* servidor y la app acabaria hablando con el que no es.
if curl -sf "http://localhost:${BACKEND_PORT}/health" >/dev/null 2>&1; then
  echo "Ya hay algo escuchando en el puerto ${BACKEND_PORT}." >&2
  echo "Cierralo, o arranca con otro puerto: BACKEND_PORT=8082 $0 $TARGET" >&2
  exit 1
fi

echo "==> Iniciando backend en el puerto $BACKEND_PORT"
(
  cd "$BACKEND_DIR"
  set -a
  source .env
  set +a
  export PORT="$BACKEND_PORT"
  dart run lib/server.dart
) &
BACKEND_PID=$!

echo "==> Esperando a que el backend responda..."
for i in $(seq 1 30); do
  if curl -sf "http://localhost:${BACKEND_PORT}/health" >/dev/null 2>&1; then
    echo "    Backend listo."
    break
  fi
  if ! kill -0 "$BACKEND_PID" 2>/dev/null; then
    echo "El backend se cerro inesperadamente. Revisa backend/.env." >&2
    exit 1
  fi
  if [ "$i" -eq 30 ]; then
    echo "El backend no respondio a tiempo." >&2
    exit 1
  fi
  sleep 1
done

echo "==> Instalando dependencias del frontend"
(cd "$FRONTEND_DIR" && flutter pub get)
cd "$FRONTEND_DIR"

if [ "$TARGET" = "movil" ]; then
  # El telefono no ve el localhost del PC: son dos maquinas distintas. adb
  # reverse abre un tunel para que localhost:PUERTO dentro del telefono salga
  # al backend de esta maquina, sin tener que averiguar la IP de la red local.
  "$ADB" -s "$DEVICE" reverse "tcp:$BACKEND_PORT" "tcp:$BACKEND_PORT" >/dev/null
  echo "==> Corriendo en $DEVICE contra http://localhost:${BACKEND_PORT}"
  echo "    r = hot reload, R = hot restart, q = salir."
  flutter run -d "$DEVICE" \
    --dart-define=BACKEND_BASE_URL="http://localhost:${BACKEND_PORT}"
else
  echo "==> Levantando la app web en http://localhost:${WEB_PORT}"
  echo "    Backend local: http://localhost:${BACKEND_PORT}"
  echo "    Ctrl+C detiene la app y el backend."
  flutter run -d web-server \
    --web-hostname=0.0.0.0 \
    --web-port="$WEB_PORT" \
    --dart-define=BACKEND_BASE_URL="http://localhost:${BACKEND_PORT}"
fi
