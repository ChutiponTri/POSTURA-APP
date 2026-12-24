-- Organizations: join by invite code + admin invites, consent-gated staff access, privacy consent.
-- Decisions: DECISIONS.md D-013, D-017, D-020.  Run after 20261224120000_init.sql.
--
-- Membership lifecycle
--   join_organization(code)          -> member row, consent given immediately (user typed the code + accepted notice)
--   admin_invite_member(org,email)   -> PENDING row (share_consent_at null) — staff see NOTHING until the user
--   accept_invitation(org)           -> share_consent_at = now()  (user accepted in the app)
--   leave_organization(org)          -> row deleted = consent withdrawn, staff access ends immediately
-- Staff access (coach/teacher/admin) requires BOTH sides to be active (share_consent_at not null).

-- ---------------------------------------------------------------------------
-- Columns
-- ---------------------------------------------------------------------------
alter table public.profiles
  add column privacy_version     text check (char_length(privacy_version) <= 32),
  add column privacy_accepted_at timestamptz;

alter table public.organizations
  add column created_by uuid references auth.users (id) on delete set null;
create index organizations_created_by_idx on public.organizations (created_by);

alter table public.memberships
  add column invited_by       uuid references auth.users (id) on delete set null,
  add column share_consent_at timestamptz;          -- null = pending invitation
create index memberships_invited_by_idx on public.memberships (invited_by);

-- Join codes live in their own table so only admins can read them.
create table public.organization_codes (
  org_id      uuid primary key references public.organizations (id) on delete cascade,
  code        text not null unique check (code ~ '^[A-HJ-NP-Z2-9]{8}$'),
  updated_at  timestamptz not null default now()
);
create trigger organization_codes_touch before insert or update on public.organization_codes
  for each row execute function private.touch_updated_at();

-- ---------------------------------------------------------------------------
-- Helpers (private schema; SECURITY DEFINER; always scoped to auth.uid())
-- ---------------------------------------------------------------------------
create or replace function private.my_staff_org_ids()
returns setof uuid
language sql stable security definer set search_path = ''
as $$
  select m.org_id
  from public.memberships m
  where m.user_id = (select auth.uid())
    and m.role in ('coach', 'teacher', 'admin')
    and m.share_consent_at is not null;
$$;

create or replace function private.my_admin_org_ids()
returns setof uuid
language sql stable security definer set search_path = ''
as $$
  select m.org_id
  from public.memberships m
  where m.user_id = (select auth.uid())
    and m.role = 'admin'
    and m.share_consent_at is not null;
$$;

create or replace function private.viewable_user_ids()
returns setof uuid
language sql stable security definer set search_path = ''
as $$
  select (select auth.uid())
  union
  select m.user_id
  from public.memberships m
  where m.org_id in (select private.my_staff_org_ids())
    and m.share_consent_at is not null;
$$;

-- 8 chars from a 32-symbol alphabet (no 0/O/1/I), from gen_random_uuid()'s CSPRNG bytes.
-- 256 % 32 = 0, so the mapping is unbiased. ~1.1e12 combinations.
create or replace function private.new_join_code()
returns text
language sql volatile set search_path = ''
as $$
  select string_agg(
           substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', (get_byte(b, i) % 32) + 1, 1), '' order by i)
  from (select uuid_send(gen_random_uuid()) as b) r, generate_series(0, 7) as i;
$$;

revoke execute on function private.my_admin_org_ids(), private.new_join_code() from public, anon;
grant execute on function private.my_admin_org_ids() to authenticated;

-- ---------------------------------------------------------------------------
-- RLS for the new table
-- ---------------------------------------------------------------------------
revoke all on public.organization_codes from anon;
grant select on public.organization_codes to authenticated;
alter table public.organization_codes enable row level security;
create policy organization_codes_select on public.organization_codes for select to authenticated
  using (org_id in (select private.my_admin_org_ids()));

-- ---------------------------------------------------------------------------
-- RPCs (public so the app can call them via supabase.rpc). Each one:
--   SECURITY DEFINER, empty search_path, explicit auth.uid() check,
--   EXECUTE revoked from PUBLIC/anon, granted to authenticated only.
-- ---------------------------------------------------------------------------
create or replace function public.create_organization(p_name text)
returns table (org_id uuid, join_code text)
language plpgsql volatile security definer set search_path = ''
as $$
declare
  uid uuid := (select auth.uid());
  new_id uuid;
  new_code text;
begin
  if uid is null then raise exception 'not signed in' using errcode = '42501'; end if;
  if (select count(*) from public.organizations o where o.created_by = uid) >= 20 then
    raise exception 'organization limit reached' using errcode = 'P0001';
  end if;

  insert into public.organizations (name, created_by) values (trim(p_name), uid) returning id into new_id;
  insert into public.memberships (org_id, user_id, role, invited_by, share_consent_at)
    values (new_id, uid, 'admin', uid, now());

  loop
    new_code := private.new_join_code();
    begin
      insert into public.organization_codes (org_id, code) values (new_id, new_code);
      exit;
    exception when unique_violation then
      -- astronomically unlikely; try another code
    end;
  end loop;

  return query select new_id, new_code;
end;
$$;

create or replace function public.join_organization(p_code text)
returns uuid
language plpgsql volatile security definer set search_path = ''
as $$
declare
  uid uuid := (select auth.uid());
  target uuid;
begin
  if uid is null then raise exception 'not signed in' using errcode = '42501'; end if;
  select c.org_id into target from public.organization_codes c where c.code = upper(trim(p_code));
  if target is null then raise exception 'invalid code' using errcode = 'P0002'; end if;

  -- Joining by code also accepts a pending invitation; the role is never changed here.
  insert into public.memberships (org_id, user_id, role, share_consent_at)
    values (target, uid, 'member', now())
  on conflict (org_id, user_id) do update
    set share_consent_at = coalesce(public.memberships.share_consent_at, now());
  return target;
end;
$$;

create or replace function public.accept_invitation(p_org uuid)
returns void
language plpgsql volatile security definer set search_path = ''
as $$
begin
  if (select auth.uid()) is null then raise exception 'not signed in' using errcode = '42501'; end if;
  update public.memberships m set share_consent_at = now()
  where m.org_id = p_org and m.user_id = (select auth.uid()) and m.share_consent_at is null;
  if not found then raise exception 'no pending invitation' using errcode = 'P0002'; end if;
end;
$$;

-- Leave = withdraw consent (also used to decline an invitation).
create or replace function public.leave_organization(p_org uuid)
returns void
language plpgsql volatile security definer set search_path = ''
as $$
declare uid uuid := (select auth.uid());
begin
  if uid is null then raise exception 'not signed in' using errcode = '42501'; end if;
  if exists (select 1 from public.memberships m
             where m.org_id = p_org and m.user_id = uid and m.role = 'admin' and m.share_consent_at is not null)
     and (select count(*) from public.memberships m
          where m.org_id = p_org and m.role = 'admin' and m.share_consent_at is not null) = 1
     and (select count(*) from public.memberships m where m.org_id = p_org) > 1 then
    raise exception 'last admin: make someone else admin first' using errcode = 'P0001';
  end if;
  delete from public.memberships m where m.org_id = p_org and m.user_id = uid;
  -- An org with nobody left is removed.
  delete from public.organizations o
  where o.id = p_org and not exists (select 1 from public.memberships m where m.org_id = p_org);
end;
$$;

-- Admin adds an existing account by email -> pending invitation the user must accept.
-- Returns 'invited' | 'updated' | 'not_found' (user must create an account first).
create or replace function public.admin_invite_member(p_org uuid, p_email text, p_role text default 'member')
returns text
language plpgsql volatile security definer set search_path = ''
as $$
declare
  target uuid;
  existed boolean;
begin
  if p_org not in (select private.my_admin_org_ids()) then
    raise exception 'not an admin of this organization' using errcode = '42501';
  end if;
  if p_role not in ('member', 'coach', 'teacher', 'admin') then
    raise exception 'invalid role' using errcode = '22023';
  end if;
  select u.id into target from auth.users u where lower(u.email) = lower(trim(p_email));
  if target is null then return 'not_found'; end if;

  select true into existed from public.memberships m where m.org_id = p_org and m.user_id = target;
  insert into public.memberships (org_id, user_id, role, invited_by)
    values (p_org, target, p_role, (select auth.uid()))
  on conflict (org_id, user_id) do update set role = excluded.role;
  return case when existed then 'updated' else 'invited' end;
end;
$$;

create or replace function public.admin_set_role(p_org uuid, p_user uuid, p_role text)
returns void
language plpgsql volatile security definer set search_path = ''
as $$
begin
  if p_org not in (select private.my_admin_org_ids()) then
    raise exception 'not an admin of this organization' using errcode = '42501';
  end if;
  if p_role not in ('member', 'coach', 'teacher', 'admin') then
    raise exception 'invalid role' using errcode = '22023';
  end if;
  if p_user = (select auth.uid()) and p_role <> 'admin'
     and (select count(*) from public.memberships m
          where m.org_id = p_org and m.role = 'admin' and m.share_consent_at is not null) = 1 then
    raise exception 'last admin: make someone else admin first' using errcode = 'P0001';
  end if;
  update public.memberships m set role = p_role where m.org_id = p_org and m.user_id = p_user;
  if not found then raise exception 'not a member' using errcode = 'P0002'; end if;
end;
$$;

create or replace function public.admin_remove_member(p_org uuid, p_user uuid)
returns void
language plpgsql volatile security definer set search_path = ''
as $$
begin
  if p_org not in (select private.my_admin_org_ids()) then
    raise exception 'not an admin of this organization' using errcode = '42501';
  end if;
  if p_user = (select auth.uid()) then
    raise exception 'use leave_organization to remove yourself' using errcode = 'P0001';
  end if;
  delete from public.memberships m where m.org_id = p_org and m.user_id = p_user;
end;
$$;

create or replace function public.admin_regenerate_join_code(p_org uuid)
returns text
language plpgsql volatile security definer set search_path = ''
as $$
declare new_code text;
begin
  if p_org not in (select private.my_admin_org_ids()) then
    raise exception 'not an admin of this organization' using errcode = '42501';
  end if;
  loop
    new_code := private.new_join_code();
    begin
      update public.organization_codes c set code = new_code where c.org_id = p_org;
      exit;
    exception when unique_violation then
    end;
  end loop;
  return new_code;
end;
$$;

-- Staff need names/emails of members; auth.users is not exposed, so admins/staff get it through this RPC.
create or replace function public.org_members(p_org uuid)
returns table (user_id uuid, email text, display_name text, role text, invited boolean, active boolean, joined_at timestamptz)
language sql stable security definer set search_path = ''
as $$
  select m.user_id, u.email::text,
         case when m.share_consent_at is not null then p.display_name end, m.role,
         m.share_consent_at is null, m.share_consent_at is not null, m.created_at
  from public.memberships m
  join auth.users u on u.id = m.user_id
  left join public.profiles p on p.id = m.user_id
  where m.org_id = p_org
    and p_org in (select private.my_staff_org_ids())
  order by m.role, u.email;
$$;

-- The caller's own memberships incl. pending invitations (org name visible so they can decide).
create or replace function public.my_memberships()
returns table (org_id uuid, org_name text, role text, pending boolean, joined_at timestamptz)
language sql stable security definer set search_path = ''
as $$
  select m.org_id, o.name, m.role, m.share_consent_at is null, m.created_at
  from public.memberships m
  join public.organizations o on o.id = m.org_id
  where m.user_id = (select auth.uid())
  order by o.name;
$$;

do $$
declare f text;
begin
  foreach f in array array[
    'public.create_organization(text)',
    'public.join_organization(text)',
    'public.accept_invitation(uuid)',
    'public.leave_organization(uuid)',
    'public.admin_invite_member(uuid, text, text)',
    'public.admin_set_role(uuid, uuid, text)',
    'public.admin_remove_member(uuid, uuid)',
    'public.admin_regenerate_join_code(uuid)',
    'public.org_members(uuid)',
    'public.my_memberships()'
  ] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end;
$$;
