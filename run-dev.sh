#!/usr/bin/env bash
# Corre la app contra el backend de produccion si esta sano, y si no levanta
# el backend local.
#
#   ./run-dev.sh              en el navegador
#   ./run-dev.sh movil        en el telefono conectado por USB
#   BACKEND=local ./run-dev.sh   fuerza el backend local, sin preguntarle a Render
#
# "Sano" es que /health diga llm y db en true. Un backend que responde pero sin
# claves contesta igual y deja al desarrollador persiguiendo un fantasma.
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
PROD_URL="${PROD_URL:-https://orquiadeas.onrender.com}"
ADB="$(command -v adb || echo "${ANDROID_HOME:-$HOME/Android/Sdk}/platform-tools/adb")"

USE_LOCAL=true
BACKEND_URL="http://localhost:${BACKEND_PORT}"

if [ "${BACKEND:-}" != "local" ]; then
  # El free tier de Render duerme el servicio a los 15 minutos y el arranque en
  # frio son ~30 s: por eso el timeout es largo y no 5 segundos.
  echo "==> Probando $PROD_URL (hasta ~30 s si esta dormido)"
  HEALTH="$(curl -sf -m 90 "$PROD_URL/health" 2>/dev/null || true)"
  if grep -q '"llm":true' <<<"$HEALTH" && grep -q '"db":true' <<<"$HEALTH"; then
    USE_LOCAL=false
    BACKEND_URL="$PROD_URL"
    echo "    Produccion sana. La app va contra Render."
  else
    echo "    Produccion no sirve (${HEALTH:-sin respuesta}). Levanto el backend local."
  fi
fi

if [ "$USE_LOCAL" = true ] && [ ! -f "$BACKEND_DIR/.env" ]; then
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
TUNNEL=false
cleanup() {
  if [ "$TUNNEL" = true ]; then
    "$ADB" -s "$DEVICE" reverse --remove "tcp:$BACKEND_PORT" 2>/dev/null || true
  fi
  if [ -n "$BACKEND_PID" ] && kill -0 "$BACKEND_PID" 2>/dev/null; then
    echo "==> Deteniendo backend (pid $BACKEND_PID)..."
    kill "$BACKEND_PID" 2>/dev/null || true
    wait "$BACKEND_PID" 2>/dev/null || true
  fi
}
trap cleanup EXIT INT TERM

if [ "$USE_LOCAL" = true ]; then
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
fi

echo "==> Instalando dependencias del frontend"
(cd "$FRONTEND_DIR" && flutter pub get)
cd "$FRONTEND_DIR"

if [ "$TARGET" = "movil" ]; then
  if [ "$USE_LOCAL" = true ]; then
    # El telefono no ve el localhost del PC: son dos maquinas distintas. adb
    # reverse abre un tunel para que localhost:PUERTO dentro del telefono salga
    # al backend de esta maquina, sin tener que averiguar la IP de la red local.
    # Contra Render no hace falta: el telefono llega solo por internet.
    "$ADB" -s "$DEVICE" reverse "tcp:$BACKEND_PORT" "tcp:$BACKEND_PORT" >/dev/null
    TUNNEL=true
  fi
  echo "==> Corriendo en $DEVICE contra $BACKEND_URL"
  echo "    r = hot reload, R = hot restart, q = salir."
  flutter run -d "$DEVICE" --dart-define=BACKEND_BASE_URL="$BACKEND_URL"
else
  echo "==> Levantando la app web en http://localhost:${WEB_PORT}"
  echo "    Backend: $BACKEND_URL"
  echo "    Ctrl+C detiene la app$([ "$USE_LOCAL" = true ] && echo ' y el backend')."
  flutter run -d web-server \
    --web-hostname=0.0.0.0 \
    --web-port="$WEB_PORT" \
    --dart-define=BACKEND_BASE_URL="$BACKEND_URL"
fi
