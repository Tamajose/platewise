-- Logging a meal by text message. A third opt-in switch, the estimate that is
-- waiting for a YES, and a record of each meal text so the number a person may
-- send per day can be limited. Like the other text message tables, nothing but
-- the server may read or write these.

alter table public.sms_contacts add column meal_log boolean not null default false;

-- The estimate sent back by text, kept until the person answers YES or it
-- expires. One per person: a new meal text replaces it.
create table public.sms_meal_pending (
  user_id uuid primary key references auth.users(id) on delete cascade,
  estimate jsonb not null,
  expires_at timestamptz not null,
  created_at timestamptz not null default now()
);

-- Every meal text that was answered, for the daily limit.
create table public.sms_meal_requests (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  requested_at timestamptz not null default now()
);
create index sms_meal_requests_user_idx on public.sms_meal_requests (user_id, requested_at desc);

alter table public.sms_meal_pending enable row level security;
alter table public.sms_meal_requests enable row level security;
revoke all on public.sms_meal_pending, public.sms_meal_requests from public, anon, authenticated;
grant select, insert, update, delete on public.sms_meal_pending, public.sms_meal_requests to service_role;
grant usage, select on sequence public.sms_meal_requests_id_seq to service_role;

-- Deleting a person's data also removes these.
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
