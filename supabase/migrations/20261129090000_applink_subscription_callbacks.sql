-- Keep the latest carrier notification available for support and reconciliation.
-- Use the carrier's event time before receive time because callbacks can arrive out of order.
create view public.subscription_status
with (security_invoker = true) as
with events as (
  select payload->>'applicationId' as application_id, subscriber, status, event_time, received_at, id,
    case
      when event_time ~ '^[0-9]{14}$' then event_time
      when event_time ~ '^[0-9]{10}$' then '20' || event_time || '00'
      when event_time ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}:[0-9]{2}$'
        then translate(event_time, '- :', '')
    end as event_order
  from public.subscription_events
  where payload->>'applicationId' <> '' and subscriber is not null and status is not null
)
select distinct on (application_id, subscriber)
  application_id, subscriber, upper(rtrim(trim(status), '.')) as status, event_time, received_at
from events
where event_order is not null
order by application_id, subscriber, event_order desc, received_at desc, id desc;
revoke all on public.subscription_status from public, anon, authenticated;
grant select on public.subscription_status to service_role;

-- Only a fresh MO request may call Applink to unsubscribe. No sender or message text is kept.
create table public.subscription_sms_opt_outs (
  application_id text not null,
  request_id text not null,
  received_at timestamptz not null default now(),
  primary key (application_id, request_id)
);
alter table public.subscription_sms_opt_outs enable row level security;
revoke all on public.subscription_sms_opt_outs from public, anon, authenticated;
grant select, insert on public.subscription_sms_opt_outs to service_role;
