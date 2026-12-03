#!/usr/bin/env bash
# Proves the business boundary against the real CMHQ policies on a throwaway
# local Postgres. Never connects to Supabase. Needs the Postgres 16 server
# binaries (apt: postgresql-16). pgvector is not needed: the embedding column
# and its index are swapped for plain text in the TEST COPY only.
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

# Supabase's managed pieces, stubbed: roles, auth.users, auth.uid().
PSQL -d postgres -c "create database cmhq_test" 
PSQL -d cmhq_test <<'SQL'
create role anon nologin; create role authenticated nologin; create role service_role nologin bypassrls;
create schema auth;
create table auth.users(id uuid primary key);
create function auth.uid() returns uuid language sql stable as
  $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
grant usage on schema auth to anon, authenticated;
SQL

BASE=supabase/migrations/20261203000000_baseline_cmhq_public.sql
sed -e '/^CREATE EXTENSION IF NOT EXISTS vector/d' \
    -e 's/vector(1536)/text/' \
    -e '/^CREATE INDEX memory_chunks_embedding_idx/d' "$BASE" > "$DIR/baseline.sql"
chmod 644 "$DIR/baseline.sql"
PSQL -d cmhq_test -f "$DIR/baseline.sql"
cp supabase/tests/rls_boundary.sql "$DIR/rls_boundary.sql"; chmod 644 "$DIR/rls_boundary.sql"
PSQL -d cmhq_test -f "$DIR/rls_boundary.sql" 2>&1 | grep -E "ok  |FAIL|ALL BOUNDARY|ERROR" 
