-- ═══════════════════════════════════════════════════════════════════════════
-- MUQADDIM — AGGREGATION RPCS
--
-- Replaces client-side aggregations with server-side RPCs for performance
-- and correctness.
-- ═══════════════════════════════════════════════════════════════════════════

-- 1. donation_velocity
CREATE OR REPLACE FUNCTION donation_velocity(p_days int DEFAULT 14)
RETURNS JSON
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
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
$$;
GRANT EXECUTE ON FUNCTION donation_velocity(int) TO authenticated;

-- 2. carry_forward_summary
CREATE OR REPLACE FUNCTION carry_forward_summary(p_year int)
RETURNS JSON
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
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
$$;
GRANT EXECUTE ON FUNCTION carry_forward_summary(int) TO authenticated;

-- 3. year_to_date_summary
CREATE OR REPLACE FUNCTION year_to_date_summary(p_year int)
RETURNS JSON
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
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
$$;
GRANT EXECUTE ON FUNCTION year_to_date_summary(int) TO authenticated;

-- 4. zakat_balance_for_year
CREATE OR REPLACE FUNCTION zakat_balance_for_year(p_year int)
RETURNS JSON
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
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
$$;
GRANT EXECUTE ON FUNCTION zakat_balance_for_year(int) TO authenticated;

-- 5. special_cause_totals_v
CREATE OR REPLACE FUNCTION special_cause_totals_v()
RETURNS TABLE (id uuid, name text, total numeric)
LANGUAGE sql
SECURITY INVOKER
AS $$
  SELECT sc.id, sc.name, COALESCE(SUM(scc.amount), 0) as total
  FROM special_causes sc
  LEFT JOIN special_cause_collections scc ON sc.id = scc.cause_id
  GROUP BY sc.id, sc.name;
$$;
GRANT EXECUTE ON FUNCTION special_cause_totals_v() TO authenticated;

-- 6. bazm_dashboard_summary
CREATE OR REPLACE FUNCTION bazm_dashboard_summary()
RETURNS JSON
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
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
$$;
GRANT EXECUTE ON FUNCTION bazm_dashboard_summary() TO authenticated;

-- 7. monthly_report_full
CREATE OR REPLACE FUNCTION monthly_report_full(p_year int, p_month int)
RETURNS JSON
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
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
$$;
GRANT EXECUTE ON FUNCTION monthly_report_full(int, int) TO authenticated;
