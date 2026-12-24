-- RLS + RPC behaviour test. Run with tools/test_migration.py (throwaway Postgres + Supabase stubs).
-- Never run on production. Every check raises an exception on failure (ON_ERROR_STOP).
--
-- Cast: A = student (joins by code), B = student (invited by admin), C = admin (creates org),
--       E = coach (invited as coach), D = outsider

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'a@test.dev'),
  ('00000000-0000-0000-0000-00000000000b', 'b@test.dev'),
  ('00000000-0000-0000-0000-00000000000c', 'c@test.dev'),
  ('00000000-0000-0000-0000-00000000000d', 'd@test.dev'),
  ('00000000-0000-0000-0000-00000000000e', 'e@test.dev');

create or replace function public.t_as(uid text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', uid, true);
  execute 'set local role authenticated';
end $$;
grant execute on function public.t_as(text) to authenticated;

-- Expect a statement to fail with a given SQLSTATE.
create or replace function public.t_fails(stmt text, state text) returns void language plpgsql as $$
begin
  begin
    execute stmt;
  exception when others then
    if sqlstate <> state then raise exception 'expected % but got % (%) for: %', state, sqlstate, sqlerrm, stmt; end if;
    return;
  end;
  raise exception 'expected failure % for: %', state, stmt;
end $$;
grant execute on function public.t_fails(text, text) to authenticated, anon;

\set A '00000000-0000-0000-0000-00000000000a'
\set B '00000000-0000-0000-0000-00000000000b'
\set C '00000000-0000-0000-0000-00000000000c'
\set D '00000000-0000-0000-0000-00000000000d'
\set E '00000000-0000-0000-0000-00000000000e'

-- ---------- C creates an organization ----------
begin;
select public.t_as(:'C');
select org_id as org, join_code as code from public.create_organization('Class 1') \gset
commit;

-- ---------- A and B record data (2 devices same day for A; batched upsert) ----------
begin;
select public.t_as(:'A');
insert into public.devices (id, ble_name, model) values
  ('00000000-0000-0000-0000-0000000000d1', 'SmartHealth-nRF52840', 'nrf52840'),
  ('00000000-0000-0000-0000-0000000000d2', 'SmartHealth-FullTest', 'esp32c6');
insert into public.daily_summaries (day, device_id, tz, score, good_s, slouch_count, hourly, events) values
  ('2026-12-24', '00000000-0000-0000-0000-0000000000d1', 'Asia/Bangkok', 80, 3600, 3, '[[1,2,3,4,5]]', '[[36000,40,2,215]]'),
  ('2026-12-24', '00000000-0000-0000-0000-0000000000d2', 'Asia/Bangkok', 70, 1800, 5, '[]', '[]')
on conflict (user_id, day, device_id) do update
  set score = excluded.score, good_s = excluded.good_s, slouch_count = excluded.slouch_count,
      hourly = excluded.hourly, events = excluded.events;
insert into public.daily_summaries (day, device_id, tz, score) values
  ('2026-12-24', '00000000-0000-0000-0000-0000000000d1', 'Asia/Bangkok', 85)
on conflict (user_id, day, device_id) do update set score = excluded.score;
do $$ begin
  if (select count(*) from public.daily_summaries) <> 2 then raise exception 'A: expected 2 daily rows'; end if;
  if (select score from public.daily_summaries where device_id = '00000000-0000-0000-0000-0000000000d1') <> 85 then
    raise exception 'A: upsert did not update'; end if;
end $$;
insert into public.sessions (id, device_id, started_at, ended_at, score)
  values ('00000000-0000-0000-0000-0000000005e1', '00000000-0000-0000-0000-0000000000d1', now() - interval '1 hour', now(), 88);
insert into public.reflections (day, factors) values ('2026-12-24', '{Desk Work}');
insert into public.profiles (id, display_name, privacy_version, privacy_accepted_at)
  values (:'A', 'Student A', '2026-12-25', now());
select public.t_fails($$insert into public.reflections (user_id, day) values ('00000000-0000-0000-0000-00000000000b', '2026-12-24')$$, '42501');
commit;

begin;
select public.t_as(:'B');
insert into public.devices (id, ble_name) values ('00000000-0000-0000-0000-0000000000d3', 'SmartHealth-nRF52840');
insert into public.daily_summaries (day, device_id, tz, score)
  values ('2026-12-24', '00000000-0000-0000-0000-0000000000d3', 'Asia/Bangkok', 60);
insert into public.profiles (id, display_name) values (:'B', 'Student B');
commit;

-- ---------- Before joining, C sees nothing of A/B ----------
begin;
select public.t_as(:'C');
do $$ begin
  if (select count(*) from public.daily_summaries) <> 0 then raise exception 'C sees data before anyone joined'; end if;
end $$;
commit;

-- ---------- A joins with the code (lowercase + spaces tolerated); wrong code fails ----------
begin;
select public.t_as(:'A');
select public.t_fails($$select public.join_organization('ZZZZZZZZ')$$, 'P0002');
select public.join_organization(lower(:'code') || '  ');
do $$ begin
  if (select count(*) from public.organization_codes) <> 0 then raise exception 'member A can read join codes'; end if;
  if (select count(*) from public.daily_summaries) <> 2 then raise exception 'A lost own rows'; end if;
end $$;
commit;

-- ---------- C invites B (pending) and E as coach ----------
begin;
select public.t_as(:'C');
do $$ begin
  if public.admin_invite_member((select id from public.organizations limit 1), 'B@test.dev') <> 'invited' then
    raise exception 'invite B failed'; end if;
  if public.admin_invite_member((select id from public.organizations limit 1), 'e@test.dev', 'coach') <> 'invited' then
    raise exception 'invite E failed'; end if;
  if public.admin_invite_member((select id from public.organizations limit 1), 'nobody@test.dev') <> 'not_found' then
    raise exception 'unknown email should be not_found'; end if;
  if (select count(*) from public.organization_codes) <> 1 then raise exception 'admin C cannot read code'; end if;
  -- C sees A (joined) but not B (pending)
  if (select count(*) from public.daily_summaries where user_id = '00000000-0000-0000-0000-00000000000a') <> 2 then
    raise exception 'C cannot see A'; end if;
  if (select count(*) from public.daily_summaries where user_id = '00000000-0000-0000-0000-00000000000b') <> 0 then
    raise exception 'C sees pending B'; end if;
  if (select count(*) from public.org_members((select id from public.organizations limit 1))) <> 4 then
    raise exception 'org_members should list C, A, B, E'; end if;
  if (select display_name from public.org_members((select id from public.organizations limit 1))
      where user_id = '00000000-0000-0000-0000-00000000000b') is not null then
    raise exception 'pending B display_name leaked'; end if;
end $$;
commit;

-- ---------- staff cannot modify student data ----------
begin;
select public.t_as(:'C');
do $$
declare n int;
begin
  update public.daily_summaries set score = 1;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'C modified A data'; end if;
  delete from public.sessions;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'C deleted A data'; end if;
end $$;
commit;

-- ---------- E (pending coach) sees nothing; after accepting sees A ----------
begin;
select public.t_as(:'E');
do $$ begin
  if (select count(*) from public.daily_summaries) <> 0 then raise exception 'pending coach E sees data'; end if;
  if (select count(*) from public.my_memberships() where pending) <> 1 then raise exception 'E has no pending invite'; end if;
end $$;
select public.accept_invitation(:'org');
do $$ begin
  if (select count(*) from public.daily_summaries) <> 2 then raise exception 'coach E cannot see A after accepting'; end if;
  if (select count(*) from public.organization_codes) <> 0 then raise exception 'coach E can read join code'; end if;
end $$;
select public.t_fails(format('select public.admin_invite_member(%L, %L)', :'org', 'd@test.dev'), '42501');
commit;

-- ---------- B accepts -> visible to C; A (member) still cannot see B ----------
begin;
select public.t_as(:'B');
select public.accept_invitation(:'org');
commit;
begin;
select public.t_as(:'C');
do $$ begin
  if (select count(*) from public.daily_summaries where user_id = '00000000-0000-0000-0000-00000000000b') <> 1 then
    raise exception 'C cannot see B after accept'; end if;
end $$;
commit;
begin;
select public.t_as(:'A');
do $$ begin
  if (select count(*) from public.daily_summaries) <> 2 then raise exception 'member A sees other members'; end if;
  if (select count(*) from public.profiles) <> 1 then raise exception 'member A sees other profiles'; end if;
end $$;
select public.t_fails(format('select public.org_members(%L)', :'org'), 'P0001') where false; -- members get empty list, not error
do $$ begin
  if (select count(*) from public.org_members((select id from public.organizations limit 1))) <> 0 then
    raise exception 'member A can list org members'; end if;
end $$;
commit;

-- ---------- B leaves (withdraws consent) -> C loses access immediately ----------
begin;
select public.t_as(:'B');
select public.leave_organization(:'org');
commit;
begin;
select public.t_as(:'C');
do $$ begin
  if (select count(*) from public.daily_summaries where user_id = '00000000-0000-0000-0000-00000000000b') <> 0 then
    raise exception 'C still sees B after B left'; end if;
end $$;
-- last admin cannot leave/demote while others remain
select public.t_fails(format('select public.leave_organization(%L)', :'org'), 'P0001');
select public.t_fails(format('select public.admin_set_role(%L, %L, %L)', :'org', :'C', 'member'), 'P0001');
-- code rotation
do $$ declare old text; neu text; begin
  select code into old from public.organization_codes;
  neu := public.admin_regenerate_join_code((select id from public.organizations limit 1));
  if neu = old or neu !~ '^[A-HJ-NP-Z2-9]{8}$' then raise exception 'bad regenerated code %', neu; end if;
end $$;
-- remove coach E -> E loses access
select public.admin_remove_member(:'org', :'E');
commit;
begin;
select public.t_as(:'E');
do $$ begin
  if (select count(*) from public.daily_summaries) <> 0 then raise exception 'removed coach E still sees data'; end if;
end $$;
commit;

-- ---------- D outsider: nothing visible, no admin powers ----------
begin;
select public.t_as(:'D');
do $$ begin
  if (select count(*) from public.daily_summaries) + (select count(*) from public.organizations)
     + (select count(*) from public.memberships) + (select count(*) from public.organization_codes) <> 0 then
    raise exception 'D sees data'; end if;
end $$;
select public.t_fails(format('select public.admin_regenerate_join_code(%L)', :'org'), '42501');
select public.t_fails(format('select public.admin_remove_member(%L, %L)', :'org', :'A'), '42501');
select public.t_fails(format('select public.accept_invitation(%L)', :'org'), 'P0002');
commit;

-- ---------- anon: no tables, no RPCs, no private helpers ----------
begin;
set local role anon;
select public.t_fails('select 1 from public.daily_summaries limit 1', '42501');
select public.t_fails($$select public.join_organization('ABCDEFGH')$$, '42501');
select public.t_fails('select public.my_memberships()', '42501');
select public.t_fails('select private.viewable_user_ids()', '42501');
commit;

-- ---------- updated_at is server-controlled ----------
begin;
select public.t_as(:'A');
update public.reflections set updated_at = '2000-01-01' where day = '2026-12-24';
do $$ begin
  if (select updated_at from public.reflections where day = '2026-12-24') < now() - interval '1 minute' then
    raise exception 'client could set updated_at'; end if;
end $$;
commit;

-- ---------- org removed when last member leaves ----------
begin;
select public.t_as(:'D');
select org_id as org2 from public.create_organization('Solo') \gset
select public.leave_organization(:'org2');
commit;
do $$ begin
  if exists (select 1 from public.organizations where name = 'Solo') then raise exception 'empty org not removed'; end if;
end $$;

drop function public.t_as(text);
drop function public.t_fails(text, text);
select 'ALL RLS TESTS PASSED' as result;
