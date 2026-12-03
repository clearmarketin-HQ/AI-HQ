-- Clear Market-In Headquarters (CMHQ) | Supabase project jiqmvetvcqjepiiyaceq
-- Live public schema extracted from PostgreSQL catalogs on 2026-12-03.
-- Cross-checked table names with the Supabase Schema Visualizer.
-- Includes 10 tables, 83 columns, 31 constraints, 1 application function,
-- 1 standalone index, 10 row-level security settings and 10 policies,
-- and observed grants for the public schema, its tables and application function.
-- No table rows, passwords, or keys. This is a catalog-based export.
-- Managed schemas, roles, and default privileges are outside this export.
-- References Supabase's auth.users/auth.uid() and built-in roles. Extension
-- statements below document the live configuration and are commented out
-- for managed extensions. This file has not been tested as a restore script.

-- Installed extensions
-- CREATE EXTENSION IF NOT EXISTS pg_stat_statements WITH SCHEMA extensions;
-- CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;
-- CREATE EXTENSION IF NOT EXISTS plpgsql WITH SCHEMA pg_catalog;
-- CREATE EXTENSION IF NOT EXISTS supabase_vault WITH SCHEMA vault;
-- CREATE EXTENSION IF NOT EXISTS "uuid-ossp" WITH SCHEMA extensions;
CREATE EXTENSION IF NOT EXISTS vector WITH SCHEMA public;

-- Tables
CREATE TABLE public.audit_log (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  org_id uuid,
  user_id uuid,
  action text NOT NULL,
  resource_type text,
  resource_id uuid,
  metadata jsonb DEFAULT '{}'::jsonb NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.connectors (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  org_id uuid NOT NULL,
  kind text NOT NULL,
  status text DEFAULT 'active'::text NOT NULL,
  config jsonb DEFAULT '{}'::jsonb NOT NULL,
  last_seen_at timestamp with time zone,
  created_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.daily_logs (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  org_id uuid NOT NULL,
  user_id uuid,
  log_date date NOT NULL,
  notes text,
  mood text,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.entities (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  org_id uuid NOT NULL,
  user_id uuid,
  name text NOT NULL,
  kind text,
  metadata jsonb DEFAULT '{}'::jsonb NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.memory_chunks (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  org_id uuid,
  user_id uuid,
  source_type text NOT NULL,
  source_id uuid,
  text text NOT NULL,
  embedding vector(1536),
  created_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.operators (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  auth_id uuid,
  name text NOT NULL,
  role text DEFAULT 'operator'::text NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  telegram_id bigint
);

CREATE TABLE public.org_members (
  org_id uuid NOT NULL,
  operator_id uuid NOT NULL,
  role text DEFAULT 'operator'::text NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.orgs (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  slug text NOT NULL,
  name text NOT NULL,
  brand text,
  domain text,
  status text DEFAULT 'active'::text NOT NULL,
  metadata jsonb DEFAULT '{}'::jsonb NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.raw_captures (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  org_id uuid,
  user_id uuid,
  source text NOT NULL,
  raw_text text,
  audio_url text,
  classification jsonb,
  llm_source text,
  routed_to text,
  routed_id uuid,
  created_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.tasks (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  org_id uuid NOT NULL,
  user_id uuid,
  title text NOT NULL,
  description text,
  urgency text DEFAULT 'this_week'::text NOT NULL,
  key boolean DEFAULT false NOT NULL,
  priority_score double precision DEFAULT 0 NOT NULL,
  time_estimate_min integer,
  tags text[] DEFAULT '{}'::text[],
  due_date date,
  owner text,
  entity_id uuid,
  completed_at timestamp with time zone,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL
);

-- Constraints, with foreign keys after primary and unique keys
ALTER TABLE public.audit_log ADD CONSTRAINT audit_log_pkey PRIMARY KEY (id);

ALTER TABLE public.connectors ADD CONSTRAINT connectors_pkey PRIMARY KEY (id);

ALTER TABLE public.daily_logs ADD CONSTRAINT daily_logs_pkey PRIMARY KEY (id);

ALTER TABLE public.entities ADD CONSTRAINT entities_pkey PRIMARY KEY (id);

ALTER TABLE public.memory_chunks ADD CONSTRAINT memory_chunks_pkey PRIMARY KEY (id);

ALTER TABLE public.operators ADD CONSTRAINT operators_pkey PRIMARY KEY (id);

ALTER TABLE public.org_members ADD CONSTRAINT org_members_pkey PRIMARY KEY (org_id, operator_id);

ALTER TABLE public.orgs ADD CONSTRAINT orgs_pkey PRIMARY KEY (id);

ALTER TABLE public.raw_captures ADD CONSTRAINT raw_captures_pkey PRIMARY KEY (id);

ALTER TABLE public.tasks ADD CONSTRAINT tasks_pkey PRIMARY KEY (id);

ALTER TABLE public.daily_logs ADD CONSTRAINT daily_logs_org_id_user_id_log_date_key UNIQUE (org_id, user_id, log_date);

ALTER TABLE public.operators ADD CONSTRAINT operators_auth_id_key UNIQUE (auth_id);

ALTER TABLE public.operators ADD CONSTRAINT operators_telegram_id_key UNIQUE (telegram_id);

ALTER TABLE public.orgs ADD CONSTRAINT orgs_slug_key UNIQUE (slug);

ALTER TABLE public.audit_log ADD CONSTRAINT audit_log_org_id_fkey FOREIGN KEY (org_id) REFERENCES orgs(id);

ALTER TABLE public.audit_log ADD CONSTRAINT audit_log_user_id_fkey FOREIGN KEY (user_id) REFERENCES operators(id);

ALTER TABLE public.connectors ADD CONSTRAINT connectors_org_id_fkey FOREIGN KEY (org_id) REFERENCES orgs(id) ON DELETE CASCADE;

ALTER TABLE public.daily_logs ADD CONSTRAINT daily_logs_org_id_fkey FOREIGN KEY (org_id) REFERENCES orgs(id) ON DELETE CASCADE;

ALTER TABLE public.daily_logs ADD CONSTRAINT daily_logs_user_id_fkey FOREIGN KEY (user_id) REFERENCES operators(id);

ALTER TABLE public.entities ADD CONSTRAINT entities_org_id_fkey FOREIGN KEY (org_id) REFERENCES orgs(id) ON DELETE CASCADE;

ALTER TABLE public.entities ADD CONSTRAINT entities_user_id_fkey FOREIGN KEY (user_id) REFERENCES operators(id);

ALTER TABLE public.memory_chunks ADD CONSTRAINT memory_chunks_org_id_fkey FOREIGN KEY (org_id) REFERENCES orgs(id) ON DELETE CASCADE;

ALTER TABLE public.memory_chunks ADD CONSTRAINT memory_chunks_user_id_fkey FOREIGN KEY (user_id) REFERENCES operators(id);

ALTER TABLE public.operators ADD CONSTRAINT operators_auth_id_fkey FOREIGN KEY (auth_id) REFERENCES auth.users(id) ON DELETE CASCADE;

ALTER TABLE public.org_members ADD CONSTRAINT org_members_operator_id_fkey FOREIGN KEY (operator_id) REFERENCES operators(id) ON DELETE CASCADE;

ALTER TABLE public.org_members ADD CONSTRAINT org_members_org_id_fkey FOREIGN KEY (org_id) REFERENCES orgs(id) ON DELETE CASCADE;

ALTER TABLE public.raw_captures ADD CONSTRAINT raw_captures_org_id_fkey FOREIGN KEY (org_id) REFERENCES orgs(id);

ALTER TABLE public.raw_captures ADD CONSTRAINT raw_captures_user_id_fkey FOREIGN KEY (user_id) REFERENCES operators(id);

ALTER TABLE public.tasks ADD CONSTRAINT tasks_entity_id_fkey FOREIGN KEY (entity_id) REFERENCES entities(id);

ALTER TABLE public.tasks ADD CONSTRAINT tasks_org_id_fkey FOREIGN KEY (org_id) REFERENCES orgs(id) ON DELETE CASCADE;

ALTER TABLE public.tasks ADD CONSTRAINT tasks_user_id_fkey FOREIGN KEY (user_id) REFERENCES operators(id);

-- Application functions
CREATE OR REPLACE FUNCTION public.current_operator_orgs()
 RETURNS SETOF uuid
 LANGUAGE sql
 STABLE SECURITY DEFINER
AS $function$
  select m.org_id from org_members m
  join operators o on o.id = m.operator_id
  where o.auth_id = auth.uid();
$function$
;

-- Standalone indexes
CREATE INDEX memory_chunks_embedding_idx ON public.memory_chunks USING ivfflat (embedding vector_cosine_ops) WITH (lists='100');

-- Row-level security
ALTER TABLE public.audit_log ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.connectors ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.daily_logs ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.entities ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.memory_chunks ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.operators ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.org_members ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.orgs ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.raw_captures ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.tasks ENABLE ROW LEVEL SECURITY;

-- Policies
CREATE POLICY audit_org ON public.audit_log AS PERMISSIVE FOR SELECT TO PUBLIC USING ((org_id IN ( SELECT current_operator_orgs() AS current_operator_orgs)));

CREATE POLICY connectors_org ON public.connectors AS PERMISSIVE FOR ALL TO PUBLIC USING ((org_id IN ( SELECT current_operator_orgs() AS current_operator_orgs)));

CREATE POLICY daily_logs_org ON public.daily_logs AS PERMISSIVE FOR ALL TO PUBLIC USING ((org_id IN ( SELECT current_operator_orgs() AS current_operator_orgs)));

CREATE POLICY entities_org ON public.entities AS PERMISSIVE FOR ALL TO PUBLIC USING ((org_id IN ( SELECT current_operator_orgs() AS current_operator_orgs)));

CREATE POLICY memory_org ON public.memory_chunks AS PERMISSIVE FOR ALL TO PUBLIC USING ((org_id IN ( SELECT current_operator_orgs() AS current_operator_orgs)));

CREATE POLICY operators_self ON public.operators AS PERMISSIVE FOR SELECT TO PUBLIC USING ((auth_id = auth.uid()));

CREATE POLICY members_org ON public.org_members AS PERMISSIVE FOR ALL TO PUBLIC USING ((org_id IN ( SELECT current_operator_orgs() AS current_operator_orgs)));

CREATE POLICY orgs_member_read ON public.orgs AS PERMISSIVE FOR SELECT TO PUBLIC USING ((id IN ( SELECT current_operator_orgs() AS current_operator_orgs)));

CREATE POLICY captures_org ON public.raw_captures AS PERMISSIVE FOR ALL TO PUBLIC USING ((org_id IN ( SELECT current_operator_orgs() AS current_operator_orgs)));

CREATE POLICY tasks_org ON public.tasks AS PERMISSIVE FOR ALL TO PUBLIC USING ((org_id IN ( SELECT current_operator_orgs() AS current_operator_orgs)));

-- Schema grants
GRANT CREATE ON SCHEMA public TO pg_database_owner;

GRANT USAGE ON SCHEMA public TO PUBLIC;

GRANT USAGE ON SCHEMA public TO anon;

GRANT USAGE ON SCHEMA public TO authenticated;

GRANT USAGE ON SCHEMA public TO pg_database_owner;

GRANT USAGE ON SCHEMA public TO postgres;

GRANT USAGE ON SCHEMA public TO service_role;

-- Table grants
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.audit_log TO anon;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.audit_log TO authenticated;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.audit_log TO postgres WITH GRANT OPTION;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.audit_log TO service_role;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.connectors TO anon;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.connectors TO authenticated;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.connectors TO postgres WITH GRANT OPTION;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.connectors TO service_role;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.daily_logs TO anon;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.daily_logs TO authenticated;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.daily_logs TO postgres WITH GRANT OPTION;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.daily_logs TO service_role;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.entities TO anon;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.entities TO authenticated;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.entities TO postgres WITH GRANT OPTION;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.entities TO service_role;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.memory_chunks TO anon;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.memory_chunks TO authenticated;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.memory_chunks TO postgres WITH GRANT OPTION;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.memory_chunks TO service_role;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.operators TO anon;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.operators TO authenticated;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.operators TO postgres WITH GRANT OPTION;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.operators TO service_role;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.org_members TO anon;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.org_members TO authenticated;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.org_members TO postgres WITH GRANT OPTION;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.org_members TO service_role;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.orgs TO anon;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.orgs TO authenticated;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.orgs TO postgres WITH GRANT OPTION;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.orgs TO service_role;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.raw_captures TO anon;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.raw_captures TO authenticated;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.raw_captures TO postgres WITH GRANT OPTION;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.raw_captures TO service_role;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.tasks TO anon;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.tasks TO authenticated;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.tasks TO postgres WITH GRANT OPTION;

GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.tasks TO service_role;

-- Application function grants
GRANT EXECUTE ON FUNCTION public.current_operator_orgs() TO PUBLIC;

GRANT EXECUTE ON FUNCTION public.current_operator_orgs() TO anon;

GRANT EXECUTE ON FUNCTION public.current_operator_orgs() TO authenticated;

GRANT EXECUTE ON FUNCTION public.current_operator_orgs() TO postgres WITH GRANT OPTION;

GRANT EXECUTE ON FUNCTION public.current_operator_orgs() TO service_role;

