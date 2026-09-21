#!/usr/bin/env bash
# Levanta el backend (Dart) y el frontend (Flutter Web) juntos para pruebas locales.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKEND_DIR="$ROOT_DIR/backend"
FRONTEND_DIR="$ROOT_DIR/frontend"

BACKEND_PORT="${BACKEND_PORT:-8080}"
WEB_PORT="${WEB_PORT:-8081}"

if [ ! -f "$BACKEND_DIR/.env" ]; then
  echo "Falta backend/.env. Copia backend/.env.example a backend/.env y completa las claves." >&2
  exit 1
fi

BACKEND_PID=""
cleanup() {
  if [ -n "$BACKEND_PID" ] && kill -0 "$BACKEND_PID" 2>/dev/null; then
    echo "==> Deteniendo backend (pid $BACKEND_PID)..."
    kill "$BACKEND_PID" 2>/dev/null || true
    wait "$BACKEND_PID" 2>/dev/null || true
  fi
}
trap cleanup EXIT INT TERM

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

echo "==> Levantando la app web en http://localhost:${WEB_PORT}"
echo "    Backend local: http://localhost:${BACKEND_PORT}"
echo "    Ctrl+C detiene la app web y el backend."
cd "$FRONTEND_DIR"
flutter run -d web-server \
  --web-hostname=0.0.0.0 \
  --web-port="$WEB_PORT" \
  --dart-define=BACKEND_BASE_URL="http://localhost:${BACKEND_PORT}"
