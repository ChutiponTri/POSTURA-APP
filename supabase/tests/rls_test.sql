-- RLS behaviour test. Run against a scratch Postgres with Supabase stubs
-- (tools/test_migration.py does this), or on a Supabase *branch*/local stack — never on prod data.
-- Every check raises an exception on failure.

-- Users: A, B = members; C = coach of org1 (contains A); D = outsider
insert into auth.users (id) values
  ('00000000-0000-0000-0000-00000000000a'),
  ('00000000-0000-0000-0000-00000000000b'),
  ('00000000-0000-0000-0000-00000000000c'),
  ('00000000-0000-0000-0000-00000000000d');
insert into public.organizations (id, name) values ('00000000-0000-0000-0000-0000000000f1', 'Class 1');
insert into public.memberships (org_id, user_id, role) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-00000000000a', 'member'),
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-00000000000c', 'coach');

create or replace function pg_temp.as_user(uid text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', uid, true);
  execute 'set local role authenticated';
end $$;

-- ---------- A writes own data (batched upsert, 2 devices same day) ----------
begin;
select pg_temp.as_user('00000000-0000-0000-0000-00000000000a');
insert into public.devices (id, ble_name, model) values
  ('00000000-0000-0000-0000-0000000000d1', 'SmartHealth-nRF52840', 'nrf52840'),
  ('00000000-0000-0000-0000-0000000000d2', 'SmartHealth-FullTest', 'esp32c6');
insert into public.daily_summaries (day, device_id, tz, score, good_s, slouch_count, hourly, events) values
  ('2026-12-24', '00000000-0000-0000-0000-0000000000d1', 'Asia/Bangkok', 80, 3600, 3, '[[1,2,3,4,5]]', '[[36000,40,2,215]]'),
  ('2026-12-24', '00000000-0000-0000-0000-0000000000d2', 'Asia/Bangkok', 70, 1800, 5, '[]', '[]')
on conflict (user_id, day, device_id) do update
  set score = excluded.score, good_s = excluded.good_s, slouch_count = excluded.slouch_count,
      hourly = excluded.hourly, events = excluded.events;
-- second upsert of the same rows must update, not duplicate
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
insert into public.profiles (id, display_name) values ('00000000-0000-0000-0000-00000000000a', 'Student A');
commit;

-- ---------- A cannot write as someone else ----------
begin;
select pg_temp.as_user('00000000-0000-0000-0000-00000000000a');
do $$ begin
  begin
    insert into public.reflections (user_id, day) values ('00000000-0000-0000-0000-00000000000b', '2026-12-24');
    raise exception 'A inserted a row for B';
  exception when insufficient_privilege then null; -- RLS violation expected
  end;
end $$;
commit;

-- ---------- B sees nothing of A ----------
begin;
select pg_temp.as_user('00000000-0000-0000-0000-00000000000b');
do $$ begin
  if (select count(*) from public.daily_summaries) <> 0 then raise exception 'B sees A daily rows'; end if;
  if (select count(*) from public.profiles) <> 0 then raise exception 'B sees A profile'; end if;
  if (select count(*) from public.memberships) <> 0 then raise exception 'B sees memberships'; end if;
end $$;
commit;

-- ---------- C (coach of org1) reads A, cannot modify ----------
begin;
select pg_temp.as_user('00000000-0000-0000-0000-00000000000c');
do $$
declare n int;
begin
  if (select count(*) from public.daily_summaries) <> 2 then raise exception 'C cannot see A daily rows'; end if;
  if (select count(*) from public.sessions) <> 1 then raise exception 'C cannot see A session'; end if;
  if (select count(*) from public.profiles) <> 1 then raise exception 'C cannot see A profile'; end if;
  if (select count(*) from public.memberships) <> 2 then raise exception 'C cannot see org memberships'; end if;
  update public.daily_summaries set score = 1;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'C modified A data'; end if;
  delete from public.sessions;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'C deleted A data'; end if;
end $$;
commit;

-- ---------- D outsider ----------
begin;
select pg_temp.as_user('00000000-0000-0000-0000-00000000000d');
do $$ begin
  if (select count(*) from public.daily_summaries) + (select count(*) from public.organizations) <> 0 then
    raise exception 'D sees data'; end if;
end $$;
commit;

-- ---------- anon has no table access ----------
begin;
set local role anon;
do $$ begin
  begin
    perform 1 from public.daily_summaries limit 1;
    raise exception 'anon can read daily_summaries';
  exception when insufficient_privilege then null;
  end;
end $$;
commit;

-- ---------- private helpers are not callable by anon ----------
begin;
set local role anon;
do $$ begin
  begin
    perform private.viewable_user_ids();
    raise exception 'anon can call private helper';
  exception when insufficient_privilege then null;
  end;
end $$;
commit;

-- ---------- updated_at is server-controlled ----------
begin;
select pg_temp.as_user('00000000-0000-0000-0000-00000000000a');
update public.reflections set updated_at = '2000-01-01' where day = '2026-12-24';
do $$ begin
  if (select updated_at from public.reflections where day = '2026-12-24') < now() - interval '1 minute' then
    raise exception 'client could set updated_at'; end if;
end $$;
commit;

select 'ALL RLS TESTS PASSED' as result;
