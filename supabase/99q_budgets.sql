-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — BUDGETS PER CIRCLE / POCKET / BAZM
--
-- Run AFTER 99p_realtime.sql. IDEMPOTENT — safe to replay.
--
-- Implements `06_SCREENS_FINANCE.md` § "Budget per Circle/Pocket", the last
-- section of the Finance spec with no code behind it at all:
--
--   Set by Nazim in Circles/Bazm management screens.
--   Finance sees: budget per circle, actual spent, remaining.
--   Extension request flow:
--     1. Circle/Pocket IC goes over budget → notification sent to Nazim
--     2. Nazim approves/denies from their Finance view
--     3. If approved: new budget limit logged, Finance sees updated limit
--     4. Extension logged in audit trail
--
-- ⚠️ A BUDGET IS A CEILING, NOT A LOCK. Nothing here refuses an expense for
-- being over budget. A pocket that has already spent the money has spent it,
-- and a database that refuses to record the truth produces books that do not
-- match reality — which is worse than an overspend everyone can see. Going
-- over raises a flag and a notification; it never blocks the write.
--
-- ⚠️ NO CLIENT WRITES. Every table here is SELECT-only from the client and
-- every change goes through an RPC. Setting a budget and approving an
-- extension both have to write an audit row in the SAME transaction as the
-- change, and a client-side UPDATE cannot be made to do that.
--
-- ⚠️ IF 99e IS EVER REPLAYED, REPLAY THIS FILE AFTER IT. 99e recreates
-- `budgets_write` (a direct client write path that skips the audit log) and
-- re-grants `authenticated` table-wide INSERT/UPDATE/DELETE on both tables in
-- its §7 sweep. This file is what takes both back off. Same hazard as 99a/99b.
-- ═══════════════════════════════════════════════════════════════════════════

-- ── §1. Tables ─────────────────────────────────────────────────────────────
--
-- ⚠️ THESE TABLES ALREADY EXIST. `99e_finance.sql` §3 shipped stub versions of
-- both — "the minimum the described flow needs, and nothing more" — with a
-- DIFFERENT column name (`scope_type`, not `scope`), no bazm scope, a NOT NULL
-- `scope_id`, and nowhere to record what a request was measured against.
--
-- So this is a MIGRATION, not a fresh create. `CREATE TABLE IF NOT EXISTS`
-- silently does nothing when the table is already there, which is exactly how
-- the first draft of this file died with `column "scope" does not exist` at the
-- first index: the create was skipped and the index named a column that only
-- the new shape has.
--
-- Both halves below are written to be correct in both directions — on a
-- database carrying 99e's stubs, and on one that has neither table.

CREATE TABLE IF NOT EXISTS budgets (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),

  -- 'bazm' is the whole pocket network under one Bazm In-Charge, so it is a
  -- singleton and carries no scope_id. Circles and pockets each carry theirs.
  scope       TEXT NOT NULL CHECK (scope IN ('circle', 'pocket', 'bazm')),
  scope_id    UUID,

  year        INT  NOT NULL CHECK (year BETWEEN 2020 AND 2100),
  month       INT  NOT NULL CHECK (month BETWEEN 1 AND 12),

  amount      NUMERIC(10,2) NOT NULL CHECK (amount >= 0),

  set_by      UUID NOT NULL REFERENCES profiles(id),
  note        TEXT,

  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS budget_extension_requests (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),

  scope             TEXT NOT NULL CHECK (scope IN ('circle', 'pocket', 'bazm')),
  scope_id          UUID,
  year              INT  NOT NULL CHECK (year BETWEEN 2020 AND 2100),
  month             INT  NOT NULL CHECK (month BETWEEN 1 AND 12),

  requested_by      UUID NOT NULL REFERENCES profiles(id),

  -- Snapshotted, not joined. The Nazim deciding this next week must see the
  -- ceiling as it stood when the request was made, not as it stands now.
  current_amount    NUMERIC(10,2) NOT NULL DEFAULT 0,
  requested_amount  NUMERIC(10,2) NOT NULL CHECK (requested_amount > 0),

  reason            TEXT NOT NULL,

  status            TEXT NOT NULL DEFAULT 'pending'
                    CHECK (status IN ('pending', 'approved', 'rejected')),
  decided_by        UUID REFERENCES profiles(id),
  decided_at        TIMESTAMPTZ,
  decision_note     TEXT,

  created_at        TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ── §1a. Migrate 99e's shape into this one ─────────────────────────────────
--
-- Every step is guarded, so this block is a no-op on a database that already
-- has the new shape and a full migration on one carrying 99e's. No row is
-- dropped: an organisation that set budgets under the old schema keeps them.

DO $mig$
DECLARE
  t         TEXT;
  v_orphans INT;
BEGIN
  -- ── §1a-0. Converge `scope_type` → `scope` on BOTH budget tables ─────────
  --
  -- ⚠️ THIS LOOP REPLACES A GUARD THAT COULD NOT SELF-HEAL, AND THAT MATTERS.
  --
  -- The original was:
  --
  --   IF EXISTS (scope_type) AND NOT EXISTS (scope)
  --   THEN ALTER TABLE budgets RENAME COLUMN scope_type TO scope;
  --
  -- The `NOT EXISTS (scope)` half is what makes the statement re-runnable. It
  -- is also what made it unrecoverable: once `scope` existed by ANY route
  -- other than the rename, the rename was skipped forever and `scope_type`
  -- stayed behind as a NOT NULL column that nothing writes.
  --
  -- That is not hypothetical. It happened on the owner's database — almost
  -- certainly from a hand-applied `ALTER TABLE budgets ADD COLUMN scope` used
  -- to get past this very file's earlier `42703: column "scope" does not
  -- exist` failure. The tell was column ORDER: a renamed column keeps its
  -- position, and `scope` had been appended to the end of the table. Every
  -- `set_budget()` INSERT then died with:
  --
  --   23502  null value in column "scope_type" violates not-null constraint
  --
  -- and the budget feature had never once worked.
  --
  -- The lesson worth keeping: A MIGRATION GUARDED ON THE ABSENCE OF ITS OWN
  -- DESTINATION IS IDEMPOTENT BUT NOT CONVERGENT. It is safe to replay and
  -- powerless to repair. Guard on the state you want to LEAVE, not on the
  -- state you expect to find.
  --
  -- So: if both columns exist, carry anything only `scope_type` knows across,
  -- then drop it. If only `scope_type` exists, rename. If only `scope` does,
  -- there is nothing to do. All three paths end in the same shape.

  FOREACH t IN ARRAY ARRAY['budgets', 'budget_extension_requests'] LOOP

    IF EXISTS (SELECT 1 FROM information_schema.columns
                WHERE table_schema = 'public' AND table_name = t
                  AND column_name = 'scope_type')
    THEN
      IF EXISTS (SELECT 1 FROM information_schema.columns
                  WHERE table_schema = 'public' AND table_name = t
                    AND column_name = 'scope')
      THEN
        -- Both present. Rows written before `scope` existed hold their value
        -- in `scope_type` only; dropping first would discard them silently.
        EXECUTE format(
          'UPDATE %I SET scope = scope_type
            WHERE scope IS NULL AND scope_type IS NOT NULL', t);

        -- ⚠️ Counted INTO a variable, not tested with FOUND: a bare EXECUTE of
        -- a SELECT does not set FOUND in PL/pgSQL, so `IF FOUND` would read
        -- whatever the previous statement left behind and silently pass.
        EXECUTE format('SELECT COUNT(*) FROM %I WHERE scope IS NULL', t)
          INTO v_orphans;

        IF v_orphans > 0 THEN
          RAISE EXCEPTION
            '% has % row(s) with no scope in either column — inspect them by '
            'hand before re-running this patch', t, v_orphans;
        END IF;

        EXECUTE format('ALTER TABLE %I DROP COLUMN scope_type', t);
        RAISE NOTICE
          '%.scope_type dropped (both columns were present — repaired)', t;
      ELSE
        EXECUTE format('ALTER TABLE %I RENAME COLUMN scope_type TO scope', t);
        RAISE NOTICE '%.scope_type renamed to scope', t;
      END IF;
    END IF;

    -- Whichever path ran, `scope` must be NOT NULL. A column added by hand
    -- would have been nullable, and set_budget() relies on the constraint.
    IF EXISTS (SELECT 1 FROM information_schema.columns
                WHERE table_schema = 'public' AND table_name = t
                  AND column_name = 'scope' AND is_nullable = 'YES')
    THEN
      EXECUTE format('ALTER TABLE %I ALTER COLUMN scope SET NOT NULL', t);
    END IF;

  END LOOP;

  -- ── budgets ──────────────────────────────────────────────────────────────

  ALTER TABLE budgets ADD COLUMN IF NOT EXISTS note TEXT;
  ALTER TABLE budgets ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ
    NOT NULL DEFAULT NOW();

  -- The bazm budget is a singleton and carries no scope_id.
  ALTER TABLE budgets ALTER COLUMN scope_id DROP NOT NULL;

  -- Renaming a column does NOT rename the constraints that mention it, so the
  -- old CHECK is still called `budgets_scope_type_check` and still refuses
  -- 'bazm'. Drop whichever name is present, then add the widened one.
  ALTER TABLE budgets DROP CONSTRAINT IF EXISTS budgets_scope_type_check;
  ALTER TABLE budgets DROP CONSTRAINT IF EXISTS budgets_scope_check;
  ALTER TABLE budgets ADD CONSTRAINT budgets_scope_check
    CHECK (scope IN ('circle', 'pocket', 'bazm'));

  -- 99e's UNIQUE (scope_type, scope_id, month, year) cannot express "one bazm
  -- budget per month" once scope_id is nullable — two NULLs are never equal in
  -- SQL. The partial indexes below replace it.
  ALTER TABLE budgets
    DROP CONSTRAINT IF EXISTS budgets_scope_type_scope_id_month_year_key;

  ALTER TABLE budgets DROP CONSTRAINT IF EXISTS budgets_scope_id_shape;
  ALTER TABLE budgets ADD CONSTRAINT budgets_scope_id_shape CHECK (
    (scope IN ('circle', 'pocket') AND scope_id IS NOT NULL)
    OR (scope = 'bazm' AND scope_id IS NULL)
  );

  -- ── budget_extension_requests ────────────────────────────────────────────

  -- `scope_type` on this table is handled by the convergence loop in §1a-0.

  -- 99e called these `reviewed_*`. Same meaning, and renaming keeps whatever
  -- decisions were already recorded rather than stranding them in dead columns
  -- beside two empty new ones.
  --
  -- Convergent, for the same reason as §1a-0: if BOTH names somehow exist, the
  -- old one is drained into the new and dropped rather than left behind. The
  -- `reviewed_*` columns are nullable, so a stranded pair here would not have
  -- broken inserts the way `scope_type` did — but it would have quietly hidden
  -- every decision recorded before the split, which is its own kind of wrong.
  IF EXISTS (SELECT 1 FROM information_schema.columns
              WHERE table_schema = 'public'
                AND table_name = 'budget_extension_requests'
                AND column_name = 'reviewed_by')
  THEN
    IF EXISTS (SELECT 1 FROM information_schema.columns
                WHERE table_schema = 'public'
                  AND table_name = 'budget_extension_requests'
                  AND column_name = 'decided_by')
    THEN
      UPDATE budget_extension_requests
         SET decided_by = reviewed_by, decided_at = reviewed_at
       WHERE decided_by IS NULL AND reviewed_by IS NOT NULL;
      ALTER TABLE budget_extension_requests DROP COLUMN reviewed_by;
      ALTER TABLE budget_extension_requests DROP COLUMN reviewed_at;
      RAISE NOTICE 'budget_extension_requests.reviewed_* merged into decided_*';
    ELSE
      ALTER TABLE budget_extension_requests RENAME COLUMN reviewed_by TO decided_by;
      ALTER TABLE budget_extension_requests RENAME COLUMN reviewed_at TO decided_at;
    END IF;
  END IF;

  ALTER TABLE budget_extension_requests
    ADD COLUMN IF NOT EXISTS current_amount NUMERIC(10,2) NOT NULL DEFAULT 0;
  ALTER TABLE budget_extension_requests
    ADD COLUMN IF NOT EXISTS decision_note TEXT;

  ALTER TABLE budget_extension_requests ALTER COLUMN scope_id DROP NOT NULL;

  -- `reason` was nullable in 99e and is required here — the Nazim is being
  -- asked to approve a spend, and "why" is the whole of what they are judging.
  -- Backfill before tightening, or the ALTER fails on any existing NULL.
  UPDATE budget_extension_requests
     SET reason = '(no reason recorded)'
   WHERE reason IS NULL OR TRIM(reason) = '';
  ALTER TABLE budget_extension_requests ALTER COLUMN reason SET NOT NULL;

  ALTER TABLE budget_extension_requests
    DROP CONSTRAINT IF EXISTS budget_extension_requests_scope_type_check;
  ALTER TABLE budget_extension_requests
    DROP CONSTRAINT IF EXISTS budget_extension_requests_scope_check;
  ALTER TABLE budget_extension_requests
    ADD CONSTRAINT budget_extension_requests_scope_check
    CHECK (scope IN ('circle', 'pocket', 'bazm'));

  ALTER TABLE budget_extension_requests DROP CONSTRAINT IF EXISTS ber_scope_id_shape;
  ALTER TABLE budget_extension_requests ADD CONSTRAINT ber_scope_id_shape CHECK (
    (scope IN ('circle', 'pocket') AND scope_id IS NOT NULL)
    OR (scope = 'bazm' AND scope_id IS NULL)
  );
END
$mig$;

-- One budget per scope per month. Two partial indexes rather than one plain
-- UNIQUE because `scope_id` is NULL for bazm, and in SQL two NULLs are not
-- equal — a plain unique constraint would happily allow twenty bazm budgets
-- for the same month.
CREATE UNIQUE INDEX IF NOT EXISTS budgets_scoped_period
  ON budgets (scope, scope_id, year, month)
  WHERE scope_id IS NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS budgets_bazm_period
  ON budgets (year, month)
  WHERE scope = 'bazm';

CREATE INDEX IF NOT EXISTS idx_budgets_period ON budgets (year, month);

CREATE INDEX IF NOT EXISTS idx_ber_status ON budget_extension_requests (status);
CREATE INDEX IF NOT EXISTS idx_ber_requester
  ON budget_extension_requests (requested_by);

-- One OPEN request per scope per month. Without this, tapping "request" twice
-- gives the Nazim two identical rows to decide and approving both raises the
-- ceiling twice.
CREATE UNIQUE INDEX IF NOT EXISTS ber_one_pending_scoped
  ON budget_extension_requests (scope, scope_id, year, month)
  WHERE status = 'pending' AND scope_id IS NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS ber_one_pending_bazm
  ON budget_extension_requests (year, month)
  WHERE status = 'pending' AND scope = 'bazm';

-- ── §2. Spend rollup view ──────────────────────────────────────────────────
--
-- Budget, actual, remaining — the three numbers the Finance spec asks for,
-- computed in Postgres. Summing expenses in Dart would mean loading every
-- expense row of every scope onto the phone to produce three integers, and
-- would silently truncate at 1000 rows the year the branch got busy.
--
-- LEFT JOIN from budgets: a scope with no expenses yet must still appear, at
-- zero spent. An INNER JOIN would make an unspent budget invisible, which is
-- exactly the budget somebody wants to check.

CREATE OR REPLACE VIEW budget_status
WITH (security_invoker = true) AS
WITH spend AS (
  SELECT
    CASE
      WHEN expense_source = 'circle' THEN 'circle'
      WHEN expense_source = 'pocket' THEN 'pocket'
      WHEN expense_source = 'bazm'   THEN 'bazm'
    END                                        AS scope,
    CASE
      WHEN expense_source = 'circle' THEN circle_id
      WHEN expense_source = 'pocket' THEN pocket_id
      ELSE NULL
    END                                        AS scope_id,
    year,
    month,
    SUM(amount)                                AS spent,
    COUNT(*)                                   AS entries
  FROM expenses
  WHERE expense_source IN ('circle', 'pocket', 'bazm')
  GROUP BY 1, 2, 3, 4
)
SELECT
  b.id,
  b.scope,
  b.scope_id,
  b.year,
  b.month,
  b.amount                                     AS budget,
  COALESCE(s.spent, 0)                         AS spent,
  b.amount - COALESCE(s.spent, 0)              AS remaining,
  COALESCE(s.entries, 0)                       AS entries,
  -- Guarded against a zero budget: `spent / 0` is a division-by-zero error
  -- that would take the whole Finance dashboard down, and a zero ceiling with
  -- anything spent against it is simply 100% used.
  CASE
    WHEN b.amount > 0
      THEN ROUND((COALESCE(s.spent, 0) / b.amount) * 100)::int
    WHEN COALESCE(s.spent, 0) > 0 THEN 100
    ELSE 0
  END                                          AS used_pct,
  COALESCE(s.spent, 0) > b.amount              AS is_over,
  b.note,
  b.set_by,
  b.updated_at,
  -- Denormalised for display. The Finance screen lists twenty scopes and
  -- must not do twenty lookups to name them.
  COALESCE(c.name, p.name, 'Bazm (all pockets)') AS scope_name
FROM budgets b
LEFT JOIN spend s
       ON s.scope = b.scope
      AND s.year  = b.year
      AND s.month = b.month
      AND (s.scope_id IS NOT DISTINCT FROM b.scope_id)
LEFT JOIN circles c ON b.scope = 'circle' AND c.id = b.scope_id
LEFT JOIN pockets p ON b.scope = 'pocket' AND p.id = b.scope_id;

-- ── §3. RLS ────────────────────────────────────────────────────────────────

ALTER TABLE budgets                   ENABLE ROW LEVEL SECURITY;
ALTER TABLE budget_extension_requests ENABLE ROW LEVEL SECURITY;

-- ⚠️ 99e's POLICIES MUST GO, and the write ones are the reason this matters.
--
-- `budgets_write` was `FOR ALL USING (is_nazim())` — a direct client write path
-- for the Nazim. It is not a privilege problem (the Nazim may indeed set a
-- budget) but an EVIDENCE one: a row changed through that policy writes no
-- `audit_log` entry, so the Finance spec's "Extension logged in audit trail"
-- silently does not happen for anything set outside the RPC. Same for
-- `budget_ext_insert` and `budget_ext_update`.
--
-- After this block both tables are SELECT-only from the client and the three
-- SECURITY DEFINER functions are the only way to change anything.
DROP POLICY IF EXISTS "budgets_read"       ON budgets;
DROP POLICY IF EXISTS "budgets_write"      ON budgets;
DROP POLICY IF EXISTS "budget_ext_read"    ON budget_extension_requests;
DROP POLICY IF EXISTS "budget_ext_insert"  ON budget_extension_requests;
DROP POLICY IF EXISTS "budget_ext_update"  ON budget_extension_requests;

-- Who may SEE a budget: the Nazim (everything), Finance (everything — the spec
-- says "Finance sees: budget per circle, actual spent, remaining"), and the
-- In-Charge whose own ceiling it is. A Circle In-Charge cannot read another
-- circle's budget, and cannot read any pocket's — rule 17 again.
DROP POLICY IF EXISTS "budget_select" ON budgets;
CREATE POLICY "budget_select" ON budgets FOR SELECT USING (
  is_nazim()
  OR is_finance_roofka()
  OR (scope = 'circle' AND is_circle_incharge() AND scope_id = my_circle_id())
  OR (scope = 'pocket' AND is_pocket_incharge() AND scope_id = my_pocket_id())
  OR (scope = 'pocket' AND is_bazm_incharge())
  OR (scope = 'bazm'   AND is_bazm_incharge())
);

-- No INSERT, UPDATE or DELETE policy exists, deliberately. `set_budget()` is
-- SECURITY DEFINER and is the only way in.

DROP POLICY IF EXISTS "ber_select" ON budget_extension_requests;
CREATE POLICY "ber_select" ON budget_extension_requests FOR SELECT USING (
  is_nazim()
  OR is_finance_roofka()
  OR requested_by = auth.uid()
);

-- Same: decided only through `decide_budget_extension()`.

-- ── §4. RPCs ───────────────────────────────────────────────────────────────

-- Set (or change) a ceiling. Nazim only.
CREATE OR REPLACE FUNCTION set_budget(
  p_scope    TEXT,
  p_scope_id UUID,
  p_year     INT,
  p_month    INT,
  p_amount   NUMERIC,
  p_note     TEXT DEFAULT NULL
) RETURNS UUID AS $$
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
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

-- Ask for a higher ceiling. The In-Charge of that scope only.
CREATE OR REPLACE FUNCTION request_budget_extension(
  p_scope    TEXT,
  p_scope_id UUID,
  p_year     INT,
  p_month    INT,
  p_amount   NUMERIC,
  p_reason   TEXT
) RETURNS UUID AS $$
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
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

-- Approve or refuse. Nazim only. On approval the ceiling moves in the SAME
-- transaction as the decision, so the two can never disagree.
CREATE OR REPLACE FUNCTION decide_budget_extension(
  p_request_id UUID,
  p_approve    BOOLEAN,
  p_note       TEXT DEFAULT NULL
) RETURNS VOID AS $$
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
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp;

-- ── §5. Grants ─────────────────────────────────────────────────────────────
--
-- Mirrors what 99a/99b had to do by hand: the client reads, and writes only
-- through the RPCs. Revoked explicitly rather than trusted to be absent,
-- because 99's §8 grant sweep hands `authenticated` table-wide UPDATE/DELETE
-- on everything it lists — and if these tables are ever added to that list,
-- this file replayed afterwards takes the grants back off.

REVOKE ALL ON budgets                   FROM PUBLIC, anon, authenticated;
REVOKE ALL ON budget_extension_requests FROM PUBLIC, anon, authenticated;

GRANT SELECT ON budgets                   TO authenticated;
GRANT SELECT ON budget_extension_requests TO authenticated;
GRANT SELECT ON budget_status             TO authenticated;

REVOKE EXECUTE ON FUNCTION set_budget(TEXT, UUID, INT, INT, NUMERIC, TEXT)
  FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION request_budget_extension(TEXT, UUID, INT, INT, NUMERIC, TEXT)
  FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION decide_budget_extension(UUID, BOOLEAN, TEXT)
  FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION set_budget(TEXT, UUID, INT, INT, NUMERIC, TEXT)
  TO authenticated;
GRANT EXECUTE ON FUNCTION request_budget_extension(TEXT, UUID, INT, INT, NUMERIC, TEXT)
  TO authenticated;
GRANT EXECUTE ON FUNCTION decide_budget_extension(UUID, BOOLEAN, TEXT)
  TO authenticated;

-- ── §6. Verification ───────────────────────────────────────────────────────
-- Every status column must read OK.

-- The migration landed: `scope` replaced `scope_type`, and `scope_id` is
-- nullable so the bazm singleton can exist.
SELECT 'migrated column names' AS check, table_name,
       CASE WHEN COUNT(*) FILTER (WHERE column_name = 'scope') = 1
             AND COUNT(*) FILTER (WHERE column_name = 'scope_type') = 0
            THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name IN ('budgets', 'budget_extension_requests')
GROUP BY table_name;

SELECT 'scope_id is nullable' AS check, table_name,
       CASE WHEN is_nullable = 'YES' THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name IN ('budgets', 'budget_extension_requests')
  AND column_name = 'scope_id';

-- The new columns exist. `current_amount` is what makes a decision reviewable
-- after the fact; without it a request cannot say what it was measured against.
SELECT 'new columns present' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 4 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.columns
WHERE table_schema = 'public'
  AND ((table_name = 'budgets' AND column_name IN ('note', 'updated_at'))
    OR (table_name = 'budget_extension_requests'
        AND column_name IN ('current_amount', 'decision_note')));

-- 99e's write policies are gone. Any row here means a client can still change
-- a budget without leaving an audit trail.
SELECT '99e write policies removed' AS check, polname, 'FAIL' AS status
FROM pg_policy
WHERE polname IN ('budgets_write', 'budget_ext_insert', 'budget_ext_update');

SELECT 'budget tables exist' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 2 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_name IN ('budgets', 'budget_extension_requests');

SELECT 'budget_status view' AS check,
       CASE WHEN COUNT(*) = 1 THEN 'OK' ELSE 'FAIL' END AS status
FROM information_schema.views
WHERE table_schema = 'public' AND table_name = 'budget_status';

SELECT 'rls enabled' AS check, c.relname AS table,
       CASE WHEN c.relrowsecurity THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_class c
WHERE c.relname IN ('budgets', 'budget_extension_requests');

-- SELECT policies only. A write policy on either table means the RPC guard has
-- been bypassed and audit rows can go missing.
SELECT 'select-only policies' AS check, polrelid::regclass AS table,
       COUNT(*) FILTER (WHERE polcmd <> 'r') AS write_policies,
       CASE WHEN COUNT(*) FILTER (WHERE polcmd <> 'r') = 0
            THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_policy
WHERE polrelid IN ('budgets'::regclass, 'budget_extension_requests'::regclass)
GROUP BY polrelid;

SELECT 'three rpcs' AS check, COUNT(*) AS found,
       CASE WHEN COUNT(*) = 3 THEN 'OK' ELSE 'FAIL' END AS status
FROM pg_proc
WHERE proname IN
  ('set_budget', 'request_budget_extension', 'decide_budget_extension');

-- The client must not hold table-level write privileges on either table.
-- Returns zero rows when correct; ANY row here is a FAIL.
SELECT 'stray client write grants' AS check, table_name, privilege_type
FROM information_schema.role_table_grants
WHERE grantee IN ('authenticated', 'anon', 'PUBLIC')
  AND table_name IN ('budgets', 'budget_extension_requests')
  AND privilege_type <> 'SELECT';
