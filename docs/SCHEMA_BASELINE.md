# CMHQ schema baseline

`supabase/migrations/20261203000000_baseline_cmhq_public.sql` is a
catalog export of the **live** CMHQ public schema (project ref
`jiqmvetvcqjepiiyaceq`, exported 2026-12-03): 10 tables, 31 constraints,
`current_operator_orgs()`, RLS on every table and its 10 policies, and the
observed grants. No rows, passwords or keys.

## It is a record, not a change

Live CMHQ already has all of this. **Never run the baseline against live
CMHQ.** To adopt it without replaying it, mark it as already applied:

```
supabase link --project-ref jiqmvetvcqjepiiyaceq
supabase migration repair --status applied 20261203000000
```

Anything later (new migrations) is written as a new timestamped file and
applied with `supabase db push` through the normal approval path.

## What was and was not verified

- Verified: the baseline loads into an empty Postgres 16 (embedding column
  swapped for text in the test copy only; pgvector is not installed there)
  and `scripts/rls-test.sh` passes against its policies.
- **Not verified:** a restore into a fresh *Supabase* project; the export is
  catalog-based, and managed schemas (auth, storage), roles and default
  privileges are outside it.

## Findings from the export (nothing changed in live CMHQ)

1. `operators` has **no `email` column**. The signed-in user maps to an
   operator by `operators.auth_id = auth.users.id`. The capture route used
   `operators.email` and is fixed on this branch.
2. The business boundary is `tasks_org` (and the same shape on every table):
   `org_id IN (SELECT current_operator_orgs())`, which resolves through
   `org_members` and `operators.auth_id = auth.uid()`. It only protects
   queries made with the **signed-in user's session client**. The service-role
   client bypasses it; use that only where the code itself decides access.
3. `anon` held every table privilege, including TRUNCATE (Supabase default
   grants). PostgREST does not expose TRUNCATE and RLS covers row access, but
   revoking is cleaner. **Fixed by `20261203120000_harden_anon_and_search_path.sql`.**
4. `current_operator_orgs()` was `SECURITY DEFINER` with no fixed
   `search_path` (Supabase security advisor). **Same migration sets
   `search_path = public`.**

## Applying the hardening migration (owner approved 2026-12-03)

Safe to apply while the app runs: nothing reads tables as `anon` (login uses
Auth only; signed-in pages use `authenticated`; the Telegram and capture routes
use `service_role`), and the migration only edits catalog entries. It takes no
lock on the application tables, so it cannot queue behind queries or block
them (`npm run test:rls` applies it while another session holds an exclusive
lock on `tasks`). It is idempotent. Either:

- `supabase db push` after `supabase migration repair --status applied 20261203000000`, or
- paste the file into the Supabase SQL editor for project `jiqmvetvcqjepiiyaceq`.

After applying, confirm in the SQL editor:

```sql
select has_table_privilege('anon','public.tasks','SELECT');           -- false
select proconfig from pg_proc where proname = 'current_operator_orgs'; -- {search_path=public}
```

Then sign in to the app and load the dashboard once (orgs and Priorities
should still show). Roll back with the statements at the top of the migration.

## Not done (not asked)

`authenticated` also holds TRUNCATE, REFERENCES and TRIGGER on these tables.
RLS limits rows but not TRUNCATE; revoking those from `authenticated` is the
next hardening step and would be a separate, tested migration.
