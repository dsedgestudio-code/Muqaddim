# BUILD_01 — Supabase Schema

Run the SQL in this file in order in the Supabase SQL editor.
Do not skip sections. Do not run out of order.

Acceptance criteria: all tables exist, all RLS policies active, all helper functions callable, `assign_role()` executes without error.

---

## ARCHITECTURE DECISIONS

**Members vs Profiles:** Two separate tables with a clear contract:
- `profiles` = everyone with an app account (Nazim, all Roofka, Circle members who registered)
- `org_members` = all organisation members including pocket members who may not have app accounts (`profile_id` nullable)
- Streaks and engagement live in `member_engagement` — covers both types via `entity_type` + `entity_id`

**Reports vs Rudad:** They are the same system. `rudad_reports` IS the reports table. There is no separate generic reports table.

**Roles:** `role` column is either `'nazim'` or `'roofka'`. System responsibilities are boolean flags. This is intentional — it keeps RLS simple and role checks fast.

---

## 1. Extensions

```sql
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
```

---

## 2. Profiles Table

```sql
CREATE TABLE profiles (
  id                  UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name           TEXT NOT NULL,
  phone               TEXT,
  -- System role: nazim or roofka (roofka = any non-nazim with app account)
  role                TEXT NOT NULL DEFAULT 'roofka'
                      CHECK (role IN ('nazim', 'roofka')),
  -- Responsibility flags (only meaningful when role = 'roofka')
  is_circle_incharge  BOOLEAN NOT NULL DEFAULT FALSE,
  is_bazm_incharge    BOOLEAN NOT NULL DEFAULT FALSE,
  is_pocket_incharge  BOOLEAN NOT NULL DEFAULT FALSE,
  -- Department (for Finance and Library Roofka)
  department          TEXT CHECK (department IN ('general', 'finance', 'library'))
                      DEFAULT 'general',
  -- Org assignments
  circle_id           UUID,   -- FK added after circles table
  pocket_id           UUID,   -- FK added after pockets table
  -- Handover overlap (when new person takes role, 24hr grace period)
  handover_until      TIMESTAMPTZ,
  -- Timestamps
  created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE OR REPLACE FUNCTION update_updated_at()
RETURNS TRIGGER AS $$
BEGIN NEW.updated_at = NOW(); RETURN NEW; END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER profiles_updated_at
  BEFORE UPDATE ON profiles
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- Auto-create profile on signup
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
```

---

## 3. Circles Table

```sql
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
```

---

## 4. Pockets Table

```sql
-- circle_id here = geographic grouping ONLY
-- Does NOT give Circle In-Charge any authority over pockets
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
```

---

## 5. Org Members Table

Unified table for all org members — both pocket members and circle members.
Pocket members may not have app accounts (profile_id nullable).
Circle members always have app accounts (profile_id not null) — they self-registered.

```sql
CREATE TABLE org_members (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  -- NULL = pocket member without app account
  profile_id    UUID REFERENCES profiles(id) ON DELETE SET NULL,
  -- Member type
  member_type   TEXT NOT NULL CHECK (member_type IN ('circle', 'pocket')),
  -- Assignment — one of these will be set based on member_type
  circle_id     UUID REFERENCES circles(id) ON DELETE CASCADE,
  pocket_id     UUID REFERENCES pockets(id) ON DELETE CASCADE,
  -- Personal info (denormalised for offline access and pocket members without profiles)
  full_name     TEXT NOT NULL,
  phone         TEXT,
  address       TEXT,
  -- Dormant credentials (pocket members added without accounts)
  dormant_email    TEXT,  -- generated email, usable if they install app later
  dormant_password TEXT,  -- hashed; only used for account activation
  -- Status
  joined_date   DATE DEFAULT CURRENT_DATE,
  is_active     BOOLEAN NOT NULL DEFAULT TRUE,
  notes         TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  -- A person can only be in one pocket or one circle at a time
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
```

---

## 6. Member Engagement Table

Unified streak and gamification data for both profile-based and member-based entities.

```sql
CREATE TABLE member_engagement (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  -- Who this belongs to
  entity_type     TEXT NOT NULL CHECK (entity_type IN ('profile', 'org_member')),
  entity_id       UUID NOT NULL,  -- profile.id or org_member.id
  -- Streak data
  streak          INT NOT NULL DEFAULT 0,
  longest_streak  INT NOT NULL DEFAULT 0,
  last_attended   DATE,
  -- Necki points (private — never shown publicly)
  necki_points    INT NOT NULL DEFAULT 0,
  -- Timestamps
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (entity_type, entity_id)
);

CREATE INDEX idx_engagement_entity ON member_engagement(entity_type, entity_id);

CREATE TRIGGER engagement_updated_at
  BEFORE UPDATE ON member_engagement
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();
```

---

## 7. Circle Join Requests Table

Only for circle membership. Pockets have NO join request flow — members are added directly.

```sql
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
```

---

## 8. Programs Table

```sql
CREATE TABLE programs (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  -- Source — one of these set, not both
  circle_id   UUID REFERENCES circles(id) ON DELETE CASCADE,
  pocket_id   UUID REFERENCES pockets(id) ON DELETE CASCADE,
  logged_by   UUID NOT NULL REFERENCES profiles(id),
  rudad_id    UUID,   -- FK added after rudad_reports table; links to monthly Rudad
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
```

---

## 9. Attendance Records Table

```sql
CREATE TABLE attendance_records (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  -- Who attended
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
```

---

## 10. Rudad Reports Table (= Reports System)

Rudad IS the reporting system. This single table handles all report types.

```sql
CREATE TABLE rudad_reports (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  report_type     TEXT NOT NULL
                  CHECK (report_type IN ('circle', 'pocket', 'bazm_summary')),
  -- Submitter
  submitted_by    UUID NOT NULL REFERENCES profiles(id),
  -- Scope
  circle_id       UUID REFERENCES circles(id) ON DELETE CASCADE,
  pocket_id       UUID REFERENCES pockets(id) ON DELETE CASCADE,
  -- Period
  month           INT NOT NULL CHECK (month BETWEEN 1 AND 12),
  year            INT NOT NULL,
  -- Rudad canvas data (stored as JSON from WebView)
  canvas_data     JSONB,
  -- Status
  status          TEXT NOT NULL DEFAULT 'draft'
                  CHECK (status IN ('draft', 'submitted', 'seen')),
  -- For bazm_summary: auto-aggregated from pocket reports
  is_auto_aggregated BOOLEAN NOT NULL DEFAULT FALSE,
  submitted_at    TIMESTAMPTZ,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  -- One report per type per period per scope
  UNIQUE NULLS NOT DISTINCT (report_type, circle_id, pocket_id, month, year)
);

CREATE INDEX idx_rudad_circle_id    ON rudad_reports(circle_id);
CREATE INDEX idx_rudad_pocket_id    ON rudad_reports(pocket_id);
CREATE INDEX idx_rudad_submitted_by ON rudad_reports(submitted_by);
CREATE INDEX idx_rudad_period       ON rudad_reports(year, month);

CREATE TRIGGER rudad_updated_at
  BEFORE UPDATE ON rudad_reports
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- Add FK on programs → rudad_reports
ALTER TABLE programs
  ADD CONSTRAINT fk_programs_rudad
  FOREIGN KEY (rudad_id) REFERENCES rudad_reports(id) ON DELETE SET NULL;
```

---

## 11. Expenses Table

```sql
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
  -- Pocket expense flow: pocket IC logs → Bazm IC reviews → submitted to Finance
  submitted_to_finance  BOOLEAN NOT NULL DEFAULT FALSE,
  submitted_at          TIMESTAMPTZ,
  notes                 TEXT,
  created_at            TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at            TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_expenses_logged_by    ON expenses(logged_by);
CREATE INDEX idx_expenses_circle_id    ON expenses(circle_id);
CREATE INDEX idx_expenses_pocket_id    ON expenses(pocket_id);
CREATE INDEX idx_expenses_submitted    ON expenses(submitted_to_finance);

CREATE TRIGGER expenses_updated_at
  BEFORE UPDATE ON expenses
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();
```

---

## 12. Donation Types Table

```sql
CREATE TABLE donation_types (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name          TEXT NOT NULL UNIQUE,
  description   TEXT,
  is_active     BOOLEAN NOT NULL DEFAULT TRUE,
  sort_order    INT DEFAULT 0,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO donation_types (name, description, sort_order) VALUES
  ('General Donation', 'General voluntary donations', 1),
  ('Zakat', 'Obligatory annual almsgiving', 2),
  ('Amanat', 'Funds held in trust', 3);
```

---

## 13. Donations Table

```sql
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
```

---

## 14. Books Table

```sql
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
```

---

## 15. Book Loans Table

Borrower = any org member (profile or org_member without app account).

```sql
CREATE TABLE book_loans (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  book_id         UUID NOT NULL REFERENCES books(id) ON DELETE CASCADE,
  -- Borrower: use entity_type to handle both types
  borrower_type   TEXT NOT NULL CHECK (borrower_type IN ('profile', 'org_member')),
  borrower_id     UUID NOT NULL,
  borrower_name   TEXT NOT NULL,  -- denormalised for display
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
```

---

## 16. Wall Posts Table

```sql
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
```

---

## 17. Announcements Table

```sql
CREATE TABLE announcements (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  posted_by   UUID NOT NULL REFERENCES profiles(id),
  title       TEXT NOT NULL,
  content     TEXT NOT NULL,
  target      TEXT NOT NULL DEFAULT 'all'
              CHECK (target IN ('all', 'circle', 'pocket', 'roofka_only')),
  target_id   UUID,  -- circle_id or pocket_id when target is specific
  is_active   BOOLEAN NOT NULL DEFAULT TRUE,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
```

---

## 18. Tasks Table

```sql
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
```

---

## 19. Ceremonial Titles Table

```sql
CREATE TABLE ceremonial_titles (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name        TEXT NOT NULL UNIQUE,
  description TEXT,
  is_custom   BOOLEAN NOT NULL DEFAULT FALSE,  -- TRUE = created by Nazim, FALSE = pre-defined
  created_by  UUID REFERENCES profiles(id),
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Pre-defined ceremonial titles
INSERT INTO ceremonial_titles (name, description, is_custom) VALUES
  ('Rawabit', 'Pre-defined ceremonial title — display only, no system effect', FALSE);

CREATE TABLE member_title_assignments (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title_id    UUID NOT NULL REFERENCES ceremonial_titles(id) ON DELETE CASCADE,
  -- Can be assigned to profile or org_member
  entity_type TEXT NOT NULL CHECK (entity_type IN ('profile', 'org_member')),
  entity_id   UUID NOT NULL,
  assigned_by UUID NOT NULL REFERENCES profiles(id),
  assigned_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (title_id, entity_type, entity_id)
);
```

---

## 20. Pocket-to-Circle Promotion Table

When Bazm IC promotes a pocket member to a circle, Circle IC must accept.

```sql
CREATE TABLE pocket_to_circle_requests (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  org_member_id   UUID NOT NULL REFERENCES org_members(id) ON DELETE CASCADE,
  from_pocket_id  UUID NOT NULL REFERENCES pockets(id) ON DELETE CASCADE,
  to_circle_id    UUID NOT NULL REFERENCES circles(id) ON DELETE CASCADE,
  initiated_by    UUID NOT NULL REFERENCES profiles(id),  -- Bazm IC
  status          TEXT NOT NULL DEFAULT 'pending'
                  CHECK (status IN ('pending', 'accepted', 'rejected')),
  reviewed_by     UUID REFERENCES profiles(id),  -- Circle IC or Nazim
  reviewed_at     TIMESTAMPTZ,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
```

---

## 21. Audit Log Table

```sql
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

CREATE INDEX idx_audit_actor    ON audit_log(actor_id);
CREATE INDEX idx_audit_action   ON audit_log(action);
CREATE INDEX idx_audit_created  ON audit_log(created_at);
```

---

## 22. Gamification Tables

```sql
CREATE TABLE achievements (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  code        TEXT NOT NULL UNIQUE,
  name        TEXT NOT NULL,
  description TEXT,
  icon        TEXT,
  points      INT NOT NULL DEFAULT 0,
  is_major    BOOLEAN NOT NULL DEFAULT FALSE  -- TRUE = full-screen overlay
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
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title       TEXT NOT NULL,
  description TEXT,
  target      INT NOT NULL,
  reward_points INT NOT NULL DEFAULT 0,
  week_start  DATE NOT NULL,
  week_end    DATE NOT NULL
);
```

---

## 23. Incharge Notes (Private)

```sql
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
```

---

## 24. Useful Views

```sql
-- Books availability
CREATE VIEW books_availability AS
SELECT
  b.id, b.title, b.author, b.total_copies,
  COUNT(bl.id) FILTER (WHERE bl.is_returned = FALSE) AS copies_on_loan,
  b.total_copies - COUNT(bl.id) FILTER (WHERE bl.is_returned = FALSE) AS copies_available
FROM books b
LEFT JOIN book_loans bl ON bl.book_id = b.id
GROUP BY b.id;

-- Monthly donation summary
CREATE VIEW monthly_donation_summary AS
SELECT
  dt.name AS donation_type,
  DATE_TRUNC('month', d.donated_at) AS month,
  d.logged_by,
  SUM(d.amount) AS total_amount,
  COUNT(d.id) AS entry_count
FROM donations d
JOIN donation_types dt ON dt.id = d.donation_type_id
GROUP BY dt.name, DATE_TRUNC('month', d.donated_at), d.logged_by;

-- Rudad summary (Nazim view)
CREATE VIEW rudad_summary AS
SELECT
  rr.id,
  rr.report_type,
  rr.month,
  rr.year,
  rr.status,
  rr.submitted_at,
  p.full_name AS submitted_by_name,
  c.name AS circle_name,
  pk.name AS pocket_name,
  COUNT(prog.id) AS program_count,
  COALESCE(SUM(prog.attendance), 0) AS total_attendance
FROM rudad_reports rr
JOIN profiles p ON p.id = rr.submitted_by
LEFT JOIN circles c ON c.id = rr.circle_id
LEFT JOIN pockets pk ON pk.id = rr.pocket_id
LEFT JOIN programs prog ON prog.rudad_id = rr.id
GROUP BY rr.id, p.full_name, c.name, pk.name;
```

---

## 25. Helper Functions

```sql
-- Role checkers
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

-- Scope helpers
CREATE OR REPLACE FUNCTION my_circle_id()
RETURNS UUID AS $$
  SELECT circle_id FROM profiles WHERE id = auth.uid();
$$ LANGUAGE sql SECURITY DEFINER STABLE;

CREATE OR REPLACE FUNCTION my_pocket_id()
RETURNS UUID AS $$
  SELECT pocket_id FROM profiles WHERE id = auth.uid();
$$ LANGUAGE sql SECURITY DEFINER STABLE;
```

---

## 26. Atomic Role Assignment Function

```sql
CREATE OR REPLACE FUNCTION assign_role(
  p_profile_id  UUID,
  p_new_role    TEXT,  -- 'circle_incharge' | 'bazm_incharge' | 'pocket_incharge' | 'finance' | 'library' | 'roofka'
  p_circle_id   UUID DEFAULT NULL,
  p_pocket_id   UUID DEFAULT NULL
) RETURNS VOID AS $$
BEGIN
  -- Only Nazim can call this — enforce in application layer too
  IF NOT is_nazim() THEN
    RAISE EXCEPTION 'Only Nazim can assign roles';
  END IF;

  -- Atomically remove old holder of same role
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

  -- Assign new role (all flags reset first, then relevant one set)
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

  -- Audit
  INSERT INTO audit_log (actor_id, actor_name, action, target_table, target_id, details)
  SELECT auth.uid(), p.full_name, 'role_assigned', 'profiles', p_profile_id,
    jsonb_build_object('new_role', p_new_role, 'circle_id', p_circle_id, 'pocket_id', p_pocket_id)
  FROM profiles p WHERE p.id = auth.uid();
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
```

---

## 27. Streak Recalculation Function

```sql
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

-- Trigger on attendance insert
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
```

---

## 28. Enable RLS

```sql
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
```

---

## 29. RLS Policies

```sql
-- PROFILES
CREATE POLICY "profiles_select_own"        ON profiles FOR SELECT USING (auth.uid() = id);
CREATE POLICY "profiles_select_nazim"      ON profiles FOR SELECT USING (is_nazim());
CREATE POLICY "profiles_select_circle_ic"  ON profiles FOR SELECT
  USING (is_circle_incharge() AND circle_id = my_circle_id());
CREATE POLICY "profiles_select_bazm_ic"    ON profiles FOR SELECT
  USING (is_bazm_incharge());  -- Bazm IC can see all pocket member profiles
CREATE POLICY "profiles_update_own"        ON profiles FOR UPDATE USING (auth.uid() = id);
CREATE POLICY "profiles_update_nazim"      ON profiles FOR UPDATE USING (is_nazim());

-- CIRCLES (everyone authenticated can read — needed for join flow)
CREATE POLICY "circles_select_all"   ON circles FOR SELECT USING (auth.uid() IS NOT NULL);
CREATE POLICY "circles_insert_nazim" ON circles FOR INSERT WITH CHECK (is_nazim());
CREATE POLICY "circles_update_nazim" ON circles FOR UPDATE USING (is_nazim());
CREATE POLICY "circles_delete_nazim" ON circles FOR DELETE USING (is_nazim());

-- POCKETS
CREATE POLICY "pockets_select_all"            ON pockets FOR SELECT USING (auth.uid() IS NOT NULL);
CREATE POLICY "pockets_insert_nazim"          ON pockets FOR INSERT WITH CHECK (is_nazim());
CREATE POLICY "pockets_update_bazm_nazim"     ON pockets FOR UPDATE
  USING (is_nazim() OR is_bazm_incharge());
CREATE POLICY "pockets_delete_nazim"          ON pockets FOR DELETE USING (is_nazim());

-- ORG MEMBERS
CREATE POLICY "om_select_own"          ON org_members FOR SELECT USING (profile_id = auth.uid());
CREATE POLICY "om_select_nazim"        ON org_members FOR SELECT USING (is_nazim());
CREATE POLICY "om_select_circle_ic"    ON org_members FOR SELECT
  USING (is_circle_incharge() AND circle_id = my_circle_id() AND member_type = 'circle');
CREATE POLICY "om_select_circle_ic_pocket_readonly" ON org_members FOR SELECT
  USING (is_circle_incharge() AND member_type = 'pocket' AND
    pocket_id IN (SELECT id FROM pockets WHERE circle_id = my_circle_id()));
CREATE POLICY "om_select_bazm_ic"      ON org_members FOR SELECT
  USING (is_bazm_incharge() AND member_type = 'pocket');
CREATE POLICY "om_select_pocket_ic"    ON org_members FOR SELECT
  USING (is_pocket_incharge() AND pocket_id = my_pocket_id());
CREATE POLICY "om_insert_incharge"     ON org_members FOR INSERT
  WITH CHECK (is_nazim() OR is_bazm_incharge() OR is_pocket_incharge() OR
    (is_circle_incharge() AND member_type = 'circle'));
CREATE POLICY "om_update_incharge"     ON org_members FOR UPDATE
  USING (is_nazim() OR is_bazm_incharge() OR is_pocket_incharge() OR
    (is_circle_incharge() AND member_type = 'circle'));
-- Circle IC CANNOT insert/update/delete pocket members — enforced by member_type check above

-- CIRCLE JOIN REQUESTS (NO pocket join requests exist)
CREATE POLICY "cjr_select_own"        ON circle_join_requests FOR SELECT
  USING (requester_id = auth.uid());
CREATE POLICY "cjr_select_circle_ic"  ON circle_join_requests FOR SELECT
  USING (is_circle_incharge() AND circle_id = my_circle_id());
-- Nazim does NOT see join requests — no policy for Nazim here
CREATE POLICY "cjr_insert_own"        ON circle_join_requests FOR INSERT
  WITH CHECK (requester_id = auth.uid());
CREATE POLICY "cjr_update_circle_ic"  ON circle_join_requests FOR UPDATE
  USING (is_circle_incharge() AND circle_id = my_circle_id());

-- PROGRAMS
CREATE POLICY "prog_select_nazim"      ON programs FOR SELECT USING (is_nazim());
CREATE POLICY "prog_select_circle_ic"  ON programs FOR SELECT
  USING (is_circle_incharge() AND circle_id = my_circle_id());
CREATE POLICY "prog_select_bazm_ic"    ON programs FOR SELECT
  USING (is_bazm_incharge());  -- all pocket programs
CREATE POLICY "prog_select_pocket_ic"  ON programs FOR SELECT
  USING (is_pocket_incharge() AND pocket_id = my_pocket_id());
CREATE POLICY "prog_insert"            ON programs FOR INSERT
  WITH CHECK (logged_by = auth.uid() AND
    (is_nazim() OR is_circle_incharge() OR is_bazm_incharge() OR is_pocket_incharge()));
CREATE POLICY "prog_update"            ON programs FOR UPDATE
  USING (logged_by = auth.uid() AND
    (is_nazim() OR is_circle_incharge() OR is_bazm_incharge() OR is_pocket_incharge()));

-- RUDAD REPORTS
CREATE POLICY "rudad_select_own"       ON rudad_reports FOR SELECT USING (submitted_by = auth.uid());
CREATE POLICY "rudad_select_nazim"     ON rudad_reports FOR SELECT USING (is_nazim());
CREATE POLICY "rudad_select_circle_ic" ON rudad_reports FOR SELECT
  USING (is_circle_incharge() AND circle_id = my_circle_id());
CREATE POLICY "rudad_select_bazm_ic"   ON rudad_reports FOR SELECT
  USING (is_bazm_incharge());
CREATE POLICY "rudad_insert"           ON rudad_reports FOR INSERT
  WITH CHECK (submitted_by = auth.uid() AND
    (is_circle_incharge() OR is_bazm_incharge() OR is_pocket_incharge() OR is_nazim()));
CREATE POLICY "rudad_update_own"       ON rudad_reports FOR UPDATE USING (submitted_by = auth.uid());

-- EXPENSES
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

-- DONATIONS
CREATE POLICY "don_select_finance"    ON donations FOR SELECT USING (is_finance_roofka());
CREATE POLICY "don_select_nazim"      ON donations FOR SELECT USING (is_nazim());
CREATE POLICY "don_insert_finance"    ON donations FOR INSERT WITH CHECK (is_finance_roofka());
CREATE POLICY "don_update_finance"    ON donations FOR UPDATE USING (is_finance_roofka());

-- DONATION TYPES
CREATE POLICY "dtype_select_all"      ON donation_types FOR SELECT USING (auth.uid() IS NOT NULL);
CREATE POLICY "dtype_write_nazim"     ON donation_types FOR INSERT WITH CHECK (is_nazim());
CREATE POLICY "dtype_update_nazim"    ON donation_types FOR UPDATE USING (is_nazim());

-- BOOKS & LOANS
CREATE POLICY "books_access"          ON books FOR ALL
  USING (is_library_roofka() OR is_nazim());
CREATE POLICY "loans_select"          ON book_loans FOR SELECT USING (is_library_roofka() OR is_nazim());
CREATE POLICY "loans_insert"          ON book_loans FOR INSERT WITH CHECK (is_library_roofka());
CREATE POLICY "loans_update"          ON book_loans FOR UPDATE USING (is_library_roofka() OR is_nazim());

-- WALL POSTS
CREATE POLICY "wall_select_circle"    ON wall_posts FOR SELECT
  USING (wall_type = 'circle' AND (
    is_nazim() OR
    (is_circle_incharge() AND circle_id = my_circle_id()) OR
    (profile_id = auth.uid() AND circle_id IN (SELECT circle_id FROM profiles WHERE id = auth.uid()))
  ));
CREATE POLICY "wall_select_pocket"    ON wall_posts FOR SELECT
  USING (wall_type = 'pocket' AND (
    is_nazim() OR
    is_bazm_incharge() OR
    (is_pocket_incharge() AND pocket_id = my_pocket_id()) OR
    (pocket_id IN (SELECT pocket_id FROM org_members WHERE profile_id = auth.uid()))
  ));
CREATE POLICY "wall_insert"           ON wall_posts FOR INSERT
  WITH CHECK (posted_by = auth.uid());

-- AUDIT LOG (Nazim read-only)
CREATE POLICY "audit_select_nazim"    ON audit_log FOR SELECT USING (is_nazim());
CREATE POLICY "audit_insert_any"      ON audit_log FOR INSERT WITH CHECK (auth.uid() IS NOT NULL);

-- INCHARGE NOTES (private to author)
CREATE POLICY "notes_own"             ON incharge_notes FOR ALL USING (author_id = auth.uid());

-- ACHIEVEMENTS (everyone can read their own)
CREATE POLICY "achievements_select"   ON achievements FOR SELECT USING (auth.uid() IS NOT NULL);
CREATE POLICY "member_ach_select_own" ON member_achievements FOR SELECT
  USING (entity_id = auth.uid() OR is_nazim());

-- POCKET TO CIRCLE REQUESTS
CREATE POLICY "ptc_select"            ON pocket_to_circle_requests FOR SELECT
  USING (is_bazm_incharge() OR is_circle_incharge() OR is_nazim());
CREATE POLICY "ptc_insert_bazm"       ON pocket_to_circle_requests FOR INSERT
  WITH CHECK (is_bazm_incharge());
CREATE POLICY "ptc_update"            ON pocket_to_circle_requests FOR UPDATE
  USING (is_circle_incharge() OR is_nazim());
```

---

## 30. Auth Settings (Supabase Dashboard)

Set in Authentication → Settings:
- Access Token Expiry: `43200` seconds (12 hours)
- Refresh Token Expiry: `1036800` seconds (12 days)

---

## Acceptance Criteria

- [ ] All tables created with no SQL errors
- [ ] All RLS policies active — verify in Supabase dashboard
- [ ] `is_nazim()` returns TRUE when called as Nazim user
- [ ] `assign_role()` executes without error
- [ ] `recalculate_engagement()` executes without error
- [ ] No join request policies exist for Nazim on `circle_join_requests`
- [ ] Circle IC cannot INSERT/UPDATE on `org_members` where `member_type = 'pocket'`
