-- ============================================================================
-- SLICE 019b: WAVE 2A-1 (`018 + 019`) RED-TEAM DOUBLE-SEAL CLOSURE
-- Closes ALL 19 findings from Carbon Red-Team Audit `4f9f9e57` (`5 P0 + 8 P1 + 4 P2 + 2 P3`):
--   - Zero new tables (`260` base tables unchanged, `platform_ops = 16` unchanged)
--   - `missing_rls = 0` (`260 / 260` FORCE RLS)
--   - Zero regression on `002..019` verify suites
--   - Account `262100` is ALWAYS `صندوق الأموال الخيرية (Dana Kebajikan)`
-- ============================================================================

BEGIN;
SET LOCAL search_path = accounting, ref_data, security_iam, platform_ops, funding, financing, social_finance, treasury, product_factory, reporting, extensions, public, pg_catalog;

-- ============================================================================
-- SECTION A: [P0-05 + P2-03] RUNTIME CATALOG ACCESS & CHILD RLS CLOSURE
-- ============================================================================

GRANT SELECT ON accounting.gl_accounts, accounting.gl_ledgers TO app_core_runtime;

DROP POLICY IF EXISTS p_gl_accounts_read ON accounting.gl_accounts;
CREATE POLICY p_gl_accounts_read ON accounting.gl_accounts
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING ((SELECT security_iam.fn_current_actor_is_active()));

DROP POLICY IF EXISTS p_gl_ledgers_read ON accounting.gl_ledgers;
CREATE POLICY p_gl_ledgers_read ON accounting.gl_ledgers
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING ((SELECT security_iam.fn_current_actor_is_active()));

-- Rewrite p_bmon_evt_select so Branch Managers see global-monitor events at THEIR branch
-- while staying strictly blocked from denied branches (P2-03)
DROP POLICY IF EXISTS p_bmon_evt_select ON accounting.gl_balance_monitor_events;
CREATE POLICY p_bmon_evt_select ON accounting.gl_balance_monitor_events
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING (
        (SELECT security_iam.fn_current_actor_is_active())
        AND NOT (SELECT security_iam.fn_actor_denied_office(office_code))
        AND EXISTS (
            SELECT 1
            FROM ref_data.offices eo
            JOIN security_iam.user_role_assignments ura
              ON ura.user_id = (SELECT security_iam.current_actor_id())
             AND ura.role_code = (SELECT security_iam.current_active_role())
             AND ura.status = 'ACTIVE'
             AND now() <@ ura.valid_period
            JOIN security_iam.roles r ON r.role_code = ura.role_code
            JOIN ref_data.offices ou ON ou.office_code = ura.scoped_office_code
            WHERE eo.office_code = gl_balance_monitor_events.office_code
              AND (
                  r.default_scope = 'INSTITUTION_WIDE'
                  OR (r.default_scope = 'SUBTREE'      AND eo.org_path <@ ou.org_path)
                  OR (r.default_scope = 'EXACT_OFFICE' AND eo.org_path =  ou.org_path)
              )
        )
    );

-- Explicit RESTRICTIVE active-actor policies on all 5 Wave 2A-1 child tables
DO $$
DECLARE
    v_tbl TEXT;
BEGIN
    FOREACH v_tbl IN ARRAY ARRAY[
        'gl_inflight_hold_events',
        'recon_external_entries',
        'recon_matches',
        'gl_fund_lot_allocations',
        'gl_balance_monitor_events'
    ] LOOP
        EXECUTE format('DROP POLICY IF EXISTS p_restrict_active_actor ON accounting.%I', v_tbl);
        EXECUTE format(
            'CREATE POLICY p_restrict_active_actor ON accounting.%I AS RESTRICTIVE FOR SELECT TO app_core_runtime USING ((SELECT security_iam.fn_current_actor_is_active()))',
            v_tbl
        );
    END LOOP;
END;
$$;

-- ============================================================================
-- SECTION B: [P0-01 + P1-06 + P2-04] BALANCE MONITOR DoS IMMUNITY & SETTLED-ONLY
-- ============================================================================

CREATE OR REPLACE FUNCTION accounting.fn_guard_gl_balance_monitor()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = accounting, security_iam, pg_catalog
AS $$
BEGIN
    IF (NEW.notify_user_id IS NULL) <> (NEW.notify_staff_id IS NULL) THEN
        RAISE EXCEPTION 'MONITOR_NOTIFY_PAIR_INCOMPLETE: notify_user_id and notify_staff_id must both be set or both NULL.';
    END IF;

    IF NEW.notify_user_id IS NOT NULL THEN
        IF NOT security_iam.fn_trg_verify_user_staff_pair(NEW.notify_user_id, NEW.notify_staff_id) THEN
            RAISE EXCEPTION 'MONITOR_NOTIFY_PAIR_INVALID: (notify_user_id=%, notify_staff_id=%) is not a valid active user-staff pair.',
                NEW.notify_user_id, NEW.notify_staff_id;
        END IF;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NEW.gl_account_id   IS DISTINCT FROM OLD.gl_account_id
        OR NEW.office_code     IS DISTINCT FROM OLD.office_code
        OR NEW.currency_code   IS DISTINCT FROM OLD.currency_code
        OR NEW.fund_pool_code  IS DISTINCT FROM OLD.fund_pool_code
        OR NEW.comparator      IS DISTINCT FROM OLD.comparator
        OR NEW.threshold_minor IS DISTINCT FROM OLD.threshold_minor THEN
            NEW.breached_scopes_json := '{}'::jsonb;
            NEW.is_breached_state    := FALSE;
        END IF;
        NEW.updated_at := clock_timestamp();
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_bmon_guard ON accounting.gl_balance_monitors;
CREATE TRIGGER trg_bmon_guard
    BEFORE INSERT OR UPDATE ON accounting.gl_balance_monitors
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_guard_gl_balance_monitor();

REVOKE ALL ON FUNCTION accounting.fn_guard_gl_balance_monitor()
    FROM PUBLIC, anon, authenticated, app_core_runtime, dba_maint_group;

-- Settled-only evaluation + defensive notification failure isolation (zero GL DoS!)
CREATE OR REPLACE FUNCTION accounting.fn_trg_evaluate_gl_balance_monitors()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = accounting, platform_ops, ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_normal_dir CHAR(2);
    v_gl_code    TEXT;
    v_bal        BIGINT;
    v_mon        RECORD;
    v_breached   BOOLEAN;
    v_scope_key  TEXT;
    v_was_brchd  BOOLEAN;
    v_new_scopes JSONB;
    v_trans      TEXT;
    v_outbox_id  UUID;
    v_notif_id   UUID;
BEGIN
    -- P1-06: Short-circuit pure inflight volume updates so holds never spam monitors
    IF TG_OP = 'UPDATE'
       AND NEW.dr_volume_minor = OLD.dr_volume_minor
       AND NEW.cr_volume_minor = OLD.cr_volume_minor THEN
        RETURN NEW;
    END IF;
    IF TG_OP = 'INSERT'
       AND NEW.dr_volume_minor = 0
       AND NEW.cr_volume_minor = 0 THEN
        RETURN NEW;
    END IF;

    SELECT normal_balance, gl_code INTO v_normal_dir, v_gl_code
    FROM accounting.gl_accounts
    WHERE id = NEW.gl_account_id;

    v_bal := CASE
        WHEN v_normal_dir = 'DR' THEN (NEW.dr_volume_minor - NEW.cr_volume_minor)
        ELSE (NEW.cr_volume_minor - NEW.dr_volume_minor)
    END;
    v_scope_key := NEW.office_code || ':' || NEW.fund_pool_code;

    FOR v_mon IN
        SELECT *
        FROM accounting.gl_balance_monitors
        WHERE is_active = TRUE
          AND ledger_code = NEW.ledger_code
          AND gl_account_id = NEW.gl_account_id
          AND currency_code = NEW.currency_code
          AND (office_code IS NULL OR office_code = NEW.office_code)
          AND (fund_pool_code IS NULL OR fund_pool_code = NEW.fund_pool_code)
        ORDER BY monitor_code ASC
        FOR UPDATE
    LOOP
        v_breached := CASE v_mon.comparator
            WHEN 'LT'  THEN v_bal <  v_mon.threshold_minor
            WHEN 'LTE' THEN v_bal <= v_mon.threshold_minor
            WHEN 'GT'  THEN v_bal >  v_mon.threshold_minor
            WHEN 'GTE' THEN v_bal >= v_mon.threshold_minor
            ELSE FALSE
        END;

        v_was_brchd  := COALESCE((v_mon.breached_scopes_json ->> v_scope_key)::BOOLEAN, FALSE);
        v_trans      := NULL;
        v_outbox_id  := NULL;
        v_notif_id   := NULL;

        IF v_breached AND NOT v_was_brchd THEN
            v_trans := 'BREACH_ENTERED';
        ELSIF v_breached AND v_was_brchd AND v_mon.alert_mode = 'LEVEL' THEN
            v_trans := 'BREACH_PERSISTING';
        ELSIF NOT v_breached AND v_was_brchd THEN
            v_trans := 'RECOVERED';
        END IF;

        IF v_trans IN ('BREACH_ENTERED', 'BREACH_PERSISTING') THEN
            INSERT INTO platform_ops.outbox_events (
                idempotency_key, event_type, aggregate_schema, aggregate_id, payload_json
            ) VALUES (
                'bmon:' || v_mon.monitor_id::TEXT || ':' || NEW.office_code || ':' || NEW.fund_pool_code || ':v' || NEW.state_version::TEXT || ':' || v_trans,
                'BALANCE_MONITOR_BREACH',
                'accounting',
                v_mon.monitor_id::TEXT,
                jsonb_build_object(
                    'monitor_code', v_mon.monitor_code,
                    'gl_code', v_gl_code,
                    'office_code', NEW.office_code,
                    'currency_code', NEW.currency_code,
                    'fund_pool_code', NEW.fund_pool_code,
                    'observed_balance_minor', v_bal,
                    'threshold_minor', v_mon.threshold_minor,
                    'comparator', v_mon.comparator,
                    'alert_mode', v_mon.alert_mode,
                    'transition_kind', v_trans
                )
            ) RETURNING event_id INTO v_outbox_id;

            -- P0-01: Notification failure MUST NEVER abort Core GL postings!
            IF v_mon.notify_user_id IS NOT NULL AND v_mon.notify_staff_id IS NOT NULL THEN
                BEGIN
                    INSERT INTO platform_ops.user_notifications (
                        recipient_user_id, recipient_staff_id, office_code, home_org_path,
                        severity, category, entity_domain, entity_id, title, message_body
                    ) VALUES (
                        v_mon.notify_user_id, v_mon.notify_staff_id, NEW.office_code, NEW.home_org_path,
                        v_mon.severity, 'BALANCE_MONITOR', 'accounting', v_mon.monitor_id,
                        'Balance Monitor Alert: ' || v_mon.monitor_code,
                        format('GL %s (%s/%s) balance %s %s threshold %s (%s).',
                               v_gl_code, NEW.office_code, NEW.currency_code,
                               v_bal, v_mon.comparator, v_mon.threshold_minor, v_trans)
                    ) RETURNING notification_id INTO v_notif_id;
                EXCEPTION WHEN OTHERS THEN
                    v_notif_id := NULL;
                    RAISE WARNING 'BALANCE_MONITOR_NOTIFICATION_FAILED (monitor=%): %', v_mon.monitor_code, SQLERRM;
                END;
            END IF;

            INSERT INTO accounting.gl_balance_monitor_events (
                monitor_id, office_code, gl_account_id, currency_code, fund_pool_code,
                observed_balance_minor, threshold_minor, comparator, alert_mode,
                transition_kind, outbox_event_id, notification_id, state_version
            ) VALUES (
                v_mon.monitor_id, NEW.office_code, NEW.gl_account_id, NEW.currency_code, NEW.fund_pool_code,
                v_bal, v_mon.threshold_minor, v_mon.comparator, v_mon.alert_mode,
                v_trans, v_outbox_id, v_notif_id, NEW.state_version
            );

            v_new_scopes := jsonb_set(COALESCE(v_mon.breached_scopes_json, '{}'::jsonb), ARRAY[v_scope_key], 'true'::jsonb, TRUE);
            UPDATE accounting.gl_balance_monitors
            SET breached_scopes_json = v_new_scopes,
                is_breached_state = TRUE,
                last_evaluated_balance_minor = v_bal,
                last_triggered_at = clock_timestamp(),
                updated_at = clock_timestamp()
            WHERE monitor_id = v_mon.monitor_id;
        ELSIF v_trans = 'RECOVERED' THEN
            INSERT INTO accounting.gl_balance_monitor_events (
                monitor_id, office_code, gl_account_id, currency_code, fund_pool_code,
                observed_balance_minor, threshold_minor, comparator, alert_mode,
                transition_kind, state_version
            ) VALUES (
                v_mon.monitor_id, NEW.office_code, NEW.gl_account_id, NEW.currency_code, NEW.fund_pool_code,
                v_bal, v_mon.threshold_minor, v_mon.comparator, v_mon.alert_mode,
                'RECOVERED', NEW.state_version
            );

            v_new_scopes := COALESCE(v_mon.breached_scopes_json, '{}'::jsonb) - v_scope_key;
            UPDATE accounting.gl_balance_monitors
            SET breached_scopes_json = v_new_scopes,
                is_breached_state = (v_new_scopes <> '{}'::jsonb),
                last_evaluated_balance_minor = v_bal,
                updated_at = clock_timestamp()
            WHERE monitor_id = v_mon.monitor_id;
        ELSE
            UPDATE accounting.gl_balance_monitors
            SET last_evaluated_balance_minor = v_bal,
                updated_at = clock_timestamp()
            WHERE monitor_id = v_mon.monitor_id;
        END IF;
    END LOOP;

    RETURN NEW;
END;
$$;

-- ============================================================================
-- SECTION C: [P1-03 + P0-02 + P2-04] EXACT DIV/MOD HAMILTON & BALANCED HOLDS
-- ============================================================================

CREATE OR REPLACE FUNCTION accounting.fn_allocate_rational_hamilton(
    p_total_minor BIGINT,
    p_legs        JSONB
)
RETURNS TABLE (leg_no INT, allocated_minor BIGINT)
LANGUAGE plpgsql
IMMUTABLE
SET search_path = accounting, pg_catalog
AS $$
DECLARE
    v_scale      CONSTANT NUMERIC := 1000000000000000000000000000000000000::NUMERIC; -- 10^36
    v_distinct_d INT;
    v_single_den NUMERIC;
    v_num_sum    NUMERIC;
    v_sum_lo     NUMERIC;
    v_sum_hi     NUMERIC;
    v_floor_sum  BIGINT := 0;
    v_target_sum BIGINT := 0;
    v_rem_units  BIGINT := 0;
BEGIN
    IF p_total_minor < 0 THEN
        RAISE EXCEPTION 'RATIONAL_HAMILTON_NEGATIVE_TOTAL: p_total_minor (%) must be >= 0.', p_total_minor;
    END IF;
    IF p_legs IS NULL OR jsonb_typeof(p_legs) <> 'array' OR jsonb_array_length(p_legs) = 0 THEN
        RAISE EXCEPTION 'RATIONAL_HAMILTON_INVALID_LEGS: p_legs must be a non-empty JSON array.';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM jsonb_to_recordset(p_legs) AS x(leg_no INT, ratio_num BIGINT, ratio_denom BIGINT)
        WHERE x.leg_no IS NULL OR x.ratio_num IS NULL OR x.ratio_denom IS NULL
           OR x.ratio_num < 0 OR x.ratio_denom <= 0
    ) THEN
        RAISE EXCEPTION 'RATIONAL_HAMILTON_INVALID_RATIO: each leg requires leg_no, ratio_num >= 0, ratio_denom > 0.';
    END IF;

    SELECT COUNT(DISTINCT x.ratio_denom), MAX(x.ratio_denom::NUMERIC), COALESCE(SUM(x.ratio_num::NUMERIC), 0)
    INTO v_distinct_d, v_single_den, v_num_sum
    FROM jsonb_to_recordset(p_legs) AS x(leg_no INT, ratio_num BIGINT, ratio_denom BIGINT);

    IF v_distinct_d = 1 THEN
        IF v_num_sum > v_single_den THEN
            RAISE EXCEPTION 'RATIONAL_HAMILTON_RATIO_OVERFLOW: numerator sum (%) exceeds denominator (%).',
                v_num_sum, v_single_den;
        END IF;
        v_target_sum := (
            pg_catalog.div(p_total_minor::NUMERIC * v_num_sum, v_single_den)
            + CASE
                WHEN 2 * pg_catalog.mod(p_total_minor::NUMERIC * v_num_sum, v_single_den) >= v_single_den THEN 1
                ELSE 0
              END
        )::BIGINT;
    ELSE
        SELECT
            COALESCE(SUM(pg_catalog.div(x.ratio_num::NUMERIC * v_scale, x.ratio_denom::NUMERIC)), 0),
            COALESCE(SUM(
                CASE
                    WHEN pg_catalog.mod(x.ratio_num::NUMERIC * v_scale, x.ratio_denom::NUMERIC) = 0
                        THEN pg_catalog.div(x.ratio_num::NUMERIC * v_scale, x.ratio_denom::NUMERIC)
                    ELSE pg_catalog.div(x.ratio_num::NUMERIC * v_scale, x.ratio_denom::NUMERIC) + 1
                END
            ), 0)
        INTO v_sum_lo, v_sum_hi
        FROM jsonb_to_recordset(p_legs) AS x(leg_no INT, ratio_num BIGINT, ratio_denom BIGINT);

        IF v_sum_lo > v_scale THEN
            RAISE EXCEPTION 'RATIONAL_HAMILTON_RATIO_OVERFLOW: exact scaled sum (%) exceeds 10^36.', v_sum_lo;
        END IF;

        IF v_sum_lo <= v_scale AND v_sum_hi >= v_scale THEN
            v_target_sum := p_total_minor;
        ELSE
            v_target_sum := (
                pg_catalog.div(p_total_minor::NUMERIC * v_sum_lo, v_scale)
                + CASE
                    WHEN 2 * pg_catalog.mod(p_total_minor::NUMERIC * v_sum_lo, v_scale) >= v_scale THEN 1
                    ELSE 0
                  END
            )::BIGINT;
        END IF;
    END IF;

    SELECT COALESCE(SUM(pg_catalog.div(p_total_minor::NUMERIC * x.ratio_num::NUMERIC, x.ratio_denom::NUMERIC)::BIGINT), 0)
    INTO v_floor_sum
    FROM jsonb_to_recordset(p_legs) AS x(leg_no INT, ratio_num BIGINT, ratio_denom BIGINT);

    v_rem_units := GREATEST(v_target_sum - v_floor_sum, 0);

    RETURN QUERY
    WITH calc AS (
        SELECT
            x.leg_no,
            x.ratio_num,
            x.ratio_denom,
            pg_catalog.div(p_total_minor::NUMERIC * x.ratio_num::NUMERIC, x.ratio_denom::NUMERIC)::BIGINT AS base_amt,
            pg_catalog.mod(p_total_minor::NUMERIC * x.ratio_num::NUMERIC, x.ratio_denom::NUMERIC) AS rem_num
        FROM jsonb_to_recordset(p_legs) AS x(leg_no INT, ratio_num BIGINT, ratio_denom BIGINT)
    ),
    ranked AS (
        SELECT
            c.leg_no,
            c.base_amt,
            CASE
                WHEN c.ratio_num > 0 AND c.rem_num > 0
                THEN ROW_NUMBER() OVER (
                    ORDER BY CASE WHEN c.ratio_num > 0 AND c.rem_num > 0 THEN 0 ELSE 1 END,
                             pg_catalog.div(c.rem_num * v_scale, c.ratio_denom::NUMERIC) DESC,
                             c.leg_no ASC
                )
                ELSE 999999999
            END AS rem_rank
        FROM calc c
    )
    SELECT
        r.leg_no,
        (r.base_amt + CASE WHEN r.rem_rank <= v_rem_units THEN 1 ELSE 0 END)::BIGINT AS allocated_minor
    FROM ranked r
    ORDER BY r.leg_no ASC;
END;
$$;

-- Upgrade fn_compile_template_legs: cross-entity RAK ban, FX lcy_amount_minor,
-- per-component rational/remaining maps, canonical sort order
CREATE OR REPLACE FUNCTION accounting.fn_compile_template_legs(
    p_template_code      TEXT,
    p_ledger_scope       TEXT,
    p_origin_office_code TEXT,
    p_dest_office_code   TEXT,
    p_currency_code      TEXT,
    p_components_json    JSONB,
    p_context_json       JSONB DEFAULT '{}'::jsonb,
    p_auto_inject_rak    BOOLEAN DEFAULT TRUE,
    p_open_item_prefix   TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = accounting, ref_data, pg_catalog
AS $$
DECLARE
    v_origin_entity TEXT;
    v_dest_entity   TEXT;
    v_dest_juris    TEXT;
    v_base_ccy      TEXT;
    v_jurisdiction  TEXT;
    v_hq_office     TEXT;
    v_fx_num        NUMERIC := 1;
    v_fx_denom      NUMERIC := 1;
    v_grp           RECORD;
    v_leg           RECORD;
    v_lines         JSONB := '[]'::jsonb;
    v_rat_map       JSONB := '{}'::jsonb;
    v_sib_map       JSONB := '{}'::jsonb;
    v_rat_legs      JSONB;
    v_comp_val      BIGINT;
    v_cap_val       BIGINT;
    v_rem_map       JSONB := '{}'::jsonb;
    v_wf_left       BIGINT;
    v_amt           BIGINT;
    v_signed_amt    BIGINT;
    v_lcy_amt       BIGINT;
    v_acc_id        BIGINT;
    v_gl_code_txt   TEXT;
    v_office        TEXT;
    v_sib_sum       BIGINT;
    v_has_remaining BOOLEAN;
    v_rem_leg       RECORD;
    v_distinct_offs INT;
    v_rak_rec       RECORD;
    v_rak_from_ho   BIGINT;
    v_rak_to_ho     BIGINT;
    v_rak_from_br   BIGINT;
    v_rak_to_br     BIGINT;
    v_rak_lcy       BIGINT;
    v_open_ref      TEXT := COALESCE(p_open_item_prefix, 'RAK:' || p_template_code);
    v_sorted_lines  JSONB;
    v_fx_grp        RECORD;
    v_fx_dr_tot     BIGINT;
    v_fx_cr_tot     BIGINT;
    v_fx_lcy_tot    BIGINT;
    v_fx_dr_arr     JSONB;
    v_fx_cr_arr     JSONB;
    v_fx_dr_in      JSONB;
    v_fx_cr_in      JSONB;
    v_fx_rebuilt    JSONB;
    v_fx_elem       JSONB;
    v_fx_idx        INT;
    v_fx_alloc      BIGINT;
BEGIN
    SELECT o.jurisdiction_code, o.legal_entity_code, le.base_currency_code
    INTO v_jurisdiction, v_origin_entity, v_base_ccy
    FROM ref_data.offices o
    JOIN ref_data.legal_entities le ON le.entity_code = o.legal_entity_code
    WHERE o.office_code = p_origin_office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: origin_office_code % does not exist.', p_origin_office_code;
    END IF;

    -- P1-01: Cross-jurisdiction / cross-entity domestic RAK ban
    IF p_dest_office_code IS NOT NULL AND p_dest_office_code <> p_origin_office_code THEN
        SELECT legal_entity_code, jurisdiction_code
        INTO v_dest_entity, v_dest_juris
        FROM ref_data.offices
        WHERE office_code = p_dest_office_code;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'OFFICE_NOT_FOUND: dest_office_code % does not exist.', p_dest_office_code;
        END IF;
        IF v_dest_entity <> v_origin_entity OR v_dest_juris <> v_jurisdiction THEN
            RAISE EXCEPTION 'CROSS_ENTITY_RAK_FORBIDDEN: cannot inject domestic RAK between % (entity=%, juris=%) and % (entity=%, juris=%).',
                p_origin_office_code, v_origin_entity, v_jurisdiction,
                p_dest_office_code, v_dest_entity, v_dest_juris;
        END IF;
    END IF;

    -- P1-01: Enforce exact FX rate for non-LCY postings
    IF p_currency_code <> v_base_ccy THEN
        IF NOT (COALESCE(p_context_json, '{}'::jsonb) ? 'fx_rate_num')
           OR NOT (COALESCE(p_context_json, '{}'::jsonb) ? 'fx_rate_denom') THEN
            RAISE EXCEPTION 'FX_RATE_REQUIRED_FOR_NON_LCY: currency % <> base_currency % requires fx_rate_num and fx_rate_denom in context_json.',
                p_currency_code, v_base_ccy;
        END IF;
        v_fx_num   := (p_context_json ->> 'fx_rate_num')::NUMERIC;
        v_fx_denom := (p_context_json ->> 'fx_rate_denom')::NUMERIC;
        IF v_fx_num <= 0 OR v_fx_denom <= 0 THEN
            RAISE EXCEPTION 'FX_RATE_INVALID: fx_rate_num (%) and fx_rate_denom (%) must be > 0.', v_fx_num, v_fx_denom;
        END IF;
    END IF;

    SELECT office_code INTO v_hq_office
    FROM ref_data.offices
    WHERE jurisdiction_code = v_jurisdiction
      AND legal_entity_code = v_origin_entity
      AND parent_office_code IS NULL
    ORDER BY office_code ASC LIMIT 1;
    v_hq_office := COALESCE(v_hq_office, p_origin_office_code);

    FOR v_grp IN
        SELECT DISTINCT leg_group_no, direction
        FROM accounting.gl_posting_template_legs
        WHERE template_code = p_template_code AND ledger_scope = p_ledger_scope
        ORDER BY leg_group_no ASC, direction ASC
    LOOP
        v_rat_map := '{}'::jsonb;
        v_sib_map := '{}'::jsonb;
        v_has_remaining := FALSE;

        -- Group RATIONAL_ALLOTMENT legs per component_key (P1-03)
        FOR v_leg IN
            SELECT * FROM accounting.gl_posting_template_legs
            WHERE template_code = p_template_code AND ledger_scope = p_ledger_scope
              AND leg_group_no = v_grp.leg_group_no AND direction = v_grp.direction
            ORDER BY leg_no ASC
        LOOP
            IF v_leg.amount_formula_type = 'RATIONAL_ALLOTMENT' THEN
                v_rat_legs := COALESCE(v_rat_map -> v_leg.component_key, '[]'::jsonb)
                    || jsonb_build_object(
                        'leg_no', v_leg.leg_no,
                        'ratio_num', v_leg.ratio_num,
                        'ratio_denom', v_leg.ratio_denom
                    );
                v_rat_map := jsonb_set(v_rat_map, ARRAY[v_leg.component_key], v_rat_legs, TRUE);
            END IF;
        END LOOP;

        FOR v_leg IN
            SELECT * FROM accounting.gl_posting_template_legs
            WHERE template_code = p_template_code AND ledger_scope = p_ledger_scope
              AND leg_group_no = v_grp.leg_group_no AND direction = v_grp.direction
            ORDER BY leg_no ASC
        LOOP
            IF v_leg.amount_formula_type = 'REMAINING_IN_GROUP' THEN
                v_has_remaining := TRUE;
                v_rem_leg := v_leg;
                CONTINUE;
            END IF;

            IF NOT (p_components_json ? v_leg.component_key) THEN
                IF v_leg.is_optional_if_zero THEN
                    v_comp_val := 0;
                ELSE
                    RAISE EXCEPTION 'POSTING_COMPONENT_MISSING: template % leg % missing component %.',
                        p_template_code, v_leg.leg_no, v_leg.component_key;
                END IF;
            ELSE
                v_comp_val := (p_components_json ->> v_leg.component_key)::BIGINT;
            END IF;

            IF v_comp_val < 0 THEN
                RAISE EXCEPTION 'POSTING_NEGATIVE_COMPONENT: component % (%) must be >= 0.', v_leg.component_key, v_comp_val;
            END IF;

            IF v_leg.amount_formula_type = 'INPUT_COMPONENT' THEN
                v_amt := v_comp_val;
            ELSIF v_leg.amount_formula_type = 'CAPPED_WATERFALL' THEN
                v_wf_left := COALESCE((v_rem_map ->> v_leg.component_key)::BIGINT, v_comp_val);
                v_cap_val := COALESCE((p_components_json ->> v_leg.cap_component_key)::BIGINT, 0);
                v_amt := LEAST(GREATEST(v_wf_left, 0), GREATEST(v_cap_val, 0));
                v_rem_map := jsonb_set(v_rem_map, ARRAY[v_leg.component_key], to_jsonb(v_wf_left - v_amt));
            ELSIF v_leg.amount_formula_type = 'RATIONAL_ALLOTMENT' THEN
                SELECT a.allocated_minor INTO v_amt
                FROM accounting.fn_allocate_rational_hamilton(v_comp_val, v_rat_map -> v_leg.component_key) a
                WHERE a.leg_no = v_leg.leg_no;
            END IF;

            -- Track sibling sum per component_key (P2-02)
            v_sib_sum := COALESCE((v_sib_map ->> v_leg.component_key)::BIGINT, 0) + v_amt;
            v_sib_map := jsonb_set(v_sib_map, ARRAY[v_leg.component_key], to_jsonb(v_sib_sum), TRUE);

            IF v_amt = 0 THEN
                IF v_leg.is_optional_if_zero THEN CONTINUE; END IF;
                RAISE EXCEPTION 'POSTING_ZERO_AMOUNT_LEG: template % ledger % leg % resolved to 0.',
                    p_template_code, p_ledger_scope, v_leg.leg_no;
            END IF;

            IF v_leg.account_source_type = 'FIXED_GL' THEN
                v_acc_id := v_leg.fixed_gl_account_id;
            ELSIF v_leg.account_source_type = 'FINANCIAL_ACTIVITY' THEN
                SELECT gl_account_id INTO v_acc_id
                FROM accounting.gl_financial_activity_accounts
                WHERE activity_code = v_leg.activity_code LIMIT 1;
                IF NOT FOUND THEN
                    RAISE EXCEPTION 'ACTIVITY_GL_NOT_FOUND: activity_code % unmapped.', v_leg.activity_code;
                END IF;
            ELSE
                v_gl_code_txt := p_context_json ->> v_leg.context_gl_param;
                IF v_gl_code_txt IS NULL THEN
                    RAISE EXCEPTION 'CONTEXT_GL_PARAM_MISSING: param % required for template %.',
                        v_leg.context_gl_param, p_template_code;
                END IF;
                SELECT id INTO v_acc_id
                FROM accounting.gl_accounts
                WHERE gl_code = v_gl_code_txt AND account_usage = 'DETAIL' AND disabled = FALSE;
                IF NOT FOUND THEN
                    RAISE EXCEPTION 'INVALID_CONTEXT_GL_CODE: % is not an active DETAIL account.', v_gl_code_txt;
                END IF;
            END IF;

            v_office := CASE v_leg.office_param_key
                WHEN 'dest_office_code' THEN COALESCE(p_dest_office_code, p_origin_office_code)
                WHEN 'ho_office_code'   THEN v_hq_office
                ELSE p_origin_office_code
            END;

            v_signed_amt := CASE WHEN v_leg.direction = 'DR' THEN v_amt ELSE -v_amt END;
            v_lcy_amt := CASE
                WHEN p_currency_code = v_base_ccy THEN v_signed_amt
                WHEN v_signed_amt > 0 THEN (
                    pg_catalog.div(v_signed_amt::NUMERIC * v_fx_num, v_fx_denom)
                    + CASE WHEN 2 * pg_catalog.mod(v_signed_amt::NUMERIC * v_fx_num, v_fx_denom) >= v_fx_denom THEN 1 ELSE 0 END
                )::BIGINT
                ELSE -(
                    pg_catalog.div((-v_signed_amt)::NUMERIC * v_fx_num, v_fx_denom)
                    + CASE WHEN 2 * pg_catalog.mod((-v_signed_amt)::NUMERIC * v_fx_num, v_fx_denom) >= v_fx_denom THEN 1 ELSE 0 END
                )::BIGINT
            END;

            v_lines := v_lines || jsonb_build_object(
                'gl_account_id', v_acc_id,
                'office_code', v_office,
                'counterparty_office_code', NULL,
                'currency_code', p_currency_code,
                'amount_minor', v_signed_amt,
                'lcy_amount_minor', v_lcy_amt,
                'fund_pool_code', v_leg.fund_pool_code,
                'open_item_ref', NULL,
                'memo', COALESCE(v_leg.memo_template, p_template_code || ':' || v_leg.component_key)
            );
        END LOOP;

        IF v_has_remaining THEN
            v_comp_val := COALESCE((p_components_json ->> v_rem_leg.component_key)::BIGINT, 0);
            v_sib_sum  := COALESCE((v_sib_map ->> v_rem_leg.component_key)::BIGINT, 0);
            v_amt := v_comp_val - v_sib_sum;
            IF v_amt < 0 THEN
                RAISE EXCEPTION 'POSTING_SPLIT_OVERFLOW: template % group % remaining (%) < 0 (base=%, siblings=%).',
                    p_template_code, v_grp.leg_group_no, v_amt, v_comp_val, v_sib_sum;
            END IF;
            IF v_amt > 0 OR NOT v_rem_leg.is_optional_if_zero THEN
                IF v_amt = 0 THEN
                    RAISE EXCEPTION 'POSTING_ZERO_AMOUNT_LEG: REMAINING leg % resolved to 0.', v_rem_leg.leg_no;
                END IF;
                IF v_rem_leg.account_source_type = 'FIXED_GL' THEN
                    v_acc_id := v_rem_leg.fixed_gl_account_id;
                ELSIF v_rem_leg.account_source_type = 'FINANCIAL_ACTIVITY' THEN
                    SELECT gl_account_id INTO v_acc_id FROM accounting.gl_financial_activity_accounts WHERE activity_code = v_rem_leg.activity_code LIMIT 1;
                ELSE
                    v_gl_code_txt := p_context_json ->> v_rem_leg.context_gl_param;
                    SELECT id INTO v_acc_id FROM accounting.gl_accounts WHERE gl_code = v_gl_code_txt AND account_usage = 'DETAIL' AND disabled = FALSE;
                END IF;
                IF v_acc_id IS NULL THEN
                    RAISE EXCEPTION 'POSTING_ACCOUNT_NOT_RESOLVED: template % remaining leg %.', p_template_code, v_rem_leg.leg_no;
                END IF;
                v_office := CASE v_rem_leg.office_param_key
                    WHEN 'dest_office_code' THEN COALESCE(p_dest_office_code, p_origin_office_code)
                    WHEN 'ho_office_code'   THEN v_hq_office
                    ELSE p_origin_office_code
                END;
                v_signed_amt := CASE WHEN v_rem_leg.direction = 'DR' THEN v_amt ELSE -v_amt END;
                v_lcy_amt := CASE
                    WHEN p_currency_code = v_base_ccy THEN v_signed_amt
                    WHEN v_signed_amt > 0 THEN (
                        pg_catalog.div(v_signed_amt::NUMERIC * v_fx_num, v_fx_denom)
                        + CASE WHEN 2 * pg_catalog.mod(v_signed_amt::NUMERIC * v_fx_num, v_fx_denom) >= v_fx_denom THEN 1 ELSE 0 END
                    )::BIGINT
                    ELSE -(
                        pg_catalog.div((-v_signed_amt)::NUMERIC * v_fx_num, v_fx_denom)
                        + CASE WHEN 2 * pg_catalog.mod((-v_signed_amt)::NUMERIC * v_fx_num, v_fx_denom) >= v_fx_denom THEN 1 ELSE 0 END
                    )::BIGINT
                END;
                v_lines := v_lines || jsonb_build_object(
                    'gl_account_id', v_acc_id,
                    'office_code', v_office,
                    'counterparty_office_code', NULL,
                    'currency_code', p_currency_code,
                    'amount_minor', v_signed_amt,
                    'lcy_amount_minor', v_lcy_amt,
                    'fund_pool_code', v_rem_leg.fund_pool_code,
                    'open_item_ref', NULL,
                    'memo', COALESCE(v_rem_leg.memo_template, p_template_code || ':REMAINING')
                );
            END IF;
        END IF;
    END LOOP;

    -- NEW-P2-01: Hamilton-balance lcy_amount_minor for self-balanced non-LCY offices (zero penny drift!)
    IF p_currency_code <> v_base_ccy THEN
        v_fx_rebuilt := '[]'::jsonb;
        FOR v_fx_grp IN
            SELECT x->>'office_code' AS off_code,
                   SUM(CASE WHEN (x->>'amount_minor')::BIGINT > 0 THEN (x->>'amount_minor')::BIGINT ELSE 0 END)::BIGINT AS dr_tot,
                   SUM(CASE WHEN (x->>'amount_minor')::BIGINT < 0 THEN -(x->>'amount_minor')::BIGINT ELSE 0 END)::BIGINT AS cr_tot
            FROM jsonb_array_elements(v_lines) x
            GROUP BY x->>'office_code'
            ORDER BY off_code ASC
        LOOP
            IF v_fx_grp.dr_tot = v_fx_grp.cr_tot AND v_fx_grp.dr_tot > 0 THEN
                v_fx_lcy_tot := (
                    pg_catalog.div(v_fx_grp.dr_tot::NUMERIC * v_fx_num, v_fx_denom)
                    + CASE WHEN 2 * pg_catalog.mod(v_fx_grp.dr_tot::NUMERIC * v_fx_num, v_fx_denom) >= v_fx_denom THEN 1 ELSE 0 END
                )::BIGINT;
                v_fx_dr_arr := '[]'::jsonb;
                v_fx_cr_arr := '[]'::jsonb;
                v_fx_dr_in  := '[]'::jsonb;
                v_fx_cr_in  := '[]'::jsonb;

                FOR v_fx_elem IN
                    SELECT value FROM jsonb_array_elements(v_lines) value
                    WHERE value->>'office_code' = v_fx_grp.off_code
                LOOP
                    IF (v_fx_elem->>'amount_minor')::BIGINT > 0 THEN
                        v_fx_dr_arr := v_fx_dr_arr || v_fx_elem;
                    ELSE
                        v_fx_cr_arr := v_fx_cr_arr || v_fx_elem;
                    END IF;
                END LOOP;

                FOR v_fx_idx IN 1 .. jsonb_array_length(v_fx_dr_arr) LOOP
                    v_fx_dr_in := v_fx_dr_in || jsonb_build_object(
                        'leg_no', v_fx_idx,
                        'ratio_num', ((v_fx_dr_arr -> (v_fx_idx - 1))->>'amount_minor')::BIGINT,
                        'ratio_denom', v_fx_grp.dr_tot
                    );
                END LOOP;
                FOR v_fx_idx IN 1 .. jsonb_array_length(v_fx_dr_arr) LOOP
                    SELECT allocated_minor INTO v_fx_alloc
                    FROM accounting.fn_allocate_rational_hamilton(v_fx_lcy_tot, v_fx_dr_in)
                    WHERE leg_no = v_fx_idx;
                    v_fx_rebuilt := v_fx_rebuilt || jsonb_set(v_fx_dr_arr -> (v_fx_idx - 1), '{lcy_amount_minor}', to_jsonb(v_fx_alloc));
                END LOOP;

                FOR v_fx_idx IN 1 .. jsonb_array_length(v_fx_cr_arr) LOOP
                    v_fx_cr_in := v_fx_cr_in || jsonb_build_object(
                        'leg_no', v_fx_idx,
                        'ratio_num', -(((v_fx_cr_arr -> (v_fx_idx - 1))->>'amount_minor')::BIGINT),
                        'ratio_denom', v_fx_grp.cr_tot
                    );
                END LOOP;
                FOR v_fx_idx IN 1 .. jsonb_array_length(v_fx_cr_arr) LOOP
                    SELECT -allocated_minor INTO v_fx_alloc
                    FROM accounting.fn_allocate_rational_hamilton(v_fx_lcy_tot, v_fx_cr_in)
                    WHERE leg_no = v_fx_idx;
                    v_fx_rebuilt := v_fx_rebuilt || jsonb_set(v_fx_cr_arr -> (v_fx_idx - 1), '{lcy_amount_minor}', to_jsonb(v_fx_alloc));
                END LOOP;
            ELSE
                FOR v_fx_elem IN
                    SELECT value FROM jsonb_array_elements(v_lines) value
                    WHERE value->>'office_code' = v_fx_grp.off_code
                LOOP
                    v_fx_rebuilt := v_fx_rebuilt || v_fx_elem;
                END LOOP;
            END IF;
        END LOOP;
        v_lines := v_fx_rebuilt;
    END IF;

    -- Automatic Hub-and-Spoke RAK Clearing Injection (same legal entity & jurisdiction only!)
    SELECT COUNT(DISTINCT x->>'office_code') INTO v_distinct_offs
    FROM jsonb_array_elements(v_lines) x;

    IF p_auto_inject_rak AND v_distinct_offs > 1 THEN
        SELECT id INTO v_rak_from_ho FROM accounting.gl_accounts WHERE gl_code = '811100';
        SELECT id INTO v_rak_to_ho   FROM accounting.gl_accounts WHERE gl_code = '821100';
        SELECT id INTO v_rak_from_br FROM accounting.gl_accounts WHERE gl_code = '811200';
        SELECT id INTO v_rak_to_br   FROM accounting.gl_accounts WHERE gl_code = '821200';

        FOR v_rak_rec IN
            SELECT x->>'office_code' AS off_code,
                   SUM((x->>'amount_minor')::BIGINT)::BIGINT AS net_amt,
                   SUM((x->>'lcy_amount_minor')::BIGINT)::BIGINT AS net_lcy
            FROM jsonb_array_elements(v_lines) x
            WHERE (x->>'office_code') <> v_hq_office
            GROUP BY x->>'office_code'
            HAVING SUM((x->>'amount_minor')::BIGINT) <> 0
            ORDER BY off_code ASC
        LOOP
            v_rak_lcy := v_rak_rec.net_lcy;
            IF v_rak_rec.net_amt > 0 THEN
                v_lines := v_lines
                    || jsonb_build_object(
                        'gl_account_id', v_rak_to_ho,
                        'office_code', v_rak_rec.off_code,
                        'counterparty_office_code', v_hq_office,
                        'currency_code', p_currency_code,
                        'amount_minor', -v_rak_rec.net_amt,
                        'lcy_amount_minor', -v_rak_lcy,
                        'fund_pool_code', 'OWN_EQUITY',
                        'open_item_ref', v_open_ref,
                        'memo', 'Auto RAK Due to ' || v_hq_office
                    )
                    || jsonb_build_object(
                        'gl_account_id', v_rak_from_br,
                        'office_code', v_hq_office,
                        'counterparty_office_code', v_rak_rec.off_code,
                        'currency_code', p_currency_code,
                        'amount_minor', v_rak_rec.net_amt,
                        'lcy_amount_minor', v_rak_lcy,
                        'fund_pool_code', 'OWN_EQUITY',
                        'open_item_ref', v_open_ref,
                        'memo', 'Auto RAK Due from ' || v_rak_rec.off_code
                    );
            ELSE
                v_lines := v_lines
                    || jsonb_build_object(
                        'gl_account_id', v_rak_from_ho,
                        'office_code', v_rak_rec.off_code,
                        'counterparty_office_code', v_hq_office,
                        'currency_code', p_currency_code,
                        'amount_minor', -v_rak_rec.net_amt,
                        'lcy_amount_minor', -v_rak_lcy,
                        'fund_pool_code', 'OWN_EQUITY',
                        'open_item_ref', v_open_ref,
                        'memo', 'Auto RAK Due from ' || v_hq_office
                    )
                    || jsonb_build_object(
                        'gl_account_id', v_rak_to_br,
                        'office_code', v_hq_office,
                        'counterparty_office_code', v_rak_rec.off_code,
                        'currency_code', p_currency_code,
                        'amount_minor', v_rak_rec.net_amt,
                        'lcy_amount_minor', v_rak_lcy,
                        'fund_pool_code', 'OWN_EQUITY',
                        'open_item_ref', v_open_ref,
                        'memo', 'Auto RAK Due to ' || v_rak_rec.off_code
                    );
            END IF;
        END LOOP;
    END IF;

    -- P1-06: Canonical sorted lock order across all callers
    SELECT COALESCE(jsonb_agg(
        x ORDER BY (x->>'gl_account_id')::BIGINT ASC,
                   (x->>'office_code') ASC,
                   (x->>'currency_code') ASC,
                   (x->>'fund_pool_code') ASC
    ), '[]'::jsonb)
    INTO v_sorted_lines
    FROM jsonb_array_elements(v_lines) x;

    RETURN v_sorted_lines;
END;
$$;

-- Upgrade fn_guard_inflight_hold: freeze core identity/audit fields & bound ticket (P2-04)
CREATE OR REPLACE FUNCTION accounting.fn_guard_inflight_hold()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, ref_data, platform_ops, extensions, pg_catalog
AS $$
BEGIN
    SELECT org_path INTO NEW.home_org_path FROM ref_data.offices WHERE office_code = NEW.office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', NEW.office_code;
    END IF;
    IF NEW.approval_ticket_id IS NOT NULL
       AND NOT platform_ops.fn_trg_verify_approval_ticket(NEW.approval_ticket_id, 'accounting', 'gl_inflight_holds', NULL) THEN
        RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: gl_inflight_holds approval_ticket_id must be target-bound approved ticket.';
    END IF;
    IF TG_OP = 'UPDATE' THEN
        IF NEW.original_amount_minor <> OLD.original_amount_minor
           OR NEW.office_code <> OLD.office_code
           OR NEW.currency_code <> OLD.currency_code
           OR NEW.template_code <> OLD.template_code
           OR NEW.maker_id <> OLD.maker_id
           OR NEW.source_module <> OLD.source_module
           OR NEW.source_ref_id <> OLD.source_ref_id
           OR NEW.resolved_legs_json IS DISTINCT FROM OLD.resolved_legs_json THEN
            RAISE EXCEPTION 'INFLIGHT_HOLD_CORE_IMMUTABLE: original amount, office, currency, template, maker, source, and resolved legs cannot change.';
        END IF;
        IF OLD.approval_ticket_id IS NOT NULL AND NEW.approval_ticket_id IS DISTINCT FROM OLD.approval_ticket_id THEN
            RAISE EXCEPTION 'INFLIGHT_HOLD_TICKET_IMMUTABLE: bound approval_ticket_id cannot be changed.';
        END IF;
        NEW.version := OLD.version + 1;
        NEW.updated_at := clock_timestamp();
    END IF;
    RETURN NEW;
END;
$$;

-- Include AWAITING_4EYES in expiry sweep index & function (P2-04)
DROP INDEX IF EXISTS accounting.idx_inflight_holds_expiry;
CREATE INDEX idx_inflight_holds_expiry
    ON accounting.gl_inflight_holds (expires_at)
    WHERE status IN ('AWAITING_4EYES', 'INFLIGHT', 'PARTIALLY_COMMITTED');

CREATE OR REPLACE FUNCTION accounting.fn_expire_inflight_holds(
    p_as_of       TIMESTAMPTZ DEFAULT clock_timestamp(),
    p_batch_limit INT DEFAULT 100
)
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = accounting, ref_data, pg_catalog
AS $$
DECLARE
    v_hold         accounting.gl_inflight_holds%ROWTYPE;
    v_jurisdiction TEXT;
    v_b_date       DATE;
    v_count        INT := 0;
BEGIN
    FOR v_hold IN
        SELECT * FROM accounting.gl_inflight_holds
        WHERE status IN ('AWAITING_4EYES', 'INFLIGHT', 'PARTIALLY_COMMITTED')
          AND expires_at <= p_as_of
        ORDER BY expires_at ASC
        LIMIT p_batch_limit
        FOR UPDATE SKIP LOCKED
    LOOP
        SELECT jurisdiction_code INTO v_jurisdiction FROM ref_data.offices WHERE office_code = v_hold.office_code;
        v_b_date := ref_data.fn_current_business_date(v_jurisdiction);

        IF v_hold.status <> 'AWAITING_4EYES' AND jsonb_array_length(v_hold.remaining_legs_json) > 0 THEN
            PERFORM accounting.fn_adjust_inflight_volumes(v_hold.remaining_legs_json, -1::SMALLINT);
        END IF;

        UPDATE accounting.gl_inflight_holds
        SET voided_amount_minor = voided_amount_minor + v_hold.remaining_amount_minor,
            remaining_legs_json = '[]'::jsonb,
            status              = 'EXPIRED'
        WHERE hold_id = v_hold.hold_id;

        INSERT INTO accounting.gl_inflight_hold_events (
            hold_id, event_idempotency_key, event_type, delta_amount_minor,
            effective_business_date, actor_staff_id, reason
        ) VALUES (
            v_hold.hold_id, 'exp:' || v_hold.hold_id::TEXT || ':v' || v_hold.version::TEXT,
            'EXPIRE', v_hold.remaining_amount_minor,
            v_b_date, 'SYSTEM_COB', 'Hold expired automatically'
        );

        v_count := v_count + 1;
    END LOOP;
    RETURN v_count;
END;
$$;

-- Upgrade fn_place_inflight_hold: reject EXT_* templates, assert zero-sum & principal match (P0-02)
CREATE OR REPLACE FUNCTION accounting.fn_place_inflight_hold(
    p_template_code       TEXT,
    p_idempotency_key     TEXT,
    p_origin_office_code  TEXT,
    p_currency_code       TEXT,
    p_amount_minor        BIGINT,
    p_components_json     JSONB,
    p_source_ref_id       TEXT,
    p_expires_at          TIMESTAMPTZ,
    p_maker_id            TEXT,
    p_context_json        JSONB DEFAULT '{}'::jsonb,
    p_dest_office_code    TEXT DEFAULT NULL,
    p_funding_hold_ref_id UUID DEFAULT NULL,
    p_approval_ticket_id  UUID DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = accounting, ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_tpl          accounting.gl_posting_templates%ROWTYPE;
    v_jurisdiction TEXT;
    v_b_date       DATE;
    v_lines        JSONB;
    v_hold_id      UUID;
    v_unbal_cnt    INT;
    v_non_rak_dr   BIGINT;
BEGIN
    IF p_amount_minor <= 0 THEN
        RAISE EXCEPTION 'INFLIGHT_AMOUNT_INVALID: amount_minor (%) must be > 0.', p_amount_minor;
    END IF;
    SELECT * INTO v_tpl FROM accounting.gl_posting_templates WHERE template_code = p_template_code AND is_active = TRUE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'POSTING_TEMPLATE_NOT_ACTIVE: template % not found/active.', p_template_code;
    END IF;

    -- P0-02: Block templates with EXT_* overlay legs (commit only settles BASE_0L)
    IF EXISTS (
        SELECT 1 FROM accounting.gl_posting_template_legs
        WHERE template_code = p_template_code AND ledger_scope <> 'BASE_0L'
    ) THEN
        RAISE EXCEPTION 'INFLIGHT_EXT_OVERLAY_NOT_SUPPORTED: template % has EXT_* overlay legs and cannot be held in BASE_0L-only inflight engine.', p_template_code;
    END IF;

    SELECT jurisdiction_code INTO v_jurisdiction FROM ref_data.offices WHERE office_code = p_origin_office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: %', p_origin_office_code;
    END IF;
    v_b_date := ref_data.fn_current_business_date(v_jurisdiction);

    v_lines := accounting.fn_compile_template_legs(
        p_template_code, 'BASE_0L', p_origin_office_code, p_dest_office_code,
        p_currency_code, p_components_json, p_context_json,
        v_tpl.auto_inject_rak, 'HOLD:' || p_idempotency_key
    );

    -- Verify compiled hold balances per (office_code, currency_code)
    SELECT COUNT(*) INTO v_unbal_cnt
    FROM (
        SELECT x->>'office_code' AS off_code, x->>'currency_code' AS ccy
        FROM jsonb_array_elements(v_lines) x
        GROUP BY off_code, ccy
        HAVING SUM((x->>'amount_minor')::BIGINT) <> 0
    ) u;
    IF v_unbal_cnt > 0 THEN
        RAISE EXCEPTION 'INFLIGHT_LEGS_UNBALANCED: compiled legs for template % do not balance to 0 per office/currency.', p_template_code;
    END IF;

    -- Verify principal equals non-RAK DR sum
    SELECT COALESCE(SUM((x->>'amount_minor')::BIGINT), 0)::BIGINT INTO v_non_rak_dr
    FROM jsonb_array_elements(v_lines) x
    JOIN accounting.gl_accounts a ON a.id = (x->>'gl_account_id')::BIGINT
    WHERE (x->>'amount_minor')::BIGINT > 0
      AND a.gl_code NOT IN ('811100', '811200', '821100', '821200');
    IF v_non_rak_dr <> p_amount_minor THEN
        RAISE EXCEPTION 'INFLIGHT_PRINCIPAL_MISMATCH: p_amount_minor (%) <> compiled non-RAK DR sum (%).', p_amount_minor, v_non_rak_dr;
    END IF;

    PERFORM accounting.fn_adjust_inflight_volumes(v_lines, 1::SMALLINT);

    INSERT INTO accounting.gl_inflight_holds (
        idempotency_key, office_code, home_org_path, currency_code, template_code,
        source_module, source_ref_id, funding_hold_ref_id, original_amount_minor,
        status, approval_ticket_id, resolved_legs_json, remaining_legs_json,
        expires_at, maker_id
    ) VALUES (
        p_idempotency_key, p_origin_office_code, 'HO_00'::extensions.ltree, p_currency_code, p_template_code,
        v_tpl.source_module, p_source_ref_id, p_funding_hold_ref_id, p_amount_minor,
        'INFLIGHT', p_approval_ticket_id, v_lines, v_lines,
        p_expires_at, p_maker_id
    ) RETURNING hold_id INTO v_hold_id;

    INSERT INTO accounting.gl_inflight_hold_events (
        hold_id, event_idempotency_key, event_type, delta_amount_minor,
        effective_business_date, actor_staff_id, reason
    ) VALUES (
        v_hold_id, p_idempotency_key || ':PLACE', 'PLACE', p_amount_minor,
        v_b_date, p_maker_id, 'Inflight hold placed'
    );

    RETURN v_hold_id;
END;
$$;

-- Upgrade fn_commit_inflight_hold: Hamilton-balanced per-(office,currency) partial commits! (P0-02)
CREATE OR REPLACE FUNCTION accounting.fn_commit_inflight_hold(
    p_hold_id               UUID,
    p_commit_amount_minor   BIGINT,
    p_event_idempotency_key TEXT,
    p_actor_staff_id        TEXT,
    p_checker_id            TEXT DEFAULT NULL
)
RETURNS BIGINT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = accounting, ref_data, pg_catalog
AS $$
DECLARE
    v_hold         accounting.gl_inflight_holds%ROWTYPE;
    v_jurisdiction TEXT;
    v_b_date       DATE;
    v_commit       BIGINT;
    v_is_final     BOOLEAN;
    v_commit_legs  JSONB := '[]'::jsonb;
    v_new_rem_legs JSONB := '[]'::jsonb;
    v_grp          RECORD;
    v_dr_legs      JSONB;
    v_cr_legs      JSONB;
    v_dr_map       JSONB;
    v_cr_map       JSONB;
    v_off_dr_tot   BIGINT;
    v_off_cr_tot   BIGINT;
    v_off_lcy_dr   BIGINT;
    v_off_lcy_cr   BIGINT;
    v_off_lcy_cmt  BIGINT;
    v_dr_lcy_legs  JSONB;
    v_cr_lcy_legs  JSONB;
    v_off_commit   BIGINT;
    v_idx          INT;
    v_leg          JSONB;
    v_rem_amt      BIGINT;
    v_rem_lcy      BIGINT;
    v_leg_commit   BIGINT;
    v_lcy_commit   BIGINT;
    v_batch_id     BIGINT;
    v_line_no      INT := 0;
BEGIN
    SELECT * INTO v_hold FROM accounting.gl_inflight_holds WHERE hold_id = p_hold_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'INFLIGHT_HOLD_NOT_FOUND: %', p_hold_id;
    END IF;
    IF v_hold.status NOT IN ('INFLIGHT', 'PARTIALLY_COMMITTED') THEN
        RAISE EXCEPTION 'INVALID_HOLD_STATE: hold % is in status %.', p_hold_id, v_hold.status;
    END IF;
    IF clock_timestamp() > v_hold.expires_at THEN
        RAISE EXCEPTION 'INFLIGHT_HOLD_EXPIRED: hold % expired at %.', p_hold_id, v_hold.expires_at;
    END IF;

    v_commit := CASE WHEN p_commit_amount_minor = 0 THEN v_hold.remaining_amount_minor ELSE p_commit_amount_minor END;
    IF v_commit <= 0 OR v_commit > v_hold.remaining_amount_minor THEN
        RAISE EXCEPTION 'INFLIGHT_COMMIT_OVERFLOW: commit % invalid for remaining %.', v_commit, v_hold.remaining_amount_minor;
    END IF;

    v_is_final := (v_commit = v_hold.remaining_amount_minor);
    SELECT jurisdiction_code INTO v_jurisdiction FROM ref_data.offices WHERE office_code = v_hold.office_code;
    v_b_date := ref_data.fn_current_business_date(v_jurisdiction);

    -- Balance DR & CR independently via Exact Rational Hamilton per (office_code, currency_code)
    FOR v_grp IN
        SELECT DISTINCT x->>'office_code' AS off_code, x->>'currency_code' AS ccy
        FROM jsonb_array_elements(v_hold.remaining_legs_json) x
        ORDER BY off_code ASC, ccy ASC
    LOOP
        v_off_dr_tot  := 0;
        v_off_cr_tot  := 0;
        v_off_lcy_dr  := 0;
        v_off_lcy_cr  := 0;
        v_dr_legs     := '[]'::jsonb;
        v_cr_legs     := '[]'::jsonb;
        v_dr_lcy_legs := '[]'::jsonb;
        v_cr_lcy_legs := '[]'::jsonb;
        v_dr_map      := '[]'::jsonb;
        v_cr_map      := '[]'::jsonb;

        FOR v_leg IN
            SELECT value FROM jsonb_array_elements(v_hold.remaining_legs_json) value
            WHERE value->>'office_code' = v_grp.off_code AND value->>'currency_code' = v_grp.ccy
        LOOP
            v_rem_amt := (v_leg->>'amount_minor')::BIGINT;
            v_rem_lcy := COALESCE((v_leg->>'lcy_amount_minor')::BIGINT, v_rem_amt);
            IF v_rem_amt > 0 THEN
                v_off_dr_tot := v_off_dr_tot + v_rem_amt;
                v_off_lcy_dr := v_off_lcy_dr + v_rem_lcy;
                v_dr_map := v_dr_map || v_leg;
            ELSIF v_rem_amt < 0 THEN
                v_off_cr_tot := v_off_cr_tot + (-v_rem_amt);
                v_off_lcy_cr := v_off_lcy_cr + (-v_rem_lcy);
                v_cr_map := v_cr_map || v_leg;
            END IF;
        END LOOP;

        IF v_off_dr_tot <> v_off_cr_tot THEN
            RAISE EXCEPTION 'INFLIGHT_LEGS_UNBALANCED: remaining DR (%) <> CR (%) for office % ccy %.',
                v_off_dr_tot, v_off_cr_tot, v_grp.off_code, v_grp.ccy;
        END IF;

        IF v_is_final THEN
            v_off_commit  := v_off_dr_tot;
            v_off_lcy_cmt := v_off_lcy_dr;
        ELSE
            v_off_commit := (
                pg_catalog.div(v_off_dr_tot::NUMERIC * v_commit::NUMERIC, v_hold.remaining_amount_minor::NUMERIC)
                + CASE WHEN 2 * pg_catalog.mod(v_off_dr_tot::NUMERIC * v_commit::NUMERIC, v_hold.remaining_amount_minor::NUMERIC) >= v_hold.remaining_amount_minor::NUMERIC THEN 1 ELSE 0 END
            )::BIGINT;
            v_off_lcy_cmt := CASE
                WHEN v_off_lcy_dr = v_off_dr_tot AND v_off_lcy_cr = v_off_cr_tot THEN v_off_commit
                ELSE (
                    pg_catalog.div(v_off_lcy_dr::NUMERIC * v_off_commit::NUMERIC, v_off_dr_tot::NUMERIC)
                    + CASE WHEN 2 * pg_catalog.mod(v_off_lcy_dr::NUMERIC * v_off_commit::NUMERIC, v_off_dr_tot::NUMERIC) >= v_off_dr_tot::NUMERIC THEN 1 ELSE 0 END
                )::BIGINT
            END;
        END IF;

        -- Build Hamilton inputs for DR legs (amount & LCY independently balanced!)
        FOR v_idx IN 1 .. jsonb_array_length(v_dr_map) LOOP
            v_leg := v_dr_map -> (v_idx - 1);
            v_rem_amt := (v_leg->>'amount_minor')::BIGINT;
            v_rem_lcy := COALESCE((v_leg->>'lcy_amount_minor')::BIGINT, v_rem_amt);
            v_dr_legs := v_dr_legs || jsonb_build_object('leg_no', v_idx, 'ratio_num', v_rem_amt, 'ratio_denom', v_off_dr_tot);
            IF v_off_lcy_dr > 0 THEN
                v_dr_lcy_legs := v_dr_lcy_legs || jsonb_build_object('leg_no', v_idx, 'ratio_num', v_rem_lcy, 'ratio_denom', v_off_lcy_dr);
            END IF;
        END LOOP;
        FOR v_idx IN 1 .. jsonb_array_length(v_dr_map) LOOP
            v_leg := v_dr_map -> (v_idx - 1);
            v_rem_amt := (v_leg->>'amount_minor')::BIGINT;
            v_rem_lcy := COALESCE((v_leg->>'lcy_amount_minor')::BIGINT, v_rem_amt);
            IF v_is_final THEN
                v_leg_commit := v_rem_amt;
                v_lcy_commit := v_rem_lcy;
            ELSE
                SELECT allocated_minor INTO v_leg_commit
                FROM accounting.fn_allocate_rational_hamilton(v_off_commit, v_dr_legs)
                WHERE leg_no = v_idx;
                IF v_off_lcy_dr = v_off_dr_tot AND v_off_lcy_cr = v_off_cr_tot THEN
                    v_lcy_commit := v_leg_commit;
                ELSE
                    SELECT allocated_minor INTO v_lcy_commit
                    FROM accounting.fn_allocate_rational_hamilton(v_off_lcy_cmt, v_dr_lcy_legs)
                    WHERE leg_no = v_idx;
                END IF;
            END IF;
            IF v_leg_commit <> 0 THEN
                v_commit_legs := v_commit_legs || jsonb_set(jsonb_set(v_leg, '{amount_minor}', to_jsonb(v_leg_commit)), '{lcy_amount_minor}', to_jsonb(v_lcy_commit));
            END IF;
            IF (v_rem_amt - v_leg_commit) <> 0 THEN
                v_new_rem_legs := v_new_rem_legs || jsonb_set(jsonb_set(v_leg, '{amount_minor}', to_jsonb(v_rem_amt - v_leg_commit)), '{lcy_amount_minor}', to_jsonb(v_rem_lcy - v_lcy_commit));
            END IF;
        END LOOP;

        -- Build Hamilton inputs for CR legs (amount & LCY independently balanced!)
        FOR v_idx IN 1 .. jsonb_array_length(v_cr_map) LOOP
            v_leg := v_cr_map -> (v_idx - 1);
            v_rem_amt := -(v_leg->>'amount_minor')::BIGINT;
            v_rem_lcy := -COALESCE((v_leg->>'lcy_amount_minor')::BIGINT, (v_leg->>'amount_minor')::BIGINT);
            v_cr_legs := v_cr_legs || jsonb_build_object('leg_no', v_idx, 'ratio_num', v_rem_amt, 'ratio_denom', v_off_cr_tot);
            IF v_off_lcy_cr > 0 THEN
                v_cr_lcy_legs := v_cr_lcy_legs || jsonb_build_object('leg_no', v_idx, 'ratio_num', v_rem_lcy, 'ratio_denom', v_off_lcy_cr);
            END IF;
        END LOOP;
        FOR v_idx IN 1 .. jsonb_array_length(v_cr_map) LOOP
            v_leg := v_cr_map -> (v_idx - 1);
            v_rem_amt := (v_leg->>'amount_minor')::BIGINT;
            v_rem_lcy := COALESCE((v_leg->>'lcy_amount_minor')::BIGINT, v_rem_amt);
            IF v_is_final THEN
                v_leg_commit := v_rem_amt;
                v_lcy_commit := v_rem_lcy;
            ELSE
                SELECT -allocated_minor INTO v_leg_commit
                FROM accounting.fn_allocate_rational_hamilton(v_off_commit, v_cr_legs)
                WHERE leg_no = v_idx;
                IF v_off_lcy_dr = v_off_dr_tot AND v_off_lcy_cr = v_off_cr_tot THEN
                    v_lcy_commit := v_leg_commit;
                ELSE
                    SELECT -allocated_minor INTO v_lcy_commit
                    FROM accounting.fn_allocate_rational_hamilton(v_off_lcy_cmt, v_cr_lcy_legs)
                    WHERE leg_no = v_idx;
                END IF;
            END IF;
            IF v_leg_commit <> 0 THEN
                v_commit_legs := v_commit_legs || jsonb_set(jsonb_set(v_leg, '{amount_minor}', to_jsonb(v_leg_commit)), '{lcy_amount_minor}', to_jsonb(v_lcy_commit));
            END IF;
            IF (v_rem_amt - v_leg_commit) <> 0 THEN
                v_new_rem_legs := v_new_rem_legs || jsonb_set(jsonb_set(v_leg, '{amount_minor}', to_jsonb(v_rem_amt - v_leg_commit)), '{lcy_amount_minor}', to_jsonb(v_rem_lcy - v_lcy_commit));
            END IF;
        END LOOP;
    END LOOP;

    -- Release inflight reservation for committed legs
    PERFORM accounting.fn_adjust_inflight_volumes(v_commit_legs, -1::SMALLINT);

    -- Emit immutable POSTED GL batch on fresh business_date
    INSERT INTO accounting.gl_journal_batches (
        ledger_code, posting_date, value_date, business_date, effective_at,
        idempotency_key, source_module, source_ref_id, status, is_manual,
        maker_id, checker_id, posting_rule_code, description
    ) VALUES (
        'BASE_0L', v_b_date, v_b_date, v_b_date, clock_timestamp(),
        p_event_idempotency_key, v_hold.source_module, v_hold.source_ref_id, 'POSTED', FALSE,
        p_actor_staff_id, p_checker_id, v_hold.template_code,
        'Commit inflight hold ' || p_hold_id::TEXT
    ) RETURNING batch_id INTO v_batch_id;

    -- Insert in canonical sorted order (P1-06)
    FOR v_leg IN
        SELECT value FROM jsonb_array_elements(v_commit_legs) value
        ORDER BY (value->>'gl_account_id')::BIGINT ASC,
                 (value->>'office_code') ASC,
                 (value->>'currency_code') ASC,
                 (value->>'fund_pool_code') ASC
    LOOP
        v_line_no := v_line_no + 1;
        INSERT INTO accounting.gl_journal_lines (
            batch_id, line_no, office_code, counterparty_office_code,
            gl_account_id, currency_code, amount_minor, lcy_amount_minor,
            fund_pool_code, open_item_ref, memo
        ) VALUES (
            v_batch_id, v_line_no,
            v_leg->>'office_code',
            NULLIF(v_leg->>'counterparty_office_code', ''),
            (v_leg->>'gl_account_id')::BIGINT,
            v_leg->>'currency_code',
            (v_leg->>'amount_minor')::BIGINT,
            COALESCE((v_leg->>'lcy_amount_minor')::BIGINT, (v_leg->>'amount_minor')::BIGINT),
            v_leg->>'fund_pool_code',
            NULLIF(v_leg->>'open_item_ref', ''),
            v_leg->>'memo'
        );
    END LOOP;

    UPDATE accounting.gl_inflight_holds
    SET committed_amount_minor = committed_amount_minor + v_commit,
        remaining_legs_json    = v_new_rem_legs,
        status                 = CASE WHEN v_is_final THEN 'COMMITTED' ELSE 'PARTIALLY_COMMITTED' END
    WHERE hold_id = p_hold_id;

    INSERT INTO accounting.gl_inflight_hold_events (
        hold_id, event_idempotency_key, event_type, delta_amount_minor,
        settled_gl_batch_id, effective_business_date, actor_staff_id, reason
    ) VALUES (
        p_hold_id, p_event_idempotency_key,
        CASE WHEN v_is_final THEN 'FINAL_COMMIT' ELSE 'PARTIAL_COMMIT' END,
        v_commit, v_batch_id, v_b_date, p_actor_staff_id, 'Inflight hold committed'
    );

    RETURN v_batch_id;
END;
$$;

-- ============================================================================
-- SECTION D: [P0-03 + P0-04] REVERSAL-AWARE FUND LINEAGE & IMMUTABILITY
-- ============================================================================

ALTER TABLE accounting.gl_fund_lot_allocations
    ADD COLUMN IF NOT EXISTS reverses_allocation_id UUID REFERENCES accounting.gl_fund_lot_allocations(allocation_id) ON DELETE RESTRICT;

CREATE UNIQUE INDEX IF NOT EXISTS uq_fund_lot_alloc_reverses_once
    ON accounting.gl_fund_lot_allocations (reverses_allocation_id)
    WHERE reverses_allocation_id IS NOT NULL;

ALTER TABLE accounting.gl_fund_lot_allocations
    DROP CONSTRAINT IF EXISTS gl_fund_lot_allocations_policy_applied_check;
ALTER TABLE accounting.gl_fund_lot_allocations
    ADD CONSTRAINT gl_fund_lot_allocations_policy_applied_check
    CHECK (policy_applied IN ('FIFO_RESTRICTED', 'PROPORTIONAL_HAMILTON', 'REVERSAL_CANCEL', 'REVERSAL_RESTORE'));

-- P0-04: Freeze gl_fund_lots against direct UPDATE tampering
CREATE OR REPLACE FUNCTION accounting.fn_guard_fund_lot_update()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, pg_catalog
AS $$
BEGIN
    IF COALESCE(current_setting('accounting.lineage_internal_write', true), 'off') <> 'on' THEN
        RAISE EXCEPTION 'FUND_LOT_DIRECT_UPDATE_FORBIDDEN: accounting.gl_fund_lots can only be updated by the fund lineage engine.'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    IF NEW.lot_id                <> OLD.lot_id
    OR NEW.ledger_code           <> OLD.ledger_code
    OR NEW.office_code           <> OLD.office_code
    OR NEW.gl_account_id         <> OLD.gl_account_id
    OR NEW.currency_code         <> OLD.currency_code
    OR NEW.fund_pool_code        <> OLD.fund_pool_code
    OR NEW.origin_batch_id       <> OLD.origin_batch_id
    OR NEW.origin_line_id        <> OLD.origin_line_id
    OR NEW.lineage_policy        <> OLD.lineage_policy
    OR NEW.source_tag            IS DISTINCT FROM OLD.source_tag
    OR NEW.acquired_date         <> OLD.acquired_date
    OR NEW.haul_due_date         IS DISTINCT FROM OLD.haul_due_date
    OR NEW.original_amount_minor <> OLD.original_amount_minor
    OR NEW.created_at            <> OLD.created_at THEN
        RAISE EXCEPTION 'FUND_LOT_CORE_IMMUTABLE: identity, origin, amount, acquired_date, haul_due_date, and lineage_policy on gl_fund_lots cannot be modified.';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_fund_lots_guard_update ON accounting.gl_fund_lots;
CREATE TRIGGER trg_fund_lots_guard_update
    BEFORE UPDATE ON accounting.gl_fund_lots
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_guard_fund_lot_update();

-- P0-04: Permanently lock 263100 = LOCKED_CORPUS and lock lineage_policy after activity
CREATE OR REPLACE FUNCTION accounting.fn_guard_gl_account_lineage_policy()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, pg_catalog
AS $$
BEGIN
    IF OLD.gl_code = '263100' AND NEW.lineage_policy <> 'LOCKED_CORPUS' THEN
        RAISE EXCEPTION 'WAQF_CORPUS_POLICY_LOCKED: Perpetual Cash Waqf account 263100 must remain LOCKED_CORPUS.';
    END IF;

    IF NEW.lineage_policy IS DISTINCT FROM OLD.lineage_policy THEN
        IF EXISTS (SELECT 1 FROM accounting.gl_fund_lots WHERE gl_account_id = OLD.id)
           OR EXISTS (
               SELECT 1 FROM accounting.gl_account_volumes
               WHERE gl_account_id = OLD.id AND (dr_volume_minor > 0 OR cr_volume_minor > 0)
           ) THEN
            RAISE EXCEPTION 'LINEAGE_POLICY_LOCKED_AFTER_ACTIVITY: cannot change lineage_policy on account % once lots or posted volume exist.', OLD.gl_code;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_gl_acct_guard_lineage_policy ON accounting.gl_accounts;
CREATE TRIGGER trg_gl_acct_guard_lineage_policy
    BEFORE UPDATE OF lineage_policy ON accounting.gl_accounts
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_guard_gl_account_lineage_policy();

-- P0-03: Fire lineage on both POSTED and REVERSED so same-TX POSTED -> REVERSED never skips B1!
CREATE OR REPLACE FUNCTION accounting.fn_trg_gl_line_apply_lineage()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, pg_catalog
AS $$
DECLARE
    v_ledger  TEXT;
    v_status  TEXT;
    v_post_dt DATE;
BEGIN
    SELECT ledger_code, status, posting_date
    INTO v_ledger, v_status, v_post_dt
    FROM accounting.gl_journal_batches
    WHERE batch_id = NEW.batch_id;

    IF v_status IN ('POSTED', 'REVERSED') THEN
        PERFORM accounting.fn_apply_line_to_fund_lineage(
            v_ledger, NEW.batch_id, NEW.line_id, NEW.office_code, NEW.gl_account_id,
            NEW.currency_code, NEW.fund_pool_code, NEW.amount_minor, v_post_dt,
            NEW.open_item_ref, NEW.memo
        );
    END IF;
    RETURN NULL;
END;
$$;

-- P0-03 + P0-04: Reversal-aware fund lineage engine with internal write GUC
CREATE OR REPLACE FUNCTION accounting.fn_apply_line_to_fund_lineage(
    p_ledger_code    TEXT,
    p_batch_id       BIGINT,
    p_line_id        BIGINT,
    p_office_code    TEXT,
    p_gl_account_id  BIGINT,
    p_currency_code  TEXT,
    p_fund_pool_code TEXT,
    p_amount_minor   BIGINT,
    p_posting_date   DATE,
    p_open_item_ref  TEXT DEFAULT NULL,
    p_memo           TEXT DEFAULT NULL
)
RETURNS VOID
LANGUAGE plpgsql
SET search_path = accounting, ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_acc               RECORD;
    v_batch_rev_id      BIGINT;
    v_rev_biz_date      DATE;
    v_orig_post_date    DATE;
    v_orig_biz_date     DATE;
    v_jurisdiction      TEXT;
    v_orig_line_id      BIGINT;
    v_line_no           SMALLINT;
    v_is_inflow         BOOLEAN;
    v_mag               BIGINT;
    v_rem_to_alloc      BIGINT;
    v_take              BIGINT;
    v_lot               RECORD;
    v_alloc_orig        RECORD;
    v_lot_arr           UUID[] := ARRAY[]::UUID[];
    v_legs              JSONB  := '[]'::jsonb;
    v_idx               INT    := 0;
    v_total_rem         BIGINT := 0;
    v_alloc             RECORD;
BEGIN
    IF p_ledger_code <> 'BASE_0L' OR p_amount_minor = 0 THEN
        RETURN;
    END IF;

    SELECT gl_code, normal_balance, lineage_policy
    INTO v_acc
    FROM accounting.gl_accounts
    WHERE id = p_gl_account_id;

    IF NOT FOUND OR v_acc.lineage_policy = 'NONE' THEN
        RETURN;
    END IF;

    IF v_acc.normal_balance = 'CR' THEN
        v_is_inflow := (p_amount_minor < 0);
    ELSE
        v_is_inflow := (p_amount_minor > 0);
    END IF;
    v_mag := abs(p_amount_minor);

    SELECT reverses_batch_id, business_date INTO v_batch_rev_id, v_rev_biz_date
    FROM accounting.gl_journal_batches
    WHERE batch_id = p_batch_id;

    -- ========================================================================
    -- REVERSAL PATH (P0-03 + NEW-P1-01 + NEW-P2-02): Exact reversal matching & dual-clock lock!
    -- ========================================================================
    IF v_batch_rev_id IS NOT NULL THEN
        IF EXISTS (SELECT 1 FROM accounting.gl_fund_lot_allocations WHERE consuming_line_id = p_line_id) THEN
            RETURN;
        END IF;

        SELECT posting_date, business_date INTO v_orig_post_date, v_orig_biz_date
        FROM accounting.gl_journal_batches
        WHERE batch_id = v_batch_rev_id;

        SELECT jurisdiction_code INTO v_jurisdiction
        FROM ref_data.offices
        WHERE office_code = p_office_code;

        SELECT line_no INTO v_line_no
        FROM accounting.gl_journal_lines
        WHERE line_id = p_line_id;

        SELECT l.line_id INTO v_orig_line_id
        FROM accounting.gl_journal_lines l
        WHERE l.batch_id = v_batch_rev_id
          AND l.gl_account_id = p_gl_account_id
          AND l.office_code = p_office_code
          AND l.currency_code = p_currency_code
          AND l.fund_pool_code = p_fund_pool_code
          AND l.amount_minor = -p_amount_minor
          AND (v_is_inflow OR NOT EXISTS (
              SELECT 1 FROM accounting.gl_fund_lots fl
              JOIN accounting.gl_fund_lot_allocations fla ON fla.lot_id = fl.lot_id
              WHERE fl.origin_line_id = l.line_id AND fla.policy_applied = 'REVERSAL_CANCEL'
          ))
          AND (NOT v_is_inflow OR NOT EXISTS (
              SELECT 1 FROM accounting.gl_fund_lot_allocations o
              JOIN accounting.gl_fund_lot_allocations r ON r.reverses_allocation_id = o.allocation_id
              WHERE o.consuming_line_id = l.line_id
          ))
        ORDER BY CASE WHEN l.line_no = v_line_no THEN 0 ELSE 1 END, l.line_id ASC
        LIMIT 1;

        IF v_orig_line_id IS NULL THEN
            RAISE EXCEPTION 'REVERSAL_ORIGINAL_LINE_NOT_FOUND: cannot locate mirrored line in batch % for line %.',
                v_batch_rev_id, p_line_id;
        END IF;

        IF NOT v_is_inflow THEN
            -- NEW-P1-01: Dual-clock anti-backdate check on 263100 Perpetual Cash Waqf!
            IF v_acc.lineage_policy = 'LOCKED_CORPUS'
               AND (p_posting_date <> v_orig_post_date
                    OR GREATEST(v_rev_biz_date, ref_data.fn_current_business_date(v_jurisdiction)) > LEAST(v_orig_post_date, v_orig_biz_date)) THEN
                RAISE EXCEPTION 'GL_NORMAL_BALANCE_FLOOR_BREACHED: WAQF_CORPUS_LOT_LOCKED: perpetual % lot cannot be reversed after endowment date (orig=%, rev=%, biz=%).',
                    v_acc.gl_code, v_orig_post_date, p_posting_date, GREATEST(v_rev_biz_date, ref_data.fn_current_business_date(v_jurisdiction));
            END IF;

            SELECT * INTO v_lot
            FROM accounting.gl_fund_lots
            WHERE origin_line_id = v_orig_line_id
            FOR UPDATE;

            IF NOT FOUND THEN
                RAISE EXCEPTION 'REVERSAL_LOT_NOT_FOUND: original lot for origin_line_id % missing.', v_orig_line_id;
            END IF;
            IF v_lot.consumed_amount_minor > 0 THEN
                RAISE EXCEPTION 'FUND_LOT_ALREADY_CONSUMED: cannot reverse lot % (consumed=% > 0).',
                    v_lot.lot_id, v_lot.consumed_amount_minor;
            END IF;

            INSERT INTO accounting.gl_fund_lot_allocations (
                lot_id, consuming_batch_id, consuming_line_id, policy_applied, allocated_minor
            ) VALUES (
                v_lot.lot_id, p_batch_id, p_line_id, 'REVERSAL_CANCEL', v_mag
            );

            PERFORM set_config('accounting.lineage_internal_write', 'on', TRUE);
            UPDATE accounting.gl_fund_lots
            SET consumed_amount_minor = original_amount_minor,
                lot_status            = 'EXHAUSTED',
                updated_at            = clock_timestamp()
            WHERE lot_id = v_lot.lot_id;
            PERFORM set_config('accounting.lineage_internal_write', 'off', TRUE);
            RETURN;
        ELSE
            -- Reversing an OUTFLOW: restore exact original lots preserving acquired_date & 354d haul_due_date!
            PERFORM set_config('accounting.lineage_internal_write', 'on', TRUE);
            FOR v_alloc_orig IN
                SELECT *
                FROM accounting.gl_fund_lot_allocations
                WHERE consuming_line_id = v_orig_line_id
                  AND policy_applied IN ('FIFO_RESTRICTED', 'PROPORTIONAL_HAMILTON')
                ORDER BY created_at ASC, allocation_id ASC
            LOOP
                INSERT INTO accounting.gl_fund_lot_allocations (
                    lot_id, consuming_batch_id, consuming_line_id, policy_applied,
                    allocated_minor, reverses_allocation_id
                ) VALUES (
                    v_alloc_orig.lot_id, p_batch_id, p_line_id, 'REVERSAL_RESTORE',
                    v_alloc_orig.allocated_minor, v_alloc_orig.allocation_id
                );

                UPDATE accounting.gl_fund_lots
                SET consumed_amount_minor = consumed_amount_minor - v_alloc_orig.allocated_minor,
                    lot_status = CASE
                        WHEN (consumed_amount_minor - v_alloc_orig.allocated_minor) = 0 THEN 'OPEN'
                        ELSE 'PARTIALLY_CONSUMED'
                    END,
                    updated_at = clock_timestamp()
                WHERE lot_id = v_alloc_orig.lot_id;
            END LOOP;
            PERFORM set_config('accounting.lineage_internal_write', 'off', TRUE);
            RETURN;
        END IF;
    END IF;

    -- ========================================================================
    -- NORMAL INFLOW PATH
    -- ========================================================================
    IF v_is_inflow THEN
        IF EXISTS (SELECT 1 FROM accounting.gl_fund_lots WHERE origin_line_id = p_line_id) THEN
            RETURN;
        END IF;
        INSERT INTO accounting.gl_fund_lots (
            ledger_code, office_code, home_org_path, gl_account_id, currency_code,
            fund_pool_code, origin_batch_id, origin_line_id, lineage_policy,
            source_tag, acquired_date, haul_due_date, original_amount_minor, lot_status
        ) VALUES (
            p_ledger_code, p_office_code, 'HO_00'::extensions.ltree, p_gl_account_id, p_currency_code,
            p_fund_pool_code, p_batch_id, p_line_id, v_acc.lineage_policy,
            COALESCE(NULLIF(p_open_item_ref, ''), NULLIF(left(p_memo, 120), ''), 'LOT:' || p_line_id::TEXT),
            p_posting_date,
            CASE WHEN v_acc.gl_code = '261100' THEN p_posting_date + 354 ELSE NULL END,
            v_mag,
            CASE WHEN v_acc.lineage_policy = 'LOCKED_CORPUS' THEN 'LOCKED_PERPETUAL' ELSE 'OPEN' END
        );
        RETURN;
    END IF;

    -- ========================================================================
    -- NORMAL OUTFLOW PATH
    -- ========================================================================
    IF EXISTS (SELECT 1 FROM accounting.gl_fund_lot_allocations WHERE consuming_line_id = p_line_id) THEN
        RETURN;
    END IF;

    IF v_acc.lineage_policy = 'LOCKED_CORPUS' THEN
        RAISE EXCEPTION 'GL_NORMAL_BALANCE_FLOOR_BREACHED: WAQF_CORPUS_LOT_LOCKED: perpetual % lot cannot be consumed (office=%, ccy=%, amount=%).',
            v_acc.gl_code, p_office_code, p_currency_code, v_mag;
    ELSIF v_acc.lineage_policy = 'FIFO_RESTRICTED' THEN
        v_rem_to_alloc := v_mag;
        PERFORM set_config('accounting.lineage_internal_write', 'on', TRUE);
        FOR v_lot IN
            SELECT lot_id, original_amount_minor, consumed_amount_minor, remaining_amount_minor
            FROM accounting.gl_fund_lots
            WHERE ledger_code = p_ledger_code
              AND office_code = p_office_code
              AND gl_account_id = p_gl_account_id
              AND currency_code = p_currency_code
              AND fund_pool_code = p_fund_pool_code
              AND lot_status IN ('OPEN', 'PARTIALLY_CONSUMED')
              AND remaining_amount_minor > 0
            ORDER BY acquired_date ASC, created_at ASC, lot_id ASC
            FOR UPDATE
        LOOP
            EXIT WHEN v_rem_to_alloc <= 0;
            v_take := LEAST(v_rem_to_alloc, v_lot.remaining_amount_minor);

            INSERT INTO accounting.gl_fund_lot_allocations (
                lot_id, consuming_batch_id, consuming_line_id, policy_applied, allocated_minor
            ) VALUES (
                v_lot.lot_id, p_batch_id, p_line_id, 'FIFO_RESTRICTED', v_take
            );

            UPDATE accounting.gl_fund_lots
            SET consumed_amount_minor = consumed_amount_minor + v_take,
                lot_status = CASE
                    WHEN (consumed_amount_minor + v_take) >= original_amount_minor THEN 'EXHAUSTED'
                    ELSE 'PARTIALLY_CONSUMED'
                END,
                updated_at = clock_timestamp()
            WHERE lot_id = v_lot.lot_id;

            v_rem_to_alloc := v_rem_to_alloc - v_take;
        END LOOP;
        PERFORM set_config('accounting.lineage_internal_write', 'off', TRUE);

        IF v_rem_to_alloc > 0 THEN
            RAISE EXCEPTION 'GL_NORMAL_BALANCE_FLOOR_BREACHED: INSUFFICIENT_RESTRICTED_LOTS: account % short by % minor units.',
                v_acc.gl_code, v_rem_to_alloc;
        END IF;
    ELSIF v_acc.lineage_policy = 'PROPORTIONAL_HAMILTON' THEN
        FOR v_lot IN
            SELECT lot_id, remaining_amount_minor
            FROM accounting.gl_fund_lots
            WHERE ledger_code = p_ledger_code
              AND office_code = p_office_code
              AND gl_account_id = p_gl_account_id
              AND currency_code = p_currency_code
              AND fund_pool_code = p_fund_pool_code
              AND lot_status IN ('OPEN', 'PARTIALLY_CONSUMED')
              AND remaining_amount_minor > 0
            ORDER BY acquired_date ASC, created_at ASC, lot_id ASC
            FOR UPDATE
        LOOP
            v_idx := v_idx + 1;
            v_lot_arr := array_append(v_lot_arr, v_lot.lot_id);
            v_total_rem := v_total_rem + v_lot.remaining_amount_minor;
        END LOOP;

        IF v_total_rem < v_mag THEN
            RAISE EXCEPTION 'GL_NORMAL_BALANCE_FLOOR_BREACHED: INSUFFICIENT_PROPORTIONAL_LOTS: account % available % < requested %.',
                v_acc.gl_code, v_total_rem, v_mag;
        END IF;

        FOR v_idx IN 1 .. array_length(v_lot_arr, 1) LOOP
            SELECT remaining_amount_minor INTO v_take
            FROM accounting.gl_fund_lots WHERE lot_id = v_lot_arr[v_idx];
            v_legs := v_legs || jsonb_build_object(
                'leg_no', v_idx,
                'ratio_num', v_take,
                'ratio_denom', v_total_rem
            );
        END LOOP;

        PERFORM set_config('accounting.lineage_internal_write', 'on', TRUE);
        FOR v_alloc IN
            SELECT leg_no, allocated_minor
            FROM accounting.fn_allocate_rational_hamilton(v_mag, v_legs)
            WHERE allocated_minor > 0
            ORDER BY leg_no ASC
        LOOP
            INSERT INTO accounting.gl_fund_lot_allocations (
                lot_id, consuming_batch_id, consuming_line_id, policy_applied, allocated_minor
            ) VALUES (
                v_lot_arr[v_alloc.leg_no], p_batch_id, p_line_id, 'PROPORTIONAL_HAMILTON', v_alloc.allocated_minor
            );

            UPDATE accounting.gl_fund_lots
            SET consumed_amount_minor = consumed_amount_minor + v_alloc.allocated_minor,
                lot_status = CASE
                    WHEN (consumed_amount_minor + v_alloc.allocated_minor) >= original_amount_minor THEN 'EXHAUSTED'
                    ELSE 'PARTIALLY_CONSUMED'
                END,
                updated_at = clock_timestamp()
            WHERE lot_id = v_lot_arr[v_alloc.leg_no];
        END LOOP;
        PERFORM set_config('accounting.lineage_internal_write', 'off', TRUE);
    END IF;
END;
$$;

-- ============================================================================
-- SECTION E: [P1-01 + P1-02 + P1-07 + P1-08 + P2-02] GL CORE & T4 BRIDGE
-- ============================================================================

-- P1-07 + P1-02: Unspoofable approved_at & active parent check
CREATE OR REPLACE FUNCTION accounting.fn_stamp_gl_batch_tritemporal()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, pg_catalog
AS $$
DECLARE
    v_parent_ledger TEXT;
    v_parent_status TEXT;
BEGIN
    NEW.recorded_at := clock_timestamp();
    IF NEW.effective_at IS NULL THEN
        NEW.effective_at := NEW.recorded_at;
    END IF;
    -- Axis 3: ALWAYS server-controlled; NEVER preserve caller-supplied approved_at!
    NEW.approved_at := CASE WHEN NEW.status = 'POSTED' THEN NEW.recorded_at ELSE NULL END;

    IF NEW.parent_base_batch_id IS NOT NULL THEN
        IF NEW.ledger_code = 'BASE_0L' THEN
            RAISE EXCEPTION 'INVALID_PARENT_BASE_BATCH: BASE_0L batch cannot reference parent_base_batch_id.';
        END IF;
        SELECT ledger_code, status INTO v_parent_ledger, v_parent_status
        FROM accounting.gl_journal_batches
        WHERE batch_id = NEW.parent_base_batch_id;
        IF NOT FOUND OR v_parent_ledger <> 'BASE_0L' THEN
            RAISE EXCEPTION 'INVALID_PARENT_BASE_BATCH: parent_base_batch_id % must be an existing BASE_0L batch.',
                NEW.parent_base_batch_id;
        END IF;
        IF v_parent_status = 'REVERSED' AND NEW.reverses_batch_id IS NULL THEN
            RAISE EXCEPTION 'INVALID_PARENT_BASE_BATCH: cannot attach new overlay batch to REVERSED parent batch_id %.',
                NEW.parent_base_batch_id;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION accounting.fn_guard_gl_batch_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, extensions, pg_catalog
AS $$
DECLARE
    v_closed_office RECORD;
    v_disabled_acc  TEXT;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: deleting gl_journal_batches (batch_id=%) is forbidden. Post a reversal batch instead.', OLD.batch_id;
    END IF;

    IF NEW.batch_id                 <> OLD.batch_id
    OR NEW.batch_uuid               <> OLD.batch_uuid
    OR NEW.ledger_code              <> OLD.ledger_code
    OR NEW.posting_date             <> OLD.posting_date
    OR NEW.value_date               <> OLD.value_date
    OR NEW.business_date            <> OLD.business_date
    OR NEW.idempotency_key          <> OLD.idempotency_key
    OR NEW.source_module            <> OLD.source_module
    OR NEW.source_ref_id            IS DISTINCT FROM OLD.source_ref_id
    OR NEW.is_manual                <> OLD.is_manual
    OR NEW.maker_id                 <> OLD.maker_id
    OR NEW.reverses_batch_id        IS DISTINCT FROM OLD.reverses_batch_id
    OR NEW.description              <> OLD.description
    OR NEW.created_at               <> OLD.created_at
    OR NEW.gl_posting_template_code IS DISTINCT FROM OLD.gl_posting_template_code
    OR NEW.effective_at             IS DISTINCT FROM OLD.effective_at
    OR NEW.recorded_at              IS DISTINCT FROM OLD.recorded_at
    OR NEW.parent_base_batch_id     IS DISTINCT FROM OLD.parent_base_batch_id
    OR NEW.posting_rule_code        IS DISTINCT FROM OLD.posting_rule_code
    OR NEW.prior_period_adjustment  IS DISTINCT FROM OLD.prior_period_adjustment THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: immutable columns on gl_journal_batches (batch_id=%) cannot be modified.', OLD.batch_id;
    END IF;

    IF OLD.approved_at IS NOT NULL AND NEW.approved_at IS DISTINCT FROM OLD.approved_at THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: approved_at cannot be altered once stamped on batch_id=%.', OLD.batch_id;
    END IF;

    IF NOT (
        (OLD.status = 'INAU'   AND NEW.status = 'POSTED')
        OR (OLD.status = 'POSTED' AND NEW.status = 'REVERSED')
    ) THEN
        RAISE EXCEPTION 'INVALID_BATCH_TRANSITION: cannot transition batch_id=% from % to %.', OLD.batch_id, OLD.status, NEW.status;
    END IF;

    IF OLD.checker_id IS NOT NULL AND NEW.checker_id IS DISTINCT FROM OLD.checker_id THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: checker_id cannot be altered once assigned on batch_id=%.', OLD.batch_id;
    END IF;

    IF OLD.status = 'INAU' AND NEW.status = 'POSTED' THEN
        SELECT l.office_code, MAX(c.closing_date) AS closed_through
        INTO v_closed_office
        FROM accounting.gl_journal_lines l
        JOIN accounting.gl_closures c ON c.office_code = l.office_code
        WHERE l.batch_id = NEW.batch_id
        GROUP BY l.office_code
        HAVING MAX(c.closing_date) >= NEW.posting_date
        LIMIT 1;

        IF FOUND THEN
            RAISE EXCEPTION 'ACCOUNTING_CLOSED: cannot post INAU batch_id=% on % for office % (closed through %).',
                NEW.batch_id, NEW.posting_date, v_closed_office.office_code, v_closed_office.closed_through;
        END IF;

        SELECT a.gl_code INTO v_disabled_acc
        FROM accounting.gl_journal_lines l
        JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
        WHERE l.batch_id = NEW.batch_id AND a.disabled = TRUE
        LIMIT 1;

        IF FOUND THEN
            RAISE EXCEPTION 'GL_ACCOUNT_DISABLED: cannot post INAU batch_id=% referencing disabled account %.',
                NEW.batch_id, v_disabled_acc;
        END IF;

        IF NEW.posted_at IS NULL THEN
            NEW.posted_at := clock_timestamp();
        END IF;
        -- P1-07: ALWAYS stamp fresh server timestamp on INAU -> POSTED
        NEW.approved_at := clock_timestamp();
    END IF;

    RETURN NEW;
END;
$$;

-- P1-02: Require delta_capable = TRUE on all EXT_* overlay lines
CREATE OR REPLACE FUNCTION accounting.fn_validate_gl_line_insert()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, extensions, pg_catalog
AS $$
DECLARE
    v_acc    RECORD;
    v_batch  RECORD;
    v_closed DATE;
BEGIN
    SELECT batch_id, ledger_code, posting_date, is_manual, status INTO v_batch
    FROM accounting.gl_journal_batches
    WHERE batch_id = NEW.batch_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'BATCH_NOT_FOUND: batch_id % does not exist.', NEW.batch_id;
    END IF;
    IF v_batch.status = 'REVERSED' THEN
        RAISE EXCEPTION 'BATCH_REVERSED: cannot add lines to reversed batch_id %.', NEW.batch_id;
    END IF;

    SELECT gl_code, account_class, fund_class, account_usage, disabled, manual_entries_allowed, delta_capable, requires_juristic_triple_entry
    INTO v_acc
    FROM accounting.gl_accounts
    WHERE id = NEW.gl_account_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'GL_ACCOUNT_NOT_FOUND: gl_account_id % does not exist.', NEW.gl_account_id;
    END IF;
    IF v_acc.account_usage <> 'DETAIL' THEN
        RAISE EXCEPTION 'HEADER_ACCOUNT_NOT_POSTABLE: account % is HEADER; only DETAIL accounts accept journal lines.', v_acc.gl_code;
    END IF;
    IF v_acc.disabled THEN
        RAISE EXCEPTION 'GL_ACCOUNT_DISABLED: account % is disabled.', v_acc.gl_code;
    END IF;
    IF v_batch.ledger_code <> 'BASE_0L' AND NOT v_acc.delta_capable THEN
        IF COALESCE(v_acc.requires_juristic_triple_entry, FALSE) THEN
            RAISE EXCEPTION 'DELTA_LEDGER_TRIPLE_ENTRY_FORBIDDEN: EXT_LEDGER_REQUIRES_DELTA_CAPABLE: account % (delta_capable=false, triple-entry) cannot post to overlay ledger %.',
                v_acc.gl_code, v_batch.ledger_code;
        END IF;
        RAISE EXCEPTION 'EXT_LEDGER_REQUIRES_DELTA_CAPABLE: account % (delta_capable=false) cannot post to overlay ledger %.',
            v_acc.gl_code, v_batch.ledger_code;
    END IF;
    IF v_batch.is_manual AND NOT v_acc.manual_entries_allowed THEN
        RAISE EXCEPTION 'MANUAL_ENTRY_NOT_ALLOWED: account % does not allow manual journal entries.', v_acc.gl_code;
    END IF;

    IF NEW.fund_pool_code = 'SOCIAL_FUND'
       AND v_acc.fund_class = 'COMMERCIAL'
       AND v_acc.account_class IN ('REVENUE', 'EXPENSE', 'EXPENSE_OR_ATTRIBUTION', 'ZAKAT_EXPENSE', 'TAX_EXPENSE') THEN
        RAISE EXCEPTION 'SHARIA_FUND_COMMINGLING_VIOLATION: SOCIAL_FUND cannot post to commercial P&L account %.', v_acc.gl_code;
    END IF;

    SELECT MAX(closing_date) INTO v_closed
    FROM accounting.gl_closures
    WHERE office_code = NEW.office_code;

    IF v_closed IS NOT NULL AND v_batch.posting_date <= v_closed THEN
        RAISE EXCEPTION 'ACCOUNTING_CLOSED: cannot post on % for office % (closed through %).',
            v_batch.posting_date, NEW.office_code, v_closed;
    END IF;

    RETURN NEW;
END;
$$;

-- P2-02: Validate gl_posting_template_legs accounts on INSERT/UPDATE
CREATE OR REPLACE FUNCTION accounting.fn_guard_gl_tpl_leg()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, pg_catalog
AS $$
DECLARE
    v_acc RECORD;
BEGIN
    IF NEW.account_source_type = 'FIXED_GL' THEN
        SELECT gl_code, account_usage, disabled, delta_capable INTO v_acc
        FROM accounting.gl_accounts
        WHERE id = NEW.fixed_gl_account_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'GL_ACCOUNT_NOT_FOUND: fixed_gl_account_id % missing.', NEW.fixed_gl_account_id;
        END IF;
        IF v_acc.account_usage <> 'DETAIL' OR v_acc.disabled THEN
            RAISE EXCEPTION 'INVALID_TEMPLATE_GL_ACCOUNT: account % must be active DETAIL.', v_acc.gl_code;
        END IF;
        IF NEW.ledger_scope <> 'BASE_0L' AND NOT v_acc.delta_capable THEN
            RAISE EXCEPTION 'EXT_LEDGER_REQUIRES_DELTA_CAPABLE: template leg on % cannot reference non-delta account %.',
                NEW.ledger_scope, v_acc.gl_code;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_gl_tpl_leg_guard ON accounting.gl_posting_template_legs;
CREATE TRIGGER trg_gl_tpl_leg_guard
    BEFORE INSERT OR UPDATE ON accounting.gl_posting_template_legs
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_guard_gl_tpl_leg();

-- P1-01 + P1-06 + P2-02: Upgrade fn_post_from_template (Sharia policy, FX LCY, sorted lines)
CREATE OR REPLACE FUNCTION accounting.fn_post_from_template(
    p_template_code      TEXT,
    p_idempotency_key    TEXT,
    p_origin_office_code TEXT,
    p_currency_code      TEXT,
    p_components_json    JSONB,
    p_context_json       JSONB DEFAULT '{}'::jsonb,
    p_value_date         DATE DEFAULT NULL,
    p_business_date      DATE DEFAULT NULL,
    p_maker_id           TEXT DEFAULT 'SYSTEM',
    p_checker_id         TEXT DEFAULT NULL,
    p_source_ref_id      TEXT DEFAULT NULL,
    p_description        TEXT DEFAULT NULL,
    p_dest_office_code   TEXT DEFAULT NULL,
    p_effective_at       TIMESTAMPTZ DEFAULT NULL
)
RETURNS BIGINT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = accounting, ref_data, platform_ops, extensions, pg_catalog
AS $$
DECLARE
    v_tpl           accounting.gl_posting_templates%ROWTYPE;
    v_jurisdiction  TEXT;
    v_profile_code  TEXT;
    v_b_date        DATE;
    v_val_date      DATE;
    v_sp_payload    JSONB;
    v_sp_res        RECORD;
    v_ledger        TEXT;
    v_base_batch_id BIGINT := NULL;
    v_batch_id      BIGINT;
    v_lines         JSONB;
    v_line          JSONB;
    v_line_no       INT;
    v_idem          TEXT;
BEGIN
    SELECT * INTO v_tpl FROM accounting.gl_posting_templates WHERE template_code = p_template_code;
    IF NOT FOUND OR NOT v_tpl.is_active THEN
        RAISE EXCEPTION 'POSTING_TEMPLATE_NOT_ACTIVE: template % is missing or inactive.', p_template_code;
    END IF;

    SELECT jurisdiction_code, sharia_policy_profile_code
    INTO v_jurisdiction, v_profile_code
    FROM ref_data.offices
    WHERE office_code = p_origin_office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', p_origin_office_code;
    END IF;

    v_b_date   := COALESCE(p_business_date, ref_data.fn_current_business_date(v_jurisdiction));
    v_val_date := COALESCE(p_value_date, v_b_date);

    -- P2-02: Enforce multi-madhhab Sharia policy engine on TAZIR_CHARITY templates
    IF v_tpl.sharia_contract_tag = 'TAZIR_CHARITY' THEN
        v_sp_payload := jsonb_build_object(
            'debtor_solvency_status', COALESCE(NULLIF(p_context_json->>'debtor_solvency_status', ''), 'SOLVENT'),
            'force_majeure',          COALESCE((p_context_json->>'force_majeure')::BOOLEAN, FALSE),
            'is_compounding',         COALESCE((p_context_json->>'is_compounding')::BOOLEAN, FALSE),
            'bank_revenue_share_bps', COALESCE((p_context_json->>'bank_revenue_share_bps')::INT, 0),
            'gl_dest_code',           COALESCE(NULLIF(p_context_json->>'gl_dest_code', ''), '262100')
        );
        SELECT * INTO v_sp_res
        FROM ref_data.evaluate_sharia_policy(v_profile_code, 'TAZIR_LATE_PENALTY', v_b_date, v_sp_payload);
        IF NOT COALESCE(v_sp_res.is_compliant, FALSE) THEN
            RAISE EXCEPTION 'SHARIA_POLICY_VIOLATION: template % blocked under profile % (verdict=%, citation=%, failed=%).',
                p_template_code, v_profile_code, v_sp_res.verdict, v_sp_res.primary_citation, v_sp_res.failed_guards;
        END IF;
    END IF;

    FOR v_ledger IN
        SELECT l.ledger_scope
        FROM accounting.gl_posting_template_legs l
        JOIN accounting.gl_ledgers g ON g.ledger_code = l.ledger_scope AND g.is_active = TRUE
        WHERE l.template_code = p_template_code
        GROUP BY l.ledger_scope
        ORDER BY CASE WHEN l.ledger_scope = 'BASE_0L' THEN 0 ELSE 1 END, l.ledger_scope ASC
    LOOP
        v_lines := accounting.fn_compile_template_legs(
            p_template_code, v_ledger, p_origin_office_code, p_dest_office_code,
            p_currency_code, p_components_json, p_context_json,
            v_tpl.auto_inject_rak, 'RAK:' || p_idempotency_key
        );

        IF jsonb_array_length(v_lines) < 2 THEN
            RAISE EXCEPTION 'POSTING_INSUFFICIENT_LINES: template % ledger % compiled < 2 lines.', p_template_code, v_ledger;
        END IF;

        v_idem := CASE WHEN v_ledger = 'BASE_0L' THEN p_idempotency_key ELSE p_idempotency_key || '::' || v_ledger END;

        INSERT INTO accounting.gl_journal_batches (
            ledger_code, posting_date, value_date, business_date, effective_at,
            idempotency_key, source_module, source_ref_id, status, is_manual,
            maker_id, checker_id, parent_base_batch_id, posting_rule_code,
            gl_posting_template_code, description
        ) VALUES (
            v_ledger, v_b_date, v_val_date, v_b_date, COALESCE(p_effective_at, clock_timestamp()),
            v_idem, v_tpl.source_module, p_source_ref_id, 'POSTED', FALSE,
            p_maker_id, p_checker_id,
            CASE WHEN v_ledger = 'BASE_0L' THEN NULL ELSE v_base_batch_id END,
            p_template_code, v_tpl.juristic_template_code,
            COALESCE(p_description, v_tpl.template_name)
        ) RETURNING batch_id INTO v_batch_id;

        IF v_ledger = 'BASE_0L' THEN
            v_base_batch_id := v_batch_id;
        END IF;

        v_line_no := 0;
        FOR v_line IN SELECT value FROM jsonb_array_elements(v_lines) LOOP
            v_line_no := v_line_no + 1;
            INSERT INTO accounting.gl_journal_lines (
                batch_id, line_no, office_code, counterparty_office_code,
                gl_account_id, currency_code, amount_minor, lcy_amount_minor,
                fund_pool_code, open_item_ref, memo
            ) VALUES (
                v_batch_id, v_line_no,
                v_line->>'office_code',
                NULLIF(v_line->>'counterparty_office_code', ''),
                (v_line->>'gl_account_id')::BIGINT,
                v_line->>'currency_code',
                (v_line->>'amount_minor')::BIGINT,
                COALESCE((v_line->>'lcy_amount_minor')::BIGINT, (v_line->>'amount_minor')::BIGINT),
                v_line->>'fund_pool_code',
                NULLIF(v_line->>'open_item_ref', ''),
                v_line->>'memo'
            );
        END LOOP;
    END LOOP;

    IF v_base_batch_id IS NULL THEN
        RAISE EXCEPTION 'BASE_0L_REQUIRED: template % has no BASE_0L legs configured.', p_template_code;
    END IF;
    RETURN v_base_batch_id;
END;
$$;

-- P1-02 + P1-07 + P1-06: Harden fn_reverse_gl_batch
CREATE OR REPLACE FUNCTION accounting.fn_reverse_gl_batch(
    p_batch_id          BIGINT,
    p_idempotency_key   TEXT,
    p_maker_id          TEXT,
    p_checker_id        TEXT,
    p_reason            TEXT,
    p_at_effective_date BOOLEAN DEFAULT TRUE
)
RETURNS BIGINT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = accounting, ref_data, pg_catalog
AS $$
DECLARE
    v_orig           accounting.gl_journal_batches%ROWTYPE;
    v_child          accounting.gl_journal_batches%ROWTYPE;
    v_max_closed     DATE;
    v_jurisdiction   TEXT;
    v_rev_post_date  DATE;
    v_rev_biz_date   DATE;
    v_ppa            BOOLEAN := FALSE;
    v_rev_base_id    BIGINT;
    v_rev_child_id   BIGINT;
    v_ln             RECORD;
    v_ln_no          INT;
BEGIN
    IF NULLIF(btrim(p_maker_id), '') IS NULL
       OR NULLIF(btrim(p_checker_id), '') IS NULL
       OR btrim(p_checker_id) = btrim(p_maker_id) THEN
        RAISE EXCEPTION 'REVERSAL_4EYES_REQUIRED: reversing GL batch % requires distinct non-blank maker_id and checker_id.', p_batch_id;
    END IF;

    SELECT * INTO v_orig FROM accounting.gl_journal_batches WHERE batch_id = p_batch_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'BATCH_NOT_FOUND: batch_id % does not exist.', p_batch_id;
    END IF;
    IF v_orig.parent_base_batch_id IS NOT NULL THEN
        RAISE EXCEPTION 'STANDALONE_OVERLAY_REVERSAL_FORBIDDEN: reverse parent BASE_0L batch % instead of overlay child %.',
            v_orig.parent_base_batch_id, p_batch_id;
    END IF;
    IF v_orig.status <> 'POSTED' THEN
        RAISE EXCEPTION 'INVALID_REVERSAL_STATE: batch_id % is in status % (expected POSTED).', p_batch_id, v_orig.status;
    END IF;
    IF v_orig.reverses_batch_id IS NOT NULL THEN
        RAISE EXCEPTION 'REVERSAL_OF_REVERSAL_FORBIDDEN: batch_id % is already a reversal batch.', p_batch_id;
    END IF;

    -- Include BOTH base batch AND active EXT_* child batches in closed-period check (P1-02)
    SELECT MAX(c.closing_date), MIN(o.jurisdiction_code)
    INTO v_max_closed, v_jurisdiction
    FROM accounting.gl_journal_lines l
    JOIN accounting.gl_journal_batches b ON b.batch_id = l.batch_id
    JOIN ref_data.offices o ON o.office_code = l.office_code
    LEFT JOIN accounting.gl_closures c ON c.office_code = l.office_code
    WHERE b.batch_id = p_batch_id
       OR (b.parent_base_batch_id = p_batch_id AND b.status = 'POSTED');

    v_rev_biz_date := ref_data.fn_current_business_date(COALESCE(v_jurisdiction, 'ID'));

    IF v_max_closed IS NOT NULL AND v_orig.posting_date <= v_max_closed THEN
        IF p_at_effective_date THEN
            RAISE EXCEPTION 'CLOSED_PERIOD_REVERSAL_REQUIRES_CURRENT_DATE: batch % posting_date % is in closed period (through %); pass p_at_effective_date = FALSE to post prior-period adjustment on open date %.',
                p_batch_id, v_orig.posting_date, v_max_closed, v_rev_biz_date;
        END IF;
        v_rev_post_date := v_rev_biz_date;
        v_ppa := TRUE;
    ELSE
        v_rev_post_date := CASE WHEN p_at_effective_date THEN v_orig.posting_date ELSE v_rev_biz_date END;
        v_ppa := FALSE;
    END IF;

    INSERT INTO accounting.gl_journal_batches (
        ledger_code, posting_date, value_date, business_date, effective_at,
        idempotency_key, source_module, source_ref_id, status, is_manual,
        maker_id, checker_id, reverses_batch_id, posting_rule_code,
        gl_posting_template_code, prior_period_adjustment, description
    ) VALUES (
        v_orig.ledger_code, v_rev_post_date, v_orig.value_date, v_rev_biz_date, clock_timestamp(),
        p_idempotency_key, v_orig.source_module, v_orig.source_ref_id, 'POSTED', FALSE,
        btrim(p_maker_id), btrim(p_checker_id), v_orig.batch_id, v_orig.posting_rule_code,
        v_orig.gl_posting_template_code, v_ppa, COALESCE(p_reason, 'Reversal of batch ' || p_batch_id)
    ) RETURNING batch_id INTO v_rev_base_id;

    v_ln_no := 0;
    FOR v_ln IN
        SELECT * FROM accounting.gl_journal_lines
        WHERE batch_id = v_orig.batch_id
        ORDER BY gl_account_id ASC, office_code ASC, currency_code ASC, fund_pool_code ASC, line_no ASC
    LOOP
        v_ln_no := v_ln_no + 1;
        INSERT INTO accounting.gl_journal_lines (
            batch_id, line_no, office_code, counterparty_office_code,
            gl_account_id, currency_code, amount_minor, lcy_amount_minor,
            fund_pool_code, external_owner_id, open_item_ref, memo
        ) VALUES (
            v_rev_base_id, v_ln_no, v_ln.office_code, v_ln.counterparty_office_code,
            v_ln.gl_account_id, v_ln.currency_code, -v_ln.amount_minor, -v_ln.lcy_amount_minor,
            v_ln.fund_pool_code, v_ln.external_owner_id, v_ln.open_item_ref, 'REV: ' || COALESCE(v_ln.memo, '')
        );
    END LOOP;

    UPDATE accounting.gl_journal_batches SET status = 'REVERSED' WHERE batch_id = v_orig.batch_id;

    FOR v_child IN
        SELECT * FROM accounting.gl_journal_batches
        WHERE parent_base_batch_id = v_orig.batch_id AND status = 'POSTED'
        ORDER BY batch_id ASC
        FOR UPDATE
    LOOP
        INSERT INTO accounting.gl_journal_batches (
            ledger_code, posting_date, value_date, business_date, effective_at,
            idempotency_key, source_module, source_ref_id, status, is_manual,
            maker_id, checker_id, reverses_batch_id, parent_base_batch_id,
            posting_rule_code, gl_posting_template_code, prior_period_adjustment, description
        ) VALUES (
            v_child.ledger_code, v_rev_post_date, v_child.value_date, v_rev_biz_date, clock_timestamp(),
            p_idempotency_key || '::' || v_child.ledger_code, v_child.source_module, v_child.source_ref_id, 'POSTED', FALSE,
            btrim(p_maker_id), btrim(p_checker_id), v_child.batch_id, v_rev_base_id,
            v_child.posting_rule_code, v_child.gl_posting_template_code, v_ppa,
            'Overlay reversal of batch ' || v_child.batch_id
        ) RETURNING batch_id INTO v_rev_child_id;

        v_ln_no := 0;
        FOR v_ln IN
            SELECT * FROM accounting.gl_journal_lines
            WHERE batch_id = v_child.batch_id
            ORDER BY gl_account_id ASC, office_code ASC, currency_code ASC, fund_pool_code ASC, line_no ASC
        LOOP
            v_ln_no := v_ln_no + 1;
            INSERT INTO accounting.gl_journal_lines (
                batch_id, line_no, office_code, counterparty_office_code,
                gl_account_id, currency_code, amount_minor, lcy_amount_minor,
                fund_pool_code, external_owner_id, open_item_ref, memo
            ) VALUES (
                v_rev_child_id, v_ln_no, v_ln.office_code, v_ln.counterparty_office_code,
                v_ln.gl_account_id, v_ln.currency_code, -v_ln.amount_minor, -v_ln.lcy_amount_minor,
                v_ln.fund_pool_code, v_ln.external_owner_id, v_ln.open_item_ref, 'REV: ' || COALESCE(v_ln.memo, '')
            );
        END LOOP;

        UPDATE accounting.gl_journal_batches SET status = 'REVERSED' WHERE batch_id = v_child.batch_id;
    END LOOP;

    RETURN v_rev_base_id;
END;
$$;

-- P1-08: Complete T4 -> T1 GL Bridge (add financing.contract_transactions + scope fund_movements & shareholder_transactions)
DROP FUNCTION IF EXISTS accounting.fn_verify_gl_batch_link(BIGINT, TEXT, TEXT);
CREATE OR REPLACE FUNCTION accounting.fn_verify_gl_batch_link(
    p_batch_id       BIGINT,
    p_office_code    TEXT DEFAULT NULL,
    p_currency_code  TEXT DEFAULT NULL,
    p_is_reversal    BOOLEAN DEFAULT FALSE
)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = accounting, pg_catalog
AS $$
BEGIN
    IF pg_catalog.pg_trigger_depth() = 0 THEN
        RAISE EXCEPTION 'DIRECT_CALL_FORBIDDEN: fn_verify_gl_batch_link is trigger-only.'
            USING ERRCODE = 'insufficient_privilege';
    END IF;
    IF p_batch_id IS NULL THEN
        RETURN FALSE;
    END IF;
    RETURN EXISTS (
        SELECT 1
        FROM accounting.gl_journal_batches b
        WHERE b.batch_id = p_batch_id
          AND b.ledger_code = 'BASE_0L'
          AND b.status = 'POSTED'
          AND (p_is_reversal OR b.reverses_batch_id IS NULL)
          AND (
              (p_office_code IS NULL AND p_currency_code IS NULL)
              OR EXISTS (
                  SELECT 1 FROM accounting.gl_journal_lines l
                  WHERE l.batch_id = b.batch_id
                    AND (p_office_code IS NULL OR l.office_code = p_office_code)
                    AND (p_currency_code IS NULL OR l.currency_code = p_currency_code)
              )
          )
    );
END;
$$;

REVOKE ALL ON FUNCTION accounting.fn_verify_gl_batch_link(BIGINT, TEXT, TEXT, BOOLEAN)
    FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION accounting.fn_verify_gl_batch_link(BIGINT, TEXT, TEXT, BOOLEAN)
    TO app_core_runtime, service_role, postgres;

CREATE OR REPLACE FUNCTION accounting.fn_trg_guard_t4_gl_batch_ref()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, social_finance, treasury, pg_catalog
AS $$
DECLARE
    v_batch_ref           BIGINT;
    v_office              TEXT := NULL;
    v_ccy                 TEXT := NULL;
    v_is_rev              BOOLEAN := FALSE;
    v_is_admin_nopost     BOOLEAN := FALSE;
BEGIN
    IF TG_TABLE_SCHEMA = 'financing' AND TG_TABLE_NAME = 'contract_transactions' THEN
        v_batch_ref := NEW.gl_batch_ref;
        v_office    := NEW.office_code;
        v_ccy       := NEW.currency_code;
        v_is_rev    := (NEW.reverses_tx_id IS NOT NULL);
    ELSIF TG_TABLE_SCHEMA = 'funding' AND TG_TABLE_NAME = 'deposit_transactions' THEN
        v_batch_ref := NEW.gl_batch_ref_id;
        v_office    := NEW.office_code;
        v_ccy       := NEW.currency_code;
        v_is_rev    := (NEW.reverses_txn_id IS NOT NULL);
    ELSIF TG_TABLE_SCHEMA = 'social_finance' AND TG_TABLE_NAME = 'fund_movements' THEN
        v_batch_ref := NEW.gl_batch_ref_id;
        v_is_rev    := (NEW.reverses_movement_id IS NOT NULL);
        SELECT office_code, currency_code INTO v_office, v_ccy
        FROM social_finance.custodial_funds
        WHERE fund_id = NEW.fund_id;
    ELSIF TG_TABLE_SCHEMA = 'treasury' AND TG_TABLE_NAME = 'shareholder_transactions' THEN
        v_batch_ref       := NEW.gl_batch_ref_id;
        v_is_rev          := (NEW.reverses_txn_id IS NOT NULL);
        v_is_admin_nopost := (NEW.txn_type IN ('SUBSCRIPTION_REQUEST', 'SUBSCRIPTION_REJECT'));
        SELECT office_code, currency_code INTO v_office, v_ccy
        FROM treasury.shareholder_accounts
        WHERE share_account_id = NEW.share_account_id;
    END IF;

    IF v_batch_ref IS NULL THEN
        IF v_is_admin_nopost THEN
            RETURN NEW;
        END IF;
        IF COALESCE(current_setting('accounting.require_subledger_gl_post', true), 'off') = 'on' THEN
            RAISE EXCEPTION 'GL_POSTING_REQUIRED_IN_STRICT_MODE: %.% requires non-null GL batch reference.',
                TG_TABLE_SCHEMA, TG_TABLE_NAME;
        END IF;
        RETURN NEW;
    END IF;

    IF NOT accounting.fn_verify_gl_batch_link(v_batch_ref, v_office, v_ccy, v_is_rev) THEN
        RAISE EXCEPTION 'INVALID_GL_BATCH_LINK: %.% gl_batch_ref % does not match an active POSTED BASE_0L batch (office=%, ccy=%, is_rev=%).',
            TG_TABLE_SCHEMA, TG_TABLE_NAME, v_batch_ref, v_office, v_ccy, v_is_rev;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_fin_txn_verify_gl_ref ON financing.contract_transactions;
CREATE TRIGGER trg_fin_txn_verify_gl_ref
    BEFORE INSERT ON financing.contract_transactions
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_trg_guard_t4_gl_batch_ref();

-- ============================================================================
-- SECTION F: [P1-04 + P1-05 + P2-01 + P3-01] RECON HARDENING & HYGIENE
-- ============================================================================

-- P1-04: Unified 2 active partial UNIQUE indexes on recon_matches (blocks READ COMMITTED skew!)
DROP INDEX IF EXISTS accounting.uq_recon_match_ext_pair;
DROP INDEX IF EXISTS accounting.uq_recon_match_gl_pair;
DROP INDEX IF EXISTS accounting.uq_recon_match_ext_solo;
DROP INDEX IF EXISTS accounting.uq_recon_match_gl_solo;

CREATE UNIQUE INDEX IF NOT EXISTS uq_recon_match_ext_active
    ON accounting.recon_matches (ext_entry_id)
    WHERE status = 'MATCHED' AND ext_entry_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS uq_recon_match_gl_active
    ON accounting.recon_matches (gl_line_id)
    WHERE status = 'MATCHED' AND gl_line_id IS NOT NULL;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conname = 'chk_recon_match_cardinality_shape'
          AND conrelid = 'accounting.recon_matches'::regclass
    ) THEN
        ALTER TABLE accounting.recon_matches
            ADD CONSTRAINT chk_recon_match_cardinality_shape CHECK (
                (match_cardinality = 'ONE_TO_ONE' AND ext_entry_id IS NOT NULL AND gl_line_id IS NOT NULL)
                OR (match_cardinality IN ('ONE_TO_MANY', 'MANY_TO_ONE') AND ((ext_entry_id IS NOT NULL) <> (gl_line_id IS NOT NULL)))
            );
    END IF;
END;
$$;

CREATE OR REPLACE FUNCTION accounting.fn_guard_recon_match()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, pg_catalog
AS $$
DECLARE
    v_ext_ccy TEXT;
    v_gl_ccy  TEXT;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'NO_AUDIT_ERASURE: accounting.recon_matches cannot be deleted.'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NEW.match_id          <> OLD.match_id
        OR NEW.run_id            <> OLD.run_id
        OR NEW.match_group_id    <> OLD.match_group_id
        OR NEW.rule_code         <> OLD.rule_code
        OR NEW.match_cardinality <> OLD.match_cardinality
        OR NEW.ext_entry_id      IS DISTINCT FROM OLD.ext_entry_id
        OR NEW.gl_line_id        IS DISTINCT FROM OLD.gl_line_id
        OR NEW.currency_code     <> OLD.currency_code
        OR NEW.ext_amount_minor  IS DISTINCT FROM OLD.ext_amount_minor
        OR NEW.gl_amount_minor   IS DISTINCT FROM OLD.gl_amount_minor THEN
            RAISE EXCEPTION 'RECON_MATCH_IMMUTABLE: only status transition MATCHED -> UNMATCHED_REVERSED is allowed.';
        END IF;
        IF NOT (OLD.status = 'MATCHED' AND NEW.status = 'UNMATCHED_REVERSED') THEN
            RAISE EXCEPTION 'RECON_MATCH_INVALID_TRANSITION: cannot transition match % from % to %.',
                OLD.match_id, OLD.status, NEW.status;
        END IF;
        RETURN NEW;
    END IF;

    IF NEW.ext_entry_id IS NOT NULL THEN
        SELECT currency_code INTO v_ext_ccy
        FROM accounting.recon_external_entries
        WHERE ext_entry_id = NEW.ext_entry_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'RECON_EXT_NOT_FOUND: ext_entry_id % does not exist.', NEW.ext_entry_id;
        END IF;
        IF v_ext_ccy <> NEW.currency_code THEN
            RAISE EXCEPTION 'RECON_CURRENCY_MISMATCH: ext_entry % currency % <> match currency %.',
                NEW.ext_entry_id, v_ext_ccy, NEW.currency_code;
        END IF;
    END IF;

    IF NEW.gl_line_id IS NOT NULL THEN
        SELECT currency_code INTO v_gl_ccy
        FROM accounting.gl_journal_lines
        WHERE line_id = NEW.gl_line_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'RECON_GL_LINE_NOT_FOUND: gl_line_id % does not exist.', NEW.gl_line_id;
        END IF;
        IF v_gl_ccy <> NEW.currency_code THEN
            RAISE EXCEPTION 'RECON_CURRENCY_MISMATCH: gl_line % currency % <> match currency %.',
                NEW.gl_line_id, v_gl_ccy, NEW.currency_code;
        END IF;
    END IF;

    IF NEW.status = 'MATCHED' THEN
        IF NEW.ext_entry_id IS NOT NULL AND EXISTS (
            SELECT 1 FROM accounting.recon_matches
            WHERE status = 'MATCHED' AND ext_entry_id = NEW.ext_entry_id
        ) THEN
            RAISE EXCEPTION 'RECON_DOUBLE_MATCH_FORBIDDEN: ext_entry_id % is already actively matched.', NEW.ext_entry_id;
        END IF;
        IF NEW.gl_line_id IS NOT NULL AND EXISTS (
            SELECT 1 FROM accounting.recon_matches
            WHERE status = 'MATCHED' AND gl_line_id = NEW.gl_line_id
        ) THEN
            RAISE EXCEPTION 'RECON_DOUBLE_MATCH_FORBIDDEN: gl_line_id % is already actively matched.', NEW.gl_line_id;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

-- P1-04: Immutability & forward-only FSM on recon_exceptions
CREATE OR REPLACE FUNCTION accounting.fn_guard_recon_exception()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, ref_data, platform_ops, extensions, pg_catalog
AS $$
DECLARE
    v_batch RECORD;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'NO_AUDIT_ERASURE: accounting.recon_exceptions cannot be deleted.'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    SELECT org_path INTO NEW.home_org_path FROM ref_data.offices WHERE office_code = NEW.office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', NEW.office_code;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NEW.exception_id   <> OLD.exception_id
        OR NEW.run_id         <> OLD.run_id
        OR NEW.office_code    <> OLD.office_code
        OR NEW.exception_type <> OLD.exception_type
        OR NEW.severity       <> OLD.severity
        OR NEW.ext_entry_id   IS DISTINCT FROM OLD.ext_entry_id
        OR NEW.gl_line_id     IS DISTINCT FROM OLD.gl_line_id
        OR NEW.currency_code  <> OLD.currency_code
        OR NEW.variance_minor <> OLD.variance_minor
        OR NEW.reference_code IS DISTINCT FROM OLD.reference_code
        OR NEW.aging_days     <> OLD.aging_days
        OR NEW.detail_json    IS DISTINCT FROM OLD.detail_json THEN
            RAISE EXCEPTION 'RECON_EXCEPTION_CORE_IMMUTABLE: core discrepancy columns cannot be tampered with.';
        END IF;

        IF NEW.resolution_status <> OLD.resolution_status THEN
            IF NOT (
                (OLD.resolution_status = 'OPEN' AND NEW.resolution_status IN ('INVESTIGATING', 'ADJUSTMENT_POSTED', 'WAIVED_4EYES', 'CLOSED_AUTO'))
                OR (OLD.resolution_status = 'INVESTIGATING' AND NEW.resolution_status IN ('ADJUSTMENT_POSTED', 'WAIVED_4EYES', 'CLOSED_AUTO'))
            ) THEN
                RAISE EXCEPTION 'RECON_EXCEPTION_INVALID_TRANSITION: cannot transition exception % from % to %.',
                    OLD.exception_id, OLD.resolution_status, NEW.resolution_status;
            END IF;
        END IF;
    END IF;

    IF NEW.resolution_status = 'WAIVED_4EYES' THEN
        IF NEW.waiver_approval_ticket_id IS NULL
           OR NOT platform_ops.fn_trg_verify_approval_ticket(NEW.waiver_approval_ticket_id, 'accounting', 'recon_exceptions', NULL) THEN
            RAISE EXCEPTION 'WAIVER_4EYES_TICKET_REQUIRED: waiving recon_exception requires an approved target-bound 4-eyes ticket.';
        END IF;
        NEW.resolved_at := COALESCE(NEW.resolved_at, clock_timestamp());
    ELSIF NEW.resolution_status = 'ADJUSTMENT_POSTED' THEN
        IF NEW.resolution_gl_batch_id IS NULL THEN
            RAISE EXCEPTION 'ADJUSTMENT_BATCH_REQUIRED: ADJUSTMENT_POSTED requires resolution_gl_batch_id.';
        END IF;
        SELECT ledger_code, status INTO v_batch
        FROM accounting.gl_journal_batches
        WHERE batch_id = NEW.resolution_gl_batch_id;
        IF NOT FOUND OR v_batch.status <> 'POSTED' OR v_batch.ledger_code <> 'BASE_0L' THEN
            RAISE EXCEPTION 'ADJUSTMENT_BATCH_INVALID: batch_id % must exist as POSTED BASE_0L.', NEW.resolution_gl_batch_id;
        END IF;
        IF NOT EXISTS (
            SELECT 1 FROM accounting.gl_journal_lines l
            WHERE l.batch_id = NEW.resolution_gl_batch_id
              AND l.office_code = NEW.office_code
              AND l.currency_code = NEW.currency_code
        ) THEN
            RAISE EXCEPTION 'ADJUSTMENT_BATCH_SCOPE_MISMATCH: batch_id % has no lines matching office=% ccy=%.',
                NEW.resolution_gl_batch_id, NEW.office_code, NEW.currency_code;
        END IF;
        NEW.resolved_at := COALESCE(NEW.resolved_at, clock_timestamp());
    ELSIF NEW.resolution_status = 'CLOSED_AUTO' THEN
        IF COALESCE(current_setting('accounting.recon_auto_close_context', true), 'off') <> 'on' THEN
            RAISE EXCEPTION 'RECON_AUTO_CLOSE_FORBIDDEN: CLOSED_AUTO may only be set by the reconciliation engine.';
        END IF;
        NEW.resolved_at := COALESCE(NEW.resolved_at, clock_timestamp());
    END IF;

    RETURN NEW;
END;
$$;

-- P1-04: Freeze core header columns on recon_statement_imports
CREATE OR REPLACE FUNCTION accounting.fn_guard_recon_imp_update()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, pg_catalog
AS $$
BEGIN
    IF NEW.import_id             <> OLD.import_id
    OR NEW.office_code           <> OLD.office_code
    OR NEW.source_channel        <> OLD.source_channel
    OR NEW.gl_account_id         <> OLD.gl_account_id
    OR NEW.currency_code         <> OLD.currency_code
    OR NEW.statement_date        <> OLD.statement_date
    OR NEW.statement_ref         <> OLD.statement_ref
    OR NEW.file_sha256_hex       IS DISTINCT FROM OLD.file_sha256_hex
    OR NEW.opening_balance_minor <> OLD.opening_balance_minor
    OR NEW.closing_balance_minor <> OLD.closing_balance_minor
    OR NEW.imported_by           <> OLD.imported_by THEN
        RAISE EXCEPTION 'RECON_IMPORT_CORE_IMMUTABLE: statement header identity and balances cannot be altered after import.';
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_recon_imp_guard_update ON accounting.recon_statement_imports;
CREATE TRIGGER trg_recon_imp_guard_update
    BEFORE UPDATE ON accounting.recon_statement_imports
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_guard_recon_imp_update();

-- P2-01: Honor rule flags, block finalized imports, auto-close matched prior UNMATCHED_GL
CREATE OR REPLACE FUNCTION accounting.fn_run_statement_reconciliation(
    p_import_id  UUID,
    p_as_of_date DATE DEFAULT NULL,
    p_dry_run    BOOLEAN DEFAULT FALSE
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = accounting, ref_data, platform_ops, extensions, pg_catalog
AS $$
DECLARE
    v_imp             accounting.recon_statement_imports%ROWTYPE;
    v_r1              accounting.recon_matching_rules%ROWTYPE;
    v_r2              accounting.recon_matching_rules%ROWTYPE;
    v_r3              accounting.recon_matching_rules%ROWTYPE;
    v_as_of           DATE;
    v_max_win         INT;
    v_run_id          UUID := extensions.gen_random_uuid();
    v_used_ext        UUID[]   := ARRAY[]::UUID[];
    v_used_gl         BIGINT[] := ARRAY[]::BIGINT[];
    v_match_groups    INT := 0;
    v_matched_ext     INT := 0;
    v_matched_gl      INT := 0;
    v_exc_cnt         INT := 0;
    v_ext_total       BIGINT := 0;
    v_gl_total        BIGINT := 0;
    v_variance        BIGINT := 0;
    v_grp_id          UUID;
    v_status          TEXT;
    v_ext             RECORD;
    v_gl              RECORD;
    v_grp             RECORD;
    v_gl_sum          BIGINT;
    v_gl_ids          BIGINT[];
    v_pending_matches JSONB := '[]'::jsonb;
    v_pending_excs    JSONB := '[]'::jsonb;
    v_m               JSONB;
    v_sign1           INT;
    v_sign2           INT;
    v_sign3           INT;
BEGIN
    SELECT * INTO v_imp FROM accounting.recon_statement_imports WHERE import_id = p_import_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'RECON_IMPORT_NOT_FOUND: import_id % does not exist.', p_import_id;
    END IF;
    IF v_imp.status IN ('RECONCILED', 'SUPERSEDED') THEN
        RAISE EXCEPTION 'RECON_IMPORT_ALREADY_FINALIZED: import_id % is in status %.', p_import_id, v_imp.status;
    END IF;

    v_as_of := COALESCE(p_as_of_date, v_imp.statement_date);

    SELECT * INTO v_r1 FROM accounting.recon_matching_rules WHERE rule_code = 'NOSTRO_EXACT_1TO1';
    SELECT * INTO v_r2 FROM accounting.recon_matching_rules WHERE rule_code = 'RAIL_BATCH_1TON';
    SELECT * INTO v_r3 FROM accounting.recon_matching_rules WHERE rule_code = 'RAIL_SPLIT_NTO1';

    v_max_win := GREATEST(
        CASE WHEN COALESCE(v_r1.is_active, FALSE) THEN v_r1.date_window_days ELSE 0 END,
        CASE WHEN COALESCE(v_r2.is_active, FALSE) THEN v_r2.date_window_days ELSE 0 END,
        CASE WHEN COALESCE(v_r3.is_active, FALSE) THEN v_r3.date_window_days ELSE 0 END,
        30
    );
    v_sign1 := CASE WHEN COALESCE(v_r1.require_sign_mirror, TRUE) THEN -1 ELSE 1 END;
    v_sign2 := CASE WHEN COALESCE(v_r2.require_sign_mirror, TRUE) THEN -1 ELSE 1 END;
    v_sign3 := CASE WHEN COALESCE(v_r3.require_sign_mirror, TRUE) THEN -1 ELSE 1 END;

    SELECT COALESCE(SUM(e.signed_amount_minor), 0) INTO v_ext_total
    FROM accounting.recon_external_entries e
    WHERE e.import_id = p_import_id
      AND NOT EXISTS (
          SELECT 1 FROM accounting.recon_matches m
          WHERE m.status = 'MATCHED' AND m.ext_entry_id = e.ext_entry_id
      );

    SELECT COALESCE(SUM(l.amount_minor), 0) INTO v_gl_total
    FROM accounting.gl_journal_lines l
    JOIN accounting.gl_journal_batches b ON b.batch_id = l.batch_id
    WHERE b.ledger_code = 'BASE_0L'
      AND b.status = 'POSTED'
      AND l.office_code = v_imp.office_code
      AND l.gl_account_id = v_imp.gl_account_id
      AND l.currency_code = v_imp.currency_code
      AND b.posting_date BETWEEN (v_as_of - v_max_win) AND v_as_of
      AND NOT EXISTS (
          SELECT 1 FROM accounting.recon_matches m
          WHERE m.status = 'MATCHED' AND m.gl_line_id = l.line_id
      );

    -- PASS 1: EXACT ONE-TO-ONE
    IF COALESCE(v_r1.is_active, FALSE) THEN
        FOR v_ext IN
            SELECT e.*
            FROM accounting.recon_external_entries e
            WHERE e.import_id = p_import_id
              AND (NOT v_r1.match_on_reference OR COALESCE(NULLIF(trim(e.reference_code), ''), '') <> '')
              AND NOT EXISTS (SELECT 1 FROM accounting.recon_matches m WHERE m.status = 'MATCHED' AND m.ext_entry_id = e.ext_entry_id)
            ORDER BY e.line_no ASC
        LOOP
            SELECT l.line_id, l.amount_minor, l.open_item_ref
            INTO v_gl
            FROM accounting.gl_journal_lines l
            JOIN accounting.gl_journal_batches b ON b.batch_id = l.batch_id
            WHERE b.ledger_code = 'BASE_0L'
              AND b.status = 'POSTED'
              AND l.office_code = v_imp.office_code
              AND l.gl_account_id = v_imp.gl_account_id
              AND l.currency_code = v_imp.currency_code
              AND (NOT v_r1.match_on_reference OR l.open_item_ref = v_ext.reference_code)
              AND abs(l.amount_minor - (v_sign1 * v_ext.signed_amount_minor)) <= (CASE WHEN v_r1.match_on_amount_exact THEN 0 ELSE v_r1.amount_tolerance_minor END)
              AND abs(v_ext.value_date - b.posting_date) <= v_r1.date_window_days
              AND NOT (l.line_id = ANY(v_used_gl))
              AND NOT EXISTS (SELECT 1 FROM accounting.recon_matches m WHERE m.status = 'MATCHED' AND m.gl_line_id = l.line_id)
            ORDER BY b.posting_date ASC, l.line_id ASC
            LIMIT 1;

            IF FOUND THEN
                v_grp_id := extensions.gen_random_uuid();
                v_used_ext := array_append(v_used_ext, v_ext.ext_entry_id);
                v_used_gl  := array_append(v_used_gl, v_gl.line_id);
                v_match_groups := v_match_groups + 1;
                v_matched_ext  := v_matched_ext + 1;
                v_matched_gl   := v_matched_gl + 1;

                v_pending_matches := v_pending_matches || jsonb_build_object(
                    'match_group_id', v_grp_id, 'rule_code', 'NOSTRO_EXACT_1TO1', 'match_cardinality', 'ONE_TO_ONE',
                    'ext_entry_id', v_ext.ext_entry_id, 'gl_line_id', v_gl.line_id,
                    'ext_amount_minor', v_ext.signed_amount_minor, 'gl_amount_minor', v_gl.amount_minor
                );
            END IF;
        END LOOP;
    END IF;

    -- PASS 2: ONE-TO-MANY
    IF COALESCE(v_r2.is_active, FALSE) THEN
        FOR v_ext IN
            SELECT e.*
            FROM accounting.recon_external_entries e
            WHERE e.import_id = p_import_id
              AND NOT (e.ext_entry_id = ANY(v_used_ext))
              AND COALESCE(NULLIF(trim(COALESCE(e.batch_ref_code, e.reference_code)), ''), '') <> ''
              AND NOT EXISTS (SELECT 1 FROM accounting.recon_matches m WHERE m.status = 'MATCHED' AND m.ext_entry_id = e.ext_entry_id)
            ORDER BY e.line_no ASC
        LOOP
            SELECT COALESCE(SUM(l.amount_minor), 0)::BIGINT,
                   ARRAY_AGG(l.line_id ORDER BY l.line_id)
            INTO v_gl_sum, v_gl_ids
            FROM accounting.gl_journal_lines l
            JOIN accounting.gl_journal_batches b ON b.batch_id = l.batch_id
            WHERE b.ledger_code = 'BASE_0L'
              AND b.status = 'POSTED'
              AND l.office_code = v_imp.office_code
              AND l.gl_account_id = v_imp.gl_account_id
              AND l.currency_code = v_imp.currency_code
              AND l.open_item_ref = COALESCE(NULLIF(trim(v_ext.batch_ref_code), ''), v_ext.reference_code)
              AND abs(v_ext.value_date - b.posting_date) <= v_r2.date_window_days
              AND NOT (l.line_id = ANY(v_used_gl))
              AND NOT EXISTS (SELECT 1 FROM accounting.recon_matches m WHERE m.status = 'MATCHED' AND m.gl_line_id = l.line_id);

            IF v_gl_ids IS NOT NULL AND array_length(v_gl_ids, 1) >= 2
               AND abs(v_gl_sum - (v_sign2 * v_ext.signed_amount_minor)) <= (CASE WHEN v_r2.match_on_amount_exact THEN 0 ELSE v_r2.amount_tolerance_minor END) THEN
                v_grp_id := extensions.gen_random_uuid();
                v_used_ext := array_append(v_used_ext, v_ext.ext_entry_id);
                v_used_gl  := v_used_gl || v_gl_ids;
                v_match_groups := v_match_groups + 1;
                v_matched_ext  := v_matched_ext + 1;
                v_matched_gl   := v_matched_gl + array_length(v_gl_ids, 1);

                v_pending_matches := v_pending_matches || jsonb_build_object(
                    'match_group_id', v_grp_id, 'rule_code', 'RAIL_BATCH_1TON', 'match_cardinality', 'ONE_TO_MANY',
                    'ext_entry_id', v_ext.ext_entry_id, 'gl_line_id', NULL,
                    'ext_amount_minor', v_ext.signed_amount_minor, 'gl_amount_minor', NULL
                );
                FOR v_gl IN SELECT line_id, amount_minor FROM accounting.gl_journal_lines WHERE line_id = ANY(v_gl_ids) ORDER BY line_id ASC LOOP
                    v_pending_matches := v_pending_matches || jsonb_build_object(
                        'match_group_id', v_grp_id, 'rule_code', 'RAIL_BATCH_1TON', 'match_cardinality', 'ONE_TO_MANY',
                        'ext_entry_id', NULL, 'gl_line_id', v_gl.line_id,
                        'ext_amount_minor', NULL, 'gl_amount_minor', v_gl.amount_minor
                    );
                END LOOP;
            END IF;
        END LOOP;
    END IF;

    -- PASS 3: MANY-TO-ONE
    IF COALESCE(v_r3.is_active, FALSE) THEN
        FOR v_grp IN
            SELECT COALESCE(NULLIF(trim(e.batch_ref_code), ''), NULLIF(trim(e.reference_code), '')) AS grp_ref,
                   SUM(e.signed_amount_minor)::BIGINT AS ext_sum,
                   ARRAY_AGG(e.ext_entry_id ORDER BY e.line_no) AS ext_ids,
                   MIN(e.value_date) AS min_val_dt,
                   MAX(e.value_date) AS max_val_dt
            FROM accounting.recon_external_entries e
            WHERE e.import_id = p_import_id
              AND NOT (e.ext_entry_id = ANY(v_used_ext))
              AND COALESCE(NULLIF(trim(COALESCE(e.batch_ref_code, e.reference_code)), ''), '') <> ''
              AND NOT EXISTS (SELECT 1 FROM accounting.recon_matches m WHERE m.status = 'MATCHED' AND m.ext_entry_id = e.ext_entry_id)
            GROUP BY grp_ref
            HAVING COUNT(*) >= 2
            ORDER BY grp_ref ASC
        LOOP
            SELECT l.line_id, l.amount_minor
            INTO v_gl
            FROM accounting.gl_journal_lines l
            JOIN accounting.gl_journal_batches b ON b.batch_id = l.batch_id
            WHERE b.ledger_code = 'BASE_0L'
              AND b.status = 'POSTED'
              AND l.office_code = v_imp.office_code
              AND l.gl_account_id = v_imp.gl_account_id
              AND l.currency_code = v_imp.currency_code
              AND l.open_item_ref = v_grp.grp_ref
              AND abs(l.amount_minor - (v_sign3 * v_grp.ext_sum)) <= (CASE WHEN v_r3.match_on_amount_exact THEN 0 ELSE v_r3.amount_tolerance_minor END)
              AND abs(v_grp.min_val_dt - b.posting_date) <= v_r3.date_window_days
              AND abs(v_grp.max_val_dt - b.posting_date) <= v_r3.date_window_days
              AND NOT (l.line_id = ANY(v_used_gl))
              AND NOT EXISTS (SELECT 1 FROM accounting.recon_matches m WHERE m.status = 'MATCHED' AND m.gl_line_id = l.line_id)
            ORDER BY b.posting_date ASC, l.line_id ASC
            LIMIT 1;

            IF FOUND THEN
                v_grp_id := extensions.gen_random_uuid();
                v_used_ext := v_used_ext || v_grp.ext_ids;
                v_used_gl  := array_append(v_used_gl, v_gl.line_id);
                v_match_groups := v_match_groups + 1;
                v_matched_ext  := v_matched_ext + array_length(v_grp.ext_ids, 1);
                v_matched_gl   := v_matched_gl + 1;

                FOR v_ext IN SELECT ext_entry_id, signed_amount_minor FROM accounting.recon_external_entries WHERE ext_entry_id = ANY(v_grp.ext_ids) ORDER BY line_no ASC LOOP
                    v_pending_matches := v_pending_matches || jsonb_build_object(
                        'match_group_id', v_grp_id, 'rule_code', 'RAIL_SPLIT_NTO1', 'match_cardinality', 'MANY_TO_ONE',
                        'ext_entry_id', v_ext.ext_entry_id, 'gl_line_id', NULL,
                        'ext_amount_minor', v_ext.signed_amount_minor, 'gl_amount_minor', NULL
                    );
                END LOOP;
                v_pending_matches := v_pending_matches || jsonb_build_object(
                    'match_group_id', v_grp_id, 'rule_code', 'RAIL_SPLIT_NTO1', 'match_cardinality', 'MANY_TO_ONE',
                    'ext_entry_id', NULL, 'gl_line_id', v_gl.line_id,
                    'ext_amount_minor', NULL, 'gl_amount_minor', v_gl.amount_minor
                );
            END IF;
        END LOOP;
    END IF;

    -- Collect unmatched external entries
    FOR v_ext IN
        SELECT e.*
        FROM accounting.recon_external_entries e
        WHERE e.import_id = p_import_id
          AND NOT (e.ext_entry_id = ANY(v_used_ext))
          AND NOT EXISTS (SELECT 1 FROM accounting.recon_matches m WHERE m.status = 'MATCHED' AND m.ext_entry_id = e.ext_entry_id)
        ORDER BY e.line_no ASC
    LOOP
        v_exc_cnt := v_exc_cnt + 1;
        v_pending_excs := v_pending_excs || jsonb_build_object(
            'exception_type', 'UNMATCHED_EXTERNAL',
            'severity', CASE WHEN (v_as_of - v_ext.value_date) > 30 THEN 'CRITICAL' ELSE 'HIGH' END,
            'ext_entry_id', v_ext.ext_entry_id, 'gl_line_id', NULL,
            'variance_minor', v_ext.signed_amount_minor,
            'reference_code', COALESCE(v_ext.reference_code, v_ext.batch_ref_code),
            'aging_days', GREATEST(v_as_of - v_ext.value_date, 0)
        );
    END LOOP;

    -- Collect unmatched GL lines in window
    FOR v_gl IN
        SELECT l.line_id, l.amount_minor, l.open_item_ref, b.posting_date
        FROM accounting.gl_journal_lines l
        JOIN accounting.gl_journal_batches b ON b.batch_id = l.batch_id
        WHERE b.ledger_code = 'BASE_0L'
          AND b.status = 'POSTED'
          AND l.office_code = v_imp.office_code
          AND l.gl_account_id = v_imp.gl_account_id
          AND l.currency_code = v_imp.currency_code
          AND b.posting_date BETWEEN (v_as_of - v_max_win) AND v_as_of
          AND NOT (l.line_id = ANY(v_used_gl))
          AND NOT EXISTS (SELECT 1 FROM accounting.recon_matches m WHERE m.status = 'MATCHED' AND m.gl_line_id = l.line_id)
        ORDER BY b.posting_date ASC, l.line_id ASC
    LOOP
        v_exc_cnt := v_exc_cnt + 1;
        v_pending_excs := v_pending_excs || jsonb_build_object(
            'exception_type', 'UNMATCHED_GL',
            'severity', CASE WHEN (v_as_of - v_gl.posting_date) > 30 THEN 'CRITICAL' ELSE 'HIGH' END,
            'ext_entry_id', NULL, 'gl_line_id', v_gl.line_id,
            'variance_minor', v_gl.amount_minor,
            'reference_code', v_gl.open_item_ref,
            'aging_days', GREATEST(v_as_of - v_gl.posting_date, 0)
        );
    END LOOP;

    v_variance := v_ext_total + v_gl_total;
    v_status := CASE
        WHEN p_dry_run THEN 'DRY_RUN_COMPLETE'
        WHEN v_exc_cnt = 0 AND v_variance = 0 THEN 'BALANCED'
        ELSE 'VARIANCE_OPEN'
    END;

    INSERT INTO accounting.recon_runs (
        run_id, run_kind, import_id, rule_code, office_code, home_org_path,
        gl_account_id, currency_code, as_of_date, dry_run, status,
        matched_groups, matched_ext_entries, matched_gl_lines, exception_count,
        gl_balance_minor, counterpart_balance_minor, variance_minor, summary_json
    ) VALUES (
        v_run_id, 'EXTERNAL_STATEMENT', p_import_id, 'NOSTRO_EXACT_1TO1',
        v_imp.office_code, v_imp.home_org_path, v_imp.gl_account_id, v_imp.currency_code,
        v_as_of, p_dry_run, v_status,
        v_match_groups, v_matched_ext, v_matched_gl, v_exc_cnt,
        v_gl_total, v_ext_total, v_variance,
        jsonb_build_object('dry_run', p_dry_run, 'pending_matches_count', jsonb_array_length(v_pending_matches), 'pending_exceptions_count', jsonb_array_length(v_pending_excs))
    );

    IF NOT p_dry_run THEN
        FOR v_m IN SELECT value FROM jsonb_array_elements(v_pending_matches) LOOP
            INSERT INTO accounting.recon_matches (
                run_id, match_group_id, rule_code, match_cardinality,
                ext_entry_id, gl_line_id, currency_code,
                ext_amount_minor, gl_amount_minor, status
            ) VALUES (
                v_run_id, (v_m->>'match_group_id')::UUID, v_m->>'rule_code', v_m->>'match_cardinality',
                NULLIF(v_m->>'ext_entry_id', '')::UUID, NULLIF(v_m->>'gl_line_id', '')::BIGINT,
                v_imp.currency_code, NULLIF(v_m->>'ext_amount_minor', '')::BIGINT, NULLIF(v_m->>'gl_amount_minor', '')::BIGINT, 'MATCHED'
            );
        END LOOP;

        -- Auto-close prior open UNMATCHED_GL exceptions for newly matched GL lines
        IF array_length(v_used_gl, 1) > 0 THEN
            PERFORM set_config('accounting.recon_auto_close_context', 'on', TRUE);
            UPDATE accounting.recon_exceptions
            SET resolution_status = 'CLOSED_AUTO',
                resolution_note = 'Auto-closed by run ' || v_run_id::TEXT
            WHERE exception_type = 'UNMATCHED_GL'
              AND resolution_status IN ('OPEN', 'INVESTIGATING')
              AND gl_line_id = ANY(v_used_gl);
            PERFORM set_config('accounting.recon_auto_close_context', 'off', TRUE);
        END IF;

        FOR v_m IN SELECT value FROM jsonb_array_elements(v_pending_excs) LOOP
            INSERT INTO accounting.recon_exceptions (
                run_id, office_code, home_org_path, exception_type, severity,
                ext_entry_id, gl_line_id, currency_code, variance_minor, reference_code, aging_days
            ) VALUES (
                v_run_id, v_imp.office_code, v_imp.home_org_path,
                v_m->>'exception_type', v_m->>'severity',
                NULLIF(v_m->>'ext_entry_id', '')::UUID, NULLIF(v_m->>'gl_line_id', '')::BIGINT,
                v_imp.currency_code, (v_m->>'variance_minor')::BIGINT,
                NULLIF(v_m->>'reference_code', ''), (v_m->>'aging_days')::INT
            );
        END LOOP;

        UPDATE accounting.recon_statement_imports
        SET status = CASE WHEN v_status = 'BALANCED' THEN 'RECONCILED' ELSE 'EXCEPTION_OPEN' END,
            updated_at = clock_timestamp()
        WHERE import_id = p_import_id;

        IF v_exc_cnt > 0 OR v_variance <> 0 THEN
            INSERT INTO platform_ops.outbox_events (
                idempotency_key, event_type, aggregate_schema, aggregate_id, payload_json
            ) VALUES (
                'recon-var:' || v_run_id::TEXT, 'GL_RECON_VARIANCE', 'accounting', v_run_id::TEXT,
                jsonb_build_object('run_id', v_run_id, 'import_id', p_import_id, 'office_code', v_imp.office_code, 'currency_code', v_imp.currency_code, 'exception_count', v_exc_cnt, 'variance_minor', v_variance)
            );
        END IF;
    END IF;

    RETURN v_run_id;
END;
$$;

-- P1-05: Fix HO-00 RAK 180d netting, PSAK 402 Gross Receivable, shareholder unposted txns & as-of GL
CREATE OR REPLACE FUNCTION accounting.fn_run_subledger_gl_recon(
    p_office_code   TEXT,
    p_currency_code TEXT,
    p_as_of_date    DATE DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = accounting, ref_data, platform_ops, funding, financing, social_finance, treasury, product_factory, extensions, pg_catalog
AS $$
DECLARE
    v_office_path   extensions.ltree;
    v_jurisdiction  TEXT;
    v_cur_biz_dt    DATE;
    v_as_of         DATE;
    v_use_hist      BOOLEAN;
    v_run_id        UUID := extensions.gen_random_uuid();
    v_exc_cnt       INT := 0;
    v_total_sub     BIGINT := 0;
    v_total_gl      BIGINT := 0;
    v_total_var     BIGINT := 0;
    v_status        TEXT;
    v_rak_aged      BOOLEAN := FALSE;
    r               RECORD;
    v_unp_cnt       BIGINT;
    v_unp_sum       BIGINT;
BEGIN
    SELECT org_path, jurisdiction_code INTO v_office_path, v_jurisdiction
    FROM ref_data.offices WHERE office_code = p_office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', p_office_code;
    END IF;
    v_cur_biz_dt := ref_data.fn_current_business_date(v_jurisdiction);
    v_as_of      := COALESCE(p_as_of_date, v_cur_biz_dt);
    v_use_hist   := (v_as_of < v_cur_biz_dt);

    INSERT INTO accounting.recon_runs (
        run_id, run_kind, rule_code, office_code, home_org_path,
        currency_code, as_of_date, dry_run, status
    ) VALUES (
        v_run_id, 'SUBLEDGER_VS_GL', 'RAK_OPEN_ITEM_180D', p_office_code, v_office_path,
        p_currency_code, v_as_of, FALSE, 'BALANCED'
    );

    -- 1. funding.deposit_accounts vs GL
    FOR r IN
        WITH sub AS (
            SELECT dp.control_gl_code AS gl_code, SUM(da.ledger_balance_minor)::BIGINT AS sub_bal
            FROM funding.deposit_accounts da
            JOIN product_factory.deposit_products dp ON dp.product_id = da.product_id
            WHERE da.office_code = p_office_code AND da.currency_code = p_currency_code AND da.status <> 'SUBMITTED'
            GROUP BY dp.control_gl_code
        ),
        gl AS (
            SELECT a.gl_code,
                   COALESCE(SUM(CASE WHEN a.normal_balance = 'DR' THEN x.net_signed ELSE -x.net_signed END), 0)::BIGINT AS gl_bal
            FROM (
                SELECT gl_account_id, (dr_volume_minor - cr_volume_minor)::BIGINT AS net_signed
                FROM accounting.gl_account_volumes
                WHERE NOT v_use_hist AND ledger_code = 'BASE_0L' AND office_code = p_office_code AND currency_code = p_currency_code
                UNION ALL
                SELECT l.gl_account_id, l.amount_minor::BIGINT AS net_signed
                FROM accounting.gl_journal_lines l
                JOIN accounting.gl_journal_batches b ON b.batch_id = l.batch_id
                WHERE v_use_hist AND b.ledger_code = 'BASE_0L' AND b.status = 'POSTED'
                  AND l.office_code = p_office_code AND l.currency_code = p_currency_code AND b.posting_date <= v_as_of
            ) x
            JOIN accounting.gl_accounts a ON a.id = x.gl_account_id
            GROUP BY a.gl_code
        )
        SELECT COALESCE(sub.gl_code, gl.gl_code) AS gl_code,
               COALESCE(sub.sub_bal, 0)::BIGINT AS sub_bal,
               COALESCE(gl.gl_bal, 0)::BIGINT AS gl_bal
        FROM sub FULL OUTER JOIN gl ON gl.gl_code = sub.gl_code
        WHERE sub.gl_code IS NOT NULL
           OR gl.gl_code IN (SELECT DISTINCT control_gl_code FROM product_factory.deposit_products)
    LOOP
        v_total_sub := v_total_sub + r.sub_bal;
        v_total_gl  := v_total_gl + r.gl_bal;
        IF r.sub_bal <> r.gl_bal THEN
            v_exc_cnt := v_exc_cnt + 1;
            v_total_var := v_total_var + (r.sub_bal - r.gl_bal);
            INSERT INTO accounting.recon_exceptions (
                run_id, office_code, home_org_path, exception_type, severity,
                currency_code, variance_minor, reference_code, detail_json
            ) VALUES (
                v_run_id, p_office_code, v_office_path, 'SUBLEDGER_GL_VARIANCE', 'CRITICAL',
                p_currency_code, (r.sub_bal - r.gl_bal), 'FUNDING:' || r.gl_code,
                jsonb_build_object('domain', 'funding.deposit_accounts', 'gl_code', r.gl_code, 'subledger_minor', r.sub_bal, 'gl_minor', r.gl_bal)
            );
        END IF;
    END LOOP;

    -- 2. social_finance.custodial_funds vs GL
    FOR r IN
        WITH sub AS (
            SELECT cf.control_gl_code AS gl_code, SUM(cf.balance_minor)::BIGINT AS sub_bal
            FROM social_finance.custodial_funds cf
            WHERE cf.office_code = p_office_code AND cf.currency_code = p_currency_code
            GROUP BY cf.control_gl_code
        ),
        gl AS (
            SELECT a.gl_code,
                   COALESCE(SUM(CASE WHEN a.normal_balance = 'DR' THEN x.net_signed ELSE -x.net_signed END), 0)::BIGINT AS gl_bal
            FROM (
                SELECT gl_account_id, (dr_volume_minor - cr_volume_minor)::BIGINT AS net_signed
                FROM accounting.gl_account_volumes
                WHERE NOT v_use_hist AND ledger_code = 'BASE_0L' AND office_code = p_office_code AND currency_code = p_currency_code
                UNION ALL
                SELECT l.gl_account_id, l.amount_minor::BIGINT AS net_signed
                FROM accounting.gl_journal_lines l
                JOIN accounting.gl_journal_batches b ON b.batch_id = l.batch_id
                WHERE v_use_hist AND b.ledger_code = 'BASE_0L' AND b.status = 'POSTED'
                  AND l.office_code = p_office_code AND l.currency_code = p_currency_code AND b.posting_date <= v_as_of
            ) x
            JOIN accounting.gl_accounts a ON a.id = x.gl_account_id
            GROUP BY a.gl_code
        )
        SELECT COALESCE(sub.gl_code, gl.gl_code) AS gl_code,
               COALESCE(sub.sub_bal, 0)::BIGINT AS sub_bal,
               COALESCE(gl.gl_bal, 0)::BIGINT AS gl_bal
        FROM sub FULL OUTER JOIN gl ON gl.gl_code = sub.gl_code
        WHERE sub.gl_code IS NOT NULL
           OR (gl.gl_code IN ('261100','262100','262200','262300','262400','263100','263200') AND gl.gl_bal <> 0)
    LOOP
        v_total_sub := v_total_sub + r.sub_bal;
        v_total_gl  := v_total_gl + r.gl_bal;
        IF r.sub_bal <> r.gl_bal THEN
            v_exc_cnt := v_exc_cnt + 1;
            v_total_var := v_total_var + (r.sub_bal - r.gl_bal);
            INSERT INTO accounting.recon_exceptions (
                run_id, office_code, home_org_path, exception_type, severity,
                currency_code, variance_minor, reference_code, detail_json
            ) VALUES (
                v_run_id, p_office_code, v_office_path, 'SUBLEDGER_GL_VARIANCE', 'CRITICAL',
                p_currency_code, (r.sub_bal - r.gl_bal), 'SOCIAL:' || r.gl_code,
                jsonb_build_object('domain', 'social_finance.custodial_funds', 'gl_code', r.gl_code, 'subledger_minor', r.sub_bal, 'gl_minor', r.gl_bal)
            );
        END IF;
    END LOOP;

    -- 3. financing.contracts vs GL (PSAK 402 Gross Receivable = principal + margin on ACCRUAL_UPFRONT!)
    FOR r IN
        WITH sub AS (
            SELECT fp.control_gl_code AS gl_code,
                   SUM(CASE
                       WHEN fc.accounting_basis = 'ACCRUAL_UPFRONT'
                           THEN fc.outstanding_principal_minor + fc.outstanding_margin_or_ujrah_minor
                       ELSE fc.outstanding_principal_minor
                   END)::BIGINT AS sub_bal
            FROM financing.contracts fc
            JOIN product_factory.financing_products fp ON fp.product_id = fc.product_id
            WHERE fc.office_code = p_office_code AND fc.currency_code = p_currency_code
              AND fc.lifecycle_status IN ('ACTIVE', 'RESTRUCTURED_ACTIVE')
            GROUP BY fp.control_gl_code
            UNION ALL
            SELECT CASE fp.control_gl_code WHEN '121100' THEN '121200' WHEN '122100' THEN '122200' END AS gl_code,
                   SUM(fc.unearned_deferred_margin_minor)::BIGINT AS sub_bal
            FROM financing.contracts fc
            JOIN product_factory.financing_products fp ON fp.product_id = fc.product_id
            WHERE fc.office_code = p_office_code AND fc.currency_code = p_currency_code
              AND fc.lifecycle_status IN ('ACTIVE', 'RESTRUCTURED_ACTIVE')
              AND fc.accounting_basis = 'ACCRUAL_UPFRONT'
              AND fp.control_gl_code IN ('121100', '122100')
              AND fc.unearned_deferred_margin_minor > 0
            GROUP BY fp.control_gl_code
        ),
        gl AS (
            SELECT a.gl_code,
                   COALESCE(SUM(CASE WHEN a.normal_balance = 'DR' THEN x.net_signed ELSE -x.net_signed END), 0)::BIGINT AS gl_bal
            FROM (
                SELECT gl_account_id, (dr_volume_minor - cr_volume_minor)::BIGINT AS net_signed
                FROM accounting.gl_account_volumes
                WHERE NOT v_use_hist AND ledger_code = 'BASE_0L' AND office_code = p_office_code AND currency_code = p_currency_code
                UNION ALL
                SELECT l.gl_account_id, l.amount_minor::BIGINT AS net_signed
                FROM accounting.gl_journal_lines l
                JOIN accounting.gl_journal_batches b ON b.batch_id = l.batch_id
                WHERE v_use_hist AND b.ledger_code = 'BASE_0L' AND b.status = 'POSTED'
                  AND l.office_code = p_office_code AND l.currency_code = p_currency_code AND b.posting_date <= v_as_of
            ) x
            JOIN accounting.gl_accounts a ON a.id = x.gl_account_id
            GROUP BY a.gl_code
        )
        SELECT COALESCE(sub.gl_code, gl.gl_code) AS gl_code,
               COALESCE(sub.sub_bal, 0)::BIGINT AS sub_bal,
               COALESCE(gl.gl_bal, 0)::BIGINT AS gl_bal
        FROM sub FULL OUTER JOIN gl ON gl.gl_code = sub.gl_code
        WHERE sub.gl_code IS NOT NULL
           OR (gl.gl_code IN (SELECT DISTINCT control_gl_code FROM product_factory.financing_products) AND gl.gl_bal <> 0)
    LOOP
        v_total_sub := v_total_sub + r.sub_bal;
        v_total_gl  := v_total_gl + r.gl_bal;
        IF r.sub_bal <> r.gl_bal THEN
            v_exc_cnt := v_exc_cnt + 1;
            v_total_var := v_total_var + (r.sub_bal - r.gl_bal);
            INSERT INTO accounting.recon_exceptions (
                run_id, office_code, home_org_path, exception_type, severity,
                currency_code, variance_minor, reference_code, detail_json
            ) VALUES (
                v_run_id, p_office_code, v_office_path, 'SUBLEDGER_GL_VARIANCE', 'CRITICAL',
                p_currency_code, (r.sub_bal - r.gl_bal), 'FINANCING:' || r.gl_code,
                jsonb_build_object('domain', 'financing.contracts', 'gl_code', r.gl_code, 'subledger_minor', r.sub_bal, 'gl_minor', r.gl_bal)
            );
        END IF;
    END LOOP;

    -- 4. Unposted Sub-Ledger Transactions (4 T4 tables!)
    SELECT COUNT(*), COALESCE(SUM(amount_minor), 0)::BIGINT INTO v_unp_cnt, v_unp_sum
    FROM funding.deposit_transactions
    WHERE office_code = p_office_code AND currency_code = p_currency_code
      AND business_date <= v_as_of AND gl_batch_ref_id IS NULL;
    IF v_unp_cnt > 0 THEN
        v_exc_cnt := v_exc_cnt + 1;
        INSERT INTO accounting.recon_exceptions (run_id, office_code, home_org_path, exception_type, severity, currency_code, variance_minor, reference_code, detail_json)
        VALUES (v_run_id, p_office_code, v_office_path, 'UNPOSTED_SUBLEDGER_TXN', 'HIGH', p_currency_code, v_unp_sum, 'UNPOSTED:deposit_transactions', jsonb_build_object('table', 'funding.deposit_transactions', 'unposted_count', v_unp_cnt, 'unposted_sum_minor', v_unp_sum));
    END IF;

    SELECT COUNT(*), COALESCE(SUM(fm.amount_minor), 0)::BIGINT INTO v_unp_cnt, v_unp_sum
    FROM social_finance.fund_movements fm
    JOIN social_finance.custodial_funds cf ON cf.fund_id = fm.fund_id
    WHERE cf.office_code = p_office_code AND cf.currency_code = p_currency_code
      AND fm.business_date <= v_as_of AND fm.gl_batch_ref_id IS NULL;
    IF v_unp_cnt > 0 THEN
        v_exc_cnt := v_exc_cnt + 1;
        INSERT INTO accounting.recon_exceptions (run_id, office_code, home_org_path, exception_type, severity, currency_code, variance_minor, reference_code, detail_json)
        VALUES (v_run_id, p_office_code, v_office_path, 'UNPOSTED_SUBLEDGER_TXN', 'HIGH', p_currency_code, v_unp_sum, 'UNPOSTED:fund_movements', jsonb_build_object('table', 'social_finance.fund_movements', 'unposted_count', v_unp_cnt, 'unposted_sum_minor', v_unp_sum));
    END IF;

    SELECT COUNT(*), COALESCE(SUM(amount_minor), 0)::BIGINT INTO v_unp_cnt, v_unp_sum
    FROM financing.contract_transactions
    WHERE office_code = p_office_code AND currency_code = p_currency_code
      AND business_date <= v_as_of AND gl_batch_ref IS NULL;
    IF v_unp_cnt > 0 THEN
        v_exc_cnt := v_exc_cnt + 1;
        INSERT INTO accounting.recon_exceptions (run_id, office_code, home_org_path, exception_type, severity, currency_code, variance_minor, reference_code, detail_json)
        VALUES (v_run_id, p_office_code, v_office_path, 'UNPOSTED_SUBLEDGER_TXN', 'HIGH', p_currency_code, v_unp_sum, 'UNPOSTED:contract_transactions', jsonb_build_object('table', 'financing.contract_transactions', 'unposted_count', v_unp_cnt, 'unposted_sum_minor', v_unp_sum));
    END IF;

    SELECT COUNT(*), COALESCE(SUM(st.net_amount_minor), 0)::BIGINT INTO v_unp_cnt, v_unp_sum
    FROM treasury.shareholder_transactions st
    JOIN treasury.shareholder_accounts sa ON sa.share_account_id = st.share_account_id
    WHERE sa.office_code = p_office_code AND sa.currency_code = p_currency_code
      AND st.txn_type NOT IN ('SUBSCRIPTION_REQUEST', 'SUBSCRIPTION_REJECT')
      AND st.business_date <= v_as_of AND st.gl_batch_ref_id IS NULL;
    IF v_unp_cnt > 0 THEN
        v_exc_cnt := v_exc_cnt + 1;
        INSERT INTO accounting.recon_exceptions (run_id, office_code, home_org_path, exception_type, severity, currency_code, variance_minor, reference_code, detail_json)
        VALUES (v_run_id, p_office_code, v_office_path, 'UNPOSTED_SUBLEDGER_TXN', 'HIGH', p_currency_code, v_unp_sum, 'UNPOSTED:shareholder_transactions', jsonb_build_object('table', 'treasury.shareholder_transactions', 'unposted_count', v_unp_cnt, 'unposted_sum_minor', v_unp_sum));
    END IF;

    -- 5. RAK Open Items > 180d grouped by (gl_account_id, counterparty_office_code, open_item_ref)
    -- Prevents HO-00's 811200 (+X) and 821200 (-X) from netting to 0!
    FOR r IN
        SELECT a.gl_code,
               COALESCE(l.counterparty_office_code, '') AS cpty_office,
               l.open_item_ref,
               MIN(b.posting_date) AS oldest_dt,
               SUM(l.amount_minor)::BIGINT AS net_amt,
               (ARRAY_AGG(l.line_id ORDER BY b.posting_date ASC, l.line_id ASC))[1] AS sample_line_id
        FROM accounting.gl_journal_lines l
        JOIN accounting.gl_journal_batches b ON b.batch_id = l.batch_id
        JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
        WHERE b.ledger_code = 'BASE_0L'
          AND b.status = 'POSTED'
          AND a.gl_code IN ('811100', '811200', '821100', '821200')
          AND l.office_code = p_office_code
          AND l.currency_code = p_currency_code
          AND l.open_item_ref IS NOT NULL
          AND b.posting_date <= v_as_of
          AND NOT EXISTS (SELECT 1 FROM accounting.recon_matches m WHERE m.status = 'MATCHED' AND m.gl_line_id = l.line_id)
        GROUP BY a.gl_code, l.gl_account_id, COALESCE(l.counterparty_office_code, ''), l.open_item_ref
        HAVING SUM(l.amount_minor) <> 0
           AND (v_as_of - MIN(b.posting_date)) > 180
        ORDER BY oldest_dt ASC, a.gl_code ASC, l.open_item_ref ASC
    LOOP
        v_exc_cnt := v_exc_cnt + 1;
        v_rak_aged := TRUE;
        INSERT INTO accounting.recon_exceptions (
            run_id, office_code, home_org_path, exception_type, severity,
            gl_line_id, currency_code, variance_minor, reference_code, aging_days, detail_json
        ) VALUES (
            v_run_id, p_office_code, v_office_path, 'RAK_AGING_OVER_180D', 'HIGH',
            r.sample_line_id, p_currency_code, r.net_amt, r.open_item_ref,
            (v_as_of - r.oldest_dt),
            jsonb_build_object('gl_code', r.gl_code, 'counterparty_office_code', r.cpty_office, 'oldest_posting_date', r.oldest_dt, 'open_item_ref', r.open_item_ref)
        );
    END LOOP;

    v_status := CASE
        WHEN v_exc_cnt = 0 THEN 'BALANCED'
        WHEN v_total_var = 0 AND v_rak_aged THEN 'AGED_ITEMS_OPEN'
        ELSE 'VARIANCE_OPEN'
    END;

    UPDATE accounting.recon_runs
    SET status = v_status,
        exception_count = v_exc_cnt,
        gl_balance_minor = v_total_gl,
        counterpart_balance_minor = v_total_sub,
        variance_minor = v_total_var,
        summary_json = jsonb_build_object('rak_aged_open', v_rak_aged, 'exception_count', v_exc_cnt, 'subledger_total_minor', v_total_sub, 'gl_total_minor', v_total_gl, 'historical_as_of', v_use_hist)
    WHERE run_id = v_run_id;

    IF v_exc_cnt > 0 THEN
        INSERT INTO platform_ops.outbox_events (
            idempotency_key, event_type, aggregate_schema, aggregate_id, payload_json
        ) VALUES (
            'recon-sub-var:' || v_run_id::TEXT, 'GL_RECON_VARIANCE', 'accounting', v_run_id::TEXT,
            jsonb_build_object('run_id', v_run_id, 'office_code', p_office_code, 'currency_code', p_currency_code, 'exception_count', v_exc_cnt, 'variance_minor', v_total_var, 'rak_aged_open', v_rak_aged)
        );
    END IF;

    RETURN v_run_id;
END;
$$;

-- P3-01: Function EXECUTE hygiene & bilingual Arabic/English comments on all 15 Wave 2A-1 tables
REVOKE ALL ON FUNCTION accounting.fn_apply_line_to_gl_volume(TEXT, TEXT, BIGINT, TEXT, TEXT, BIGINT)
    FROM PUBLIC, anon, authenticated, app_core_runtime, dba_maint_group;
GRANT EXECUTE ON FUNCTION accounting.fn_apply_line_to_gl_volume(TEXT, TEXT, BIGINT, TEXT, TEXT, BIGINT)
    TO service_role, postgres;

REVOKE ALL ON FUNCTION accounting.fn_adjust_inflight_volumes(JSONB, SMALLINT)
    FROM PUBLIC, anon, authenticated, app_core_runtime, dba_maint_group;
GRANT EXECUTE ON FUNCTION accounting.fn_adjust_inflight_volumes(JSONB, SMALLINT)
    TO service_role, postgres;

REVOKE ALL ON FUNCTION accounting.fn_trg_evaluate_gl_balance_monitors()
    FROM PUBLIC, anon, authenticated, app_core_runtime, dba_maint_group;

COMMENT ON TABLE accounting.gl_posting_templates IS 'قوالب الترحيل المحاسبي التصريحية / Declarative GL posting rule headers (zero hardcoded Java processors).';
COMMENT ON TABLE accounting.gl_posting_template_legs IS 'أرجل قوالب الترحيل / Symbolic multi-leg posting rules with exact div/mod Hamilton splits & same-entity RAK clearing.';
COMMENT ON TABLE accounting.gl_account_volumes IS 'عدّادات أرصدة الأستاذ العام O(1) / Synchronous monotonic DR/CR and inflight reservation counters per (ledger, office, GL, ccy, pool).';
COMMENT ON TABLE accounting.gl_inflight_holds IS 'الحجوزات المعلّقة متعددة الأرجل / Multi-leg pre-auth holds with zero DRAFT rows in GL and Hamilton-balanced partial commits.';
COMMENT ON TABLE accounting.gl_inflight_hold_events IS 'سجل أحداث الحجوزات المعلّقة / Strictly append-only lifecycle log for gl_inflight_holds.';
COMMENT ON TABLE accounting.recon_matching_rules IS 'قواعد المطابقة الحتمية / Deterministic 1:1, 1:N, N:1 reconciliation rules honoring mirror sign, tolerance, and active flags.';
COMMENT ON TABLE accounting.recon_statement_imports IS 'رؤوس استيراد كشوف الحساب الخارجية / Immutable external statement import headers (MT940/CAMT.053/BI-FAST/QRIS/SWIFT/Vault).';
COMMENT ON TABLE accounting.recon_external_entries IS 'سطور كشوف الحساب الخارجية / Strictly immutable external statement lines validated against header currency.';
COMMENT ON TABLE accounting.recon_runs IS 'سجل تشغيل المطابقات / Audit trail of deterministic reconciliation runs (statement, sub-ledger vs GL, RAK aging).';
COMMENT ON TABLE accounting.recon_matches IS 'نتائج المطابقة / 1:1, 1:N, N:1 matches guarded by 2 unified active partial UNIQUE indexes and cardinality shape check.';
COMMENT ON TABLE accounting.recon_exceptions IS 'فروقات واستثناءات المطابقة / Immutable core discrepancy records requiring 4-eyes waiver or posted BASE_0L adjustment batch.';
COMMENT ON TABLE accounting.gl_fund_lots IS 'سلالة الأموال المقيدة / Restricted fund lots (FIFO_RESTRICTED w/ 354d lunar Haul on 261100, LOCKED_CORPUS 263100, PROPORTIONAL_HAMILTON).';
COMMENT ON TABLE accounting.gl_fund_lot_allocations IS 'سجل استهلاك وعكس دفعات الأموال / Append-only lot allocation log supporting FIFO, Hamilton, REVERSAL_CANCEL, and REVERSAL_RESTORE.';
COMMENT ON TABLE accounting.gl_balance_monitors IS 'مراقبو حدود الأرصدة / Settled-only GL threshold monitors with per-scope EDGE/LEVEL state and DoS-safe validated notifications.';
COMMENT ON TABLE accounting.gl_balance_monitor_events IS 'سجل أحداث مراقبي الأرصدة / Strictly append-only breach/recovery transitions with direct branch-level RLS isolation.';

COMMIT;
