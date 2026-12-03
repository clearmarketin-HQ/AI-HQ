-- Checks that apply only AFTER 20261203120000_harden_anon_and_search_path.sql.
\set ON_ERROR_STOP on

do $$
declare t text; denied int := 0;
begin
  -- anon holds no privilege on any application table
  for t in select unnest(array['audit_log','connectors','daily_logs','entities','memory_chunks','operators','org_members','orgs','raw_captures','tasks'])
  loop
    if has_table_privilege('anon', 'public.' || t, 'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER') then
      raise exception 'FAIL anon still holds a privilege on %', t;
    end if;
    if has_table_privilege('anon', 'public.' || t, 'SELECT') then
      raise exception 'FAIL anon can still SELECT %', t;
    end if;
    denied := denied + 1;
  end loop;
  raise notice 'ok   anon holds no privilege on % tables', denied;

  -- the signed-in role and the service role are untouched
  if not has_table_privilege('authenticated', 'public.tasks', 'SELECT,INSERT,UPDATE,DELETE') then
    raise exception 'FAIL authenticated lost access to tasks';
  end if;
  if not has_table_privilege('service_role', 'public.tasks', 'SELECT,INSERT,UPDATE,DELETE') then
    raise exception 'FAIL service_role lost access to tasks';
  end if;
  raise notice 'ok   authenticated and service_role keep their access';

  -- fixed search_path on the SECURITY DEFINER function, body and grants intact
  if not exists (select 1 from pg_proc p where p.oid = 'public.current_operator_orgs()'::regprocedure
                 and p.prosecdef and p.proconfig @> array['search_path=public']) then
    raise exception 'FAIL current_operator_orgs() has no fixed search_path';
  end if;
  if not has_function_privilege('authenticated', 'public.current_operator_orgs()', 'EXECUTE') then
    raise exception 'FAIL authenticated cannot execute current_operator_orgs()';
  end if;
  raise notice 'ok   current_operator_orgs() has search_path=public and stays executable';
end $$;

-- anon cannot truncate (the gap this migration closes)
do $$ begin
  set local role anon;
  begin
    truncate table public.tasks;
    raise exception 'FAIL anon truncated tasks';
  exception when insufficient_privilege then raise notice 'ok   anon cannot truncate tasks';
  end;
  reset role;
end $$;

-- running the migration a second time is harmless (idempotent) is checked by the script.
\echo ALL HARDENING CHECKS PASSED
