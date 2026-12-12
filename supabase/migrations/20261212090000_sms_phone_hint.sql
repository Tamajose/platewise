-- The last digits of the number the person verified, kept so the app can show
-- which phone it is. The subscriber id cannot be used for this, because the
-- carrier may return a masked value with no usable digits.
alter table public.sms_contacts add column phone_hint text check (phone_hint ~ '^[0-9]{3}$');
