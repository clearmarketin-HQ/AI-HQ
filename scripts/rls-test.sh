#!/usr/bin/env bash
# Proves the business boundary and the hardening migration against the real
# CMHQ policies on a throwaway local Postgres. Never connects to Supabase.
# Needs the Postgres 16 server binaries (apt: postgresql-16). pgvector is not
# needed: the embedding column and its index are swapped for plain text in the
# TEST COPY only.
set -euo pipefail
cd "$(dirname "$0")/.."
BIN=${PG_BIN:-/usr/lib/postgresql/16/bin}
DIR=$(mktemp -d /tmp/cmhq-rls-XXXXXX)
SOCK=$DIR/sock; mkdir -p "$SOCK"
if [ "$(id -u)" = 0 ]; then RUN() { runuser -u postgres -- "$@"; }; chown postgres "$DIR" "$SOCK"; chmod 755 "$DIR"; else RUN() { "$@"; }; fi
trap 'RUN "$BIN/pg_ctl" -D "$DIR/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$DIR"' EXIT

RUN "$BIN/initdb" -D "$DIR/data" -A trust -U postgres >/dev/null
RUN "$BIN/pg_ctl" -D "$DIR/data" -o "-c listen_addresses='' -k $SOCK" -l "$DIR/log" -w start >/dev/null
PSQL() { RUN psql -h "$SOCK" -U postgres -v ON_ERROR_STOP=1 -q "$@"; }

BASE=supabase/migrations/20261203000000_baseline_cmhq_public.sql
HARD=supabase/migrations/20261203120000_harden_anon_and_search_path.sql
sed -e '/^CREATE EXTENSION IF NOT EXISTS vector/d' -e 's/vector(1536)/text/' \
    -e '/^CREATE INDEX memory_chunks_embedding_idx/d' "$BASE" > "$DIR/baseline.sql"
cp "$HARD" "$DIR/harden.sql"; cp supabase/tests/rls_boundary.sql supabase/tests/hardening.sql "$DIR/"
chmod 644 "$DIR"/*.sql

newdb() {  # newdb NAME : empty database with Supabase's managed pieces stubbed + the baseline
  PSQL -d postgres -c "create database $1"
  PSQL -d "$1" <<'SQL'
do $$ begin
  if not exists (select 1 from pg_roles where rolname='anon') then create role anon nologin; end if;
  if not exists (select 1 from pg_roles where rolname='authenticated') then create role authenticated nologin; end if;
  if not exists (select 1 from pg_roles where rolname='service_role') then create role service_role nologin bypassrls; end if;
end $$;
create schema auth;
create table auth.users(id uuid primary key);
create function auth.uid() returns uuid language sql stable as
  $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
grant usage on schema auth to anon, authenticated;
SQL
  PSQL -d "$1" -f "$DIR/baseline.sql"
}
keep() { grep -E "ok  |FAIL|ALL .* PASSED|ERROR|LOCK" || true; }

echo "== 1. Boundary on the baseline as it is live today"
newdb before
PSQL -d before -f "$DIR/rls_boundary.sql" 2>&1 | keep

echo "== 2. Hardening applied twice (idempotent), then boundary again + hardening checks"
newdb after
PSQL -d after -f "$DIR/harden.sql"
PSQL -d after -f "$DIR/harden.sql"
PSQL -d after -f "$DIR/rls_boundary.sql" 2>&1 | keep
PSQL -d after -f "$DIR/hardening.sql" 2>&1 | keep

echo "== 3. Concurrency: the migration never blocks readers and never queues behind a schema change"
newdb busy
# 3a. a long-running read does not block it (and it does not block the read)
( PSQL -d busy -c "begin; select count(*) from tasks; select pg_sleep(6); commit;" >/dev/null 2>&1 ) &
HOLD=$!; sleep 1
START=$(date +%s)
PSQL -d busy -f "$DIR/harden.sql" >/dev/null
ELAPSED=$(( $(date +%s) - START ))
[ "$ELAPSED" -le 3 ] && echo "ok   ran alongside a long read in ${ELAPSED}s without waiting" || { echo "FAIL waited ${ELAPSED}s behind a read"; exit 1; }
wait $HOLD || true
# 3b. even while another session holds an EXCLUSIVE lock on the table (a schema change in flight),
#     the migration does not wait: it only edits catalog entries. The holder is not disturbed.
PSQL -d busy -c "grant select on table public.tasks to anon" >/dev/null   # undo 3a so 3b has something to revoke
( PSQL -d busy -c "begin; lock table public.tasks in access exclusive mode; select pg_sleep(5); commit;" >/dev/null 2>&1 ) &
HOLD=$!; sleep 1
START=$(date +%s)
PSQL -d busy -f "$DIR/harden.sql" >/dev/null
ELAPSED=$(( $(date +%s) - START ))
[ "$ELAPSED" -le 2 ] && echo "ok   applied in ${ELAPSED}s with the table exclusively locked by another session (no lock wait)" || { echo "FAIL waited ${ELAPSED}s"; exit 1; }
[ "$(PSQL -d busy -Atc "select has_table_privilege('anon','public.tasks','SELECT')")" = "f" ] && echo "ok   change took effect" || { echo "FAIL change missing"; exit 1; }
wait $HOLD && echo "ok   the other session finished normally"
