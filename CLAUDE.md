# CLAUDE.md

Guia para trabajar en este repo. Contexto que no se deduce leyendo el codigo.

## Que es

OrquIAdeas es un asistente de chat para pequenos caficultores sobre
aprovechamiento de la cascarilla de cafe: biofiltros de bajo costo, carbon
activado artesanal y reutilizacion de agua.

**Mobile first.** La pantalla de referencia es un telefono Android de gama baja
con datos moviles, no un escritorio. Los usuarios no son tecnicos: nada de
jerga, ni mensajes de error con excepciones, ni pasos que exijan configurar
algo.

## Arquitectura

```
frontend/   Flutter (Android, iOS, web). Paquete: orquiadeas
backend/    API Dart con shelf.  Paquete: orquiadeas_backend
rag_scripts/  Ingesta del CSV a Pinecone. NO esta conectada al backend.
```

- La app **nunca** habla con Supabase ni con DeepSeek: solo con el backend.
- El backend es el unico que tiene las claves.
- `frontend/lib` va por features (`features/chat`, `features/onboarding`,
  `features/juegos`) con `data/`, `domain/` y `presentation/` adentro. Lo
  transversal vive en `core/`.

### Los juegos no tocan la red

`features/juegos` son cuatro juegos para ninos (filtro, horno de biochar,
mugre y residuos). Funcionan sin internet y el backend no se entera: las reglas
estan en `domain/`, en Dart puro y con tests. Las instrucciones las lee la
misma `VoiceService` del chat, porque el jugador puede no saber leer.

"Arma tu filtro" (`presentation/filtro/`) dura unos cinco minutos en seis
etapas, guiadas por Gotita, una gota animada en `gotita.dart`. El por que de
cada capa sale de `recorrido()` en `domain/filtro.dart`: cambiar ese modelo
cambia lo que Gotita explica. La etapa en curso se guarda en
`shared_preferences` (`filtro_etapa`) para seguir donde se iba.

El "Horno de biochar" tambien tiene a Gotita, que avisa una sola vez por
partida. Hay tres dias (`DiaHorno` en `domain/reglas.dart`: calmo, ventoso,
lluvia) y cada uno se abre al ganar el anterior. Cada partida ganada suma un
saco de carbon. Las dos cosas se guardan en `shared_preferences`
(`horno_dia`, `horno_sacos`) desde `data/progreso_horno.dart`. Las rafagas se
anuncian `Horno.aviso` segundos antes de pegar: es lo que deja ver venir el
viento.

Las partes de "toca muchas veces" (la olla, lavar el filtro, tapar el horno)
usan `ZonaDeToque` (`presentation/zona_de_toque.dart`): toda la pantalla
cuenta, cada dedo por su lado, y donde cae el dedo salen particulas. Una etapa
del filtro la prende con `guia.toqueEnPantalla(...)` y la apaga con `null`.
No la uses donde el sitio del toque importa (Atrapa la mugre).

Gotita nunca se queda quieta, asi que con ella en pantalla `pumpAndSettle` no
termina: las pruebas avanzan el reloj a mano, o prenden "quitar animaciones"
con `FakeAccessibilityFeatures(disableAnimations: true)`.

Todo juego donde el agua sale "limpia" muestra `avisoAgua` (hay que hervirla).
No lo quites: un nino puede repetir el filtro en la casa.

Los efectos de sonido (`core/services/sonidos.dart`, con `audioplayers`) son
`.wav` sintetizados por `frontend/tool/sonidos.dart`: nada bajado de internet,
sin licencias. Para cambiar uno se edita ese script y se corre
`dart run tool/sonidos.dart` desde `frontend/`. Los efectos no le piden el foco
de audio al telefono, para no cortar la voz ni la musica de otra app. En las
pruebas van apagados con `Sonidos.activos = false`: el plugin no se deja
simular por canal como la voz.

### La cuenta es el dispositivo

No hay login, ni registro, ni contrasena: es deliberado, el usuario no escribe
nada. La app genera un id aleatorio de 32 hex la primera vez que se abre
(`core/services/session.dart`) y lo guarda en `shared_preferences`. Ese id es
la cuenta. Si el usuario borra los datos de la app, pierde sus chats: es el
precio aceptado por no pedirle credenciales.

### La guia de inicio va sobre el chat real

No hay diapositivas: `features/onboarding/presentation/recorrido.dart` oscurece
el `ChatPage` y deja iluminado, en un circulo, cada control de verdad (los
senala con los `GlobalKey` de `_Focos` en `chat_page.dart`). Cada paso se lee
en voz alta. Un control que no esta dibujado (sin microfono, un chat con
mensajes) se salta solo, y uno que queda debajo del borde se trae con
`Scrollable.ensureVisible` antes de medirlo. Sale sola la primera vez
(`onboarding_seen`) y despues desde "Como usar la app" en el menu lateral.
Si agregas un control nuevo que valga la pena explicar, va como un `Paso` en
`_pasos`.

### La voz es del telefono, no del backend

El dictado y la lectura en voz alta (`core/services/voice.dart`) usan el
reconocedor y el sintetizador que ya trae el dispositivo: `speech_to_text` y
`flutter_tts`. No hay servicio remoto, ni clave, ni costo por uso, y el backend
ni se entera.

El dictado **se manda solo** a los 3 segundos de silencio. Se eligio asi porque
el usuario objetivo puede no saber escribir comodo en un teclado tactil; el
precio es que una frase pensada despacio se puede cortar, y por eso la pausa es
de 3 segundos y no de los 2 que trae por defecto.

Si el telefono no tiene reconocedor, el boton del microfono **no se dibuja**.
No hay dialogo de error: un usuario que nunca vio el microfono no lo echa de
menos.

### Datos

Tres tablas en Supabase (`backend/supabase_schema.sql`): `devices`,
`conversations` y `messages`. Cada conversacion es un "chat reciente" del menu
lateral.

`messages` guarda `device_id` ademas de `conversation_id` a proposito: deja
filtrar por dueno sin join, para que un id de conversacion ajeno no devuelva
nada.

Las tablas tienen **RLS activo y ninguna policy**. El backend entra con
`SUPABASE_SERVICE_ROLE_KEY`, que ignora RLS. Si alguna vez la app hablara
directo con Supabase, ahi irian las policies por `device_id`.

## API

| Metodo | Ruta | Que hace |
|---|---|---|
| `GET` | `/health` | `{"status","llm","db"}`. `llm` dice si hay clave; `db`, si Supabase contesta una consulta. Siempre es 200. |
| `POST` | `/chat` | `{query, device_id?, conversation_id?}`. Sin `conversation_id` abre un chat nuevo y devuelve su `conversation_id` y `title`. |
| `GET` | `/conversations?device_id=` | Los chats recientes. |
| `GET` | `/conversations/<id>/messages?device_id=` | Los mensajes de un chat. |

**El historial es un extra.** Si Supabase falla, `/chat` responde igual, sin
`conversation_id`. La app tiene que aguantar esa respuesta (hay un test que lo
cubre). Nunca hagas que un fallo de la base tumbe una respuesta del modelo.

El modelo recibe los ultimos 10 turnos como contexto. Sin eso no recuerda nada
y deja de ser un chat.

## Comandos

```bash
# Backend
cd backend
dart pub get
dart analyze --fatal-infos
dart run --enable-asserts tool/selfcheck.dart
set -a; source .env; set +a; dart run lib/server.dart

# Frontend
cd frontend
flutter pub get
flutter analyze --fatal-infos
flutter test
flutter run                     # contra produccion, sin configurar nada

# La app contra produccion si esta sana, y si no contra un backend local
./run-dev.sh                    # en el navegador
./run-dev.sh movil              # en el telefono conectado por USB
BACKEND=local ./run-dev.sh      # sin preguntarle a Render
```

`run-dev.sh` empieza por `GET /health` de produccion y solo la usa si `llm` y
`db` vienen en `true`: un backend levantado pero sin claves responde igual y
manda al desarrollador a perseguir un fantasma. Si no, levanta el backend local.

Cuando cae a local y el destino es `movil`, hace `adb reverse tcp:8080
tcp:8080` antes de arrancar: el telefono no ve el `localhost` del PC. Contra
Render ese tunel no hace falta. En el emulador el equivalente es
`http://10.0.2.2:8080`.

`backend/tool/selfcheck.dart` son asserts sueltos, sin framework de tests. Si
agregas logica de parseo o de formato al backend, el assert va ahi.

## Despliegue

| Que | Donde | Cuando |
|---|---|---|
| Backend | Render, `https://orquiadeas.onrender.com` | **Cada push a `main`**, automatico |
| Web | GitHub Pages, `https://orquideas.cafe` | Cada push a `main` que toque `frontend/` |
| APK | GitHub Releases | Al empujar un tag `v*` |
| AAB | Artifact del workflow Release | Al empujar un tag `v*`; se sube a Play a mano |

**El push a `main` despliega el backend en produccion.** Las variables de
entorno viven en el dashboard de Render, no en el repo: si un commit cambia
las claves que el codigo espera, hay que ponerlas en Render *antes* de
empujar, o produccion se cae.

`render.yaml` describe el servicio, pero el servicio se creo a mano en el
dashboard: por ahora manda el dashboard.

### Variables

Backend (`backend/.env` en local, dashboard de Render en produccion):
`DEEPSEEK_API_KEY`, `DEEPSEEK_MODEL`, `SUPABASE_URL`,
`SUPABASE_SERVICE_ROLE_KEY`.

Frontend: solo `BACKEND_BASE_URL` por `--dart-define`. Por defecto apunta a
produccion (`core/config/app_config.dart`).

Secrets de GitHub para el release de Android: `ANDROID_KEYSTORE_BASE64`,
`ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`.

## Trampas conocidas

- **Render free tier duerme el servicio a los 15 minutos.** El arranque en
  frio son ~30 segundos medidos. Por eso `ApiClient` tiene timeout de 90 s
  para escribir y la app avisa a los 6 s que el servidor se esta despertando.
  No bajes esos timeouts sin pensarlo.
- **Los permisos van en `android/app/src/main/AndroidManifest.xml`.**
  Los manifests de `debug/` y `profile/` solo aplican en esos build types; si
  INTERNET desaparece del de `main`, el APK de release se queda sin red y el
  chat muere con `SocketException`. El workflow de release lo verifica antes de
  publicar. `RECORD_AUDIO` esta ahi por lo mismo, y ademas el `<queries>` del
  mismo archivo declara `android.speech.RecognitionService` y
  `android.intent.action.TTS_SERVICE`: desde Android 11, sin eso, el dictado y
  la lectura se comportan como si el telefono no los tuviera.
- **`speech_to_text` esta capada por debajo de 7.5.0.** Esa version exige Dart
  3.12 y el equipo de desarrollo va en 3.10; el CI, en cambio, trae Flutter
  stable y la instalaria. `frontend/pubspec.lock` esta commiteado justo para
  que las dos maquinas resuelvan lo mismo.
- **El dictado solo existe en Chrome y Edge.** La Web Speech API no esta en
  Firefox. La lectura en voz alta si funciona en todos.
- **Las carpetas de plataforma (`android/`, `ios/`, `web/`) van al repo.** Si
  vuelven a quedar ignoradas, no se puede compilar la app desde un clon limpio
  ni en CI.
- **Android necesita un JDK <= 21 con Gradle 8.x.** Por eso el wrapper esta en
  Gradle 9.1.0: con 8.14 y Java 25 el build falla con un
  error "What went wrong: 25.0.3" que no explica nada.
- `applicationId` es `cafe.orquideas.app`, DNS invertido del dominio
  `orquideas.cafe`. Una vez publicado en Play no se puede cambiar.

## Convenciones

- Codigo, comentarios e identificadores en espanol **sin tildes**.
- Texto que ve el usuario en espanol **con tildes y signos de apertura**.
- Los comentarios explican *por que*, no *que*. Si el codigo ya lo dice, no lo
  repitas.
- `dart analyze --fatal-infos` y `flutter analyze --fatal-infos` tienen que
  pasar limpios: los `analysis_options.yaml` ya estan bien formados, no los
  toques a la ligera.

## Fuera de alcance (a proposito)

- **Autenticacion.** Nada de login, registro ni recuperacion de contrasena.
- **RAG.** `rag_scripts/` sube `papers_biochar.csv` al indice `biochar` de
  Pinecone, con embedding integrado multilingue, pero el backend no lo
  consulta: responde solo con DeepSeek. Conectarlo es trabajo pendiente.
  `adsorcion_carbono_db.csv` ya no se usa: sus filas no traen DOI.
- Borrar o renombrar conversaciones desde el menu lateral.
