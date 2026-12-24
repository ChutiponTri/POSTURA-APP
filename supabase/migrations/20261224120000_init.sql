-- Postura initial schema (see docs/CLOUD_SYNC.md).
-- Run once in Supabase Dashboard -> SQL Editor (or `supabase db push` once the CLI is linked).
--
-- Design notes
--  * Local-first app: phones upsert small aggregates in batches; nobody uploads raw IMU samples.
--  * updated_at is SERVER time (trigger) so delta pulls (`updated_at > cursor`) are immune to phone clock skew.
--  * Staff (teacher / coach / admin) may READ data of members in the same organization. Writes stay owner-only.
--  * Org + membership management is done by the project owner in the dashboard for now (no client writes).

-- ---------------------------------------------------------------------------
-- Private schema for helpers (not exposed through the Data API)
-- ---------------------------------------------------------------------------
create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;

create or replace function private.touch_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- Organizations & memberships (who may view whose data)
-- ---------------------------------------------------------------------------
create table public.organizations (
  id          uuid primary key default gen_random_uuid(),
  name        text not null check (char_length(name) between 1 and 120),
  created_at  timestamptz not null default now()
);

create table public.memberships (
  org_id      uuid not null references public.organizations (id) on delete cascade,
  user_id     uuid not null references auth.users (id) on delete cascade,
  role        text not null default 'member'
              check (role in ('member', 'coach', 'teacher', 'admin')),
  created_at  timestamptz not null default now(),
  primary key (org_id, user_id)
);
create index memberships_user_id_idx on public.memberships (user_id);

-- Orgs in which the caller is staff. SECURITY DEFINER so it can read memberships
-- without recursing into memberships' own RLS. Always scoped to auth.uid().
create or replace function private.my_staff_org_ids()
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select m.org_id
  from public.memberships m
  where m.user_id = (select auth.uid())
    and m.role in ('coach', 'teacher', 'admin');
$$;

-- Users whose data the caller may read: themselves + members of orgs where caller is staff.
create or replace function private.viewable_user_ids()
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select (select auth.uid())
  union
  select m.user_id
  from public.memberships m
  where m.org_id in (select private.my_staff_org_ids());
$$;

-- Orgs the caller belongs to (any role).
create or replace function private.my_org_ids()
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select m.org_id from public.memberships m where m.user_id = (select auth.uid());
$$;

revoke execute on function private.my_staff_org_ids(), private.viewable_user_ids(), private.my_org_ids()
  from public, anon;
grant execute on function private.my_staff_org_ids(), private.viewable_user_ids(), private.my_org_ids()
  to authenticated;

-- ---------------------------------------------------------------------------
-- User data
-- ---------------------------------------------------------------------------
create table public.profiles (
  id            uuid primary key references auth.users (id) on delete cascade,
  display_name  text check (char_length(display_name) <= 80),
  occupation    text check (char_length(occupation) <= 80),
  birth_year    smallint check (birth_year between 1900 and 2100),
  settings      jsonb not null default '{}'::jsonb,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

create table public.devices (
  id            uuid primary key,                       -- generated on the phone
  user_id       uuid not null default auth.uid() references auth.users (id) on delete cascade,
  ble_name      text not null check (char_length(ble_name) <= 64),
  model         text check (char_length(model) <= 32),  -- 'nrf52840' | 'esp32c6' | ...
  fw            text check (char_length(fw) <= 32),
  last_seen_at  timestamptz,
  updated_at    timestamptz not null default now()
);
create index devices_user_updated_idx on public.devices (user_id, updated_at);

-- One row per user / day / device, upserted repeatedly during the day.
-- hourly: [[good_s, warn_s, slouch_s, moving_s, mean_ddeg] x 24]   (ddeg = 0.1 degree)
-- events: [[start_sec_of_day, dur_s, state, peak_ddeg], ...]        (packed slouch/warning events, capped client-side)
create table public.daily_summaries (
  user_id       uuid not null default auth.uid() references auth.users (id) on delete cascade,
  day           date not null,
  device_id     uuid not null references public.devices (id) on delete cascade,
  tz            text not null,
  score         smallint check (score between 0 and 100),
  good_s        integer not null default 0 check (good_s >= 0),
  warn_s        integer not null default 0 check (warn_s >= 0),
  slouch_s      integer not null default 0 check (slouch_s >= 0),
  moving_s      integer not null default 0 check (moving_s >= 0),
  slouch_count  smallint not null default 0 check (slouch_count >= 0),
  hourly        jsonb not null default '[]'::jsonb,
  events        jsonb not null default '[]'::jsonb,
  updated_at    timestamptz not null default now(),
  primary key (user_id, day, device_id)
);
create index daily_summaries_user_updated_idx on public.daily_summaries (user_id, updated_at);
create index daily_summaries_device_idx on public.daily_summaries (device_id);

create table public.sessions (
  id            uuid primary key,                       -- generated on the phone (idempotent retries)
  user_id       uuid not null default auth.uid() references auth.users (id) on delete cascade,
  device_id     uuid references public.devices (id) on delete set null,
  started_at    timestamptz not null,
  ended_at      timestamptz,
  label         text check (char_length(label) <= 80),
  score         smallint check (score between 0 and 100),
  stats         jsonb not null default '{}'::jsonb,
  updated_at    timestamptz not null default now(),
  deleted_at    timestamptz,
  check (ended_at is null or ended_at >= started_at)
);
create index sessions_user_updated_idx on public.sessions (user_id, updated_at);
create index sessions_user_started_idx on public.sessions (user_id, started_at);
create index sessions_device_idx on public.sessions (device_id);

create table public.reflections (
  user_id       uuid not null default auth.uid() references auth.users (id) on delete cascade,
  day           date not null,
  factors       text[] not null default '{}',
  note          text check (char_length(note) <= 1000),
  updated_at    timestamptz not null default now(),
  primary key (user_id, day)
);
create index reflections_user_updated_idx on public.reflections (user_id, updated_at);

-- Server-side updated_at
create trigger profiles_touch        before insert or update on public.profiles        for each row execute function private.touch_updated_at();
create trigger devices_touch         before insert or update on public.devices         for each row execute function private.touch_updated_at();
create trigger daily_summaries_touch before insert or update on public.daily_summaries for each row execute function private.touch_updated_at();
create trigger sessions_touch        before insert or update on public.sessions        for each row execute function private.touch_updated_at();
create trigger reflections_touch     before insert or update on public.reflections     for each row execute function private.touch_updated_at();

-- ---------------------------------------------------------------------------
-- Grants (explicit: new tables may not be auto-exposed to the Data API)
-- ---------------------------------------------------------------------------
revoke all on public.organizations, public.memberships, public.profiles, public.devices,
              public.daily_summaries, public.sessions, public.reflections from anon;
grant select on public.organizations, public.memberships to authenticated;
grant select, insert, update, delete on public.profiles, public.devices,
              public.daily_summaries, public.sessions, public.reflections to authenticated;

-- ---------------------------------------------------------------------------
-- RLS
-- ---------------------------------------------------------------------------
alter table public.organizations   enable row level security;
alter table public.memberships     enable row level security;
alter table public.profiles        enable row level security;
alter table public.devices         enable row level security;
alter table public.daily_summaries enable row level security;
alter table public.sessions        enable row level security;
alter table public.reflections     enable row level security;

-- organizations / memberships: read-only for clients
create policy organizations_select on public.organizations for select to authenticated
  using (id in (select private.my_org_ids()));

create policy memberships_select on public.memberships for select to authenticated
  using (user_id = (select auth.uid()) or org_id in (select private.my_staff_org_ids()));

-- profiles: owner full access, staff read
create policy profiles_select on public.profiles for select to authenticated
  using (id in (select private.viewable_user_ids()));
create policy profiles_insert on public.profiles for insert to authenticated
  with check (id = (select auth.uid()));
create policy profiles_update on public.profiles for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));
create policy profiles_delete on public.profiles for delete to authenticated
  using (id = (select auth.uid()));

-- user-owned tables: same pattern
do $$
declare t text;
begin
  foreach t in array array['devices', 'daily_summaries', 'sessions', 'reflections'] loop
    execute format(
      'create policy %1$s_select on public.%1$I for select to authenticated
         using (user_id in (select private.viewable_user_ids()))', t);
    execute format(
      'create policy %1$s_insert on public.%1$I for insert to authenticated
         with check (user_id = (select auth.uid()))', t);
    execute format(
      'create policy %1$s_update on public.%1$I for update to authenticated
         using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()))', t);
    execute format(
      'create policy %1$s_delete on public.%1$I for delete to authenticated
         using (user_id = (select auth.uid()))', t);
  end loop;
end;
$$;
