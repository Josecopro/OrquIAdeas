# AI Semantic Mobile App

Aplicacion movil Flutter para asistencia tecnica y cientifica en el uso de
cascarilla de cafe para purificacion de agua.

El proyecto esta separado en frontend y backend para mantener modularidad,
escalar integraciones IA y facilitar mantenimiento del flujo de chat.

## Project Structure

```
ai-semantic-mobile-app
├── frontend
│   ├── lib
│   │   ├── core
│   │   │   ├── config
│   │   │   │   └── app_config.dart
│   │   │   ├── network
│   │   │   │   └── api_client.dart
│   │   │   └── services
│   │   │       └── ai_service.dart
│   │   ├── features
│   │   │   ├── chat
│   │   │   │   ├── data
│   │   │   │   │   └── chat_repository.dart
│   │   │   │   ├── domain
│   │   │   │   │   └── chat_message.dart
│   │   │   │   └── presentation
│   │   │   │       └── chat_page.dart
│   │   └── main.dart
│   ├── pubspec.yaml
│   └── analysis_options.yaml
├── backend
│   ├── lib
│   │   ├── server.dart
│   │   ├── api
│   │   │   ├── routes.dart
│   │   │   └── handlers
│   │   │       └── chat_handler.dart
│   │   ├── ai
│   │   │   └── llm_client.dart
│   │   └── models
│   │       └── chat_request.dart
│   ├── pubspec.yaml
│   └── analysis_options.yaml
├── .gitignore
└── README.md
```

## Getting Started

### Prerequisites

- Flutter SDK
- Dart SDK
- API key de DeepSeek
- Proyecto de Supabase con el esquema de `backend/supabase_schema.sql` aplicado

### Running the Application

1. Inicia el backend:

```
cd backend
dart pub get
cp .env.example .env
set -a
source .env
set +a
dart run lib/server.dart
```

2. Inicia la app Flutter:

```
cd frontend
flutter pub get
flutter run
```

La app se conecta por defecto al backend hosteado en `https://orquiadeas.onrender.com`.
Para apuntar a un backend local durante desarrollo:

```
flutter run --dart-define=BACKEND_BASE_URL=http://10.0.2.2:8080
```

## Conexion a LLM

El backend usa DeepSeek (API compatible con OpenAI). Configura `backend/.env`:

```
DEEPSEEK_API_KEY=tu_api_key
DEEPSEEK_MODEL=deepseek-chat
SUPABASE_URL=https://trwqsweenntqishujwei.supabase.co
SUPABASE_PUBLISHABLE_KEY=tu_publishable_key
```

## Cuenta por dispositivo

No hay login ni registro: nadie escribe nada. La app genera un id aleatorio la
primera vez que se abre y lo guarda en el telefono; ese id es la cuenta. El
backend crea la fila en `devices` con el primer mensaje y guarda la conversacion
en Supabase. Al volver a abrir la app, el historial se recupera con
`GET /history?device_id=...`.

Aplica una sola vez el esquema de la base de datos:

```
# Supabase > SQL Editor > pega backend/supabase_schema.sql > Run
```

## Mockup Implementado

- Pantalla de chat con estilo visual enfocado en contexto caficultor.
- Flujo simplificado sin selector de proveedor o modelo.
- Flujo completo de pregunta-respuesta hacia backend (`/chat`).

## Features

- Chat conversacional para asistencia tecnica.
- Integracion directa con DeepSeek API.
- Cuenta por dispositivo, sin login ni registro.
- Historial de chat persistido en Supabase.
- Mensajes de debug para validar conexion backend/DeepSeek.

