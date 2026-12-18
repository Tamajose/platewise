-- The daily summary text now reports calories burned beside calories eaten, so
-- the candidate list also carries today's burn and the person's daily burn goal.
-- Same signature as before; only the rows it returns gain two fields.
create or replace function public.pw_sms_candidates(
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
      'meals', coalesce(m.meals, '[]'::jsonb),
      'burned_kcal', coalesce(b.total, 0),
      'burn_target', g.daily_burn_kcal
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
      select sum(a.calories)::integer as total from public.activity_logs a
      where a.user_id = c.user_id
        and (a.logged_at at time zone p.timezone)::date = t.local_day
    ) b on true
    left join public.journey_goals g on g.user_id = c.user_id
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
