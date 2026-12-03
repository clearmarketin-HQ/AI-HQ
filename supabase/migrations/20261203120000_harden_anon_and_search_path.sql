-- Hardening for CMHQ (owner approved 2026-12-03). Two changes, nothing else:
--   1. The anonymous role loses every privilege on the application tables.
--   2. current_operator_orgs() gets a fixed search_path.
--
-- Why it is safe to apply while the app is running:
--   * Nothing in the app reads tables as `anon`. Login uses Supabase Auth only;
--     signed-in pages use `authenticated`; the Telegram and capture routes use
--     `service_role`. None of those privileges change.
--   * The whole file is one short transaction of metadata-only statements (no
--     table rewrite, no data touched, no index build).
--   * REVOKE and ALTER FUNCTION change catalog entries only. They take no lock
--     on the application tables, so they neither wait for running queries nor
--     block new ones (checked: the test applies it while another session holds
--     an exclusive lock on public.tasks). lock_timeout and statement_timeout
--     stay as a safety net, so a surprise would fail fast instead of queuing.
--   * Both statements are idempotent: running twice is harmless.
--
-- Roll back (also fast, same lock_timeout advice):
--   GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE
--     public.audit_log, public.connectors, public.daily_logs, public.entities,
--     public.memory_chunks, public.operators, public.org_members, public.orgs,
--     public.raw_captures, public.tasks TO anon;
--   ALTER FUNCTION public.current_operator_orgs() RESET search_path;

begin;
set local lock_timeout = '3s';
set local statement_timeout = '15s';

-- 1. Anonymous role: no table privileges. Row-level security already hid
--    rows from it, but it also held TRUNCATE, which row security does not cover.
revoke all privileges on table
  public.audit_log, public.connectors, public.daily_logs, public.entities,
  public.memory_chunks, public.operators, public.org_members, public.orgs,
  public.raw_captures, public.tasks
from anon;

-- 2. SECURITY DEFINER function with a fixed search_path (Supabase security
--    advisor). ALTER keeps the body, owner, grants and the policies that call
--    it exactly as they are. `auth.uid()` is schema-qualified; the tables it
--    reads are in public.
alter function public.current_operator_orgs() set search_path = public;

commit;
