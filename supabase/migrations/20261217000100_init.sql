-- ============================================================================
-- Lady's Spa — initial schema, RLS, RPCs, storage & realtime
-- Migration: 20261217000100_init.sql
-- Target: Supabase (PostgreSQL 15+)
-- ============================================================================

create extension if not exists pgcrypto;
create extension if not exists btree_gist;

-- ---------------------------------------------------------------------------
-- Enums
-- ---------------------------------------------------------------------------
do $$ begin
  create type public.appointment_status as enum ('pending','confirmed','completed','cancelled','no_show');
exception when duplicate_object then null; end $$;

do $$ begin
  create type public.appointment_source as enum ('web','android','admin');
exception when duplicate_object then null; end $$;

do $$ begin
  create type public.user_role as enum ('customer','admin');
exception when duplicate_object then null; end $$;

-- ---------------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------------
create table if not exists public.services (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique check (slug ~ '^[a-z0-9-]+$'),
  name text not null check (char_length(name) between 2 and 80),
  description text not null default '',
  category text not null check (category in ('manos','pies','combo','cejas')),
  duration_min int not null check (duration_min between 15 and 480),
  price_cop int not null check (price_cop >= 0),
  icon text not null default 'sparkles',
  is_active boolean not null default true,
  sort_order int not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.business_hours (
  id uuid primary key default gen_random_uuid(),
  weekday smallint not null check (weekday between 0 and 6),
  start_time time not null,
  end_time time not null,
  check (end_time > start_time),
  unique (weekday, start_time)
);

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '' check (char_length(full_name) <= 80),
  phone text,
  role public.user_role not null default 'customer',
  created_at timestamptz not null default now()
);

create table if not exists public.appointments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete set null,
  service_id uuid not null references public.services(id),
  customer_name text not null check (char_length(customer_name) between 3 and 80),
  customer_phone text not null check (customer_phone ~ '^[0-9]{10}$'),
  customer_email text check (customer_email is null or customer_email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
  appointment_date date not null,
  start_time time not null,
  end_time time not null,
  status public.appointment_status not null default 'pending',
  notes text not null default '' check (char_length(notes) <= 500),
  source public.appointment_source not null default 'web',
  recommendation_key text check (recommendation_key is null or char_length(recommendation_key) <= 60),
  during tsrange generated always as (
    tsrange(appointment_date + start_time, appointment_date + end_time, '[)')
  ) stored,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (end_time > start_time),
  check (extract(minute from start_time)::int % 30 = 0),
  constraint appointments_no_overlap exclude using gist (during with &&)
    where (status in ('pending'::public.appointment_status, 'confirmed'::public.appointment_status))
);

create index if not exists appointments_date_start_idx on public.appointments (appointment_date, start_time);
create index if not exists appointments_phone_idx on public.appointments (customer_phone);
create index if not exists appointments_status_idx on public.appointments (status);
create index if not exists appointments_user_idx on public.appointments (user_id);

create table if not exists public.appointment_references (
  id uuid primary key default gen_random_uuid(),
  appointment_id uuid not null references public.appointments(id) on delete cascade,
  storage_path text not null check (char_length(storage_path) between 3 and 300),
  file_name text not null default '',
  mime_type text,
  size_bytes int check (size_bytes is null or size_bytes between 0 and 5242880),
  created_at timestamptz not null default now()
);
create index if not exists appointment_references_appointment_idx on public.appointment_references (appointment_id);

create table if not exists public.schedule_blocks (
  id uuid primary key default gen_random_uuid(),
  block_date date not null,
  start_time time not null,
  end_time time not null,
  reason text not null default 'Bloqueo manual' check (char_length(reason) <= 120),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  check (end_time > start_time)
);
create index if not exists schedule_blocks_date_idx on public.schedule_blocks (block_date);

create table if not exists public.calendar_occupancy (
  appointment_id uuid primary key references public.appointments(id) on delete cascade,
  appointment_date date not null,
  start_time time not null,
  end_time time not null,
  updated_at timestamptz not null default now()
);
create index if not exists calendar_occupancy_date_idx on public.calendar_occupancy (appointment_date);

create table if not exists public.quiz_submissions (
  id uuid primary key default gen_random_uuid(),
  answers jsonb not null,
  result_keys text[] not null default '{}',
  top_key text not null,
  source text not null default 'web' check (source in ('web','android')),
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Helper functions & triggers
-- ---------------------------------------------------------------------------
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.role = 'admin'
  );
$$;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  insert into public.profiles (id, full_name, phone)
  values (
    new.id,
    left(coalesce(new.raw_user_meta_data ->> 'full_name', ''), 80),
    nullif(left(coalesce(new.raw_user_meta_data ->> 'phone', ''), 30), '')
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Prevent privilege escalation through the profile API.
create or replace function public.protect_profile_role()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if new.role is distinct from old.role
     and auth.uid() is not null
     and not public.is_admin() then
    raise exception 'No tienes permiso para cambiar el rol del perfil.' using errcode = '42501';
  end if;
  if new.id is distinct from old.id then
    raise exception 'No se puede cambiar el identificador del perfil.' using errcode = '42501';
  end if;
  return new;
end;
$$;

drop trigger if exists profiles_protect_role on public.profiles;
create trigger profiles_protect_role
  before update on public.profiles
  for each row execute function public.protect_profile_role();

create or replace function public.touch_updated_at()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists appointments_touch_updated_at on public.appointments;
create trigger appointments_touch_updated_at
  before update on public.appointments
  for each row execute function public.touch_updated_at();

-- Public, PII-free occupancy projection used for realtime invalidation.
create or replace function public.sync_calendar_occupancy()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if tg_op = 'DELETE' then
    delete from public.calendar_occupancy where appointment_id = old.id;
    return old;
  end if;

  if new.status in ('pending','confirmed') then
    insert into public.calendar_occupancy (appointment_id, appointment_date, start_time, end_time, updated_at)
    values (new.id, new.appointment_date, new.start_time, new.end_time, now())
    on conflict (appointment_id) do update
      set appointment_date = excluded.appointment_date,
          start_time = excluded.start_time,
          end_time = excluded.end_time,
          updated_at = now();
  else
    delete from public.calendar_occupancy where appointment_id = new.id;
  end if;

  -- If the appointment was moved to another date block, the exclusion constraint
  -- already guarantees no overlap inside the new range.
  return new;
end;
$$;

drop trigger if exists appointments_sync_occupancy on public.appointments;
create trigger appointments_sync_occupancy
  after insert or update or delete on public.appointments
  for each row execute function public.sync_calendar_occupancy();

-- ---------------------------------------------------------------------------
-- RPC: get_availability
-- ---------------------------------------------------------------------------
create or replace function public.get_availability(p_date date, p_service_id uuid)
returns table (slot_time time, end_time time, available boolean, reason text)
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
  v_duration int;
  v_now timestamp := (now() at time zone 'America/Bogota');
  v_today date := (now() at time zone 'America/Bogota')::date;
  v_horizon date;
  v_lead timestamp;
  r record;
  v_slot time;
  v_end time;
  v_reason text;
  v_start_ts timestamp;
  v_end_ts timestamp;
begin
  if p_date is null or p_service_id is null then
    return;
  end if;

  select s.duration_min into v_duration
  from public.services s
  where s.id = p_service_id and s.is_active;

  if not found then
    return;
  end if;

  v_horizon := v_today + 60;
  v_lead := v_now + interval '1 hour';

  for r in
    select h.start_time, h.end_time
    from public.business_hours h
    where h.weekday = extract(dow from p_date)::int
    order by h.start_time
  loop
    v_slot := r.start_time;
    while v_slot + make_interval(mins => v_duration) <= r.end_time loop
      v_end := v_slot + make_interval(mins => v_duration);
      v_start_ts := p_date + v_slot;
      v_end_ts := p_date + v_end;

      if v_start_ts < v_lead then
        v_reason := 'past';
      elsif p_date > v_horizon then
        v_reason := 'horizon';
      elsif exists (
        select 1 from public.appointments a
        where a.appointment_date = p_date
          and a.status in ('pending'::public.appointment_status, 'confirmed'::public.appointment_status)
          and a.during && tsrange(v_start_ts, v_end_ts, '[)')
      ) then
        v_reason := 'booked';
      elsif exists (
        select 1 from public.schedule_blocks b
        where b.block_date = p_date
          and tsrange(p_date + b.start_time, p_date + b.end_time, '[)') && tsrange(v_start_ts, v_end_ts, '[)')
      ) then
        v_reason := 'blocked';
      else
        v_reason := 'available';
      end if;

      slot_time := v_slot;
      end_time := v_end;
      available := (v_reason = 'available');
      reason := v_reason;
      return next;

      v_slot := v_slot + interval '30 minutes';
    end loop;
  end loop;
end;
$$;

-- ---------------------------------------------------------------------------
-- RPC: get_month_availability
-- ---------------------------------------------------------------------------
create or replace function public.get_month_availability(p_month date, p_service_id uuid)
returns table (day date, available_count int)
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
  v_start date;
  v_end date;
  d date;
  v_count int;
begin
  if p_service_id is null then
    return;
  end if;

  v_start := date_trunc('month', coalesce(p_month, (now() at time zone 'America/Bogota')::date))::date;
  v_end := (v_start + interval '1 month')::date;

  for d in select generate_series(v_start, v_end - 1, interval '1 day')::date loop
    select count(*)::int into v_count
    from public.get_availability(d, p_service_id) g
    where g.available;

    day := d;
    available_count := v_count;
    return next;
  end loop;
end;
$$;

-- ---------------------------------------------------------------------------
-- RPC: save_quiz_submission
-- ---------------------------------------------------------------------------
create or replace function public.save_quiz_submission(
  p_answers jsonb,
  p_result_keys text[],
  p_top_key text,
  p_source text default 'web'
)
returns uuid
language plpgsql
volatile
security definer
set search_path = public, pg_temp
as $$
declare
  v_id uuid;
  v_source text;
  v_keys text[];
begin
  if p_answers is null or jsonb_typeof(p_answers) <> 'object' or pg_column_size(p_answers) > 4096 then
    raise exception 'Las respuestas del cuestionario no son válidas.' using errcode = '22023';
  end if;
  if p_top_key is null or char_length(p_top_key) not between 1 and 60 then
    raise exception 'El resultado del cuestionario no es válido.' using errcode = '22023';
  end if;

  v_keys := coalesce(p_result_keys, '{}');
  if cardinality(v_keys) > 3 or exists (select 1 from unnest(v_keys) k where k is null or char_length(k) > 60) then
    raise exception 'Los resultados del cuestionario no son válidos.' using errcode = '22023';
  end if;

  v_source := case when p_source = 'android' then 'android' else 'web' end;

  insert into public.quiz_submissions (answers, result_keys, top_key, source)
  values (p_answers, v_keys, p_top_key, v_source)
  returning id into v_id;

  return v_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- RPC: create_appointment
-- ---------------------------------------------------------------------------
create or replace function public.create_appointment(
  p_service_id uuid,
  p_date date,
  p_start_time time,
  p_customer_name text,
  p_customer_phone text,
  p_customer_email text default null,
  p_notes text default '',
  p_reference_paths text[] default '{}',
  p_source text default 'web',
  p_recommendation_key text default null
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public, pg_temp
as $$
declare
  v_service public.services%rowtype;
  v_name text := btrim(coalesce(p_customer_name, ''));
  v_phone text := regexp_replace(coalesce(p_customer_phone, ''), '[^0-9]', '', 'g');
  v_email text := nullif(lower(btrim(coalesce(p_customer_email, ''))), '');
  v_notes text := btrim(coalesce(p_notes, ''));
  v_now timestamp := (now() at time zone 'America/Bogota');
  v_today date := (now() at time zone 'America/Bogota')::date;
  v_end time;
  v_refs text[] := coalesce(p_reference_paths, '{}');
  v_path text;
  v_id uuid;
  v_source public.appointment_source;
  v_start_ts timestamp;
  v_range tsrange;
  v_result jsonb;
begin
  -- Service
  select * into v_service
  from public.services s
  where s.id = p_service_id and s.is_active;
  if not found then
    raise exception 'El servicio seleccionado no está disponible.' using errcode = '22023';
  end if;

  -- Customer data
  if char_length(v_name) < 3 or char_length(v_name) > 80 then
    raise exception 'Escribe tu nombre completo (entre 3 y 80 caracteres).' using errcode = '22023';
  end if;
  if v_phone !~ '^[0-9]{10}$' then
    raise exception 'Ingresa un número de WhatsApp colombiano de 10 dígitos.' using errcode = '22023';
  end if;
  if v_email is not null and (char_length(v_email) > 120 or v_email !~* '^[^@\s]+@[^@\s]+\.[^@\s]+$') then
    raise exception 'El correo electrónico no es válido.' using errcode = '22023';
  end if;
  if char_length(v_notes) > 500 then
    raise exception 'Las notas no pueden superar 500 caracteres.' using errcode = '22023';
  end if;
  if p_recommendation_key is not null and char_length(btrim(p_recommendation_key)) > 60 then
    raise exception 'El look recomendado no es válido.' using errcode = '22023';
  end if;
  v_source := case
    when p_source = 'android' then 'android'::public.appointment_source
    when p_source = 'admin' then 'admin'::public.appointment_source
    else 'web'::public.appointment_source
  end;

  -- Date/time shape
  if p_date is null or p_start_time is null then
    raise exception 'Selecciona la fecha y la hora de tu cita.' using errcode = '22023';
  end if;
  if p_date < v_today then
    raise exception 'No es posible agendar en una fecha pasada.' using errcode = '22023';
  end if;
  if p_date > v_today + 60 then
    raise exception 'Solo puedes agendar con hasta 60 días de anticipación.' using errcode = '22023';
  end if;
  if extract(minute from p_start_time)::int % 30 <> 0
     or extract(second from p_start_time) <> 0
     or extract(microseconds from p_start_time) <> 0 then
    raise exception 'El horario seleccionado no es válido.' using errcode = '22023';
  end if;

  v_start_ts := p_date + p_start_time;
  if v_start_ts < v_now + interval '1 hour' then
    raise exception 'El horario elegido ya pasó o requiere al menos 1 hora de anticipación.' using errcode = '22023';
  end if;

  v_end := p_start_time + make_interval(mins => v_service.duration_min);

  if not exists (
    select 1 from public.business_hours h
    where h.weekday = extract(dow from p_date)::int
      and p_start_time >= h.start_time
      and v_end <= h.end_time
  ) then
    raise exception 'El spa no atiende en ese horario para este servicio.' using errcode = '22023';
  end if;

  -- References
  if cardinality(v_refs) > 3 then
    raise exception 'Puedes adjuntar hasta 3 imágenes de referencia.' using errcode = '22023';
  end if;
  foreach v_path in array v_refs loop
    if v_path is null or char_length(v_path) > 300 or v_path not like 'references/%' then
      raise exception 'Una de las imágenes de referencia no es válida.' using errcode = '22023';
    end if;
  end loop;

  -- Serialize bookings for the same date (single shared agenda)
  perform pg_advisory_xact_lock(hashtext('appointment:' || p_date::text));

  v_range := tsrange(v_start_ts, v_start_ts + make_interval(mins => v_service.duration_min), '[)');

  if exists (
    select 1 from public.appointments a
    where a.appointment_date = p_date
      and a.status in ('pending'::public.appointment_status, 'confirmed'::public.appointment_status)
      and a.during && v_range
  ) then
    raise exception 'Ese horario ya fue reservado. Elige otro disponible.' using errcode = 'P0001';
  end if;

  if exists (
    select 1 from public.schedule_blocks b
    where b.block_date = p_date
      and tsrange(p_date + b.start_time, p_date + b.end_time, '[)') && v_range
  ) then
    raise exception 'Ese horario no está disponible por un bloqueo de agenda.' using errcode = 'P0001';
  end if;

  begin
    insert into public.appointments (
      user_id, service_id, customer_name, customer_phone, customer_email,
      appointment_date, start_time, end_time, status, notes, source, recommendation_key
    ) values (
      auth.uid(), p_service_id, v_name, v_phone, v_email,
      p_date, p_start_time, v_end, 'pending'::public.appointment_status, v_notes, v_source,
      nullif(btrim(coalesce(p_recommendation_key, '')), '')
    )
    returning id into v_id;
  exception when exclusion_violation then
    raise exception 'Ese horario ya fue reservado. Elige otro disponible.' using errcode = 'P0001';
  end;

  if cardinality(v_refs) > 0 then
    foreach v_path in array v_refs loop
      insert into public.appointment_references (appointment_id, storage_path, file_name)
      values (v_id, v_path, regexp_replace(v_path, '^.*/', ''));
    end loop;
  end if;

  select jsonb_build_object(
    'id', a.id,
    'user_id', a.user_id,
    'service_id', a.service_id,
    'appointment_date', to_char(a.appointment_date, 'YYYY-MM-DD'),
    'start_time', to_char(a.start_time, 'HH24:MI'),
    'end_time', to_char(a.end_time, 'HH24:MI'),
    'status', a.status,
    'customer_name', a.customer_name,
    'customer_phone', a.customer_phone,
    'customer_email', a.customer_email,
    'notes', a.notes,
    'source', a.source,
    'recommendation_key', a.recommendation_key,
    'created_at', a.created_at,
    'service', jsonb_build_object(
      'id', s.id, 'slug', s.slug, 'name', s.name, 'category', s.category,
      'duration_min', s.duration_min, 'price_cop', s.price_cop, 'icon', s.icon
    ),
    'references', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', r.id, 'storage_path', r.storage_path, 'file_name', r.file_name,
        'mime_type', r.mime_type, 'size_bytes', r.size_bytes
      ) order by r.created_at)
      from public.appointment_references r where r.appointment_id = a.id
    ), '[]'::jsonb)
  )
  into v_result
  from public.appointments a
  join public.services s on s.id = a.service_id
  where a.id = v_id;

  return v_result;
end;
$$;

-- ---------------------------------------------------------------------------
-- RPC: lookup_appointments (public, by exact phone)
-- ---------------------------------------------------------------------------
create or replace function public.lookup_appointments(p_phone text)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
  v_phone text := regexp_replace(coalesce(p_phone, ''), '[^0-9]', '', 'g');
  v_now timestamp := (now() at time zone 'America/Bogota');
  v_result jsonb;
begin
  if v_phone !~ '^[0-9]{10}$' then
    return '[]'::jsonb;
  end if;

  select coalesce(jsonb_agg(item order by (item ->> 'appointment_date') desc, (item ->> 'start_time') desc), '[]'::jsonb)
  into v_result
  from (
    select jsonb_build_object(
      'id', a.id,
      'service_id', a.service_id,
      'appointment_date', to_char(a.appointment_date, 'YYYY-MM-DD'),
      'start_time', to_char(a.start_time, 'HH24:MI'),
      'end_time', to_char(a.end_time, 'HH24:MI'),
      'status', a.status,
      'customer_name', a.customer_name,
      'customer_phone', a.customer_phone,
      'customer_email', a.customer_email,
      'notes', a.notes,
      'source', a.source,
      'recommendation_key', a.recommendation_key,
      'created_at', a.created_at,
      'can_cancel', (
        a.status in ('pending'::public.appointment_status, 'confirmed'::public.appointment_status)
        and (a.appointment_date + a.start_time) > v_now + interval '2 hours'
      ),
      'service', jsonb_build_object(
        'id', s.id, 'slug', s.slug, 'name', s.name, 'category', s.category,
        'duration_min', s.duration_min, 'price_cop', s.price_cop, 'icon', s.icon
      ),
      'references', '[]'::jsonb
    ) as item
    from public.appointments a
    join public.services s on s.id = a.service_id
    where a.customer_phone = v_phone
  ) t;

  return v_result;
end;
$$;

-- ---------------------------------------------------------------------------
-- RPC: cancel_appointment (public, by id + phone)
-- ---------------------------------------------------------------------------
create or replace function public.cancel_appointment(p_id uuid, p_phone text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public, pg_temp
as $$
declare
  v_phone text := regexp_replace(coalesce(p_phone, ''), '[^0-9]', '', 'g');
  v_now timestamp := (now() at time zone 'America/Bogota');
  v_appt public.appointments%rowtype;
  v_result jsonb;
begin
  select * into v_appt
  from public.appointments a
  where a.id = p_id and a.customer_phone = v_phone
  for update;

  if not found then
    raise exception 'No encontramos una cita con esos datos.' using errcode = 'P0001';
  end if;

  if v_appt.status not in ('pending'::public.appointment_status, 'confirmed'::public.appointment_status) then
    raise exception 'Esta cita ya no se puede cancelar.' using errcode = 'P0001';
  end if;

  if (v_appt.appointment_date + v_appt.start_time) <= v_now + interval '2 hours' then
    raise exception 'Solo puedes cancelar con al menos 2 horas de anticipación. Escríbenos por WhatsApp.' using errcode = 'P0001';
  end if;

  update public.appointments
  set status = 'cancelled'::public.appointment_status, updated_at = now()
  where id = p_id;

  select jsonb_build_object(
    'id', a.id,
    'service_id', a.service_id,
    'appointment_date', to_char(a.appointment_date, 'YYYY-MM-DD'),
    'start_time', to_char(a.start_time, 'HH24:MI'),
    'end_time', to_char(a.end_time, 'HH24:MI'),
    'status', a.status,
    'customer_name', a.customer_name,
    'customer_phone', a.customer_phone,
    'customer_email', a.customer_email,
    'notes', a.notes,
    'source', a.source,
    'recommendation_key', a.recommendation_key,
    'created_at', a.created_at,
    'can_cancel', false,
    'service', jsonb_build_object(
      'id', s.id, 'slug', s.slug, 'name', s.name, 'category', s.category,
      'duration_min', s.duration_min, 'price_cop', s.price_cop, 'icon', s.icon
    ),
    'references', '[]'::jsonb
  )
  into v_result
  from public.appointments a
  join public.services s on s.id = a.service_id
  where a.id = p_id;

  return v_result;
end;
$$;

-- ---------------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------------
alter table public.services enable row level security;
alter table public.business_hours enable row level security;
alter table public.profiles enable row level security;
alter table public.appointments enable row level security;
alter table public.appointment_references enable row level security;
alter table public.schedule_blocks enable row level security;
alter table public.calendar_occupancy enable row level security;
alter table public.quiz_submissions enable row level security;

-- services
drop policy if exists "services_public_read" on public.services;
create policy "services_public_read" on public.services
  for select to anon, authenticated
  using (is_active or public.is_admin());

drop policy if exists "services_admin_write" on public.services;
create policy "services_admin_write" on public.services
  for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- business_hours
drop policy if exists "business_hours_public_read" on public.business_hours;
create policy "business_hours_public_read" on public.business_hours
  for select to anon, authenticated using (true);

drop policy if exists "business_hours_admin_write" on public.business_hours;
create policy "business_hours_admin_write" on public.business_hours
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- schedule_blocks
drop policy if exists "schedule_blocks_public_read" on public.schedule_blocks;
create policy "schedule_blocks_public_read" on public.schedule_blocks
  for select to anon, authenticated using (true);

drop policy if exists "schedule_blocks_admin_write" on public.schedule_blocks;
create policy "schedule_blocks_admin_write" on public.schedule_blocks
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- calendar_occupancy (read only for clients)
drop policy if exists "occupancy_public_read" on public.calendar_occupancy;
create policy "occupancy_public_read" on public.calendar_occupancy
  for select to anon, authenticated using (true);

-- profiles
drop policy if exists "profiles_select_own_or_admin" on public.profiles;
create policy "profiles_select_own_or_admin" on public.profiles
  for select to authenticated
  using (id = auth.uid() or public.is_admin());

drop policy if exists "profiles_update_own_or_admin" on public.profiles;
create policy "profiles_update_own_or_admin" on public.profiles
  for update to authenticated
  using (id = auth.uid() or public.is_admin())
  with check (id = auth.uid() or public.is_admin());

-- appointments
drop policy if exists "appointments_select_own_or_admin" on public.appointments;
create policy "appointments_select_own_or_admin" on public.appointments
  for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

-- Inserts are intentionally NOT allowed directly (even for admins): all new
-- bookings must pass through create_appointment() validation and locking.
drop policy if exists "appointments_admin_insert" on public.appointments;

drop policy if exists "appointments_admin_update" on public.appointments;
create policy "appointments_admin_update" on public.appointments
  for update to authenticated
  using (public.is_admin()) with check (public.is_admin());

drop policy if exists "appointments_admin_delete" on public.appointments;
create policy "appointments_admin_delete" on public.appointments
  for delete to authenticated
  using (public.is_admin());

-- appointment_references
drop policy if exists "references_admin_all" on public.appointment_references;
create policy "references_admin_all" on public.appointment_references
  for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- quiz_submissions
drop policy if exists "quiz_admin_read" on public.quiz_submissions;
create policy "quiz_admin_read" on public.quiz_submissions
  for select to authenticated using (public.is_admin());

-- ---------------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------------
grant usage on schema public to anon, authenticated;

grant select on public.services, public.business_hours, public.schedule_blocks, public.calendar_occupancy to anon, authenticated;
revoke insert, update, delete, truncate on public.services, public.business_hours, public.schedule_blocks, public.calendar_occupancy from anon;
grant insert, update, delete on public.services, public.business_hours, public.schedule_blocks to authenticated; -- gated by admin RLS

grant select, update, delete on public.appointments to authenticated; -- update/delete gated by admin RLS
revoke insert, truncate on public.appointments from anon, authenticated;
revoke all on public.appointments from anon;

grant select on public.appointment_references, public.profiles, public.quiz_submissions to authenticated;
grant update on public.profiles to authenticated; -- own row or admin via RLS; role change blocked by trigger
revoke insert, delete, truncate on public.appointment_references, public.profiles, public.quiz_submissions from anon, authenticated;

revoke all on function public.is_admin() from public;
grant execute on function public.is_admin() to anon, authenticated;

revoke all on function public.get_availability(date, uuid) from public;
grant execute on function public.get_availability(date, uuid) to anon, authenticated;

revoke all on function public.get_month_availability(date, uuid) from public;
grant execute on function public.get_month_availability(date, uuid) to anon, authenticated;

revoke all on function public.save_quiz_submission(jsonb, text[], text, text) from public;
grant execute on function public.save_quiz_submission(jsonb, text[], text, text) to anon, authenticated;

revoke all on function public.create_appointment(uuid, date, time, text, text, text, text, text[], text, text) from public;
grant execute on function public.create_appointment(uuid, date, time, text, text, text, text, text[], text, text) to anon, authenticated;

revoke all on function public.lookup_appointments(text) from public;
grant execute on function public.lookup_appointments(text) to anon, authenticated;

revoke all on function public.cancel_appointment(uuid, text) from public;
grant execute on function public.cancel_appointment(uuid, text) to anon, authenticated;

revoke all on function public.handle_new_user() from public;
revoke all on function public.protect_profile_role() from public;
revoke all on function public.sync_calendar_occupancy() from public;

-- ---------------------------------------------------------------------------
-- Storage bucket & policies
-- ---------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'appointment-references', 'appointment-references', false, 5242880,
  array['image/jpeg','image/png','image/webp']
)
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "references_storage_public_upload" on storage.objects;
create policy "references_storage_public_upload" on storage.objects
  for insert to anon, authenticated
  with check (bucket_id = 'appointment-references' and name like 'references/%');

drop policy if exists "references_storage_admin_read" on storage.objects;
create policy "references_storage_admin_read" on storage.objects
  for select to authenticated
  using (bucket_id = 'appointment-references' and public.is_admin());

drop policy if exists "references_storage_admin_delete" on storage.objects;
create policy "references_storage_admin_delete" on storage.objects
  for delete to authenticated
  using (bucket_id = 'appointment-references' and public.is_admin());

-- ---------------------------------------------------------------------------
-- Realtime publication (safe no-op if publication does not exist locally)
-- ---------------------------------------------------------------------------
do $$ begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    begin
      alter publication supabase_realtime add table public.calendar_occupancy;
    exception when duplicate_object or others then null;
    end;
    begin
      alter publication supabase_realtime add table public.schedule_blocks;
    exception when duplicate_object or others then null;
    end;
  end if;
end $$;
