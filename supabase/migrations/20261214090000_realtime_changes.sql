-- Lets the app hear about a person's own meals and water as they are saved,
-- so Today updates by itself when a meal is logged by text message.
--
-- Realtime applies row-level security, so each person only receives changes to
-- their own rows (the select policies on both tables already limit them).
-- Safe to run twice.

do $$
declare
  t text;
begin
  foreach t in array array['meals', 'water_logs'] loop
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = t
    ) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;
