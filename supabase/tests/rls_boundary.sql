-- Business-boundary test for the CMHQ tasks table. Runs against a THROWAWAY
-- Postgres loaded with the baseline migration (scripts/rls-test.sh). It never
-- touches live CMHQ. Fixtures are synthetic.
\set ON_ERROR_STOP on

-- Fixtures (as superuser): two people, two businesses.
--   u1 belongs to business A only.
--   u2 belongs to A and B (a person who runs several businesses).
--   u3 is signed in but belongs to no business.
insert into auth.users(id) values
  ('00000000-0000-4000-8000-0000000000a1'),
  ('00000000-0000-4000-8000-0000000000a2'),
  ('00000000-0000-4000-8000-0000000000a3');
insert into operators(id, auth_id, name) values
  ('00000000-0000-4000-8000-0000000000b1','00000000-0000-4000-8000-0000000000a1','one'),
  ('00000000-0000-4000-8000-0000000000b2','00000000-0000-4000-8000-0000000000a2','two'),
  ('00000000-0000-4000-8000-0000000000b3','00000000-0000-4000-8000-0000000000a3','three');
insert into orgs(id, slug, name) values
  ('00000000-0000-4000-8000-0000000000c1','biz-a','Business A'),
  ('00000000-0000-4000-8000-0000000000c2','biz-b','Business B');
insert into org_members(org_id, operator_id) values
  ('00000000-0000-4000-8000-0000000000c1','00000000-0000-4000-8000-0000000000b1'),
  ('00000000-0000-4000-8000-0000000000c1','00000000-0000-4000-8000-0000000000b2'),
  ('00000000-0000-4000-8000-0000000000c2','00000000-0000-4000-8000-0000000000b2');
insert into tasks(org_id, title, key, priority_score, completed_at) values
  ('00000000-0000-4000-8000-0000000000c1','A key task',  true,  9, null),
  ('00000000-0000-4000-8000-0000000000c1','A normal',    false, 5, null),
  ('00000000-0000-4000-8000-0000000000c1','A done',      true,  9, now()),
  ('00000000-0000-4000-8000-0000000000c2','B key task',  true,  8, null),
  ('00000000-0000-4000-8000-0000000000c2','B normal',    false, 4, null);

-- The query the dashboard sends (see lib/data/tasks.ts): open tasks, key
-- first, then score, top 4, optionally narrowed to one business.
create or replace function pg_temp.priorities(filter_org uuid)
returns text language sql as $$
  select coalesce(string_agg(title, ' | ' order by key desc, priority_score desc), '')
  from (
    select title, key, priority_score from tasks
    where completed_at is null and (filter_org is null or org_id = filter_org)
    order by key desc, priority_score desc limit 4
  ) t
$$;
grant execute on function pg_temp.priorities(uuid) to authenticated, anon;

create or replace function pg_temp.expect(label text, got text, want text)
returns void language plpgsql as $$
begin
  if got is distinct from want then
    raise exception 'FAIL %: got [%], wanted [%]', label, got, want;
  end if;
  raise notice 'ok   %', label;
end $$;
grant execute on function pg_temp.expect(text,text,text) to authenticated, anon;

-- u1 (business A only)
begin;
set local role authenticated;
set local "request.jwt.claim.sub" = '00000000-0000-4000-8000-0000000000a1';
select pg_temp.expect('u1 All Businesses shows only A', pg_temp.priorities(null), 'A key task | A normal');
select pg_temp.expect('u1 filtered to A', pg_temp.priorities('00000000-0000-4000-8000-0000000000c1'), 'A key task | A normal');
select pg_temp.expect('u1 asking for B reveals nothing', pg_temp.priorities('00000000-0000-4000-8000-0000000000c2'), '');
select pg_temp.expect('u1 sees one business', (select string_agg(name, ',') from orgs), 'Business A');
select pg_temp.expect('u1 cannot read B tasks directly', (select count(*)::text from tasks where org_id = '00000000-0000-4000-8000-0000000000c2'), '0');
do $$ begin
  begin
    insert into tasks(org_id, title) values ('00000000-0000-4000-8000-0000000000c2','sneak into B');
    raise exception 'FAIL u1 inserted into B';
  exception when insufficient_privilege then raise notice 'ok   u1 cannot insert into B';
  end;
end $$;
do $$ declare n int; begin
  update tasks set title = 'hijack' where org_id = '00000000-0000-4000-8000-0000000000c2';
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'FAIL u1 updated % rows in B', n; end if;
  raise notice 'ok   u1 cannot update B rows';
end $$;
rollback;

-- u2 (businesses A and B): switching the business changes the list
begin;
set local role authenticated;
set local "request.jwt.claim.sub" = '00000000-0000-4000-8000-0000000000a2';
select pg_temp.expect('u2 All Businesses shows both', pg_temp.priorities(null), 'A key task | B key task | A normal | B normal');
select pg_temp.expect('u2 switched to A', pg_temp.priorities('00000000-0000-4000-8000-0000000000c1'), 'A key task | A normal');
select pg_temp.expect('u2 switched to B', pg_temp.priorities('00000000-0000-4000-8000-0000000000c2'), 'B key task | B normal');
select pg_temp.expect('u2 sees both businesses', (select string_agg(name, ',' order by name) from orgs), 'Business A,Business B');
rollback;

-- u3 (signed in, no business) and a signed-out caller
begin;
set local role authenticated;
set local "request.jwt.claim.sub" = '00000000-0000-4000-8000-0000000000a3';
select pg_temp.expect('u3 with no business sees nothing', pg_temp.priorities(null), '');
rollback;

-- Signed-out caller: either sees nothing (before hardening) or is refused
-- outright (after the anon revoke). Never any data.
do $$
declare n bigint;
begin
  set local role anon;
  begin
    select count(*) into n from orgs;
    if n <> 0 then raise exception 'FAIL signed-out caller saw % businesses', n; end if;
    select count(*) into n from tasks;
    if n <> 0 then raise exception 'FAIL signed-out caller saw % tasks', n; end if;
    raise notice 'ok   signed-out caller sees nothing';
  exception when insufficient_privilege then
    raise notice 'ok   signed-out caller is refused';
  end;
  reset role;
end $$;

\echo ALL BOUNDARY CHECKS PASSED
