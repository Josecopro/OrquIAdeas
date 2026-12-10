-- OrquIAdeas: esquema minimo. Pegar en Supabase > SQL Editor > Run.
-- El dispositivo es la cuenta: no hay registro, ni celular, ni contrasena.
-- La app genera un id aleatorio la primera vez que se abre y lo guarda en el
-- telefono; ese id es la cuenta.

-- Si ya corriste una version anterior de este archivo, borra primero:
-- drop table if exists public.messages;
-- drop table if exists public.conversations;
-- drop table if exists public.users;   -- version vieja, con celular
-- drop table if exists public.devices;

create table if not exists public.devices (
  device_id text primary key,
  created_at timestamptz not null default now()
);

-- Cada conversacion es un "chat reciente" en la lista lateral de la app.
create table if not exists public.conversations (
  id uuid primary key default gen_random_uuid(),
  device_id text not null references public.devices(device_id) on delete cascade,
  title text not null default 'Nuevo chat',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.messages (
  id bigserial primary key,
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  -- Repetido a proposito: deja filtrar por dueno sin join, para que un id de
  -- conversacion ajeno no devuelva nada.
  device_id text not null references public.devices(device_id) on delete cascade,
  role text not null check (role in ('user', 'assistant')),
  content text not null,
  created_at timestamptz not null default now()
);

-- La lista de chats recientes: los ultimos por dispositivo.
create index if not exists conversations_device_updated_idx
  on public.conversations (device_id, updated_at desc);

-- Los mensajes de una conversacion, en orden.
create index if not exists messages_conversation_created_idx
  on public.messages (conversation_id, created_at);

alter table public.devices enable row level security;
alter table public.conversations enable row level security;
alter table public.messages enable row level security;

-- Supabase ya no da permisos solo sobre las tablas nuevas de public: sin esto
-- la API responde "permission denied" hasta con la clave del backend.
-- Solo service_role: ni anon ni authenticated tienen por que entrar.
grant select, insert, update, delete
  on public.devices, public.conversations, public.messages to service_role;
grant usage, select on sequence public.messages_id_seq to service_role;

-- RLS activo y sin ninguna policy: nadie entra con la clave publica.
-- El backend es el unico que lee y escribe, con SUPABASE_SERVICE_ROLE_KEY,
-- que ignora RLS. Si algun dia la app hablara directo con Supabase, aqui
-- irian las policies por device_id.
