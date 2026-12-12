-- Text messages: a verified phone per person, what they opted in to, and a
-- record of what was sent. These tables hold phone numbers, so nothing but the
-- server may read or write them: row level security is on and no policy or
-- grant lets the public or signed-in roles near them.

-- One verified phone per person. The two switches are separate opt-ins and
-- both start off. subscriber_id is kept exactly as the carrier returned it,
-- which can be a masked value.
create table public.sms_contacts (
  user_id uuid primary key references auth.users(id) on delete cascade,
  subscriber_id text not null unique,
  verified_at timestamptz not null default now(),
  consented_at timestamptz not null default now(),
  consent_version text not null,
  daily_summary boolean not null default false,
  water_reminder boolean not null default false,
  updated_at timestamptz not null default now()
);

-- A code that was sent and has not been checked yet. The carrier's reference
-- stays here and is never sent to the app.
create table public.sms_pending (
  user_id uuid primary key references auth.users(id) on delete cascade,
  reference_no text not null,
  phone text not null,
  consent_version text not null,
  expires_at timestamptz not null,
  wrong_attempts integer not null default 0 check (wrong_attempts >= 0),
  created_at timestamptz not null default now()
);

-- Every code request, so the number of paid messages per person can be limited.
create table public.sms_otp_log (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  requested_at timestamptz not null default now()
);
create index sms_otp_log_user_idx on public.sms_otp_log (user_id, requested_at desc);

-- One row per message and local day, so a retry or an overlapping run cannot
-- send the same message twice.
create table public.sms_outbox (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  kind text not null check (kind in ('summary', 'water')),
  local_day date not null,
  status text not null check (status in ('sending', 'sent', 'failed')),
  attempts integer not null default 1,
  request_id text,
  error_code text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, kind, local_day)
);
create index sms_outbox_created_idx on public.sms_outbox (created_at desc);

alter table public.sms_contacts enable row level security;
alter table public.sms_pending enable row level security;
alter table public.sms_otp_log enable row level security;
alter table public.sms_outbox enable row level security;
revoke all on public.sms_contacts, public.sms_pending, public.sms_otp_log, public.sms_outbox
  from public, anon, authenticated;
grant select, insert, update, delete on public.sms_contacts, public.sms_pending, public.sms_otp_log,
  public.sms_outbox to service_role;
grant usage, select on sequence public.sms_otp_log_id_seq to service_role;

-- Who is due a message now. For each person who opted in, the local time comes
-- from their own time zone. A person is due when the local time is in the
-- window that starts at p_time and the day's message has not been sent. The
-- window never runs past midnight, so a message always belongs to the day it
-- describes. The water reminder is due only when less than half the goal is
-- logged. p_user narrows the result to one person. p_force, for testing one
-- person, ignores the window, the water level and what was already sent.
create function public.pw_sms_candidates(
  p_now timestamptz, p_kind text, p_time time, p_window integer, p_user uuid default null,
  p_force boolean default false
) returns jsonb language plpgsql stable set search_path='' as $$
declare result jsonb;
begin
  if p_kind not in ('summary', 'water') then raise exception 'INVALID_KIND'; end if;
  select coalesce(jsonb_agg(row_data), '[]'::jsonb) into result from (
    select jsonb_build_object(
      'user_id', c.user_id,
      'subscriber_id', c.subscriber_id,
      'language', p.preferred_language,
      'local_day', t.local_day,
      'calorie_target', p.daily_calorie_target,
      'water_goal_ml', p.water_goal_ml,
      'water_ml', coalesce(w.total, 0),
      'meals', coalesce(m.meals, '[]'::jsonb)
    ) as row_data
    from public.sms_contacts c
    join public.profiles p on p.user_id = c.user_id
    cross join lateral (select (p_now at time zone p.timezone)::date as local_day,
      (p_now at time zone p.timezone)::time as local_time) t
    left join lateral (
      select sum(amount_ml)::integer as total from public.water_logs wl
      where wl.user_id = c.user_id
        and (wl.logged_at at time zone p.timezone)::date = t.local_day
    ) w on true
    left join lateral (
      select jsonb_agg(jsonb_build_object(
        'names', coalesce((select jsonb_agg(i.name order by i.ordinal) from public.meal_items i where i.meal_id = ml.id), '[]'::jsonb),
        'kcal', ml.representative_calories
      ) order by ml.consumed_at) as meals
      from public.meals ml
      where ml.user_id = c.user_id
        and (ml.consumed_at at time zone p.timezone)::date = t.local_day
    ) m on true
    where (p_user is null or c.user_id = p_user)
      and ((p_kind = 'summary' and c.daily_summary) or (p_kind = 'water' and c.water_reminder))
      and (p_force or (t.local_time >= p_time
        and extract(epoch from t.local_time) / 60 < least(
          extract(epoch from p_time) / 60 + p_window, 1440)))
      and (p_force or not exists (
        select 1 from public.sms_outbox o
        where o.user_id = c.user_id and o.kind = p_kind and o.local_day = t.local_day
          and (o.status in ('sending', 'sent') or o.attempts >= 3)))
      and (p_force or p_kind = 'summary' or coalesce(w.total, 0) * 2 < p.water_goal_ml)
  ) r;
  return result;
end;
$$;
revoke all on function public.pw_sms_candidates(timestamptz, text, time, integer, uuid, boolean)
  from public, anon, authenticated;
grant execute on function public.pw_sms_candidates(timestamptz, text, time, integer, uuid, boolean) to service_role;

-- Deleting a person's data also removes their phone and message history.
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
  delete from public.profiles where user_id=p_user;
  if job.delete_account then
    update public.deletion_jobs set rows_cleared_at=now() where user_id=p_user;
  else
    delete from public.deletion_jobs where user_id=p_user;
  end if;
  return jsonb_build_object('delete_account',job.delete_account);
end;
$$;
