-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — THE WHOLE DATABASE, IN ONE FILE
--
-- Generated 2026-09-06 by introspecting the live
-- database. Feed this into a FRESH Supabase project and it reconstructs the
-- schema: every table, view, function, trigger, policy, grant, index, storage
-- bucket and cron job.
--
-- ── WHY THIS IS NOT THE 66 PATCH FILES CONCATENATED ───────────────────────
-- The patches in this folder are the project's HISTORY. Replaying them
-- reproduces the database by re-living its mistakes: 116 wipes data, 127 ships
-- a broken push trigger that 128 then fixes, several policies are created and
-- later replaced wholesale, and 66 verification blocks run for no reason. This
-- file is the RESULT of that history — the database as it actually is.
--
-- Keep the patches. They carry the reasoning, and every ⚠️ in them is a bug
-- somebody already paid for. This file is for standing the database up again.
--
-- ── WHAT THIS FILE DOES NOT CONTAIN ───────────────────────────────────────
-- 1. DATA. Schema only. No profiles, circles, programmes or attendance.
-- 2. SECRETS. `app_settings` is created empty on purpose — it holds the
--    service-role key on the live project. See §11.
-- 3. The `auth` schema. Supabase owns it and a fresh project brings its own.
-- 4. The `send-push` Edge Function. It is TypeScript, not SQL; deploy it from
--    `supabase/functions/send-push/` and set its secrets. See §11.
--
-- ── ⚠️ ONE KNOWN DEFECT IS REPRODUCED FAITHFULLY ──────────────────────────
-- The library storage bucket is created below as `Library-books` (capital L)
-- because that is its real name on the live project — while every policy, the
-- Dart client and the wipe script all say `library-books`. Postgres compares
-- bucket ids case-sensitively, so library cover and PDF upload have been dead
-- since the feature shipped (bugv2.md, SQL-01).
--
-- On a FRESH project you almost certainly want the lower-case name. §9 emits
-- the live name with the corrected one beside it, commented. Pick one — but
-- pick deliberately, and make the Dart constant in lib/core/storage.dart agree.
-- ═══════════════════════════════════════════════════════════════════════════

-- Bodies are not validated as they are created: functions here reference each
-- other and the views below them, so a strict parse would fail on ordering
-- alone. This is what pg_dump does for the same reason.
SET check_function_bodies = false;

BEGIN;


-- =========================================================================
-- §1 EXTENSIONS
-- pg_net and pg_cron are load-bearing: pg_net carries the push fan-out out of
-- the database (patch 128), pg_cron runs the leaderboard snapshot and the two
-- Rudad jobs (§10).
-- =========================================================================

CREATE EXTENSION IF NOT EXISTS "pg_cron" WITH SCHEMA pg_catalog;
CREATE EXTENSION IF NOT EXISTS "pg_net" WITH SCHEMA extensions;
CREATE EXTENSION IF NOT EXISTS "pg_stat_statements" WITH SCHEMA extensions;
CREATE EXTENSION IF NOT EXISTS "pg_trgm" WITH SCHEMA public;
CREATE EXTENSION IF NOT EXISTS "pgcrypto" WITH SCHEMA extensions;
CREATE EXTENSION IF NOT EXISTS "supabase_vault" WITH SCHEMA vault;
CREATE EXTENSION IF NOT EXISTS "uuid-ossp" WITH SCHEMA extensions;

-- =========================================================================
-- §2 TABLES
-- Columns, defaults and NOT NULL. Primary keys, uniques and checks are inline;
-- foreign keys are deferred to §3 so table order cannot matter.
-- =========================================================================

CREATE TABLE IF NOT EXISTS public.aanat_collection (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  roofka_id uuid NOT NULL,
  muawein_id uuid NOT NULL,
  month integer NOT NULL,
  year integer NOT NULL,
  amount numeric(10,2) DEFAULT 0 NOT NULL,
  collected_on date DEFAULT CURRENT_DATE NOT NULL,
  notes text,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT aanat_collection_muawein_id_month_year_key UNIQUE (muawein_id, month, year),
  CONSTRAINT aanat_collection_pkey PRIMARY KEY (id),
  CONSTRAINT aanat_collection_amount_check CHECK ((amount >= (0)::numeric)),
  CONSTRAINT aanat_collection_month_check CHECK (((month >= 1) AND (month <= 12))),
  CONSTRAINT aanat_collection_year_check CHECK (((year >= 2000) AND (year <= 2200)))
);

CREATE TABLE IF NOT EXISTS public.achievements (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  code text NOT NULL,
  name text NOT NULL,
  description text,
  icon text,
  points integer DEFAULT 0 NOT NULL,
  is_major boolean DEFAULT false NOT NULL,
  category text DEFAULT 'programme'::text NOT NULL,
  is_secret boolean DEFAULT false NOT NULL,
  phase text DEFAULT 'engagement'::text NOT NULL,
  CONSTRAINT achievements_code_key UNIQUE (code),
  CONSTRAINT achievements_pkey PRIMARY KEY (id),
  CONSTRAINT achievements_category_check CHECK ((category = ANY (ARRAY['belonging'::text, 'programme'::text, 'prayer'::text, 'library'::text, 'standing'::text, 'rudad'::text, 'wall'::text]))),
  CONSTRAINT achievements_phase_check CHECK ((phase = ANY (ARRAY['engagement'::text, 'knowledge'::text, 'character'::text])))
);

CREATE TABLE IF NOT EXISTS public.announcements (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  posted_by uuid NOT NULL,
  title text NOT NULL,
  content text NOT NULL,
  target text DEFAULT 'all'::text NOT NULL,
  target_id uuid,
  is_active boolean DEFAULT true NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT announcements_pkey PRIMARY KEY (id),
  CONSTRAINT announcements_target_check CHECK ((target = ANY (ARRAY['all'::text, 'circle'::text, 'pocket'::text, 'roofka_only'::text])))
);

CREATE TABLE IF NOT EXISTS public.app_settings (
  key text NOT NULL,
  value text NOT NULL,
  CONSTRAINT app_settings_pkey PRIMARY KEY (key)
);

CREATE TABLE IF NOT EXISTS public.attendance_records (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  entity_type text NOT NULL,
  entity_id uuid NOT NULL,
  program_id uuid NOT NULL,
  marked_by uuid NOT NULL,
  attended_at date DEFAULT CURRENT_DATE NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT attendance_records_entity_type_entity_id_program_id_key UNIQUE (entity_type, entity_id, program_id),
  CONSTRAINT attendance_records_pkey PRIMARY KEY (id),
  CONSTRAINT attendance_records_entity_type_check CHECK ((entity_type = ANY (ARRAY['profile'::text, 'org_member'::text])))
);

CREATE TABLE IF NOT EXISTS public.audit_log (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  actor_id uuid NOT NULL,
  actor_name text NOT NULL,
  action text NOT NULL,
  target_table text,
  target_id uuid,
  details jsonb,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT audit_log_pkey PRIMARY KEY (id)
);

CREATE TABLE IF NOT EXISTS public.bazms (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  name text NOT NULL,
  description text,
  is_active boolean DEFAULT true NOT NULL,
  avatar_url text,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT bazms_name_key UNIQUE (name),
  CONSTRAINT bazms_pkey PRIMARY KEY (id)
);

CREATE TABLE IF NOT EXISTS public.book_loans (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  book_id uuid NOT NULL,
  borrower_type text NOT NULL,
  borrower_id uuid NOT NULL,
  borrower_name text NOT NULL,
  issued_by uuid NOT NULL,
  issued_at date DEFAULT CURRENT_DATE NOT NULL,
  due_date date,
  returned_at date,
  is_returned boolean DEFAULT false NOT NULL,
  notes text,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT book_loans_pkey PRIMARY KEY (id),
  CONSTRAINT book_loans_borrower_type_check CHECK ((borrower_type = ANY (ARRAY['profile'::text, 'org_member'::text])))
);

CREATE TABLE IF NOT EXISTS public.book_requests (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  book_id uuid NOT NULL,
  requester_id uuid NOT NULL,
  status text DEFAULT 'pending'::text NOT NULL,
  note text,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  decided_at timestamp with time zone,
  decided_by uuid,
  CONSTRAINT book_requests_pkey PRIMARY KEY (id),
  CONSTRAINT book_requests_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'issued'::text, 'declined'::text, 'withdrawn'::text])))
);

CREATE TABLE IF NOT EXISTS public.books (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  title text NOT NULL,
  author text,
  total_copies integer DEFAULT 1 NOT NULL,
  description text,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  cover_url text,
  format text DEFAULT 'physical'::text NOT NULL,
  pdf_url text,
  CONSTRAINT books_pkey PRIMARY KEY (id),
  CONSTRAINT books_format_check CHECK ((format = ANY (ARRAY['physical'::text, 'pdf'::text]))),
  CONSTRAINT books_total_copies_check CHECK ((total_copies >= 1))
);

CREATE TABLE IF NOT EXISTS public.budget_extension_requests (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  scope text NOT NULL,
  scope_id uuid,
  month integer NOT NULL,
  year integer NOT NULL,
  requested_by uuid NOT NULL,
  requested_amount numeric(10,2) NOT NULL,
  reason text NOT NULL,
  status text DEFAULT 'pending'::text NOT NULL,
  decided_by uuid,
  decided_at timestamp with time zone,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  current_amount numeric(10,2) DEFAULT 0 NOT NULL,
  decision_note text,
  CONSTRAINT budget_extension_requests_pkey PRIMARY KEY (id),
  CONSTRAINT ber_scope_id_shape CHECK ((scope_id IS NOT NULL)),
  CONSTRAINT budget_extension_requests_month_check CHECK (((month >= 1) AND (month <= 12))),
  CONSTRAINT budget_extension_requests_requested_amount_check CHECK ((requested_amount > (0)::numeric)),
  CONSTRAINT budget_extension_requests_scope_check CHECK ((scope = ANY (ARRAY['circle'::text, 'pocket'::text, 'bazm'::text]))),
  CONSTRAINT budget_extension_requests_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'approved'::text, 'rejected'::text]))),
  CONSTRAINT budget_extension_requests_year_check CHECK (((year >= 2000) AND (year <= 2200)))
);

CREATE TABLE IF NOT EXISTS public.budgets (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  scope_id uuid,
  month integer NOT NULL,
  year integer NOT NULL,
  amount numeric(10,2) NOT NULL,
  set_by uuid NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  scope text DEFAULT 'circle'::text NOT NULL,
  note text,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT budgets_pkey PRIMARY KEY (id),
  CONSTRAINT budgets_amount_check CHECK ((amount >= (0)::numeric)),
  CONSTRAINT budgets_month_check CHECK (((month >= 1) AND (month <= 12))),
  CONSTRAINT budgets_scope_check CHECK ((scope = ANY (ARRAY['circle'::text, 'pocket'::text, 'bazm'::text]))),
  CONSTRAINT budgets_scope_id_shape CHECK ((((scope = ANY (ARRAY['circle'::text, 'pocket'::text])) AND (scope_id IS NOT NULL)) OR ((scope = 'bazm'::text) AND (scope_id IS NULL)))),
  CONSTRAINT budgets_scope_needs_id CHECK ((scope_id IS NOT NULL)),
  CONSTRAINT budgets_year_check CHECK (((year >= 2000) AND (year <= 2200)))
);

CREATE TABLE IF NOT EXISTS public.ceremonial_titles (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  name text NOT NULL,
  description text,
  is_custom boolean DEFAULT false NOT NULL,
  created_by uuid,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT ceremonial_titles_name_key UNIQUE (name),
  CONSTRAINT ceremonial_titles_pkey PRIMARY KEY (id)
);

CREATE TABLE IF NOT EXISTS public.circle_join_requests (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  requester_id uuid NOT NULL,
  circle_id uuid NOT NULL,
  status text DEFAULT 'pending'::text NOT NULL,
  reviewed_by uuid,
  reviewed_at timestamp with time zone,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT circle_join_requests_requester_id_circle_id_key UNIQUE (requester_id, circle_id),
  CONSTRAINT circle_join_requests_pkey PRIMARY KEY (id),
  CONSTRAINT circle_join_requests_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'approved'::text, 'rejected'::text])))
);

CREATE TABLE IF NOT EXISTS public.circles (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  name text NOT NULL,
  description text,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  is_active boolean DEFAULT true NOT NULL,
  avatar_url text,
  CONSTRAINT circles_name_key UNIQUE (name),
  CONSTRAINT circles_pkey PRIMARY KEY (id)
);

CREATE TABLE IF NOT EXISTS public.donation_types (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  name text NOT NULL,
  description text,
  is_active boolean DEFAULT true NOT NULL,
  sort_order integer DEFAULT 0,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT donation_types_name_key UNIQUE (name),
  CONSTRAINT donation_types_pkey PRIMARY KEY (id)
);

CREATE TABLE IF NOT EXISTS public.donations (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  logged_by uuid NOT NULL,
  donation_type_id uuid NOT NULL,
  donor_name text NOT NULL,
  amount numeric(10,2) NOT NULL,
  notes text,
  donated_at date DEFAULT CURRENT_DATE NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT donations_pkey PRIMARY KEY (id),
  CONSTRAINT donations_amount_check CHECK ((amount > (0)::numeric))
);

CREATE TABLE IF NOT EXISTS public.expense_categories (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  name text NOT NULL,
  is_active boolean DEFAULT true NOT NULL,
  CONSTRAINT expense_categories_name_key UNIQUE (name),
  CONSTRAINT expense_categories_pkey PRIMARY KEY (id)
);

CREATE TABLE IF NOT EXISTS public.expense_splits (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  expense_id uuid NOT NULL,
  category text NOT NULL,
  amount numeric(10,2) NOT NULL,
  description text,
  CONSTRAINT expense_splits_pkey PRIMARY KEY (id),
  CONSTRAINT expense_splits_amount_check CHECK ((amount > (0)::numeric))
);

CREATE TABLE IF NOT EXISTS public.expenses (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  expense_source text NOT NULL,
  logged_by uuid NOT NULL,
  circle_id uuid,
  pocket_id uuid,
  amount numeric(10,2) NOT NULL,
  description text NOT NULL,
  category text,
  expense_date date DEFAULT CURRENT_DATE NOT NULL,
  submitted_to_finance boolean DEFAULT false NOT NULL,
  submitted_at timestamp with time zone,
  notes text,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  month integer NOT NULL,
  year integer NOT NULL,
  linked_program_id uuid,
  is_split boolean DEFAULT false NOT NULL,
  reviewed_by_bazm uuid,
  flagged_for_nazim boolean DEFAULT false NOT NULL,
  flagged_note text,
  bazm_id uuid,
  CONSTRAINT expenses_pkey PRIMARY KEY (id),
  CONSTRAINT expenses_amount_check CHECK ((amount > (0)::numeric)),
  CONSTRAINT expenses_bazm_needs_id CHECK (((expense_source <> 'bazm'::text) OR (bazm_id IS NOT NULL))),
  CONSTRAINT expenses_expense_source_check CHECK ((expense_source = ANY (ARRAY['circle'::text, 'pocket'::text, 'bazm'::text, 'nazim'::text, 'finance_direct'::text]))),
  CONSTRAINT expenses_month_range CHECK (((month >= 1) AND (month <= 12))) NOT VALID,
  CONSTRAINT finance_expense_is_submitted CHECK (((expense_source <> 'finance'::text) OR submitted_to_finance)) NOT VALID
);

CREATE TABLE IF NOT EXISTS public.finance_members (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  roofka_id uuid NOT NULL,
  name text NOT NULL,
  member_type text NOT NULL,
  is_active boolean DEFAULT true NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  circle_id uuid,
  profile_id uuid,
  CONSTRAINT finance_members_roofka_id_name_key UNIQUE (roofka_id, name),
  CONSTRAINT finance_members_pkey PRIMARY KEY (id),
  CONSTRAINT finance_members_member_type_check CHECK ((member_type = ANY (ARRAY['rufaqa'::text, 'karkunan'::text])))
);

CREATE TABLE IF NOT EXISTS public.finance_muawineen (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  roofka_id uuid NOT NULL,
  circle_id uuid NOT NULL,
  name text NOT NULL,
  type text NOT NULL,
  is_active boolean DEFAULT true NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT finance_muawineen_roofka_id_name_key UNIQUE (roofka_id, name),
  CONSTRAINT finance_muawineen_pkey PRIMARY KEY (id),
  CONSTRAINT finance_muawineen_type_check CHECK ((type = ANY (ARRAY['aanat'::text, 'fund'::text, 'both'::text])))
);

CREATE TABLE IF NOT EXISTS public.fund_collection (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  roofka_id uuid NOT NULL,
  donor_name text NOT NULL,
  month integer NOT NULL,
  year integer NOT NULL,
  amount numeric(10,2) NOT NULL,
  description text,
  collected_on date DEFAULT CURRENT_DATE NOT NULL,
  notes text,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  circle_id uuid,
  CONSTRAINT fund_collection_pkey PRIMARY KEY (id),
  CONSTRAINT fund_collection_amount_check CHECK ((amount > (0)::numeric)),
  CONSTRAINT fund_collection_month_check CHECK (((month >= 1) AND (month <= 12))),
  CONSTRAINT fund_collection_year_check CHECK (((year >= 2000) AND (year <= 2200)))
);

CREATE TABLE IF NOT EXISTS public.in_app_notifications (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  user_id uuid NOT NULL,
  title text NOT NULL,
  body text NOT NULL,
  type text NOT NULL,
  is_read boolean DEFAULT false NOT NULL,
  data jsonb,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT in_app_notifications_pkey PRIMARY KEY (id)
);

CREATE TABLE IF NOT EXISTS public.incharge_notes (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  author_id uuid NOT NULL,
  entity_type text NOT NULL,
  entity_id uuid NOT NULL,
  content text NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT incharge_notes_pkey PRIMARY KEY (id),
  CONSTRAINT incharge_notes_entity_type_check CHECK ((entity_type = ANY (ARRAY['profile'::text, 'org_member'::text, 'circle'::text, 'pocket'::text])))
);

CREATE TABLE IF NOT EXISTS public.leaderboard_seasons (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  year integer NOT NULL,
  period_index integer NOT NULL,
  opens_on date NOT NULL,
  closed_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT leaderboard_seasons_year_period_index_key UNIQUE (year, period_index),
  CONSTRAINT leaderboard_seasons_pkey PRIMARY KEY (id)
);

CREATE TABLE IF NOT EXISTS public.leaderboard_standings (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  season_id uuid NOT NULL,
  board text NOT NULL,
  scope_id uuid,
  entity_id uuid NOT NULL,
  rank_position integer NOT NULL,
  prev_rank_position integer,
  consistency numeric(5,4) DEFAULT 0 NOT NULL,
  is_ranked boolean DEFAULT true NOT NULL,
  programs_held integer DEFAULT 0 NOT NULL,
  attendances integer DEFAULT 0 NOT NULL,
  active_members integer DEFAULT 0 NOT NULL,
  CONSTRAINT leaderboard_standings_season_id_board_scope_id_entity_id_key UNIQUE NULLS NOT DISTINCT (season_id, board, scope_id, entity_id),
  CONSTRAINT leaderboard_standings_pkey PRIMARY KEY (id),
  CONSTRAINT leaderboard_standings_board_check CHECK ((board = ANY (ARRAY['member'::text, 'circle'::text, 'pocket'::text])))
);

CREATE TABLE IF NOT EXISTS public.markaz_submissions (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  roofka_id uuid NOT NULL,
  month integer NOT NULL,
  year integer NOT NULL,
  amount numeric(10,2) NOT NULL,
  submitted_on date DEFAULT CURRENT_DATE NOT NULL,
  description text,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  from_expense_id uuid,
  CONSTRAINT markaz_submissions_pkey PRIMARY KEY (id),
  CONSTRAINT markaz_submissions_amount_check CHECK ((amount > (0)::numeric)),
  CONSTRAINT markaz_submissions_month_check CHECK (((month >= 1) AND (month <= 12))),
  CONSTRAINT markaz_submissions_year_check CHECK (((year >= 2000) AND (year <= 2200)))
);

CREATE TABLE IF NOT EXISTS public.member_achievements (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  entity_type text NOT NULL,
  entity_id uuid NOT NULL,
  achievement_id uuid NOT NULL,
  earned_at timestamp with time zone DEFAULT now() NOT NULL,
  celebrated_at timestamp with time zone,
  CONSTRAINT member_achievements_entity_type_entity_id_achievement_id_key UNIQUE (entity_type, entity_id, achievement_id),
  CONSTRAINT member_achievements_pkey PRIMARY KEY (id),
  CONSTRAINT member_achievements_entity_type_check CHECK ((entity_type = ANY (ARRAY['profile'::text, 'org_member'::text])))
);

CREATE TABLE IF NOT EXISTS public.member_engagement (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  entity_type text NOT NULL,
  entity_id uuid NOT NULL,
  streak integer DEFAULT 0 NOT NULL,
  longest_streak integer DEFAULT 0 NOT NULL,
  last_attended date,
  necki_points integer DEFAULT 0 NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT member_engagement_entity_type_entity_id_key UNIQUE (entity_type, entity_id),
  CONSTRAINT member_engagement_pkey PRIMARY KEY (id),
  CONSTRAINT member_engagement_entity_type_check CHECK ((entity_type = ANY (ARRAY['profile'::text, 'org_member'::text])))
);

CREATE TABLE IF NOT EXISTS public.member_title_assignments (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  title_id uuid NOT NULL,
  entity_type text NOT NULL,
  entity_id uuid NOT NULL,
  assigned_by uuid NOT NULL,
  assigned_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT member_title_assignments_title_id_entity_type_entity_id_key UNIQUE (title_id, entity_type, entity_id),
  CONSTRAINT member_title_assignments_pkey PRIMARY KEY (id),
  CONSTRAINT member_title_assignments_entity_type_check CHECK ((entity_type = ANY (ARRAY['profile'::text, 'org_member'::text])))
);

CREATE TABLE IF NOT EXISTS public.month_closes (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  roofka_id uuid NOT NULL,
  month integer NOT NULL,
  year integer NOT NULL,
  closed_at timestamp with time zone DEFAULT now() NOT NULL,
  closing_balance numeric(10,2) NOT NULL,
  report_pdf_url text,
  report_csv_url text,
  seen_at timestamp with time zone,
  seen_by uuid,
  CONSTRAINT month_closes_month_year_key UNIQUE (month, year),
  CONSTRAINT month_closes_pkey PRIMARY KEY (id),
  CONSTRAINT month_closes_month_check CHECK (((month >= 1) AND (month <= 12))),
  CONSTRAINT month_closes_year_check CHECK (((year >= 2000) AND (year <= 2200)))
);

CREATE TABLE IF NOT EXISTS public.nazim_nudges (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  sender_id uuid,
  target_scope text NOT NULL,
  target_id uuid,
  message text NOT NULL,
  created_at timestamp with time zone DEFAULT now(),
  read_by uuid[] DEFAULT '{}'::uuid[],
  CONSTRAINT nazim_nudges_pkey PRIMARY KEY (id),
  CONSTRAINT nazim_nudges_target_scope_check CHECK ((target_scope = ANY (ARRAY['all'::text, 'circle_incharges'::text, 'bazm_incharge'::text, 'specific'::text])))
);

CREATE TABLE IF NOT EXISTS public.opening_balances (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  roofka_id uuid NOT NULL,
  year integer NOT NULL,
  amount numeric(10,2) NOT NULL,
  description text,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT opening_balances_year_key UNIQUE (year),
  CONSTRAINT opening_balances_pkey PRIMARY KEY (id),
  CONSTRAINT opening_balances_year_check CHECK (((year >= 2000) AND (year <= 2200)))
);

CREATE TABLE IF NOT EXISTS public.org_members (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  profile_id uuid,
  member_type text NOT NULL,
  circle_id uuid,
  pocket_id uuid,
  full_name text NOT NULL,
  phone text,
  address text,
  dormant_email text,
  dormant_password text,
  joined_date date DEFAULT CURRENT_DATE,
  is_active boolean DEFAULT true NOT NULL,
  notes text,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  rank text DEFAULT 'member'::text NOT NULL,
  avatar_url text,
  deactivated_at timestamp with time zone,
  CONSTRAINT org_members_pkey PRIMARY KEY (id),
  CONSTRAINT one_assignment CHECK ((((member_type = 'circle'::text) AND (circle_id IS NOT NULL) AND (pocket_id IS NULL)) OR ((member_type = 'pocket'::text) AND (pocket_id IS NOT NULL) AND (circle_id IS NULL)))),
  CONSTRAINT org_members_member_type_check CHECK ((member_type = ANY (ARRAY['circle'::text, 'pocket'::text]))),
  CONSTRAINT org_members_rank_check CHECK ((rank = ANY (ARRAY['rufaqa'::text, 'karkunan'::text, 'shaheen'::text, 'member'::text])))
);

CREATE TABLE IF NOT EXISTS public.org_settings (
  key text NOT NULL,
  value text,
  updated_at timestamp with time zone DEFAULT now(),
  updated_by uuid,
  CONSTRAINT org_settings_pkey PRIMARY KEY (key)
);

CREATE TABLE IF NOT EXISTS public.pocket_to_circle_requests (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  org_member_id uuid NOT NULL,
  from_pocket_id uuid NOT NULL,
  to_circle_id uuid NOT NULL,
  initiated_by uuid NOT NULL,
  status text DEFAULT 'pending'::text NOT NULL,
  reviewed_by uuid,
  reviewed_at timestamp with time zone,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT pocket_to_circle_requests_pkey PRIMARY KEY (id),
  CONSTRAINT pocket_to_circle_requests_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'accepted'::text, 'rejected'::text])))
);

CREATE TABLE IF NOT EXISTS public.pockets (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  circle_id uuid NOT NULL,
  name text NOT NULL,
  description text,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  is_active boolean DEFAULT true NOT NULL,
  avatar_url text,
  bazm_id uuid,
  CONSTRAINT pockets_circle_id_name_key UNIQUE (circle_id, name),
  CONSTRAINT pockets_pkey PRIMARY KEY (id)
);

CREATE TABLE IF NOT EXISTS public.prayer_log (
  user_id uuid NOT NULL,
  prayed_on date NOT NULL,
  prayer text NOT NULL,
  logged_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT prayer_log_pkey PRIMARY KEY (user_id, prayed_on, prayer),
  CONSTRAINT prayer_log_prayer_check CHECK ((prayer = ANY (ARRAY['fajr'::text, 'dhuhr'::text, 'asr'::text, 'maghrib'::text, 'isha'::text])))
);

CREATE TABLE IF NOT EXISTS public.profiles (
  id uuid NOT NULL,
  full_name text NOT NULL,
  phone text,
  role text DEFAULT 'roofka'::text NOT NULL,
  is_circle_incharge boolean DEFAULT false NOT NULL,
  is_bazm_incharge boolean DEFAULT false NOT NULL,
  is_pocket_incharge boolean DEFAULT false NOT NULL,
  department text DEFAULT 'general'::text,
  circle_id uuid,
  pocket_id uuid,
  handover_until timestamp with time zone,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  is_active boolean DEFAULT true NOT NULL,
  rudad_streak integer DEFAULT 0 NOT NULL,
  avatar_url text,
  deactivated_at timestamp with time zone,
  circle_joined_at timestamp with time zone,
  bazm_id uuid,
  CONSTRAINT profiles_pkey PRIMARY KEY (id),
  CONSTRAINT incharge_needs_scope CHECK ((((NOT is_circle_incharge) OR (circle_id IS NOT NULL)) AND ((NOT is_pocket_incharge) OR (pocket_id IS NOT NULL)))) NOT VALID,
  CONSTRAINT one_incharge_role CHECK (((((is_circle_incharge)::integer + (is_bazm_incharge)::integer) + (is_pocket_incharge)::integer) <= 1)) NOT VALID,
  CONSTRAINT profiles_department_check CHECK ((department = ANY (ARRAY['general'::text, 'finance'::text, 'library'::text]))),
  CONSTRAINT profiles_role_check CHECK ((role = ANY (ARRAY['nazim'::text, 'roofka'::text, 'member'::text, 'guest'::text])))
);

CREATE TABLE IF NOT EXISTS public.programs (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  circle_id uuid,
  pocket_id uuid,
  logged_by uuid NOT NULL,
  rudad_id uuid,
  name text NOT NULL,
  held_on date DEFAULT CURRENT_DATE NOT NULL,
  attendance integer DEFAULT 0 NOT NULL,
  notes text,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  guest_count integer DEFAULT 0 NOT NULL,
  scope text DEFAULT 'org'::text NOT NULL,
  bazm_id uuid,
  CONSTRAINT programs_pkey PRIMARY KEY (id),
  CONSTRAINT programs_attendance_check CHECK ((attendance >= 0)),
  CONSTRAINT programs_bazm_needs_id CHECK (((scope <> 'bazm'::text) OR (bazm_id IS NOT NULL))),
  CONSTRAINT programs_guest_count_check CHECK ((guest_count >= 0)),
  CONSTRAINT programs_one_source CHECK ((((circle_id IS NOT NULL) AND (pocket_id IS NULL)) OR ((pocket_id IS NOT NULL) AND (circle_id IS NULL)) OR ((circle_id IS NULL) AND (pocket_id IS NULL)))),
  CONSTRAINT programs_scope_matches_ids CHECK ((((scope = 'circle'::text) AND (circle_id IS NOT NULL) AND (pocket_id IS NULL)) OR ((scope = 'pocket'::text) AND (pocket_id IS NOT NULL) AND (circle_id IS NULL)) OR ((scope = ANY (ARRAY['bazm'::text, 'org'::text])) AND (circle_id IS NULL) AND (pocket_id IS NULL))))
);

CREATE TABLE IF NOT EXISTS public.rudad_reports (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  report_type text NOT NULL,
  submitted_by uuid NOT NULL,
  circle_id uuid,
  pocket_id uuid,
  month integer NOT NULL,
  year integer NOT NULL,
  canvas_data jsonb,
  status text DEFAULT 'draft'::text NOT NULL,
  is_auto_aggregated boolean DEFAULT false NOT NULL,
  submitted_at timestamp with time zone,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  completeness_pct integer DEFAULT 0 NOT NULL,
  nazim_annotation text,
  is_yearly boolean DEFAULT false NOT NULL,
  nazim_acknowledged boolean DEFAULT false NOT NULL,
  deletion_scheduled_at timestamp with time zone,
  report_pdf_url text,
  bazm_id uuid,
  CONSTRAINT rudad_reports_scope_month_year_key UNIQUE NULLS NOT DISTINCT (report_type, circle_id, pocket_id, bazm_id, month, year),
  CONSTRAINT rudad_reports_pkey PRIMARY KEY (id),
  CONSTRAINT rudad_bazm_needs_id CHECK (((report_type <> 'bazm_summary'::text) OR (bazm_id IS NOT NULL))),
  CONSTRAINT rudad_reports_month_check CHECK (((is_yearly AND (month = 0)) OR ((NOT is_yearly) AND ((month >= 1) AND (month <= 12))))),
  CONSTRAINT rudad_reports_report_type_check CHECK ((report_type = ANY (ARRAY['circle'::text, 'pocket'::text, 'bazm_summary'::text]))),
  CONSTRAINT rudad_reports_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'submitted'::text, 'seen'::text])))
);

CREATE TABLE IF NOT EXISTS public.special_cause_collections (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  roofka_id uuid NOT NULL,
  cause_id uuid NOT NULL,
  donor_name text NOT NULL,
  amount numeric(10,2) NOT NULL,
  collected_on date DEFAULT CURRENT_DATE NOT NULL,
  notes text,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT special_cause_collections_pkey PRIMARY KEY (id),
  CONSTRAINT special_cause_collections_amount_check CHECK ((amount > (0)::numeric))
);

CREATE TABLE IF NOT EXISTS public.special_causes (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  name text NOT NULL,
  description text,
  is_active boolean DEFAULT true NOT NULL,
  created_by uuid NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT special_causes_name_key UNIQUE (name),
  CONSTRAINT special_causes_pkey PRIMARY KEY (id)
);

CREATE TABLE IF NOT EXISTS public.tasks (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  created_by uuid NOT NULL,
  assigned_to uuid,
  title text NOT NULL,
  description text,
  due_date date,
  is_completed boolean DEFAULT false NOT NULL,
  completed_at timestamp with time zone,
  scope text DEFAULT 'personal'::text NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT tasks_pkey PRIMARY KEY (id),
  CONSTRAINT tasks_scope_check CHECK ((scope = ANY (ARRAY['personal'::text, 'circle'::text, 'pocket'::text, 'org'::text])))
);

CREATE TABLE IF NOT EXISTS public.user_devices (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  user_id uuid NOT NULL,
  fcm_token text NOT NULL,
  platform text NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  last_seen_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT user_devices_fcm_token_key UNIQUE (fcm_token),
  CONSTRAINT user_devices_pkey PRIMARY KEY (id),
  CONSTRAINT user_devices_platform_check CHECK ((platform = ANY (ARRAY['android'::text, 'ios'::text, 'web'::text])))
);

CREATE TABLE IF NOT EXISTS public.wall_post_responses (
  post_id uuid NOT NULL,
  user_id uuid NOT NULL,
  response text NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone,
  CONSTRAINT wall_post_responses_pkey PRIMARY KEY (post_id, user_id),
  CONSTRAINT wall_post_responses_response_check CHECK ((response = ANY (ARRAY['yes'::text, 'late'::text, 'maybe'::text, 'no'::text, 'call_me'::text])))
);

CREATE TABLE IF NOT EXISTS public.wall_posts (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  posted_by uuid NOT NULL,
  wall_type text NOT NULL,
  circle_id uuid,
  pocket_id uuid,
  content text NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  image_url text,
  updated_at timestamp with time zone,
  asks_rsvp boolean DEFAULT false NOT NULL,
  program_id uuid,
  bazm_id uuid,
  CONSTRAINT wall_posts_pkey PRIMARY KEY (id),
  CONSTRAINT wall_posts_bazm_needs_id CHECK (((wall_type <> 'bazm'::text) OR (bazm_id IS NOT NULL))),
  CONSTRAINT wall_posts_one_scope CHECK ((((wall_type = 'circle'::text) AND (circle_id IS NOT NULL) AND (pocket_id IS NULL) AND (bazm_id IS NULL)) OR ((wall_type = 'pocket'::text) AND (pocket_id IS NOT NULL) AND (circle_id IS NULL) AND (bazm_id IS NULL)) OR ((wall_type = 'bazm'::text) AND (bazm_id IS NOT NULL) AND (circle_id IS NULL) AND (pocket_id IS NULL)) OR ((wall_type = 'org'::text) AND (circle_id IS NULL) AND (pocket_id IS NULL) AND (bazm_id IS NULL)))),
  CONSTRAINT wall_posts_wall_type_check CHECK ((wall_type = ANY (ARRAY['circle'::text, 'pocket'::text, 'org'::text, 'bazm'::text])))
);

CREATE TABLE IF NOT EXISTS public.weekly_challenges (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  title text NOT NULL,
  description text,
  target integer NOT NULL,
  reward_points integer DEFAULT 0 NOT NULL,
  week_start date NOT NULL,
  week_end date NOT NULL,
  CONSTRAINT weekly_challenges_pkey PRIMARY KEY (id)
);

CREATE TABLE IF NOT EXISTS public.zaati_aanat_collection (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  roofka_id uuid NOT NULL,
  member_id uuid NOT NULL,
  month integer NOT NULL,
  year integer NOT NULL,
  amount numeric(10,2) DEFAULT 0 NOT NULL,
  collected_on date DEFAULT CURRENT_DATE NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT zaati_aanat_collection_member_id_month_year_key UNIQUE (member_id, month, year),
  CONSTRAINT zaati_aanat_collection_pkey PRIMARY KEY (id),
  CONSTRAINT zaati_aanat_collection_amount_check CHECK ((amount >= (0)::numeric)),
  CONSTRAINT zaati_aanat_collection_month_check CHECK (((month >= 1) AND (month <= 12))),
  CONSTRAINT zaati_aanat_collection_year_check CHECK (((year >= 2000) AND (year <= 2200)))
);

CREATE TABLE IF NOT EXISTS public.zakat_transactions (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  roofka_id uuid NOT NULL,
  transaction_type text NOT NULL,
  donor_or_payee text NOT NULL,
  amount numeric(10,2) NOT NULL,
  transaction_date date DEFAULT CURRENT_DATE NOT NULL,
  notes text,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT zakat_transactions_pkey PRIMARY KEY (id),
  CONSTRAINT zakat_transactions_amount_check CHECK ((amount > (0)::numeric)),
  CONSTRAINT zakat_transactions_transaction_type_check CHECK ((transaction_type = ANY (ARRAY['received'::text, 'submitted'::text])))
);


-- =========================================================================
-- §3 FOREIGN KEYS
-- After every table exists, so the order tables were emitted in cannot break
-- the run.
-- 
-- ⚠️ DROPPED FIRST BECAUSE `ADD CONSTRAINT` HAS NO `IF NOT EXISTS`. Every other
-- section of this file is re-runnable — CREATE OR REPLACE, IF NOT EXISTS, or a
-- DROP before the CREATE. Without the drop below, this section is the one place
-- a second run dies (42710), which would make the whole file single-use.
-- =========================================================================

ALTER TABLE public.aanat_collection DROP CONSTRAINT IF EXISTS aanat_collection_muawein_id_fkey;
ALTER TABLE public.aanat_collection ADD CONSTRAINT aanat_collection_muawein_id_fkey FOREIGN KEY (muawein_id) REFERENCES finance_muawineen(id) ON DELETE CASCADE;
ALTER TABLE public.aanat_collection DROP CONSTRAINT IF EXISTS aanat_collection_roofka_id_fkey;
ALTER TABLE public.aanat_collection ADD CONSTRAINT aanat_collection_roofka_id_fkey FOREIGN KEY (roofka_id) REFERENCES profiles(id);
ALTER TABLE public.announcements DROP CONSTRAINT IF EXISTS announcements_posted_by_fkey;
ALTER TABLE public.announcements ADD CONSTRAINT announcements_posted_by_fkey FOREIGN KEY (posted_by) REFERENCES profiles(id);
ALTER TABLE public.attendance_records DROP CONSTRAINT IF EXISTS attendance_records_marked_by_fkey;
ALTER TABLE public.attendance_records ADD CONSTRAINT attendance_records_marked_by_fkey FOREIGN KEY (marked_by) REFERENCES profiles(id);
ALTER TABLE public.attendance_records DROP CONSTRAINT IF EXISTS attendance_records_program_id_fkey;
ALTER TABLE public.attendance_records ADD CONSTRAINT attendance_records_program_id_fkey FOREIGN KEY (program_id) REFERENCES programs(id) ON DELETE CASCADE;
ALTER TABLE public.audit_log DROP CONSTRAINT IF EXISTS audit_log_actor_id_fkey;
ALTER TABLE public.audit_log ADD CONSTRAINT audit_log_actor_id_fkey FOREIGN KEY (actor_id) REFERENCES profiles(id);
ALTER TABLE public.book_loans DROP CONSTRAINT IF EXISTS book_loans_book_id_fkey;
ALTER TABLE public.book_loans ADD CONSTRAINT book_loans_book_id_fkey FOREIGN KEY (book_id) REFERENCES books(id) ON DELETE CASCADE;
ALTER TABLE public.book_loans DROP CONSTRAINT IF EXISTS book_loans_issued_by_fkey;
ALTER TABLE public.book_loans ADD CONSTRAINT book_loans_issued_by_fkey FOREIGN KEY (issued_by) REFERENCES profiles(id);
ALTER TABLE public.book_requests DROP CONSTRAINT IF EXISTS book_requests_book_id_fkey;
ALTER TABLE public.book_requests ADD CONSTRAINT book_requests_book_id_fkey FOREIGN KEY (book_id) REFERENCES books(id) ON DELETE CASCADE;
ALTER TABLE public.book_requests DROP CONSTRAINT IF EXISTS book_requests_decided_by_fkey;
ALTER TABLE public.book_requests ADD CONSTRAINT book_requests_decided_by_fkey FOREIGN KEY (decided_by) REFERENCES profiles(id) ON DELETE SET NULL;
ALTER TABLE public.book_requests DROP CONSTRAINT IF EXISTS book_requests_requester_id_fkey;
ALTER TABLE public.book_requests ADD CONSTRAINT book_requests_requester_id_fkey FOREIGN KEY (requester_id) REFERENCES profiles(id) ON DELETE CASCADE;
ALTER TABLE public.budget_extension_requests DROP CONSTRAINT IF EXISTS budget_extension_requests_requested_by_fkey;
ALTER TABLE public.budget_extension_requests ADD CONSTRAINT budget_extension_requests_requested_by_fkey FOREIGN KEY (requested_by) REFERENCES profiles(id);
ALTER TABLE public.budget_extension_requests DROP CONSTRAINT IF EXISTS budget_extension_requests_reviewed_by_fkey;
ALTER TABLE public.budget_extension_requests ADD CONSTRAINT budget_extension_requests_reviewed_by_fkey FOREIGN KEY (decided_by) REFERENCES profiles(id);
ALTER TABLE public.budgets DROP CONSTRAINT IF EXISTS budgets_set_by_fkey;
ALTER TABLE public.budgets ADD CONSTRAINT budgets_set_by_fkey FOREIGN KEY (set_by) REFERENCES profiles(id);
ALTER TABLE public.ceremonial_titles DROP CONSTRAINT IF EXISTS ceremonial_titles_created_by_fkey;
ALTER TABLE public.ceremonial_titles ADD CONSTRAINT ceremonial_titles_created_by_fkey FOREIGN KEY (created_by) REFERENCES profiles(id);
ALTER TABLE public.circle_join_requests DROP CONSTRAINT IF EXISTS circle_join_requests_circle_id_fkey;
ALTER TABLE public.circle_join_requests ADD CONSTRAINT circle_join_requests_circle_id_fkey FOREIGN KEY (circle_id) REFERENCES circles(id) ON DELETE CASCADE;
ALTER TABLE public.circle_join_requests DROP CONSTRAINT IF EXISTS circle_join_requests_requester_id_fkey;
ALTER TABLE public.circle_join_requests ADD CONSTRAINT circle_join_requests_requester_id_fkey FOREIGN KEY (requester_id) REFERENCES profiles(id) ON DELETE CASCADE;
ALTER TABLE public.circle_join_requests DROP CONSTRAINT IF EXISTS circle_join_requests_reviewed_by_fkey;
ALTER TABLE public.circle_join_requests ADD CONSTRAINT circle_join_requests_reviewed_by_fkey FOREIGN KEY (reviewed_by) REFERENCES profiles(id);
ALTER TABLE public.donations DROP CONSTRAINT IF EXISTS donations_donation_type_id_fkey;
ALTER TABLE public.donations ADD CONSTRAINT donations_donation_type_id_fkey FOREIGN KEY (donation_type_id) REFERENCES donation_types(id);
ALTER TABLE public.donations DROP CONSTRAINT IF EXISTS donations_logged_by_fkey;
ALTER TABLE public.donations ADD CONSTRAINT donations_logged_by_fkey FOREIGN KEY (logged_by) REFERENCES profiles(id) ON DELETE CASCADE;
ALTER TABLE public.expense_splits DROP CONSTRAINT IF EXISTS expense_splits_expense_id_fkey;
ALTER TABLE public.expense_splits ADD CONSTRAINT expense_splits_expense_id_fkey FOREIGN KEY (expense_id) REFERENCES expenses(id) ON DELETE CASCADE;
ALTER TABLE public.expenses DROP CONSTRAINT IF EXISTS expenses_bazm_id_fkey;
ALTER TABLE public.expenses ADD CONSTRAINT expenses_bazm_id_fkey FOREIGN KEY (bazm_id) REFERENCES bazms(id);
ALTER TABLE public.expenses DROP CONSTRAINT IF EXISTS expenses_circle_id_fkey;
ALTER TABLE public.expenses ADD CONSTRAINT expenses_circle_id_fkey FOREIGN KEY (circle_id) REFERENCES circles(id) ON DELETE CASCADE;
ALTER TABLE public.expenses DROP CONSTRAINT IF EXISTS expenses_linked_program_id_fkey;
ALTER TABLE public.expenses ADD CONSTRAINT expenses_linked_program_id_fkey FOREIGN KEY (linked_program_id) REFERENCES programs(id) ON DELETE SET NULL;
ALTER TABLE public.expenses DROP CONSTRAINT IF EXISTS expenses_logged_by_fkey;
ALTER TABLE public.expenses ADD CONSTRAINT expenses_logged_by_fkey FOREIGN KEY (logged_by) REFERENCES profiles(id);
ALTER TABLE public.expenses DROP CONSTRAINT IF EXISTS expenses_pocket_id_fkey;
ALTER TABLE public.expenses ADD CONSTRAINT expenses_pocket_id_fkey FOREIGN KEY (pocket_id) REFERENCES pockets(id) ON DELETE CASCADE;
ALTER TABLE public.expenses DROP CONSTRAINT IF EXISTS expenses_reviewed_by_bazm_fkey;
ALTER TABLE public.expenses ADD CONSTRAINT expenses_reviewed_by_bazm_fkey FOREIGN KEY (reviewed_by_bazm) REFERENCES profiles(id);
ALTER TABLE public.finance_members DROP CONSTRAINT IF EXISTS finance_members_circle_id_fkey;
ALTER TABLE public.finance_members ADD CONSTRAINT finance_members_circle_id_fkey FOREIGN KEY (circle_id) REFERENCES circles(id) ON DELETE SET NULL;
ALTER TABLE public.finance_members DROP CONSTRAINT IF EXISTS finance_members_profile_id_fkey;
ALTER TABLE public.finance_members ADD CONSTRAINT finance_members_profile_id_fkey FOREIGN KEY (profile_id) REFERENCES profiles(id) ON DELETE SET NULL;
ALTER TABLE public.finance_members DROP CONSTRAINT IF EXISTS finance_members_roofka_id_fkey;
ALTER TABLE public.finance_members ADD CONSTRAINT finance_members_roofka_id_fkey FOREIGN KEY (roofka_id) REFERENCES profiles(id);
ALTER TABLE public.finance_muawineen DROP CONSTRAINT IF EXISTS finance_muawineen_circle_id_fkey;
ALTER TABLE public.finance_muawineen ADD CONSTRAINT finance_muawineen_circle_id_fkey FOREIGN KEY (circle_id) REFERENCES circles(id) ON DELETE CASCADE;
ALTER TABLE public.finance_muawineen DROP CONSTRAINT IF EXISTS finance_muawineen_roofka_id_fkey;
ALTER TABLE public.finance_muawineen ADD CONSTRAINT finance_muawineen_roofka_id_fkey FOREIGN KEY (roofka_id) REFERENCES profiles(id);
ALTER TABLE public.fund_collection DROP CONSTRAINT IF EXISTS fund_collection_circle_id_fkey;
ALTER TABLE public.fund_collection ADD CONSTRAINT fund_collection_circle_id_fkey FOREIGN KEY (circle_id) REFERENCES circles(id) ON DELETE SET NULL;
ALTER TABLE public.fund_collection DROP CONSTRAINT IF EXISTS fund_collection_roofka_id_fkey;
ALTER TABLE public.fund_collection ADD CONSTRAINT fund_collection_roofka_id_fkey FOREIGN KEY (roofka_id) REFERENCES profiles(id);
ALTER TABLE public.in_app_notifications DROP CONSTRAINT IF EXISTS in_app_notifications_user_id_fkey;
ALTER TABLE public.in_app_notifications ADD CONSTRAINT in_app_notifications_user_id_fkey FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE;
ALTER TABLE public.incharge_notes DROP CONSTRAINT IF EXISTS incharge_notes_author_id_fkey;
ALTER TABLE public.incharge_notes ADD CONSTRAINT incharge_notes_author_id_fkey FOREIGN KEY (author_id) REFERENCES profiles(id) ON DELETE CASCADE;
ALTER TABLE public.leaderboard_standings DROP CONSTRAINT IF EXISTS leaderboard_standings_season_id_fkey;
ALTER TABLE public.leaderboard_standings ADD CONSTRAINT leaderboard_standings_season_id_fkey FOREIGN KEY (season_id) REFERENCES leaderboard_seasons(id) ON DELETE CASCADE;
ALTER TABLE public.markaz_submissions DROP CONSTRAINT IF EXISTS markaz_submissions_roofka_id_fkey;
ALTER TABLE public.markaz_submissions ADD CONSTRAINT markaz_submissions_roofka_id_fkey FOREIGN KEY (roofka_id) REFERENCES profiles(id);
ALTER TABLE public.member_achievements DROP CONSTRAINT IF EXISTS member_achievements_achievement_id_fkey;
ALTER TABLE public.member_achievements ADD CONSTRAINT member_achievements_achievement_id_fkey FOREIGN KEY (achievement_id) REFERENCES achievements(id);
ALTER TABLE public.member_title_assignments DROP CONSTRAINT IF EXISTS member_title_assignments_assigned_by_fkey;
ALTER TABLE public.member_title_assignments ADD CONSTRAINT member_title_assignments_assigned_by_fkey FOREIGN KEY (assigned_by) REFERENCES profiles(id);
ALTER TABLE public.member_title_assignments DROP CONSTRAINT IF EXISTS member_title_assignments_title_id_fkey;
ALTER TABLE public.member_title_assignments ADD CONSTRAINT member_title_assignments_title_id_fkey FOREIGN KEY (title_id) REFERENCES ceremonial_titles(id) ON DELETE CASCADE;
ALTER TABLE public.month_closes DROP CONSTRAINT IF EXISTS month_closes_roofka_id_fkey;
ALTER TABLE public.month_closes ADD CONSTRAINT month_closes_roofka_id_fkey FOREIGN KEY (roofka_id) REFERENCES profiles(id);
ALTER TABLE public.month_closes DROP CONSTRAINT IF EXISTS month_closes_seen_by_fkey;
ALTER TABLE public.month_closes ADD CONSTRAINT month_closes_seen_by_fkey FOREIGN KEY (seen_by) REFERENCES profiles(id);
ALTER TABLE public.nazim_nudges DROP CONSTRAINT IF EXISTS nazim_nudges_sender_id_fkey;
ALTER TABLE public.nazim_nudges ADD CONSTRAINT nazim_nudges_sender_id_fkey FOREIGN KEY (sender_id) REFERENCES auth.users(id);
ALTER TABLE public.opening_balances DROP CONSTRAINT IF EXISTS opening_balances_roofka_id_fkey;
ALTER TABLE public.opening_balances ADD CONSTRAINT opening_balances_roofka_id_fkey FOREIGN KEY (roofka_id) REFERENCES profiles(id);
ALTER TABLE public.org_members DROP CONSTRAINT IF EXISTS org_members_circle_id_fkey;
ALTER TABLE public.org_members ADD CONSTRAINT org_members_circle_id_fkey FOREIGN KEY (circle_id) REFERENCES circles(id) ON DELETE CASCADE;
ALTER TABLE public.org_members DROP CONSTRAINT IF EXISTS org_members_pocket_id_fkey;
ALTER TABLE public.org_members ADD CONSTRAINT org_members_pocket_id_fkey FOREIGN KEY (pocket_id) REFERENCES pockets(id) ON DELETE CASCADE;
ALTER TABLE public.org_members DROP CONSTRAINT IF EXISTS org_members_profile_id_fkey;
ALTER TABLE public.org_members ADD CONSTRAINT org_members_profile_id_fkey FOREIGN KEY (profile_id) REFERENCES profiles(id) ON DELETE SET NULL;
ALTER TABLE public.org_settings DROP CONSTRAINT IF EXISTS org_settings_updated_by_fkey;
ALTER TABLE public.org_settings ADD CONSTRAINT org_settings_updated_by_fkey FOREIGN KEY (updated_by) REFERENCES auth.users(id);
ALTER TABLE public.pocket_to_circle_requests DROP CONSTRAINT IF EXISTS pocket_to_circle_requests_from_pocket_id_fkey;
ALTER TABLE public.pocket_to_circle_requests ADD CONSTRAINT pocket_to_circle_requests_from_pocket_id_fkey FOREIGN KEY (from_pocket_id) REFERENCES pockets(id) ON DELETE CASCADE;
ALTER TABLE public.pocket_to_circle_requests DROP CONSTRAINT IF EXISTS pocket_to_circle_requests_initiated_by_fkey;
ALTER TABLE public.pocket_to_circle_requests ADD CONSTRAINT pocket_to_circle_requests_initiated_by_fkey FOREIGN KEY (initiated_by) REFERENCES profiles(id);
ALTER TABLE public.pocket_to_circle_requests DROP CONSTRAINT IF EXISTS pocket_to_circle_requests_org_member_id_fkey;
ALTER TABLE public.pocket_to_circle_requests ADD CONSTRAINT pocket_to_circle_requests_org_member_id_fkey FOREIGN KEY (org_member_id) REFERENCES org_members(id) ON DELETE CASCADE;
ALTER TABLE public.pocket_to_circle_requests DROP CONSTRAINT IF EXISTS pocket_to_circle_requests_reviewed_by_fkey;
ALTER TABLE public.pocket_to_circle_requests ADD CONSTRAINT pocket_to_circle_requests_reviewed_by_fkey FOREIGN KEY (reviewed_by) REFERENCES profiles(id);
ALTER TABLE public.pocket_to_circle_requests DROP CONSTRAINT IF EXISTS pocket_to_circle_requests_to_circle_id_fkey;
ALTER TABLE public.pocket_to_circle_requests ADD CONSTRAINT pocket_to_circle_requests_to_circle_id_fkey FOREIGN KEY (to_circle_id) REFERENCES circles(id) ON DELETE CASCADE;
ALTER TABLE public.pockets DROP CONSTRAINT IF EXISTS pockets_bazm_id_fkey;
ALTER TABLE public.pockets ADD CONSTRAINT pockets_bazm_id_fkey FOREIGN KEY (bazm_id) REFERENCES bazms(id);
ALTER TABLE public.pockets DROP CONSTRAINT IF EXISTS pockets_circle_id_fkey;
ALTER TABLE public.pockets ADD CONSTRAINT pockets_circle_id_fkey FOREIGN KEY (circle_id) REFERENCES circles(id) ON DELETE CASCADE;
ALTER TABLE public.prayer_log DROP CONSTRAINT IF EXISTS prayer_log_user_id_fkey;
ALTER TABLE public.prayer_log ADD CONSTRAINT prayer_log_user_id_fkey FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE;
ALTER TABLE public.profiles DROP CONSTRAINT IF EXISTS fk_profiles_circle;
ALTER TABLE public.profiles ADD CONSTRAINT fk_profiles_circle FOREIGN KEY (circle_id) REFERENCES circles(id) ON DELETE SET NULL;
ALTER TABLE public.profiles DROP CONSTRAINT IF EXISTS fk_profiles_pocket;
ALTER TABLE public.profiles ADD CONSTRAINT fk_profiles_pocket FOREIGN KEY (pocket_id) REFERENCES pockets(id) ON DELETE SET NULL;
ALTER TABLE public.profiles DROP CONSTRAINT IF EXISTS profiles_bazm_id_fkey;
ALTER TABLE public.profiles ADD CONSTRAINT profiles_bazm_id_fkey FOREIGN KEY (bazm_id) REFERENCES bazms(id);
ALTER TABLE public.profiles DROP CONSTRAINT IF EXISTS profiles_id_fkey;
ALTER TABLE public.profiles ADD CONSTRAINT profiles_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE;
ALTER TABLE public.programs DROP CONSTRAINT IF EXISTS fk_programs_rudad;
ALTER TABLE public.programs ADD CONSTRAINT fk_programs_rudad FOREIGN KEY (rudad_id) REFERENCES rudad_reports(id) ON DELETE SET NULL;
ALTER TABLE public.programs DROP CONSTRAINT IF EXISTS programs_bazm_id_fkey;
ALTER TABLE public.programs ADD CONSTRAINT programs_bazm_id_fkey FOREIGN KEY (bazm_id) REFERENCES bazms(id);
ALTER TABLE public.programs DROP CONSTRAINT IF EXISTS programs_circle_id_fkey;
ALTER TABLE public.programs ADD CONSTRAINT programs_circle_id_fkey FOREIGN KEY (circle_id) REFERENCES circles(id) ON DELETE CASCADE;
ALTER TABLE public.programs DROP CONSTRAINT IF EXISTS programs_logged_by_fkey;
ALTER TABLE public.programs ADD CONSTRAINT programs_logged_by_fkey FOREIGN KEY (logged_by) REFERENCES profiles(id);
ALTER TABLE public.programs DROP CONSTRAINT IF EXISTS programs_pocket_id_fkey;
ALTER TABLE public.programs ADD CONSTRAINT programs_pocket_id_fkey FOREIGN KEY (pocket_id) REFERENCES pockets(id) ON DELETE CASCADE;
ALTER TABLE public.rudad_reports DROP CONSTRAINT IF EXISTS rudad_reports_bazm_id_fkey;
ALTER TABLE public.rudad_reports ADD CONSTRAINT rudad_reports_bazm_id_fkey FOREIGN KEY (bazm_id) REFERENCES bazms(id);
ALTER TABLE public.rudad_reports DROP CONSTRAINT IF EXISTS rudad_reports_circle_id_fkey;
ALTER TABLE public.rudad_reports ADD CONSTRAINT rudad_reports_circle_id_fkey FOREIGN KEY (circle_id) REFERENCES circles(id) ON DELETE CASCADE;
ALTER TABLE public.rudad_reports DROP CONSTRAINT IF EXISTS rudad_reports_pocket_id_fkey;
ALTER TABLE public.rudad_reports ADD CONSTRAINT rudad_reports_pocket_id_fkey FOREIGN KEY (pocket_id) REFERENCES pockets(id) ON DELETE CASCADE;
ALTER TABLE public.rudad_reports DROP CONSTRAINT IF EXISTS rudad_reports_submitted_by_fkey;
ALTER TABLE public.rudad_reports ADD CONSTRAINT rudad_reports_submitted_by_fkey FOREIGN KEY (submitted_by) REFERENCES profiles(id);
ALTER TABLE public.special_cause_collections DROP CONSTRAINT IF EXISTS special_cause_collections_cause_id_fkey;
ALTER TABLE public.special_cause_collections ADD CONSTRAINT special_cause_collections_cause_id_fkey FOREIGN KEY (cause_id) REFERENCES special_causes(id) ON DELETE CASCADE;
ALTER TABLE public.special_cause_collections DROP CONSTRAINT IF EXISTS special_cause_collections_roofka_id_fkey;
ALTER TABLE public.special_cause_collections ADD CONSTRAINT special_cause_collections_roofka_id_fkey FOREIGN KEY (roofka_id) REFERENCES profiles(id);
ALTER TABLE public.special_causes DROP CONSTRAINT IF EXISTS special_causes_created_by_fkey;
ALTER TABLE public.special_causes ADD CONSTRAINT special_causes_created_by_fkey FOREIGN KEY (created_by) REFERENCES profiles(id);
ALTER TABLE public.tasks DROP CONSTRAINT IF EXISTS tasks_assigned_to_fkey;
ALTER TABLE public.tasks ADD CONSTRAINT tasks_assigned_to_fkey FOREIGN KEY (assigned_to) REFERENCES profiles(id);
ALTER TABLE public.tasks DROP CONSTRAINT IF EXISTS tasks_created_by_fkey;
ALTER TABLE public.tasks ADD CONSTRAINT tasks_created_by_fkey FOREIGN KEY (created_by) REFERENCES profiles(id);
ALTER TABLE public.user_devices DROP CONSTRAINT IF EXISTS user_devices_user_id_fkey;
ALTER TABLE public.user_devices ADD CONSTRAINT user_devices_user_id_fkey FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE;
ALTER TABLE public.wall_post_responses DROP CONSTRAINT IF EXISTS wall_post_responses_post_id_fkey;
ALTER TABLE public.wall_post_responses ADD CONSTRAINT wall_post_responses_post_id_fkey FOREIGN KEY (post_id) REFERENCES wall_posts(id) ON DELETE CASCADE;
ALTER TABLE public.wall_post_responses DROP CONSTRAINT IF EXISTS wall_post_responses_user_id_fkey;
ALTER TABLE public.wall_post_responses ADD CONSTRAINT wall_post_responses_user_id_fkey FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE;
ALTER TABLE public.wall_posts DROP CONSTRAINT IF EXISTS wall_posts_bazm_id_fkey;
ALTER TABLE public.wall_posts ADD CONSTRAINT wall_posts_bazm_id_fkey FOREIGN KEY (bazm_id) REFERENCES bazms(id);
ALTER TABLE public.wall_posts DROP CONSTRAINT IF EXISTS wall_posts_circle_id_fkey;
ALTER TABLE public.wall_posts ADD CONSTRAINT wall_posts_circle_id_fkey FOREIGN KEY (circle_id) REFERENCES circles(id) ON DELETE CASCADE;
ALTER TABLE public.wall_posts DROP CONSTRAINT IF EXISTS wall_posts_pocket_id_fkey;
ALTER TABLE public.wall_posts ADD CONSTRAINT wall_posts_pocket_id_fkey FOREIGN KEY (pocket_id) REFERENCES pockets(id) ON DELETE CASCADE;
ALTER TABLE public.wall_posts DROP CONSTRAINT IF EXISTS wall_posts_posted_by_fkey;
ALTER TABLE public.wall_posts ADD CONSTRAINT wall_posts_posted_by_fkey FOREIGN KEY (posted_by) REFERENCES profiles(id) ON DELETE CASCADE;
ALTER TABLE public.wall_posts DROP CONSTRAINT IF EXISTS wall_posts_program_id_fkey;
ALTER TABLE public.wall_posts ADD CONSTRAINT wall_posts_program_id_fkey FOREIGN KEY (program_id) REFERENCES programs(id) ON DELETE SET NULL;
ALTER TABLE public.zaati_aanat_collection DROP CONSTRAINT IF EXISTS zaati_aanat_collection_member_id_fkey;
ALTER TABLE public.zaati_aanat_collection ADD CONSTRAINT zaati_aanat_collection_member_id_fkey FOREIGN KEY (member_id) REFERENCES finance_members(id) ON DELETE CASCADE;
ALTER TABLE public.zaati_aanat_collection DROP CONSTRAINT IF EXISTS zaati_aanat_collection_roofka_id_fkey;
ALTER TABLE public.zaati_aanat_collection ADD CONSTRAINT zaati_aanat_collection_roofka_id_fkey FOREIGN KEY (roofka_id) REFERENCES profiles(id);
ALTER TABLE public.zakat_transactions DROP CONSTRAINT IF EXISTS zakat_transactions_roofka_id_fkey;
ALTER TABLE public.zakat_transactions ADD CONSTRAINT zakat_transactions_roofka_id_fkey FOREIGN KEY (roofka_id) REFERENCES profiles(id);

-- =========================================================================
-- §4 INDEXES
-- Constraint-backed indexes are already created by §2, so only the standalone
-- ones are emitted here.
-- =========================================================================

CREATE INDEX IF NOT EXISTS idx_attendance_entity ON public.attendance_records USING btree (entity_type, entity_id);
CREATE INDEX IF NOT EXISTS idx_attendance_program ON public.attendance_records USING btree (program_id);
CREATE INDEX IF NOT EXISTS idx_audit_action ON public.audit_log USING btree (action);
CREATE INDEX IF NOT EXISTS idx_audit_actor ON public.audit_log USING btree (actor_id);
CREATE INDEX IF NOT EXISTS idx_audit_created ON public.audit_log USING btree (created_at);
CREATE INDEX IF NOT EXISTS idx_book_loans_book_id ON public.book_loans USING btree (book_id);
CREATE INDEX IF NOT EXISTS idx_book_loans_borrower ON public.book_loans USING btree (borrower_type, borrower_id);
CREATE INDEX IF NOT EXISTS idx_book_loans_is_returned ON public.book_loans USING btree (is_returned);
CREATE INDEX IF NOT EXISTS idx_book_loans_issued_at ON public.book_loans USING btree (issued_at DESC);
CREATE INDEX IF NOT EXISTS idx_book_loans_overdue ON public.book_loans USING btree (due_date) WHERE ((NOT is_returned) AND (due_date IS NOT NULL));
CREATE UNIQUE INDEX IF NOT EXISTS idx_book_requests_one_open ON public.book_requests USING btree (book_id, requester_id) WHERE (status = 'pending'::text);
CREATE INDEX IF NOT EXISTS idx_book_requests_requester ON public.book_requests USING btree (requester_id);
CREATE INDEX IF NOT EXISTS idx_book_requests_status ON public.book_requests USING btree (status, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_books_format ON public.books USING btree (format);
CREATE INDEX IF NOT EXISTS idx_books_title ON public.books USING btree (title);
CREATE UNIQUE INDEX IF NOT EXISTS ber_one_pending_bazm ON public.budget_extension_requests USING btree (year, month) WHERE ((status = 'pending'::text) AND (scope = 'bazm'::text));
CREATE UNIQUE INDEX IF NOT EXISTS ber_one_pending_scoped ON public.budget_extension_requests USING btree (scope, scope_id, year, month) WHERE ((status = 'pending'::text) AND (scope_id IS NOT NULL));
CREATE INDEX IF NOT EXISTS idx_ber_requester ON public.budget_extension_requests USING btree (requested_by);
CREATE INDEX IF NOT EXISTS idx_ber_status ON public.budget_extension_requests USING btree (status);
CREATE UNIQUE INDEX IF NOT EXISTS budgets_bazm_period ON public.budgets USING btree (year, month) WHERE (scope = 'bazm'::text);
CREATE UNIQUE INDEX IF NOT EXISTS budgets_scoped_period ON public.budgets USING btree (scope, scope_id, year, month) WHERE (scope_id IS NOT NULL);
CREATE INDEX IF NOT EXISTS idx_budgets_period ON public.budgets USING btree (year, month);
CREATE INDEX IF NOT EXISTS idx_circle_jr_circle_id ON public.circle_join_requests USING btree (circle_id);
CREATE INDEX IF NOT EXISTS idx_circle_jr_requester_id ON public.circle_join_requests USING btree (requester_id);
CREATE INDEX IF NOT EXISTS idx_circle_jr_status ON public.circle_join_requests USING btree (status);
CREATE INDEX IF NOT EXISTS idx_cjr_pending ON public.circle_join_requests USING btree (circle_id) WHERE (status = 'pending'::text);
CREATE INDEX IF NOT EXISTS idx_circles_active ON public.circles USING btree (is_active) WHERE is_active;
CREATE INDEX IF NOT EXISTS idx_donations_donated_at ON public.donations USING btree (donated_at);
CREATE INDEX IF NOT EXISTS idx_donations_logged_by ON public.donations USING btree (logged_by);
CREATE INDEX IF NOT EXISTS idx_donations_type ON public.donations USING btree (donation_type_id);
CREATE INDEX IF NOT EXISTS idx_expense_splits_expense ON public.expense_splits USING btree (expense_id);
CREATE INDEX IF NOT EXISTS idx_expenses_bazm ON public.expenses USING btree (bazm_id);
CREATE INDEX IF NOT EXISTS idx_expenses_circle_id ON public.expenses USING btree (circle_id);
CREATE INDEX IF NOT EXISTS idx_expenses_circle_period ON public.expenses USING btree (circle_id, year, month);
CREATE INDEX IF NOT EXISTS idx_expenses_flagged ON public.expenses USING btree (flagged_for_nazim) WHERE flagged_for_nazim;
CREATE INDEX IF NOT EXISTS idx_expenses_logged_by ON public.expenses USING btree (logged_by);
CREATE INDEX IF NOT EXISTS idx_expenses_period ON public.expenses USING btree (year, month);
CREATE INDEX IF NOT EXISTS idx_expenses_pocket_id ON public.expenses USING btree (pocket_id);
CREATE INDEX IF NOT EXISTS idx_expenses_pocket_period ON public.expenses USING btree (pocket_id, year, month);
CREATE INDEX IF NOT EXISTS idx_expenses_submitted ON public.expenses USING btree (submitted_to_finance);
CREATE INDEX IF NOT EXISTS idx_finance_members_circle_id ON public.finance_members USING btree (circle_id);
CREATE UNIQUE INDEX IF NOT EXISTS idx_finance_members_profile ON public.finance_members USING btree (profile_id) WHERE (profile_id IS NOT NULL);
CREATE INDEX IF NOT EXISTS idx_fund_collection_circle_id ON public.fund_collection USING btree (circle_id);
CREATE INDEX IF NOT EXISTS idx_notifications_unread ON public.in_app_notifications USING btree (user_id) WHERE (NOT is_read);
CREATE INDEX IF NOT EXISTS idx_standings_scope ON public.leaderboard_standings USING btree (board, scope_id);
CREATE INDEX IF NOT EXISTS idx_standings_season_board ON public.leaderboard_standings USING btree (season_id, board);
CREATE INDEX IF NOT EXISTS idx_markaz_from_expense ON public.markaz_submissions USING btree (from_expense_id) WHERE (from_expense_id IS NOT NULL);
CREATE INDEX IF NOT EXISTS idx_engagement_entity ON public.member_engagement USING btree (entity_type, entity_id);
CREATE INDEX IF NOT EXISTS idx_org_members_circle_id ON public.org_members USING btree (circle_id);
CREATE INDEX IF NOT EXISTS idx_org_members_full_name_trgm ON public.org_members USING gin (full_name gin_trgm_ops);
CREATE INDEX IF NOT EXISTS idx_org_members_pocket_id ON public.org_members USING btree (pocket_id);
CREATE INDEX IF NOT EXISTS idx_org_members_profile_id ON public.org_members USING btree (profile_id);
CREATE INDEX IF NOT EXISTS idx_org_members_rank ON public.org_members USING btree (rank);
CREATE INDEX IF NOT EXISTS idx_org_members_type ON public.org_members USING btree (member_type);
CREATE INDEX IF NOT EXISTS idx_pockets_active ON public.pockets USING btree (is_active) WHERE is_active;
CREATE INDEX IF NOT EXISTS idx_pockets_bazm ON public.pockets USING btree (bazm_id);
CREATE INDEX IF NOT EXISTS idx_pockets_circle_id ON public.pockets USING btree (circle_id);
CREATE UNIQUE INDEX IF NOT EXISTS uniq_one_circle_incharge_per_circle ON public.profiles USING btree (circle_id) WHERE is_circle_incharge;
CREATE UNIQUE INDEX IF NOT EXISTS uniq_one_incharge_per_bazm ON public.profiles USING btree (bazm_id) WHERE is_bazm_incharge;
CREATE UNIQUE INDEX IF NOT EXISTS uniq_one_pocket_incharge_per_pocket ON public.profiles USING btree (pocket_id) WHERE is_pocket_incharge;
CREATE INDEX IF NOT EXISTS idx_programs_bazm ON public.programs USING btree (bazm_id);
CREATE INDEX IF NOT EXISTS idx_programs_circle_held ON public.programs USING btree (circle_id, held_on) WHERE (circle_id IS NOT NULL);
CREATE INDEX IF NOT EXISTS idx_programs_circle_id ON public.programs USING btree (circle_id);
CREATE INDEX IF NOT EXISTS idx_programs_held_on ON public.programs USING btree (held_on);
CREATE INDEX IF NOT EXISTS idx_programs_pocket_held ON public.programs USING btree (pocket_id, held_on) WHERE (pocket_id IS NOT NULL);
CREATE INDEX IF NOT EXISTS idx_programs_pocket_id ON public.programs USING btree (pocket_id);
CREATE INDEX IF NOT EXISTS idx_rudad_bazm ON public.rudad_reports USING btree (bazm_id);
CREATE INDEX IF NOT EXISTS idx_rudad_circle_id ON public.rudad_reports USING btree (circle_id);
CREATE INDEX IF NOT EXISTS idx_rudad_period ON public.rudad_reports USING btree (year, month);
CREATE INDEX IF NOT EXISTS idx_rudad_pocket_id ON public.rudad_reports USING btree (pocket_id);
CREATE INDEX IF NOT EXISTS idx_rudad_submitted_by ON public.rudad_reports USING btree (submitted_by);
CREATE INDEX IF NOT EXISTS idx_rudad_yearly ON public.rudad_reports USING btree (year) WHERE is_yearly;
CREATE INDEX IF NOT EXISTS idx_user_devices_user ON public.user_devices USING btree (user_id);
CREATE INDEX IF NOT EXISTS idx_wall_posts_bazm ON public.wall_posts USING btree (bazm_id);
CREATE INDEX IF NOT EXISTS idx_wall_posts_circle ON public.wall_posts USING btree (circle_id);
CREATE INDEX IF NOT EXISTS idx_wall_posts_pocket ON public.wall_posts USING btree (pocket_id);
CREATE INDEX IF NOT EXISTS idx_wall_posts_program ON public.wall_posts USING btree (program_id);

-- =========================================================================
-- §5 FUNCTIONS
-- Only OUR functions — 100 of them.
-- 
-- ⚠️ pg_trgm IS INSTALLED INTO `public` AND OWNS 31 MORE. They are excluded by
-- the pg_depend filter below, and they must be: they are C-language, so emitting
-- them makes the whole file die with "permission denied for language c" on a
-- project where you are not superuser — which is every hosted Supabase project.
-- CREATE EXTENSION in §1 brings them back.
-- 
-- Every SECURITY DEFINER function here pins its own search_path. That is not
-- decoration: a definer function without one is a privilege-escalation vector,
-- and 01_hardening exists because they were missing.
-- =========================================================================

CREATE OR REPLACE FUNCTION public.accept_pocket_to_circle(p_request_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE r pocket_to_circle_requests%ROWTYPE;
BEGIN
  SELECT * INTO r FROM pocket_to_circle_requests
   WHERE id = p_request_id FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'No such promotion request';
  END IF;

  IF NOT (is_nazim()
          OR (is_circle_incharge() AND r.to_circle_id = my_circle_id())) THEN
    RAISE EXCEPTION 'Only the receiving Circle In-Charge may decide this request';
  END IF;

  IF r.status <> 'pending' THEN
    RAISE EXCEPTION 'This request was already %', r.status;
  END IF;

  UPDATE org_members
     SET member_type = 'circle',
         circle_id   = r.to_circle_id,
         pocket_id   = NULL
   WHERE id = r.org_member_id;

  UPDATE pocket_to_circle_requests
     SET status = 'accepted', reviewed_by = auth.uid(), reviewed_at = NOW()
   WHERE id = p_request_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.acknowledge_month_close(p_year integer, p_month integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  IF NOT is_nazim() THEN
    RAISE EXCEPTION 'Only the Nazim acknowledges a monthly statement';
  END IF;

  UPDATE month_closes
     SET seen_at = COALESCE(seen_at, NOW()),
         seen_by = COALESCE(seen_by, auth.uid())
   WHERE year = p_year AND month = p_month;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'No closed month for %-%.', p_year, p_month;
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION public.acknowledge_yearly_rudad(p_report_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE v_actor UUID := auth.uid(); v_name TEXT;
BEGIN
  IF NOT is_nazim() THEN
    RAISE EXCEPTION 'Only the Nazim can acknowledge a yearly report';
  END IF;

  UPDATE rudad_reports
     SET nazim_acknowledged = TRUE,
         deletion_scheduled_at = NOW() + INTERVAL '10 days'
   WHERE id = p_report_id AND is_yearly;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'No such yearly report';
  END IF;

  SELECT full_name INTO v_name FROM profiles WHERE id = v_actor;
  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id, details)
  VALUES (v_actor, COALESCE(v_name, 'unknown'), 'yearly_rudad_acknowledged',
          'rudad_reports', p_report_id,
          jsonb_build_object('deletion_in_days', 10));
END;
$function$;

CREATE OR REPLACE FUNCTION public.approve_join_request(p_request_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_req    circle_join_requests%ROWTYPE;
  v_name   TEXT;
  v_phone  TEXT;
BEGIN
  SELECT * INTO v_req FROM circle_join_requests WHERE id = p_request_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'That join request no longer exists';
  END IF;

  -- ⚠️ AUTHORISATION IS CHECKED HERE, NOT BY RLS. SECURITY DEFINER runs as the
  -- owner, so every policy on every table below is bypassed. This function is
  -- the only gate, and it must name the same rule `cjr_update_circle_ic` does:
  -- the In-Charge of the circle being joined, or the Nazim.
  IF NOT (is_nazim()
          OR (is_circle_incharge() AND v_req.circle_id = my_circle_id())) THEN
    RAISE EXCEPTION 'Only that circle''s In-Charge can approve this request';
  END IF;

  -- Approving twice is a double tap, not an error. Returning quietly keeps the
  -- whole function idempotent, which is what makes a retry after a dropped
  -- connection safe.
  IF v_req.status = 'approved' THEN
    RETURN;
  END IF;

  SELECT full_name, phone INTO v_name, v_phone
    FROM profiles WHERE id = v_req.requester_id;

  -- ⚠️ `circle_id` IS A GUARDED PRIVILEGE FIELD. `guard_profile_privileges()`
  -- (01_hardening §A) is a BEFORE UPDATE trigger that raises P0001 on any
  -- change to role, the In-Charge flags, department, circle_id, pocket_id,
  -- handover_until or id — unless `muqaddim.privileged_op` is 'on'. Being
  -- SECURITY DEFINER is NOT enough; the trigger fires regardless of who the
  -- function runs as. `assign_role()` sets the same flag for the same reason.
  --
  -- `is_local => true` scopes it to this transaction, so it cannot leak into
  -- another statement, and it is turned off again immediately after the one
  -- write that needs it.
  PERFORM set_config('muqaddim.privileged_op', 'on', true);

  -- ── THE LINE THAT WAS MISSING ────────────────────────────────────────────
  -- Everything downstream reads this column: `my_circle_id()`, every wall and
  -- programme policy, and `dashboardFor` in the app.
  UPDATE profiles
     SET circle_id = v_req.circle_id
   WHERE id = v_req.requester_id;

  PERFORM set_config('muqaddim.privileged_op', 'off', true);

  -- The roster row. Denormalised so member lists render without a join, and so
  -- the record survives if the profile is ever removed.
  INSERT INTO org_members (profile_id, member_type, circle_id, full_name, phone)
  SELECT v_req.requester_id, 'circle', v_req.circle_id,
         COALESCE(v_name, 'Member'), v_phone
   WHERE NOT EXISTS (
     SELECT 1 FROM org_members
      WHERE profile_id = v_req.requester_id AND circle_id = v_req.circle_id);

  UPDATE circle_join_requests
     SET status = 'approved', reviewed_by = auth.uid(), reviewed_at = NOW()
   WHERE id = p_request_id;

  -- They are in. Told here rather than by the app, so the notification exists
  -- even if the approving device drops its connection right afterwards.
  PERFORM notify_user(
    v_req.requester_id,
    'You are in',
    'Your request to join ' ||
      COALESCE((SELECT name FROM circles WHERE id = v_req.circle_id), 'the circle')
      || ' was approved.',
    'circle_approved',
    jsonb_build_object('circle_id', v_req.circle_id));
END;
$function$;

CREATE OR REPLACE FUNCTION public.assign_role(p_profile_id uuid, p_new_role text, p_circle_id uuid DEFAULT NULL::uuid, p_pocket_id uuid DEFAULT NULL::uuid, p_bazm_id uuid DEFAULT NULL::uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_grace TIMESTAMPTZ := NOW() + INTERVAL '7 days';
BEGIN
  IF NOT is_nazim() THEN
    RAISE EXCEPTION 'Only the Nazim may assign a role' USING ERRCODE = '42501';
  END IF;

  IF p_new_role NOT IN ('circle_incharge','bazm_incharge','pocket_incharge',
                        'finance','library','member') THEN
    RAISE EXCEPTION 'Unknown role: %', p_new_role;
  END IF;

  IF NOT EXISTS (SELECT 1 FROM profiles WHERE id = p_profile_id) THEN
    RAISE EXCEPTION 'No such profile';
  END IF;

  IF p_new_role <> 'member'
     AND NOT EXISTS (SELECT 1 FROM profiles
                      WHERE id = p_profile_id AND role IN ('roofka','nazim')) THEN
    RAISE EXCEPTION 'Promote to Roufka before assigning a responsibility';
  END IF;

  IF p_circle_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM circles WHERE id = p_circle_id) THEN
    RAISE EXCEPTION 'No such circle';
  END IF;
  IF p_pocket_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM pockets WHERE id = p_pocket_id) THEN
    RAISE EXCEPTION 'No such pocket';
  END IF;
  -- 131: the same existence check the other two scopes have always had.
  IF p_bazm_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM bazms WHERE id = p_bazm_id AND is_active) THEN
    RAISE EXCEPTION 'No such active bazm';
  END IF;

  IF p_new_role = 'circle_incharge' AND p_circle_id IS NULL THEN
    RAISE EXCEPTION 'circle_incharge requires a circle';
  END IF;
  IF p_new_role = 'pocket_incharge' AND p_pocket_id IS NULL THEN
    RAISE EXCEPTION 'pocket_incharge requires a pocket';
  END IF;
  -- 131: and now so does a Bazm In-Charge. Without this the appointment
  -- succeeds and the person sees nothing once 132 lands.
  IF p_new_role = 'bazm_incharge' AND p_bazm_id IS NULL THEN
    RAISE EXCEPTION 'bazm_incharge requires a bazm';
  END IF;

  -- ⚠️ SCOPED DEMOTION. This used to read
  --   `WHERE is_bazm_incharge AND id <> p_profile_id`
  -- which demoted every Bazm In-Charge in the organisation. With one Bazm that
  -- was a handover; with several it is a coup. Only the outgoing In-Charge OF
  -- THIS BAZM steps down, which is what the circle branch has always done.
  IF p_new_role = 'bazm_incharge' THEN
    UPDATE profiles SET is_bazm_incharge = FALSE, handover_until = v_grace
     WHERE is_bazm_incharge
       AND bazm_id = p_bazm_id
       AND id <> p_profile_id;
  END IF;

  IF p_new_role = 'circle_incharge' THEN
    UPDATE profiles SET is_circle_incharge = FALSE, handover_until = v_grace
     WHERE is_circle_incharge AND circle_id = p_circle_id AND id <> p_profile_id;
  END IF;

  IF p_new_role = 'pocket_incharge' THEN
    UPDATE profiles SET is_pocket_incharge = FALSE, handover_until = v_grace
     WHERE is_pocket_incharge AND pocket_id = p_pocket_id AND id <> p_profile_id;
  END IF;

  UPDATE profiles SET
    is_circle_incharge = (p_new_role = 'circle_incharge'),
    is_bazm_incharge   = (p_new_role = 'bazm_incharge'),
    is_pocket_incharge = (p_new_role = 'pocket_incharge'),
    department         = CASE WHEN p_new_role IN ('finance','library')
                              THEN p_new_role ELSE department END,
    circle_id          = COALESCE(p_circle_id, circle_id),
    pocket_id          = COALESCE(p_pocket_id, pocket_id),
    -- 131: the whole reason for the new parameter.
    bazm_id            = COALESCE(p_bazm_id, bazm_id)
  WHERE id = p_profile_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.attach_month_report(p_year integer, p_month integer, p_pdf text, p_csv text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  IF NOT (is_finance_roofka() OR is_nazim()) THEN
    RAISE EXCEPTION 'Only Finance may file the monthly statement';
  END IF;

  UPDATE month_closes
     SET report_pdf_url = COALESCE(p_pdf, report_pdf_url),
         report_csv_url = COALESCE(p_csv, report_csv_url)
   WHERE year = p_year AND month = p_month;

  IF NOT FOUND THEN
    RAISE EXCEPTION
      'No closed month for %-%. Close the month before filing its statement.',
      p_year, p_month;
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION public.award_achievement(p_entity_type text, p_entity_id uuid, p_code text)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  INSERT INTO member_achievements (entity_type, entity_id, achievement_id)
  SELECT p_entity_type, p_entity_id, a.id
    FROM achievements a
   WHERE a.code = p_code
  ON CONFLICT (entity_type, entity_id, achievement_id) DO NOTHING;
$function$;

CREATE OR REPLACE FUNCTION public.award_circle_leaderboard_achievements(p_season uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  INSERT INTO member_achievements (entity_type, entity_id, achievement_id)
  SELECT 'profile', pr.id, a.id
  FROM leaderboard_standings ls
  JOIN profiles pr ON pr.circle_id = ls.entity_id
  JOIN member_engagement e ON e.entity_type = 'profile' AND e.entity_id = pr.id
  JOIN achievements a ON a.code = 'circle_top3'
  WHERE ls.season_id = p_season
    AND ls.board = 'circle'
    AND ls.is_ranked
    AND ls.rank_position <= 3
    AND pr.is_active
    AND e.streak >= 3
  ON CONFLICT (entity_type, entity_id, achievement_id) DO NOTHING;

  INSERT INTO member_achievements (entity_type, entity_id, achievement_id)
  SELECT 'profile', pr.id, a.id
  FROM leaderboard_standings ls
  JOIN profiles pr ON pr.circle_id = ls.entity_id
  JOIN member_engagement e ON e.entity_type = 'profile' AND e.entity_id = pr.id
  JOIN achievements a ON a.code = 'circle_first'
  WHERE ls.season_id = p_season
    AND ls.board = 'circle'
    AND ls.is_ranked
    AND ls.rank_position = 1
    AND pr.is_active
    AND e.streak >= 3
  ON CONFLICT (entity_type, entity_id, achievement_id) DO NOTHING;
END;
$function$;

CREATE OR REPLACE FUNCTION public.award_circle_year_achievement()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_me     UUID := auth.uid();
  v_joined TIMESTAMPTZ;
BEGIN
  IF v_me IS NULL THEN RETURN; END IF;

  SELECT circle_joined_at INTO v_joined FROM profiles WHERE id = v_me;
  IF v_joined IS NOT NULL AND v_joined <= NOW() - INTERVAL '1 year' THEN
    PERFORM award_achievement('profile', v_me, 'circle_year');
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION public.award_convener_achievements()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_count INT;
BEGIN
  SELECT COUNT(*) INTO v_count FROM programs WHERE logged_by = NEW.logged_by;
  IF v_count >= 10 THEN
    PERFORM award_achievement('profile', NEW.logged_by, 'programs_10');
  END IF;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.award_library_achievements()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_me       UUID := auth.uid();
  v_returned INT;
  v_ontime   INT;
BEGIN
  IF v_me IS NULL THEN RETURN; END IF;

  SELECT COUNT(*),
         -- A loan with no due date cannot be late, so it counts as on time.
         COUNT(*) FILTER (WHERE due_date IS NULL OR returned_at <= due_date)
    INTO v_returned, v_ontime
    FROM book_loans
   WHERE borrower_type = 'profile'
     AND borrower_id = v_me
     AND is_returned;

  INSERT INTO member_achievements (entity_type, entity_id, achievement_id)
  SELECT 'profile', v_me, a.id
  FROM achievements a
  WHERE (a.code = 'books_1'  AND v_returned >= 1)
     -- Bookworm says "every one of them on time", so it checks that.
     OR (a.code = 'books_10' AND v_returned >= 10 AND v_ontime >= 10)
     OR (a.code = 'books_25' AND v_returned >= 25)
     -- 121: v_ontime already means "returned, and no due date or on/before
     -- it" — exactly "returned on or before due_date".
     OR (a.code = 'books_ontime_5'   AND v_ontime >= 5)
     -- 121: every returned loan on time, not merely five of them.
     OR (a.code = 'books_never_late' AND v_returned >= 10 AND v_ontime = v_returned)
  ON CONFLICT (entity_type, entity_id, achievement_id) DO NOTHING;
END;
$function$;

CREATE OR REPLACE FUNCTION public.award_prayer_achievements()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_me     UUID := auth.uid();
  v_streak INT;
  v_any    BOOLEAN;
  v_fajr   INT;
  -- 121: same shape as v_fajr, widened to a 30-day window.
  v_fajr30 INT;
BEGIN
  IF v_me IS NULL THEN RETURN; END IF;

  SELECT EXISTS (SELECT 1 FROM prayer_log WHERE user_id = v_me) INTO v_any;
  v_streak := my_prayer_streak();

  -- Consecutive days ending yesterday-or-today with Fajr logged.
  SELECT COUNT(*) INTO v_fajr
  FROM generate_series(0, 13) AS g(n)
  WHERE EXISTS (SELECT 1 FROM prayer_log
                 WHERE user_id = v_me AND prayer = 'fajr'
                   AND prayed_on = CURRENT_DATE - g.n);

  -- 121: the same count, widened to thirty days, for prayer_fajr_30.
  SELECT COUNT(*) INTO v_fajr30
  FROM generate_series(0, 29) AS g(n)
  WHERE EXISTS (SELECT 1 FROM prayer_log
                 WHERE user_id = v_me AND prayer = 'fajr'
                   AND prayed_on = CURRENT_DATE - g.n);

  INSERT INTO member_achievements (entity_type, entity_id, achievement_id)
  SELECT 'profile', v_me, a.id
  FROM achievements a
  WHERE (a.code = 'prayer_first'   AND v_any)
     OR (a.code = 'prayer_7'       AND v_streak >= 7)
     OR (a.code = 'prayer_30'      AND v_streak >= 30)
     OR (a.code = 'prayer_100'     AND v_streak >= 100)
     OR (a.code = 'prayer_fajr_14' AND v_fajr   >= 14)
     -- 121:
     OR (a.code = 'prayer_fajr_30' AND v_fajr30 >= 30)
     OR (a.code = 'prayer_365'     AND v_streak >= 365)
  ON CONFLICT (entity_type, entity_id, achievement_id) DO NOTHING;
END;
$function$;

CREATE OR REPLACE FUNCTION public.award_rsvp_achievements()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_count INT;
BEGIN
  SELECT COUNT(*) INTO v_count FROM wall_post_responses WHERE user_id = NEW.user_id;
  IF v_count >= 10 THEN
    PERFORM award_achievement('profile', NEW.user_id, 'rsvp_10');
  END IF;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.award_rudad_achievements(p_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_first  BOOLEAN;
  v_streak INT;
BEGIN
  SELECT EXISTS (SELECT 1 FROM rudad_reports
                  WHERE submitted_by = p_id AND status = 'submitted')
    INTO v_first;
  SELECT rudad_streak INTO v_streak FROM profiles WHERE id = p_id;

  INSERT INTO member_achievements (entity_type, entity_id, achievement_id)
  SELECT 'profile', p_id, a.id
  FROM achievements a
  WHERE (a.code = 'rudad_first' AND v_first)
     OR (a.code = 'rudad_6'     AND COALESCE(v_streak, 0) >= 6)
     OR (a.code = 'rudad_12'    AND COALESCE(v_streak, 0) >= 12)
  ON CONFLICT (entity_type, entity_id, achievement_id) DO NOTHING;
END;
$function$;

CREATE OR REPLACE FUNCTION public.bazm_dashboard_summary()
 RETURNS json
 LANGUAGE plpgsql
AS $function$
DECLARE
  v_total_pockets int;
  v_total_members int;
  v_pending_count int;
  v_pending_total numeric;
BEGIN
  SELECT COUNT(*), COALESCE(SUM(member_count), 0)
  INTO v_total_pockets, v_total_members
  FROM pockets_view;
  
  SELECT COUNT(*), COALESCE(SUM(amount), 0)
  INTO v_pending_count, v_pending_total
  FROM expenses
  WHERE expense_source = 'pocket' AND submitted_to_finance = false;

  RETURN json_build_object(
    'total_pockets', v_total_pockets,
    'total_members', v_total_members,
    'pending_count', v_pending_count,
    'pending_total', v_pending_total
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.bazm_owns_member(p_member uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT is_bazm_incharge()
     AND p_member IS NOT NULL
     AND EXISTS (
           SELECT 1
             FROM org_members om
             JOIN pockets p ON p.id = om.pocket_id
            WHERE om.id = p_member
              AND om.member_type = 'pocket'
              AND p.bazm_id IS NOT NULL
              AND p.bazm_id = my_bazm_id());
$function$;

CREATE OR REPLACE FUNCTION public.bazm_owns_pocket(p_pocket uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT is_bazm_incharge()
     AND p_pocket IS NOT NULL
     AND EXISTS (
           SELECT 1 FROM pockets
            WHERE id = p_pocket
              AND bazm_id IS NOT NULL
              AND bazm_id = my_bazm_id());
$function$;

CREATE OR REPLACE FUNCTION public.become_guest()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  me profiles;
BEGIN
  SELECT * INTO me FROM profiles WHERE id = auth.uid();

  IF me.id IS NULL THEN
    RAISE EXCEPTION 'No profile for the calling user.';
  END IF;

  -- Anyone carrying responsibility is refused. Not defensive coding: without
  -- it, a Circle In-Charge could quietly demote themselves to a guest and take
  -- their circle's only In-Charge with them, and `assign_role()` — the one
  -- place role changes are supposed to be reasoned about — would never hear
  -- about it.
  IF me.role = 'nazim'
     OR me.is_circle_incharge OR me.is_bazm_incharge OR me.is_pocket_incharge
     OR me.department IS DISTINCT FROM 'general' THEN
    RAISE EXCEPTION
      'Someone holding a responsibility cannot become a guest. Hand the role over first.';
  END IF;

  -- A placed member is refused too. Leaving a circle is a real decision with a
  -- roster and an attendance history attached to it; it is not this function's
  -- job and should not be a side effect of tapping something in onboarding.
  IF me.circle_id IS NOT NULL OR me.pocket_id IS NOT NULL THEN
    RAISE EXCEPTION
      'You are already placed in a circle or pocket. This is only for people who have not joined one.';
  END IF;

  PERFORM set_config('muqaddim.privileged_op', 'on', true);
  UPDATE profiles SET role = 'guest' WHERE id = me.id;
  PERFORM set_config('muqaddim.privileged_op', 'off', true);
END;
$function$;

CREATE OR REPLACE FUNCTION public.can_write_program(p_program_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM programs p
     WHERE p.id = p_program_id
       AND (is_nazim()
         -- Was `is_bazm_incharge() AND p.pocket_id IS NOT NULL` — any Bazm
         -- In-Charge on any pocket's programme.
         OR bazm_owns_pocket(p.pocket_id)
         -- Their own gathering (patch 129's scope), now scoped to their Bazm.
         OR (p.scope = 'bazm' AND is_bazm_incharge()
             AND p.bazm_id IS NOT DISTINCT FROM my_bazm_id())
         OR (is_pocket_incharge() AND p.pocket_id = my_pocket_id())
         OR (is_circle_incharge() AND p.circle_id = my_circle_id())));
$function$;

CREATE OR REPLACE FUNCTION public.carry_forward_summary(p_year integer)
 RETURNS json
 LANGUAGE plpgsql
AS $function$
DECLARE
  v_opening numeric;
  v_inflow numeric;
  v_outflow numeric;
BEGIN
  SELECT COALESCE(SUM(amount), 0) INTO v_opening FROM opening_balances WHERE year = p_year;
  
  SELECT 
    COALESCE(SUM(total_inflow), 0),
    COALESCE(SUM(total_outflow), 0)
  INTO v_inflow, v_outflow
  FROM finance_monthly_summary 
  WHERE year = p_year;
  
  RETURN json_build_object('opening_balance', v_opening, 'total_inflow', v_inflow, 'total_outflow', v_outflow);
END;
$function$;

CREATE OR REPLACE FUNCTION public.circle_leaderboard()
 RETURNS TABLE(rank_position integer, full_name text, streak integer, is_me boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  WITH me AS (SELECT circle_id FROM profiles WHERE id = auth.uid())
  SELECT
    RANK() OVER (ORDER BY COALESCE(e.streak, 0) DESC)::int,
    p.full_name,
    COALESCE(e.streak, 0)::int,
    p.id = auth.uid()
  FROM profiles p
  LEFT JOIN member_engagement e
         ON e.entity_type = 'profile' AND e.entity_id = p.id
  WHERE p.circle_id = (SELECT circle_id FROM me)
    AND p.circle_id IS NOT NULL
    AND p.is_active
  ORDER BY COALESCE(e.streak, 0) DESC, p.full_name;
$function$;

CREATE OR REPLACE FUNCTION public.circle_prayer_support()
 RETURNS TABLE(member_id uuid, full_name text, phone text, days_logged integer, last_logged date)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  IF NOT (is_circle_incharge() OR is_nazim()) THEN
    RAISE EXCEPTION 'Only a Circle In-Charge can see this';
  END IF;

  RETURN QUERY
  SELECT p.id,
         p.full_name,
         p.phone,
         COALESCE(s.days, 0)::INT,
         s.last_day
  FROM profiles p
  LEFT JOIN LATERAL (
    SELECT COUNT(DISTINCT l.prayed_on)::INT AS days,
           MAX(l.prayed_on)                 AS last_day
    FROM prayer_log l
    WHERE l.user_id = p.id
      AND l.prayed_on > CURRENT_DATE - 30
  ) s ON TRUE
  WHERE p.is_active
    AND p.circle_id IS NOT NULL
    -- The Nazim sees every circle; an In-Charge sees only their own.
    AND (is_nazim() OR p.circle_id = my_circle_id())
  ORDER BY COALESCE(s.days, 0), p.full_name;
END;
$function$;

CREATE OR REPLACE FUNCTION public.circle_summary()
 RETURNS TABLE(member_count integer, programs_this_month integer, pending_requests integer)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT
    (SELECT COUNT(*)::INT FROM org_members
      WHERE is_active AND circle_id = my_circle_id()),
    (SELECT COUNT(*)::INT FROM programs
      WHERE circle_id = my_circle_id()
        AND held_on >= date_trunc('month', CURRENT_DATE)
        AND held_on <  date_trunc('month', CURRENT_DATE) + INTERVAL '1 month'),
    (SELECT COUNT(*)::INT FROM circle_join_requests
      WHERE status = 'pending' AND circle_id = my_circle_id());
$function$;

CREATE OR REPLACE FUNCTION public.circle_wall_overview()
 RETURNS TABLE(circle_id uuid, circle_name text, post_id uuid, content text, author_name text, created_at timestamp with time zone, replies bigint)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT DISTINCT ON (c.id)
         c.id,
         c.name,
         w.id,
         w.content,
         p.full_name,
         w.created_at,
         -- Every circle is listed, including the silent ones: a circle whose
         -- wall has been quiet for a month is the most useful row on this
         -- screen, and a JOIN would drop exactly that row.
         COALESCE((SELECT COUNT(*) FROM wall_post_responses r
                    WHERE r.post_id = w.id), 0)
    FROM circles c
    LEFT JOIN wall_posts w
      ON w.circle_id = c.id AND w.wall_type = 'circle'
    LEFT JOIN profiles p ON p.id = w.posted_by
   ORDER BY c.id, w.created_at DESC NULLS LAST;
$function$;

CREATE OR REPLACE FUNCTION public.close_month(p_year integer, p_month integer)
 RETURNS numeric
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_pending  INT;
  v_balance  NUMERIC;
  v_actor    UUID := auth.uid();
  v_name     TEXT;
BEGIN
  IF NOT (is_finance_roofka() OR is_nazim()) THEN
    RAISE EXCEPTION 'Only Finance or the Nazim can close a month';
  END IF;

  IF EXISTS (SELECT 1 FROM month_closes WHERE year = p_year AND month = p_month) THEN
    RAISE EXCEPTION 'Month %-% is already closed', p_year, p_month;
  END IF;

  SELECT unsubmitted_pocket_count(p_year, p_month) INTO v_pending;
  IF v_pending > 0 THEN
    RAISE EXCEPTION
      '% pocket expense(s) are still with the Bazm In-Charge. They must be '
      'submitted before this month can be closed.', v_pending;
  END IF;

  -- Cumulative through the target month. NULL when nothing has ever been
  -- recorded, which is a legitimate zero rather than a missing figure.
  SELECT COALESCE(MAX(cumulative_balance), 0) INTO v_balance
    FROM carry_forward_balance
   WHERE (year < p_year) OR (year = p_year AND month <= p_month);

  INSERT INTO month_closes (roofka_id, month, year, closing_balance)
  VALUES (v_actor, p_month, p_year, v_balance);

  SELECT full_name INTO v_name FROM profiles WHERE id = v_actor;
  INSERT INTO audit_log (actor_id, actor_name, action, target_table, details)
  VALUES (v_actor, COALESCE(v_name, 'unknown'), 'month_closed', 'month_closes',
          jsonb_build_object('year', p_year, 'month', p_month,
                             'closing_balance', v_balance));

  RETURN v_balance;
END;
$function$;

CREATE OR REPLACE FUNCTION public.confer_circle_champion_title(p_year integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_season   UUID;
  v_title_id UUID;
BEGIN
  SELECT id INTO v_title_id FROM ceremonial_titles WHERE name = 'Circle Champion';
  IF v_title_id IS NULL THEN RETURN; END IF; -- seeded by §1 of this same file; guarded anyway

  -- The LAST season of p_year on the circle board, by period_index — not
  -- closed_at, same ordering 118/123 already use for `v_prev`, since a
  -- backfilled season's closed_at need not match the period it represents.
  SELECT id INTO v_season FROM leaderboard_seasons
   WHERE year = p_year
   ORDER BY period_index DESC LIMIT 1;

  IF v_season IS NULL THEN RETURN; END IF; -- a year with no seasons: nothing to crown

  WITH winners AS (
    SELECT ic.id AS profile_id
    FROM leaderboard_standings ls
    JOIN circles c ON c.id = ls.entity_id
    JOIN LATERAL (
      SELECT p.id FROM profiles p
       WHERE p.circle_id = c.id AND p.is_circle_incharge
       ORDER BY p.created_at, p.id LIMIT 1
    ) ic ON TRUE
    WHERE ls.season_id = v_season
      AND ls.board = 'circle'
      AND ls.is_ranked
      AND ls.rank_position = 1
  ),
  conferred AS (
    INSERT INTO member_title_assignments (title_id, entity_type, entity_id, assigned_by)
    SELECT v_title_id, 'profile', w.profile_id, w.profile_id
    FROM winners w
    ON CONFLICT (title_id, entity_type, entity_id) DO NOTHING
    RETURNING id, entity_id
  )
  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id, details)
  SELECT c.entity_id, COALESCE(p.full_name, 'unknown'), 'champion_title_conferred',
         'member_title_assignments', c.id,
         jsonb_build_object(
           'title',   'Circle Champion',
           'year',    p_year,
           'profile', c.entity_id,
           'method',  'confer_circle_champion_title() — automatic, no human actor; ' ||
                      'assigned_by is the champion themselves, same precedent as ' ||
                      'promote_user_to_nazim() in 117')
    FROM conferred c
    JOIN profiles p ON p.id = c.entity_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.decide_budget_extension(p_request_id uuid, p_approve boolean, p_note text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  r     budget_extension_requests%ROWTYPE;
  v_who TEXT;
BEGIN
  IF NOT is_nazim() THEN
    RAISE EXCEPTION 'Only the Nazim may decide a budget extension';
  END IF;

  -- FOR UPDATE: two Nazim devices deciding the same request at once would
  -- otherwise both pass the status check and both raise the ceiling.
  SELECT * INTO r FROM budget_extension_requests
   WHERE id = p_request_id FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'No such request';
  END IF;
  IF r.status <> 'pending' THEN
    RAISE EXCEPTION 'That request was already %', r.status;
  END IF;

  UPDATE budget_extension_requests
     SET status = CASE WHEN p_approve THEN 'approved' ELSE 'rejected' END,
         decided_by = auth.uid(),
         decided_at = NOW(),
         decision_note = p_note
   WHERE id = p_request_id;

  IF p_approve THEN
    UPDATE budgets
       SET amount = r.requested_amount,
           set_by = auth.uid(),
           updated_at = NOW()
     WHERE scope = r.scope
       AND (scope_id IS NOT DISTINCT FROM r.scope_id)
       AND year = r.year AND month = r.month;
  END IF;

  SELECT full_name INTO v_who FROM profiles WHERE id = auth.uid();

  -- Step 4: "Extension logged in audit trail".
  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id, details)
  VALUES (auth.uid(), v_who,
          CASE WHEN p_approve THEN 'budget_extension_approved'
               ELSE 'budget_extension_rejected' END,
          'budget_extension_requests', p_request_id,
          jsonb_build_object(
            'scope', r.scope, 'scope_id', r.scope_id,
            'year', r.year, 'month', r.month,
            'from', r.current_amount, 'to', r.requested_amount,
            'note', p_note));

  PERFORM notify_user(
    r.requested_by,
    CASE WHEN p_approve THEN 'Budget extension approved'
         ELSE 'Budget extension declined' END,
    COALESCE(p_note, CASE WHEN p_approve
      THEN 'Your budget for ' || r.month || '/' || r.year || ' has been raised.'
      ELSE 'Your extension request was not approved.' END),
    'budget_extension',
    jsonb_build_object('request_id', p_request_id, 'approved', p_approve));
END;
$function$;

CREATE OR REPLACE FUNCTION public.donation_velocity(p_days integer DEFAULT 14)
 RETURNS json
 LANGUAGE plpgsql
AS $function$
DECLARE
  v_this_week numeric;
  v_last_week numeric;
  v_half int := p_days / 2;
BEGIN
  WITH combined_donations AS (
    SELECT collected_on as d, amount FROM aanat_collection
    UNION ALL SELECT collected_on, amount FROM fund_collection
    UNION ALL SELECT collected_on, amount FROM zaati_aanat_collection
    UNION ALL SELECT transaction_date, amount FROM zakat_transactions WHERE transaction_type = 'received'
  )
  SELECT 
    COALESCE(SUM(amount) FILTER (WHERE d >= CURRENT_DATE - v_half), 0),
    COALESCE(SUM(amount) FILTER (WHERE d >= CURRENT_DATE - p_days AND d < CURRENT_DATE - v_half), 0)
  INTO v_this_week, v_last_week
  FROM combined_donations;

  RETURN json_build_object('this_week', v_this_week, 'last_week', v_last_week);
END;
$function$;

CREATE OR REPLACE FUNCTION public.expenses_fill_period()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  IF NEW.month IS NULL THEN NEW.month := EXTRACT(MONTH FROM NEW.expense_date)::int; END IF;
  IF NEW.year  IS NULL THEN NEW.year  := EXTRACT(YEAR  FROM NEW.expense_date)::int; END IF;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.force_program_attendance()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  NEW.attendance := program_marked_count(NEW.id) + COALESCE(NEW.guest_count, 0);
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.guard_audit_append_only()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  RAISE EXCEPTION 'audit_log is append-only: % is not permitted', TG_OP;
END;
$function$;

CREATE OR REPLACE FUNCTION public.guard_closed_month()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE v_m INT; v_y INT;
BEGIN
  -- Nazim is the emergency valve, by design.
  IF is_nazim() THEN RETURN COALESCE(NEW, OLD); END IF;

  -- Tables carrying month/year use them; the rest derive from their own date.
  IF TG_TABLE_NAME IN ('aanat_collection','fund_collection',
                       'zaati_aanat_collection','markaz_submissions','expenses') THEN
    v_m := COALESCE(NEW.month, OLD.month);
    v_y := COALESCE(NEW.year,  OLD.year);
  ELSE
    v_m := EXTRACT(MONTH FROM COALESCE(NEW.transaction_date, OLD.transaction_date))::int;
    v_y := EXTRACT(YEAR  FROM COALESCE(NEW.transaction_date, OLD.transaction_date))::int;
  END IF;

  IF month_is_closed(v_m, v_y) THEN
    RAISE EXCEPTION
      'Month %-% is closed. Ask the Nazim to unlock it.', v_y, v_m;
  END IF;

  RETURN COALESCE(NEW, OLD);
END;
$function$;

CREATE OR REPLACE FUNCTION public.guard_profile_privileges()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  IF COALESCE(current_setting('muqaddim.privileged_op', true), 'off') = 'on' THEN
    RETURN NEW;
  END IF;

  IF NEW.id                 IS DISTINCT FROM OLD.id
  OR NEW.role               IS DISTINCT FROM OLD.role
  OR NEW.is_active          IS DISTINCT FROM OLD.is_active
  OR NEW.is_circle_incharge IS DISTINCT FROM OLD.is_circle_incharge
  OR NEW.is_bazm_incharge   IS DISTINCT FROM OLD.is_bazm_incharge
  OR NEW.is_pocket_incharge IS DISTINCT FROM OLD.is_pocket_incharge
  OR NEW.department         IS DISTINCT FROM OLD.department
  OR NEW.circle_id          IS DISTINCT FROM OLD.circle_id
  OR NEW.pocket_id          IS DISTINCT FROM OLD.pocket_id
  OR NEW.handover_until     IS DISTINCT FROM OLD.handover_until
  THEN
    RAISE EXCEPTION
      'Privilege fields on profiles may only be changed via a role function';
  END IF;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.guest_become_member()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  me profiles;
BEGIN
  SELECT * INTO me FROM profiles WHERE id = auth.uid();

  IF me.id IS NULL THEN
    RAISE EXCEPTION 'No profile for the calling user.';
  END IF;

  IF me.role <> 'guest' THEN
    RAISE EXCEPTION 'Only a guest account can do this.';
  END IF;

  PERFORM set_config('muqaddim.privileged_op', 'on', true);
  UPDATE profiles SET role = 'member' WHERE id = me.id;
  PERFORM set_config('muqaddim.privileged_op', 'off', true);
END;
$function$;

CREATE OR REPLACE FUNCTION public.handle_new_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  INSERT INTO profiles (id, full_name, role, department)
  VALUES (
    NEW.id,
    COALESCE(
      NULLIF(LEFT(TRIM(COALESCE(NEW.raw_user_meta_data->>'full_name', '')), 120), ''),
      'New User'),
    'member',    -- NOT roofka. Promotion is the Nazim's decision.
    'general'
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.is_bazm_incharge()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT EXISTS (SELECT 1 FROM profiles
                  WHERE id = auth.uid() AND is_bazm_incharge AND is_active);
$function$;

CREATE OR REPLACE FUNCTION public.is_circle_incharge()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT EXISTS (SELECT 1 FROM profiles
                  WHERE id = auth.uid() AND is_circle_incharge AND is_active);
$function$;

CREATE OR REPLACE FUNCTION public.is_finance_roofka()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT EXISTS (SELECT 1 FROM profiles
                  WHERE id = auth.uid() AND department = 'finance' AND is_active);
$function$;

CREATE OR REPLACE FUNCTION public.is_in_handover(p_profile_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT COALESCE(handover_until > NOW(), FALSE)
    FROM profiles WHERE id = p_profile_id;
$function$;

CREATE OR REPLACE FUNCTION public.is_library_roofka()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT EXISTS (SELECT 1 FROM profiles
                  WHERE id = auth.uid() AND department = 'library' AND is_active);
$function$;

CREATE OR REPLACE FUNCTION public.is_nazim()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT EXISTS (SELECT 1 FROM profiles
                  WHERE id = auth.uid() AND role = 'nazim' AND is_active);
$function$;

CREATE OR REPLACE FUNCTION public.is_pocket_incharge()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT EXISTS (SELECT 1 FROM profiles
                  WHERE id = auth.uid() AND is_pocket_incharge AND is_active);
$function$;

CREATE OR REPLACE FUNCTION public.leaderboard_bazm_trend()
 RETURNS TABLE(period_index integer, period_start date, period_end date, is_current boolean, programs_logged integer, active_pockets integer, pockets_turned_out integer)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
 SET "TimeZone" TO 'UTC'
AS $function$
DECLARE
  v_year       INT := EXTRACT(YEAR FROM CURRENT_DATE)::int;
  v_index      INT := leaderboard_period_index(CURRENT_DATE);
  v_prev_year  INT;
  v_prev_index INT;
BEGIN
  IF NOT is_bazm_incharge() THEN RETURN; END IF;

  IF v_index = 0 THEN
    v_prev_year  := v_year - 1;
    v_prev_index := 36;
  ELSE
    v_prev_year  := v_year;
    v_prev_index := v_index - 1;
  END IF;

  RETURN QUERY
  WITH periods AS (
    SELECT v_year AS yr, v_index AS idx, TRUE AS cur
    UNION ALL
    SELECT v_prev_year, v_prev_index, FALSE
  ),
  bounds AS (
    SELECT
      pr.idx,
      pr.cur,
      leaderboard_period_start(pr.yr, pr.idx) AS p_start,
      -- The end of a period is the day before the NEXT period starts, or the
      -- calendar year's last day for the final period (index 36) — computed
      -- from leaderboard_period_start, never reimplementing its arithmetic.
      CASE WHEN pr.idx = 36 THEN make_date(pr.yr, 12, 31)
           ELSE leaderboard_period_start(pr.yr, pr.idx + 1) - 1 END AS p_end
    FROM periods pr
  )
  SELECT
    b.idx,
    b.p_start,
    b.p_end,
    b.cur,
    (SELECT COUNT(*)::int FROM programs p
      WHERE p.logged_by = auth.uid()
        AND p.held_on BETWEEN b.p_start AND b.p_end),
    (SELECT COUNT(*)::int FROM pockets WHERE is_active),
    (SELECT COUNT(DISTINCT p.pocket_id)::int
       FROM programs p
       JOIN attendance_records ar
         ON ar.program_id = p.id AND ar.entity_type = 'org_member'
      WHERE p.logged_by = auth.uid()
        AND p.held_on BETWEEN b.p_start AND b.p_end)
  FROM bounds b
  ORDER BY b.cur DESC;
END;
$function$;

CREATE OR REPLACE FUNCTION public.leaderboard_build_snapshot()
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
 SET "TimeZone" TO 'UTC'
AS $function$
DECLARE
  v_year   INT  := EXTRACT(YEAR FROM CURRENT_DATE)::int;
  v_index  INT  := leaderboard_period_index(CURRENT_DATE);
  v_season UUID;
  v_prev   UUID;
BEGIN
  SELECT id INTO v_season FROM leaderboard_seasons
   WHERE year = v_year AND period_index = v_index;
  IF FOUND THEN RETURN v_season; END IF;

  -- The season immediately before this one, for prev_rank_position. Ordering
  -- by (year, period_index) rather than closed_at: a backfilled season would
  -- have a closed_at later than the period it represents.
  SELECT id INTO v_prev FROM leaderboard_seasons
   ORDER BY year DESC, period_index DESC LIMIT 1;

  INSERT INTO leaderboard_seasons (year, period_index, opens_on)
  VALUES (v_year, v_index, leaderboard_period_start(v_year, v_index))
  ON CONFLICT (year, period_index) DO NOTHING
  RETURNING id INTO v_season;

  -- Lost the race to a concurrent reader; theirs is as good as ours.
  IF v_season IS NULL THEN
    SELECT id INTO v_season FROM leaderboard_seasons
     WHERE year = v_year AND period_index = v_index;
    RETURN v_season;
  END IF;

  INSERT INTO leaderboard_standings
    (season_id, board, scope_id, entity_id, rank_position,
     prev_rank_position, consistency, is_ranked,
     programs_held, attendances, active_members)
  SELECT
    v_season, 'circle', NULL, s.circle_id,
    RANK() OVER (ORDER BY s.is_ranked DESC, s.score DESC)::int,
    (SELECT ls.rank_position FROM leaderboard_standings ls
      WHERE ls.season_id = v_prev AND ls.board = 'circle'
        AND ls.entity_id = s.circle_id),
    s.consistency,
    s.is_ranked,
    s.programs_held,
    s.attendances,
    (SELECT COUNT(*)::int FROM profiles pr
      WHERE pr.circle_id = s.circle_id AND pr.is_active)
  FROM leaderboard_circle_scores(v_year) s;

  -- 121: this INSERT is the moment a period's circle standings are fixed for
  -- the next ten days — the closest thing this schema has to "a season
  -- closing" — so it is also the moment circle_top3/circle_first are decided.
  PERFORM award_circle_leaderboard_achievements(v_season);

  -- 123: the pocket board, same shape as the circle INSERT above it — same
  -- RANK() OVER (ORDER BY is_ranked DESC, score DESC), same
  -- prev_rank_position lookup against the previous season, same
  -- scope_id = NULL. No pocket-achievement award call is added here: none
  -- exists yet, and inventing one is out of scope for this file.
  INSERT INTO leaderboard_standings
    (season_id, board, scope_id, entity_id, rank_position,
     prev_rank_position, consistency, is_ranked,
     programs_held, attendances, active_members)
  SELECT
    v_season, 'pocket', NULL, s.pocket_id,
    RANK() OVER (ORDER BY s.is_ranked DESC, s.score DESC)::int,
    (SELECT ls.rank_position FROM leaderboard_standings ls
      WHERE ls.season_id = v_prev AND ls.board = 'pocket'
        AND ls.entity_id = s.pocket_id),
    s.consistency,
    s.is_ranked,
    s.programs_held,
    s.attendances,
    (SELECT COUNT(*)::int FROM org_members om
      WHERE om.pocket_id = s.pocket_id
        AND om.member_type = 'pocket' AND om.is_active)
  FROM leaderboard_pocket_scores(v_year) s;

  RETURN v_season;
END;
$function$;

CREATE OR REPLACE FUNCTION public.leaderboard_circle_scores(p_year integer)
 RETURNS TABLE(circle_id uuid, score numeric, consistency numeric, effective_members numeric, programs_held integer, attendances integer, is_ranked boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
 SET "TimeZone" TO 'UTC'
AS $function$
  WITH active_circles AS (
    -- A soft-deleted circle must not score or rank (`set_circle_active()`,
    -- 99b_soft_delete.sql). Filtered once, here, so every CTE below sources
    -- this instead of `circles` directly — a deactivated circle is invisible
    -- to the whole computation, not filtered out of a result afterwards.
    SELECT id FROM circles WHERE is_active
  ),
  held AS (
    SELECT c.id AS cid,
           (SELECT COUNT(*) FROM programs p
             WHERE p.circle_id = c.id
               AND EXTRACT(YEAR FROM p.held_on) = p_year)::int AS n
    FROM active_circles c
  ),
  att AS (
    SELECT c.id AS cid,
           (SELECT COUNT(*) FROM attendance_records ar
              JOIN programs p ON p.id = ar.program_id
             WHERE p.circle_id = c.id
               AND EXTRACT(YEAR FROM p.held_on) = p_year
               AND ar.entity_type = 'profile')::int AS n
    FROM active_circles c
  ),
  eff AS (
    SELECT c.id AS cid,
           COALESCE(SUM(
             (SELECT COUNT(*) FROM programs p
               WHERE p.circle_id = c.id
                 AND EXTRACT(YEAR FROM p.held_on) = p_year
                 -- 120: span starts at `circle_joined_at` (when they joined
                 -- THIS circle — patch 120), not `created_at` (when the
                 -- ACCOUNT was created). Someone who registered in January
                 -- and joined in October must only be charged from October;
                 -- `created_at` alone charged them the whole year and
                 -- systematically depressed every circle that recruits
                 -- existing app users. COALESCE keeps a profile with no join
                 -- date (pre-120 direct placements the backfill could not
                 -- date any better than `created_at`) scoring rather than
                 -- vanishing — do not "simplify" this back to bare
                 -- `pr.created_at`.
                 AND p.held_on >= COALESCE(pr.circle_joined_at, pr.created_at)::date
                 AND p.held_on <= COALESCE(pr.deactivated_at::date, CURRENT_DATE)
             )::numeric
           ), 0) AS raw,
           -- RULING (task 4): the size floor below counts ACTIVE members only.
           -- This headcount is deliberately a different population from
           -- `raw` above — `raw` sums pro-rata over EVERY profile the circle
           -- ever had, active or not, because a departure must not erase
           -- opportunities already missed. This headcount answers a
           -- different question — is there a real circle to rank right now —
           -- so it counts only who is still here.
           COUNT(pr.id) FILTER (WHERE pr.is_active)::int AS headcount
    FROM active_circles c
    LEFT JOIN profiles pr ON pr.circle_id = c.id
    GROUP BY c.id
  ),
  cons AS (
    SELECT c.id AS cid,
           COALESCE(
             COUNT(pr.id) FILTER (WHERE COALESCE(e.streak, 0) >= 3)::numeric
               / NULLIF(COUNT(pr.id), 0), 0) AS rate
    FROM active_circles c
    -- ⚠️ SPAN OVERLAP, NOT is_active, AND NOT ALL-TIME.
    --
    -- is_active alone would hand every In-Charge a one-click score raise:
    -- deactivate your least consistent member and the multiplier rises. That is
    -- the lever the pro-rata divisor was built to remove, coming back through
    -- the multiplier. All-time has no lever but never sheds anyone, because
    -- circle_id survives departure — a member who left years ago would hold
    -- their frozen streak against the circle forever.
    --
    -- Overlapping the scoring year is the same population `eff` already
    -- reasons about: someone deactivated today still counts for the rest of
    -- this year, and the annual reset drops them next year.
    LEFT JOIN profiles pr
           ON pr.circle_id = c.id
          -- 120: same substitution as `eff` above, and for the same reason —
          -- this predicate answers "were they on the roster for any part of
          -- p_year", and that has to be judged from when they joined THIS
          -- circle, not when the account was created. COALESCE again so a
          -- profile with no join date still participates instead of being
          -- silently dropped from the consistency population.
          AND EXTRACT(YEAR FROM COALESCE(pr.circle_joined_at, pr.created_at)) <= p_year
          AND (pr.deactivated_at IS NULL
               OR EXTRACT(YEAR FROM pr.deactivated_at) >= p_year)
    LEFT JOIN member_engagement e
           ON e.entity_type = 'profile' AND e.entity_id = pr.id
    GROUP BY c.id
  )
  SELECT
    h.cid,
    leaderboard_score(a.n, COALESCE(f.raw / NULLIF(h.n, 0), 0), h.n, k.rate),
    ROUND(k.rate, 4),
    ROUND(COALESCE(f.raw / NULLIF(h.n, 0), 0), 4),
    h.n,
    a.n,
    f.headcount >= 3
  FROM held h
  JOIN att  a ON a.cid = h.cid
  JOIN eff  f ON f.cid = h.cid
  JOIN cons k ON k.cid = h.cid;
-- `held_on` is a DATE and timezone-immune, but the active-span columns
-- (`profiles.created_at`, `profiles.deactivated_at`) are TIMESTAMPTZ, and
-- every `::date` cast and `EXTRACT(YEAR FROM ...)` on them resolves against
-- the CALLING SESSION's `TimeZone` GUC, not a fixed one — nothing in
-- pg_db_role_setting or pg_roles.rolconfig pins it. Task 5's snapshot
-- builder runs under pg_cron as `postgres`; client RPCs run through
-- PostgREST. Left unpinned, a member created at 2026-12-31 23:30 UTC falls
-- in 2026 for one caller and 2027 for another, and the same circle scores
-- differently depending on who asked. Pinned here so the function's answer
-- does not depend on who is asking.
$function$;

CREATE OR REPLACE FUNCTION public.leaderboard_circles()
 RETURNS TABLE(rank_position integer, prev_rank_position integer, entity_id uuid, display_name text, avatar_url text, streak integer, consistency numeric, is_ranked boolean, is_mine boolean)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_season UUID;
BEGIN
  -- Resolved in its own statement: `leaderboard_current_season()` WRITES (it
  -- builds the period's snapshot when none exists), and calling it from inside
  -- a WHERE meant the statement could not see its own insert — an empty board
  -- on the very call that healed it. See 118 §6 for the full account.
  v_season := leaderboard_current_season();

  RETURN QUERY
  SELECT
    ls.rank_position,
    ls.prev_rank_position,
    ls.entity_id,
    c.name,
    -- 126: the circle's OWN picture. This used to be a subquery picking the
    -- longest-tenured In-Charge's `avatar_url`, with an ORDER BY to stop the
    -- face flickering between two people who both held the office. That whole
    -- problem is gone: a circle now has a picture that belongs to the circle,
    -- and NULL here means the client draws the circle's monogram.
    c.avatar_url,
    0,
    ls.consistency,
    ls.is_ranked,
    -- COALESCE'd to FALSE: a Guest or a Nazim with no circle_id makes the bare
    -- comparison NULL, not FALSE.
    COALESCE(c.id = (SELECT circle_id FROM profiles WHERE id = auth.uid()), FALSE)
  FROM leaderboard_standings ls
  JOIN circles c ON c.id = ls.entity_id
  WHERE ls.season_id = v_season
    AND ls.board = 'circle'
  ORDER BY ls.is_ranked DESC, ls.rank_position, c.name;
END;
$function$;

CREATE OR REPLACE FUNCTION public.leaderboard_current_season()
 RETURNS uuid
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT leaderboard_build_snapshot();
$function$;

CREATE OR REPLACE FUNCTION public.leaderboard_members()
 RETURNS TABLE(rank_position integer, prev_rank_position integer, entity_id uuid, display_name text, avatar_url text, streak integer, consistency numeric, is_ranked boolean, is_mine boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  WITH me AS (SELECT circle_id FROM profiles WHERE id = auth.uid())
  SELECT
    RANK() OVER (ORDER BY COALESCE(e.streak, 0) DESC)::int,
    NULL::int,
    p.id,
    p.full_name,
    p.avatar_url,
    COALESCE(e.streak, 0)::int,
    0::numeric,
    TRUE,
    p.id = auth.uid()
  FROM profiles p
  LEFT JOIN member_engagement e
         ON e.entity_type = 'profile' AND e.entity_id = p.id
  WHERE p.circle_id = (SELECT circle_id FROM me)
    AND p.circle_id IS NOT NULL
    AND p.is_active
  ORDER BY COALESCE(e.streak, 0) DESC, p.full_name;
$function$;

CREATE OR REPLACE FUNCTION public.leaderboard_period_index(p_day date)
 RETURNS integer
 LANGUAGE sql
 IMMUTABLE
AS $function$
  SELECT ((EXTRACT(DOY FROM p_day)::int - 1) / 10);
$function$;

CREATE OR REPLACE FUNCTION public.leaderboard_period_start(p_year integer, p_index integer)
 RETURNS date
 LANGUAGE plpgsql
 IMMUTABLE
AS $function$
BEGIN
  IF p_index IS NULL OR p_index < 0 OR p_index > 36 THEN
    RAISE EXCEPTION 'leaderboard_period_start: period index % is out of range (valid 0..36)', p_index;
  END IF;
  RETURN make_date(p_year, 1, 1) + (p_index * 10);
END;
$function$;

CREATE OR REPLACE FUNCTION public.leaderboard_pocket_scores(p_year integer)
 RETURNS TABLE(pocket_id uuid, score numeric, consistency numeric, effective_members numeric, programs_held integer, attendances integer, is_ranked boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
 SET "TimeZone" TO 'UTC'
AS $function$
  WITH active_pockets AS (
    -- A soft-deleted pocket (`set_pocket_active()`, 99b_soft_delete.sql)
    -- must not score or rank. Filtered once, here — every CTE below sources
    -- this instead of `pockets` directly.
    SELECT id FROM pockets WHERE is_active
  ),
  held AS (
    SELECT pk.id AS pid,
           (SELECT COUNT(*) FROM programs p
             WHERE p.pocket_id = pk.id
               AND EXTRACT(YEAR FROM p.held_on) = p_year)::int AS n
    FROM active_pockets pk
  ),
  att AS (
    SELECT pk.id AS pid,
           (SELECT COUNT(*) FROM attendance_records ar
              JOIN programs p ON p.id = ar.program_id
             WHERE p.pocket_id = pk.id
               AND EXTRACT(YEAR FROM p.held_on) = p_year
               AND ar.entity_type = 'org_member')::int AS n
    FROM active_pockets pk
  ),
  eff AS (
    SELECT pk.id AS pid,
           COALESCE(SUM(
             (SELECT COUNT(*) FROM programs p
               WHERE p.pocket_id = pk.id
                 AND EXTRACT(YEAR FROM p.held_on) = p_year
                 -- GREATEST(joined_date, created_at): see the file header —
                 -- `joined_date` is editable by the person being ranked,
                 -- `created_at` is pinned (118 §1), so backdating the former
                 -- gains nothing. NULLs in either argument are ignored by
                 -- GREATEST, not propagated, so a NULL joined_date falls
                 -- through to created_at alone.
                 AND p.held_on >= GREATEST(om.joined_date::timestamptz, om.created_at)::date
                 AND p.held_on <= COALESCE(om.deactivated_at::date, CURRENT_DATE)
             )::numeric
           ), 0) AS raw,
           -- Same split as 118's `eff.headcount`: `raw` sums pro-rata over
           -- EVERY org_member this pocket ever had, active or not (a
           -- departure must not erase opportunities already missed); this
           -- headcount answers a different question — is there a real
           -- pocket to rank right now — so it counts only who is still here.
           COUNT(om.id) FILTER (WHERE om.is_active)::int AS headcount
    FROM active_pockets pk
    LEFT JOIN org_members om
           ON om.pocket_id = pk.id AND om.member_type = 'pocket'
    GROUP BY pk.id
  ),
  cons AS (
    SELECT pk.id AS pid,
           COALESCE(
             COUNT(om.id) FILTER (WHERE COALESCE(e.streak, 0) >= 3)::numeric
               / NULLIF(COUNT(om.id), 0), 0) AS rate
    FROM active_pockets pk
    -- ⚠️ SPAN OVERLAP, NOT is_active — identical reasoning to 118's `cons`.
    -- is_active alone would hand a Pocket In-Charge a one-click score raise:
    -- deactivate the least consistent member and the multiplier rises.
    LEFT JOIN org_members om
           ON om.pocket_id = pk.id AND om.member_type = 'pocket'
          AND EXTRACT(YEAR FROM GREATEST(om.joined_date::timestamptz, om.created_at)) <= p_year
          AND (om.deactivated_at IS NULL
               OR EXTRACT(YEAR FROM om.deactivated_at) >= p_year)
    LEFT JOIN member_engagement e
           ON e.entity_type = 'org_member' AND e.entity_id = om.id
    GROUP BY pk.id
  )
  SELECT
    h.pid,
    leaderboard_score(a.n, COALESCE(f.raw / NULLIF(h.n, 0), 0), h.n, k.rate),
    ROUND(k.rate, 4),
    ROUND(COALESCE(f.raw / NULLIF(h.n, 0), 0), 4),
    h.n,
    a.n,
    f.headcount >= 3
  FROM held h
  JOIN att  a ON a.pid = h.pid
  JOIN eff  f ON f.pid = h.pid
  JOIN cons k ON k.pid = h.pid;
-- Pinned for the same reason 118's `leaderboard_circle_scores` pins it: the
-- active-span columns (`org_members.created_at`, `.deactivated_at`) are
-- TIMESTAMPTZ, `joined_date` is cast to TIMESTAMPTZ to compare against them,
-- and every ::date cast / EXTRACT(YEAR FROM ...) resolves against the
-- calling session's TimeZone GUC. A cron build (role postgres) and a
-- PostgREST build (role authenticated) must agree.
$function$;

CREATE OR REPLACE FUNCTION public.leaderboard_pockets()
 RETURNS TABLE(rank_position integer, prev_rank_position integer, entity_id uuid, display_name text, avatar_url text, streak integer, consistency numeric, is_ranked boolean, is_mine boolean)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_season UUID;
BEGIN
  -- Resolved in its own statement — see `leaderboard_circles()` above and
  -- 118 §6 for the empty-board failure this shape exists to prevent.
  v_season := leaderboard_current_season();

  RETURN QUERY
  SELECT
    ls.rank_position,
    ls.prev_rank_position,
    ls.entity_id,
    pk.name,
    -- 126: the pocket's OWN picture, replacing the longest-tenured Pocket
    -- In-Charge's photograph. NULL means the client draws the pocket's
    -- monogram — never a person's face standing in for a pocket.
    pk.avatar_url,
    0,
    ls.consistency,
    ls.is_ranked,
    -- COALESCE'd to FALSE: a Guest or a Nazim with no pocket_id makes the bare
    -- comparison NULL, not FALSE.
    COALESCE(pk.id = (SELECT pocket_id FROM profiles WHERE id = auth.uid()), FALSE)
  FROM leaderboard_standings ls
  JOIN pockets pk ON pk.id = ls.entity_id
  WHERE ls.season_id = v_season
    AND ls.board = 'pocket'
  ORDER BY ls.is_ranked DESC, ls.rank_position, pk.name;
END;
$function$;

CREATE OR REPLACE FUNCTION public.leaderboard_score(p_attendances integer, p_effective_members numeric, p_programs_held integer, p_consistency numeric)
 RETURNS numeric
 LANGUAGE sql
 IMMUTABLE
AS $function$
  SELECT ROUND(
    (COALESCE(p_attendances / NULLIF(p_effective_members, 0), 0) + p_programs_held)
    * COALESCE(p_consistency, 0), 4);
$function$;

CREATE OR REPLACE FUNCTION public.leaderboard_standing_detail(p_board text, p_entity uuid)
 RETURNS TABLE(rank_position integer, programs_held integer, attendances integer, active_members integer, consistency numeric, is_ranked boolean, season_year integer, period_index integer)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
 SET "TimeZone" TO 'UTC'
AS $function$
DECLARE
  v_season UUID;
BEGIN
  -- The member board is live, not sealed — it has no snapshot row to explain,
  -- and a member has no programmes of their own to count. Rejected loudly
  -- rather than returning an empty set, which a caller would read as "this
  -- circle has no data" instead of "you asked the wrong question".
  IF p_board NOT IN ('circle', 'pocket') THEN
    RAISE EXCEPTION 'leaderboard_standing_detail: board must be circle or pocket, got %', p_board
      USING ERRCODE = '22023';
  END IF;

  -- Resolved in its own statement — the same rule `leaderboard_circles()`
  -- documents at length. Ordering by (year, period_index), not closed_at: a
  -- backfilled season carries a closed_at later than the period it represents.
  --
  -- ⚠️ EVERY COLUMN HERE IS ALIAS-QUALIFIED, AND IT HAS TO BE. This
  -- function's RETURNS TABLE declares OUT parameters named `period_index` and
  -- `rank_position`, and inside a plpgsql body those shadow any column of the
  -- same name: the unqualified `ORDER BY year, period_index` this shipped with
  -- failed at runtime with 42702, "column reference period_index is
  -- ambiguous". Nothing in §5 caught it because no check CALLED the function —
  -- see the last check in this file, which now does.
  SELECT se.id INTO v_season FROM leaderboard_seasons se
   ORDER BY se.year DESC, se.period_index DESC LIMIT 1;

  IF v_season IS NULL THEN RETURN; END IF;

  RETURN QUERY
  SELECT
    ls.rank_position,
    ls.programs_held,
    ls.attendances,
    ls.active_members,
    ls.consistency,
    ls.is_ranked,
    se.year,
    se.period_index
  FROM leaderboard_standings ls
  JOIN leaderboard_seasons se ON se.id = ls.season_id
  WHERE ls.season_id = v_season
    AND ls.board = p_board
    AND ls.entity_id = p_entity;
END;
$function$;

CREATE OR REPLACE FUNCTION public.mark_achievements_celebrated(p_ids uuid[])
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  IF auth.uid() IS NULL OR p_ids IS NULL OR array_length(p_ids, 1) IS NULL THEN
    RETURN;
  END IF;

  UPDATE member_achievements
     SET celebrated_at = NOW()
   WHERE entity_type   = 'profile'
     AND entity_id     = auth.uid()
     AND achievement_id = ANY(p_ids)
     AND celebrated_at IS NULL;
END;
$function$;

CREATE OR REPLACE FUNCTION public.may_title_entity(p_entity_type text, p_entity_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT CASE
    WHEN is_nazim() THEN TRUE
    WHEN p_entity_type <> 'org_member' THEN FALSE
    WHEN is_bazm_incharge() THEN EXISTS (
      SELECT 1 FROM org_members m
       WHERE m.id = p_entity_id AND m.member_type = 'pocket')
    WHEN is_circle_incharge() THEN EXISTS (
      SELECT 1 FROM org_members m
       WHERE m.id = p_entity_id
         AND m.member_type = 'circle'
         AND m.circle_id = my_circle_id())
    ELSE FALSE
  END;
$function$;

CREATE OR REPLACE FUNCTION public.month_is_closed(p_month integer, p_year integer)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT EXISTS (SELECT 1 FROM month_closes
                  WHERE month = p_month AND year = p_year);
$function$;

CREATE OR REPLACE FUNCTION public.monthly_report_full(p_year integer, p_month integer)
 RETURNS json
 LANGUAGE plpgsql
AS $function$
DECLARE
  v_opening numeric;
  v_aanat numeric;
  v_fund numeric;
  v_zaati_rufaqa numeric;
  v_zaati_karkunan numeric;
  v_zakat_received numeric;
  v_zakat_submitted numeric;
  v_markaz numeric;
  v_expenses json;
  v_aanat_by_circle json;
  v_special_causes json;
BEGIN
  -- Opening balance is the sum of net flows up to (but not including) this month
  SELECT COALESCE(SUM(net), 0) INTO v_opening
  FROM carry_forward_balance
  WHERE (year < p_year) OR (year = p_year AND month < p_month);

  SELECT COALESCE(SUM(amount), 0) INTO v_aanat
  FROM aanat_collection WHERE year = p_year AND month = p_month;

  SELECT COALESCE(SUM(amount), 0) INTO v_fund
  FROM fund_collection WHERE year = p_year AND month = p_month;

  SELECT COALESCE(SUM(amount), 0) INTO v_zaati_rufaqa
  FROM zaati_aanat_collection z
  JOIN finance_members m ON z.member_id = m.id
  WHERE z.year = p_year AND z.month = p_month AND m.member_type = 'rufaqa';

  SELECT COALESCE(SUM(amount), 0) INTO v_zaati_karkunan
  FROM zaati_aanat_collection z
  JOIN finance_members m ON z.member_id = m.id
  WHERE z.year = p_year AND z.month = p_month AND m.member_type = 'karkunan';

  SELECT 
    COALESCE(SUM(amount) FILTER (WHERE transaction_type = 'received'), 0),
    COALESCE(SUM(amount) FILTER (WHERE transaction_type = 'submitted'), 0)
  INTO v_zakat_received, v_zakat_submitted
  FROM zakat_transactions
  WHERE EXTRACT(YEAR FROM transaction_date) = p_year AND EXTRACT(MONTH FROM transaction_date) = p_month;

  SELECT COALESCE(SUM(amount), 0) INTO v_markaz
  FROM markaz_submissions WHERE year = p_year AND month = p_month;

  SELECT COALESCE(json_agg(row_to_json(e)), '[]'::json) INTO v_expenses
  FROM (
    SELECT category, SUM(amount) as total
    FROM expenses 
    WHERE year = p_year AND month = p_month AND (expense_source <> 'pocket' OR submitted_to_finance = true)
    GROUP BY category
  ) e;

  SELECT COALESCE(json_agg(row_to_json(c)), '[]'::json) INTO v_aanat_by_circle
  FROM (
    SELECT cir.name as circle_name, SUM(ac.amount) as total
    FROM aanat_collection ac
    JOIN finance_muawineen fm ON ac.muawein_id = fm.id
    JOIN circles cir ON fm.circle_id = cir.id
    WHERE ac.year = p_year AND ac.month = p_month
    GROUP BY cir.name
  ) c;

  SELECT COALESCE(json_agg(row_to_json(sc)), '[]'::json) INTO v_special_causes
  FROM (
    SELECT c.name, SUM(scc.amount) as total
    FROM special_cause_collections scc
    JOIN special_causes c ON scc.cause_id = c.id
    WHERE EXTRACT(YEAR FROM scc.collected_on) = p_year AND EXTRACT(MONTH FROM scc.collected_on) = p_month
    GROUP BY c.name
  ) sc;

  RETURN json_build_object(
    'opening_balance', v_opening,
    'total_aanat', v_aanat,
    'total_fund', v_fund,
    'total_zaati_rufaqa', v_zaati_rufaqa,
    'total_zaati_karkunan', v_zaati_karkunan,
    'zakat_received', v_zakat_received,
    'zakat_submitted', v_zakat_submitted,
    'markaz_submitted', v_markaz,
    'expenses_by_category', v_expenses,
    'aanat_by_circle', v_aanat_by_circle,
    'special_causes', v_special_causes
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.my_bazm_id()
 RETURNS uuid
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT bazm_id FROM profiles WHERE id = auth.uid();
$function$;

CREATE OR REPLACE FUNCTION public.my_circle_id()
 RETURNS uuid
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT circle_id FROM profiles WHERE id = auth.uid();
$function$;

CREATE OR REPLACE FUNCTION public.my_pocket_id()
 RETURNS uuid
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT pocket_id FROM profiles WHERE id = auth.uid();
$function$;

CREATE OR REPLACE FUNCTION public.my_prayer_streak()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  WITH complete AS (
    SELECT prayed_on
      FROM prayer_log
     WHERE user_id = auth.uid()
     GROUP BY prayed_on
    HAVING COUNT(*) = 5
  ),
  anchor AS (
    SELECT CASE
             WHEN EXISTS (SELECT 1 FROM complete WHERE prayed_on = CURRENT_DATE)
             THEN CURRENT_DATE ELSE CURRENT_DATE - 1
           END AS day
  ),
  runs AS (
    -- ⚠️ `+`, NOT `-`. Rows are ordered DESCENDING (most recent first), so a
    -- consecutive run needs date and row_number moving in OPPOSITE
    -- directions to cancel out: date falls by 1 each row, row_number rises
    -- by 1, and their SUM is what stays constant across the run. `-` here is
    -- the entire incident this patch exists to fix — see the header before
    -- ever changing this sign back.
    SELECT c.prayed_on,
           c.prayed_on + (ROW_NUMBER() OVER (ORDER BY c.prayed_on DESC))::INT
             AS grp
      FROM complete c, anchor a
     WHERE c.prayed_on <= a.day
  )
  SELECT COALESCE(COUNT(*)::INT, 0)
    FROM runs
   WHERE grp = (SELECT r.grp FROM runs r, anchor a
                 WHERE r.prayed_on = a.day);
$function$;

CREATE OR REPLACE FUNCTION public.nazim_summary()
 RETURNS TABLE(circle_count integer, pocket_count integer, member_count integer, roofka_count integer, programs_this_month integer, expected_rudad integer, filed_rudad integer, finance_balance numeric)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT
    (SELECT COUNT(*)::INT FROM circles      WHERE is_active),
    (SELECT COUNT(*)::INT FROM pockets      WHERE is_active),
    (SELECT COUNT(*)::INT FROM org_members  WHERE is_active),
    (SELECT COUNT(*)::INT FROM profiles     WHERE role = 'roofka' AND is_active),
    (SELECT COUNT(*)::INT FROM programs
      WHERE held_on >= date_trunc('month', CURRENT_DATE)
        AND held_on <  date_trunc('month', CURRENT_DATE) + INTERVAL '1 month'),
    -- One Rudad expected per active circle and per active pocket.
    (SELECT COUNT(*)::INT FROM circles WHERE is_active)
      + (SELECT COUNT(*)::INT FROM pockets WHERE is_active),
    (SELECT COUNT(*)::INT FROM rudad_reports
      WHERE month = EXTRACT(MONTH FROM CURRENT_DATE)::INT
        AND year  = EXTRACT(YEAR  FROM CURRENT_DATE)::INT
        AND status <> 'draft'),
    -- The running balance as of the latest month that has any movement.
    COALESCE((SELECT cumulative_balance FROM carry_forward_balance
               ORDER BY year DESC, month DESC LIMIT 1), 0);
$function$;

CREATE OR REPLACE FUNCTION public.notify_user(p_user_id uuid, p_title text, p_body text, p_type text, p_data jsonb DEFAULT NULL::jsonb)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  INSERT INTO in_app_notifications (user_id, title, body, type, data)
  VALUES (p_user_id, p_title, p_body, p_type, p_data);
$function$;

CREATE OR REPLACE FUNCTION public.pocket_summary()
 RETURNS TABLE(member_count integer, programs_this_month integer, last_program_id uuid, last_program_name text, last_program_on date)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT
    (SELECT COUNT(*)::INT FROM org_members
      WHERE is_active AND pocket_id = my_pocket_id()),
    (SELECT COUNT(*)::INT FROM programs
      WHERE pocket_id = my_pocket_id()
        AND held_on >= date_trunc('month', CURRENT_DATE)
        AND held_on <  date_trunc('month', CURRENT_DATE) + INTERVAL '1 month'),
    p.id, p.name, p.held_on
  FROM (SELECT id, name, held_on FROM programs
         WHERE pocket_id = my_pocket_id()
         ORDER BY held_on DESC LIMIT 1) p
  -- A pocket with no programme yet must still return its counts, so the
  -- single-row join has to survive an empty right side.
  RIGHT JOIN (SELECT 1) AS always ON TRUE;
$function$;

CREATE OR REPLACE FUNCTION public.program_marked_count(p_program_id uuid)
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT COUNT(*)::INT FROM attendance_records WHERE program_id = p_program_id;
$function$;

CREATE OR REPLACE FUNCTION public.promote_user_to_nazim(p_email text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth', 'pg_temp'
AS $function$
DECLARE
  v_user_id  UUID;
  v_name     TEXT;
  v_old_role TEXT;
  v_others   INT;
BEGIN
  -- Lower-cased on both sides: Supabase normalises what it stores, and a
  -- capital letter typed here would otherwise report "not found" for an
  -- account that plainly exists.
  SELECT id INTO v_user_id
    FROM auth.users WHERE lower(email) = lower(p_email);

  IF v_user_id IS NULL THEN
    RETURN 'No account with email ' || p_email ||
           '. They must REGISTER in the app first — this promotes an '
           'existing account, it does not create one.';
  END IF;

  -- An auth user with no profile means handle_new_user() did not fire, which
  -- happens when the trigger was dropped and not restored. Worth saying
  -- plainly rather than failing on a null further down.
  SELECT full_name, role INTO v_name, v_old_role
    FROM profiles WHERE id = v_user_id;

  IF v_name IS NULL THEN
    RETURN 'Account ' || p_email || ' exists but has no profile row. The '
           'on_auth_user_created trigger did not fire. Restore it from '
           '00_schema before continuing.';
  END IF;

  IF v_old_role = 'nazim' THEN
    RETURN v_name || ' (' || p_email || ') is already Nazim. Nothing changed.';
  END IF;

  SELECT COUNT(*) INTO v_others
    FROM profiles WHERE role = 'nazim' AND id <> v_user_id;

  -- ⚠️ WITHOUT THIS THE UPDATE BELOW IS REFUSED. This is the whole reason the
  -- dashboard version never worked. See §2 of the header.
  PERFORM set_config('muqaddim.privileged_op', 'on', true);

  UPDATE profiles SET
    role               = 'nazim',
    department         = 'general',
    is_circle_incharge = FALSE,
    is_bazm_incharge   = FALSE,
    is_pocket_incharge = FALSE,
    circle_id          = NULL,
    pocket_id          = NULL,
    full_name          = COALESCE(NULLIF(full_name, ''), 'Admin Nazim'),
    updated_at         = NOW()
  WHERE id = v_user_id;

  -- `audit_log.actor_id` is NOT NULL and references profiles, and `auth.uid()`
  -- is NULL in the SQL editor — so the only honest actor available is the
  -- person being promoted. `details` records where it came from.
  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id, details)
  VALUES (
    v_user_id, COALESCE(v_name, 'unknown'), 'role_assigned', 'profiles', v_user_id,
    jsonb_build_object(
      'new_role', 'nazim',
      'old_role', v_old_role,
      'method',   'promote_user_to_nazim() — SQL editor, admin tool',
      'note',     'No in-app path exists: assign_role() never writes profiles.role.'
    )
  );

  RETURN v_name || ' (' || p_email || ') is now Nazim.'
         || CASE WHEN v_others > 0
                 THEN ' NOTE: ' || v_others || ' other account(s) also hold '
                      'Nazim. See promote_to_nazim.sql §3 if only one should.'
                 ELSE '' END
         || ' Have them fully close and reopen the app before testing.';
END;
$function$;

CREATE OR REPLACE FUNCTION public.push_notification_to_devices()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_url TEXT;
  v_key TEXT;
BEGIN
  SELECT value INTO v_url FROM app_settings WHERE key = 'push_function_url';
  SELECT value INTO v_key FROM app_settings WHERE key = 'push_function_key';

  -- Not configured yet is an ordinary state, not an error: 127 can be applied
  -- before the Edge Function is deployed, and the app keeps working.
  IF v_url IS NULL OR v_key IS NULL THEN
    RETURN NEW;
  END IF;

  BEGIN
    PERFORM net.http_post(
      url     := v_url,
      headers := jsonb_build_object(
        'Content-Type',  'application/json',
        'Authorization', 'Bearer ' || v_key
      ),
      body    := jsonb_build_object(
        'user_id', NEW.user_id,
        'title',   NEW.title,
        'body',    NEW.body,
        'type',    NEW.type,
        'data',    COALESCE(NEW.data, '{}'::jsonb)
      )
    );
  EXCEPTION WHEN OTHERS THEN
    -- Still swallowed, and still on purpose — see the file header. What
    -- changes in 128 is that §3 now proves the call inside this block
    -- actually runs, so the guard can no longer hide a broken reference.
    RAISE WARNING 'push_notification_to_devices: % (%)', SQLERRM, SQLSTATE;
  END;

  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.rank_counts(p_scope text, p_id uuid)
 RETURNS TABLE(rank text, count integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT om.rank, COUNT(*)::int
    FROM org_members om
   WHERE om.is_active
     AND ((p_scope = 'circle' AND om.circle_id = p_id)
       OR (p_scope = 'pocket' AND om.pocket_id = p_id))
   GROUP BY om.rank;
$function$;

CREATE OR REPLACE FUNCTION public.recalculate_engagement(p_entity_type text, p_entity_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  current_streak INT  := 0;
  max_streak     INT  := 0;
  prev_date      DATE := NULL;
  rec            RECORD;
  v_total        INT;
  v_last         DATE;
  v_scope_circle UUID;
  v_scope_pocket UUID;
  v_held         INT;
  v_attended     INT;
  -- 121: did the most recent attendance follow a real gap (>14 days)? Set
  -- only inside the loop's existing ELSE/EXIT branch, which is reached only
  -- once `prev_date` already holds a more-recent attendance — i.e. this is
  -- never true for someone's very first attendance, only for a return.
  v_gap_return   BOOLEAN := FALSE;
  -- 121: perfect_quarter re-runs perfect_month's held/attended test for each
  -- of the three calendar months ending with the month they most recently
  -- attended in, reusing v_scope_circle/v_scope_pocket below.
  v_q_month      DATE;
  v_q_held       INT;
  v_q_attended   INT;
  v_perfect_q    BOOLEAN := TRUE;
  i              INT;
BEGIN
  FOR rec IN
    SELECT p.held_on
      FROM attendance_records ar
      JOIN programs p ON p.id = ar.program_id
     WHERE ar.entity_type = p_entity_type AND ar.entity_id = p_entity_id
     ORDER BY p.held_on DESC
  LOOP
    IF prev_date IS NULL OR prev_date - rec.held_on <= 14 THEN
      current_streak := current_streak + 1;
      IF current_streak > max_streak THEN max_streak := current_streak; END IF;
    ELSE
      v_gap_return := TRUE;
      EXIT;
    END IF;
    prev_date := rec.held_on;
  END LOOP;

  SELECT COUNT(*), MAX(p.held_on) INTO v_total, v_last
    FROM attendance_records ar
    JOIN programs p ON p.id = ar.program_id
   WHERE ar.entity_type = p_entity_type AND ar.entity_id = p_entity_id;

  INSERT INTO member_engagement (entity_type, entity_id, streak, longest_streak, last_attended)
  VALUES (p_entity_type, p_entity_id, current_streak, max_streak, v_last)
  ON CONFLICT (entity_type, entity_id) DO UPDATE SET
    streak         = EXCLUDED.streak,
    longest_streak = GREATEST(member_engagement.longest_streak, EXCLUDED.longest_streak),
    last_attended  = EXCLUDED.last_attended,
    updated_at     = NOW();

  -- ── Awards ───────────────────────────────────────────────────────────────
  IF v_total >= 1  THEN PERFORM award_achievement(p_entity_type, p_entity_id, 'first_program'); END IF;
  IF max_streak >= 3  THEN PERFORM award_achievement(p_entity_type, p_entity_id, 'streak_3');  END IF;
  IF max_streak >= 10 THEN PERFORM award_achievement(p_entity_type, p_entity_id, 'streak_10'); END IF;
  IF max_streak >= 25 THEN PERFORM award_achievement(p_entity_type, p_entity_id, 'streak_25'); END IF;
  IF max_streak >= 50 THEN PERFORM award_achievement(p_entity_type, p_entity_id, 'streak_50'); END IF;
  -- 121: Hundred Gatherings — one rung past streak_50, same basis (max_streak).
  IF max_streak >= 100 THEN PERFORM award_achievement(p_entity_type, p_entity_id, 'streak_100'); END IF;
  -- 121: Back Again — see v_gap_return above. Awarded off the flag, not a
  -- streak length, because the badge is about the return, not its size.
  IF v_gap_return THEN PERFORM award_achievement(p_entity_type, p_entity_id, 'back_again'); END IF;

  -- Perfect Month: every program HELD IN THEIR OWN SCOPE that month, attended.
  -- Scope matters — a circle member is not absent from a pocket's program, and
  -- counting those would make the badge unearnable.
  IF v_last IS NOT NULL THEN
    IF p_entity_type = 'profile' THEN
      SELECT circle_id INTO v_scope_circle FROM profiles WHERE id = p_entity_id;
    ELSE
      SELECT pocket_id INTO v_scope_pocket FROM org_members WHERE id = p_entity_id;
    END IF;

    SELECT COUNT(*) INTO v_held
      FROM programs p
     WHERE date_trunc('month', p.held_on) = date_trunc('month', v_last)
       AND ((v_scope_circle IS NOT NULL AND p.circle_id = v_scope_circle)
         OR (v_scope_pocket IS NOT NULL AND p.pocket_id = v_scope_pocket));

    SELECT COUNT(*) INTO v_attended
      FROM attendance_records ar
      JOIN programs p ON p.id = ar.program_id
     WHERE ar.entity_type = p_entity_type AND ar.entity_id = p_entity_id
       AND date_trunc('month', p.held_on) = date_trunc('month', v_last)
       AND ((v_scope_circle IS NOT NULL AND p.circle_id = v_scope_circle)
         OR (v_scope_pocket IS NOT NULL AND p.pocket_id = v_scope_pocket));

    -- v_held > 1 deliberately: a month with a single program is not a
    -- "perfect month", it is one program, and first_program already covers it.
    IF v_held > 1 AND v_attended = v_held THEN
      PERFORM award_achievement(p_entity_type, p_entity_id, 'perfect_month');
    END IF;

    -- 121: Perfect Quarter — the same held/attended test, run once for each
    -- of the three calendar months ending with the month of v_last. A month
    -- this scope held nothing at all fails outright (v_q_held = 0), so a
    -- quarter cannot be "perfect" by having two real months and one empty one.
    FOR i IN 0..2 LOOP
      v_q_month := (date_trunc('month', v_last) - (i || ' months')::interval)::date;

      SELECT COUNT(*) INTO v_q_held
        FROM programs p
       WHERE date_trunc('month', p.held_on) = v_q_month
         AND ((v_scope_circle IS NOT NULL AND p.circle_id = v_scope_circle)
           OR (v_scope_pocket IS NOT NULL AND p.pocket_id = v_scope_pocket));

      SELECT COUNT(*) INTO v_q_attended
        FROM attendance_records ar
        JOIN programs p ON p.id = ar.program_id
       WHERE ar.entity_type = p_entity_type AND ar.entity_id = p_entity_id
         AND date_trunc('month', p.held_on) = v_q_month
         AND ((v_scope_circle IS NOT NULL AND p.circle_id = v_scope_circle)
           OR (v_scope_pocket IS NOT NULL AND p.pocket_id = v_scope_pocket));

      IF v_q_held = 0 OR v_q_attended <> v_q_held THEN
        v_perfect_q := FALSE;
      END IF;
    END LOOP;

    IF v_perfect_q THEN
      PERFORM award_achievement(p_entity_type, p_entity_id, 'perfect_quarter');
    END IF;
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION public.recalculate_rudad_streak(p_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_streak INT := 0;
  m INT := EXTRACT(MONTH FROM NOW())::int;
  y INT := EXTRACT(YEAR  FROM NOW())::int;
BEGIN
  LOOP
    m := m - 1;
    IF m = 0 THEN m := 12; y := y - 1; END IF;

    EXIT WHEN NOT EXISTS (
      SELECT 1 FROM rudad_reports
       WHERE submitted_by = p_id AND month = m AND year = y
         AND status = 'submitted' AND NOT is_yearly);

    v_streak := v_streak + 1;
    EXIT WHEN v_streak >= 120;
  END LOOP;

  UPDATE profiles SET rudad_streak = v_streak WHERE id = p_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.redirect_markaz_expense()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  IF LOWER(BTRIM(COALESCE(NEW.category, ''))) <> 'markaz' THEN
    RETURN NEW;
  END IF;

  -- A pocket expense has not reached Finance yet (rule 19), so it is not a
  -- submission to the centre — it is a request for one. Left alone.
  IF NEW.expense_source = 'pocket' AND NOT COALESCE(NEW.submitted_to_finance, FALSE) THEN
    RETURN NEW;
  END IF;

  INSERT INTO markaz_submissions
    (roofka_id, year, month, amount, submitted_on, description)
  VALUES (
    NEW.logged_by,
    COALESCE(NEW.year,  EXTRACT(YEAR  FROM NEW.expense_date)::int),
    COALESCE(NEW.month, EXTRACT(MONTH FROM NEW.expense_date)::int),
    NEW.amount,
    NEW.expense_date,
    NEW.description
  );

  -- Skip the expense row. The money is recorded, once.
  RETURN NULL;
END;
$function$;

CREATE OR REPLACE FUNCTION public.refresh_my_achievements()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  PERFORM award_prayer_achievements();
  PERFORM award_library_achievements();
  -- 121: circle_year has no attendance event to ride on — see the header.
  PERFORM award_circle_year_achievement();
  -- Attendance badges are granted by `recalculate_engagement()` on every
  -- attendance insert, so they are already current and nothing is called here.
END;
$function$;

CREATE OR REPLACE FUNCTION public.register_device(p_token text, p_platform text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'register_device: not signed in' USING ERRCODE = '42501';
  END IF;
  IF p_platform NOT IN ('android', 'ios', 'web') THEN
    RAISE EXCEPTION 'register_device: unknown platform %', p_platform
      USING ERRCODE = '22023';
  END IF;
  IF p_token IS NULL OR length(p_token) < 20 THEN
    -- A short token is a bug in the caller, not a device. Rejected loudly:
    -- a junk row here means a notification that silently goes nowhere.
    RAISE EXCEPTION 'register_device: implausible token' USING ERRCODE = '22023';
  END IF;

  INSERT INTO user_devices (user_id, fcm_token, platform)
  VALUES (auth.uid(), p_token, p_platform)
  ON CONFLICT (fcm_token) DO UPDATE
    SET user_id      = auth.uid(),
        platform     = EXCLUDED.platform,
        last_seen_at = NOW();
END;
$function$;

CREATE OR REPLACE FUNCTION public.reject_join_request(p_request_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_req circle_join_requests%ROWTYPE;
BEGIN
  SELECT * INTO v_req FROM circle_join_requests WHERE id = p_request_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'That join request no longer exists';
  END IF;

  IF NOT (is_nazim()
          OR (is_circle_incharge() AND v_req.circle_id = my_circle_id())) THEN
    RAISE EXCEPTION 'Only that circle''s In-Charge can decide this request';
  END IF;

  -- Undo a previous approval, but ONLY if this circle is where they currently
  -- sit. Blanking `circle_id` unconditionally would evict someone who had since
  -- been placed elsewhere.
  IF v_req.status = 'approved' THEN
    -- ⚠️ NAZIM ONLY — see the file header. This branch is the leaderboard
    -- eviction lever: the only path that can clear a scored member's
    -- `circle_id` and move 118's `eff`/`cons` populations against them
    -- retroactively, for the whole year, while their attendance history stays
    -- in the numerator. It was previously gated the same as the pending-
    -- request branch above — on the very population the score ranks. Spec
    -- D-2a: a Circle In-Charge may only deactivate; deleting a member is a
    -- request to the Nazim, not an action open to whoever is being ranked by
    -- the result.
    IF NOT is_nazim() THEN
      RAISE EXCEPTION 'Only the Nazim can undo an approved placement — a Circle In-Charge may deactivate a member, not evict one (spec D-2a)';
    END IF;

    -- Same guard as §1: clearing `circle_id` is as privileged as setting it.
    PERFORM set_config('muqaddim.privileged_op', 'on', true);

    UPDATE profiles SET circle_id = NULL
     WHERE id = v_req.requester_id AND circle_id = v_req.circle_id;

    PERFORM set_config('muqaddim.privileged_op', 'off', true);

    DELETE FROM org_members
     WHERE profile_id = v_req.requester_id AND circle_id = v_req.circle_id;
  END IF;

  UPDATE circle_join_requests
     SET status = 'rejected', reviewed_by = auth.uid(), reviewed_at = NOW()
   WHERE id = p_request_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.reject_pocket_to_circle(p_request_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE r pocket_to_circle_requests%ROWTYPE;
BEGIN
  SELECT * INTO r FROM pocket_to_circle_requests
   WHERE id = p_request_id FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'No such promotion request';
  END IF;

  IF NOT (is_nazim()
          OR (is_circle_incharge() AND r.to_circle_id = my_circle_id())) THEN
    RAISE EXCEPTION 'Only the receiving Circle In-Charge may decide this request';
  END IF;

  IF r.status <> 'pending' THEN
    RAISE EXCEPTION 'This request was already %', r.status;
  END IF;

  UPDATE pocket_to_circle_requests
     SET status = 'rejected', reviewed_by = auth.uid(), reviewed_at = NOW()
   WHERE id = p_request_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.remind_missing_rudad()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_month INT := EXTRACT(MONTH FROM (date_trunc('month', NOW()) - INTERVAL '1 month'))::int;
  v_year  INT := EXTRACT(YEAR  FROM (date_trunc('month', NOW()) - INTERVAL '1 month'))::int;
  v_sent  INT := 0;
  r       RECORD;
BEGIN
  FOR r IN
    SELECT p.id, p.full_name
      FROM profiles p
     WHERE p.is_active
       AND (p.is_circle_incharge OR p.is_pocket_incharge OR p.is_bazm_incharge)
       AND NOT EXISTS (
         SELECT 1 FROM rudad_reports rr
          WHERE rr.submitted_by = p.id
            AND rr.month = v_month AND rr.year = v_year
            AND rr.status = 'submitted' AND NOT rr.is_yearly)
       AND NOT EXISTS (
         SELECT 1 FROM in_app_notifications n
          WHERE n.user_id = p.id
            AND n.type = 'rudad_reminder'
            AND n.data->>'month' = v_month::text
            AND n.data->>'year'  = v_year::text)
  LOOP
    PERFORM notify_user(
      r.id,
      'Rudad due',
      'Your report for ' || to_char(make_date(v_year, v_month, 1), 'Mon YYYY')
        || ' has not been filed yet.',
      'rudad_reminder',
      jsonb_build_object('month', v_month, 'year', v_year));
    v_sent := v_sent + 1;
  END LOOP;

  RETURN v_sent;
END;
$function$;

CREATE OR REPLACE FUNCTION public.reopen_month(p_year integer, p_month integer, p_reason text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_actor   UUID := auth.uid();
  v_name    TEXT;
  v_closing NUMERIC;
BEGIN
  IF NOT is_nazim() THEN
    RAISE EXCEPTION 'Only the Nazim can reopen a closed month';
  END IF;

  -- A reason is not optional. The audit row is the whole justification for
  -- allowing this at all, and "reopened, no reason given" is not a record.
  IF p_reason IS NULL OR btrim(p_reason) = '' THEN
    RAISE EXCEPTION 'Reopening a month requires a reason';
  END IF;

  SELECT closing_balance INTO v_closing
    FROM month_closes WHERE year = p_year AND month = p_month;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Month %-% is not closed', p_year, p_month;
  END IF;

  DELETE FROM month_closes WHERE year = p_year AND month = p_month;

  SELECT full_name INTO v_name FROM profiles WHERE id = v_actor;
  INSERT INTO audit_log (actor_id, actor_name, action, target_table, details)
  VALUES (v_actor, COALESCE(v_name, 'unknown'), 'month_reopened', 'month_closes',
          jsonb_build_object('year', p_year, 'month', p_month,
                             'previous_closing_balance', v_closing,
                             'reason', btrim(p_reason)));
END;
$function$;

CREATE OR REPLACE FUNCTION public.request_budget_extension(p_scope text, p_scope_id uuid, p_year integer, p_month integer, p_amount numeric, p_reason text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_id      UUID;
  v_current NUMERIC;
  v_who     TEXT;
  v_nazim   UUID;
BEGIN
  IF p_scope = 'bazm' THEN p_scope_id := NULL; END IF;

  -- Only the person who lives inside that ceiling may ask to raise it.
  IF NOT (
       (p_scope = 'circle' AND is_circle_incharge() AND p_scope_id = my_circle_id())
    OR (p_scope = 'pocket' AND is_pocket_incharge() AND p_scope_id = my_pocket_id())
    OR (p_scope = 'pocket' AND is_bazm_incharge())
    OR (p_scope = 'bazm'   AND is_bazm_incharge())
  ) THEN
    RAISE EXCEPTION 'You may not request an extension for that scope';
  END IF;

  IF COALESCE(TRIM(p_reason), '') = '' THEN
    RAISE EXCEPTION 'A reason is required';
  END IF;

  SELECT amount INTO v_current
  FROM budgets
  WHERE scope = p_scope
    AND (scope_id IS NOT DISTINCT FROM p_scope_id)
    AND year = p_year AND month = p_month;

  IF v_current IS NULL THEN
    RAISE EXCEPTION 'No budget is set for that period — there is nothing to extend';
  END IF;

  IF p_amount <= v_current THEN
    RAISE EXCEPTION 'An extension must be larger than the current budget';
  END IF;

  INSERT INTO budget_extension_requests
    (scope, scope_id, year, month, requested_by,
     current_amount, requested_amount, reason)
  VALUES
    (p_scope, p_scope_id, p_year, p_month, auth.uid(),
     v_current, p_amount, p_reason)
  RETURNING id INTO v_id;

  SELECT full_name INTO v_who FROM profiles WHERE id = auth.uid();

  -- Step 1 of the spec's flow: "notification sent to Nazim". Sent to every
  -- Nazim — there is normally one, and addressing the role rather than a
  -- remembered id means a handover cannot silently swallow the request.
  FOR v_nazim IN SELECT id FROM profiles WHERE role = 'nazim' LOOP
    PERFORM notify_user(
      v_nazim,
      'Budget extension requested',
      v_who || ' asks to raise a ' || p_scope || ' budget for ' ||
        p_month || '/' || p_year || '.',
      'budget_extension',
      jsonb_build_object('request_id', v_id));
  END LOOP;

  RETURN v_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.search_borrowers(p_query text)
 RETURNS TABLE(borrower_id uuid, borrower_type text, borrower_name text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT om.id, 'org_member'::text, om.full_name
    FROM org_members om
   WHERE (is_library_roofka() OR is_nazim())
     AND length(btrim(p_query)) >= 2
     AND om.is_active
     AND om.full_name ILIKE '%' || btrim(p_query) || '%'
   ORDER BY om.full_name
   LIMIT 25;
$function$;

CREATE OR REPLACE FUNCTION public.set_bazm_avatar(p_bazm uuid, p_url text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  IF NOT (is_bazm_incharge() AND my_bazm_id() = p_bazm) THEN
    RAISE EXCEPTION 'set_bazm_avatar: only a Bazm''s own In-Charge may set its picture'
      USING ERRCODE = '42501';
  END IF;

  UPDATE bazms SET avatar_url = p_url, updated_at = NOW()
   WHERE id = p_bazm AND is_active;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'set_bazm_avatar: bazm % is not an active bazm', p_bazm
      USING ERRCODE = 'P0002';
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION public.set_budget(p_scope text, p_scope_id uuid, p_year integer, p_month integer, p_amount numeric, p_note text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_id   UUID;
  v_old  NUMERIC;
  v_name TEXT;
BEGIN
  IF NOT is_nazim() THEN
    RAISE EXCEPTION 'Only the Nazim may set a budget';
  END IF;

  -- Normalise before the constraint sees it: a client that sends the bazm
  -- scope with a stray id gets it ignored rather than an error it cannot act
  -- on, and circle/pocket without an id is a genuine caller bug.
  IF p_scope = 'bazm' THEN
    p_scope_id := NULL;
  ELSIF p_scope_id IS NULL THEN
    RAISE EXCEPTION 'A % budget needs a %_id', p_scope, p_scope;
  END IF;

  SELECT amount INTO v_old
  FROM budgets
  WHERE scope = p_scope
    AND (scope_id IS NOT DISTINCT FROM p_scope_id)
    AND year = p_year AND month = p_month;

  -- UPDATE-then-INSERT rather than ON CONFLICT.
  --
  -- The uniqueness here is enforced by two PARTIAL indexes (scope_id is NULL
  -- for bazm), and `ON CONFLICT` can only name a full index or a constraint —
  -- naming the primary key would be useless, because `id` is a fresh UUID on
  -- every call and could never collide. This shape is explicit and correct for
  -- both index shapes.
  UPDATE budgets
     SET amount = p_amount,
         note = COALESCE(p_note, note),
         set_by = auth.uid(),
         updated_at = NOW()
   WHERE scope = p_scope
     AND (scope_id IS NOT DISTINCT FROM p_scope_id)
     AND year = p_year AND month = p_month
  RETURNING id INTO v_id;

  IF v_id IS NULL THEN
    INSERT INTO budgets (scope, scope_id, year, month, amount, set_by, note)
    VALUES (p_scope, p_scope_id, p_year, p_month, p_amount, auth.uid(), p_note)
    RETURNING id INTO v_id;
  END IF;

  SELECT COALESCE(c.name, pk.name, 'Bazm (all pockets)') INTO v_name
  FROM (SELECT 1) x
  LEFT JOIN circles c  ON p_scope = 'circle' AND c.id  = p_scope_id
  LEFT JOIN pockets pk ON p_scope = 'pocket' AND pk.id = p_scope_id;

  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id, details)
  SELECT auth.uid(), p.full_name, 'budget_set', 'budgets', v_id,
         jsonb_build_object(
           'scope', p_scope, 'scope_name', v_name,
           'year', p_year, 'month', p_month,
           'previous_amount', v_old, 'amount', p_amount)
  FROM profiles p WHERE p.id = auth.uid();

  RETURN v_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.set_circle_active(p_circle_id uuid, p_active boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  IF NOT is_nazim() THEN
    RAISE EXCEPTION 'Only the Nazim can retire or restore a circle';
  END IF;

  UPDATE circles SET is_active = p_active, updated_at = NOW()
   WHERE id = p_circle_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'No such circle';
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION public.set_circle_avatar(p_circle uuid, p_url text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  -- Role AND scope. See the header on why the role alone is a hole.
  IF NOT (is_circle_incharge() AND my_circle_id() = p_circle) THEN
    RAISE EXCEPTION 'set_circle_avatar: only a circle''s own In-Charge may set its picture'
      USING ERRCODE = '42501';
  END IF;

  -- A soft-deleted circle is not a circle anyone should be branding.
  UPDATE circles SET avatar_url = p_url
   WHERE id = p_circle AND is_active;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'set_circle_avatar: circle % is not an active circle', p_circle
      USING ERRCODE = 'P0002';
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION public.set_member_rank(p_profile_id uuid, p_rank text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_actor UUID := auth.uid();
  v_name  TEXT;
BEGIN
  IF NOT is_nazim() THEN
    RAISE EXCEPTION 'Only Nazim can change a member rank';
  END IF;

  IF p_rank NOT IN ('roofka', 'member') THEN
    RAISE EXCEPTION 'Rank must be roofka or member (got %)', p_rank;
  END IF;

  IF NOT EXISTS (SELECT 1 FROM profiles WHERE id = p_profile_id) THEN
    RAISE EXCEPTION 'Target profile does not exist';
  END IF;

  -- The Nazim's own rank is not a thing this function touches.
  IF EXISTS (SELECT 1 FROM profiles
              WHERE id = p_profile_id AND role = 'nazim') THEN
    RAISE EXCEPTION 'Cannot change the rank of a Nazim';
  END IF;

  PERFORM set_config('muqaddim.privileged_op', 'on', true);

  IF p_rank = 'member' THEN
    UPDATE profiles SET
      role = 'member',
      is_circle_incharge = FALSE,
      is_bazm_incharge   = FALSE,
      is_pocket_incharge = FALSE,
      department         = 'general',
      handover_until     = NULL
    WHERE id = p_profile_id;
  ELSE
    UPDATE profiles SET role = 'roofka' WHERE id = p_profile_id;
  END IF;

  SELECT full_name INTO v_name FROM profiles WHERE id = v_actor;
  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id, details)
  VALUES (v_actor, COALESCE(v_name, 'unknown'), 'rank_changed', 'profiles',
          p_profile_id, jsonb_build_object('rank', p_rank));
END;
$function$;

CREATE OR REPLACE FUNCTION public.set_pocket_active(p_pocket_id uuid, p_active boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  IF NOT is_nazim() THEN
    RAISE EXCEPTION 'Only the Nazim can retire or restore a pocket';
  END IF;

  UPDATE pockets SET is_active = p_active, updated_at = NOW()
   WHERE id = p_pocket_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'No such pocket';
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION public.set_pocket_avatar(p_pocket uuid, p_url text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  IF NOT (is_pocket_incharge() AND my_pocket_id() = p_pocket) THEN
    RAISE EXCEPTION 'set_pocket_avatar: only a pocket''s own In-Charge may set its picture'
      USING ERRCODE = '42501';
  END IF;

  UPDATE pockets SET avatar_url = p_url
   WHERE id = p_pocket AND is_active;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'set_pocket_avatar: pocket % is not an active pocket', p_pocket
      USING ERRCODE = 'P0002';
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION public.set_profile_active(p_profile_id uuid, p_active boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_actor UUID := auth.uid();
  v_name  TEXT;
BEGIN
  IF NOT is_nazim() THEN
    RAISE EXCEPTION 'Only Nazim can deactivate a profile';
  END IF;

  IF p_profile_id = v_actor THEN
    RAISE EXCEPTION 'You cannot deactivate yourself';
  END IF;

  IF NOT p_active AND EXISTS (
    SELECT 1 FROM profiles WHERE id = p_profile_id AND role = 'nazim'
  ) THEN
    RAISE EXCEPTION 'Cannot deactivate a Nazim';
  END IF;

  PERFORM set_config('muqaddim.privileged_op', 'on', true);
  UPDATE profiles
     SET is_active      = p_active,
         deactivated_at = CASE WHEN p_active THEN NULL ELSE NOW() END
   WHERE id = p_profile_id;

  SELECT full_name INTO v_name FROM profiles WHERE id = v_actor;
  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id, details)
  VALUES (v_actor, COALESCE(v_name, 'unknown'),
          CASE WHEN p_active THEN 'profile_reactivated' ELSE 'profile_deactivated' END,
          'profiles', p_profile_id, jsonb_build_object('is_active', p_active));
END;
$function$;

CREATE OR REPLACE FUNCTION public.special_cause_totals_v()
 RETURNS TABLE(id uuid, name text, total numeric)
 LANGUAGE sql
AS $function$
  SELECT sc.id, sc.name, COALESCE(SUM(scc.amount), 0) as total
  FROM special_causes sc
  LEFT JOIN special_cause_collections scc ON sc.id = scc.cause_id
  GROUP BY sc.id, sc.name;
$function$;

CREATE OR REPLACE FUNCTION public.stamp_org_member_deactivated_at()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN
  IF TG_OP = 'INSERT' THEN
    NEW.created_at     := NOW();
    NEW.deactivated_at := NULL;
    RETURN NEW;
  END IF;

  IF NEW.is_active IS DISTINCT FROM OLD.is_active THEN
    NEW.deactivated_at := CASE WHEN NEW.is_active THEN NULL ELSE NOW() END;
  ELSE
    NEW.deactivated_at := OLD.deactivated_at;
  END IF;

  NEW.created_at := OLD.created_at;

  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.stamp_profile_circle_joined_at()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN
  IF TG_OP = 'INSERT' THEN
    NEW.circle_joined_at := CASE WHEN NEW.circle_id IS NOT NULL THEN NOW() ELSE NULL END;
    RETURN NEW;
  END IF;

  IF NEW.circle_id IS DISTINCT FROM OLD.circle_id THEN
    NEW.circle_joined_at := CASE WHEN NEW.circle_id IS NOT NULL THEN NOW() ELSE NULL END;
  ELSE
    NEW.circle_joined_at := OLD.circle_joined_at;
  END IF;

  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.sweep_acknowledged_rudad()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_deleted INT := 0;
  y         RECORD;
  n         INT;
BEGIN
  FOR y IN
    SELECT id, year, report_type
      FROM rudad_reports
     WHERE is_yearly
       AND nazim_acknowledged
       AND deletion_scheduled_at IS NOT NULL
       AND deletion_scheduled_at <= NOW()
  LOOP
    DELETE FROM rudad_reports
     WHERE NOT is_yearly
       AND year = y.year
       AND report_type = y.report_type;
    GET DIAGNOSTICS n = ROW_COUNT;
    v_deleted := v_deleted + n;

    INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id, details)
    SELECT p.id, p.full_name, 'monthly_rudad_swept', 'rudad_reports', y.id,
           jsonb_build_object('year', y.year, 'report_type', y.report_type,
                              'deleted', n)
      FROM profiles p WHERE p.role = 'nazim' AND p.is_active LIMIT 1;

    -- Clearing the schedule stops the same year being swept again on the next
    -- run, which would produce a stream of audit rows deleting nothing.
    UPDATE rudad_reports SET deletion_scheduled_at = NULL WHERE id = y.id;
  END LOOP;

  RETURN v_deleted;
END;
$function$;

CREATE OR REPLACE FUNCTION public.sync_org_member_scope()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  IF NEW.pocket_id IS DISTINCT FROM OLD.pocket_id
     AND NEW.pocket_id IS NOT NULL THEN
    UPDATE org_members
       SET pocket_id   = NEW.pocket_id,
           circle_id   = NULL,
           member_type = 'pocket'
     WHERE profile_id = NEW.id;

  ELSIF NEW.circle_id IS DISTINCT FROM OLD.circle_id
        AND NEW.circle_id IS NOT NULL THEN
    UPDATE org_members
       SET circle_id   = NEW.circle_id,
           pocket_id   = NULL,
           member_type = 'circle'
     WHERE profile_id = NEW.id;
  END IF;

  -- Deliberately no ELSE. Clearing somebody's scope does NOT strip them from
  -- the roster: attendance and streak history hang off that row, and deleting
  -- it to reflect a null column would erase a year of somebody's record.
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.sync_program_attendance()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_program UUID := COALESCE(NEW.program_id, OLD.program_id);
BEGIN
  UPDATE programs
     SET attendance = program_marked_count(v_program) + COALESCE(guest_count, 0)
   WHERE id = v_program;
  RETURN NULL;
END;
$function$;

CREATE OR REPLACE FUNCTION public.sync_roofka_into_zaati()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  adopted UUID;
BEGIN
  IF NEW.role = 'roofka' AND OLD.role IS DISTINCT FROM 'roofka' THEN
    -- Already linked? Then this is a re-promotion: un-retire and move on.
    UPDATE finance_members
       SET is_active = TRUE,
           name      = NEW.full_name,
           circle_id = NEW.circle_id
     WHERE profile_id = NEW.id
    RETURNING id INTO adopted;

    IF adopted IS NULL THEN
      -- Claim a hand-typed row before making a new one.
      -- ⚠️ ONE ROW, PICKED EXPLICITLY. `RETURNING ... INTO` raises if the
      -- UPDATE touches more than one row, and two unlinked rows may genuinely
      -- carry the same name — different Finance Roufkas, each having typed the
      -- same person in. Claiming the oldest is arbitrary but stable; claiming
      -- both would put one person on the list twice.
      UPDATE finance_members
         SET profile_id = NEW.id,
             is_active  = TRUE,
             circle_id  = COALESCE(circle_id, NEW.circle_id)
       WHERE id = (
         SELECT id FROM finance_members
          WHERE profile_id IS NULL
            AND lower(btrim(name)) = lower(btrim(NEW.full_name))
          ORDER BY created_at
          LIMIT 1
       )
      RETURNING id INTO adopted;
    END IF;

    IF adopted IS NULL THEN
      INSERT INTO finance_members
        (roofka_id, profile_id, name, member_type, circle_id)
      VALUES
        -- `roofka_id` records who the row belongs to and is NOT NULL. For an
        -- automatic row that is the person themselves: nobody entered them,
        -- their promotion did.
        (NEW.id, NEW.id, NEW.full_name, 'rufaqa', NEW.circle_id)
      ON CONFLICT (roofka_id, name) DO UPDATE
        SET profile_id = EXCLUDED.profile_id,
            is_active  = TRUE;
    END IF;

  ELSIF OLD.role = 'roofka' AND NEW.role IS DISTINCT FROM 'roofka' THEN
    UPDATE finance_members
       SET is_active = FALSE
     WHERE profile_id = NEW.id;
  END IF;

  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.trigger_recalculate_engagement()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  PERFORM recalculate_engagement(NEW.entity_type, NEW.entity_id);
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.trigger_rudad_notify()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_target UUID;
  v_who    TEXT;
BEGIN
  IF NEW.status <> 'submitted' THEN RETURN NEW; END IF;
  IF TG_OP = 'UPDATE' AND OLD.status = 'submitted' THEN RETURN NEW; END IF;

  SELECT full_name INTO v_who FROM profiles WHERE id = NEW.submitted_by;

  IF NEW.report_type = 'pocket' THEN
    SELECT id INTO v_target FROM profiles
     WHERE is_bazm_incharge AND is_active LIMIT 1;
  ELSE
    SELECT id INTO v_target FROM profiles
     WHERE role = 'nazim' AND is_active LIMIT 1;
  END IF;

  IF v_target IS NOT NULL AND v_target <> NEW.submitted_by THEN
    PERFORM notify_user(
      v_target,
      'Rudad submitted',
      COALESCE(v_who, 'An in-charge') || ' filed a report for ' ||
        NEW.month || '/' || NEW.year || '.',
      'rudad_submitted',
      jsonb_build_object('report_id', NEW.id, 'report_type', NEW.report_type));
  END IF;

  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.trigger_rudad_streak()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  IF NEW.status = 'submitted' AND NOT NEW.is_yearly THEN
    PERFORM recalculate_rudad_streak(NEW.submitted_by);
  END IF;
  -- 121: badges check on every submission, monthly or yearly.
  IF NEW.status = 'submitted' THEN
    PERFORM award_rudad_achievements(NEW.submitted_by);
  END IF;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.trigger_wall_notify()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_who   TEXT;
  v_where TEXT;
BEGIN
  SELECT full_name INTO v_who FROM profiles WHERE id = NEW.posted_by;

  IF NEW.wall_type = 'circle' THEN
    SELECT name INTO v_where FROM circles WHERE id = NEW.circle_id;
  ELSIF NEW.wall_type = 'pocket' THEN
    SELECT name INTO v_where FROM pockets WHERE id = NEW.pocket_id;
  ELSE
    v_where := 'Jamiyat';
  END IF;

  INSERT INTO in_app_notifications (user_id, title, body, type, data)
  SELECT p.id,
         COALESCE(v_where, 'Your wall'),
         COALESCE(v_who, 'Your In-Charge') ||
           CASE WHEN NEW.asks_rsvp THEN ' is asking: ' ELSE ' posted: ' END ||
           CASE WHEN length(NEW.content) > 90
                THEN left(NEW.content, 90) || '…'
                ELSE NEW.content END,
         CASE WHEN NEW.asks_rsvp THEN 'wall_rsvp' ELSE 'wall_post' END,
         jsonb_build_object('post_id',    NEW.id,
                            'wall_type',  NEW.wall_type,
                            'asks_rsvp',  NEW.asks_rsvp,
                            'program_id', NEW.program_id)
    FROM profiles p
   WHERE p.is_active
     AND p.id <> NEW.posted_by
     AND ((NEW.wall_type = 'circle' AND p.circle_id = NEW.circle_id)
       OR (NEW.wall_type = 'pocket' AND p.pocket_id = NEW.pocket_id)
       -- Matches `wall_select_org` above: telling somebody about a post they
       -- cannot open is worse than not telling them.
       OR (NEW.wall_type = 'org' AND (
             p.role = 'nazim'
             OR p.is_circle_incharge OR p.is_bazm_incharge OR p.is_pocket_incharge
             OR p.department IN ('finance', 'library'))));

  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.unregister_device(p_token text)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  DELETE FROM user_devices WHERE fcm_token = p_token;
$function$;

CREATE OR REPLACE FUNCTION public.unsubmitted_pocket_count(p_year integer, p_month integer)
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT COUNT(*)::int
    FROM expenses
   WHERE expense_source = 'pocket'
     AND NOT submitted_to_finance
     AND year = p_year
     AND month = p_month;
$function$;

CREATE OR REPLACE FUNCTION public.update_updated_at()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN NEW.updated_at = NOW(); RETURN NEW; END;
$function$;

CREATE OR REPLACE FUNCTION public.year_to_date_summary(p_year integer)
 RETURNS json
 LANGUAGE plpgsql
AS $function$
DECLARE
  v_collected numeric;
  v_spent numeric;
  v_markaz numeric;
  v_zakat_out numeric;
BEGIN
  SELECT 
    COALESCE(SUM(total_inflow), 0),
    COALESCE(SUM(total_expenses), 0),
    COALESCE(SUM(total_markaz), 0),
    COALESCE(SUM(total_zakat_submitted), 0)
  INTO v_collected, v_spent, v_markaz, v_zakat_out
  FROM finance_monthly_summary 
  WHERE year = p_year;
  
  RETURN json_build_object('collected', v_collected, 'spent', v_spent, 'markaz', v_markaz, 'zakat_out', v_zakat_out);
END;
$function$;

CREATE OR REPLACE FUNCTION public.zakat_balance_for_year(p_year integer)
 RETURNS json
 LANGUAGE plpgsql
AS $function$
DECLARE
  v_received numeric;
  v_submitted numeric;
BEGIN
  SELECT 
    COALESCE(SUM(amount) FILTER (WHERE transaction_type = 'received'), 0),
    COALESCE(SUM(amount) FILTER (WHERE transaction_type = 'submitted'), 0)
  INTO v_received, v_submitted
  FROM zakat_transactions
  WHERE EXTRACT(YEAR FROM transaction_date) = p_year;
  
  RETURN json_build_object('received', v_received, 'submitted', v_submitted);
END;
$function$;


-- =========================================================================
-- §6 VIEWS
-- Every one is security_invoker where it was created that way — a view that
-- runs as its owner would hand every caller the owner's visibility, which is
-- exactly what RLS is for.
-- =========================================================================

CREATE OR REPLACE VIEW public.aanat_circle_totals WITH (security_invoker = true) AS
 SELECT ac.year,
    ac.month,
    c.id AS circle_id,
    c.name AS circle_name,
    sum(ac.amount) AS total
   FROM aanat_collection ac
     JOIN finance_muawineen m ON m.id = ac.muawein_id
     JOIN circles c ON c.id = m.circle_id
  GROUP BY ac.year, ac.month, c.id, c.name;

CREATE OR REPLACE VIEW public.aanat_collection_rate WITH (security_invoker = true) AS
 WITH periods AS (
         SELECT DISTINCT aanat_collection.year,
            aanat_collection.month
           FROM aanat_collection
        )
 SELECT p.year,
    p.month,
    (( SELECT count(*) AS count
           FROM finance_muawineen m
          WHERE m.is_active AND (m.type = ANY (ARRAY['aanat'::text, 'both'::text]))))::integer AS total_muawineen,
    count(DISTINCT ac.muawein_id) FILTER (WHERE ac.amount > 0::numeric)::integer AS contributed,
    round(count(DISTINCT ac.muawein_id) FILTER (WHERE ac.amount > 0::numeric)::numeric / NULLIF(( SELECT count(*) AS count
           FROM finance_muawineen m
          WHERE m.is_active AND (m.type = ANY (ARRAY['aanat'::text, 'both'::text]))), 0)::numeric * 100::numeric, 1) AS collection_rate_pct
   FROM periods p
     LEFT JOIN aanat_collection ac ON ac.year = p.year AND ac.month = p.month
  GROUP BY p.year, p.month;

CREATE OR REPLACE VIEW public.books_availability WITH (security_invoker = true) AS
 SELECT b.id,
    b.title,
    b.author,
    b.total_copies,
    b.description,
    b.cover_url,
    b.format,
    b.pdf_url,
    b.created_at,
    b.updated_at,
    count(bl.id) FILTER (WHERE NOT bl.is_returned)::integer AS copies_on_loan,
        CASE
            WHEN b.format = 'pdf'::text THEN b.total_copies::bigint
            ELSE b.total_copies - count(bl.id) FILTER (WHERE NOT bl.is_returned)
        END::integer AS copies_available
   FROM books b
     LEFT JOIN book_loans bl ON bl.book_id = b.id
  GROUP BY b.id;

CREATE OR REPLACE VIEW public.budget_status WITH (security_invoker = true) AS
 WITH spend AS (
         SELECT
                CASE
                    WHEN expenses.expense_source = 'circle'::text THEN 'circle'::text
                    WHEN expenses.expense_source = 'pocket'::text THEN 'pocket'::text
                    WHEN expenses.expense_source = 'bazm'::text THEN 'bazm'::text
                    ELSE NULL::text
                END AS scope,
                CASE
                    WHEN expenses.expense_source = 'circle'::text THEN expenses.circle_id
                    WHEN expenses.expense_source = 'pocket'::text THEN expenses.pocket_id
                    ELSE NULL::uuid
                END AS scope_id,
            expenses.year,
            expenses.month,
            sum(expenses.amount) AS spent,
            count(*) AS entries
           FROM expenses
          WHERE expenses.expense_source = ANY (ARRAY['circle'::text, 'pocket'::text, 'bazm'::text])
          GROUP BY (
                CASE
                    WHEN expenses.expense_source = 'circle'::text THEN 'circle'::text
                    WHEN expenses.expense_source = 'pocket'::text THEN 'pocket'::text
                    WHEN expenses.expense_source = 'bazm'::text THEN 'bazm'::text
                    ELSE NULL::text
                END), (
                CASE
                    WHEN expenses.expense_source = 'circle'::text THEN expenses.circle_id
                    WHEN expenses.expense_source = 'pocket'::text THEN expenses.pocket_id
                    ELSE NULL::uuid
                END), expenses.year, expenses.month
        )
 SELECT b.id,
    b.scope,
    b.scope_id,
    b.year,
    b.month,
    b.amount AS budget,
    COALESCE(s.spent, 0::numeric) AS spent,
    b.amount - COALESCE(s.spent, 0::numeric) AS remaining,
    COALESCE(s.entries, 0::bigint) AS entries,
        CASE
            WHEN b.amount > 0::numeric THEN round(COALESCE(s.spent, 0::numeric) / b.amount * 100::numeric)::integer
            WHEN COALESCE(s.spent, 0::numeric) > 0::numeric THEN 100
            ELSE 0
        END AS used_pct,
    COALESCE(s.spent, 0::numeric) > b.amount AS is_over,
    b.note,
    b.set_by,
    b.updated_at,
    COALESCE(c.name, p.name, 'Bazm (all pockets)'::text) AS scope_name
   FROM budgets b
     LEFT JOIN spend s ON s.scope = b.scope AND s.year = b.year AND s.month = b.month AND NOT s.scope_id IS DISTINCT FROM b.scope_id
     LEFT JOIN circles c ON b.scope = 'circle'::text AND c.id = b.scope_id
     LEFT JOIN pockets p ON b.scope = 'pocket'::text AND p.id = b.scope_id;

CREATE OR REPLACE VIEW public.carry_forward_balance WITH (security_invoker = true) AS
 WITH flows AS (
         SELECT aanat_collection.year,
            aanat_collection.month,
            aanat_collection.amount AS net
           FROM aanat_collection
        UNION ALL
         SELECT fund_collection.year,
            fund_collection.month,
            fund_collection.amount
           FROM fund_collection
        UNION ALL
         SELECT zaati_aanat_collection.year,
            zaati_aanat_collection.month,
            zaati_aanat_collection.amount
           FROM zaati_aanat_collection
        UNION ALL
         SELECT EXTRACT(year FROM zakat_transactions.transaction_date)::integer AS "extract",
            EXTRACT(month FROM zakat_transactions.transaction_date)::integer AS "extract",
                CASE
                    WHEN zakat_transactions.transaction_type = 'received'::text THEN zakat_transactions.amount
                    ELSE - zakat_transactions.amount
                END AS "case"
           FROM zakat_transactions
        UNION ALL
         SELECT expenses.year,
            expenses.month,
            - expenses.amount
           FROM expenses
          WHERE expenses.expense_source <> 'pocket'::text OR expenses.submitted_to_finance
        UNION ALL
         SELECT markaz_submissions.year,
            markaz_submissions.month,
            - markaz_submissions.amount
           FROM markaz_submissions
        UNION ALL
         SELECT opening_balances.year,
            1,
            opening_balances.amount
           FROM opening_balances
        ), monthly AS (
         SELECT flows.year,
            flows.month,
            sum(flows.net) AS net
           FROM flows
          GROUP BY flows.year, flows.month
        )
 SELECT year,
    month,
    net,
    sum(net) OVER (ORDER BY year, month ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS cumulative_balance
   FROM monthly;

CREATE OR REPLACE VIEW public.circle_ledger WITH (security_invoker = true) AS
 WITH flows AS (
         SELECT m.circle_id,
            ac.year,
            ac.month,
            'aanat'::text AS bucket,
            ac.amount
           FROM aanat_collection ac
             JOIN finance_muawineen m ON m.id = ac.muawein_id
        UNION ALL
         SELECT fm.circle_id,
            z.year,
            z.month,
            'zaati'::text,
            z.amount
           FROM zaati_aanat_collection z
             JOIN finance_members fm ON fm.id = z.member_id
        UNION ALL
         SELECT f_1.circle_id,
            f_1.year,
            f_1.month,
            'fund'::text,
            f_1.amount
           FROM fund_collection f_1
        UNION ALL
         SELECT NULL::uuid AS uuid,
            EXTRACT(year FROM zt.transaction_date)::integer AS "extract",
            EXTRACT(month FROM zt.transaction_date)::integer AS "extract",
            'zakat_in'::text,
            zt.amount
           FROM zakat_transactions zt
          WHERE zt.transaction_type = 'received'::text
        UNION ALL
         SELECT e.circle_id,
            e.year,
            e.month,
            'expense'::text,
            - e.amount
           FROM expenses e
          WHERE e.expense_source = 'circle'::text
        UNION ALL
         SELECT p.circle_id,
            e.year,
            e.month,
            'expense'::text,
            - e.amount
           FROM expenses e
             LEFT JOIN pockets p ON p.id = e.pocket_id
          WHERE e.expense_source = 'pocket'::text AND e.submitted_to_finance
        UNION ALL
         SELECT NULL::uuid AS uuid,
            e.year,
            e.month,
            'expense'::text,
            - e.amount
           FROM expenses e
          WHERE e.expense_source = ANY (ARRAY['bazm'::text, 'nazim'::text, 'finance_direct'::text])
        UNION ALL
         SELECT NULL::uuid AS uuid,
            EXTRACT(year FROM zt.transaction_date)::integer AS "extract",
            EXTRACT(month FROM zt.transaction_date)::integer AS "extract",
            'zakat_out'::text,
            - zt.amount
           FROM zakat_transactions zt
          WHERE zt.transaction_type = 'submitted'::text
        UNION ALL
         SELECT NULL::uuid AS uuid,
            ms.year,
            ms.month,
            'markaz'::text,
            - ms.amount
           FROM markaz_submissions ms
        )
 SELECT f.year,
    f.month,
    f.circle_id,
    c.name AS circle_name,
    COALESCE(sum(f.amount) FILTER (WHERE f.bucket = 'aanat'::text), 0::numeric) AS in_aanat,
    COALESCE(sum(f.amount) FILTER (WHERE f.bucket = 'zaati'::text), 0::numeric) AS in_zaati,
    COALESCE(sum(f.amount) FILTER (WHERE f.bucket = 'fund'::text), 0::numeric) AS in_fund,
    COALESCE(sum(f.amount) FILTER (WHERE f.bucket = 'zakat_in'::text), 0::numeric) AS in_zakat,
    COALESCE(sum(f.amount) FILTER (WHERE f.amount > 0::numeric), 0::numeric) AS total_in,
    COALESCE(abs(sum(f.amount) FILTER (WHERE f.bucket = 'expense'::text)), 0::numeric) AS out_expenses,
    COALESCE(abs(sum(f.amount) FILTER (WHERE f.bucket = 'zakat_out'::text)), 0::numeric) AS out_zakat,
    COALESCE(abs(sum(f.amount) FILTER (WHERE f.bucket = 'markaz'::text)), 0::numeric) AS out_markaz,
    COALESCE(abs(sum(f.amount) FILTER (WHERE f.amount < 0::numeric)), 0::numeric) AS total_out,
    COALESCE(sum(f.amount), 0::numeric) AS net
   FROM flows f
     LEFT JOIN circles c ON c.id = f.circle_id
  GROUP BY f.year, f.month, f.circle_id, c.name;

CREATE OR REPLACE VIEW public.expense_category_totals WITH (security_invoker = true) AS
 SELECT year,
    month,
    category,
    sum(amount) AS total
   FROM ( SELECT e.year,
            e.month,
            COALESCE(e.category, 'Uncategorised'::text) AS category,
            e.amount
           FROM expenses e
          WHERE NOT e.is_split AND (e.expense_source <> 'pocket'::text OR e.submitted_to_finance)
        UNION ALL
         SELECT e.year,
            e.month,
            s.category,
            s.amount
           FROM expense_splits s
             JOIN expenses e ON e.id = s.expense_id
          WHERE e.is_split AND (e.expense_source <> 'pocket'::text OR e.submitted_to_finance)) parts
  GROUP BY year, month, category;

CREATE OR REPLACE VIEW public.expense_summary WITH (security_invoker = true) AS
 SELECT expense_source,
    circle_id,
    pocket_id,
    sum(amount) AS total_amount,
    count(*) AS total_records
   FROM expenses
  GROUP BY expense_source, circle_id, pocket_id;

CREATE OR REPLACE VIEW public.finance_health_score WITH (security_invoker = true) AS
 WITH now_m AS (
         SELECT EXTRACT(year FROM now())::integer AS y,
            EXTRACT(month FROM now())::integer AS m,
            EXTRACT(year FROM date_trunc('month'::text, now()) - '1 mon'::interval)::integer AS py,
            EXTRACT(month FROM date_trunc('month'::text, now()) - '1 mon'::interval)::integer AS pm
        )
 SELECT
        CASE
            WHEN (EXISTS ( SELECT 1
               FROM markaz_submissions ms,
                now_m
              WHERE ms.month = now_m.m AND ms.year = now_m.y)) THEN 30
            ELSE 0
        END +
        CASE
            WHEN (( SELECT COALESCE(sum(zakat_transactions.amount), 0::numeric) AS "coalesce"
               FROM zakat_transactions
              WHERE zakat_transactions.transaction_type = 'received'::text AND EXTRACT(year FROM zakat_transactions.transaction_date) = (( SELECT now_m.y
                       FROM now_m))::numeric)) = (( SELECT COALESCE(sum(zakat_transactions.amount), 0::numeric) AS "coalesce"
               FROM zakat_transactions
              WHERE zakat_transactions.transaction_type = 'submitted'::text AND EXTRACT(year FROM zakat_transactions.transaction_date) = (( SELECT now_m.y
                       FROM now_m))::numeric)) THEN 30
            ELSE 0
        END +
        CASE
            WHEN (EXISTS ( SELECT 1
               FROM aanat_collection ac,
                now_m
              WHERE ac.month = now_m.m AND ac.year = now_m.y AND ac.amount > 0::numeric)) THEN 20
            ELSE 0
        END +
        CASE
            WHEN (EXISTS ( SELECT 1
               FROM month_closes mc,
                now_m
              WHERE mc.month = now_m.pm AND mc.year = now_m.py)) THEN 20
            ELSE 0
        END AS health_score;

CREATE OR REPLACE VIEW public.finance_monthly_summary WITH (security_invoker = true) AS
 WITH parts AS (
         SELECT aanat_collection.year,
            aanat_collection.month,
            'aanat'::text AS bucket,
            aanat_collection.amount
           FROM aanat_collection
        UNION ALL
         SELECT fund_collection.year,
            fund_collection.month,
            'fund'::text,
            fund_collection.amount
           FROM fund_collection
        UNION ALL
         SELECT zaati_aanat_collection.year,
            zaati_aanat_collection.month,
            'zaati_aanat'::text,
            zaati_aanat_collection.amount
           FROM zaati_aanat_collection
        UNION ALL
         SELECT EXTRACT(year FROM zakat_transactions.transaction_date)::integer AS "extract",
            EXTRACT(month FROM zakat_transactions.transaction_date)::integer AS "extract",
            'zakat_received'::text,
            zakat_transactions.amount
           FROM zakat_transactions
          WHERE zakat_transactions.transaction_type = 'received'::text
        UNION ALL
         SELECT EXTRACT(year FROM zakat_transactions.transaction_date)::integer AS "extract",
            EXTRACT(month FROM zakat_transactions.transaction_date)::integer AS "extract",
            'zakat_submitted'::text,
            zakat_transactions.amount
           FROM zakat_transactions
          WHERE zakat_transactions.transaction_type = 'submitted'::text
        UNION ALL
         SELECT expenses.year,
            expenses.month,
            'expenses'::text,
            expenses.amount
           FROM expenses
          WHERE expenses.expense_source <> 'pocket'::text OR expenses.submitted_to_finance
        UNION ALL
         SELECT markaz_submissions.year,
            markaz_submissions.month,
            'markaz'::text,
            markaz_submissions.amount
           FROM markaz_submissions
        )
 SELECT year,
    month,
    COALESCE(sum(amount) FILTER (WHERE bucket = 'aanat'::text), 0::numeric) AS total_aanat,
    COALESCE(sum(amount) FILTER (WHERE bucket = 'fund'::text), 0::numeric) AS total_fund,
    COALESCE(sum(amount) FILTER (WHERE bucket = 'zaati_aanat'::text), 0::numeric) AS total_zaati_aanat,
    COALESCE(sum(amount) FILTER (WHERE bucket = 'zakat_received'::text), 0::numeric) AS total_zakat_received,
    COALESCE(sum(amount) FILTER (WHERE bucket = 'expenses'::text), 0::numeric) AS total_expenses,
    COALESCE(sum(amount) FILTER (WHERE bucket = 'zakat_submitted'::text), 0::numeric) AS total_zakat_submitted,
    COALESCE(sum(amount) FILTER (WHERE bucket = 'markaz'::text), 0::numeric) AS total_markaz,
    COALESCE(sum(amount) FILTER (WHERE bucket = ANY (ARRAY['aanat'::text, 'fund'::text, 'zaati_aanat'::text, 'zakat_received'::text])), 0::numeric) AS total_inflow,
    COALESCE(sum(amount) FILTER (WHERE bucket = ANY (ARRAY['expenses'::text, 'zakat_submitted'::text, 'markaz'::text])), 0::numeric) AS total_outflow
   FROM parts
  GROUP BY year, month;

CREATE OR REPLACE VIEW public.library_summary WITH (security_invoker = true) AS
 SELECT (( SELECT count(*) AS count
           FROM books))::integer AS titles,
    (( SELECT COALESCE(sum(books.total_copies), 0::bigint) AS "coalesce"
           FROM books
          WHERE books.format = 'physical'::text))::integer AS total_copies,
    (( SELECT count(*) AS count
           FROM book_loans
          WHERE NOT book_loans.is_returned))::integer AS on_loan,
    (( SELECT count(*) AS count
           FROM book_loans
          WHERE book_loans.is_returned))::integer AS returned,
    (( SELECT count(*) AS count
           FROM book_loans))::integer AS total_loans,
    (( SELECT COALESCE(sum(books_availability.copies_available), 0::bigint) AS "coalesce"
           FROM books_availability
          WHERE books_availability.format = 'physical'::text))::integer AS available,
    (( SELECT count(*) AS count
           FROM book_loans
          WHERE NOT book_loans.is_returned AND book_loans.due_date IS NOT NULL AND book_loans.due_date < CURRENT_DATE))::integer AS overdue;

CREATE OR REPLACE VIEW public.monthly_donation_summary WITH (security_invoker = true) AS
 SELECT dt.name AS donation_type,
    date_trunc('month'::text, d.donated_at::timestamp with time zone) AS month,
    d.logged_by,
    sum(d.amount) AS total_amount,
    count(d.id) AS entry_count
   FROM donations d
     JOIN donation_types dt ON dt.id = d.donation_type_id
  GROUP BY dt.name, (date_trunc('month'::text, d.donated_at::timestamp with time zone)), d.logged_by;

CREATE OR REPLACE VIEW public.org_members_view WITH (security_invoker = true) AS
 SELECT om.id,
    om.profile_id,
    om.member_type,
    om.rank,
    om.circle_id,
    om.pocket_id,
    COALESCE(pr.full_name, om.full_name) AS full_name,
    COALESCE(pr.phone, om.phone) AS phone,
    om.address,
    om.dormant_email,
    om.joined_date,
    om.is_active,
    om.notes,
    om.created_at,
    om.updated_at,
    COALESCE(me.streak, 0) AS streak,
    COALESCE(me.longest_streak, 0) AS longest_streak,
    me.last_attended
   FROM org_members om
     LEFT JOIN profiles pr ON pr.id = om.profile_id
     LEFT JOIN member_engagement me ON me.entity_type = 'org_member'::text AND me.entity_id = om.id;

CREATE OR REPLACE VIEW public.pockets_view WITH (security_invoker = true) AS
 SELECT p.id,
    p.circle_id,
    c.name AS circle_name,
    p.name,
    p.description,
    p.is_active,
    p.created_at,
    p.updated_at,
    (( SELECT count(*) AS count
           FROM org_members om
          WHERE om.pocket_id = p.id AND om.member_type = 'pocket'::text AND om.is_active))::integer AS member_count,
    p.avatar_url
   FROM pockets p
     JOIN circles c ON c.id = p.circle_id;

CREATE OR REPLACE VIEW public.program_rsvps WITH (security_invoker = true) AS
 SELECT w.program_id,
    r.user_id,
    r.response,
    p.full_name
   FROM wall_posts w
     JOIN wall_post_responses r ON r.post_id = w.id
     JOIN profiles p ON p.id = r.user_id
  WHERE w.program_id IS NOT NULL;

CREATE OR REPLACE VIEW public.rudad_summary WITH (security_invoker = true) AS
 SELECT rr.id,
    rr.report_type,
    rr.month,
    rr.year,
    rr.status,
    rr.submitted_at,
    p.full_name AS submitted_by_name,
    c.name AS circle_name,
    pk.name AS pocket_name,
    count(prog.id) AS program_count,
    COALESCE(sum(prog.attendance), 0::bigint) AS total_attendance
   FROM rudad_reports rr
     JOIN profiles p ON p.id = rr.submitted_by
     LEFT JOIN circles c ON c.id = rr.circle_id
     LEFT JOIN pockets pk ON pk.id = rr.pocket_id
     LEFT JOIN programs prog ON prog.rudad_id = rr.id
  GROUP BY rr.id, p.full_name, c.name, pk.name;

CREATE OR REPLACE VIEW public.wall_callback_requests WITH (security_invoker = true) AS
 SELECT r.post_id,
    w.content AS post_content,
    w.wall_type,
    w.circle_id,
    w.pocket_id,
    w.program_id,
    r.user_id,
    p.full_name,
    p.phone,
    r.created_at,
    r.updated_at
   FROM wall_post_responses r
     JOIN wall_posts w ON w.id = r.post_id
     JOIN profiles p ON p.id = r.user_id
  WHERE r.response = 'call_me'::text;

CREATE OR REPLACE VIEW public.wall_rsvp_counts WITH (security_invoker = true) AS
 SELECT post_id,
    count(*) FILTER (WHERE response = 'yes'::text) AS yes_count,
    count(*) FILTER (WHERE response = 'late'::text) AS late_count,
    count(*) FILTER (WHERE response = 'maybe'::text) AS maybe_count,
    count(*) FILTER (WHERE response = 'no'::text) AS no_count,
    count(*) FILTER (WHERE response = 'call_me'::text) AS call_me_count,
    count(*) FILTER (WHERE response = ANY (ARRAY['yes'::text, 'late'::text])) AS expected_count,
    count(*) AS total_count
   FROM wall_post_responses r
  GROUP BY post_id;


-- =========================================================================
-- §7 TRIGGERS
-- =========================================================================

DROP TRIGGER IF EXISTS guard_closed_month ON public.aanat_collection;
CREATE TRIGGER guard_closed_month BEFORE INSERT OR DELETE OR UPDATE ON public.aanat_collection FOR EACH ROW EXECUTE FUNCTION guard_closed_month();
DROP TRIGGER IF EXISTS after_attendance_insert ON public.attendance_records;
CREATE TRIGGER after_attendance_insert AFTER INSERT ON public.attendance_records FOR EACH ROW EXECUTE FUNCTION trigger_recalculate_engagement();
DROP TRIGGER IF EXISTS attendance_syncs_program ON public.attendance_records;
CREATE TRIGGER attendance_syncs_program AFTER INSERT OR DELETE ON public.attendance_records FOR EACH ROW EXECUTE FUNCTION sync_program_attendance();
DROP TRIGGER IF EXISTS audit_log_append_only ON public.audit_log;
CREATE TRIGGER audit_log_append_only BEFORE DELETE OR UPDATE ON public.audit_log FOR EACH ROW EXECUTE FUNCTION guard_audit_append_only();
DROP TRIGGER IF EXISTS book_loans_updated_at ON public.book_loans;
CREATE TRIGGER book_loans_updated_at BEFORE UPDATE ON public.book_loans FOR EACH ROW EXECUTE FUNCTION update_updated_at();
DROP TRIGGER IF EXISTS books_updated_at ON public.books;
CREATE TRIGGER books_updated_at BEFORE UPDATE ON public.books FOR EACH ROW EXECUTE FUNCTION update_updated_at();
DROP TRIGGER IF EXISTS circles_updated_at ON public.circles;
CREATE TRIGGER circles_updated_at BEFORE UPDATE ON public.circles FOR EACH ROW EXECUTE FUNCTION update_updated_at();
DROP TRIGGER IF EXISTS donations_updated_at ON public.donations;
CREATE TRIGGER donations_updated_at BEFORE UPDATE ON public.donations FOR EACH ROW EXECUTE FUNCTION update_updated_at();
DROP TRIGGER IF EXISTS expenses_period ON public.expenses;
CREATE TRIGGER expenses_period BEFORE INSERT OR UPDATE ON public.expenses FOR EACH ROW EXECUTE FUNCTION expenses_fill_period();
DROP TRIGGER IF EXISTS expenses_redirect_markaz ON public.expenses;
CREATE TRIGGER expenses_redirect_markaz BEFORE INSERT ON public.expenses FOR EACH ROW EXECUTE FUNCTION redirect_markaz_expense();
DROP TRIGGER IF EXISTS expenses_updated_at ON public.expenses;
CREATE TRIGGER expenses_updated_at BEFORE UPDATE ON public.expenses FOR EACH ROW EXECUTE FUNCTION update_updated_at();
DROP TRIGGER IF EXISTS guard_closed_month ON public.expenses;
CREATE TRIGGER guard_closed_month BEFORE INSERT OR DELETE OR UPDATE ON public.expenses FOR EACH ROW EXECUTE FUNCTION guard_closed_month();
DROP TRIGGER IF EXISTS guard_closed_month ON public.fund_collection;
CREATE TRIGGER guard_closed_month BEFORE INSERT OR DELETE OR UPDATE ON public.fund_collection FOR EACH ROW EXECUTE FUNCTION guard_closed_month();
DROP TRIGGER IF EXISTS trg_push_notification ON public.in_app_notifications;
CREATE TRIGGER trg_push_notification AFTER INSERT ON public.in_app_notifications FOR EACH ROW EXECUTE FUNCTION push_notification_to_devices();
DROP TRIGGER IF EXISTS incharge_notes_updated_at ON public.incharge_notes;
CREATE TRIGGER incharge_notes_updated_at BEFORE UPDATE ON public.incharge_notes FOR EACH ROW EXECUTE FUNCTION update_updated_at();
DROP TRIGGER IF EXISTS guard_closed_month ON public.markaz_submissions;
CREATE TRIGGER guard_closed_month BEFORE INSERT OR DELETE OR UPDATE ON public.markaz_submissions FOR EACH ROW EXECUTE FUNCTION guard_closed_month();
DROP TRIGGER IF EXISTS engagement_updated_at ON public.member_engagement;
CREATE TRIGGER engagement_updated_at BEFORE UPDATE ON public.member_engagement FOR EACH ROW EXECUTE FUNCTION update_updated_at();
DROP TRIGGER IF EXISTS org_members_stamp_deactivated_at ON public.org_members;
CREATE TRIGGER org_members_stamp_deactivated_at BEFORE INSERT OR UPDATE ON public.org_members FOR EACH ROW EXECUTE FUNCTION stamp_org_member_deactivated_at();
DROP TRIGGER IF EXISTS org_members_updated_at ON public.org_members;
CREATE TRIGGER org_members_updated_at BEFORE UPDATE ON public.org_members FOR EACH ROW EXECUTE FUNCTION update_updated_at();
DROP TRIGGER IF EXISTS pockets_updated_at ON public.pockets;
CREATE TRIGGER pockets_updated_at BEFORE UPDATE ON public.pockets FOR EACH ROW EXECUTE FUNCTION update_updated_at();
DROP TRIGGER IF EXISTS profiles_guard_privileges ON public.profiles;
CREATE TRIGGER profiles_guard_privileges BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION guard_profile_privileges();
DROP TRIGGER IF EXISTS profiles_stamp_circle_joined_at ON public.profiles;
CREATE TRIGGER profiles_stamp_circle_joined_at BEFORE INSERT OR UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION stamp_profile_circle_joined_at();
DROP TRIGGER IF EXISTS profiles_sync_org_member_scope ON public.profiles;
CREATE TRIGGER profiles_sync_org_member_scope AFTER UPDATE OF circle_id, pocket_id ON public.profiles FOR EACH ROW EXECUTE FUNCTION sync_org_member_scope();
DROP TRIGGER IF EXISTS profiles_updated_at ON public.profiles;
CREATE TRIGGER profiles_updated_at BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION update_updated_at();
DROP TRIGGER IF EXISTS trg_sync_roofka_into_zaati ON public.profiles;
CREATE TRIGGER trg_sync_roofka_into_zaati AFTER UPDATE OF role ON public.profiles FOR EACH ROW EXECUTE FUNCTION sync_roofka_into_zaati();
DROP TRIGGER IF EXISTS programs_award_convener ON public.programs;
CREATE TRIGGER programs_award_convener AFTER INSERT ON public.programs FOR EACH ROW EXECUTE FUNCTION award_convener_achievements();
DROP TRIGGER IF EXISTS programs_force_attendance ON public.programs;
CREATE TRIGGER programs_force_attendance BEFORE INSERT OR UPDATE ON public.programs FOR EACH ROW EXECUTE FUNCTION force_program_attendance();
DROP TRIGGER IF EXISTS rudad_notify_after_submit ON public.rudad_reports;
CREATE TRIGGER rudad_notify_after_submit AFTER INSERT OR UPDATE OF status ON public.rudad_reports FOR EACH ROW EXECUTE FUNCTION trigger_rudad_notify();
DROP TRIGGER IF EXISTS rudad_streak_after_write ON public.rudad_reports;
CREATE TRIGGER rudad_streak_after_write AFTER INSERT OR UPDATE OF status ON public.rudad_reports FOR EACH ROW EXECUTE FUNCTION trigger_rudad_streak();
DROP TRIGGER IF EXISTS rudad_updated_at ON public.rudad_reports;
CREATE TRIGGER rudad_updated_at BEFORE UPDATE ON public.rudad_reports FOR EACH ROW EXECUTE FUNCTION update_updated_at();
DROP TRIGGER IF EXISTS tasks_updated_at ON public.tasks;
CREATE TRIGGER tasks_updated_at BEFORE UPDATE ON public.tasks FOR EACH ROW EXECUTE FUNCTION update_updated_at();
DROP TRIGGER IF EXISTS wall_post_responses_award_rsvp ON public.wall_post_responses;
CREATE TRIGGER wall_post_responses_award_rsvp AFTER INSERT ON public.wall_post_responses FOR EACH ROW EXECUTE FUNCTION award_rsvp_achievements();
DROP TRIGGER IF EXISTS wall_post_responses_updated_at ON public.wall_post_responses;
CREATE TRIGGER wall_post_responses_updated_at BEFORE UPDATE ON public.wall_post_responses FOR EACH ROW EXECUTE FUNCTION update_updated_at();
DROP TRIGGER IF EXISTS wall_posts_notify ON public.wall_posts;
CREATE TRIGGER wall_posts_notify AFTER INSERT ON public.wall_posts FOR EACH ROW EXECUTE FUNCTION trigger_wall_notify();
DROP TRIGGER IF EXISTS wall_posts_updated_at ON public.wall_posts;
CREATE TRIGGER wall_posts_updated_at BEFORE UPDATE ON public.wall_posts FOR EACH ROW EXECUTE FUNCTION update_updated_at();
DROP TRIGGER IF EXISTS guard_closed_month ON public.zaati_aanat_collection;
CREATE TRIGGER guard_closed_month BEFORE INSERT OR DELETE OR UPDATE ON public.zaati_aanat_collection FOR EACH ROW EXECUTE FUNCTION guard_closed_month();
DROP TRIGGER IF EXISTS guard_closed_month ON public.zakat_transactions;
CREATE TRIGGER guard_closed_month BEFORE INSERT OR DELETE OR UPDATE ON public.zakat_transactions FOR EACH ROW EXECUTE FUNCTION guard_closed_month();

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION handle_new_user();

-- =========================================================================
-- §8 ROW LEVEL SECURITY, POLICIES AND GRANTS
-- ⚠️ RLS ENABLED WITH NO POLICY IS DENY-ALL, NOT OPEN. Two tables in this
-- schema are deliberately in that state (app_settings, and weekly_challenges
-- which nothing uses yet). Every other enabled table has policies below.
-- 
-- ⚠️ TRUNCATE IS NOT FILTERED BY RLS. Postgres grants the full ACL to anon and
-- authenticated on a new table, so the REVOKEs below are load-bearing, not
-- tidiness (bugv2.md, SQL-05).
-- =========================================================================

ALTER TABLE public.aanat_collection ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.achievements ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.announcements ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.app_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.attendance_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_log ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.bazms ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.book_loans ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.book_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.books ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.budget_extension_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.budgets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ceremonial_titles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.circle_join_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.circles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.donation_types ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.donations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.expense_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.expense_splits ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.expenses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.finance_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.finance_muawineen ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fund_collection ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.in_app_notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.incharge_notes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.leaderboard_seasons ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.leaderboard_standings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.markaz_submissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.member_achievements ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.member_engagement ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.member_title_assignments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.month_closes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.nazim_nudges ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.opening_balances ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.org_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.org_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.pocket_to_circle_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.pockets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.prayer_log ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.programs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.rudad_reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.special_cause_collections ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.special_causes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_devices ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.wall_post_responses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.wall_posts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.weekly_challenges ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.zaati_aanat_collection ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.zakat_transactions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "aanat_collection_read" ON public.aanat_collection;
CREATE POLICY "aanat_collection_read" ON public.aanat_collection FOR SELECT TO public
  USING ((is_finance_roofka() OR is_nazim()));
DROP POLICY IF EXISTS "aanat_collection_write" ON public.aanat_collection;
CREATE POLICY "aanat_collection_write" ON public.aanat_collection FOR ALL TO public
  USING (is_finance_roofka())
  WITH CHECK (is_finance_roofka());
DROP POLICY IF EXISTS "achievements_select" ON public.achievements;
CREATE POLICY "achievements_select" ON public.achievements FOR SELECT TO public
  USING ((auth.uid() IS NOT NULL));
DROP POLICY IF EXISTS "ann_select_targeted" ON public.announcements;
CREATE POLICY "ann_select_targeted" ON public.announcements FOR SELECT TO public
  USING (((auth.uid() IS NOT NULL) AND is_active AND (is_nazim() OR (target = 'all'::text) OR ((target = 'circle'::text) AND (target_id = my_circle_id())) OR ((target = 'pocket'::text) AND (target_id = my_pocket_id())) OR ((target = 'roofka_only'::text) AND (is_circle_incharge() OR is_bazm_incharge() OR is_pocket_incharge() OR is_finance_roofka() OR is_library_roofka())))));
DROP POLICY IF EXISTS "ann_write_nazim" ON public.announcements;
CREATE POLICY "ann_write_nazim" ON public.announcements FOR ALL TO public
  USING (is_nazim())
  WITH CHECK ((is_nazim() AND (posted_by = auth.uid())));
DROP POLICY IF EXISTS "att_delete_scoped" ON public.attendance_records;
CREATE POLICY "att_delete_scoped" ON public.attendance_records FOR DELETE TO public
  USING (can_write_program(program_id));
DROP POLICY IF EXISTS "att_insert_scoped" ON public.attendance_records;
CREATE POLICY "att_insert_scoped" ON public.attendance_records FOR INSERT TO public
  WITH CHECK (((marked_by = auth.uid()) AND can_write_program(program_id)));
DROP POLICY IF EXISTS "att_select_scoped" ON public.attendance_records;
CREATE POLICY "att_select_scoped" ON public.attendance_records FOR SELECT TO public
  USING ((is_nazim() OR ((entity_type = 'profile'::text) AND (entity_id = auth.uid())) OR can_write_program(program_id)));
DROP POLICY IF EXISTS "att_update_scoped" ON public.attendance_records;
CREATE POLICY "att_update_scoped" ON public.attendance_records FOR UPDATE TO public
  USING (can_write_program(program_id))
  WITH CHECK (can_write_program(program_id));
DROP POLICY IF EXISTS "audit_insert_auth" ON public.audit_log;
CREATE POLICY "audit_insert_auth" ON public.audit_log FOR INSERT TO public
  WITH CHECK ((actor_id = auth.uid()));
DROP POLICY IF EXISTS "audit_select_nazim" ON public.audit_log;
CREATE POLICY "audit_select_nazim" ON public.audit_log FOR SELECT TO public
  USING (is_nazim());
DROP POLICY IF EXISTS "bazms_delete_nazim" ON public.bazms;
CREATE POLICY "bazms_delete_nazim" ON public.bazms FOR DELETE TO public
  USING (is_nazim());
DROP POLICY IF EXISTS "bazms_insert_nazim" ON public.bazms;
CREATE POLICY "bazms_insert_nazim" ON public.bazms FOR INSERT TO public
  WITH CHECK (is_nazim());
DROP POLICY IF EXISTS "bazms_select_all" ON public.bazms;
CREATE POLICY "bazms_select_all" ON public.bazms FOR SELECT TO public
  USING ((auth.uid() IS NOT NULL));
DROP POLICY IF EXISTS "bazms_update_nazim" ON public.bazms;
CREATE POLICY "bazms_update_nazim" ON public.bazms FOR UPDATE TO public
  USING (is_nazim());
DROP POLICY IF EXISTS "loans_delete" ON public.book_loans;
CREATE POLICY "loans_delete" ON public.book_loans FOR DELETE TO public
  USING (is_nazim());
DROP POLICY IF EXISTS "loans_insert" ON public.book_loans;
CREATE POLICY "loans_insert" ON public.book_loans FOR INSERT TO public
  WITH CHECK ((is_library_roofka() AND (issued_by = auth.uid())));
DROP POLICY IF EXISTS "loans_select" ON public.book_loans;
CREATE POLICY "loans_select" ON public.book_loans FOR SELECT TO public
  USING ((is_library_roofka() OR is_nazim()));
DROP POLICY IF EXISTS "loans_update" ON public.book_loans;
CREATE POLICY "loans_update" ON public.book_loans FOR UPDATE TO public
  USING ((is_library_roofka() OR is_nazim()))
  WITH CHECK ((is_library_roofka() OR is_nazim()));
DROP POLICY IF EXISTS "book_requests_insert_own" ON public.book_requests;
CREATE POLICY "book_requests_insert_own" ON public.book_requests FOR INSERT TO public
  WITH CHECK (((requester_id = auth.uid()) AND (status = 'pending'::text)));
DROP POLICY IF EXISTS "book_requests_select_lib" ON public.book_requests;
CREATE POLICY "book_requests_select_lib" ON public.book_requests FOR SELECT TO public
  USING ((is_library_roofka() OR is_nazim()));
DROP POLICY IF EXISTS "book_requests_select_own" ON public.book_requests;
CREATE POLICY "book_requests_select_own" ON public.book_requests FOR SELECT TO public
  USING ((requester_id = auth.uid()));
DROP POLICY IF EXISTS "book_requests_update_lib" ON public.book_requests;
CREATE POLICY "book_requests_update_lib" ON public.book_requests FOR UPDATE TO public
  USING ((is_library_roofka() OR is_nazim()))
  WITH CHECK ((is_library_roofka() OR is_nazim()));
DROP POLICY IF EXISTS "book_requests_update_own" ON public.book_requests;
CREATE POLICY "book_requests_update_own" ON public.book_requests FOR UPDATE TO public
  USING (((requester_id = auth.uid()) AND (status = 'pending'::text)))
  WITH CHECK (((requester_id = auth.uid()) AND (status = 'withdrawn'::text)));
DROP POLICY IF EXISTS "books_delete_lib" ON public.books;
CREATE POLICY "books_delete_lib" ON public.books FOR DELETE TO public
  USING ((is_library_roofka() OR is_nazim()));
DROP POLICY IF EXISTS "books_insert_lib" ON public.books;
CREATE POLICY "books_insert_lib" ON public.books FOR INSERT TO public
  WITH CHECK ((is_library_roofka() OR is_nazim()));
DROP POLICY IF EXISTS "books_select_all" ON public.books;
CREATE POLICY "books_select_all" ON public.books FOR SELECT TO public
  USING ((auth.uid() IS NOT NULL));
DROP POLICY IF EXISTS "books_update_lib" ON public.books;
CREATE POLICY "books_update_lib" ON public.books FOR UPDATE TO public
  USING ((is_library_roofka() OR is_nazim()))
  WITH CHECK ((is_library_roofka() OR is_nazim()));
DROP POLICY IF EXISTS "ber_select" ON public.budget_extension_requests;
CREATE POLICY "ber_select" ON public.budget_extension_requests FOR SELECT TO public
  USING ((is_nazim() OR is_finance_roofka() OR (requested_by = auth.uid())));
DROP POLICY IF EXISTS "budget_select" ON public.budgets;
CREATE POLICY "budget_select" ON public.budgets FOR SELECT TO public
  USING ((is_nazim() OR is_finance_roofka() OR ((scope = 'circle'::text) AND is_circle_incharge() AND (scope_id = my_circle_id())) OR ((scope = 'pocket'::text) AND is_pocket_incharge() AND (scope_id = my_pocket_id())) OR ((scope = 'pocket'::text) AND bazm_owns_pocket(scope_id)) OR ((scope = 'bazm'::text) AND is_bazm_incharge() AND (scope_id = my_bazm_id()))));
DROP POLICY IF EXISTS "titles_select" ON public.ceremonial_titles;
CREATE POLICY "titles_select" ON public.ceremonial_titles FOR SELECT TO public
  USING ((auth.uid() IS NOT NULL));
DROP POLICY IF EXISTS "titles_write" ON public.ceremonial_titles;
CREATE POLICY "titles_write" ON public.ceremonial_titles FOR ALL TO public
  USING (is_nazim())
  WITH CHECK (is_nazim());
DROP POLICY IF EXISTS "cjr_insert_own" ON public.circle_join_requests;
CREATE POLICY "cjr_insert_own" ON public.circle_join_requests FOR INSERT TO public
  WITH CHECK ((requester_id = auth.uid()));
DROP POLICY IF EXISTS "cjr_select_circle_ic" ON public.circle_join_requests;
CREATE POLICY "cjr_select_circle_ic" ON public.circle_join_requests FOR SELECT TO public
  USING ((is_circle_incharge() AND (circle_id = my_circle_id())));
DROP POLICY IF EXISTS "cjr_select_own" ON public.circle_join_requests;
CREATE POLICY "cjr_select_own" ON public.circle_join_requests FOR SELECT TO public
  USING ((requester_id = auth.uid()));
DROP POLICY IF EXISTS "cjr_update_circle_ic" ON public.circle_join_requests;
CREATE POLICY "cjr_update_circle_ic" ON public.circle_join_requests FOR UPDATE TO public
  USING ((is_circle_incharge() AND (circle_id = my_circle_id())));
DROP POLICY IF EXISTS "circles_delete_nazim" ON public.circles;
CREATE POLICY "circles_delete_nazim" ON public.circles FOR DELETE TO public
  USING (is_nazim());
DROP POLICY IF EXISTS "circles_insert_nazim" ON public.circles;
CREATE POLICY "circles_insert_nazim" ON public.circles FOR INSERT TO public
  WITH CHECK (is_nazim());
DROP POLICY IF EXISTS "circles_select_all" ON public.circles;
CREATE POLICY "circles_select_all" ON public.circles FOR SELECT TO public
  USING ((auth.uid() IS NOT NULL));
DROP POLICY IF EXISTS "circles_update_nazim" ON public.circles;
CREATE POLICY "circles_update_nazim" ON public.circles FOR UPDATE TO public
  USING (is_nazim());
DROP POLICY IF EXISTS "dtype_select_all" ON public.donation_types;
CREATE POLICY "dtype_select_all" ON public.donation_types FOR SELECT TO public
  USING ((auth.uid() IS NOT NULL));
DROP POLICY IF EXISTS "dtype_update_nazim" ON public.donation_types;
CREATE POLICY "dtype_update_nazim" ON public.donation_types FOR UPDATE TO public
  USING (is_nazim());
DROP POLICY IF EXISTS "dtype_write_nazim" ON public.donation_types;
CREATE POLICY "dtype_write_nazim" ON public.donation_types FOR INSERT TO public
  WITH CHECK (is_nazim());
DROP POLICY IF EXISTS "don_delete_nazim" ON public.donations;
CREATE POLICY "don_delete_nazim" ON public.donations FOR DELETE TO public
  USING (is_nazim());
DROP POLICY IF EXISTS "don_insert_finance" ON public.donations;
CREATE POLICY "don_insert_finance" ON public.donations FOR INSERT TO public
  WITH CHECK ((is_finance_roofka() AND (logged_by = auth.uid())));
DROP POLICY IF EXISTS "don_select_finance" ON public.donations;
CREATE POLICY "don_select_finance" ON public.donations FOR SELECT TO public
  USING (is_finance_roofka());
DROP POLICY IF EXISTS "don_select_nazim" ON public.donations;
CREATE POLICY "don_select_nazim" ON public.donations FOR SELECT TO public
  USING (is_nazim());
DROP POLICY IF EXISTS "don_update_finance" ON public.donations;
CREATE POLICY "don_update_finance" ON public.donations FOR UPDATE TO public
  USING (is_finance_roofka())
  WITH CHECK (is_finance_roofka());
DROP POLICY IF EXISTS "expense_categories_read" ON public.expense_categories;
CREATE POLICY "expense_categories_read" ON public.expense_categories FOR SELECT TO public
  USING ((auth.uid() IS NOT NULL));
DROP POLICY IF EXISTS "expense_categories_write" ON public.expense_categories;
CREATE POLICY "expense_categories_write" ON public.expense_categories FOR ALL TO public
  USING (is_nazim())
  WITH CHECK (is_nazim());
DROP POLICY IF EXISTS "expense_splits_read" ON public.expense_splits;
CREATE POLICY "expense_splits_read" ON public.expense_splits FOR SELECT TO public
  USING ((EXISTS ( SELECT 1
   FROM expenses e
  WHERE (e.id = expense_splits.expense_id))));
DROP POLICY IF EXISTS "expense_splits_write" ON public.expense_splits;
CREATE POLICY "expense_splits_write" ON public.expense_splits FOR ALL TO public
  USING ((EXISTS ( SELECT 1
   FROM expenses e
  WHERE ((e.id = expense_splits.expense_id) AND (is_nazim() OR is_finance_roofka() OR (e.logged_by = auth.uid()))))))
  WITH CHECK ((EXISTS ( SELECT 1
   FROM expenses e
  WHERE ((e.id = expense_splits.expense_id) AND (is_nazim() OR is_finance_roofka() OR (e.logged_by = auth.uid()))))));
DROP POLICY IF EXISTS "exp_delete_scoped" ON public.expenses;
CREATE POLICY "exp_delete_scoped" ON public.expenses FOR DELETE TO public
  USING ((is_nazim() OR (is_finance_roofka() AND (expense_source = 'finance_direct'::text) AND (logged_by = auth.uid())) OR ((logged_by = auth.uid()) AND (NOT submitted_to_finance))));
DROP POLICY IF EXISTS "exp_insert" ON public.expenses;
CREATE POLICY "exp_insert" ON public.expenses FOR INSERT TO public
  WITH CHECK (((logged_by = auth.uid()) AND (is_nazim() OR (is_circle_incharge() AND (expense_source = 'circle'::text) AND (circle_id = my_circle_id())) OR (is_pocket_incharge() AND (expense_source = 'pocket'::text) AND (pocket_id = my_pocket_id())) OR ((expense_source = 'pocket'::text) AND bazm_owns_pocket(pocket_id)) OR ((expense_source = 'bazm'::text) AND is_bazm_incharge() AND (bazm_id = my_bazm_id())) OR (is_finance_roofka() AND (expense_source = 'finance_direct'::text)))));
DROP POLICY IF EXISTS "exp_select_bazm" ON public.expenses;
CREATE POLICY "exp_select_bazm" ON public.expenses FOR SELECT TO public
  USING ((((expense_source = 'pocket'::text) AND bazm_owns_pocket(pocket_id)) OR ((expense_source = 'bazm'::text) AND is_bazm_incharge() AND (bazm_id = my_bazm_id()))));
DROP POLICY IF EXISTS "exp_select_circle_own" ON public.expenses;
CREATE POLICY "exp_select_circle_own" ON public.expenses FOR SELECT TO public
  USING ((is_circle_incharge() AND (expense_source = 'circle'::text) AND (logged_by = auth.uid())));
DROP POLICY IF EXISTS "exp_select_finance" ON public.expenses;
CREATE POLICY "exp_select_finance" ON public.expenses FOR SELECT TO public
  USING ((is_finance_roofka() AND ((expense_source <> 'pocket'::text) OR submitted_to_finance)));
DROP POLICY IF EXISTS "exp_select_nazim" ON public.expenses;
CREATE POLICY "exp_select_nazim" ON public.expenses FOR SELECT TO public
  USING (is_nazim());
DROP POLICY IF EXISTS "exp_select_pocket_own" ON public.expenses;
CREATE POLICY "exp_select_pocket_own" ON public.expenses FOR SELECT TO public
  USING ((is_pocket_incharge() AND (expense_source = 'pocket'::text) AND (logged_by = auth.uid())));
DROP POLICY IF EXISTS "exp_update_scoped" ON public.expenses;
CREATE POLICY "exp_update_scoped" ON public.expenses FOR UPDATE TO public
  USING ((is_nazim() OR ((expense_source = 'pocket'::text) AND bazm_owns_pocket(pocket_id)) OR ((expense_source = 'bazm'::text) AND is_bazm_incharge() AND (bazm_id = my_bazm_id())) OR (is_finance_roofka() AND ((expense_source <> 'pocket'::text) OR submitted_to_finance)) OR ((logged_by = auth.uid()) AND (NOT submitted_to_finance))))
  WITH CHECK ((is_nazim() OR ((expense_source = 'pocket'::text) AND bazm_owns_pocket(pocket_id)) OR ((expense_source = 'bazm'::text) AND is_bazm_incharge() AND (bazm_id = my_bazm_id())) OR (is_finance_roofka() AND ((expense_source <> 'pocket'::text) OR submitted_to_finance)) OR ((logged_by = auth.uid()) AND (NOT submitted_to_finance))));
DROP POLICY IF EXISTS "finance_members_read" ON public.finance_members;
CREATE POLICY "finance_members_read" ON public.finance_members FOR SELECT TO public
  USING ((is_finance_roofka() OR is_nazim()));
DROP POLICY IF EXISTS "finance_members_write" ON public.finance_members;
CREATE POLICY "finance_members_write" ON public.finance_members FOR ALL TO public
  USING (is_finance_roofka())
  WITH CHECK (is_finance_roofka());
DROP POLICY IF EXISTS "finance_muawineen_read" ON public.finance_muawineen;
CREATE POLICY "finance_muawineen_read" ON public.finance_muawineen FOR SELECT TO public
  USING ((is_finance_roofka() OR is_nazim()));
DROP POLICY IF EXISTS "finance_muawineen_write" ON public.finance_muawineen;
CREATE POLICY "finance_muawineen_write" ON public.finance_muawineen FOR ALL TO public
  USING (is_finance_roofka())
  WITH CHECK (is_finance_roofka());
DROP POLICY IF EXISTS "fund_collection_read" ON public.fund_collection;
CREATE POLICY "fund_collection_read" ON public.fund_collection FOR SELECT TO public
  USING ((is_finance_roofka() OR is_nazim()));
DROP POLICY IF EXISTS "fund_collection_write" ON public.fund_collection;
CREATE POLICY "fund_collection_write" ON public.fund_collection FOR ALL TO public
  USING (is_finance_roofka())
  WITH CHECK (is_finance_roofka());
DROP POLICY IF EXISTS "notif_select_own" ON public.in_app_notifications;
CREATE POLICY "notif_select_own" ON public.in_app_notifications FOR SELECT TO public
  USING ((user_id = auth.uid()));
DROP POLICY IF EXISTS "notif_update_own" ON public.in_app_notifications;
CREATE POLICY "notif_update_own" ON public.in_app_notifications FOR UPDATE TO public
  USING ((user_id = auth.uid()))
  WITH CHECK ((user_id = auth.uid()));
DROP POLICY IF EXISTS "notes_own" ON public.incharge_notes;
CREATE POLICY "notes_own" ON public.incharge_notes FOR ALL TO public
  USING ((author_id = auth.uid()));
DROP POLICY IF EXISTS "seasons_select" ON public.leaderboard_seasons;
CREATE POLICY "seasons_select" ON public.leaderboard_seasons FOR SELECT TO authenticated
  USING (true);
DROP POLICY IF EXISTS "standings_select" ON public.leaderboard_standings;
CREATE POLICY "standings_select" ON public.leaderboard_standings FOR SELECT TO authenticated
  USING (true);
DROP POLICY IF EXISTS "markaz_submissions_read" ON public.markaz_submissions;
CREATE POLICY "markaz_submissions_read" ON public.markaz_submissions FOR SELECT TO public
  USING ((is_finance_roofka() OR is_nazim()));
DROP POLICY IF EXISTS "markaz_submissions_write" ON public.markaz_submissions;
CREATE POLICY "markaz_submissions_write" ON public.markaz_submissions FOR ALL TO public
  USING (is_finance_roofka())
  WITH CHECK (is_finance_roofka());
DROP POLICY IF EXISTS "member_ach_select_own" ON public.member_achievements;
CREATE POLICY "member_ach_select_own" ON public.member_achievements FOR SELECT TO public
  USING (((entity_id = auth.uid()) OR is_nazim()));
DROP POLICY IF EXISTS "eng_select_policy" ON public.member_engagement;
CREATE POLICY "eng_select_policy" ON public.member_engagement FOR SELECT TO public
  USING ((((entity_type = 'profile'::text) AND (entity_id = auth.uid())) OR is_nazim() OR is_circle_incharge() OR ((entity_type = 'org_member'::text) AND bazm_owns_member(entity_id)) OR is_pocket_incharge()));
DROP POLICY IF EXISTS "eng_write_nazim" ON public.member_engagement;
CREATE POLICY "eng_write_nazim" ON public.member_engagement FOR ALL TO public
  USING (is_nazim())
  WITH CHECK (is_nazim());
DROP POLICY IF EXISTS "mta_select" ON public.member_title_assignments;
CREATE POLICY "mta_select" ON public.member_title_assignments FOR SELECT TO public
  USING ((auth.uid() IS NOT NULL));
DROP POLICY IF EXISTS "mta_write" ON public.member_title_assignments;
CREATE POLICY "mta_write" ON public.member_title_assignments FOR ALL TO public
  USING (may_title_entity(entity_type, entity_id))
  WITH CHECK (((assigned_by = auth.uid()) AND may_title_entity(entity_type, entity_id)));
DROP POLICY IF EXISTS "mta_write_scoped" ON public.member_title_assignments;
CREATE POLICY "mta_write_scoped" ON public.member_title_assignments FOR ALL TO public
  USING ((is_nazim() OR bazm_owns_member(entity_id) OR (is_circle_incharge() AND (entity_id IN ( SELECT org_members.id
   FROM org_members
  WHERE ((org_members.member_type = 'circle'::text) AND (org_members.circle_id = my_circle_id())))))))
  WITH CHECK ((is_nazim() OR bazm_owns_member(entity_id) OR (is_circle_incharge() AND (entity_id IN ( SELECT org_members.id
   FROM org_members
  WHERE ((org_members.member_type = 'circle'::text) AND (org_members.circle_id = my_circle_id())))))));
DROP POLICY IF EXISTS "month_closes_delete" ON public.month_closes;
CREATE POLICY "month_closes_delete" ON public.month_closes FOR DELETE TO public
  USING (is_nazim());
DROP POLICY IF EXISTS "month_closes_insert" ON public.month_closes;
CREATE POLICY "month_closes_insert" ON public.month_closes FOR INSERT TO public
  WITH CHECK ((is_finance_roofka() OR is_nazim()));
DROP POLICY IF EXISTS "month_closes_read" ON public.month_closes;
CREATE POLICY "month_closes_read" ON public.month_closes FOR SELECT TO public
  USING ((auth.uid() IS NOT NULL));
DROP POLICY IF EXISTS "nazim_nudges_insert" ON public.nazim_nudges;
CREATE POLICY "nazim_nudges_insert" ON public.nazim_nudges FOR INSERT TO public
  WITH CHECK (is_nazim());
DROP POLICY IF EXISTS "nazim_nudges_select" ON public.nazim_nudges;
CREATE POLICY "nazim_nudges_select" ON public.nazim_nudges FOR SELECT TO public
  USING ((is_nazim() OR (target_scope = 'all'::text) OR ((target_scope = 'circle_incharges'::text) AND is_circle_incharge()) OR ((target_scope = 'bazm_incharge'::text) AND is_bazm_incharge()) OR ((target_scope = 'specific'::text) AND (target_id = auth.uid()))));
DROP POLICY IF EXISTS "nazim_nudges_update" ON public.nazim_nudges;
CREATE POLICY "nazim_nudges_update" ON public.nazim_nudges FOR UPDATE TO public
  USING ((is_nazim() OR (target_scope = 'all'::text) OR ((target_scope = 'circle_incharges'::text) AND is_circle_incharge()) OR ((target_scope = 'bazm_incharge'::text) AND is_bazm_incharge()) OR ((target_scope = 'specific'::text) AND (target_id = auth.uid()))));
DROP POLICY IF EXISTS "opening_balances_read" ON public.opening_balances;
CREATE POLICY "opening_balances_read" ON public.opening_balances FOR SELECT TO public
  USING ((is_finance_roofka() OR is_nazim()));
DROP POLICY IF EXISTS "opening_balances_write" ON public.opening_balances;
CREATE POLICY "opening_balances_write" ON public.opening_balances FOR ALL TO public
  USING (is_finance_roofka())
  WITH CHECK (is_finance_roofka());
DROP POLICY IF EXISTS "om_delete_scoped" ON public.org_members;
CREATE POLICY "om_delete_scoped" ON public.org_members FOR DELETE TO public
  USING ((is_nazim() OR ((member_type = 'pocket'::text) AND bazm_owns_pocket(pocket_id)) OR (is_pocket_incharge() AND (member_type = 'pocket'::text) AND (pocket_id = my_pocket_id()))));
DROP POLICY IF EXISTS "om_insert_scoped" ON public.org_members;
CREATE POLICY "om_insert_scoped" ON public.org_members FOR INSERT TO public
  WITH CHECK ((is_nazim() OR ((member_type = 'pocket'::text) AND bazm_owns_pocket(pocket_id)) OR (is_pocket_incharge() AND (member_type = 'pocket'::text) AND (pocket_id = my_pocket_id())) OR (is_circle_incharge() AND (member_type = 'circle'::text) AND (circle_id = my_circle_id()))));
DROP POLICY IF EXISTS "om_select_bazm_ic" ON public.org_members;
CREATE POLICY "om_select_bazm_ic" ON public.org_members FOR SELECT TO public
  USING (((member_type = 'pocket'::text) AND bazm_owns_pocket(pocket_id)));
DROP POLICY IF EXISTS "om_select_circle_ic" ON public.org_members;
CREATE POLICY "om_select_circle_ic" ON public.org_members FOR SELECT TO public
  USING ((is_circle_incharge() AND (circle_id = my_circle_id()) AND (member_type = 'circle'::text)));
DROP POLICY IF EXISTS "om_select_circle_ic_pocket_readonly" ON public.org_members;
CREATE POLICY "om_select_circle_ic_pocket_readonly" ON public.org_members FOR SELECT TO public
  USING ((is_circle_incharge() AND (member_type = 'pocket'::text) AND (pocket_id IN ( SELECT pockets.id
   FROM pockets
  WHERE (pockets.circle_id = my_circle_id())))));
DROP POLICY IF EXISTS "om_select_nazim" ON public.org_members;
CREATE POLICY "om_select_nazim" ON public.org_members FOR SELECT TO public
  USING (is_nazim());
DROP POLICY IF EXISTS "om_select_own" ON public.org_members;
CREATE POLICY "om_select_own" ON public.org_members FOR SELECT TO public
  USING ((profile_id = auth.uid()));
DROP POLICY IF EXISTS "om_select_pocket_ic" ON public.org_members;
CREATE POLICY "om_select_pocket_ic" ON public.org_members FOR SELECT TO public
  USING ((is_pocket_incharge() AND (pocket_id = my_pocket_id())));
DROP POLICY IF EXISTS "om_update_scoped" ON public.org_members;
CREATE POLICY "om_update_scoped" ON public.org_members FOR UPDATE TO public
  USING ((is_nazim() OR ((member_type = 'pocket'::text) AND bazm_owns_pocket(pocket_id)) OR (is_pocket_incharge() AND (member_type = 'pocket'::text) AND (pocket_id = my_pocket_id())) OR (is_circle_incharge() AND (member_type = 'circle'::text) AND (circle_id = my_circle_id()))))
  WITH CHECK ((is_nazim() OR ((member_type = 'pocket'::text) AND bazm_owns_pocket(pocket_id)) OR (is_pocket_incharge() AND (member_type = 'pocket'::text) AND (pocket_id = my_pocket_id())) OR (is_circle_incharge() AND (member_type = 'circle'::text) AND (circle_id = my_circle_id()))));
DROP POLICY IF EXISTS "org_settings_select" ON public.org_settings;
CREATE POLICY "org_settings_select" ON public.org_settings FOR SELECT TO public
  USING ((auth.uid() IS NOT NULL));
DROP POLICY IF EXISTS "org_settings_write" ON public.org_settings;
CREATE POLICY "org_settings_write" ON public.org_settings FOR ALL TO public
  USING (is_nazim())
  WITH CHECK (is_nazim());
DROP POLICY IF EXISTS "ptc_insert_bazm" ON public.pocket_to_circle_requests;
CREATE POLICY "ptc_insert_bazm" ON public.pocket_to_circle_requests FOR INSERT TO public
  WITH CHECK (bazm_owns_pocket(from_pocket_id));
DROP POLICY IF EXISTS "ptc_select" ON public.pocket_to_circle_requests;
CREATE POLICY "ptc_select" ON public.pocket_to_circle_requests FOR SELECT TO public
  USING ((is_nazim() OR bazm_owns_pocket(from_pocket_id) OR (is_circle_incharge() AND (to_circle_id = my_circle_id()))));
DROP POLICY IF EXISTS "pockets_delete_nazim" ON public.pockets;
CREATE POLICY "pockets_delete_nazim" ON public.pockets FOR DELETE TO public
  USING (is_nazim());
DROP POLICY IF EXISTS "pockets_insert_nazim" ON public.pockets;
CREATE POLICY "pockets_insert_nazim" ON public.pockets FOR INSERT TO public
  WITH CHECK (is_nazim());
DROP POLICY IF EXISTS "pockets_select_all" ON public.pockets;
CREATE POLICY "pockets_select_all" ON public.pockets FOR SELECT TO public
  USING ((auth.uid() IS NOT NULL));
DROP POLICY IF EXISTS "pockets_update_bazm_nazim" ON public.pockets;
CREATE POLICY "pockets_update_bazm_nazim" ON public.pockets FOR UPDATE TO public
  USING ((is_nazim() OR bazm_owns_pocket(id)));
DROP POLICY IF EXISTS "prayer_delete_own" ON public.prayer_log;
CREATE POLICY "prayer_delete_own" ON public.prayer_log FOR DELETE TO public
  USING ((user_id = auth.uid()));
DROP POLICY IF EXISTS "prayer_insert_own" ON public.prayer_log;
CREATE POLICY "prayer_insert_own" ON public.prayer_log FOR INSERT TO public
  WITH CHECK (((user_id = auth.uid()) AND (prayed_on <= CURRENT_DATE)));
DROP POLICY IF EXISTS "prayer_select_own" ON public.prayer_log;
CREATE POLICY "prayer_select_own" ON public.prayer_log FOR SELECT TO public
  USING ((user_id = auth.uid()));
DROP POLICY IF EXISTS "profiles_select_bazm_ic" ON public.profiles;
CREATE POLICY "profiles_select_bazm_ic" ON public.profiles FOR SELECT TO public
  USING ((is_bazm_incharge() AND ((bazm_id = my_bazm_id()) OR (pocket_id IN ( SELECT pockets.id
   FROM pockets
  WHERE (pockets.bazm_id = my_bazm_id()))))));
DROP POLICY IF EXISTS "profiles_select_circle_ic" ON public.profiles;
CREATE POLICY "profiles_select_circle_ic" ON public.profiles FOR SELECT TO public
  USING ((is_circle_incharge() AND (circle_id = my_circle_id())));
DROP POLICY IF EXISTS "profiles_select_nazim" ON public.profiles;
CREATE POLICY "profiles_select_nazim" ON public.profiles FOR SELECT TO public
  USING (is_nazim());
DROP POLICY IF EXISTS "profiles_select_own" ON public.profiles;
CREATE POLICY "profiles_select_own" ON public.profiles FOR SELECT TO public
  USING ((auth.uid() = id));
DROP POLICY IF EXISTS "profiles_select_peers" ON public.profiles;
CREATE POLICY "profiles_select_peers" ON public.profiles FOR SELECT TO public
  USING ((((my_circle_id() IS NOT NULL) AND (circle_id = my_circle_id())) OR ((my_pocket_id() IS NOT NULL) AND (pocket_id = my_pocket_id()))));
DROP POLICY IF EXISTS "profiles_update_own" ON public.profiles;
CREATE POLICY "profiles_update_own" ON public.profiles FOR UPDATE TO public
  USING ((auth.uid() = id));
DROP POLICY IF EXISTS "prog_delete" ON public.programs;
CREATE POLICY "prog_delete" ON public.programs FOR DELETE TO public
  USING ((is_nazim() OR ((logged_by = auth.uid()) AND ((is_pocket_incharge() AND (pocket_id = my_pocket_id())) OR (is_circle_incharge() AND (circle_id = my_circle_id()))))));
DROP POLICY IF EXISTS "prog_insert" ON public.programs;
CREATE POLICY "prog_insert" ON public.programs FOR INSERT TO public
  WITH CHECK (((logged_by = auth.uid()) AND (is_nazim() OR bazm_owns_pocket(pocket_id) OR ((scope = 'bazm'::text) AND is_bazm_incharge() AND (bazm_id = my_bazm_id())) OR (is_pocket_incharge() AND (pocket_id = my_pocket_id())) OR (is_circle_incharge() AND (circle_id = my_circle_id())))));
DROP POLICY IF EXISTS "prog_select_bazm_ic" ON public.programs;
CREATE POLICY "prog_select_bazm_ic" ON public.programs FOR SELECT TO public
  USING ((bazm_owns_pocket(pocket_id) OR ((scope = 'bazm'::text) AND is_bazm_incharge() AND (bazm_id = my_bazm_id()))));
DROP POLICY IF EXISTS "prog_select_bazm_scope" ON public.programs;
CREATE POLICY "prog_select_bazm_scope" ON public.programs FOR SELECT TO public
  USING (((scope = 'bazm'::text) AND (EXISTS ( SELECT 1
   FROM org_members om
  WHERE ((om.profile_id = auth.uid()) AND (om.member_type = 'pocket'::text) AND om.is_active)))));
DROP POLICY IF EXISTS "prog_select_circle_ic" ON public.programs;
CREATE POLICY "prog_select_circle_ic" ON public.programs FOR SELECT TO public
  USING ((is_circle_incharge() AND (circle_id = my_circle_id())));
DROP POLICY IF EXISTS "prog_select_member" ON public.programs;
CREATE POLICY "prog_select_member" ON public.programs FOR SELECT TO public
  USING (((circle_id IS NOT NULL) AND (circle_id = my_circle_id())));
DROP POLICY IF EXISTS "prog_select_nazim" ON public.programs;
CREATE POLICY "prog_select_nazim" ON public.programs FOR SELECT TO public
  USING (is_nazim());
DROP POLICY IF EXISTS "prog_select_org" ON public.programs;
CREATE POLICY "prog_select_org" ON public.programs FOR SELECT TO public
  USING (((circle_id IS NULL) AND (pocket_id IS NULL) AND (auth.uid() IS NOT NULL)));
DROP POLICY IF EXISTS "prog_select_pocket_ic" ON public.programs;
CREATE POLICY "prog_select_pocket_ic" ON public.programs FOR SELECT TO public
  USING ((is_pocket_incharge() AND (pocket_id = my_pocket_id())));
DROP POLICY IF EXISTS "prog_update" ON public.programs;
CREATE POLICY "prog_update" ON public.programs FOR UPDATE TO public
  USING (can_write_program(id))
  WITH CHECK (can_write_program(id));
DROP POLICY IF EXISTS "rudad_insert" ON public.rudad_reports;
CREATE POLICY "rudad_insert" ON public.rudad_reports FOR INSERT TO public
  WITH CHECK (((submitted_by = auth.uid()) AND (is_nazim() OR (is_circle_incharge() AND (report_type = 'circle'::text) AND (circle_id = my_circle_id())) OR (is_pocket_incharge() AND (report_type = 'pocket'::text) AND (pocket_id = my_pocket_id())) OR ((report_type = 'pocket'::text) AND bazm_owns_pocket(pocket_id)) OR ((report_type = 'bazm_summary'::text) AND is_bazm_incharge() AND (bazm_id = my_bazm_id())))));
DROP POLICY IF EXISTS "rudad_select_bazm_ic" ON public.rudad_reports;
CREATE POLICY "rudad_select_bazm_ic" ON public.rudad_reports FOR SELECT TO public
  USING ((((report_type = 'pocket'::text) AND bazm_owns_pocket(pocket_id)) OR ((report_type = 'bazm_summary'::text) AND is_bazm_incharge() AND (bazm_id = my_bazm_id()))));
DROP POLICY IF EXISTS "rudad_select_circle_ic" ON public.rudad_reports;
CREATE POLICY "rudad_select_circle_ic" ON public.rudad_reports FOR SELECT TO public
  USING ((is_circle_incharge() AND (circle_id = my_circle_id())));
DROP POLICY IF EXISTS "rudad_select_nazim" ON public.rudad_reports;
CREATE POLICY "rudad_select_nazim" ON public.rudad_reports FOR SELECT TO public
  USING (is_nazim());
DROP POLICY IF EXISTS "rudad_select_own" ON public.rudad_reports;
CREATE POLICY "rudad_select_own" ON public.rudad_reports FOR SELECT TO public
  USING ((submitted_by = auth.uid()));
DROP POLICY IF EXISTS "rudad_update_own" ON public.rudad_reports;
CREATE POLICY "rudad_update_own" ON public.rudad_reports FOR UPDATE TO public
  USING ((is_nazim() OR ((submitted_by = auth.uid()) AND (status = 'draft'::text))))
  WITH CHECK ((is_nazim() OR (submitted_by = auth.uid())));
DROP POLICY IF EXISTS "special_cause_collections_read" ON public.special_cause_collections;
CREATE POLICY "special_cause_collections_read" ON public.special_cause_collections FOR SELECT TO public
  USING ((is_finance_roofka() OR is_nazim()));
DROP POLICY IF EXISTS "special_cause_collections_write" ON public.special_cause_collections;
CREATE POLICY "special_cause_collections_write" ON public.special_cause_collections FOR ALL TO public
  USING (is_finance_roofka())
  WITH CHECK (is_finance_roofka());
DROP POLICY IF EXISTS "special_causes_read" ON public.special_causes;
CREATE POLICY "special_causes_read" ON public.special_causes FOR SELECT TO public
  USING ((auth.uid() IS NOT NULL));
DROP POLICY IF EXISTS "special_causes_write" ON public.special_causes;
CREATE POLICY "special_causes_write" ON public.special_causes FOR ALL TO public
  USING (is_nazim())
  WITH CHECK (is_nazim());
DROP POLICY IF EXISTS "tasks_delete" ON public.tasks;
CREATE POLICY "tasks_delete" ON public.tasks FOR DELETE TO public
  USING (((created_by = auth.uid()) OR is_nazim()));
DROP POLICY IF EXISTS "tasks_insert" ON public.tasks;
CREATE POLICY "tasks_insert" ON public.tasks FOR INSERT TO public
  WITH CHECK ((created_by = auth.uid()));
DROP POLICY IF EXISTS "tasks_select" ON public.tasks;
CREATE POLICY "tasks_select" ON public.tasks FOR SELECT TO public
  USING (((created_by = auth.uid()) OR (assigned_to = auth.uid()) OR is_nazim() OR ((scope = 'org'::text) AND (auth.uid() IS NOT NULL)) OR ((scope = 'circle'::text) AND (created_by IN ( SELECT profiles.id
   FROM profiles
  WHERE (profiles.circle_id = my_circle_id())))) OR ((scope = 'pocket'::text) AND (created_by IN ( SELECT profiles.id
   FROM profiles
  WHERE (profiles.pocket_id = my_pocket_id()))))));
DROP POLICY IF EXISTS "tasks_update" ON public.tasks;
CREATE POLICY "tasks_update" ON public.tasks FOR UPDATE TO public
  USING (((created_by = auth.uid()) OR (assigned_to = auth.uid()) OR is_nazim()))
  WITH CHECK (((created_by = auth.uid()) OR (assigned_to = auth.uid()) OR is_nazim()));
DROP POLICY IF EXISTS "devices_delete_own" ON public.user_devices;
CREATE POLICY "devices_delete_own" ON public.user_devices FOR DELETE TO public
  USING ((user_id = auth.uid()));
DROP POLICY IF EXISTS "devices_select_own" ON public.user_devices;
CREATE POLICY "devices_select_own" ON public.user_devices FOR SELECT TO public
  USING ((user_id = auth.uid()));
DROP POLICY IF EXISTS "wall_rsvp_delete" ON public.wall_post_responses;
CREATE POLICY "wall_rsvp_delete" ON public.wall_post_responses FOR DELETE TO public
  USING ((user_id = auth.uid()));
DROP POLICY IF EXISTS "wall_rsvp_insert" ON public.wall_post_responses;
CREATE POLICY "wall_rsvp_insert" ON public.wall_post_responses FOR INSERT TO public
  WITH CHECK (((user_id = auth.uid()) AND (EXISTS ( SELECT 1
   FROM wall_posts w
  WHERE ((w.id = wall_post_responses.post_id) AND w.asks_rsvp)))));
DROP POLICY IF EXISTS "wall_rsvp_select" ON public.wall_post_responses;
CREATE POLICY "wall_rsvp_select" ON public.wall_post_responses FOR SELECT TO public
  USING ((EXISTS ( SELECT 1
   FROM wall_posts w
  WHERE (w.id = wall_post_responses.post_id))));
DROP POLICY IF EXISTS "wall_rsvp_update" ON public.wall_post_responses;
CREATE POLICY "wall_rsvp_update" ON public.wall_post_responses FOR UPDATE TO public
  USING ((user_id = auth.uid()))
  WITH CHECK ((user_id = auth.uid()));
DROP POLICY IF EXISTS "wall_delete_scoped" ON public.wall_posts;
CREATE POLICY "wall_delete_scoped" ON public.wall_posts FOR DELETE TO public
  USING ((is_nazim() OR (posted_by = auth.uid()) OR (is_circle_incharge() AND (circle_id = my_circle_id())) OR (is_pocket_incharge() AND (pocket_id = my_pocket_id()))));
DROP POLICY IF EXISTS "wall_insert" ON public.wall_posts;
CREATE POLICY "wall_insert" ON public.wall_posts FOR INSERT TO public
  WITH CHECK (((posted_by = auth.uid()) AND (is_nazim() OR ((wall_type = 'circle'::text) AND is_circle_incharge() AND (circle_id = my_circle_id())) OR ((wall_type = 'pocket'::text) AND (bazm_owns_pocket(pocket_id) OR (is_pocket_incharge() AND (pocket_id = my_pocket_id())))) OR ((wall_type = 'bazm'::text) AND is_bazm_incharge() AND (bazm_id = my_bazm_id())))));
DROP POLICY IF EXISTS "wall_select_bazm" ON public.wall_posts;
CREATE POLICY "wall_select_bazm" ON public.wall_posts FOR SELECT TO public
  USING (((wall_type = 'bazm'::text) AND (is_nazim() OR (is_bazm_incharge() AND (bazm_id = my_bazm_id())) OR (bazm_id IN ( SELECT p.bazm_id
   FROM (org_members om
     JOIN pockets p ON ((p.id = om.pocket_id)))
  WHERE ((om.profile_id = auth.uid()) AND om.is_active))))));
DROP POLICY IF EXISTS "wall_select_circle" ON public.wall_posts;
CREATE POLICY "wall_select_circle" ON public.wall_posts FOR SELECT TO public
  USING (((wall_type = 'circle'::text) AND (is_nazim() OR (is_circle_incharge() AND (circle_id = my_circle_id())) OR (circle_id IN ( SELECT profiles.circle_id
   FROM profiles
  WHERE (profiles.id = auth.uid()))))));
DROP POLICY IF EXISTS "wall_select_org" ON public.wall_posts;
CREATE POLICY "wall_select_org" ON public.wall_posts FOR SELECT TO public
  USING (((wall_type = 'org'::text) AND (is_nazim() OR (EXISTS ( SELECT 1
   FROM profiles
  WHERE ((profiles.id = auth.uid()) AND profiles.is_active AND (profiles.is_circle_incharge OR profiles.is_bazm_incharge OR profiles.is_pocket_incharge OR (profiles.department = ANY (ARRAY['finance'::text, 'library'::text])))))))));
DROP POLICY IF EXISTS "wall_select_pocket" ON public.wall_posts;
CREATE POLICY "wall_select_pocket" ON public.wall_posts FOR SELECT TO public
  USING (((wall_type = 'pocket'::text) AND (is_nazim() OR bazm_owns_pocket(pocket_id) OR (is_pocket_incharge() AND (pocket_id = my_pocket_id())) OR (pocket_id IN ( SELECT org_members.pocket_id
   FROM org_members
  WHERE (org_members.profile_id = auth.uid()))))));
DROP POLICY IF EXISTS "wall_update_scoped" ON public.wall_posts;
CREATE POLICY "wall_update_scoped" ON public.wall_posts FOR UPDATE TO public
  USING (((posted_by = auth.uid()) OR is_nazim()))
  WITH CHECK (((posted_by = auth.uid()) OR is_nazim()));
DROP POLICY IF EXISTS "zaati_aanat_collection_read" ON public.zaati_aanat_collection;
CREATE POLICY "zaati_aanat_collection_read" ON public.zaati_aanat_collection FOR SELECT TO public
  USING ((is_finance_roofka() OR is_nazim()));
DROP POLICY IF EXISTS "zaati_aanat_collection_write" ON public.zaati_aanat_collection;
CREATE POLICY "zaati_aanat_collection_write" ON public.zaati_aanat_collection FOR ALL TO public
  USING (is_finance_roofka())
  WITH CHECK (is_finance_roofka());
DROP POLICY IF EXISTS "zakat_transactions_read" ON public.zakat_transactions;
CREATE POLICY "zakat_transactions_read" ON public.zakat_transactions FOR SELECT TO public
  USING ((is_finance_roofka() OR is_nazim()));
DROP POLICY IF EXISTS "zakat_transactions_write" ON public.zakat_transactions;
CREATE POLICY "zakat_transactions_write" ON public.zakat_transactions FOR ALL TO public
  USING (is_finance_roofka())
  WITH CHECK (is_finance_roofka());

-- Table grants, exactly as the live database holds them.
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.aanat_circle_totals TO anon;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.aanat_circle_totals TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.aanat_circle_totals TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.aanat_collection TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.aanat_collection TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.aanat_collection_rate TO anon;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.aanat_collection_rate TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.aanat_collection_rate TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON public.achievements TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.achievements TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON public.announcements TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.announcements TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.app_settings TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON public.attendance_records TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.attendance_records TO service_role;
GRANT SELECT ON public.audit_log TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.audit_log TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON public.bazms TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.bazms TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON public.book_loans TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.book_loans TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.book_requests TO anon;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.book_requests TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.book_requests TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON public.books TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.books TO service_role;
GRANT DELETE, INSERT, REFERENCES, TRIGGER, TRUNCATE, UPDATE ON public.books_availability TO anon;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.books_availability TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.books_availability TO service_role;
GRANT SELECT ON public.budget_extension_requests TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.budget_extension_requests TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.budget_status TO anon;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.budget_status TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.budget_status TO service_role;
GRANT SELECT ON public.budgets TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.budgets TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.carry_forward_balance TO anon;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.carry_forward_balance TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.carry_forward_balance TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON public.ceremonial_titles TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.ceremonial_titles TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON public.circle_join_requests TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.circle_join_requests TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.circle_ledger TO anon;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.circle_ledger TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.circle_ledger TO service_role;
GRANT SELECT ON public.circles TO anon;
GRANT DELETE, INSERT, SELECT ON public.circles TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.circles TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON public.donation_types TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.donation_types TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON public.donations TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.donations TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.expense_categories TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.expense_categories TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.expense_category_totals TO anon;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.expense_category_totals TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.expense_category_totals TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.expense_splits TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.expense_splits TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON public.expense_summary TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.expense_summary TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON public.expenses TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.expenses TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.finance_health_score TO anon;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.finance_health_score TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.finance_health_score TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.finance_members TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.finance_members TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.finance_monthly_summary TO anon;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.finance_monthly_summary TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.finance_monthly_summary TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.finance_muawineen TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.finance_muawineen TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.fund_collection TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.fund_collection TO service_role;
GRANT REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.in_app_notifications TO anon;
GRANT REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.in_app_notifications TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.in_app_notifications TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON public.incharge_notes TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.incharge_notes TO service_role;
GRANT SELECT ON public.leaderboard_seasons TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.leaderboard_seasons TO service_role;
GRANT SELECT ON public.leaderboard_standings TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.leaderboard_standings TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.library_summary TO anon;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.library_summary TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.library_summary TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.markaz_submissions TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.markaz_submissions TO service_role;
GRANT SELECT ON public.member_achievements TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.member_achievements TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON public.member_engagement TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.member_engagement TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON public.member_title_assignments TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.member_title_assignments TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.month_closes TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.month_closes TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON public.monthly_donation_summary TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.monthly_donation_summary TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE ON public.nazim_nudges TO anon;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE ON public.nazim_nudges TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.nazim_nudges TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.opening_balances TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.opening_balances TO service_role;
GRANT DELETE, INSERT, UPDATE ON public.org_members TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.org_members TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.org_members_view TO anon;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.org_members_view TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.org_members_view TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.org_settings TO anon;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.org_settings TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.org_settings TO service_role;
GRANT INSERT, SELECT ON public.pocket_to_circle_requests TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.pocket_to_circle_requests TO service_role;
GRANT DELETE, INSERT, SELECT ON public.pockets TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.pockets TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.pockets_view TO anon;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.pockets_view TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.pockets_view TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE ON public.prayer_log TO anon;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE ON public.prayer_log TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.prayer_log TO service_role;
GRANT DELETE, INSERT, SELECT ON public.profiles TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.profiles TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.program_rsvps TO anon;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.program_rsvps TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.program_rsvps TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON public.programs TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.programs TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON public.rudad_reports TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.rudad_reports TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON public.rudad_summary TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.rudad_summary TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.special_cause_collections TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.special_cause_collections TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.special_causes TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.special_causes TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON public.tasks TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.tasks TO service_role;
GRANT DELETE, SELECT ON public.user_devices TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.user_devices TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.wall_callback_requests TO anon;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.wall_callback_requests TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.wall_callback_requests TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.wall_post_responses TO anon;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE ON public.wall_post_responses TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.wall_post_responses TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON public.wall_posts TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.wall_posts TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.wall_rsvp_counts TO anon;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.wall_rsvp_counts TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.wall_rsvp_counts TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON public.weekly_challenges TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.weekly_challenges TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.zaati_aanat_collection TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.zaati_aanat_collection TO service_role;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.zakat_transactions TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.zakat_transactions TO service_role;

-- Function grants. Postgres grants EXECUTE to PUBLIC at creation; every
-- REVOKE below is what stops an unauthenticated caller running it. Patch
-- 117 exists because one of these was missing.
REVOKE ALL ON FUNCTION public.accept_pocket_to_circle(p_request_id uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.accept_pocket_to_circle(p_request_id uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.acknowledge_month_close(p_year integer, p_month integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.acknowledge_month_close(p_year integer, p_month integer) TO authenticated;
REVOKE ALL ON FUNCTION public.acknowledge_yearly_rudad(p_report_id uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.acknowledge_yearly_rudad(p_report_id uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.approve_join_request(p_request_id uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.approve_join_request(p_request_id uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.assign_role(p_profile_id uuid, p_new_role text, p_circle_id uuid, p_pocket_id uuid, p_bazm_id uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.assign_role(p_profile_id uuid, p_new_role text, p_circle_id uuid, p_pocket_id uuid, p_bazm_id uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.attach_month_report(p_year integer, p_month integer, p_pdf text, p_csv text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.attach_month_report(p_year integer, p_month integer, p_pdf text, p_csv text) TO authenticated;
REVOKE ALL ON FUNCTION public.award_achievement(p_entity_type text, p_entity_id uuid, p_code text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.award_circle_leaderboard_achievements(p_season uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.award_circle_year_achievement() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.award_convener_achievements() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.award_library_achievements() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.award_library_achievements() TO authenticated;
REVOKE ALL ON FUNCTION public.award_prayer_achievements() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.award_prayer_achievements() TO authenticated;
REVOKE ALL ON FUNCTION public.award_rsvp_achievements() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.award_rudad_achievements(p_id uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.bazm_dashboard_summary() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.bazm_dashboard_summary() TO anon;
GRANT EXECUTE ON FUNCTION public.bazm_dashboard_summary() TO authenticated;
REVOKE ALL ON FUNCTION public.bazm_owns_member(p_member uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.bazm_owns_member(p_member uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.bazm_owns_pocket(p_pocket uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.bazm_owns_pocket(p_pocket uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.become_guest() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.become_guest() TO authenticated;
REVOKE ALL ON FUNCTION public.can_write_program(p_program_id uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.can_write_program(p_program_id uuid) TO anon;
GRANT EXECUTE ON FUNCTION public.can_write_program(p_program_id uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.carry_forward_summary(p_year integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.carry_forward_summary(p_year integer) TO anon;
GRANT EXECUTE ON FUNCTION public.carry_forward_summary(p_year integer) TO authenticated;
REVOKE ALL ON FUNCTION public.circle_leaderboard() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.circle_leaderboard() TO authenticated;
REVOKE ALL ON FUNCTION public.circle_prayer_support() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.circle_prayer_support() TO authenticated;
REVOKE ALL ON FUNCTION public.circle_summary() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.circle_summary() TO anon;
GRANT EXECUTE ON FUNCTION public.circle_summary() TO authenticated;
REVOKE ALL ON FUNCTION public.circle_wall_overview() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.circle_wall_overview() TO anon;
GRANT EXECUTE ON FUNCTION public.circle_wall_overview() TO authenticated;
REVOKE ALL ON FUNCTION public.close_month(p_year integer, p_month integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.close_month(p_year integer, p_month integer) TO authenticated;
REVOKE ALL ON FUNCTION public.confer_circle_champion_title(p_year integer) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.decide_budget_extension(p_request_id uuid, p_approve boolean, p_note text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.decide_budget_extension(p_request_id uuid, p_approve boolean, p_note text) TO authenticated;
REVOKE ALL ON FUNCTION public.donation_velocity(p_days integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.donation_velocity(p_days integer) TO anon;
GRANT EXECUTE ON FUNCTION public.donation_velocity(p_days integer) TO authenticated;
REVOKE ALL ON FUNCTION public.expenses_fill_period() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.expenses_fill_period() TO anon;
GRANT EXECUTE ON FUNCTION public.expenses_fill_period() TO authenticated;
REVOKE ALL ON FUNCTION public.force_program_attendance() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.force_program_attendance() TO anon;
GRANT EXECUTE ON FUNCTION public.force_program_attendance() TO authenticated;
REVOKE ALL ON FUNCTION public.guard_audit_append_only() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.guard_closed_month() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.guard_closed_month() TO anon;
GRANT EXECUTE ON FUNCTION public.guard_closed_month() TO authenticated;
REVOKE ALL ON FUNCTION public.guard_profile_privileges() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.guest_become_member() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.guest_become_member() TO authenticated;
REVOKE ALL ON FUNCTION public.handle_new_user() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.handle_new_user() TO anon;
GRANT EXECUTE ON FUNCTION public.handle_new_user() TO authenticated;
REVOKE ALL ON FUNCTION public.is_bazm_incharge() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_bazm_incharge() TO anon;
GRANT EXECUTE ON FUNCTION public.is_bazm_incharge() TO authenticated;
REVOKE ALL ON FUNCTION public.is_circle_incharge() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_circle_incharge() TO anon;
GRANT EXECUTE ON FUNCTION public.is_circle_incharge() TO authenticated;
REVOKE ALL ON FUNCTION public.is_finance_roofka() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_finance_roofka() TO anon;
GRANT EXECUTE ON FUNCTION public.is_finance_roofka() TO authenticated;
REVOKE ALL ON FUNCTION public.is_in_handover(p_profile_id uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_in_handover(p_profile_id uuid) TO anon;
GRANT EXECUTE ON FUNCTION public.is_in_handover(p_profile_id uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.is_library_roofka() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_library_roofka() TO anon;
GRANT EXECUTE ON FUNCTION public.is_library_roofka() TO authenticated;
REVOKE ALL ON FUNCTION public.is_nazim() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_nazim() TO anon;
GRANT EXECUTE ON FUNCTION public.is_nazim() TO authenticated;
REVOKE ALL ON FUNCTION public.is_pocket_incharge() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_pocket_incharge() TO anon;
GRANT EXECUTE ON FUNCTION public.is_pocket_incharge() TO authenticated;
REVOKE ALL ON FUNCTION public.leaderboard_bazm_trend() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.leaderboard_bazm_trend() TO authenticated;
REVOKE ALL ON FUNCTION public.leaderboard_build_snapshot() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.leaderboard_circle_scores(p_year integer) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.leaderboard_circles() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.leaderboard_circles() TO authenticated;
REVOKE ALL ON FUNCTION public.leaderboard_current_season() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.leaderboard_current_season() TO authenticated;
REVOKE ALL ON FUNCTION public.leaderboard_members() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.leaderboard_members() TO authenticated;
REVOKE ALL ON FUNCTION public.leaderboard_period_index(p_day date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.leaderboard_period_index(p_day date) TO authenticated;
REVOKE ALL ON FUNCTION public.leaderboard_period_start(p_year integer, p_index integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.leaderboard_period_start(p_year integer, p_index integer) TO authenticated;
REVOKE ALL ON FUNCTION public.leaderboard_pocket_scores(p_year integer) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.leaderboard_pockets() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.leaderboard_pockets() TO authenticated;
REVOKE ALL ON FUNCTION public.leaderboard_score(p_attendances integer, p_effective_members numeric, p_programs_held integer, p_consistency numeric) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.leaderboard_score(p_attendances integer, p_effective_members numeric, p_programs_held integer, p_consistency numeric) TO authenticated;
REVOKE ALL ON FUNCTION public.leaderboard_standing_detail(p_board text, p_entity uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.leaderboard_standing_detail(p_board text, p_entity uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.mark_achievements_celebrated(p_ids uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mark_achievements_celebrated(p_ids uuid[]) TO authenticated;
REVOKE ALL ON FUNCTION public.may_title_entity(p_entity_type text, p_entity_id uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.may_title_entity(p_entity_type text, p_entity_id uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.month_is_closed(p_month integer, p_year integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.month_is_closed(p_month integer, p_year integer) TO anon;
GRANT EXECUTE ON FUNCTION public.month_is_closed(p_month integer, p_year integer) TO authenticated;
REVOKE ALL ON FUNCTION public.monthly_report_full(p_year integer, p_month integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.monthly_report_full(p_year integer, p_month integer) TO anon;
GRANT EXECUTE ON FUNCTION public.monthly_report_full(p_year integer, p_month integer) TO authenticated;
REVOKE ALL ON FUNCTION public.my_bazm_id() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.my_bazm_id() TO authenticated;
REVOKE ALL ON FUNCTION public.my_circle_id() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.my_circle_id() TO anon;
GRANT EXECUTE ON FUNCTION public.my_circle_id() TO authenticated;
REVOKE ALL ON FUNCTION public.my_pocket_id() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.my_pocket_id() TO anon;
GRANT EXECUTE ON FUNCTION public.my_pocket_id() TO authenticated;
REVOKE ALL ON FUNCTION public.my_prayer_streak() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.my_prayer_streak() TO authenticated;
REVOKE ALL ON FUNCTION public.nazim_summary() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.nazim_summary() TO anon;
GRANT EXECUTE ON FUNCTION public.nazim_summary() TO authenticated;
REVOKE ALL ON FUNCTION public.notify_user(p_user_id uuid, p_title text, p_body text, p_type text, p_data jsonb) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.pocket_summary() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.pocket_summary() TO anon;
GRANT EXECUTE ON FUNCTION public.pocket_summary() TO authenticated;
REVOKE ALL ON FUNCTION public.program_marked_count(p_program_id uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.program_marked_count(p_program_id uuid) TO anon;
GRANT EXECUTE ON FUNCTION public.program_marked_count(p_program_id uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.promote_user_to_nazim(p_email text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.push_notification_to_devices() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.push_notification_to_devices() TO anon;
GRANT EXECUTE ON FUNCTION public.push_notification_to_devices() TO authenticated;
REVOKE ALL ON FUNCTION public.rank_counts(p_scope text, p_id uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.rank_counts(p_scope text, p_id uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.recalculate_engagement(p_entity_type text, p_entity_id uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.recalculate_rudad_streak(p_id uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.redirect_markaz_expense() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.redirect_markaz_expense() TO anon;
GRANT EXECUTE ON FUNCTION public.redirect_markaz_expense() TO authenticated;
REVOKE ALL ON FUNCTION public.refresh_my_achievements() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.refresh_my_achievements() TO authenticated;
REVOKE ALL ON FUNCTION public.register_device(p_token text, p_platform text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.register_device(p_token text, p_platform text) TO authenticated;
REVOKE ALL ON FUNCTION public.reject_join_request(p_request_id uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.reject_join_request(p_request_id uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.reject_pocket_to_circle(p_request_id uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.reject_pocket_to_circle(p_request_id uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.remind_missing_rudad() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.reopen_month(p_year integer, p_month integer, p_reason text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.reopen_month(p_year integer, p_month integer, p_reason text) TO authenticated;
REVOKE ALL ON FUNCTION public.request_budget_extension(p_scope text, p_scope_id uuid, p_year integer, p_month integer, p_amount numeric, p_reason text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.request_budget_extension(p_scope text, p_scope_id uuid, p_year integer, p_month integer, p_amount numeric, p_reason text) TO authenticated;
REVOKE ALL ON FUNCTION public.search_borrowers(p_query text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.search_borrowers(p_query text) TO authenticated;
REVOKE ALL ON FUNCTION public.set_bazm_avatar(p_bazm uuid, p_url text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_bazm_avatar(p_bazm uuid, p_url text) TO authenticated;
REVOKE ALL ON FUNCTION public.set_budget(p_scope text, p_scope_id uuid, p_year integer, p_month integer, p_amount numeric, p_note text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_budget(p_scope text, p_scope_id uuid, p_year integer, p_month integer, p_amount numeric, p_note text) TO authenticated;
REVOKE ALL ON FUNCTION public.set_circle_active(p_circle_id uuid, p_active boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_circle_active(p_circle_id uuid, p_active boolean) TO authenticated;
REVOKE ALL ON FUNCTION public.set_circle_avatar(p_circle uuid, p_url text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_circle_avatar(p_circle uuid, p_url text) TO authenticated;
REVOKE ALL ON FUNCTION public.set_member_rank(p_profile_id uuid, p_rank text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_member_rank(p_profile_id uuid, p_rank text) TO authenticated;
REVOKE ALL ON FUNCTION public.set_pocket_active(p_pocket_id uuid, p_active boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_pocket_active(p_pocket_id uuid, p_active boolean) TO authenticated;
REVOKE ALL ON FUNCTION public.set_pocket_avatar(p_pocket uuid, p_url text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_pocket_avatar(p_pocket uuid, p_url text) TO authenticated;
REVOKE ALL ON FUNCTION public.set_profile_active(p_profile_id uuid, p_active boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_profile_active(p_profile_id uuid, p_active boolean) TO authenticated;
REVOKE ALL ON FUNCTION public.special_cause_totals_v() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.special_cause_totals_v() TO anon;
GRANT EXECUTE ON FUNCTION public.special_cause_totals_v() TO authenticated;
REVOKE ALL ON FUNCTION public.stamp_org_member_deactivated_at() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.stamp_profile_circle_joined_at() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.sweep_acknowledged_rudad() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.sync_org_member_scope() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.sync_org_member_scope() TO anon;
GRANT EXECUTE ON FUNCTION public.sync_org_member_scope() TO authenticated;
REVOKE ALL ON FUNCTION public.sync_program_attendance() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.sync_program_attendance() TO anon;
GRANT EXECUTE ON FUNCTION public.sync_program_attendance() TO authenticated;
REVOKE ALL ON FUNCTION public.sync_roofka_into_zaati() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.sync_roofka_into_zaati() TO anon;
GRANT EXECUTE ON FUNCTION public.sync_roofka_into_zaati() TO authenticated;
REVOKE ALL ON FUNCTION public.trigger_recalculate_engagement() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.trigger_rudad_notify() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.trigger_rudad_notify() TO anon;
GRANT EXECUTE ON FUNCTION public.trigger_rudad_notify() TO authenticated;
REVOKE ALL ON FUNCTION public.trigger_rudad_streak() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.trigger_rudad_streak() TO anon;
GRANT EXECUTE ON FUNCTION public.trigger_rudad_streak() TO authenticated;
REVOKE ALL ON FUNCTION public.trigger_wall_notify() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.trigger_wall_notify() TO anon;
GRANT EXECUTE ON FUNCTION public.trigger_wall_notify() TO authenticated;
REVOKE ALL ON FUNCTION public.unregister_device(p_token text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.unregister_device(p_token text) TO authenticated;
REVOKE ALL ON FUNCTION public.unsubmitted_pocket_count(p_year integer, p_month integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.unsubmitted_pocket_count(p_year integer, p_month integer) TO authenticated;
REVOKE ALL ON FUNCTION public.update_updated_at() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_updated_at() TO anon;
GRANT EXECUTE ON FUNCTION public.update_updated_at() TO authenticated;
REVOKE ALL ON FUNCTION public.year_to_date_summary(p_year integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.year_to_date_summary(p_year integer) TO anon;
GRANT EXECUTE ON FUNCTION public.year_to_date_summary(p_year integer) TO authenticated;
REVOKE ALL ON FUNCTION public.zakat_balance_for_year(p_year integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.zakat_balance_for_year(p_year integer) TO anon;
GRANT EXECUTE ON FUNCTION public.zakat_balance_for_year(p_year integer) TO authenticated;

-- =========================================================================
-- §9 STORAGE BUCKETS AND THEIR POLICIES
-- ⚠️ SEE THE FILE HEADER ABOUT `Library-books`. The live name is emitted so
-- this file reproduces reality; the corrected name is beside it, commented.
-- =========================================================================

INSERT INTO storage.buckets (id, name, public) VALUES ('avatars', 'avatars', true)
  ON CONFLICT (id) DO UPDATE SET public = EXCLUDED.public;
INSERT INTO storage.buckets (id, name, public) VALUES ('finance-reports', 'finance-reports', false)
  ON CONFLICT (id) DO UPDATE SET public = EXCLUDED.public;
-- ⚠️ The live bucket. Every policy below says 'library-books' (lower case),
--    so uploads 404. On a fresh project use the commented line instead and
--    keep lib/core/storage.dart's constant in agreement.
INSERT INTO storage.buckets (id, name, public) VALUES ('Library-books', 'Library-books', true)
  ON CONFLICT (id) DO UPDATE SET public = EXCLUDED.public;
-- INSERT INTO storage.buckets (id, name, public) VALUES ('library-books', 'library-books', true)
--   ON CONFLICT (id) DO UPDATE SET public = EXCLUDED.public;
INSERT INTO storage.buckets (id, name, public) VALUES ('rudad-reports', 'rudad-reports', false)
  ON CONFLICT (id) DO UPDATE SET public = EXCLUDED.public;
INSERT INTO storage.buckets (id, name, public) VALUES ('wall-images', 'wall-images', true)
  ON CONFLICT (id) DO UPDATE SET public = EXCLUDED.public;

DROP POLICY IF EXISTS "avatars_delete" ON storage.objects;
CREATE POLICY "avatars_delete" ON storage.objects FOR DELETE TO public
  USING (((bucket_id = 'avatars'::text) AND (((storage.foldername(name))[1] = (auth.uid())::text) OR is_nazim())));
DROP POLICY IF EXISTS "avatars_read" ON storage.objects;
CREATE POLICY "avatars_read" ON storage.objects FOR SELECT TO public
  USING ((bucket_id = 'avatars'::text));
DROP POLICY IF EXISTS "avatars_update" ON storage.objects;
CREATE POLICY "avatars_update" ON storage.objects FOR UPDATE TO public
  USING (((bucket_id = 'avatars'::text) AND ((storage.foldername(name))[1] = (auth.uid())::text)));
DROP POLICY IF EXISTS "avatars_write" ON storage.objects;
CREATE POLICY "avatars_write" ON storage.objects FOR INSERT TO public
  WITH CHECK (((bucket_id = 'avatars'::text) AND ((storage.foldername(name))[1] = (auth.uid())::text)));
DROP POLICY IF EXISTS "finance_reports_delete" ON storage.objects;
CREATE POLICY "finance_reports_delete" ON storage.objects FOR DELETE TO public
  USING (((bucket_id = 'finance-reports'::text) AND is_nazim()));
DROP POLICY IF EXISTS "finance_reports_read" ON storage.objects;
CREATE POLICY "finance_reports_read" ON storage.objects FOR SELECT TO public
  USING (((bucket_id = 'finance-reports'::text) AND (is_nazim() OR is_finance_roofka())));
DROP POLICY IF EXISTS "finance_reports_update" ON storage.objects;
CREATE POLICY "finance_reports_update" ON storage.objects FOR UPDATE TO public
  USING (((bucket_id = 'finance-reports'::text) AND is_finance_roofka()));
DROP POLICY IF EXISTS "finance_reports_write" ON storage.objects;
CREATE POLICY "finance_reports_write" ON storage.objects FOR INSERT TO public
  WITH CHECK (((bucket_id = 'finance-reports'::text) AND is_finance_roofka()));
DROP POLICY IF EXISTS "library_books_delete" ON storage.objects;
CREATE POLICY "library_books_delete" ON storage.objects FOR DELETE TO public
  USING (((bucket_id = 'library-books'::text) AND (is_library_roofka() OR is_nazim())));
DROP POLICY IF EXISTS "library_books_read" ON storage.objects;
CREATE POLICY "library_books_read" ON storage.objects FOR SELECT TO public
  USING ((bucket_id = 'library-books'::text));
DROP POLICY IF EXISTS "library_books_update" ON storage.objects;
CREATE POLICY "library_books_update" ON storage.objects FOR UPDATE TO public
  USING (((bucket_id = 'library-books'::text) AND (is_library_roofka() OR is_nazim())));
DROP POLICY IF EXISTS "library_books_write" ON storage.objects;
CREATE POLICY "library_books_write" ON storage.objects FOR INSERT TO public
  WITH CHECK (((bucket_id = 'library-books'::text) AND (is_library_roofka() OR is_nazim())));
DROP POLICY IF EXISTS "rudad_reports_delete" ON storage.objects;
CREATE POLICY "rudad_reports_delete" ON storage.objects FOR DELETE TO public
  USING (((bucket_id = 'rudad-reports'::text) AND is_nazim()));
DROP POLICY IF EXISTS "rudad_reports_read" ON storage.objects;
CREATE POLICY "rudad_reports_read" ON storage.objects FOR SELECT TO public
  USING (((bucket_id = 'rudad-reports'::text) AND (is_nazim() OR ((storage.foldername(name))[1] = (auth.uid())::text))));
DROP POLICY IF EXISTS "rudad_reports_write" ON storage.objects;
CREATE POLICY "rudad_reports_write" ON storage.objects FOR INSERT TO public
  WITH CHECK (((bucket_id = 'rudad-reports'::text) AND ((storage.foldername(name))[1] = (auth.uid())::text)));
DROP POLICY IF EXISTS "wall_images_delete" ON storage.objects;
CREATE POLICY "wall_images_delete" ON storage.objects FOR DELETE TO public
  USING (((bucket_id = 'wall-images'::text) AND (((storage.foldername(name))[1] = (auth.uid())::text) OR is_nazim())));
DROP POLICY IF EXISTS "wall_images_read" ON storage.objects;
CREATE POLICY "wall_images_read" ON storage.objects FOR SELECT TO public
  USING ((bucket_id = 'wall-images'::text));
DROP POLICY IF EXISTS "wall_images_write" ON storage.objects;
CREATE POLICY "wall_images_write" ON storage.objects FOR INSERT TO public
  WITH CHECK (((bucket_id = 'wall-images'::text) AND ((storage.foldername(name))[1] = (auth.uid())::text)));

-- =========================================================================
-- §10 SCHEDULED JOBS
-- Guarded: cron.schedule raises if the job name already exists, and this file
-- is meant to be safe to re-run.
-- =========================================================================

DO $cron$
BEGIN
  PERFORM cron.unschedule('muqaddim-leaderboard-snapshot');
  PERFORM cron.unschedule('muqaddim-rudad-reminder');
  PERFORM cron.unschedule('muqaddim-rudad-sweep');
EXCEPTION WHEN OTHERS THEN NULL;
END
$cron$;

SELECT cron.schedule('muqaddim-leaderboard-snapshot', '0 3 * * *', $job$SELECT leaderboard_build_snapshot()$job$);
SELECT cron.schedule('muqaddim-rudad-reminder', '0 9 5 * *', $job$SELECT remind_missing_rudad()$job$);
SELECT cron.schedule('muqaddim-rudad-sweep', '0 2 * * *', $job$SELECT sweep_acknowledged_rudad()$job$);

-- =========================================================================
-- §11 WHAT THIS FILE CANNOT DO FOR YOU
-- Everything below needs a person and a fresh project's own credentials.
-- =========================================================================

-- 1. THE APP'S KEYS. Put the new project's URL and publishable/anon key into
--    lib/core/supabase_config.dart. Nothing else in the Dart code is
--    project-specific.
--
-- 2. PUSH. Deploy supabase/functions/send-push/, set its secret to the Firebase
--    service-account JSON (the function accepts it as FIREBASE_SERVICE_ACCOUNT
--    or as 'key'), then insert the two rows this file deliberately leaves out:
--
--      INSERT INTO app_settings (key, value) VALUES
--        ('push_function_url', 'https://<ref>.supabase.co/functions/v1/send-push'),
--        ('push_function_key', '<the new service_role key>')
--      ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;
--
--    Until those exist the push trigger is a quiet no-op and the app is fine.
--
-- 3. THE FIRST NAZIM. Every role in this app is granted by someone who already
--    holds authority, so a brand new database has nobody who can promote
--    anybody. Sign up through the app, then run promote_user_to_nazim() as the
--    service role once — that function is deliberately not callable by anon
--    (patch 117 closed exactly that hole).
--
-- 4. AUTH SETTINGS. Email confirmations, redirect URLs and any provider are
--    project settings, not schema. Set them in the dashboard.

COMMIT;

-- End of file. Verify with supabase/verify_rebuild.sql.