-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — FULL SCHEMA (WIPE AND REBUILD)
-- Source: BUILD_01_SCHEMA.md
-- Target: Supabase project ruaxogwiblcwownpfesa
--
-- ⚠️  PART 1 IS DESTRUCTIVE AND IRREVERSIBLE.
--     Run PART 0 first, on its own, and read the numbers before continuing.
--
-- Run in the Supabase SQL editor, one PART at a time, in order.
-- ═══════════════════════════════════════════════════════════════════════════


-- ═══════════════════════════════════════════════════════════════════════════
-- PART 0 — PRE-FLIGHT.  RUN THIS ALONE. READ THE OUTPUT. THEN STOP AND THINK.
--
-- Row counts read 0 through the anon key, but RLS masks rows from that key,
-- so that was never proof the tables are empty. This query runs as the SQL
-- editor's privileged role and bypasses RLS — these numbers are the truth.
--
-- If every count is 0, PART 1 destroys nothing and you can proceed.
-- If ANY count is > 0, STOP. Back up first (Dashboard → Database → Backups).
-- ═══════════════════════════════════════════════════════════════════════════

SELECT 'profiles'       AS table_name, COUNT(*) FROM profiles
UNION ALL SELECT 'circles',        COUNT(*) FROM circles
UNION ALL SELECT 'pockets',        COUNT(*) FROM pockets
UNION ALL SELECT 'programs',       COUNT(*) FROM programs
UNION ALL SELECT 'donation_types', COUNT(*) FROM donation_types
UNION ALL SELECT 'donations',      COUNT(*) FROM donations
UNION ALL SELECT 'books',          COUNT(*) FROM books
UNION ALL SELECT 'book_loans',     COUNT(*) FROM book_loans
UNION ALL SELECT 'members (legacy)',       COUNT(*) FROM members
UNION ALL SELECT 'reports (legacy)',       COUNT(*) FROM reports
UNION ALL SELECT 'join_requests (legacy)', COUNT(*) FROM join_requests
UNION ALL SELECT '--- auth.users ---',     COUNT(*) FROM auth.users
ORDER BY 1;

-- NOTE ON auth.users: PART 1 does NOT delete auth accounts, only profiles.
-- Any existing auth user will be left with no profile row, and the
-- handle_new_user() trigger only fires on NEW signups. See PART 8 for backfill.


-- ═══════════════════════════════════════════════════════════════════════════
-- PART 1 — DESTRUCTIVE WIPE
-- Drops all Muqaddim tables, including the three legacy tables the new
-- architecture replaces: members → org_members, reports → rudad_reports,
-- join_requests → circle_join_requests.
-- CASCADE also removes dependent FKs, views, policies and triggers.
-- ═══════════════════════════════════════════════════════════════════════════

-- Auth hook first — it references profiles.
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;

DROP VIEW IF EXISTS books_availability        CASCADE;
DROP VIEW IF EXISTS monthly_donation_summary  CASCADE;
DROP VIEW IF EXISTS rudad_summary             CASCADE;

-- Legacy tables (previous architecture)
DROP TABLE IF EXISTS members       CASCADE;
DROP TABLE IF EXISTS reports       CASCADE;
DROP TABLE IF EXISTS join_requests CASCADE;

-- Current-architecture tables
DROP TABLE IF EXISTS incharge_notes            CASCADE;
DROP TABLE IF EXISTS weekly_challenges         CASCADE;
DROP TABLE IF EXISTS member_achievements       CASCADE;
DROP TABLE IF EXISTS achievements              CASCADE;
DROP TABLE IF EXISTS audit_log                 CASCADE;
DROP TABLE IF EXISTS pocket_to_circle_requests CASCADE;
DROP TABLE IF EXISTS member_title_assignments  CASCADE;
DROP TABLE IF EXISTS ceremonial_titles         CASCADE;
DROP TABLE IF EXISTS tasks                     CASCADE;
DROP TABLE IF EXISTS announcements             CASCADE;
DROP TABLE IF EXISTS wall_posts                CASCADE;
DROP TABLE IF EXISTS book_loans                CASCADE;
DROP TABLE IF EXISTS books                     CASCADE;
DROP TABLE IF EXISTS donations                 CASCADE;
DROP TABLE IF EXISTS donation_types            CASCADE;
DROP TABLE IF EXISTS expenses                  CASCADE;
DROP TABLE IF EXISTS rudad_reports             CASCADE;
DROP TABLE IF EXISTS attendance_records        CASCADE;
DROP TABLE IF EXISTS programs                  CASCADE;
DROP TABLE IF EXISTS circle_join_requests      CASCADE;
DROP TABLE IF EXISTS member_engagement         CASCADE;
DROP TABLE IF EXISTS org_members               CASCADE;
DROP TABLE IF EXISTS pockets                   CASCADE;
DROP TABLE IF EXISTS circles                   CASCADE;
DROP TABLE IF EXISTS profiles                  CASCADE;

DROP FUNCTION IF EXISTS trigger_recalculate_engagement() CASCADE;
DROP FUNCTION IF EXISTS recalculate_engagement(TEXT, UUID) CASCADE;
DROP FUNCTION IF EXISTS assign_role(UUID, TEXT, UUID, UUID) CASCADE;
DROP FUNCTION IF EXISTS my_pocket_id()      CASCADE;
DROP FUNCTION IF EXISTS my_circle_id()      CASCADE;
DROP FUNCTION IF EXISTS is_library_roofka() CASCADE;
DROP FUNCTION IF EXISTS is_finance_roofka() CASCADE;
DROP FUNCTION IF EXISTS is_pocket_incharge() CASCADE;
DROP FUNCTION IF EXISTS is_bazm_incharge()  CASCADE;
DROP FUNCTION IF EXISTS is_circle_incharge() CASCADE;
DROP FUNCTION IF EXISTS is_nazim()          CASCADE;
DROP FUNCTION IF EXISTS handle_new_user()   CASCADE;
DROP FUNCTION IF EXISTS update_updated_at() CASCADE;


-- ═══════════════════════════════════════════════════════════════════════════
-- PART 2 — EXTENSIONS + SHARED TRIGGER FUNCTION
-- ═══════════════════════════════════════════════════════════════════════════

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

CREATE OR REPLACE FUNCTION update_updated_at()
RETURNS TRIGGER AS $$
BEGIN NEW.updated_at = NOW(); RETURN NEW; END;
$$ LANGUAGE plpgsql;


-- ═══════════════════════════════════════════════════════════════════════════
-- PART 3 — TABLES
-- ═══════════════════════════════════════════════════════════════════════════

-- ── 3.1 profiles ───────────────────────────────────────────────────────────
CREATE TABLE profiles (
  id                  UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name           TEXT NOT NULL,
  phone               TEXT,
  role                TEXT NOT NULL DEFAULT 'roofka'
                      CHECK (role IN ('nazim', 'roofka')),
  is_circle_incharge  BOOLEAN NOT NULL DEFAULT FALSE,
  is_bazm_incharge    BOOLEAN NOT NULL DEFAULT FALSE,
  is_pocket_incharge  BOOLEAN NOT NULL DEFAULT FALSE,
  department          TEXT CHECK (department IN ('general', 'finance', 'library'))
                      DEFAULT 'general',
  circle_id           UUID,
  pocket_id           UUID,
  handover_until      TIMESTAMPTZ,
  created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER profiles_updated_at
  BEFORE UPDATE ON profiles
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO profiles (id, full_name, role, department)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'full_name', 'New User'),
    COALESCE(NEW.raw_user_meta_data->>'role', 'roofka'),
    COALESCE(NEW.raw_user_meta_data->>'department', 'general')
  );
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION handle_new_user();

-- ── 3.2 circles ────────────────────────────────────────────────────────────
CREATE TABLE circles (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name          TEXT NOT NULL UNIQUE,
  description   TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER circles_updated_at
  BEFORE UPDATE ON circles
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

ALTER TABLE profiles
  ADD CONSTRAINT fk_profiles_circle
  FOREIGN KEY (circle_id) REFERENCES circles(id) ON DELETE SET NULL;

-- ── 3.3 pockets ────────────────────────────────────────────────────────────
CREATE TABLE pockets (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  circle_id     UUID NOT NULL REFERENCES circles(id) ON DELETE CASCADE,
  name          TEXT NOT NULL,
  description   TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (circle_id, name)
);

COMMENT ON COLUMN pockets.circle_id IS
  'Geographic grouping only. Authority belongs to Bazm In-Charge, not Circle In-Charge.';

CREATE INDEX idx_pockets_circle_id ON pockets(circle_id);

CREATE TRIGGER pockets_updated_at
  BEFORE UPDATE ON pockets
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

ALTER TABLE profiles
  ADD CONSTRAINT fk_profiles_pocket
  FOREIGN KEY (pocket_id) REFERENCES pockets(id) ON DELETE SET NULL;

-- ── 3.4 org_members ────────────────────────────────────────────────────────
CREATE TABLE org_members (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  profile_id    UUID REFERENCES profiles(id) ON DELETE SET NULL,
  member_type   TEXT NOT NULL CHECK (member_type IN ('circle', 'pocket')),
  circle_id     UUID REFERENCES circles(id) ON DELETE CASCADE,
  pocket_id     UUID REFERENCES pockets(id) ON DELETE CASCADE,
  full_name     TEXT NOT NULL,
  phone         TEXT,
  address       TEXT,
  dormant_email    TEXT,
  dormant_password TEXT,
  joined_date   DATE DEFAULT CURRENT_DATE,
  is_active     BOOLEAN NOT NULL DEFAULT TRUE,
  notes         TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT one_assignment CHECK (
    (member_type = 'circle' AND circle_id IS NOT NULL AND pocket_id IS NULL) OR
    (member_type = 'pocket' AND pocket_id IS NOT NULL AND circle_id IS NULL)
  )
);

CREATE INDEX idx_org_members_profile_id ON org_members(profile_id);
CREATE INDEX idx_org_members_circle_id  ON org_members(circle_id);
CREATE INDEX idx_org_members_pocket_id  ON org_members(pocket_id);
CREATE INDEX idx_org_members_type       ON org_members(member_type);

CREATE TRIGGER org_members_updated_at
  BEFORE UPDATE ON org_members
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- ── 3.5 member_engagement ──────────────────────────────────────────────────
CREATE TABLE member_engagement (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  entity_type     TEXT NOT NULL CHECK (entity_type IN ('profile', 'org_member')),
  entity_id       UUID NOT NULL,
  streak          INT NOT NULL DEFAULT 0,
  longest_streak  INT NOT NULL DEFAULT 0,
  last_attended   DATE,
  necki_points    INT NOT NULL DEFAULT 0,
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (entity_type, entity_id)
);

CREATE INDEX idx_engagement_entity ON member_engagement(entity_type, entity_id);

CREATE TRIGGER engagement_updated_at
  BEFORE UPDATE ON member_engagement
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- ── 3.6 circle_join_requests ───────────────────────────────────────────────
CREATE TABLE circle_join_requests (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  requester_id    UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  circle_id       UUID NOT NULL REFERENCES circles(id) ON DELETE CASCADE,
  status          TEXT NOT NULL DEFAULT 'pending'
                  CHECK (status IN ('pending', 'approved', 'rejected')),
  reviewed_by     UUID REFERENCES profiles(id),
  reviewed_at     TIMESTAMPTZ,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (requester_id, circle_id)
);

CREATE INDEX idx_circle_jr_circle_id    ON circle_join_requests(circle_id);
CREATE INDEX idx_circle_jr_requester_id ON circle_join_requests(requester_id);
CREATE INDEX idx_circle_jr_status       ON circle_join_requests(status);

-- ── 3.7 programs ───────────────────────────────────────────────────────────
CREATE TABLE programs (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  circle_id   UUID REFERENCES circles(id) ON DELETE CASCADE,
  pocket_id   UUID REFERENCES pockets(id) ON DELETE CASCADE,
  logged_by   UUID NOT NULL REFERENCES profiles(id),
  rudad_id    UUID,
  name        TEXT NOT NULL,
  held_on     DATE NOT NULL DEFAULT CURRENT_DATE,
  attendance  INT NOT NULL DEFAULT 0 CHECK (attendance >= 0),
  notes       TEXT,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT programs_one_source CHECK (
    (circle_id IS NOT NULL AND pocket_id IS NULL) OR
    (pocket_id IS NOT NULL AND circle_id IS NULL)
  )
);

CREATE INDEX idx_programs_circle_id ON programs(circle_id);
CREATE INDEX idx_programs_pocket_id ON programs(pocket_id);
CREATE INDEX idx_programs_held_on   ON programs(held_on);

-- ── 3.8 attendance_records ─────────────────────────────────────────────────
CREATE TABLE attendance_records (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  entity_type   TEXT NOT NULL CHECK (entity_type IN ('profile', 'org_member')),
  entity_id     UUID NOT NULL,
  program_id    UUID NOT NULL REFERENCES programs(id) ON DELETE CASCADE,
  marked_by     UUID NOT NULL REFERENCES profiles(id),
  attended_at   DATE NOT NULL DEFAULT CURRENT_DATE,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (entity_type, entity_id, program_id)
);

CREATE INDEX idx_attendance_entity  ON attendance_records(entity_type, entity_id);
CREATE INDEX idx_attendance_program ON attendance_records(program_id);

-- ── 3.9 rudad_reports (IS the reports system) ──────────────────────────────
-- NOTE: UNIQUE NULLS NOT DISTINCT requires PostgreSQL 15+.
CREATE TABLE rudad_reports (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  report_type     TEXT NOT NULL
                  CHECK (report_type IN ('circle', 'pocket', 'bazm_summary')),
  submitted_by    UUID NOT NULL REFERENCES profiles(id),
  circle_id       UUID REFERENCES circles(id) ON DELETE CASCADE,
  pocket_id       UUID REFERENCES pockets(id) ON DELETE CASCADE,
  month           INT NOT NULL CHECK (month BETWEEN 1 AND 12),
  year            INT NOT NULL,
  canvas_data     JSONB,
  status          TEXT NOT NULL DEFAULT 'draft'
                  CHECK (status IN ('draft', 'submitted', 'seen')),
  is_auto_aggregated BOOLEAN NOT NULL DEFAULT FALSE,
  submitted_at    TIMESTAMPTZ,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE NULLS NOT DISTINCT (report_type, circle_id, pocket_id, month, year)
);

CREATE INDEX idx_rudad_circle_id    ON rudad_reports(circle_id);
CREATE INDEX idx_rudad_pocket_id    ON rudad_reports(pocket_id);
CREATE INDEX idx_rudad_submitted_by ON rudad_reports(submitted_by);
CREATE INDEX idx_rudad_period       ON rudad_reports(year, month);

CREATE TRIGGER rudad_updated_at
  BEFORE UPDATE ON rudad_reports
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

ALTER TABLE programs
  ADD CONSTRAINT fk_programs_rudad
  FOREIGN KEY (rudad_id) REFERENCES rudad_reports(id) ON DELETE SET NULL;

-- ── 3.10 expenses ──────────────────────────────────────────────────────────
CREATE TABLE expenses (
  id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  expense_source        TEXT NOT NULL CHECK (expense_source IN ('circle', 'pocket', 'bazm', 'nazim')),
  logged_by             UUID NOT NULL REFERENCES profiles(id),
  circle_id             UUID REFERENCES circles(id) ON DELETE CASCADE,
  pocket_id             UUID REFERENCES pockets(id) ON DELETE CASCADE,
  amount                NUMERIC(10,2) NOT NULL CHECK (amount > 0),
  description           TEXT NOT NULL,
  category              TEXT,
  expense_date          DATE NOT NULL DEFAULT CURRENT_DATE,
  submitted_to_finance  BOOLEAN NOT NULL DEFAULT FALSE,
  submitted_at          TIMESTAMPTZ,
  notes                 TEXT,
  created_at            TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at            TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_expenses_logged_by ON expenses(logged_by);
CREATE INDEX idx_expenses_circle_id ON expenses(circle_id);
CREATE INDEX idx_expenses_pocket_id ON expenses(pocket_id);
CREATE INDEX idx_expenses_submitted ON expenses(submitted_to_finance);

CREATE TRIGGER expenses_updated_at
  BEFORE UPDATE ON expenses
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- ── 3.11 donation_types ────────────────────────────────────────────────────
CREATE TABLE donation_types (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name          TEXT NOT NULL UNIQUE,
  description   TEXT,
  is_active     BOOLEAN NOT NULL DEFAULT TRUE,
  sort_order    INT DEFAULT 0,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ── 3.12 donations ─────────────────────────────────────────────────────────
CREATE TABLE donations (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  logged_by         UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  donation_type_id  UUID NOT NULL REFERENCES donation_types(id),
  donor_name        TEXT NOT NULL,
  amount            NUMERIC(10, 2) NOT NULL CHECK (amount > 0),
  notes             TEXT,
  donated_at        DATE NOT NULL DEFAULT CURRENT_DATE,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at        TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_donations_logged_by  ON donations(logged_by);
CREATE INDEX idx_donations_donated_at ON donations(donated_at);
CREATE INDEX idx_donations_type       ON donations(donation_type_id);

CREATE TRIGGER donations_updated_at
  BEFORE UPDATE ON donations
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- ── 3.13 books ─────────────────────────────────────────────────────────────
CREATE TABLE books (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title           TEXT NOT NULL,
  author          TEXT,
  total_copies    INT NOT NULL DEFAULT 1 CHECK (total_copies >= 1),
  description     TEXT,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_books_title ON books(title);

CREATE TRIGGER books_updated_at
  BEFORE UPDATE ON books
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- ── 3.14 book_loans ────────────────────────────────────────────────────────
CREATE TABLE book_loans (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  book_id         UUID NOT NULL REFERENCES books(id) ON DELETE CASCADE,
  borrower_type   TEXT NOT NULL CHECK (borrower_type IN ('profile', 'org_member')),
  borrower_id     UUID NOT NULL,
  borrower_name   TEXT NOT NULL,
  issued_by       UUID NOT NULL REFERENCES profiles(id),
  issued_at       DATE NOT NULL DEFAULT CURRENT_DATE,
  due_date        DATE,
  returned_at     DATE,
  is_returned     BOOLEAN NOT NULL DEFAULT FALSE,
  notes           TEXT,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_book_loans_book_id     ON book_loans(book_id);
CREATE INDEX idx_book_loans_borrower    ON book_loans(borrower_type, borrower_id);
CREATE INDEX idx_book_loans_is_returned ON book_loans(is_returned);

CREATE TRIGGER book_loans_updated_at
  BEFORE UPDATE ON book_loans
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- ── 3.15 wall_posts ────────────────────────────────────────────────────────
CREATE TABLE wall_posts (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  posted_by   UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  wall_type   TEXT NOT NULL CHECK (wall_type IN ('circle', 'pocket')),
  circle_id   UUID REFERENCES circles(id) ON DELETE CASCADE,
  pocket_id   UUID REFERENCES pockets(id) ON DELETE CASCADE,
  content     TEXT NOT NULL,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT wall_posts_one_scope CHECK (
    (wall_type = 'circle' AND circle_id IS NOT NULL AND pocket_id IS NULL) OR
    (wall_type = 'pocket' AND pocket_id IS NOT NULL AND circle_id IS NULL)
  )
);

CREATE INDEX idx_wall_posts_circle ON wall_posts(circle_id);
CREATE INDEX idx_wall_posts_pocket ON wall_posts(pocket_id);

-- ── 3.16 announcements ─────────────────────────────────────────────────────
CREATE TABLE announcements (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  posted_by   UUID NOT NULL REFERENCES profiles(id),
  title       TEXT NOT NULL,
  content     TEXT NOT NULL,
  target      TEXT NOT NULL DEFAULT 'all'
              CHECK (target IN ('all', 'circle', 'pocket', 'roofka_only')),
  target_id   UUID,
  is_active   BOOLEAN NOT NULL DEFAULT TRUE,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ── 3.17 tasks ─────────────────────────────────────────────────────────────
CREATE TABLE tasks (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  created_by    UUID NOT NULL REFERENCES profiles(id),
  assigned_to   UUID REFERENCES profiles(id),
  title         TEXT NOT NULL,
  description   TEXT,
  due_date      DATE,
  is_completed  BOOLEAN NOT NULL DEFAULT FALSE,
  completed_at  TIMESTAMPTZ,
  scope         TEXT NOT NULL DEFAULT 'personal'
                CHECK (scope IN ('personal', 'circle', 'pocket', 'org')),
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER tasks_updated_at
  BEFORE UPDATE ON tasks
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- ── 3.18 ceremonial titles ─────────────────────────────────────────────────
CREATE TABLE ceremonial_titles (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name        TEXT NOT NULL UNIQUE,
  description TEXT,
  is_custom   BOOLEAN NOT NULL DEFAULT FALSE,
  created_by  UUID REFERENCES profiles(id),
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE member_title_assignments (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title_id    UUID NOT NULL REFERENCES ceremonial_titles(id) ON DELETE CASCADE,
  entity_type TEXT NOT NULL CHECK (entity_type IN ('profile', 'org_member')),
  entity_id   UUID NOT NULL,
  assigned_by UUID NOT NULL REFERENCES profiles(id),
  assigned_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (title_id, entity_type, entity_id)
);

-- ── 3.19 pocket → circle promotion ─────────────────────────────────────────
CREATE TABLE pocket_to_circle_requests (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  org_member_id   UUID NOT NULL REFERENCES org_members(id) ON DELETE CASCADE,
  from_pocket_id  UUID NOT NULL REFERENCES pockets(id) ON DELETE CASCADE,
  to_circle_id    UUID NOT NULL REFERENCES circles(id) ON DELETE CASCADE,
  initiated_by    UUID NOT NULL REFERENCES profiles(id),
  status          TEXT NOT NULL DEFAULT 'pending'
                  CHECK (status IN ('pending', 'accepted', 'rejected')),
  reviewed_by     UUID REFERENCES profiles(id),
  reviewed_at     TIMESTAMPTZ,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ── 3.20 audit_log ─────────────────────────────────────────────────────────
CREATE TABLE audit_log (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  actor_id      UUID NOT NULL REFERENCES profiles(id),
  actor_name    TEXT NOT NULL,
  action        TEXT NOT NULL,
  target_table  TEXT,
  target_id     UUID,
  details       JSONB,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_audit_actor   ON audit_log(actor_id);
CREATE INDEX idx_audit_action  ON audit_log(action);
CREATE INDEX idx_audit_created ON audit_log(created_at);

-- ── 3.21 gamification ──────────────────────────────────────────────────────
CREATE TABLE achievements (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  code        TEXT NOT NULL UNIQUE,
  name        TEXT NOT NULL,
  description TEXT,
  icon        TEXT,
  points      INT NOT NULL DEFAULT 0,
  is_major    BOOLEAN NOT NULL DEFAULT FALSE
);

CREATE TABLE member_achievements (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  entity_type     TEXT NOT NULL CHECK (entity_type IN ('profile', 'org_member')),
  entity_id       UUID NOT NULL,
  achievement_id  UUID NOT NULL REFERENCES achievements(id),
  earned_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (entity_type, entity_id, achievement_id)
);

CREATE TABLE weekly_challenges (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title         TEXT NOT NULL,
  description   TEXT,
  target        INT NOT NULL,
  reward_points INT NOT NULL DEFAULT 0,
  week_start    DATE NOT NULL,
  week_end      DATE NOT NULL
);

-- ── 3.22 incharge notes (private) ──────────────────────────────────────────
CREATE TABLE incharge_notes (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  author_id   UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  entity_type TEXT NOT NULL CHECK (entity_type IN ('profile', 'org_member', 'circle', 'pocket')),
  entity_id   UUID NOT NULL,
  content     TEXT NOT NULL,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER incharge_notes_updated_at
  BEFORE UPDATE ON incharge_notes
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();


-- ═══════════════════════════════════════════════════════════════════════════
-- PART 4 — HELPER FUNCTIONS
-- Defined BEFORE the views and policies that call them.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION is_nazim()
RETURNS BOOLEAN AS $$
  SELECT EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'nazim');
$$ LANGUAGE sql SECURITY DEFINER STABLE;

CREATE OR REPLACE FUNCTION is_circle_incharge()
RETURNS BOOLEAN AS $$
  SELECT EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND is_circle_incharge = TRUE);
$$ LANGUAGE sql SECURITY DEFINER STABLE;

CREATE OR REPLACE FUNCTION is_bazm_incharge()
RETURNS BOOLEAN AS $$
  SELECT EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND is_bazm_incharge = TRUE);
$$ LANGUAGE sql SECURITY DEFINER STABLE;

CREATE OR REPLACE FUNCTION is_pocket_incharge()
RETURNS BOOLEAN AS $$
  SELECT EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND is_pocket_incharge = TRUE);
$$ LANGUAGE sql SECURITY DEFINER STABLE;

CREATE OR REPLACE FUNCTION is_finance_roofka()
RETURNS BOOLEAN AS $$
  SELECT EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND department = 'finance');
$$ LANGUAGE sql SECURITY DEFINER STABLE;

CREATE OR REPLACE FUNCTION is_library_roofka()
RETURNS BOOLEAN AS $$
  SELECT EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND department = 'library');
$$ LANGUAGE sql SECURITY DEFINER STABLE;

CREATE OR REPLACE FUNCTION my_circle_id()
RETURNS UUID AS $$
  SELECT circle_id FROM profiles WHERE id = auth.uid();
$$ LANGUAGE sql SECURITY DEFINER STABLE;

CREATE OR REPLACE FUNCTION my_pocket_id()
RETURNS UUID AS $$
  SELECT pocket_id FROM profiles WHERE id = auth.uid();
$$ LANGUAGE sql SECURITY DEFINER STABLE;

-- ── Atomic role assignment ─────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION assign_role(
  p_profile_id  UUID,
  p_new_role    TEXT,
  p_circle_id   UUID DEFAULT NULL,
  p_pocket_id   UUID DEFAULT NULL
) RETURNS VOID AS $$
BEGIN
  IF NOT is_nazim() THEN
    RAISE EXCEPTION 'Only Nazim can assign roles';
  END IF;

  IF p_new_role = 'circle_incharge' AND p_circle_id IS NOT NULL THEN
    UPDATE profiles SET is_circle_incharge = FALSE
    WHERE circle_id = p_circle_id AND is_circle_incharge = TRUE AND id != p_profile_id;
  END IF;

  IF p_new_role = 'pocket_incharge' AND p_pocket_id IS NOT NULL THEN
    UPDATE profiles SET is_pocket_incharge = FALSE
    WHERE pocket_id = p_pocket_id AND is_pocket_incharge = TRUE AND id != p_profile_id;
  END IF;

  IF p_new_role = 'bazm_incharge' THEN
    UPDATE profiles SET is_bazm_incharge = FALSE
    WHERE is_bazm_incharge = TRUE AND id != p_profile_id;
  END IF;

  UPDATE profiles SET
    is_circle_incharge = (p_new_role = 'circle_incharge'),
    is_bazm_incharge   = (p_new_role = 'bazm_incharge'),
    is_pocket_incharge = (p_new_role = 'pocket_incharge'),
    department = CASE
      WHEN p_new_role = 'finance' THEN 'finance'
      WHEN p_new_role = 'library' THEN 'library'
      ELSE 'general'
    END,
    circle_id = CASE WHEN p_circle_id IS NOT NULL THEN p_circle_id ELSE circle_id END,
    pocket_id = CASE WHEN p_pocket_id IS NOT NULL THEN p_pocket_id ELSE pocket_id END
  WHERE id = p_profile_id;

  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id, details)
  SELECT auth.uid(), p.full_name, 'role_assigned', 'profiles', p_profile_id,
    jsonb_build_object('new_role', p_new_role, 'circle_id', p_circle_id, 'pocket_id', p_pocket_id)
  FROM profiles p WHERE p.id = auth.uid();
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ── Streak recalculation ───────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION recalculate_engagement(
  p_entity_type TEXT,
  p_entity_id   UUID
) RETURNS VOID AS $$
DECLARE
  current_streak INT := 0;
  max_streak     INT := 0;
  prev_date      DATE := NULL;
  rec            RECORD;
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
      EXIT;
    END IF;
    prev_date := rec.held_on;
  END LOOP;

  INSERT INTO member_engagement (entity_type, entity_id, streak, longest_streak, last_attended)
  VALUES (p_entity_type, p_entity_id, current_streak, max_streak,
    (SELECT MAX(p.held_on) FROM attendance_records ar
     JOIN programs p ON p.id = ar.program_id
     WHERE ar.entity_type = p_entity_type AND ar.entity_id = p_entity_id))
  ON CONFLICT (entity_type, entity_id) DO UPDATE SET
    streak         = current_streak,
    longest_streak = GREATEST(member_engagement.longest_streak, max_streak),
    last_attended  = EXCLUDED.last_attended,
    updated_at     = NOW();
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION trigger_recalculate_engagement()
RETURNS TRIGGER AS $$
BEGIN
  PERFORM recalculate_engagement(NEW.entity_type, NEW.entity_id);
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER after_attendance_insert
  AFTER INSERT ON attendance_records
  FOR EACH ROW EXECUTE FUNCTION trigger_recalculate_engagement();


-- ═══════════════════════════════════════════════════════════════════════════
-- PART 5 — VIEWS
--
-- ⚠️ DEVIATION FROM SPEC (security fix, deliberate):
-- BUILD_01 §24 creates these as plain views. In PostgreSQL a view executes
-- with its OWNER's privileges by default, which BYPASSES RLS entirely — so
-- `rudad_summary` would expose every report to every authenticated caller,
-- defeating the policies in PART 7. `security_invoker = true` makes the view
-- run as the CALLER, so RLS applies. Requires PostgreSQL 15+.
-- ═══════════════════════════════════════════════════════════════════════════

CREATE VIEW books_availability WITH (security_invoker = true) AS
SELECT
  b.id, b.title, b.author, b.total_copies,
  COUNT(bl.id) FILTER (WHERE bl.is_returned = FALSE) AS copies_on_loan,
  b.total_copies - COUNT(bl.id) FILTER (WHERE bl.is_returned = FALSE) AS copies_available
FROM books b
LEFT JOIN book_loans bl ON bl.book_id = b.id
GROUP BY b.id;

CREATE VIEW monthly_donation_summary WITH (security_invoker = true) AS
SELECT
  dt.name AS donation_type,
  DATE_TRUNC('month', d.donated_at) AS month,
  d.logged_by,
  SUM(d.amount) AS total_amount,
  COUNT(d.id) AS entry_count
FROM donations d
JOIN donation_types dt ON dt.id = d.donation_type_id
GROUP BY dt.name, DATE_TRUNC('month', d.donated_at), d.logged_by;

CREATE VIEW rudad_summary WITH (security_invoker = true) AS
SELECT
  rr.id,
  rr.report_type,
  rr.month,
  rr.year,
  rr.status,
  rr.submitted_at,
  p.full_name AS submitted_by_name,
  c.name  AS circle_name,
  pk.name AS pocket_name,
  COUNT(prog.id) AS program_count,
  COALESCE(SUM(prog.attendance), 0) AS total_attendance
FROM rudad_reports rr
JOIN profiles p ON p.id = rr.submitted_by
LEFT JOIN circles c  ON c.id  = rr.circle_id
LEFT JOIN pockets pk ON pk.id = rr.pocket_id
LEFT JOIN programs prog ON prog.rudad_id = rr.id
GROUP BY rr.id, p.full_name, c.name, pk.name;


-- ═══════════════════════════════════════════════════════════════════════════
-- PART 6 — ENABLE RLS
--
-- ⚠️ DEVIATION FROM SPEC (security fix, deliberate):
-- BUILD_01 §28 omits weekly_challenges. A table without RLS is fully readable
-- AND writable through the anon key via PostgREST, so leaving it off would
-- expose it publicly. Added here for consistency with every sibling table.
-- ═══════════════════════════════════════════════════════════════════════════

ALTER TABLE profiles                  ENABLE ROW LEVEL SECURITY;
ALTER TABLE circles                   ENABLE ROW LEVEL SECURITY;
ALTER TABLE pockets                   ENABLE ROW LEVEL SECURITY;
ALTER TABLE org_members               ENABLE ROW LEVEL SECURITY;
ALTER TABLE member_engagement         ENABLE ROW LEVEL SECURITY;
ALTER TABLE circle_join_requests      ENABLE ROW LEVEL SECURITY;
ALTER TABLE programs                  ENABLE ROW LEVEL SECURITY;
ALTER TABLE attendance_records        ENABLE ROW LEVEL SECURITY;
ALTER TABLE rudad_reports             ENABLE ROW LEVEL SECURITY;
ALTER TABLE expenses                  ENABLE ROW LEVEL SECURITY;
ALTER TABLE donation_types            ENABLE ROW LEVEL SECURITY;
ALTER TABLE donations                 ENABLE ROW LEVEL SECURITY;
ALTER TABLE books                     ENABLE ROW LEVEL SECURITY;
ALTER TABLE book_loans                ENABLE ROW LEVEL SECURITY;
ALTER TABLE wall_posts                ENABLE ROW LEVEL SECURITY;
ALTER TABLE announcements             ENABLE ROW LEVEL SECURITY;
ALTER TABLE tasks                     ENABLE ROW LEVEL SECURITY;
ALTER TABLE ceremonial_titles         ENABLE ROW LEVEL SECURITY;
ALTER TABLE member_title_assignments  ENABLE ROW LEVEL SECURITY;
ALTER TABLE pocket_to_circle_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit_log                 ENABLE ROW LEVEL SECURITY;
ALTER TABLE achievements              ENABLE ROW LEVEL SECURITY;
ALTER TABLE member_achievements       ENABLE ROW LEVEL SECURITY;
ALTER TABLE incharge_notes            ENABLE ROW LEVEL SECURITY;
ALTER TABLE weekly_challenges         ENABLE ROW LEVEL SECURITY;  -- added, see note


-- ═══════════════════════════════════════════════════════════════════════════
-- PART 7 — RLS POLICIES (BUILD_01 §29)
-- ═══════════════════════════════════════════════════════════════════════════

-- ── PROFILES ───────────────────────────────────────────────────────────────
CREATE POLICY "profiles_select_own"       ON profiles FOR SELECT USING (auth.uid() = id);
CREATE POLICY "profiles_select_nazim"     ON profiles FOR SELECT USING (is_nazim());
CREATE POLICY "profiles_select_circle_ic" ON profiles FOR SELECT
  USING (is_circle_incharge() AND circle_id = my_circle_id());
CREATE POLICY "profiles_select_bazm_ic"   ON profiles FOR SELECT
  USING (is_bazm_incharge());
CREATE POLICY "profiles_update_own"       ON profiles FOR UPDATE USING (auth.uid() = id);
CREATE POLICY "profiles_update_nazim"     ON profiles FOR UPDATE USING (is_nazim());

-- ── CIRCLES ────────────────────────────────────────────────────────────────
CREATE POLICY "circles_select_all"   ON circles FOR SELECT USING (auth.uid() IS NOT NULL);
CREATE POLICY "circles_insert_nazim" ON circles FOR INSERT WITH CHECK (is_nazim());
CREATE POLICY "circles_update_nazim" ON circles FOR UPDATE USING (is_nazim());
CREATE POLICY "circles_delete_nazim" ON circles FOR DELETE USING (is_nazim());

-- ── POCKETS ────────────────────────────────────────────────────────────────
CREATE POLICY "pockets_select_all"        ON pockets FOR SELECT USING (auth.uid() IS NOT NULL);
CREATE POLICY "pockets_insert_nazim"      ON pockets FOR INSERT WITH CHECK (is_nazim());
CREATE POLICY "pockets_update_bazm_nazim" ON pockets FOR UPDATE
  USING (is_nazim() OR is_bazm_incharge());
CREATE POLICY "pockets_delete_nazim"      ON pockets FOR DELETE USING (is_nazim());

-- ── ORG MEMBERS ────────────────────────────────────────────────────────────
-- Circle IC has ZERO authority over pocket members (CLAUDE.md rule 17):
-- read-only via om_select_circle_ic_pocket_readonly, and the member_type
-- guard on insert/update blocks all writes.
CREATE POLICY "om_select_own"       ON org_members FOR SELECT USING (profile_id = auth.uid());
CREATE POLICY "om_select_nazim"     ON org_members FOR SELECT USING (is_nazim());
CREATE POLICY "om_select_circle_ic" ON org_members FOR SELECT
  USING (is_circle_incharge() AND circle_id = my_circle_id() AND member_type = 'circle');
CREATE POLICY "om_select_circle_ic_pocket_readonly" ON org_members FOR SELECT
  USING (is_circle_incharge() AND member_type = 'pocket' AND
    pocket_id IN (SELECT id FROM pockets WHERE circle_id = my_circle_id()));
CREATE POLICY "om_select_bazm_ic"   ON org_members FOR SELECT
  USING (is_bazm_incharge() AND member_type = 'pocket');
CREATE POLICY "om_select_pocket_ic" ON org_members FOR SELECT
  USING (is_pocket_incharge() AND pocket_id = my_pocket_id());
CREATE POLICY "om_insert_incharge"  ON org_members FOR INSERT
  WITH CHECK (is_nazim() OR is_bazm_incharge() OR is_pocket_incharge() OR
    (is_circle_incharge() AND member_type = 'circle'));
CREATE POLICY "om_update_incharge"  ON org_members FOR UPDATE
  USING (is_nazim() OR is_bazm_incharge() OR is_pocket_incharge() OR
    (is_circle_incharge() AND member_type = 'circle'));

-- ── CIRCLE JOIN REQUESTS ───────────────────────────────────────────────────
-- Nazim NEVER sees join requests (CLAUDE.md rule 16) — deliberately no policy.
CREATE POLICY "cjr_select_own"       ON circle_join_requests FOR SELECT
  USING (requester_id = auth.uid());
CREATE POLICY "cjr_select_circle_ic" ON circle_join_requests FOR SELECT
  USING (is_circle_incharge() AND circle_id = my_circle_id());
CREATE POLICY "cjr_insert_own"       ON circle_join_requests FOR INSERT
  WITH CHECK (requester_id = auth.uid());
CREATE POLICY "cjr_update_circle_ic" ON circle_join_requests FOR UPDATE
  USING (is_circle_incharge() AND circle_id = my_circle_id());

-- ── PROGRAMS ───────────────────────────────────────────────────────────────
CREATE POLICY "prog_select_nazim"     ON programs FOR SELECT USING (is_nazim());
CREATE POLICY "prog_select_circle_ic" ON programs FOR SELECT
  USING (is_circle_incharge() AND circle_id = my_circle_id());
CREATE POLICY "prog_select_bazm_ic"   ON programs FOR SELECT USING (is_bazm_incharge());
CREATE POLICY "prog_select_pocket_ic" ON programs FOR SELECT
  USING (is_pocket_incharge() AND pocket_id = my_pocket_id());
CREATE POLICY "prog_insert"           ON programs FOR INSERT
  WITH CHECK (logged_by = auth.uid() AND
    (is_nazim() OR is_circle_incharge() OR is_bazm_incharge() OR is_pocket_incharge()));
CREATE POLICY "prog_update"           ON programs FOR UPDATE
  USING (logged_by = auth.uid() AND
    (is_nazim() OR is_circle_incharge() OR is_bazm_incharge() OR is_pocket_incharge()));

-- ── RUDAD REPORTS ──────────────────────────────────────────────────────────
CREATE POLICY "rudad_select_own"       ON rudad_reports FOR SELECT USING (submitted_by = auth.uid());
CREATE POLICY "rudad_select_nazim"     ON rudad_reports FOR SELECT USING (is_nazim());
CREATE POLICY "rudad_select_circle_ic" ON rudad_reports FOR SELECT
  USING (is_circle_incharge() AND circle_id = my_circle_id());
CREATE POLICY "rudad_select_bazm_ic"   ON rudad_reports FOR SELECT USING (is_bazm_incharge());
CREATE POLICY "rudad_insert"           ON rudad_reports FOR INSERT
  WITH CHECK (submitted_by = auth.uid() AND
    (is_circle_incharge() OR is_bazm_incharge() OR is_pocket_incharge() OR is_nazim()));
CREATE POLICY "rudad_update_own"       ON rudad_reports FOR UPDATE USING (submitted_by = auth.uid());

-- ── EXPENSES ───────────────────────────────────────────────────────────────
-- Finance sees ONLY submitted_to_finance = TRUE (CLAUDE.md rule 19).
CREATE POLICY "exp_select_nazim"       ON expenses FOR SELECT USING (is_nazim());
CREATE POLICY "exp_select_circle_own"  ON expenses FOR SELECT
  USING (is_circle_incharge() AND expense_source = 'circle' AND logged_by = auth.uid());
CREATE POLICY "exp_select_bazm"        ON expenses FOR SELECT
  USING (is_bazm_incharge() AND expense_source IN ('pocket', 'bazm'));
CREATE POLICY "exp_select_pocket_own"  ON expenses FOR SELECT
  USING (is_pocket_incharge() AND expense_source = 'pocket' AND logged_by = auth.uid());
CREATE POLICY "exp_select_finance"     ON expenses FOR SELECT
  USING (is_finance_roofka() AND submitted_to_finance = TRUE);
CREATE POLICY "exp_insert"             ON expenses FOR INSERT
  WITH CHECK (logged_by = auth.uid() AND
    (is_nazim() OR is_circle_incharge() OR is_bazm_incharge() OR is_pocket_incharge()));
CREATE POLICY "exp_update_bazm_submit" ON expenses FOR UPDATE
  USING (is_bazm_incharge() OR is_circle_incharge() OR logged_by = auth.uid() OR is_nazim());

-- ── DONATIONS ──────────────────────────────────────────────────────────────
CREATE POLICY "don_select_finance" ON donations FOR SELECT USING (is_finance_roofka());
CREATE POLICY "don_select_nazim"   ON donations FOR SELECT USING (is_nazim());
CREATE POLICY "don_insert_finance" ON donations FOR INSERT WITH CHECK (is_finance_roofka());
CREATE POLICY "don_update_finance" ON donations FOR UPDATE USING (is_finance_roofka());

-- ── DONATION TYPES ─────────────────────────────────────────────────────────
CREATE POLICY "dtype_select_all"   ON donation_types FOR SELECT USING (auth.uid() IS NOT NULL);
CREATE POLICY "dtype_write_nazim"  ON donation_types FOR INSERT WITH CHECK (is_nazim());
CREATE POLICY "dtype_update_nazim" ON donation_types FOR UPDATE USING (is_nazim());

-- ── BOOKS & LOANS ──────────────────────────────────────────────────────────
CREATE POLICY "books_access"  ON books FOR ALL USING (is_library_roofka() OR is_nazim());
CREATE POLICY "loans_select"  ON book_loans FOR SELECT USING (is_library_roofka() OR is_nazim());
CREATE POLICY "loans_insert"  ON book_loans FOR INSERT WITH CHECK (is_library_roofka());
CREATE POLICY "loans_update"  ON book_loans FOR UPDATE USING (is_library_roofka() OR is_nazim());

-- ── WALL POSTS ─────────────────────────────────────────────────────────────
-- ⚠️ DEVIATION FROM SPEC (bug fix, deliberate):
-- BUILD_01 §29 reads `(profile_id = auth.uid() AND circle_id IN (...))`, but
-- wall_posts has NO profile_id column — the poster column is `posted_by`.
-- As written this policy fails to create: "column profile_id does not exist".
-- Substituting `posted_by` would ALSO be wrong: it would restrict members to
-- seeing only their OWN posts, which defeats the purpose of a shared wall.
-- The intent is "a member sees the wall of the circle they belong to", so the
-- erroneous conjunct is dropped and the circle-membership test is kept.
CREATE POLICY "wall_select_circle" ON wall_posts FOR SELECT
  USING (wall_type = 'circle' AND (
    is_nazim() OR
    (is_circle_incharge() AND circle_id = my_circle_id()) OR
    (circle_id IN (SELECT circle_id FROM profiles WHERE id = auth.uid()))
  ));
CREATE POLICY "wall_select_pocket" ON wall_posts FOR SELECT
  USING (wall_type = 'pocket' AND (
    is_nazim() OR
    is_bazm_incharge() OR
    (is_pocket_incharge() AND pocket_id = my_pocket_id()) OR
    (pocket_id IN (SELECT pocket_id FROM org_members WHERE profile_id = auth.uid()))
  ));
CREATE POLICY "wall_insert" ON wall_posts FOR INSERT WITH CHECK (posted_by = auth.uid());

-- ── AUDIT LOG ──────────────────────────────────────────────────────────────
CREATE POLICY "audit_select_nazim" ON audit_log FOR SELECT USING (is_nazim());
CREATE POLICY "audit_insert_any"   ON audit_log FOR INSERT WITH CHECK (auth.uid() IS NOT NULL);

-- ── INCHARGE NOTES ─────────────────────────────────────────────────────────
CREATE POLICY "notes_own" ON incharge_notes FOR ALL USING (author_id = auth.uid());

-- ── ACHIEVEMENTS ───────────────────────────────────────────────────────────
CREATE POLICY "achievements_select"   ON achievements FOR SELECT USING (auth.uid() IS NOT NULL);
CREATE POLICY "member_ach_select_own" ON member_achievements FOR SELECT
  USING (entity_id = auth.uid() OR is_nazim());

-- ── POCKET TO CIRCLE REQUESTS ──────────────────────────────────────────────
CREATE POLICY "ptc_select"      ON pocket_to_circle_requests FOR SELECT
  USING (is_bazm_incharge() OR is_circle_incharge() OR is_nazim());
CREATE POLICY "ptc_insert_bazm" ON pocket_to_circle_requests FOR INSERT
  WITH CHECK (is_bazm_incharge());
CREATE POLICY "ptc_update"      ON pocket_to_circle_requests FOR UPDATE
  USING (is_circle_incharge() OR is_nazim());


-- ═══════════════════════════════════════════════════════════════════════════
-- PART 8 — SEED DATA
-- ═══════════════════════════════════════════════════════════════════════════

INSERT INTO donation_types (name, description, sort_order) VALUES
  ('General Donation', 'General voluntary donations', 1),
  ('Zakat',            'Obligatory annual almsgiving', 2),
  ('Amanat',           'Funds held in trust',          3);

INSERT INTO ceremonial_titles (name, description, is_custom) VALUES
  ('Rawabit', 'Pre-defined ceremonial title — display only, no system effect', FALSE);

-- OPTIONAL BACKFILL — only if PART 0 showed existing auth.users.
-- PART 1 dropped their profile rows, and handle_new_user() fires only on NEW
-- signups, so without this they can log in but have no profile and the app
-- will treat them as unknown. Uncomment to recreate profiles for them:
--
-- INSERT INTO profiles (id, full_name, role, department)
-- SELECT u.id,
--        COALESCE(u.raw_user_meta_data->>'full_name', u.email, 'New User'),
--        COALESCE(u.raw_user_meta_data->>'role', 'roofka'),
--        COALESCE(u.raw_user_meta_data->>'department', 'general')
-- FROM auth.users u
-- WHERE NOT EXISTS (SELECT 1 FROM profiles p WHERE p.id = u.id);
--
-- Then promote yourself to Nazim (assign_role() requires an existing Nazim,
-- so the very first one must be set directly):
-- UPDATE profiles SET role = 'nazim' WHERE id = 'YOUR-AUTH-USER-UUID';


-- ═══════════════════════════════════════════════════════════════════════════
-- PART 9 — ⚠️ UNRESOLVED GAP IN THE SPEC — READ THIS
--
-- BUILD_01 §28 enables RLS on 24 tables, but §29 only writes policies for 16.
-- In PostgreSQL, RLS enabled + zero policies = DENY ALL. Not "open" — DENIED,
-- silently, for every user including Nazim.
--
-- These six tables will be completely inaccessible from the app:
--
--   member_engagement         → streaks/Necki points unreadable (breaks BUILD_10)
--   attendance_records        → attendance cannot be marked (breaks BUILD_09)
--   announcements             → announcements never load (breaks BUILD_04 banner)
--   tasks                     → task list always empty
--   ceremonial_titles         → titles unreadable
--   member_title_assignments  → title assignment impossible
--
-- I have NOT invented policies for these, because access rules are a security
-- decision and guessing them is how data leaks. Proposed minimal policies are
-- below, COMMENTED OUT, mirroring the patterns already used above. Review them,
-- tell me if the access model is right, and I will enable them.
--
-- Note attendance_records is the worst of the six: the after_attendance_insert
-- trigger means a blocked INSERT also silently stops all streak calculation.
-- ═══════════════════════════════════════════════════════════════════════════

-- CREATE POLICY "eng_select_own"   ON member_engagement FOR SELECT
--   USING (entity_type = 'profile' AND entity_id = auth.uid());
-- CREATE POLICY "eng_select_staff" ON member_engagement FOR SELECT
--   USING (is_nazim() OR is_circle_incharge() OR is_bazm_incharge() OR is_pocket_incharge());
-- CREATE POLICY "eng_write_system" ON member_engagement FOR ALL
--   USING (is_nazim() OR is_circle_incharge() OR is_bazm_incharge() OR is_pocket_incharge());

-- CREATE POLICY "att_select_staff" ON attendance_records FOR SELECT
--   USING (is_nazim() OR is_circle_incharge() OR is_bazm_incharge() OR is_pocket_incharge()
--          OR (entity_type = 'profile' AND entity_id = auth.uid()));
-- CREATE POLICY "att_insert_staff" ON attendance_records FOR INSERT
--   WITH CHECK (marked_by = auth.uid() AND
--     (is_nazim() OR is_circle_incharge() OR is_bazm_incharge() OR is_pocket_incharge()));
-- CREATE POLICY "att_delete_staff" ON attendance_records FOR DELETE
--   USING (is_nazim() OR is_circle_incharge() OR is_bazm_incharge() OR is_pocket_incharge());

-- CREATE POLICY "ann_select_all"   ON announcements FOR SELECT
--   USING (auth.uid() IS NOT NULL AND is_active = TRUE);
-- CREATE POLICY "ann_write_nazim"  ON announcements FOR ALL USING (is_nazim());

-- CREATE POLICY "tasks_own"        ON tasks FOR ALL
--   USING (created_by = auth.uid() OR assigned_to = auth.uid());
-- CREATE POLICY "tasks_nazim"      ON tasks FOR ALL USING (is_nazim());

-- CREATE POLICY "titles_select"    ON ceremonial_titles FOR SELECT USING (auth.uid() IS NOT NULL);
-- CREATE POLICY "titles_write"     ON ceremonial_titles FOR ALL USING (is_nazim());

-- CREATE POLICY "mta_select"       ON member_title_assignments FOR SELECT USING (auth.uid() IS NOT NULL);
-- CREATE POLICY "mta_write"        ON member_title_assignments FOR ALL
--   USING (is_nazim() OR is_circle_incharge() OR is_bazm_incharge());

-- weekly_challenges has RLS enabled in PART 6 but no policy either:
-- CREATE POLICY "wc_select_all"    ON weekly_challenges FOR SELECT USING (auth.uid() IS NOT NULL);
-- CREATE POLICY "wc_write_nazim"   ON weekly_challenges FOR ALL USING (is_nazim());


-- ═══════════════════════════════════════════════════════════════════════════
-- PART 10 — VERIFY (run after PART 8)
-- ═══════════════════════════════════════════════════════════════════════════

-- Expect 25 tables.
SELECT COUNT(*) AS tables_created
FROM information_schema.tables
WHERE table_schema = 'public' AND table_type = 'BASE TABLE';

-- Any table with RLS on but no policy is DENY-ALL. Expect the 7 from PART 9
-- until you enable those policies; anything else is a mistake.
SELECT c.relname AS rls_on_but_no_policy
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relkind = 'r' AND c.relrowsecurity
  AND NOT EXISTS (SELECT 1 FROM pg_policy p WHERE p.polrelid = c.oid)
ORDER BY 1;

-- Legacy tables must be gone. Expect zero rows.
SELECT table_name AS legacy_still_present
FROM information_schema.tables
WHERE table_schema = 'public' AND table_name IN ('members', 'reports', 'join_requests');

-- Functions must exist. Expect 11.
SELECT COUNT(*) AS helper_functions
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname IN (
  'is_nazim','is_circle_incharge','is_bazm_incharge','is_pocket_incharge',
  'is_finance_roofka','is_library_roofka','my_circle_id','my_pocket_id',
  'assign_role','recalculate_engagement','update_updated_at');
