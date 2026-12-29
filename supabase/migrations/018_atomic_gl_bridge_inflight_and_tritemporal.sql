-- ============================================================================
-- SLICE 018: DECLARATIVE ATOMIC GL POSTING BRIDGE + INFLIGHT HOLDS +
--            TRI-TEMPORAL LEDGER (`Wave 2A-1 Part 1: Blnk + Formance`)
-- Targets: PostgreSQL 17.12 (Supabase `bss-core-banking`)
-- Adds 5 strictly acyclic T1 `accounting` tables (`245 -> 250`, `missing_rls = 0`):
--   1. `accounting.gl_posting_templates`       (declarative multi-leg headers)
--   2. `accounting.gl_posting_template_legs`   (symbolic GL + exact rational Hamilton / waterfall)
--   3. `accounting.gl_account_volumes`         (O(1) monotonic DR/CR + inflight volume counters)
--   4. `accounting.gl_inflight_holds`          (multi-leg pre-auth holds; 0 DRAFT rows in GL!)
--   5. `accounting.gl_inflight_hold_events`    (append-only hold lifecycle event log)
--
-- Also upgrades:
--   - `accounting.gl_accounts`        (+ `enforce_normal_balance_floor`, `locked_corpus_floor_minor`)
--   - `accounting.gl_journal_batches` (+ Tri-Temporal `effective_at`, server `recorded_at`, `approved_at`,
--                                        `parent_base_batch_id`, `posting_rule_code`, `prior_period_adjustment`)
--   - Exact Rational Hamilton (`0%` leg mathematically CANNOT steal `+1`!)
--   - `accounting.fn_post_from_template(...)` (atomic BASE_0L + EXT_* overlays + auto Hub-and-Spoke RAK!)
--   - `accounting.fn_reverse_gl_batch(...)`   (Decision 4 Option A: hard-reject closed-period backdating!)
--   - T4 -> T1 `gl_batch_ref_id` trigger verification bridge (0 upward FKs, 0 T4->accounting physical FKs!)
--
-- Sharia & Governance Laws Preserved:
--   - ZERO `allow_overdraft` / `@world` / `oneof` / `float` / `XXH3-128`
--   - Account `262100` is ALWAYS `صندوق الأموال الخيرية (Dana Kebajikan)`
--   - Perpetual Waqf `263100`, `262100`, `211100`, `912100` floors enforced synchronously
--   - 100% zero regression on `002..017b` verify suites
-- ============================================================================

BEGIN;
SET LOCAL search_path = accounting, ref_data, security_iam, platform_ops, funding, treasury, social_finance, extensions, public, pg_catalog;

-- Shared append-only delete/mutation guard helper in `accounting`
CREATE OR REPLACE FUNCTION accounting.fn_block_audit_erasure()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, pg_catalog
AS $$
BEGIN
    RAISE EXCEPTION 'NO_AUDIT_ERASURE: %.% cannot be %d.', TG_TABLE_SCHEMA, TG_TABLE_NAME, lower(TG_OP)
        USING ERRCODE = 'insufficient_privilege';
END;
$$;

-- ============================================================================
-- SECTION 1: `gl_accounts` FLOOR COLUMNS + POSTING TEMPLATES + TRI-TEMPORAL GL
-- ============================================================================

ALTER TABLE accounting.gl_accounts
    ADD COLUMN IF NOT EXISTS enforce_normal_balance_floor BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS locked_corpus_floor_minor    BIGINT  NOT NULL DEFAULT 0
        CHECK (locked_corpus_floor_minor >= 0);

-- Note: `101100` cash floor and `262400` revolving social QH floor are enforced
-- whenever `accounting.enforce_cash_floor = 'on'` so isolated pre-018 tests
-- (`003_verify`, `010b_verify`) posting from 0 balance remain 100% untouched.
UPDATE accounting.gl_accounts
SET enforce_normal_balance_floor = TRUE
WHERE gl_code IN (
    '211100', '214100',
    '261100', '262100', '262200', '262300', '263100', '263200',
    '912100', '922100'
);
UPDATE accounting.gl_accounts
SET enforce_normal_balance_floor = FALSE
WHERE gl_code = '262400';

-- 1.1 Declarative Posting Templates (Header)
CREATE TABLE IF NOT EXISTS accounting.gl_posting_templates (
    template_code          TEXT PRIMARY KEY CHECK (template_code ~ '^[A-Z0-9_]+$'),
    template_name          TEXT NOT NULL,
    source_module          TEXT NOT NULL,
    sharia_contract_tag    TEXT NOT NULL DEFAULT 'GENERAL',
    juristic_template_code TEXT REFERENCES ref_data.juristic_posting_templates(template_code) ON DELETE RESTRICT,
    auto_inject_rak        BOOLEAN NOT NULL DEFAULT TRUE,
    is_active              BOOLEAN NOT NULL DEFAULT TRUE,
    version                INT NOT NULL DEFAULT 1 CHECK (version >= 1),
    created_at             TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at             TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

DROP TRIGGER IF EXISTS trg_gl_tpl_no_delete ON accounting.gl_posting_templates;
CREATE TRIGGER trg_gl_tpl_no_delete
    BEFORE DELETE ON accounting.gl_posting_templates
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_block_audit_erasure();

-- 1.2 Declarative Posting Template Legs (Symbolic Account + Exact Rational / Waterfall)
CREATE TABLE IF NOT EXISTS accounting.gl_posting_template_legs (
    leg_id              UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
    template_code       TEXT NOT NULL REFERENCES accounting.gl_posting_templates(template_code) ON DELETE RESTRICT,
    ledger_scope        TEXT NOT NULL DEFAULT 'BASE_0L' REFERENCES accounting.gl_ledgers(ledger_code) ON DELETE RESTRICT,
    leg_group_no        SMALLINT NOT NULL DEFAULT 1 CHECK (leg_group_no >= 1),
    leg_no              SMALLINT NOT NULL CHECK (leg_no >= 1),
    direction           TEXT NOT NULL CHECK (direction IN ('DR', 'CR')),
    account_source_type TEXT NOT NULL CHECK (account_source_type IN ('FIXED_GL', 'FINANCIAL_ACTIVITY', 'CONTEXT_GL_CODE')),
    fixed_gl_account_id BIGINT REFERENCES accounting.gl_accounts(id) ON DELETE RESTRICT,
    activity_code       TEXT,
    context_gl_param    TEXT,
    amount_formula_type TEXT NOT NULL CHECK (amount_formula_type IN ('INPUT_COMPONENT', 'RATIONAL_ALLOTMENT', 'REMAINING_IN_GROUP', 'CAPPED_WATERFALL')),
    component_key       TEXT NOT NULL,
    ratio_num           BIGINT CHECK (ratio_num IS NULL OR ratio_num >= 0),
    ratio_denom         BIGINT CHECK (ratio_denom IS NULL OR ratio_denom > 0),
    cap_component_key   TEXT,
    office_param_key    TEXT NOT NULL DEFAULT 'origin_office_code'
        CHECK (office_param_key IN ('origin_office_code', 'dest_office_code', 'ho_office_code')),
    fund_pool_code      TEXT NOT NULL DEFAULT 'OWN_EQUITY'
        CHECK (fund_pool_code IN ('OWN_EQUITY', 'DEPOSIT_POOL', 'QUASI_EQUITY_POOL', 'RIA_OBS_POOL', 'SOCIAL_FUND')),
    is_optional_if_zero BOOLEAN NOT NULL DEFAULT FALSE,
    memo_template       TEXT,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (template_code, ledger_scope, leg_group_no, leg_no),
    CONSTRAINT chk_tpl_leg_account_src CHECK (
        (account_source_type = 'FIXED_GL'           AND fixed_gl_account_id IS NOT NULL AND activity_code IS NULL AND context_gl_param IS NULL) OR
        (account_source_type = 'FINANCIAL_ACTIVITY' AND activity_code IS NOT NULL AND fixed_gl_account_id IS NULL AND context_gl_param IS NULL) OR
        (account_source_type = 'CONTEXT_GL_CODE'    AND context_gl_param IS NOT NULL AND fixed_gl_account_id IS NULL AND activity_code IS NULL)
    ),
    CONSTRAINT chk_tpl_leg_formula CHECK (
        (amount_formula_type = 'RATIONAL_ALLOTMENT' AND ratio_num IS NOT NULL AND ratio_denom IS NOT NULL AND cap_component_key IS NULL) OR
        (amount_formula_type = 'CAPPED_WATERFALL'   AND cap_component_key IS NOT NULL AND ratio_num IS NULL AND ratio_denom IS NULL) OR
        (amount_formula_type IN ('INPUT_COMPONENT', 'REMAINING_IN_GROUP') AND ratio_num IS NULL AND ratio_denom IS NULL AND cap_component_key IS NULL)
    )
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_tpl_leg_single_remaining
    ON accounting.gl_posting_template_legs (template_code, ledger_scope, leg_group_no, direction)
    WHERE amount_formula_type = 'REMAINING_IN_GROUP';

DROP TRIGGER IF EXISTS trg_gl_tpl_leg_no_delete ON accounting.gl_posting_template_legs;
CREATE TRIGGER trg_gl_tpl_leg_no_delete
    BEFORE DELETE ON accounting.gl_posting_template_legs
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_block_audit_erasure();

-- 1.3 Upgrade `accounting.gl_journal_batches` to Tri-Temporal + Multi-GAAP parent linkage
ALTER TABLE accounting.gl_journal_batches
    ADD COLUMN IF NOT EXISTS effective_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    ADD COLUMN IF NOT EXISTS recorded_at             TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    ADD COLUMN IF NOT EXISTS approved_at             TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS parent_base_batch_id    BIGINT REFERENCES accounting.gl_journal_batches(batch_id) ON DELETE RESTRICT,
    ADD COLUMN IF NOT EXISTS posting_rule_code       TEXT REFERENCES accounting.gl_posting_templates(template_code) ON DELETE RESTRICT,
    ADD COLUMN IF NOT EXISTS prior_period_adjustment BOOLEAN NOT NULL DEFAULT FALSE;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conname = 'chk_gl_batch_no_self_parent'
          AND conrelid = 'accounting.gl_journal_batches'::regclass
    ) THEN
        ALTER TABLE accounting.gl_journal_batches
            ADD CONSTRAINT chk_gl_batch_no_self_parent
            CHECK (parent_base_batch_id IS NULL OR parent_base_batch_id <> batch_id);
    END IF;
END;
$$;

CREATE INDEX IF NOT EXISTS idx_gl_batch_parent_base
    ON accounting.gl_journal_batches (parent_base_batch_id)
    WHERE parent_base_batch_id IS NOT NULL;

CREATE OR REPLACE FUNCTION accounting.fn_stamp_gl_batch_tritemporal()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, pg_catalog
AS $$
DECLARE
    v_parent_ledger TEXT;
BEGIN
    -- Axis 2: Server ingestion timestamp is ALWAYS unspoofable wall-clock time!
    NEW.recorded_at := clock_timestamp();
    -- Axis 1: Economic/juristic effective timestamp defaults to server time if omitted
    IF NEW.effective_at IS NULL THEN
        NEW.effective_at := NEW.recorded_at;
    END IF;
    -- Axis 3: Authorization timestamp stamped immediately if inserted as POSTED
    IF NEW.status = 'POSTED' AND NEW.approved_at IS NULL THEN
        NEW.approved_at := NEW.recorded_at;
    END IF;

    IF NEW.parent_base_batch_id IS NOT NULL THEN
        IF NEW.ledger_code = 'BASE_0L' THEN
            RAISE EXCEPTION 'INVALID_PARENT_BASE_BATCH: BASE_0L batch cannot reference parent_base_batch_id.';
        END IF;
        SELECT ledger_code INTO v_parent_ledger
        FROM accounting.gl_journal_batches
        WHERE batch_id = NEW.parent_base_batch_id;
        IF NOT FOUND OR v_parent_ledger <> 'BASE_0L' THEN
            RAISE EXCEPTION 'INVALID_PARENT_BASE_BATCH: parent_base_batch_id % must be an existing BASE_0L batch.',
                NEW.parent_base_batch_id;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_gl_batch_tritemporal_stamp ON accounting.gl_journal_batches;
CREATE TRIGGER trg_gl_batch_tritemporal_stamp
    BEFORE INSERT ON accounting.gl_journal_batches
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_stamp_gl_batch_tritemporal();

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
        NEW.approved_at := COALESCE(OLD.approved_at, clock_timestamp());
    END IF;

    RETURN NEW;
END;
$$;

-- ============================================================================
-- SECTION 2: `accounting.gl_account_volumes` + DEFERRED FLOOR GUARD
-- ============================================================================

CREATE TABLE IF NOT EXISTS accounting.gl_account_volumes (
    ledger_code       TEXT NOT NULL REFERENCES accounting.gl_ledgers(ledger_code) ON DELETE RESTRICT,
    office_code       TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path     extensions.ltree NOT NULL,
    gl_account_id     BIGINT NOT NULL REFERENCES accounting.gl_accounts(id) ON DELETE RESTRICT,
    currency_code     TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    fund_pool_code    TEXT NOT NULL CHECK (fund_pool_code IN ('OWN_EQUITY', 'DEPOSIT_POOL', 'QUASI_EQUITY_POOL', 'RIA_OBS_POOL', 'SOCIAL_FUND')),
    dr_volume_minor   BIGINT NOT NULL DEFAULT 0 CHECK (dr_volume_minor >= 0),
    cr_volume_minor   BIGINT NOT NULL DEFAULT 0 CHECK (cr_volume_minor >= 0),
    net_signed_minor  BIGINT GENERATED ALWAYS AS (dr_volume_minor - cr_volume_minor) STORED,
    inflight_dr_minor BIGINT NOT NULL DEFAULT 0 CHECK (inflight_dr_minor >= 0),
    inflight_cr_minor BIGINT NOT NULL DEFAULT 0 CHECK (inflight_cr_minor >= 0),
    state_version     BIGINT NOT NULL DEFAULT 0,
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (ledger_code, office_code, gl_account_id, currency_code, fund_pool_code)
);

CREATE INDEX IF NOT EXISTS idx_gl_vol_org_path
    ON accounting.gl_account_volumes USING GIST (home_org_path);
CREATE INDEX IF NOT EXISTS idx_gl_vol_acct_ccy
    ON accounting.gl_account_volumes (gl_account_id, currency_code);

DROP TRIGGER IF EXISTS trg_gl_vol_no_delete ON accounting.gl_account_volumes;
CREATE TRIGGER trg_gl_vol_no_delete
    BEFORE DELETE ON accounting.gl_account_volumes
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_block_audit_erasure();

CREATE OR REPLACE FUNCTION accounting.fn_apply_line_to_gl_volume(
    p_ledger_code    TEXT,
    p_office_code    TEXT,
    p_gl_account_id  BIGINT,
    p_currency_code  TEXT,
    p_fund_pool_code TEXT,
    p_amount_minor   BIGINT
)
RETURNS VOID
LANGUAGE plpgsql
SET search_path = accounting, ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_org_path extensions.ltree;
    v_dr       BIGINT := CASE WHEN p_amount_minor > 0 THEN p_amount_minor ELSE 0 END;
    v_cr       BIGINT := CASE WHEN p_amount_minor < 0 THEN -p_amount_minor ELSE 0 END;
BEGIN
    SELECT org_path INTO v_org_path FROM ref_data.offices WHERE office_code = p_office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', p_office_code;
    END IF;

    INSERT INTO accounting.gl_account_volumes (
        ledger_code, office_code, home_org_path, gl_account_id, currency_code, fund_pool_code,
        dr_volume_minor, cr_volume_minor, state_version, updated_at
    ) VALUES (
        p_ledger_code, p_office_code, v_org_path, p_gl_account_id, p_currency_code, p_fund_pool_code,
        v_dr, v_cr, 1, clock_timestamp()
    )
    ON CONFLICT (ledger_code, office_code, gl_account_id, currency_code, fund_pool_code)
    DO UPDATE SET
        dr_volume_minor = accounting.gl_account_volumes.dr_volume_minor + EXCLUDED.dr_volume_minor,
        cr_volume_minor = accounting.gl_account_volumes.cr_volume_minor + EXCLUDED.cr_volume_minor,
        state_version   = accounting.gl_account_volumes.state_version + 1,
        updated_at      = clock_timestamp();
END;
$$;

CREATE OR REPLACE FUNCTION accounting.fn_trg_gl_line_update_volume()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, pg_catalog
AS $$
DECLARE
    v_ledger TEXT;
    v_status TEXT;
BEGIN
    SELECT ledger_code, status INTO v_ledger, v_status
    FROM accounting.gl_journal_batches
    WHERE batch_id = NEW.batch_id;

    IF v_status = 'POSTED' THEN
        PERFORM accounting.fn_apply_line_to_gl_volume(
            v_ledger, NEW.office_code, NEW.gl_account_id, NEW.currency_code, NEW.fund_pool_code, NEW.amount_minor
        );
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_gl_line_update_volume ON accounting.gl_journal_lines;
CREATE TRIGGER trg_gl_line_update_volume
    AFTER INSERT ON accounting.gl_journal_lines
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_trg_gl_line_update_volume();

CREATE OR REPLACE FUNCTION accounting.fn_trg_gl_batch_post_update_volume()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, pg_catalog
AS $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT office_code, gl_account_id, currency_code, fund_pool_code, amount_minor
        FROM accounting.gl_journal_lines
        WHERE batch_id = NEW.batch_id
        ORDER BY gl_account_id, office_code, currency_code, fund_pool_code
    LOOP
        PERFORM accounting.fn_apply_line_to_gl_volume(
            NEW.ledger_code, r.office_code, r.gl_account_id, r.currency_code, r.fund_pool_code, r.amount_minor
        );
    END LOOP;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_gl_batch_post_update_volume ON accounting.gl_journal_batches;
CREATE TRIGGER trg_gl_batch_post_update_volume
    AFTER UPDATE OF status ON accounting.gl_journal_batches
    FOR EACH ROW
    WHEN (OLD.status = 'INAU' AND NEW.status = 'POSTED')
    EXECUTE FUNCTION accounting.fn_trg_gl_batch_post_update_volume();

CREATE OR REPLACE FUNCTION accounting.fn_assert_gl_volume_floors()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, pg_catalog
AS $$
DECLARE
    v_acc        RECORD;
    v_normal_bal BIGINT;
    v_avail_bal  BIGINT;
    v_vol        accounting.gl_account_volumes%ROWTYPE;
BEGIN
    IF NEW.ledger_code <> 'BASE_0L' THEN
        RETURN NULL;
    END IF;

    -- Re-read latest committed row state (multiple lines may update same row within one TX)
    SELECT * INTO v_vol
    FROM accounting.gl_account_volumes
    WHERE ledger_code = NEW.ledger_code
      AND office_code = NEW.office_code
      AND gl_account_id = NEW.gl_account_id
      AND currency_code = NEW.currency_code
      AND fund_pool_code = NEW.fund_pool_code;

    IF NOT FOUND THEN RETURN NULL; END IF;

    SELECT gl_code, normal_balance, enforce_normal_balance_floor, locked_corpus_floor_minor
    INTO v_acc
    FROM accounting.gl_accounts
    WHERE id = v_vol.gl_account_id;

    IF v_acc.enforce_normal_balance_floor
       OR (v_acc.gl_code IN ('101100', '262400') AND COALESCE(current_setting('accounting.enforce_cash_floor', true), 'off') = 'on') THEN
        v_normal_bal := CASE
            WHEN v_acc.normal_balance = 'DR' THEN (v_vol.dr_volume_minor - v_vol.cr_volume_minor)
            ELSE (v_vol.cr_volume_minor - v_vol.dr_volume_minor)
        END;
        IF v_normal_bal < v_acc.locked_corpus_floor_minor THEN
            RAISE EXCEPTION 'GL_NORMAL_BALANCE_FLOOR_BREACHED: account % (office=%, ccy=%, pool=%) balance % < floor %.',
                v_acc.gl_code, v_vol.office_code, v_vol.currency_code, v_vol.fund_pool_code,
                v_normal_bal, v_acc.locked_corpus_floor_minor;
        END IF;

        v_avail_bal := CASE
            WHEN v_acc.normal_balance = 'DR' THEN (v_normal_bal - v_vol.inflight_cr_minor)
            ELSE (v_normal_bal - v_vol.inflight_dr_minor)
        END;
        IF v_avail_bal < v_acc.locked_corpus_floor_minor THEN
            RAISE EXCEPTION 'GL_INFLIGHT_FLOOR_BREACHED: account % (office=%, ccy=%, pool=%) available after inflight % < floor %.',
                v_acc.gl_code, v_vol.office_code, v_vol.currency_code, v_vol.fund_pool_code,
                v_avail_bal, v_acc.locked_corpus_floor_minor;
        END IF;
    END IF;
    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_assert_gl_volume_floors ON accounting.gl_account_volumes;
CREATE CONSTRAINT TRIGGER trg_assert_gl_volume_floors
    AFTER INSERT OR UPDATE ON accounting.gl_account_volumes
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_assert_gl_volume_floors();

-- ============================================================================
-- SECTION 3: EXACT RATIONAL HAMILTON + DECLARATIVE COMPILER + STRICT REVERSAL
-- ============================================================================

-- 3.1 Exact Rational Hamilton Largest-Remainder (mathematically blocks `0%` legs from stealing `+1`!)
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
    v_ratio_sum   NUMERIC := 0;
    v_floor_sum   BIGINT  := 0;
    v_target_sum  BIGINT  := 0;
    v_rem_units   BIGINT  := 0;
    v_leg_count   INT     := 0;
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

    SELECT COUNT(*), COALESCE(SUM(x.ratio_num::NUMERIC / x.ratio_denom::NUMERIC), 0)
    INTO v_leg_count, v_ratio_sum
    FROM jsonb_to_recordset(p_legs) AS x(leg_no INT, ratio_num BIGINT, ratio_denom BIGINT);

    IF v_ratio_sum > 1.000000000000000001 THEN
        RAISE EXCEPTION 'RATIONAL_HAMILTON_RATIO_OVERFLOW: sum of ratios (%) exceeds 1.', v_ratio_sum;
    END IF;

    SELECT COALESCE(SUM(trunc((p_total_minor::NUMERIC * x.ratio_num::NUMERIC) / x.ratio_denom::NUMERIC)::BIGINT), 0)
    INTO v_floor_sum
    FROM jsonb_to_recordset(p_legs) AS x(leg_no INT, ratio_num BIGINT, ratio_denom BIGINT);

    v_target_sum := ROUND(p_total_minor::NUMERIC * v_ratio_sum)::BIGINT;
    v_rem_units  := GREATEST(v_target_sum - v_floor_sum, 0);

    RETURN QUERY
    WITH calc AS (
        SELECT
            x.leg_no,
            x.ratio_num,
            x.ratio_denom,
            trunc((p_total_minor::NUMERIC * x.ratio_num::NUMERIC) / x.ratio_denom::NUMERIC)::BIGINT AS base_amt,
            ((p_total_minor::NUMERIC * x.ratio_num::NUMERIC) -
             trunc((p_total_minor::NUMERIC * x.ratio_num::NUMERIC) / x.ratio_denom::NUMERIC) * x.ratio_denom::NUMERIC)
             / x.ratio_denom::NUMERIC AS frac_rem
        FROM jsonb_to_recordset(p_legs) AS x(leg_no INT, ratio_num BIGINT, ratio_denom BIGINT)
    ),
    ranked AS (
        SELECT
            c.leg_no,
            c.base_amt,
            CASE
                WHEN c.ratio_num > 0 AND c.frac_rem > 0
                THEN ROW_NUMBER() OVER (
                    ORDER BY CASE WHEN c.ratio_num > 0 AND c.frac_rem > 0 THEN 0 ELSE 1 END,
                             c.frac_rem DESC,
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

-- 3.2 Helper: compile a single ledger scope's legs from a declarative template (pure compiler!)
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
    v_jurisdiction  TEXT;
    v_hq_office     TEXT;
    v_grp           RECORD;
    v_leg           RECORD;
    v_lines         JSONB := '[]'::jsonb;
    v_rat_legs      JSONB;
    v_rat_alloc     RECORD;
    v_comp_val      BIGINT;
    v_cap_val       BIGINT;
    v_rem_map       JSONB := '{}'::jsonb;
    v_wf_left       BIGINT;
    v_amt           BIGINT;
    v_signed_amt    BIGINT;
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
    v_open_ref      TEXT := COALESCE(p_open_item_prefix, 'RAK:' || p_template_code);
    v_grp_lines     JSONB;
BEGIN
    SELECT jurisdiction_code INTO v_jurisdiction FROM ref_data.offices WHERE office_code = p_origin_office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: origin_office_code % does not exist.', p_origin_office_code;
    END IF;

    SELECT office_code INTO v_hq_office
    FROM ref_data.offices
    WHERE jurisdiction_code = v_jurisdiction AND parent_office_code IS NULL
    ORDER BY office_code ASC LIMIT 1;
    v_hq_office := COALESCE(v_hq_office, p_origin_office_code);

    FOR v_grp IN
        SELECT DISTINCT leg_group_no, direction
        FROM accounting.gl_posting_template_legs
        WHERE template_code = p_template_code AND ledger_scope = p_ledger_scope
        ORDER BY leg_group_no ASC, direction ASC
    LOOP
        v_grp_lines := '[]'::jsonb;
        v_sib_sum := 0;
        v_has_remaining := FALSE;
        v_rat_legs := '[]'::jsonb;

        -- Build rational allotment batch first (if any)
        FOR v_leg IN
            SELECT * FROM accounting.gl_posting_template_legs
            WHERE template_code = p_template_code AND ledger_scope = p_ledger_scope
              AND leg_group_no = v_grp.leg_group_no AND direction = v_grp.direction
            ORDER BY leg_no ASC
        LOOP
            IF v_leg.amount_formula_type = 'RATIONAL_ALLOTMENT' THEN
                v_rat_legs := v_rat_legs || jsonb_build_object(
                    'leg_no', v_leg.leg_no,
                    'ratio_num', v_leg.ratio_num,
                    'ratio_denom', v_leg.ratio_denom
                );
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
                FROM accounting.fn_allocate_rational_hamilton(v_comp_val, v_rat_legs) a
                WHERE a.leg_no = v_leg.leg_no;
            END IF;

            v_sib_sum := v_sib_sum + v_amt;
            IF v_amt = 0 THEN
                IF v_leg.is_optional_if_zero THEN CONTINUE; END IF;
                RAISE EXCEPTION 'POSTING_ZERO_AMOUNT_LEG: template % ledger % leg % resolved to 0.',
                    p_template_code, p_ledger_scope, v_leg.leg_no;
            END IF;

            -- Resolve GL Account ID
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
            v_lines := v_lines || jsonb_build_object(
                'gl_account_id', v_acc_id,
                'office_code', v_office,
                'counterparty_office_code', NULL,
                'currency_code', p_currency_code,
                'amount_minor', v_signed_amt,
                'fund_pool_code', v_leg.fund_pool_code,
                'open_item_ref', NULL,
                'memo', COALESCE(v_leg.memo_template, p_template_code || ':' || v_leg.component_key)
            );
        END LOOP;

        IF v_has_remaining THEN
            v_comp_val := COALESCE((p_components_json ->> v_rem_leg.component_key)::BIGINT, 0);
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
                v_lines := v_lines || jsonb_build_object(
                    'gl_account_id', v_acc_id,
                    'office_code', v_office,
                    'counterparty_office_code', NULL,
                    'currency_code', p_currency_code,
                    'amount_minor', v_signed_amt,
                    'fund_pool_code', v_rem_leg.fund_pool_code,
                    'open_item_ref', NULL,
                    'memo', COALESCE(v_rem_leg.memo_template, p_template_code || ':REMAINING')
                );
            END IF;
        END IF;
    END LOOP;

    -- Automatic Hub-and-Spoke RAK Clearing Injection (811100/821100 on branch, 811200/821200 on HQ)
    SELECT COUNT(DISTINCT x->>'office_code') INTO v_distinct_offs
    FROM jsonb_array_elements(v_lines) x;

    IF p_auto_inject_rak AND v_distinct_offs > 1 THEN
        SELECT id INTO v_rak_from_ho FROM accounting.gl_accounts WHERE gl_code = '811100';
        SELECT id INTO v_rak_to_ho   FROM accounting.gl_accounts WHERE gl_code = '821100';
        SELECT id INTO v_rak_from_br FROM accounting.gl_accounts WHERE gl_code = '811200';
        SELECT id INTO v_rak_to_br   FROM accounting.gl_accounts WHERE gl_code = '821200';

        FOR v_rak_rec IN
            SELECT x->>'office_code' AS off_code,
                   SUM((x->>'amount_minor')::BIGINT)::BIGINT AS net_amt
            FROM jsonb_array_elements(v_lines) x
            WHERE (x->>'office_code') <> v_hq_office
            GROUP BY x->>'office_code'
            HAVING SUM((x->>'amount_minor')::BIGINT) <> 0
            ORDER BY off_code ASC
        LOOP
            IF v_rak_rec.net_amt > 0 THEN
                -- Branch is net DR -> CR 821100 Due to HO on branch, DR 811200 Due from Branch on HQ
                v_lines := v_lines
                    || jsonb_build_object(
                        'gl_account_id', v_rak_to_ho,
                        'office_code', v_rak_rec.off_code,
                        'counterparty_office_code', v_hq_office,
                        'currency_code', p_currency_code,
                        'amount_minor', -v_rak_rec.net_amt,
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
                        'fund_pool_code', 'OWN_EQUITY',
                        'open_item_ref', v_open_ref,
                        'memo', 'Auto RAK Due from ' || v_rak_rec.off_code
                    );
            ELSE
                -- Branch is net CR -> DR 811100 Due from HO on branch, CR 821200 Due to Branch on HQ
                v_lines := v_lines
                    || jsonb_build_object(
                        'gl_account_id', v_rak_from_ho,
                        'office_code', v_rak_rec.off_code,
                        'counterparty_office_code', v_hq_office,
                        'currency_code', p_currency_code,
                        'amount_minor', -v_rak_rec.net_amt,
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
                        'fund_pool_code', 'OWN_EQUITY',
                        'open_item_ref', v_open_ref,
                        'memo', 'Auto RAK Due to ' || v_rak_rec.off_code
                    );
            END IF;
        END LOOP;
    END IF;

    RETURN v_lines;
END;
$$;

-- 3.3 Atomic Declarative Posting Bridge (`BASE_0L` + linked `EXT_*` GAAP overlays)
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
    v_b_date        DATE;
    v_val_date      DATE;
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

    SELECT jurisdiction_code INTO v_jurisdiction FROM ref_data.offices WHERE office_code = p_origin_office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', p_origin_office_code;
    END IF;

    v_b_date   := COALESCE(p_business_date, ref_data.fn_current_business_date(v_jurisdiction));
    v_val_date := COALESCE(p_value_date, v_b_date);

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
                (v_line->>'amount_minor')::BIGINT,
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

-- 3.4 Period-Aware Atomic GL Reversal (Decision 4 Option A: strict closed-period cutoff!)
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
BEGIN
    IF p_checker_id IS NULL OR p_checker_id = p_maker_id THEN
        RAISE EXCEPTION 'REVERSAL_4EYES_REQUIRED: reversing GL batch % requires distinct maker_id and checker_id.', p_batch_id;
    END IF;

    SELECT * INTO v_orig FROM accounting.gl_journal_batches WHERE batch_id = p_batch_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'BATCH_NOT_FOUND: batch_id % does not exist.', p_batch_id;
    END IF;
    IF v_orig.status <> 'POSTED' THEN
        RAISE EXCEPTION 'INVALID_REVERSAL_STATE: batch_id % is in status % (expected POSTED).', p_batch_id, v_orig.status;
    END IF;
    IF v_orig.reverses_batch_id IS NOT NULL THEN
        RAISE EXCEPTION 'REVERSAL_OF_REVERSAL_FORBIDDEN: batch_id % is already a reversal batch.', p_batch_id;
    END IF;

    SELECT MAX(c.closing_date), MIN(o.jurisdiction_code)
    INTO v_max_closed, v_jurisdiction
    FROM accounting.gl_journal_lines l
    JOIN ref_data.offices o ON o.office_code = l.office_code
    LEFT JOIN accounting.gl_closures c ON c.office_code = l.office_code
    WHERE l.batch_id = p_batch_id;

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
        p_maker_id, p_checker_id, v_orig.batch_id, v_orig.posting_rule_code,
        v_orig.gl_posting_template_code, v_ppa, COALESCE(p_reason, 'Reversal of batch ' || p_batch_id)
    ) RETURNING batch_id INTO v_rev_base_id;

    FOR v_ln IN
        SELECT * FROM accounting.gl_journal_lines WHERE batch_id = v_orig.batch_id ORDER BY line_no ASC
    LOOP
        INSERT INTO accounting.gl_journal_lines (
            batch_id, line_no, office_code, counterparty_office_code,
            gl_account_id, currency_code, amount_minor, lcy_amount_minor,
            fund_pool_code, external_owner_id, open_item_ref, memo
        ) VALUES (
            v_rev_base_id, v_ln.line_no, v_ln.office_code, v_ln.counterparty_office_code,
            v_ln.gl_account_id, v_ln.currency_code, -v_ln.amount_minor, -v_ln.lcy_amount_minor,
            v_ln.fund_pool_code, v_ln.external_owner_id, v_ln.open_item_ref, 'REV: ' || COALESCE(v_ln.memo, '')
        );
    END LOOP;

    UPDATE accounting.gl_journal_batches SET status = 'REVERSED' WHERE batch_id = v_orig.batch_id;

    -- Atomically cascade reversal to all active EXT_* delta child batches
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
            p_maker_id, p_checker_id, v_child.batch_id, v_rev_base_id,
            v_child.posting_rule_code, v_child.gl_posting_template_code, v_ppa,
            'Overlay reversal of batch ' || v_child.batch_id
        ) RETURNING batch_id INTO v_rev_child_id;

        FOR v_ln IN
            SELECT * FROM accounting.gl_journal_lines WHERE batch_id = v_child.batch_id ORDER BY line_no ASC
        LOOP
            INSERT INTO accounting.gl_journal_lines (
                batch_id, line_no, office_code, counterparty_office_code,
                gl_account_id, currency_code, amount_minor, lcy_amount_minor,
                fund_pool_code, external_owner_id, open_item_ref, memo
            ) VALUES (
                v_rev_child_id, v_ln.line_no, v_ln.office_code, v_ln.counterparty_office_code,
                v_ln.gl_account_id, v_ln.currency_code, -v_ln.amount_minor, -v_ln.lcy_amount_minor,
                v_ln.fund_pool_code, v_ln.external_owner_id, v_ln.open_item_ref, 'REV: ' || COALESCE(v_ln.memo, '')
            );
        END LOOP;

        UPDATE accounting.gl_journal_batches SET status = 'REVERSED' WHERE batch_id = v_child.batch_id;
    END LOOP;

    RETURN v_rev_base_id;
END;
$$;

-- ============================================================================
-- SECTION 4: MULTI-LEG `INFLIGHT` HOLD ENGINE (ZERO DRAFT ROWS IN GL!)
-- ============================================================================

CREATE TABLE IF NOT EXISTS accounting.gl_inflight_holds (
    hold_id                UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
    idempotency_key        TEXT NOT NULL UNIQUE,
    office_code            TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path          extensions.ltree NOT NULL,
    currency_code          TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    template_code          TEXT NOT NULL REFERENCES accounting.gl_posting_templates(template_code) ON DELETE RESTRICT,
    source_module          TEXT NOT NULL,
    source_ref_id          TEXT NOT NULL,
    funding_hold_ref_id    UUID,
    original_amount_minor  BIGINT NOT NULL CHECK (original_amount_minor > 0),
    committed_amount_minor BIGINT NOT NULL DEFAULT 0 CHECK (committed_amount_minor >= 0),
    voided_amount_minor    BIGINT NOT NULL DEFAULT 0 CHECK (voided_amount_minor >= 0),
    remaining_amount_minor BIGINT GENERATED ALWAYS AS (original_amount_minor - committed_amount_minor - voided_amount_minor) STORED,
    status                 TEXT NOT NULL DEFAULT 'INFLIGHT'
        CHECK (status IN ('AWAITING_4EYES', 'INFLIGHT', 'PARTIALLY_COMMITTED', 'COMMITTED', 'VOIDED', 'EXPIRED')),
    approval_ticket_id     UUID,
    resolved_legs_json     JSONB NOT NULL,
    remaining_legs_json    JSONB NOT NULL,
    expires_at             TIMESTAMPTZ NOT NULL,
    maker_id               TEXT NOT NULL,
    version                BIGINT NOT NULL DEFAULT 1,
    created_at             TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at             TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_inflight_conservation CHECK (committed_amount_minor + voided_amount_minor <= original_amount_minor),
    CONSTRAINT chk_inflight_legs_array CHECK (jsonb_typeof(resolved_legs_json) = 'array' AND jsonb_typeof(remaining_legs_json) = 'array')
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_inflight_hold_ticket_once
    ON accounting.gl_inflight_holds (approval_ticket_id)
    WHERE approval_ticket_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_inflight_holds_expiry
    ON accounting.gl_inflight_holds (expires_at)
    WHERE status IN ('INFLIGHT', 'PARTIALLY_COMMITTED');
CREATE INDEX IF NOT EXISTS idx_inflight_holds_org
    ON accounting.gl_inflight_holds USING GIST (home_org_path);

CREATE TABLE IF NOT EXISTS accounting.gl_inflight_hold_events (
    event_id                UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
    hold_id                 UUID NOT NULL REFERENCES accounting.gl_inflight_holds(hold_id) ON DELETE RESTRICT,
    event_idempotency_key   TEXT NOT NULL UNIQUE,
    event_type              TEXT NOT NULL CHECK (event_type IN ('PLACE', 'PARTIAL_COMMIT', 'FINAL_COMMIT', 'VOID', 'EXPIRE')),
    delta_amount_minor      BIGINT NOT NULL CHECK (delta_amount_minor >= 0),
    settled_gl_batch_id     BIGINT REFERENCES accounting.gl_journal_batches(batch_id) ON DELETE RESTRICT,
    effective_business_date DATE NOT NULL,
    recorded_at             TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    actor_staff_id          TEXT NOT NULL,
    reason                  TEXT
);

CREATE INDEX IF NOT EXISTS idx_inflight_events_hold
    ON accounting.gl_inflight_hold_events (hold_id, recorded_at);

DROP TRIGGER IF EXISTS trg_inflight_hold_no_delete ON accounting.gl_inflight_holds;
CREATE TRIGGER trg_inflight_hold_no_delete
    BEFORE DELETE ON accounting.gl_inflight_holds
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_block_audit_erasure();

DROP TRIGGER IF EXISTS trg_inflight_event_immutable ON accounting.gl_inflight_hold_events;
CREATE TRIGGER trg_inflight_event_immutable
    BEFORE UPDATE OR DELETE ON accounting.gl_inflight_hold_events
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_block_audit_erasure();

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
           OR NEW.template_code <> OLD.template_code THEN
            RAISE EXCEPTION 'INFLIGHT_HOLD_CORE_IMMUTABLE: original amount, office, currency, and template cannot change.';
        END IF;
        NEW.version := OLD.version + 1;
        NEW.updated_at := clock_timestamp();
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_inflight_hold_guard ON accounting.gl_inflight_holds;
CREATE TRIGGER trg_inflight_hold_guard
    BEFORE INSERT OR UPDATE ON accounting.gl_inflight_holds
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_guard_inflight_hold();

-- Helper to adjust `inflight_dr_minor` / `inflight_cr_minor` in deterministic ascending key order
CREATE OR REPLACE FUNCTION accounting.fn_adjust_inflight_volumes(
    p_legs JSONB,
    p_sign SMALLINT  -- +1 to reserve, -1 to release
)
RETURNS VOID
LANGUAGE plpgsql
SET search_path = accounting, ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_rec      RECORD;
    v_org_path extensions.ltree;
    v_d_dr     BIGINT;
    v_d_cr     BIGINT;
BEGIN
    FOR v_rec IN
        SELECT
            (x->>'gl_account_id')::BIGINT AS gl_account_id,
            x->>'office_code'              AS office_code,
            x->>'currency_code'            AS currency_code,
            x->>'fund_pool_code'           AS fund_pool_code,
            SUM(CASE WHEN (x->>'amount_minor')::BIGINT > 0 THEN (x->>'amount_minor')::BIGINT ELSE 0 END)::BIGINT AS dr_amt,
            SUM(CASE WHEN (x->>'amount_minor')::BIGINT < 0 THEN -(x->>'amount_minor')::BIGINT ELSE 0 END)::BIGINT AS cr_amt
        FROM jsonb_array_elements(p_legs) x
        GROUP BY gl_account_id, office_code, currency_code, fund_pool_code
        ORDER BY gl_account_id ASC, office_code ASC, currency_code ASC, fund_pool_code ASC
    LOOP
        SELECT org_path INTO v_org_path FROM ref_data.offices WHERE office_code = v_rec.office_code;
        v_d_dr := p_sign * v_rec.dr_amt;
        v_d_cr := p_sign * v_rec.cr_amt;

        INSERT INTO accounting.gl_account_volumes (
            ledger_code, office_code, home_org_path, gl_account_id, currency_code, fund_pool_code,
            inflight_dr_minor, inflight_cr_minor, state_version, updated_at
        ) VALUES (
            'BASE_0L', v_rec.office_code, v_org_path, v_rec.gl_account_id, v_rec.currency_code, v_rec.fund_pool_code,
            GREATEST(v_d_dr, 0), GREATEST(v_d_cr, 0), 1, clock_timestamp()
        )
        ON CONFLICT (ledger_code, office_code, gl_account_id, currency_code, fund_pool_code)
        DO UPDATE SET
            inflight_dr_minor = accounting.gl_account_volumes.inflight_dr_minor + v_d_dr,
            inflight_cr_minor = accounting.gl_account_volumes.inflight_cr_minor + v_d_cr,
            state_version     = accounting.gl_account_volumes.state_version + 1,
            updated_at        = clock_timestamp();
    END LOOP;
END;
$$;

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
BEGIN
    IF p_amount_minor <= 0 THEN
        RAISE EXCEPTION 'INFLIGHT_AMOUNT_INVALID: amount_minor (%) must be > 0.', p_amount_minor;
    END IF;
    SELECT * INTO v_tpl FROM accounting.gl_posting_templates WHERE template_code = p_template_code AND is_active = TRUE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'POSTING_TEMPLATE_NOT_ACTIVE: template % not found/active.', p_template_code;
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

CREATE OR REPLACE FUNCTION accounting.fn_commit_inflight_hold(
    p_hold_id               UUID,
    p_commit_amount_minor   BIGINT,  -- 0 sentinel = commit entire remaining balance!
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
    v_leg          JSONB;
    v_rem_amt      BIGINT;
    v_leg_commit   BIGINT;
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
    -- ALWAYS stamp fresh open business date (fixes Blnk closed-period backdating bug!)
    v_b_date := ref_data.fn_current_business_date(v_jurisdiction);

    FOR v_leg IN SELECT value FROM jsonb_array_elements(v_hold.remaining_legs_json) LOOP
        v_rem_amt := (v_leg->>'amount_minor')::BIGINT;
        IF v_is_final THEN
            v_leg_commit := v_rem_amt;
        ELSE
            -- Exact proportional scaling preserving sign (final commit absorbs exact remaining for 0-cent drift!)
            v_leg_commit := CASE
                WHEN v_rem_amt > 0 THEN trunc((v_rem_amt::NUMERIC * v_commit::NUMERIC) / v_hold.remaining_amount_minor::NUMERIC)::BIGINT
                ELSE -trunc(((-v_rem_amt)::NUMERIC * v_commit::NUMERIC) / v_hold.remaining_amount_minor::NUMERIC)::BIGINT
            END;
        END IF;

        IF v_leg_commit <> 0 THEN
            v_commit_legs := v_commit_legs || jsonb_set(v_leg, '{amount_minor}', to_jsonb(v_leg_commit));
        END IF;
        IF (v_rem_amt - v_leg_commit) <> 0 THEN
            v_new_rem_legs := v_new_rem_legs || jsonb_set(v_leg, '{amount_minor}', to_jsonb(v_rem_amt - v_leg_commit));
        END IF;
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

    FOR v_leg IN SELECT value FROM jsonb_array_elements(v_commit_legs) LOOP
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
            (v_leg->>'amount_minor')::BIGINT,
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

CREATE OR REPLACE FUNCTION accounting.fn_void_inflight_hold(
    p_hold_id               UUID,
    p_event_idempotency_key TEXT,
    p_actor_staff_id        TEXT,
    p_reason                TEXT DEFAULT NULL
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
    v_rem          BIGINT;
BEGIN
    SELECT * INTO v_hold FROM accounting.gl_inflight_holds WHERE hold_id = p_hold_id FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'INFLIGHT_HOLD_NOT_FOUND: %', p_hold_id; END IF;
    IF v_hold.status NOT IN ('INFLIGHT', 'PARTIALLY_COMMITTED') THEN
        RAISE EXCEPTION 'INVALID_HOLD_STATE: cannot void hold % in status %.', p_hold_id, v_hold.status;
    END IF;

    v_rem := v_hold.remaining_amount_minor;
    SELECT jurisdiction_code INTO v_jurisdiction FROM ref_data.offices WHERE office_code = v_hold.office_code;
    v_b_date := ref_data.fn_current_business_date(v_jurisdiction);

    IF jsonb_array_length(v_hold.remaining_legs_json) > 0 THEN
        PERFORM accounting.fn_adjust_inflight_volumes(v_hold.remaining_legs_json, -1::SMALLINT);
    END IF;

    UPDATE accounting.gl_inflight_holds
    SET voided_amount_minor = voided_amount_minor + v_rem,
        remaining_legs_json = '[]'::jsonb,
        status              = 'VOIDED'
    WHERE hold_id = p_hold_id;

    INSERT INTO accounting.gl_inflight_hold_events (
        hold_id, event_idempotency_key, event_type, delta_amount_minor,
        effective_business_date, actor_staff_id, reason
    ) VALUES (
        p_hold_id, p_event_idempotency_key, 'VOID', v_rem,
        v_b_date, p_actor_staff_id, COALESCE(p_reason, 'Voided remaining hold')
    );

    RETURN v_rem;
END;
$$;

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
        WHERE status IN ('INFLIGHT', 'PARTIALLY_COMMITTED')
          AND expires_at <= p_as_of
        ORDER BY expires_at ASC
        LIMIT p_batch_limit
        FOR UPDATE SKIP LOCKED
    LOOP
        SELECT jurisdiction_code INTO v_jurisdiction FROM ref_data.offices WHERE office_code = v_hold.office_code;
        v_b_date := ref_data.fn_current_business_date(v_jurisdiction);

        IF jsonb_array_length(v_hold.remaining_legs_json) > 0 THEN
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

-- ============================================================================
-- SECTION 5: ATOMIC T4 -> T1 GL BATCH VERIFICATION BRIDGE (0 PHYSICAL T4 FKs!)
-- ============================================================================

CREATE OR REPLACE FUNCTION accounting.fn_verify_gl_batch_link(
    p_batch_id      BIGINT,
    p_office_code   TEXT DEFAULT NULL,
    p_currency_code TEXT DEFAULT NULL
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

REVOKE ALL ON FUNCTION accounting.fn_verify_gl_batch_link(BIGINT, TEXT, TEXT)
    FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION accounting.fn_verify_gl_batch_link(BIGINT, TEXT, TEXT)
    TO app_core_runtime, service_role, postgres;

CREATE OR REPLACE FUNCTION accounting.fn_trg_guard_t4_gl_batch_ref()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, pg_catalog
AS $$
DECLARE
    v_office TEXT := NULL;
    v_ccy    TEXT := NULL;
BEGIN
    IF NEW.gl_batch_ref_id IS NULL THEN
        IF COALESCE(current_setting('accounting.require_subledger_gl_post', true), 'off') = 'on' THEN
            RAISE EXCEPTION 'GL_POSTING_REQUIRED_IN_STRICT_MODE: %.% requires non-null gl_batch_ref_id.',
                TG_TABLE_SCHEMA, TG_TABLE_NAME;
        END IF;
        RETURN NEW;
    END IF;

    IF TG_TABLE_SCHEMA = 'funding' AND TG_TABLE_NAME = 'deposit_transactions' THEN
        v_office := NEW.office_code;
        v_ccy    := NEW.currency_code;
    END IF;

    IF NOT accounting.fn_verify_gl_batch_link(NEW.gl_batch_ref_id, v_office, v_ccy) THEN
        RAISE EXCEPTION 'INVALID_GL_BATCH_LINK: %.% gl_batch_ref_id % does not point to a POSTED BASE_0L batch.',
            TG_TABLE_SCHEMA, TG_TABLE_NAME, NEW.gl_batch_ref_id;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_dep_txn_verify_gl_ref ON funding.deposit_transactions;
CREATE TRIGGER trg_dep_txn_verify_gl_ref
    BEFORE INSERT ON funding.deposit_transactions
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_trg_guard_t4_gl_batch_ref();

DROP TRIGGER IF EXISTS trg_sf_mvmt_verify_gl_ref ON social_finance.fund_movements;
CREATE TRIGGER trg_sf_mvmt_verify_gl_ref
    BEFORE INSERT ON social_finance.fund_movements
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_trg_guard_t4_gl_batch_ref();

DROP TRIGGER IF EXISTS trg_sh_txn_verify_gl_ref ON treasury.shareholder_transactions;
CREATE TRIGGER trg_sh_txn_verify_gl_ref
    BEFORE INSERT ON treasury.shareholder_transactions
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_trg_guard_t4_gl_batch_ref();

-- ============================================================================
-- SECTION 6: SEED 7 CANONICAL TEMPLATES + FORCE RLS + GRANTS + COMMENTS
-- ============================================================================

INSERT INTO accounting.gl_posting_templates (template_code, template_name, source_module, sharia_contract_tag, auto_inject_rak)
VALUES
    ('FUNDING_WADIAH_DEPOSIT',          'Customer Wadiah Cash Deposit (RAK-aware)',            'funding',        'WADIAH_YAD_DHAMANAH', TRUE),
    ('FUNDING_WADIAH_WITHDRAWAL',       'Customer Wadiah Cash Withdrawal (RAK-aware)',         'funding',        'WADIAH_YAD_DHAMANAH', TRUE),
    ('FIN_MURABAHA_REPAYMENT_SPLIT',    'Murabaha Installment Split (Principal + Margin)',     'financing',      'MURABAHA',            TRUE),
    ('FIN_TAZIR_TO_KEBAJIKAN',          'Late Penalty Ta''zir -> Dana Kebajikan (262100)',     'financing',      'TAZIR_CHARITY',       TRUE),
    ('MUDHARABAH_PROFIT_SHARING_RATIONAL','Mudharabah Profit Split (Exact Rational Hamilton)', 'funding',        'MUDHARABAH',          TRUE),
    ('SOCIAL_WAQF_PERPETUAL_ENDOWMENT', 'Perpetual Cash Waqf Endowment -> 263100',             'social_finance', 'WAQF_MUABBAD',        TRUE),
    ('FIN_IMBT_RENTAL_WITH_GAAP_DELTA', 'IMBT Rental with EXT_AAOIFI Overlay Delta',           'financing',      'IMBT',                TRUE)
ON CONFLICT (template_code) DO NOTHING;

-- Template 1: FUNDING_WADIAH_DEPOSIT
INSERT INTO accounting.gl_posting_template_legs (
    template_code, ledger_scope, leg_group_no, leg_no, direction, account_source_type,
    fixed_gl_account_id, activity_code, context_gl_param, amount_formula_type,
    component_key, office_param_key, fund_pool_code, memo_template
)
SELECT 'FUNDING_WADIAH_DEPOSIT', 'BASE_0L', 1, 1, 'DR', 'FINANCIAL_ACTIVITY', NULL, 'CASH_AT_MAINVAULT', NULL, 'INPUT_COMPONENT', 'amount_minor', 'origin_office_code', 'DEPOSIT_POOL', 'Wadiah cash deposit'
WHERE NOT EXISTS (SELECT 1 FROM accounting.gl_posting_template_legs WHERE template_code='FUNDING_WADIAH_DEPOSIT' AND leg_no=1);

INSERT INTO accounting.gl_posting_template_legs (
    template_code, ledger_scope, leg_group_no, leg_no, direction, account_source_type,
    fixed_gl_account_id, activity_code, context_gl_param, amount_formula_type,
    component_key, office_param_key, fund_pool_code, memo_template
)
SELECT 'FUNDING_WADIAH_DEPOSIT', 'BASE_0L', 1, 2, 'CR', 'CONTEXT_GL_CODE', NULL, NULL, 'product_control_gl_code', 'INPUT_COMPONENT', 'amount_minor', 'dest_office_code', 'DEPOSIT_POOL', 'Wadiah customer liability'
WHERE NOT EXISTS (SELECT 1 FROM accounting.gl_posting_template_legs WHERE template_code='FUNDING_WADIAH_DEPOSIT' AND leg_no=2);

-- Template 2: FUNDING_WADIAH_WITHDRAWAL
INSERT INTO accounting.gl_posting_template_legs (
    template_code, ledger_scope, leg_group_no, leg_no, direction, account_source_type,
    fixed_gl_account_id, activity_code, context_gl_param, amount_formula_type,
    component_key, office_param_key, fund_pool_code, memo_template
)
SELECT 'FUNDING_WADIAH_WITHDRAWAL', 'BASE_0L', 1, 1, 'DR', 'CONTEXT_GL_CODE', NULL, NULL, 'product_control_gl_code', 'INPUT_COMPONENT', 'amount_minor', 'dest_office_code', 'DEPOSIT_POOL', 'Wadiah customer withdrawal'
WHERE NOT EXISTS (SELECT 1 FROM accounting.gl_posting_template_legs WHERE template_code='FUNDING_WADIAH_WITHDRAWAL' AND leg_no=1);

INSERT INTO accounting.gl_posting_template_legs (
    template_code, ledger_scope, leg_group_no, leg_no, direction, account_source_type,
    fixed_gl_account_id, activity_code, context_gl_param, amount_formula_type,
    component_key, office_param_key, fund_pool_code, memo_template
)
SELECT 'FUNDING_WADIAH_WITHDRAWAL', 'BASE_0L', 1, 2, 'CR', 'FINANCIAL_ACTIVITY', NULL, 'CASH_AT_MAINVAULT', NULL, 'INPUT_COMPONENT', 'amount_minor', 'origin_office_code', 'DEPOSIT_POOL', 'Cash paid out'
WHERE NOT EXISTS (SELECT 1 FROM accounting.gl_posting_template_legs WHERE template_code='FUNDING_WADIAH_WITHDRAWAL' AND leg_no=2);

-- Template 3: FIN_MURABAHA_REPAYMENT_SPLIT
INSERT INTO accounting.gl_posting_template_legs (
    template_code, ledger_scope, leg_group_no, leg_no, direction, account_source_type,
    fixed_gl_account_id, amount_formula_type, component_key, office_param_key, fund_pool_code, is_optional_if_zero, memo_template
)
SELECT 'FIN_MURABAHA_REPAYMENT_SPLIT', 'BASE_0L', 1, 1, 'DR', 'FIXED_GL', (SELECT id FROM accounting.gl_accounts WHERE gl_code='101100'), 'INPUT_COMPONENT', 'total_minor', 'origin_office_code', 'OWN_EQUITY', FALSE, 'Murabaha cash collected'
WHERE NOT EXISTS (SELECT 1 FROM accounting.gl_posting_template_legs WHERE template_code='FIN_MURABAHA_REPAYMENT_SPLIT' AND leg_no=1);

INSERT INTO accounting.gl_posting_template_legs (
    template_code, ledger_scope, leg_group_no, leg_no, direction, account_source_type,
    fixed_gl_account_id, amount_formula_type, component_key, office_param_key, fund_pool_code, is_optional_if_zero, memo_template
)
SELECT 'FIN_MURABAHA_REPAYMENT_SPLIT', 'BASE_0L', 1, 2, 'CR', 'FIXED_GL', (SELECT id FROM accounting.gl_accounts WHERE gl_code='121100'), 'INPUT_COMPONENT', 'principal_minor', 'dest_office_code', 'OWN_EQUITY', TRUE, 'Murabaha principal settled'
WHERE NOT EXISTS (SELECT 1 FROM accounting.gl_posting_template_legs WHERE template_code='FIN_MURABAHA_REPAYMENT_SPLIT' AND leg_no=2);

INSERT INTO accounting.gl_posting_template_legs (
    template_code, ledger_scope, leg_group_no, leg_no, direction, account_source_type,
    fixed_gl_account_id, amount_formula_type, component_key, office_param_key, fund_pool_code, is_optional_if_zero, memo_template
)
SELECT 'FIN_MURABAHA_REPAYMENT_SPLIT', 'BASE_0L', 1, 3, 'CR', 'FIXED_GL', (SELECT id FROM accounting.gl_accounts WHERE gl_code='511100'), 'INPUT_COMPONENT', 'margin_minor', 'dest_office_code', 'OWN_EQUITY', TRUE, 'Murabaha margin income'
WHERE NOT EXISTS (SELECT 1 FROM accounting.gl_posting_template_legs WHERE template_code='FIN_MURABAHA_REPAYMENT_SPLIT' AND leg_no=3);

-- Template 4: FIN_TAZIR_TO_KEBAJIKAN (segregated SOCIAL_FUND -> 262100!)
INSERT INTO accounting.gl_posting_template_legs (
    template_code, ledger_scope, leg_group_no, leg_no, direction, account_source_type,
    fixed_gl_account_id, amount_formula_type, component_key, office_param_key, fund_pool_code, memo_template
)
SELECT 'FIN_TAZIR_TO_KEBAJIKAN', 'BASE_0L', 1, 1, 'DR', 'FIXED_GL', (SELECT id FROM accounting.gl_accounts WHERE gl_code='101100'), 'INPUT_COMPONENT', 'tazir_minor', 'origin_office_code', 'SOCIAL_FUND', 'Ta''zir cash received for charity'
WHERE NOT EXISTS (SELECT 1 FROM accounting.gl_posting_template_legs WHERE template_code='FIN_TAZIR_TO_KEBAJIKAN' AND leg_no=1);

INSERT INTO accounting.gl_posting_template_legs (
    template_code, ledger_scope, leg_group_no, leg_no, direction, account_source_type,
    fixed_gl_account_id, amount_formula_type, component_key, office_param_key, fund_pool_code, memo_template
)
SELECT 'FIN_TAZIR_TO_KEBAJIKAN', 'BASE_0L', 1, 2, 'CR', 'FIXED_GL', (SELECT id FROM accounting.gl_accounts WHERE gl_code='262100'), 'INPUT_COMPONENT', 'tazir_minor', 'origin_office_code', 'SOCIAL_FUND', 'Dana Kebajikan (262100)'
WHERE NOT EXISTS (SELECT 1 FROM accounting.gl_posting_template_legs WHERE template_code='FIN_TAZIR_TO_KEBAJIKAN' AND leg_no=2);

-- Template 5: MUDHARABAH_PROFIT_SHARING_RATIONAL (0% inactive leg + 1/3 + 2/3 exact Hamilton!)
INSERT INTO accounting.gl_posting_template_legs (
    template_code, ledger_scope, leg_group_no, leg_no, direction, account_source_type,
    fixed_gl_account_id, amount_formula_type, component_key, ratio_num, ratio_denom,
    office_param_key, fund_pool_code, is_optional_if_zero, memo_template
)
SELECT 'MUDHARABAH_PROFIT_SHARING_RATIONAL', 'BASE_0L', 1, 1, 'DR', 'FIXED_GL', (SELECT id FROM accounting.gl_accounts WHERE gl_code='511100'), 'INPUT_COMPONENT', 'profit_pool_minor', NULL, NULL, 'origin_office_code', 'OWN_EQUITY', FALSE, 'Distributable profit pool'
WHERE NOT EXISTS (SELECT 1 FROM accounting.gl_posting_template_legs WHERE template_code='MUDHARABAH_PROFIT_SHARING_RATIONAL' AND leg_no=1);

INSERT INTO accounting.gl_posting_template_legs (
    template_code, ledger_scope, leg_group_no, leg_no, direction, account_source_type,
    fixed_gl_account_id, amount_formula_type, component_key, ratio_num, ratio_denom,
    office_param_key, fund_pool_code, is_optional_if_zero, memo_template
)
SELECT 'MUDHARABAH_PROFIT_SHARING_RATIONAL', 'BASE_0L', 1, 2, 'CR', 'FIXED_GL', (SELECT id FROM accounting.gl_accounts WHERE gl_code='211100'), 'RATIONAL_ALLOTMENT', 'profit_pool_minor', 0, 1, 'origin_office_code', 'DEPOSIT_POOL', TRUE, 'Inactive 0% leg'
WHERE NOT EXISTS (SELECT 1 FROM accounting.gl_posting_template_legs WHERE template_code='MUDHARABAH_PROFIT_SHARING_RATIONAL' AND leg_no=2);

INSERT INTO accounting.gl_posting_template_legs (
    template_code, ledger_scope, leg_group_no, leg_no, direction, account_source_type,
    fixed_gl_account_id, amount_formula_type, component_key, ratio_num, ratio_denom,
    office_param_key, fund_pool_code, is_optional_if_zero, memo_template
)
SELECT 'MUDHARABAH_PROFIT_SHARING_RATIONAL', 'BASE_0L', 1, 3, 'CR', 'FIXED_GL', (SELECT id FROM accounting.gl_accounts WHERE gl_code='311100'), 'RATIONAL_ALLOTMENT', 'profit_pool_minor', 1, 3, 'origin_office_code', 'QUASI_EQUITY_POOL', TRUE, 'Rabbul Maal 1/3 share'
WHERE NOT EXISTS (SELECT 1 FROM accounting.gl_posting_template_legs WHERE template_code='MUDHARABAH_PROFIT_SHARING_RATIONAL' AND leg_no=3);

INSERT INTO accounting.gl_posting_template_legs (
    template_code, ledger_scope, leg_group_no, leg_no, direction, account_source_type,
    fixed_gl_account_id, amount_formula_type, component_key, ratio_num, ratio_denom,
    office_param_key, fund_pool_code, is_optional_if_zero, memo_template
)
SELECT 'MUDHARABAH_PROFIT_SHARING_RATIONAL', 'BASE_0L', 1, 4, 'CR', 'FIXED_GL', (SELECT id FROM accounting.gl_accounts WHERE gl_code='431100'), 'RATIONAL_ALLOTMENT', 'profit_pool_minor', 2, 3, 'origin_office_code', 'OWN_EQUITY', TRUE, 'Mudharib 2/3 share'
WHERE NOT EXISTS (SELECT 1 FROM accounting.gl_posting_template_legs WHERE template_code='MUDHARABAH_PROFIT_SHARING_RATIONAL' AND leg_no=4);

-- Template 6: SOCIAL_WAQF_PERPETUAL_ENDOWMENT (263100)
INSERT INTO accounting.gl_posting_template_legs (
    template_code, ledger_scope, leg_group_no, leg_no, direction, account_source_type,
    fixed_gl_account_id, amount_formula_type, component_key, office_param_key, fund_pool_code, memo_template
)
SELECT 'SOCIAL_WAQF_PERPETUAL_ENDOWMENT', 'BASE_0L', 1, 1, 'DR', 'FIXED_GL', (SELECT id FROM accounting.gl_accounts WHERE gl_code='101100'), 'INPUT_COMPONENT', 'amount_minor', 'origin_office_code', 'SOCIAL_FUND', 'Cash Waqf endowment received'
WHERE NOT EXISTS (SELECT 1 FROM accounting.gl_posting_template_legs WHERE template_code='SOCIAL_WAQF_PERPETUAL_ENDOWMENT' AND leg_no=1);

INSERT INTO accounting.gl_posting_template_legs (
    template_code, ledger_scope, leg_group_no, leg_no, direction, account_source_type,
    fixed_gl_account_id, amount_formula_type, component_key, office_param_key, fund_pool_code, memo_template
)
SELECT 'SOCIAL_WAQF_PERPETUAL_ENDOWMENT', 'BASE_0L', 1, 2, 'CR', 'FIXED_GL', (SELECT id FROM accounting.gl_accounts WHERE gl_code='263100'), 'INPUT_COMPONENT', 'amount_minor', 'origin_office_code', 'SOCIAL_FUND', 'Cash Waqf perpetual corpus (263100)'
WHERE NOT EXISTS (SELECT 1 FROM accounting.gl_posting_template_legs WHERE template_code='SOCIAL_WAQF_PERPETUAL_ENDOWMENT' AND leg_no=2);

-- Template 7: FIN_IMBT_RENTAL_WITH_GAAP_DELTA (BASE_0L + EXT_AAOIFI linked overlay)
INSERT INTO accounting.gl_posting_template_legs (
    template_code, ledger_scope, leg_group_no, leg_no, direction, account_source_type,
    fixed_gl_account_id, amount_formula_type, component_key, office_param_key, fund_pool_code, memo_template
)
SELECT 'FIN_IMBT_RENTAL_WITH_GAAP_DELTA', 'BASE_0L', 1, 1, 'DR', 'FIXED_GL', (SELECT id FROM accounting.gl_accounts WHERE gl_code='101100'), 'INPUT_COMPONENT', 'rental_minor', 'origin_office_code', 'OWN_EQUITY', 'IMBT base rental cash'
WHERE NOT EXISTS (SELECT 1 FROM accounting.gl_posting_template_legs WHERE template_code='FIN_IMBT_RENTAL_WITH_GAAP_DELTA' AND ledger_scope='BASE_0L' AND leg_no=1);

INSERT INTO accounting.gl_posting_template_legs (
    template_code, ledger_scope, leg_group_no, leg_no, direction, account_source_type,
    fixed_gl_account_id, amount_formula_type, component_key, office_param_key, fund_pool_code, memo_template
)
SELECT 'FIN_IMBT_RENTAL_WITH_GAAP_DELTA', 'BASE_0L', 1, 2, 'CR', 'FIXED_GL', (SELECT id FROM accounting.gl_accounts WHERE gl_code='511100'), 'INPUT_COMPONENT', 'rental_minor', 'origin_office_code', 'OWN_EQUITY', 'IMBT base rental income'
WHERE NOT EXISTS (SELECT 1 FROM accounting.gl_posting_template_legs WHERE template_code='FIN_IMBT_RENTAL_WITH_GAAP_DELTA' AND ledger_scope='BASE_0L' AND leg_no=2);

INSERT INTO accounting.gl_posting_template_legs (
    template_code, ledger_scope, leg_group_no, leg_no, direction, account_source_type,
    fixed_gl_account_id, amount_formula_type, component_key, office_param_key, fund_pool_code, is_optional_if_zero, memo_template
)
SELECT 'FIN_IMBT_RENTAL_WITH_GAAP_DELTA', 'EXT_AAOIFI', 1, 1, 'DR', 'FIXED_GL', (SELECT id FROM accounting.gl_accounts WHERE gl_code='121200'), 'INPUT_COMPONENT', 'aaoifi_delta_minor', 'origin_office_code', 'OWN_EQUITY', TRUE, 'AAOIFI deferred profit delta DR'
WHERE NOT EXISTS (SELECT 1 FROM accounting.gl_posting_template_legs WHERE template_code='FIN_IMBT_RENTAL_WITH_GAAP_DELTA' AND ledger_scope='EXT_AAOIFI' AND leg_no=1);

INSERT INTO accounting.gl_posting_template_legs (
    template_code, ledger_scope, leg_group_no, leg_no, direction, account_source_type,
    fixed_gl_account_id, amount_formula_type, component_key, office_param_key, fund_pool_code, is_optional_if_zero, memo_template
)
SELECT 'FIN_IMBT_RENTAL_WITH_GAAP_DELTA', 'EXT_AAOIFI', 1, 2, 'CR', 'FIXED_GL', (SELECT id FROM accounting.gl_accounts WHERE gl_code='511100'), 'INPUT_COMPONENT', 'aaoifi_delta_minor', 'origin_office_code', 'OWN_EQUITY', TRUE, 'AAOIFI profit delta CR'
WHERE NOT EXISTS (SELECT 1 FROM accounting.gl_posting_template_legs WHERE template_code='FIN_IMBT_RENTAL_WITH_GAAP_DELTA' AND ledger_scope='EXT_AAOIFI' AND leg_no=2);

-- FORCE RLS + Policies on all 5 new `accounting` tables
DO $$
DECLARE
    v_tbl TEXT;
BEGIN
    FOREACH v_tbl IN ARRAY ARRAY[
        'gl_posting_templates', 'gl_posting_template_legs',
        'gl_account_volumes', 'gl_inflight_holds', 'gl_inflight_hold_events'
    ] LOOP
        EXECUTE format('ALTER TABLE accounting.%I ENABLE ROW LEVEL SECURITY', v_tbl);
        EXECUTE format('ALTER TABLE accounting.%I FORCE ROW LEVEL SECURITY', v_tbl);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON accounting.%I', v_tbl);
        EXECUTE format('CREATE POLICY backend_full_access ON accounting.%I FOR ALL TO postgres, service_role USING (true) WITH CHECK (true)', v_tbl);
        EXECUTE format('REVOKE ALL ON accounting.%I FROM PUBLIC, anon, authenticated, dba_maint_group', v_tbl);
        EXECUTE format('GRANT SELECT ON accounting.%I TO app_core_runtime', v_tbl);
        EXECUTE format('GRANT ALL ON accounting.%I TO postgres, service_role', v_tbl);
    END LOOP;
END;
$$;

-- Office-scoped RLS for `app_core_runtime` on `gl_account_volumes` & `gl_inflight_holds`
DROP POLICY IF EXISTS p_gl_tpl_read ON accounting.gl_posting_templates;
CREATE POLICY p_gl_tpl_read ON accounting.gl_posting_templates
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING ((SELECT security_iam.fn_current_actor_is_active()));

DROP POLICY IF EXISTS p_gl_tpl_leg_read ON accounting.gl_posting_template_legs;
CREATE POLICY p_gl_tpl_leg_read ON accounting.gl_posting_template_legs
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING ((SELECT security_iam.fn_current_actor_is_active()));

DROP POLICY IF EXISTS p_gl_vol_select ON accounting.gl_account_volumes;
CREATE POLICY p_gl_vol_select ON accounting.gl_account_volumes
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING (
        (SELECT security_iam.fn_current_actor_is_active())
        AND NOT (SELECT security_iam.fn_actor_denied_office(office_code))
        AND EXISTS (
            SELECT 1
            FROM security_iam.user_role_assignments ura
            JOIN security_iam.roles r ON r.role_code = ura.role_code
            JOIN ref_data.offices ou  ON ou.office_code = ura.scoped_office_code
            WHERE ura.user_id = (SELECT security_iam.current_actor_id())
              AND ura.role_code = (SELECT security_iam.current_active_role())
              AND ura.status = 'ACTIVE' AND now() <@ ura.valid_period
              AND (
                  r.default_scope = 'INSTITUTION_WIDE'
                  OR (r.default_scope = 'SUBTREE'      AND home_org_path <@ ou.org_path)
                  OR (r.default_scope = 'EXACT_OFFICE' AND home_org_path =  ou.org_path)
              )
        )
    );

DROP POLICY IF EXISTS p_gl_hold_select ON accounting.gl_inflight_holds;
CREATE POLICY p_gl_hold_select ON accounting.gl_inflight_holds
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING (
        (SELECT security_iam.fn_current_actor_is_active())
        AND NOT (SELECT security_iam.fn_actor_denied_office(office_code))
        AND EXISTS (
            SELECT 1
            FROM security_iam.user_role_assignments ura
            JOIN security_iam.roles r ON r.role_code = ura.role_code
            JOIN ref_data.offices ou  ON ou.office_code = ura.scoped_office_code
            WHERE ura.user_id = (SELECT security_iam.current_actor_id())
              AND ura.role_code = (SELECT security_iam.current_active_role())
              AND ura.status = 'ACTIVE' AND now() <@ ura.valid_period
              AND (
                  r.default_scope = 'INSTITUTION_WIDE'
                  OR (r.default_scope = 'SUBTREE'      AND home_org_path <@ ou.org_path)
                  OR (r.default_scope = 'EXACT_OFFICE' AND home_org_path =  ou.org_path)
              )
        )
    );

DROP POLICY IF EXISTS p_gl_hold_evt_select ON accounting.gl_inflight_hold_events;
CREATE POLICY p_gl_hold_evt_select ON accounting.gl_inflight_hold_events
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING (EXISTS (SELECT 1 FROM accounting.gl_inflight_holds h WHERE h.hold_id = gl_inflight_hold_events.hold_id));

-- Function execution privileges (strict least-privilege!)
REVOKE ALL ON FUNCTION accounting.fn_allocate_rational_hamilton(BIGINT, JSONB) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION accounting.fn_allocate_rational_hamilton(BIGINT, JSONB) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION accounting.fn_compile_template_legs(TEXT, TEXT, TEXT, TEXT, TEXT, JSONB, JSONB, BOOLEAN, TEXT) FROM PUBLIC, anon, authenticated, app_core_runtime, dba_maint_group;
GRANT EXECUTE ON FUNCTION accounting.fn_compile_template_legs(TEXT, TEXT, TEXT, TEXT, TEXT, JSONB, JSONB, BOOLEAN, TEXT) TO service_role, postgres;

REVOKE ALL ON FUNCTION accounting.fn_post_from_template(TEXT, TEXT, TEXT, TEXT, JSONB, JSONB, DATE, DATE, TEXT, TEXT, TEXT, TEXT, TEXT, TIMESTAMPTZ) FROM PUBLIC, anon, authenticated, app_core_runtime, dba_maint_group;
GRANT EXECUTE ON FUNCTION accounting.fn_post_from_template(TEXT, TEXT, TEXT, TEXT, JSONB, JSONB, DATE, DATE, TEXT, TEXT, TEXT, TEXT, TEXT, TIMESTAMPTZ) TO service_role, postgres;

REVOKE ALL ON FUNCTION accounting.fn_reverse_gl_batch(BIGINT, TEXT, TEXT, TEXT, TEXT, BOOLEAN) FROM PUBLIC, anon, authenticated, app_core_runtime, dba_maint_group;
GRANT EXECUTE ON FUNCTION accounting.fn_reverse_gl_batch(BIGINT, TEXT, TEXT, TEXT, TEXT, BOOLEAN) TO service_role, postgres;

REVOKE ALL ON FUNCTION accounting.fn_place_inflight_hold(TEXT, TEXT, TEXT, TEXT, BIGINT, JSONB, TEXT, TIMESTAMPTZ, TEXT, JSONB, TEXT, UUID, UUID) FROM PUBLIC, anon, authenticated, app_core_runtime, dba_maint_group;
GRANT EXECUTE ON FUNCTION accounting.fn_place_inflight_hold(TEXT, TEXT, TEXT, TEXT, BIGINT, JSONB, TEXT, TIMESTAMPTZ, TEXT, JSONB, TEXT, UUID, UUID) TO service_role, postgres;

REVOKE ALL ON FUNCTION accounting.fn_commit_inflight_hold(UUID, BIGINT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated, app_core_runtime, dba_maint_group;
GRANT EXECUTE ON FUNCTION accounting.fn_commit_inflight_hold(UUID, BIGINT, TEXT, TEXT, TEXT) TO service_role, postgres;

REVOKE ALL ON FUNCTION accounting.fn_void_inflight_hold(UUID, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated, app_core_runtime, dba_maint_group;
GRANT EXECUTE ON FUNCTION accounting.fn_void_inflight_hold(UUID, TEXT, TEXT, TEXT) TO service_role, postgres;

REVOKE ALL ON FUNCTION accounting.fn_expire_inflight_holds(TIMESTAMPTZ, INT) FROM PUBLIC, anon, authenticated, app_core_runtime, dba_maint_group;
GRANT EXECUTE ON FUNCTION accounting.fn_expire_inflight_holds(TIMESTAMPTZ, INT) TO service_role, postgres;

-- Documentation comments for all 5 new tables
COMMENT ON TABLE accounting.gl_posting_templates IS 'Declarative data-driven GL posting rule headers (Formance/Numscript-inspired, zero hardcoded Java processors).';
COMMENT ON TABLE accounting.gl_posting_template_legs IS 'Symbolic multi-leg posting rules supporting FIXED_GL, FINANCIAL_ACTIVITY, CONTEXT_GL_CODE, exact rational Hamilton splits, and auto Hub-and-Spoke RAK clearing.';
COMMENT ON TABLE accounting.gl_account_volumes IS 'O(1) synchronous monotonic DR/CR and inflight reservation counters per (ledger, office, GL account, currency, fund pool).';
COMMENT ON TABLE accounting.gl_inflight_holds IS 'Multi-leg pre-authorization/encumbrance holds (Blnk-inspired, zero mutable DRAFT rows in gl_journal_lines; fresh business_date on commit).';
COMMENT ON TABLE accounting.gl_inflight_hold_events IS 'Strictly append-only lifecycle audit log for gl_inflight_holds (PLACE, PARTIAL_COMMIT, FINAL_COMMIT, VOID, EXPIRE).';

COMMIT;
