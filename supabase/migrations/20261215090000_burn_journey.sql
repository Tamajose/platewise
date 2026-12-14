-- Weight journey: a manual log of calories burned (steps and workouts), weight
-- check-ins, and the person's own goals. The app only records and shows what
-- the person enters; it suggests no targets or loss rates.
--
-- Each table follows the water log: people read their own rows, and all writes
-- go through pw_journey_write, which the API calls with the service role.

create table public.activity_logs (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  logged_at timestamptz not null default now(),
  kind text not null check (kind in ('steps','workout')),
  steps integer check (steps between 1 and 100000),
  minutes integer check (minutes between 1 and 1440),
  calories integer not null check (calories between 1 and 10000),
  label text check (char_length(label) <= 60),
  updated_at timestamptz not null default now(),
  check ((kind='steps' and steps is not null) or (kind='workout' and minutes is not null))
);
create index activity_logs_user_time_idx on public.activity_logs(user_id,logged_at desc);

create table public.weight_logs (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  logged_at timestamptz not null default now(),
  weight_kg numeric(4,1) not null check (weight_kg between 30 and 350),
  updated_at timestamptz not null default now()
);
create index weight_logs_user_time_idx on public.weight_logs(user_id,logged_at desc);

create table public.journey_goals (
  user_id uuid primary key references auth.users(id) on delete cascade,
  goal_weight_kg numeric(4,1) check (goal_weight_kg between 30 and 350),
  daily_burn_kcal integer check (daily_burn_kcal between 50 and 5000),
  updated_at timestamptz not null default now()
);

alter table public.activity_logs enable row level security;
alter table public.weight_logs enable row level security;
alter table public.journey_goals enable row level security;
revoke all on public.activity_logs,public.weight_logs,public.journey_goals from public,anon,authenticated;
grant select on public.activity_logs,public.weight_logs,public.journey_goals to authenticated;
grant all on public.activity_logs,public.weight_logs,public.journey_goals to service_role;
create policy own_activity_logs on public.activity_logs for select to authenticated using ((select auth.uid())=user_id);
create policy own_weight_logs on public.weight_logs for select to authenticated using ((select auth.uid())=user_id);
create policy own_journey_goals on public.journey_goals for select to authenticated using ((select auth.uid())=user_id);

-- A removed entry cannot come back from a late retry.
alter table public.removed_entries drop constraint removed_entries_kind_check;
alter table public.removed_entries add constraint removed_entries_kind_check
  check (kind in ('meal','water','activity','weight'));

create function public.pw_journey_write(p_user uuid,p_action text,p_data jsonb)
returns jsonb language plpgsql set search_path='' as $$
declare eid uuid := (p_data->>'id')::uuid; a public.activity_logs; w public.weight_logs; g public.journey_goals;
begin
  perform pg_advisory_xact_lock(hashtextextended(p_user::text,741));
  if exists(select 1 from public.deletion_jobs where user_id=p_user) then raise exception 'DELETION_PENDING'; end if;
  case p_action
    when 'log_activity' then
      select * into a from public.activity_logs where user_id=p_user and id=eid;
      if a.id is not null then return to_jsonb(a); end if;
      if exists(select 1 from public.removed_entries where user_id=p_user and entry_id=eid and kind='activity') then raise exception 'NOT_FOUND'; end if;
      insert into public.activity_logs(id,user_id,kind,steps,minutes,calories,label)
        values(eid,p_user,p_data->>'kind',(p_data->>'steps')::integer,(p_data->>'minutes')::integer,
          (p_data->>'calories')::integer,nullif(p_data->>'label',''))
        returning * into a;
      return to_jsonb(a);
    when 'delete_activity' then
      if exists(select 1 from public.activity_logs where user_id=p_user and id=eid) then
        insert into public.removed_entries(user_id,entry_id,kind) values(p_user,eid,'activity') on conflict do nothing;
        delete from public.activity_logs where user_id=p_user and id=eid;
      end if;
      return '{"removed":true}'::jsonb;
    when 'log_weight' then
      select * into w from public.weight_logs where user_id=p_user and id=eid;
      if w.id is not null then return to_jsonb(w); end if;
      if exists(select 1 from public.removed_entries where user_id=p_user and entry_id=eid and kind='weight') then raise exception 'NOT_FOUND'; end if;
      insert into public.weight_logs(id,user_id,weight_kg) values(eid,p_user,(p_data->>'weight_kg')::numeric)
        returning * into w;
      return to_jsonb(w);
    when 'delete_weight' then
      if exists(select 1 from public.weight_logs where user_id=p_user and id=eid) then
        insert into public.removed_entries(user_id,entry_id,kind) values(p_user,eid,'weight') on conflict do nothing;
        delete from public.weight_logs where user_id=p_user and id=eid;
      end if;
      return '{"removed":true}'::jsonb;
    when 'set_journey_goal' then
      insert into public.journey_goals(user_id,goal_weight_kg,daily_burn_kcal)
        values(p_user,(p_data->>'goal_weight_kg')::numeric,(p_data->>'daily_burn_kcal')::integer)
        on conflict (user_id) do update set goal_weight_kg=excluded.goal_weight_kg,
          daily_burn_kcal=excluded.daily_burn_kcal,updated_at=clock_timestamp()
        returning * into g;
      return to_jsonb(g);
    else raise exception 'INVALID_ACTION';
  end case;
end;
$$;

-- What the journey screen shows: the goals, the last 120 days of burn entries
-- and the last year of weight check-ins. Runs as the caller, so row-level
-- security limits it to their own rows.
create function public.pw_journey()
returns jsonb language sql stable security invoker set search_path='' as $$
  select jsonb_build_object(
    'goal',(select to_jsonb(g) from public.journey_goals g where g.user_id=auth.uid()),
    'activities',coalesce((select jsonb_agg(to_jsonb(a) order by a.logged_at)
      from public.activity_logs a where a.user_id=auth.uid() and a.logged_at>=now()-interval '120 days'),'[]'::jsonb),
    'weights',coalesce((select jsonb_agg(to_jsonb(w) order by w.logged_at)
      from public.weight_logs w where w.user_id=auth.uid() and w.logged_at>=now()-interval '366 days'),'[]'::jsonb));
$$;

revoke all on function public.pw_journey_write(uuid,text,jsonb) from public,anon,authenticated;
grant execute on function public.pw_journey_write(uuid,text,jsonb) to service_role;
revoke all on function public.pw_journey() from public,anon;
grant execute on function public.pw_journey() to authenticated;

-- Deleting a person's data also removes the journey.
create or replace function public.pw_delete_finalize(p_user uuid,p_account boolean)
returns jsonb language plpgsql set search_path='' as $$
declare job public.deletion_jobs;
begin
  perform pg_advisory_xact_lock(hashtextextended(p_user::text,741));
  select * into job from public.deletion_jobs where user_id=p_user;
  if not found then return jsonb_build_object('delete_account',false); end if;
  if job.delete_account and not p_account then raise exception 'DELETION_PENDING'; end if;
  if exists(select 1 from storage.objects where bucket_id='meal-media' and split_part(name,'/',1)=p_user::text)
    then raise exception 'STORAGE_PENDING'; end if;
  delete from public.meals where user_id=p_user;
  delete from public.water_logs where user_id=p_user;
  delete from public.activity_logs where user_id=p_user;
  delete from public.weight_logs where user_id=p_user;
  delete from public.journey_goals where user_id=p_user;
  delete from public.removed_entries where user_id=p_user;
  delete from public.target_history where user_id=p_user;
  delete from public.food_corrections where user_id=p_user;
  delete from public.ai_usage where user_id=p_user;
  delete from public.ai_cache where user_id=p_user;
  delete from public.asset_jobs where user_id=p_user;
  delete from public.sms_contacts where user_id=p_user;
  delete from public.sms_pending where user_id=p_user;
  delete from public.sms_otp_log where user_id=p_user;
  delete from public.sms_outbox where user_id=p_user;
  delete from public.sms_meal_pending where user_id=p_user;
  delete from public.sms_meal_requests where user_id=p_user;
  delete from public.profiles where user_id=p_user;
  if job.delete_account then
    update public.deletion_jobs set rows_cleared_at=now() where user_id=p_user;
  else
    delete from public.deletion_jobs where user_id=p_user;
  end if;
  return jsonb_build_object('delete_account',job.delete_account);
end;
$$;
