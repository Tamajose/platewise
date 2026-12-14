-- Calories burned and weight check-ins now ride along with the dashboard and
-- the stats export, so Today, Progress and the exported file can show them.
-- The functions are replaced with the same body plus two lists.

create or replace function public.pw_overview()
returns jsonb language plpgsql stable security invoker set search_path='' as $$
declare uid uuid := auth.uid(); p public.profiles; local_day date; since_time timestamptz; until_time timestamptz;
  job public.deletion_jobs;
begin
  select * into job from public.deletion_jobs where user_id=uid;
  select * into p from public.profiles where user_id=uid;
  local_day := (now() at time zone coalesce(p.timezone,'UTC'))::date;
  since_time := (local_day-6)::timestamp at time zone coalesce(p.timezone,'UTC');
  until_time := (local_day+1)::timestamp at time zone coalesce(p.timezone,'UTC');
  return jsonb_build_object('profile',case when p.user_id is not null then to_jsonb(p) else null end,'local_day',local_day,
    'meals',coalesce((select jsonb_agg(public.pw_meal_json(m.id) order by consumed_at)
      from public.meals m where user_id=uid and consumed_at>=since_time and consumed_at<until_time),'[]'::jsonb),
    'targets',coalesce((select jsonb_agg(jsonb_build_object('effective_on',effective_on,'target_kcal',target_kcal) order by effective_on)
      from public.target_history where user_id=uid and effective_on<=local_day and effective_on>=coalesce(
        (select max(effective_on) from public.target_history where user_id=uid and effective_on<=local_day-6),local_day-6
      )),'[]'::jsonb),
    'water',coalesce((select jsonb_agg(to_jsonb(w) order by logged_at)
      from public.water_logs w where user_id=uid and logged_at>=since_time and logged_at<until_time),'[]'::jsonb),
    'activities',coalesce((select jsonb_agg(to_jsonb(a) order by logged_at)
      from public.activity_logs a where user_id=uid and logged_at>=since_time and logged_at<until_time),'[]'::jsonb),
    'weights',coalesce((select jsonb_agg(to_jsonb(x) order by logged_at)
      from public.weight_logs x where user_id=uid and logged_at>=since_time and logged_at<until_time),'[]'::jsonb),
    'pending_asset_count',(select count(*) from public.asset_jobs where user_id=uid),
    'deletion_pending',job.user_id is not null,
    'deletion_account',coalesce(job.delete_account,false));
end;
$$;

create or replace function public.pw_export(p_days integer)
returns jsonb language plpgsql stable security invoker set search_path='' as $$
declare uid uuid := auth.uid(); p public.profiles; local_day date; first_day date;
  available integer; chosen integer; since_time timestamptz; until_time timestamptz; start_day date;
begin
  if p_days is null or p_days < 7 or p_days > 365 then
    raise exception 'Export length must be 7 to 365 days.' using errcode='22023';
  end if;
  select * into p from public.profiles where user_id=uid;
  if p.user_id is null then
    return jsonb_build_object('profile',null);
  end if;
  local_day := (now() at time zone p.timezone)::date;
  first_day := least(
    (select (min(consumed_at) at time zone p.timezone)::date from public.meals where user_id=uid),
    (select (min(logged_at) at time zone p.timezone)::date from public.water_logs where user_id=uid),
    (select (min(logged_at) at time zone p.timezone)::date from public.activity_logs where user_id=uid),
    (select (min(logged_at) at time zone p.timezone)::date from public.weight_logs where user_id=uid));
  available := case when first_day is null then 0 else local_day-first_day+1 end;
  chosen := least(p_days, greatest(7, available));
  start_day := local_day-(chosen-1);
  since_time := start_day::timestamp at time zone p.timezone;
  until_time := (local_day+1)::timestamp at time zone p.timezone;
  return jsonb_build_object('profile',to_jsonb(p),'local_day',local_day,
    'requested_days',p_days,'days',chosen,'available_days',available,
    'meals',coalesce((select jsonb_agg(public.pw_meal_json(m.id) order by consumed_at)
      from public.meals m where user_id=uid and consumed_at>=since_time and consumed_at<until_time),'[]'::jsonb),
    'targets',coalesce((select jsonb_agg(jsonb_build_object('effective_on',effective_on,'target_kcal',target_kcal) order by effective_on)
      from public.target_history where user_id=uid and effective_on<=local_day and effective_on>=coalesce(
        (select max(effective_on) from public.target_history where user_id=uid and effective_on<=start_day),start_day
      )),'[]'::jsonb),
    'water',coalesce((select jsonb_agg(to_jsonb(w) order by logged_at)
      from public.water_logs w where user_id=uid and logged_at>=since_time and logged_at<until_time),'[]'::jsonb),
    'activities',coalesce((select jsonb_agg(to_jsonb(a) order by logged_at)
      from public.activity_logs a where user_id=uid and logged_at>=since_time and logged_at<until_time),'[]'::jsonb),
    'weights',coalesce((select jsonb_agg(to_jsonb(x) order by logged_at)
      from public.weight_logs x where user_id=uid and logged_at>=since_time and logged_at<until_time),'[]'::jsonb));
end;
$$;
