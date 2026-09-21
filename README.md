# OrquIAdeas

Asistente de chat para pequenos caficultores sobre aprovechamiento de la
cascarilla de cafe: biofiltros de bajo costo, carbon activado artesanal y
reutilizacion de agua.

App movil en Flutter (mobile first) con un backend Dart que habla con DeepSeek
y guarda las conversaciones en Supabase. Sin login: la cuenta es el telefono.

| | |
|---|---|
| Backend | https://orquiadeas.onrender.com |
| Web | https://josecopro.github.io/OrquIAdeas/ |
| APK | [Releases](https://github.com/Josecopro/OrquIAdeas/releases) |

## Estructura

```
OrquIAdeas
├── frontend/              app Flutter (paquete: orquiadeas)
│   └── lib
│       ├── core/          config, red y sesion
│       │   ├── config/app_config.dart
│       │   ├── network/api_client.dart
│       │   └── services/  ai_service.dart, session.dart
│       ├── features/
│       │   ├── chat/      data/ domain/ presentation/
│       │   └── onboarding/
│       └── main.dart
├── backend/               API Dart con shelf (paquete: orquiadeas_backend)
│   ├── lib
│   │   ├── server.dart
│   │   ├── api/           routes.dart, handlers/, json.dart
│   │   ├── ai/            llm_client.dart
│   │   ├── data/          supabase_repository.dart
│   │   └── models/
│   ├── tool/selfcheck.dart
│   ├── supabase_schema.sql
│   └── Dockerfile
├── rag_scripts/           ingesta a Pinecone (todavia sin conectar)
├── render.yaml
└── CLAUDE.md
```

## Arrancar en local

Necesitas el SDK de Flutter, una API key de DeepSeek y un proyecto de Supabase.

**1. La base de datos, una sola vez.** Supabase > SQL Editor > pega
`backend/supabase_schema.sql` > Run.

**2. Las claves.**

```bash
cp backend/.env.example backend/.env
# y completa DEEPSEEK_API_KEY, SUPABASE_URL y SUPABASE_SERVICE_ROLE_KEY
```

La `service_role` key esta en Supabase > Settings > API. Solo va en el backend:
nunca en la app.

**3. Levantar todo.**

```bash
./run-web.sh          # backend + la app en el navegador
```

O por separado:

```bash
cd backend && dart pub get && set -a && source .env && set +a && dart run lib/server.dart
cd frontend && flutter pub get && flutter run --dart-define=BACKEND_BASE_URL=http://10.0.2.2:8080
```

(`10.0.2.2` es como el emulador de Android ve el `localhost` de tu maquina. En
un telefono real usa la IP de tu PC en la red local.)

Sin `--dart-define` la app apunta al backend de produccion.

## Que hace la app

- Chat con el asistente, con el contexto de los ultimos turnos.
- Menu lateral con los chats recientes y boton de chat nuevo.
- Tutorial de cuatro pantallas la primera vez que se abre.
- Sin login: la app genera un id y lo guarda en el telefono.

## Despliegue

El backend **se redespliega solo en cada push a `main`**. Las claves viven en
el dashboard de Render, no en el repo: si un commit cambia las que el codigo
espera, ponlas en Render antes de empujar.

La web se publica sola en GitHub Pages con cada push a `main`.

Para sacar una version de la app:

```bash
git tag v1.0.0 && git push --tags
```

El workflow compila el APK y el AAB firmados, publica el APK en un Release y
deja el AAB como artifact para subir a Play Console. Antes de publicar
comprueba que el APK trae permiso de INTERNET y que no quedo firmado con la
debug key.

### Preparar la firma (una sola vez)

```bash
keytool -genkey -v -keystore ~/orquiadeas.jks -keyalg RSA -keysize 2048 \
  -validity 10000 -alias orquiadeas
base64 -w0 ~/orquiadeas.jks          # el valor del secret
```

En GitHub > Settings > Secrets and variables > Actions:
`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`,
`ANDROID_KEY_PASSWORD`.

Guarda el `.jks` fuera del repo y no lo pierdas: sin el no se puede volver a
actualizar la app en Play.

Para la web, una sola vez: Settings > Pages > Source: **GitHub Actions**.

## Desarrollo

Ver [CLAUDE.md](CLAUDE.md): arquitectura, contrato de la API, convenciones y
las trampas conocidas.

```bash
cd backend  && dart analyze --fatal-infos && dart run --enable-asserts tool/selfcheck.dart
cd frontend && flutter analyze --fatal-infos && flutter test
```
