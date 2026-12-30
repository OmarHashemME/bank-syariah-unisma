-- ============================================================================
-- SLICE 020b: WAVE 2A-2 (`020`) RED-TEAM DOUBLE-SEAL CLOSURE
-- Closes ALL 15 verified findings from Carbon Red-Team Audit `dcb9e7a3`
--   (`5 P0 + 5 P1 + 4 P2 + 1 P3` -> targeting `SEALED`):
--   - ZERO new tables (`266` base tables unchanged, `platform_ops = 16`, `reporting = 0` new)
--   - `missing_rls = 0` (`266 / 266` FORCE RLS)
--   - `0` illegal upward FKs from `accounting`
--   - Account `262100` is ALWAYS `صندوق الأموال الخيرية (Dana Kebajikan)`
--   - Zero external open-source attribution names in SQL comments
-- ============================================================================

BEGIN;
SET LOCAL search_path = accounting, ref_data, market_intel, security_iam, reporting, extensions, public, pg_catalog;

-- ============================================================================
-- SECTION 1: [P0-01] FATWA DSN-MUI 123/2018 FX LAUNDERING FIREWALL
--   Replace `LIKE '8%'` with explicit domestic RAK codes ONLY so commercial
--   FX clearing accounts (`831100`, `831200`) can NEVER mix with `SOCIAL_BAITUL_MAAL`.
-- ============================================================================

CREATE OR REPLACE FUNCTION accounting.fn_assert_gl_batch_balanced()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = accounting, extensions, pg_catalog
AS $$
DECLARE
    v_line_count  INT;
    v_imbalanced  RECORD;
    v_has_social  BOOLEAN;
    v_bad_social  RECORD;
    v_obs_imbal   RECORD;
BEGIN
    SELECT COUNT(*) INTO v_line_count
    FROM accounting.gl_journal_lines
    WHERE batch_id = NEW.batch_id;

    IF v_line_count < 2 THEN
        RAISE EXCEPTION 'DOUBLE_ENTRY_VIOLATION: batch_id % requires at least 2 journal lines (found %).',
            NEW.batch_id, v_line_count;
    END IF;

    -- 1. Zero-sum per (office_code, currency_code) -> enforces Hub-and-Spoke RAK automatically
    SELECT office_code, currency_code,
           SUM(amount_minor)     AS net_orig,
           SUM(lcy_amount_minor) AS net_lcy
    INTO v_imbalanced
    FROM accounting.gl_journal_lines
    WHERE batch_id = NEW.batch_id
    GROUP BY office_code, currency_code
    HAVING SUM(amount_minor) <> 0 OR SUM(lcy_amount_minor) <> 0
    LIMIT 1;

    IF FOUND THEN
        RAISE EXCEPTION 'DOUBLE_ENTRY_VIOLATION: batch_id % unbalanced for office % currency % (net_orig=%, net_lcy=%).',
            NEW.batch_id, v_imbalanced.office_code, v_imbalanced.currency_code,
            v_imbalanced.net_orig, v_imbalanced.net_lcy;
    END IF;

    -- 2. Fatwa DSN-MUI 123/2018 STRICT SETTLEMENT WHITELIST:
    --    [P0-01] Domestic RAK codes ONLY ('811100','811200','821100','821200');
    --    commercial T24 FX clearing accounts ('831100','831200') STRICTLY EXCLUDED.
    SELECT BOOL_OR(a.fund_class = 'SOCIAL_BAITUL_MAAL')
    INTO v_has_social
    FROM accounting.gl_journal_lines l
    JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
    WHERE l.batch_id = NEW.batch_id;

    IF COALESCE(v_has_social, FALSE) THEN
        SELECT a.gl_code, a.account_class, a.fund_class, l.amount_minor
        INTO v_bad_social
        FROM accounting.gl_journal_lines l
        JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
        WHERE l.batch_id = NEW.batch_id
          AND a.fund_class <> 'SOCIAL_BAITUL_MAAL'
          AND NOT (
              a.gl_code IN (
                  '101100', '101200', '102100', '103100', '157100', '294100',
                  '211100', '211200', '211300', '211400', '213100',
                  '811100', '811200', '821100', '821200'
              )
              OR (a.gl_code = '252100' AND l.amount_minor > 0)
          )
        LIMIT 1;

        IF FOUND THEN
            RAISE EXCEPTION 'SHARIA_FUND_COMMINGLING_VIOLATION: batch_id % mixes SOCIAL_BAITUL_MAAL with non-whitelisted account % (class=%, fund_class=%, amt=%). Violates Fatwa DSN-MUI 123/2018.',
                NEW.batch_id, v_bad_social.gl_code, v_bad_social.account_class, v_bad_social.fund_class, v_bad_social.amount_minor;
        END IF;
    END IF;

    -- 3. POJK 17/2024 Pasal 17 Off-Balance-Sheet Isolation: OFF_BS_ADMIN (9xxx) self-balances independently
    SELECT l.office_code, l.currency_code,
           SUM(l.amount_minor)     AS net_orig,
           SUM(l.lcy_amount_minor) AS net_lcy
    INTO v_obs_imbal
    FROM accounting.gl_journal_lines l
    JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
    WHERE l.batch_id = NEW.batch_id
      AND a.fund_class = 'OFF_BS_ADMIN'
    GROUP BY l.office_code, l.currency_code
    HAVING SUM(l.amount_minor) <> 0 OR SUM(l.lcy_amount_minor) <> 0
    LIMIT 1;

    IF FOUND THEN
        RAISE EXCEPTION 'OBS_MEMO_ISOLATION_VIOLATION: batch_id % OFF_BS_ADMIN legs do not self-balance for office % currency % (net_orig=%, net_lcy=%).',
            NEW.batch_id, v_obs_imbal.office_code, v_obs_imbal.currency_code,
            v_obs_imbal.net_orig, v_obs_imbal.net_lcy;
    END IF;

    RETURN NULL;
END;
$$;

-- ============================================================================
-- SECTION 2: [P0-02 + P1-05] `INAU -> POSTED` LOCK/LIFECYCLE GATE
--            + `btrim()` 4-EYES WHITESPACE SELF-APPROVAL CLOSURE
-- ============================================================================

ALTER TABLE accounting.gl_module_period_locks
    DROP CONSTRAINT IF EXISTS chk_mpl_override_4eyes;
ALTER TABLE accounting.gl_module_period_locks
    ADD CONSTRAINT chk_mpl_override_4eyes
    CHECK (override_checker_id IS NULL OR btrim(override_checker_id) <> btrim(override_maker_id));

ALTER TABLE accounting.gl_valuation_snapshots
    DROP CONSTRAINT IF EXISTS chk_val_snap_4eyes;
ALTER TABLE accounting.gl_valuation_snapshots
    ADD CONSTRAINT chk_val_snap_4eyes
    CHECK (btrim(checker_id) <> btrim(maker_id));

CREATE OR REPLACE FUNCTION accounting.fn_guard_module_period_lock()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, ref_data, pg_catalog
AS $$
BEGIN
    SELECT o.org_path INTO NEW.home_org_path
    FROM ref_data.offices o
    WHERE o.office_code = NEW.office_code;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', NEW.office_code;
    END IF;

    NEW.locked_by := btrim(NEW.locked_by);
    IF NEW.override_ticket_ref IS NOT NULL THEN
        NEW.override_ticket_ref := btrim(NEW.override_ticket_ref);
    END IF;
    IF NEW.override_maker_id IS NOT NULL THEN
        NEW.override_maker_id := btrim(NEW.override_maker_id);
    END IF;
    IF NEW.override_checker_id IS NOT NULL THEN
        NEW.override_checker_id := btrim(NEW.override_checker_id);
    END IF;
    IF NEW.override_reason IS NOT NULL THEN
        NEW.override_reason := btrim(NEW.override_reason);
    END IF;

    IF NEW.override_ticket_ref IS NOT NULL THEN
        IF NEW.override_checker_id = NEW.override_maker_id THEN
            RAISE EXCEPTION 'OVERRIDE_4EYES_REQUIRED: override_maker_id and override_checker_id must be distinct after trimming.'
                USING ERRCODE = '23514';
        END IF;
        IF TG_OP = 'INSERT'
           OR NEW.override_ticket_ref IS DISTINCT FROM OLD.override_ticket_ref
           OR NEW.override_expires_at IS DISTINCT FROM OLD.override_expires_at THEN
            IF NEW.override_expires_at <= clock_timestamp() THEN
                RAISE EXCEPTION 'OVERRIDE_ALREADY_EXPIRED: override_expires_at (%) must be in the future.', NEW.override_expires_at;
            END IF;
            IF NEW.override_expires_at > clock_timestamp() + interval '72 hours' THEN
                RAISE EXCEPTION 'OVERRIDE_TTL_TOO_LONG: module period override ticket % cannot exceed 72 hours.', NEW.override_ticket_ref;
            END IF;
        END IF;
    END IF;

    NEW.updated_at := clock_timestamp();
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION accounting.fn_validate_gl_line_insert()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, extensions, pg_catalog
AS $$
DECLARE
    v_acc    RECORD;
    v_batch  RECORD;
    v_closed DATE;
    v_mpl    RECORD;
BEGIN
    SELECT batch_id, ledger_code, posting_date, source_module, is_manual, status
    INTO v_batch
    FROM accounting.gl_journal_batches
    WHERE batch_id = NEW.batch_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'BATCH_NOT_FOUND: batch_id % does not exist.', NEW.batch_id;
    END IF;
    IF v_batch.status = 'REVERSED' THEN
        RAISE EXCEPTION 'BATCH_REVERSED: cannot add lines to reversed batch_id %.', NEW.batch_id;
    END IF;

    SELECT gl_code, account_class, fund_class, account_usage, disabled,
           manual_entries_allowed, delta_capable, requires_juristic_triple_entry,
           opened_date, closed_date, allowed_currencies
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
    IF v_acc.opened_date IS NOT NULL AND v_batch.posting_date < v_acc.opened_date THEN
        RAISE EXCEPTION 'ACCOUNT_NOT_YET_OPEN: account % opened on %, cannot post on %.',
            v_acc.gl_code, v_acc.opened_date, v_batch.posting_date;
    END IF;
    IF v_acc.closed_date IS NOT NULL AND v_batch.posting_date > v_acc.closed_date THEN
        RAISE EXCEPTION 'ACCOUNT_CLOSED: account % closed on %, cannot post on %.',
            v_acc.gl_code, v_acc.closed_date, v_batch.posting_date;
    END IF;
    IF v_acc.allowed_currencies IS NOT NULL
       AND array_length(v_acc.allowed_currencies, 1) > 0
       AND NOT (NEW.currency_code = ANY (v_acc.allowed_currencies)) THEN
        RAISE EXCEPTION 'ACCOUNT_CURRENCY_NOT_ALLOWED: account % does not permit currency % (allowed=%).',
            v_acc.gl_code, NEW.currency_code, v_acc.allowed_currencies;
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

    -- Gate 1 (SUPREME): Hard `gl_closures`
    SELECT MAX(closing_date) INTO v_closed
    FROM accounting.gl_closures
    WHERE office_code = NEW.office_code;

    IF v_closed IS NOT NULL AND v_batch.posting_date <= v_closed THEN
        RAISE EXCEPTION 'ACCOUNTING_CLOSED: cannot post on % for office % (closed through %).',
            v_batch.posting_date, NEW.office_code, v_closed;
    END IF;

    -- Gate 2 (SUBORDINATE): Module-scoped period locks with trimmed 4-eyes expiring override
    SELECT m.* INTO v_mpl
    FROM accounting.gl_module_period_locks m
    WHERE m.office_code = NEW.office_code
      AND m.is_active = TRUE
      AND m.source_module IN (v_batch.source_module, 'ALL')
      AND v_batch.posting_date <= m.locked_through_date
      AND NOT (
          m.override_ticket_ref IS NOT NULL
          AND m.override_checker_id IS NOT NULL
          AND btrim(m.override_checker_id) <> btrim(m.override_maker_id)
          AND m.override_expires_at > clock_timestamp()
          AND (m.override_allow_from_date IS NULL OR v_batch.posting_date >= m.override_allow_from_date)
      )
    LIMIT 1;

    IF FOUND THEN
        RAISE EXCEPTION 'MODULE_PERIOD_LOCKED: module % locked through % for office % (lock_module=%, reason=%).',
            v_batch.source_module, v_mpl.locked_through_date, NEW.office_code,
            v_mpl.source_module, v_mpl.lock_reason;
    END IF;

    RETURN NEW;
END;
$$;

-- [P0-02] Upgrade `accounting.fn_guard_gl_batch_mutation()` so `INAU -> POSTED`
-- re-validates account lifecycle (`opened_date`, `closed_date`, `allowed_currencies`)
-- and active `gl_module_period_locks` across all batch lines.
CREATE OR REPLACE FUNCTION accounting.fn_guard_gl_batch_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, extensions, pg_catalog
AS $$
DECLARE
    v_closed_office RECORD;
    v_disabled_acc  TEXT;
    v_bad_open      RECORD;
    v_bad_close     RECORD;
    v_bad_ccy       RECORD;
    v_mpl           RECORD;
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
        -- Gate 1 (SUPREME): Hard `gl_closures`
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

        -- Gate 2: Disabled account check
        SELECT a.gl_code INTO v_disabled_acc
        FROM accounting.gl_journal_lines l
        JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
        WHERE l.batch_id = NEW.batch_id AND a.disabled = TRUE
        LIMIT 1;

        IF FOUND THEN
            RAISE EXCEPTION 'GL_ACCOUNT_DISABLED: cannot post INAU batch_id=% referencing disabled account %.',
                NEW.batch_id, v_disabled_acc;
        END IF;

        -- Gate 3 [P0-02]: Account opened_date / closed_date / allowed_currencies
        SELECT a.gl_code, a.opened_date INTO v_bad_open
        FROM accounting.gl_journal_lines l
        JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
        WHERE l.batch_id = NEW.batch_id
          AND a.opened_date IS NOT NULL
          AND NEW.posting_date < a.opened_date
        LIMIT 1;
        IF FOUND THEN
            RAISE EXCEPTION 'ACCOUNT_NOT_YET_OPEN: cannot post INAU batch_id=% on %; account % opens on %.',
                NEW.batch_id, NEW.posting_date, v_bad_open.gl_code, v_bad_open.opened_date;
        END IF;

        SELECT a.gl_code, a.closed_date INTO v_bad_close
        FROM accounting.gl_journal_lines l
        JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
        WHERE l.batch_id = NEW.batch_id
          AND a.closed_date IS NOT NULL
          AND NEW.posting_date > a.closed_date
        LIMIT 1;
        IF FOUND THEN
            RAISE EXCEPTION 'ACCOUNT_CLOSED: cannot post INAU batch_id=% on %; account % closed on %.',
                NEW.batch_id, NEW.posting_date, v_bad_close.gl_code, v_bad_close.closed_date;
        END IF;

        SELECT a.gl_code, l.currency_code, a.allowed_currencies INTO v_bad_ccy
        FROM accounting.gl_journal_lines l
        JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
        WHERE l.batch_id = NEW.batch_id
          AND a.allowed_currencies IS NOT NULL
          AND array_length(a.allowed_currencies, 1) > 0
          AND NOT (l.currency_code = ANY (a.allowed_currencies))
        LIMIT 1;
        IF FOUND THEN
            RAISE EXCEPTION 'ACCOUNT_CURRENCY_NOT_ALLOWED: cannot post INAU batch_id=%; account % does not allow % (allowed=%).',
                NEW.batch_id, v_bad_ccy.gl_code, v_bad_ccy.currency_code, v_bad_ccy.allowed_currencies;
        END IF;

        -- Gate 4 [P0-02 + P1-05]: Module-scoped period locks (with trimmed 4-eyes expiring override)
        SELECT l.office_code, m.source_module, m.locked_through_date, m.lock_reason
        INTO v_mpl
        FROM accounting.gl_journal_lines l
        JOIN accounting.gl_module_period_locks m
          ON m.office_code = l.office_code
         AND m.is_active = TRUE
         AND m.source_module IN (NEW.source_module, 'ALL')
         AND NEW.posting_date <= m.locked_through_date
         AND NOT (
             m.override_ticket_ref IS NOT NULL
             AND m.override_checker_id IS NOT NULL
             AND btrim(m.override_checker_id) <> btrim(m.override_maker_id)
             AND m.override_expires_at > clock_timestamp()
             AND (m.override_allow_from_date IS NULL OR NEW.posting_date >= m.override_allow_from_date)
         )
        WHERE l.batch_id = NEW.batch_id
        LIMIT 1;
        IF FOUND THEN
            RAISE EXCEPTION 'MODULE_PERIOD_LOCKED: cannot post INAU batch_id=% module % locked through % for office % (lock_module=%, reason=%).',
                NEW.batch_id, NEW.source_module, v_mpl.locked_through_date, v_mpl.office_code,
                v_mpl.source_module, v_mpl.lock_reason;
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

-- ============================================================================
-- SECTION 3: [P0-03 + P1-03 + P1-04 + P2-04b] COST-BASIS INVENTORY ENGINE
-- ============================================================================

ALTER TABLE accounting.gl_inventory_lot_movements
    ADD COLUMN IF NOT EXISTS reverses_movement_id UUID REFERENCES accounting.gl_inventory_lot_movements(movement_id);

CREATE UNIQUE INDEX IF NOT EXISTS uq_inv_lot_mov_single_reversal
    ON accounting.gl_inventory_lot_movements (reverses_movement_id)
    WHERE reverses_movement_id IS NOT NULL;

ALTER TABLE accounting.gl_inventory_lot_movements
    DROP CONSTRAINT IF EXISTS gl_inventory_lot_movements_cost_basis_delta_minor_check;
ALTER TABLE accounting.gl_inventory_lot_movements
    DROP CONSTRAINT IF EXISTS chk_inv_lot_mov_cost_dir;
ALTER TABLE accounting.gl_inventory_lot_movements
    ADD CONSTRAINT chk_inv_lot_mov_cost_dir CHECK (
        (movement_type = 'ACQUIRE' AND cost_basis_delta_minor > 0)
        OR (movement_type IN ('REDUCE_SALE', 'REDUCE_IMPAIRMENT', 'REVERSAL_CANCEL') AND cost_basis_delta_minor <= 0)
        OR (movement_type = 'REVERSAL_RESTORE' AND cost_basis_delta_minor >= 0)
    );

-- Block direct SQL INSERT, UPDATE, and DELETE on `gl_inventory_lot_movements`
CREATE OR REPLACE FUNCTION accounting.fn_block_inv_lot_movement_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, pg_catalog
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF COALESCE(current_setting('bss.inv_lot_internal_write', true), '0') <> '1' THEN
            RAISE EXCEPTION 'INV_LOT_MOV_DIRECT_INSERT_FORBIDDEN: insert inventory lot movements exclusively via accounting.fn_book_inventory_lot_movement() or accounting.fn_reverse_gl_batch().';
        END IF;
        RETURN NEW;
    END IF;
    RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: gl_inventory_lot_movements is immutable (% on movement_id=% forbidden).',
        TG_OP, OLD.movement_id;
END;
$$;

DROP TRIGGER IF EXISTS trg_inv_lot_mov_immutable ON accounting.gl_inventory_lot_movements;
CREATE TRIGGER trg_inv_lot_mov_immutable
    BEFORE INSERT OR UPDATE OR DELETE ON accounting.gl_inventory_lot_movements
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_block_inv_lot_movement_mutation();

-- Rewrite `fn_book_inventory_lot_movement`:
--   - Zero TOCTOU short-selling (FOR UPDATE before availability check + post-loop `v_rem_qty > 0`)
--   - O(N log N) `accounting.fn_allocate_rational_hamilton` proceeds allocation (zero `WHILE v_deficit` loop!)
--   - Strict `(unit_code, qty_scale_exponent, currency_code)` matching on WAC augment & all REDUCE_*
--   - Strict idempotent replay parameter verification & `(p_batch_id, p_line_id)` coherence
CREATE OR REPLACE FUNCTION accounting.fn_book_inventory_lot_movement(
    p_ledger_code      TEXT,
    p_office_code      TEXT,
    p_gl_account_code  TEXT,
    p_asset_class_code TEXT,
    p_currency_code    TEXT,
    p_unit_code        TEXT,
    p_qty_scale_exp    SMALLINT,
    p_movement_type    TEXT,
    p_movement_date    DATE,
    p_qty_minor        BIGINT,
    p_total_cost_minor BIGINT,
    p_proceeds_minor   BIGINT,
    p_lot_ref_code     TEXT,
    p_batch_id         BIGINT,
    p_line_id          BIGINT,
    p_idempotency_key  TEXT,
    p_maker_id         TEXT,
    p_memo             TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = accounting, ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_acc          RECORD;
    v_lot          RECORD;
    v_lot_ref      TEXT;
    v_rem_qty      BIGINT;
    v_take         BIGINT;
    v_cost_rel     BIGINT;
    v_new_qty      BIGINT;
    v_new_cost     BIGINT;
    v_new_status   TEXT;
    v_alloc_rows   JSONB := '[]'::jsonb;
    v_lots_arr     UUID[] := ARRAY[]::UUID[];
    v_qtys_arr     BIGINT[] := ARRAY[]::BIGINT[];
    v_costs_arr    BIGINT[] := ARRAY[]::BIGINT[];
    v_afterq_arr   BIGINT[] := ARRAY[]::BIGINT[];
    v_afterc_arr   BIGINT[] := ARRAY[]::BIGINT[];
    v_procs_arr    BIGINT[] := ARRAY[]::BIGINT[];
    v_ham_legs     JSONB := '[]'::jsonb;
    v_i            INT;
    v_n            INT;
    v_pnl          BIGINT;
    v_tot_cost_rel BIGINT := 0;
    v_rep          RECORD;
BEGIN
    IF p_movement_type NOT IN ('ACQUIRE', 'REDUCE_SALE', 'REDUCE_IMPAIRMENT') THEN
        RAISE EXCEPTION 'INVALID_MOVEMENT_TYPE: % (expected ACQUIRE, REDUCE_SALE, or REDUCE_IMPAIRMENT).', p_movement_type;
    END IF;
    IF p_qty_minor IS NULL OR p_qty_minor <= 0 THEN
        RAISE EXCEPTION 'INVALID_QTY: p_qty_minor must be > 0 (got %).', p_qty_minor;
    END IF;
    IF NULLIF(btrim(p_idempotency_key), '') IS NULL OR NULLIF(btrim(p_maker_id), '') IS NULL THEN
        RAISE EXCEPTION 'MISSING_AUDIT_FIELDS: idempotency_key and maker_id are required.';
    END IF;

    -- [P2-04b] Batch / line coherence
    IF p_line_id IS NOT NULL THEN
        IF p_batch_id IS NULL THEN
            RAISE EXCEPTION 'BATCH_LINE_MISMATCH: p_line_id % requires non-null p_batch_id.', p_line_id;
        END IF;
        IF NOT EXISTS (SELECT 1 FROM accounting.gl_journal_lines WHERE line_id = p_line_id AND batch_id = p_batch_id) THEN
            RAISE EXCEPTION 'BATCH_LINE_MISMATCH: line_id % does not belong to batch_id %.', p_line_id, p_batch_id;
        END IF;
    ELSIF p_batch_id IS NOT NULL THEN
        IF NOT EXISTS (SELECT 1 FROM accounting.gl_journal_batches WHERE batch_id = p_batch_id) THEN
            RAISE EXCEPTION 'BATCH_NOT_FOUND: batch_id % does not exist.', p_batch_id;
        END IF;
    END IF;

    SELECT id, gl_code, cost_booking_method INTO v_acc
    FROM accounting.gl_accounts
    WHERE gl_code = p_gl_account_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'GL_ACCOUNT_NOT_FOUND: %', p_gl_account_code;
    END IF;
    IF v_acc.cost_booking_method = 'NONE' THEN
        RAISE EXCEPTION 'COST_LOT_METHOD_DISABLED: account % does not track cost-basis lots.', p_gl_account_code;
    END IF;

    -- [P2-04b] Parameter-verified idempotent replay
    IF EXISTS (SELECT 1 FROM accounting.gl_inventory_lot_movements WHERE idempotency_key = p_idempotency_key) THEN
        SELECT
            MIN(m.movement_type)      AS mv_type,
            MIN(l.ledger_code)        AS ledger_code,
            MIN(l.office_code)        AS office_code,
            MIN(l.gl_account_id)      AS gl_account_id,
            MIN(l.asset_class_code)   AS asset_class_code,
            MIN(l.currency_code)      AS currency_code,
            MIN(l.unit_code)          AS unit_code,
            MIN(l.qty_scale_exponent) AS qty_scale_exponent,
            ABS(SUM(m.qty_delta_minor))::bigint AS tot_qty
        INTO v_rep
        FROM accounting.gl_inventory_lot_movements m
        JOIN accounting.gl_inventory_cost_lots l ON l.lot_id = m.lot_id
        WHERE m.idempotency_key = p_idempotency_key;

        IF v_rep.mv_type <> p_movement_type
           OR v_rep.ledger_code <> p_ledger_code
           OR v_rep.office_code <> p_office_code
           OR v_rep.gl_account_id <> v_acc.id
           OR v_rep.asset_class_code <> p_asset_class_code
           OR v_rep.currency_code <> p_currency_code
           OR v_rep.unit_code <> p_unit_code
           OR v_rep.qty_scale_exponent <> p_qty_scale_exp
           OR v_rep.tot_qty <> p_qty_minor THEN
            RAISE EXCEPTION 'IDEMPOTENCY_CONFLICT: idempotency_key % already used with different movement parameters.', p_idempotency_key;
        END IF;

        SELECT jsonb_build_object(
            'idempotent_replay', TRUE,
            'movements', jsonb_agg(jsonb_build_object(
                'lot_id', m.lot_id,
                'movement_type', m.movement_type,
                'qty_delta_minor', m.qty_delta_minor,
                'cost_basis_delta_minor', m.cost_basis_delta_minor,
                'proceeds_minor', m.proceeds_minor,
                'realized_pnl_minor', m.realized_pnl_minor
            ) ORDER BY m.created_at, m.lot_id)
        )
        INTO v_alloc_rows
        FROM accounting.gl_inventory_lot_movements m
        WHERE m.idempotency_key = p_idempotency_key;
        RETURN v_alloc_rows;
    END IF;

    IF v_acc.cost_booking_method = 'SPECIFIC_ID' AND NULLIF(btrim(p_lot_ref_code), '') IS NULL THEN
        RAISE EXCEPTION 'SPECIFIC_ID_REQUIRES_LOT_REF: account % requires explicit p_lot_ref_code.', p_gl_account_code;
    END IF;

    PERFORM set_config('bss.inv_lot_internal_write', '1', true);

    IF p_movement_type = 'ACQUIRE' THEN
        IF p_total_cost_minor IS NULL OR p_total_cost_minor <= 0 THEN
            PERFORM set_config('bss.inv_lot_internal_write', '0', true);
            RAISE EXCEPTION 'INVALID_COST: ACQUIRE requires p_total_cost_minor > 0.';
        END IF;

        IF v_acc.cost_booking_method = 'WEIGHTED_AVERAGE' THEN
            v_lot_ref := COALESCE(NULLIF(btrim(p_lot_ref_code), ''), 'WAC_POOL::' || p_asset_class_code || '::' || p_currency_code);
        ELSE
            v_lot_ref := COALESCE(NULLIF(btrim(p_lot_ref_code), ''), 'LOT::' || p_idempotency_key);
        END IF;

        IF p_batch_id IS NOT NULL AND EXISTS (
            SELECT 1
            FROM accounting.gl_inventory_lot_movements m
            JOIN accounting.gl_inventory_cost_lots l ON l.lot_id = m.lot_id
            WHERE m.batch_id = p_batch_id
              AND l.ledger_code = p_ledger_code
              AND l.office_code = p_office_code
              AND l.gl_account_id = v_acc.id
              AND l.asset_class_code = p_asset_class_code
              AND l.lot_ref_code = v_lot_ref
              AND m.movement_type IN ('REDUCE_SALE', 'REDUCE_IMPAIRMENT')
        ) THEN
            PERFORM set_config('bss.inv_lot_internal_write', '0', true);
            RAISE EXCEPTION 'SELF_REDUX_ERROR: cannot acquire and reduce lot % in the same batch_id %.', v_lot_ref, p_batch_id;
        END IF;

        SELECT * INTO v_lot
        FROM accounting.gl_inventory_cost_lots
        WHERE ledger_code = p_ledger_code
          AND office_code = p_office_code
          AND gl_account_id = v_acc.id
          AND asset_class_code = p_asset_class_code
          AND lot_ref_code = v_lot_ref
        FOR UPDATE;

        IF FOUND AND v_acc.cost_booking_method = 'WEIGHTED_AVERAGE' THEN
            -- [P1-03] Prevent unit / scale / currency commingling on WAC pool augment!
            IF v_lot.unit_code <> p_unit_code
               OR v_lot.qty_scale_exponent <> p_qty_scale_exp
               OR v_lot.currency_code <> p_currency_code THEN
                PERFORM set_config('bss.inv_lot_internal_write', '0', true);
                RAISE EXCEPTION 'INV_LOT_UNIT_SCALE_MISMATCH: cannot augment WAC lot % (% scale=% ccy=%) with (% scale=% ccy=%).',
                    v_lot_ref, v_lot.unit_code, v_lot.qty_scale_exponent, v_lot.currency_code,
                    p_unit_code, p_qty_scale_exp, p_currency_code;
            END IF;
            v_new_qty  := v_lot.remaining_qty_minor + p_qty_minor;
            v_new_cost := v_lot.remaining_cost_minor + p_total_cost_minor;
            UPDATE accounting.gl_inventory_cost_lots
            SET original_qty_minor   = original_qty_minor + p_qty_minor,
                remaining_qty_minor  = v_new_qty,
                original_cost_minor  = original_cost_minor + p_total_cost_minor,
                remaining_cost_minor = v_new_cost,
                lot_status           = CASE WHEN (original_qty_minor + p_qty_minor) = v_new_qty THEN 'OPEN' ELSE 'PARTIALLY_CONSUMED' END
            WHERE lot_id = v_lot.lot_id;
        ELSIF FOUND THEN
            PERFORM set_config('bss.inv_lot_internal_write', '0', true);
            RAISE EXCEPTION 'DUPLICATE_LOT_REF: lot_ref_code % already exists for % account %.',
                v_lot_ref, v_acc.cost_booking_method, p_gl_account_code;
        ELSE
            INSERT INTO accounting.gl_inventory_cost_lots (
                ledger_code, office_code, gl_account_id, asset_class_code, lot_ref_code,
                cost_method, currency_code, qty_scale_exponent, unit_code, acquired_date,
                origin_batch_id, origin_line_id, original_qty_minor, remaining_qty_minor,
                original_cost_minor, remaining_cost_minor, lot_status
            ) VALUES (
                p_ledger_code, p_office_code, v_acc.id, p_asset_class_code, v_lot_ref,
                v_acc.cost_booking_method, p_currency_code, p_qty_scale_exp, p_unit_code, p_movement_date,
                p_batch_id, p_line_id, p_qty_minor, p_qty_minor,
                p_total_cost_minor, p_total_cost_minor, 'OPEN'
            ) RETURNING * INTO v_lot;
            v_new_qty  := p_qty_minor;
            v_new_cost := p_total_cost_minor;
        END IF;

        INSERT INTO accounting.gl_inventory_lot_movements (
            lot_id, batch_id, line_id, movement_type, movement_date,
            qty_delta_minor, cost_basis_delta_minor, qty_after_minor, cost_after_minor,
            maker_id, idempotency_key, memo
        ) VALUES (
            v_lot.lot_id, p_batch_id, p_line_id, 'ACQUIRE', p_movement_date,
            p_qty_minor, p_total_cost_minor, v_new_qty, v_new_cost,
            btrim(p_maker_id), p_idempotency_key, p_memo
        );

        PERFORM set_config('bss.inv_lot_internal_write', '0', true);
        RETURN jsonb_build_object(
            'idempotent_replay', FALSE,
            'cost_method', v_acc.cost_booking_method,
            'lot_id', v_lot.lot_id,
            'lot_ref_code', v_lot_ref,
            'qty_after_minor', v_new_qty,
            'cost_after_minor', v_new_cost
        );
    END IF;

    -- REDUCE_SALE / REDUCE_IMPAIRMENT
    IF p_movement_type = 'REDUCE_SALE' AND p_proceeds_minor IS NOT NULL AND p_proceeds_minor < 0 THEN
        PERFORM set_config('bss.inv_lot_internal_write', '0', true);
        RAISE EXCEPTION 'INVALID_PROCEEDS: p_proceeds_minor cannot be negative.';
    END IF;

    -- [P0-03 + P1-03] Lock candidate lots FIRST (strict unit_code + qty_scale_exponent match!)
    -- Zero unlocked pre-SUM, eliminating TOCTOU short-selling race conditions.
    v_rem_qty := p_qty_minor;
    FOR v_lot IN
        SELECT *
        FROM accounting.gl_inventory_cost_lots l
        WHERE l.ledger_code = p_ledger_code
          AND l.office_code = p_office_code
          AND l.gl_account_id = v_acc.id
          AND l.asset_class_code = p_asset_class_code
          AND l.currency_code = p_currency_code
          AND l.unit_code = p_unit_code
          AND l.qty_scale_exponent = p_qty_scale_exp
          AND l.remaining_qty_minor > 0
          AND (
              (v_acc.cost_booking_method = 'SPECIFIC_ID' AND l.lot_ref_code = btrim(p_lot_ref_code))
              OR (v_acc.cost_booking_method <> 'SPECIFIC_ID' AND (NULLIF(btrim(p_lot_ref_code), '') IS NULL OR l.lot_ref_code = btrim(p_lot_ref_code)))
          )
        ORDER BY l.acquired_date ASC, l.created_at ASC, l.lot_id ASC
        FOR UPDATE
    LOOP
        EXIT WHEN v_rem_qty = 0;

        IF p_batch_id IS NOT NULL AND EXISTS (
            SELECT 1 FROM accounting.gl_inventory_lot_movements m
            WHERE m.batch_id = p_batch_id AND m.lot_id = v_lot.lot_id AND m.movement_type = 'ACQUIRE'
        ) THEN
            PERFORM set_config('bss.inv_lot_internal_write', '0', true);
            RAISE EXCEPTION 'SELF_REDUX_ERROR: cannot acquire and reduce lot % in the same batch_id %.', v_lot.lot_ref_code, p_batch_id;
        END IF;

        v_take := LEAST(v_rem_qty, v_lot.remaining_qty_minor);

        IF v_take = v_lot.remaining_qty_minor THEN
            v_cost_rel := v_lot.remaining_cost_minor;
        ELSE
            v_cost_rel := accounting.fn_div_round_half_even(
                v_lot.remaining_cost_minor::numeric * v_take::numeric,
                v_lot.remaining_qty_minor::numeric
            );
            v_cost_rel := LEAST(v_cost_rel, v_lot.remaining_cost_minor);
        END IF;

        v_new_qty  := v_lot.remaining_qty_minor - v_take;
        v_new_cost := v_lot.remaining_cost_minor - v_cost_rel;
        v_lots_arr   := array_append(v_lots_arr, v_lot.lot_id);
        v_qtys_arr   := array_append(v_qtys_arr, v_take);
        v_costs_arr  := array_append(v_costs_arr, v_cost_rel);
        v_afterq_arr := array_append(v_afterq_arr, v_new_qty);
        v_afterc_arr := array_append(v_afterc_arr, v_new_cost);
        v_tot_cost_rel := v_tot_cost_rel + v_cost_rel;
        v_rem_qty := v_rem_qty - v_take;
    END LOOP;

    -- [P0-03] Mandatory post-lock shortage assertion!
    IF v_rem_qty > 0 THEN
        PERFORM set_config('bss.inv_lot_internal_write', '0', true);
        RAISE EXCEPTION 'SHORT_SELLING_FORBIDDEN: available qty % < requested reduction % on account % asset % unit % scale % (bai'' ma''dum prohibited).',
            (p_qty_minor - v_rem_qty), p_qty_minor, p_gl_account_code, p_asset_class_code, p_unit_code, p_qty_scale_exp;
    END IF;

    -- [P0-03] O(N log N) exact Hamilton largest-remainder proceeds allocation (zero PL/pgSQL spin loop!)
    v_n := COALESCE(array_length(v_lots_arr, 1), 0);
    IF p_movement_type = 'REDUCE_SALE' AND p_proceeds_minor IS NOT NULL THEN
        FOR v_i IN 1..v_n LOOP
            v_ham_legs := v_ham_legs || jsonb_build_array(jsonb_build_object(
                'leg_no', v_i,
                'ratio_num', v_qtys_arr[v_i],
                'ratio_denom', p_qty_minor
            ));
        END LOOP;
        SELECT array_agg(h.allocated_minor ORDER BY h.leg_no ASC)
        INTO v_procs_arr
        FROM accounting.fn_allocate_rational_hamilton(p_proceeds_minor, v_ham_legs) h;
    END IF;

    FOR v_i IN 1..v_n LOOP
        v_pnl := CASE
            WHEN p_movement_type = 'REDUCE_SALE' AND p_proceeds_minor IS NOT NULL
                THEN v_procs_arr[v_i] - v_costs_arr[v_i]
            WHEN p_movement_type = 'REDUCE_IMPAIRMENT'
                THEN -v_costs_arr[v_i]
            ELSE NULL
        END;

        v_new_status := CASE WHEN v_afterq_arr[v_i] = 0 THEN 'CLOSED' ELSE 'PARTIALLY_CONSUMED' END;

        UPDATE accounting.gl_inventory_cost_lots
        SET remaining_qty_minor  = v_afterq_arr[v_i],
            remaining_cost_minor = v_afterc_arr[v_i],
            realized_pnl_minor   = realized_pnl_minor + COALESCE(v_pnl, 0),
            lot_status           = v_new_status
        WHERE lot_id = v_lots_arr[v_i];

        INSERT INTO accounting.gl_inventory_lot_movements (
            lot_id, batch_id, line_id, movement_type, movement_date,
            qty_delta_minor, cost_basis_delta_minor, proceeds_minor, realized_pnl_minor,
            qty_after_minor, cost_after_minor, maker_id, idempotency_key, memo
        ) VALUES (
            v_lots_arr[v_i], p_batch_id, p_line_id, p_movement_type, p_movement_date,
            -v_qtys_arr[v_i], -v_costs_arr[v_i],
            CASE WHEN p_movement_type = 'REDUCE_SALE' AND p_proceeds_minor IS NOT NULL THEN v_procs_arr[v_i] ELSE NULL END,
            v_pnl, v_afterq_arr[v_i], v_afterc_arr[v_i],
            btrim(p_maker_id), p_idempotency_key, p_memo
        );

        v_alloc_rows := v_alloc_rows || jsonb_build_array(jsonb_build_object(
            'lot_id', v_lots_arr[v_i],
            'qty_moved_minor', v_qtys_arr[v_i],
            'cost_relieved_minor', v_costs_arr[v_i],
            'proceeds_allocated_minor', CASE WHEN p_movement_type = 'REDUCE_SALE' AND p_proceeds_minor IS NOT NULL THEN v_procs_arr[v_i] ELSE NULL END,
            'realized_pnl_minor', v_pnl,
            'remaining_qty_minor', v_afterq_arr[v_i],
            'remaining_cost_minor', v_afterc_arr[v_i],
            'lot_status', v_new_status
        ));
    END LOOP;

    PERFORM set_config('bss.inv_lot_internal_write', '0', true);
    RETURN jsonb_build_object(
        'idempotent_replay', FALSE,
        'cost_method', v_acc.cost_booking_method,
        'total_qty_moved_minor', p_qty_minor,
        'total_cost_relieved_minor', v_tot_cost_rel,
        'total_proceeds_minor', p_proceeds_minor,
        'allocations', v_alloc_rows
    );
END;
$$;

-- ============================================================================
-- SECTION 4: [P0-04 + P2-04a] MtM VALUATION UNIT-MATCH, SOURCE TRUST,
--            & SNAPSHOT SUPERSEDE / BATCH INTEGRITY
-- ============================================================================

CREATE UNIQUE INDEX IF NOT EXISTS uq_val_snap_single_supersede
    ON accounting.gl_valuation_snapshots (supersedes_snapshot_id)
    WHERE supersedes_snapshot_id IS NOT NULL;

CREATE OR REPLACE VIEW reporting.v_inventory_lot_mtm_valuation
WITH (security_invoker = true)
AS
SELECT
    l.lot_id,
    l.ledger_code,
    l.office_code,
    l.home_org_path,
    a.gl_code,
    a.name AS gl_name,
    l.asset_class_code,
    l.lot_ref_code,
    l.cost_method,
    l.currency_code,
    l.unit_code,
    l.qty_scale_exponent,
    l.acquired_date,
    l.remaining_qty_minor,
    l.remaining_cost_minor,
    l.lot_status,
    q.quote_id,
    q.source_code AS quote_source_code,
    q.quote_side,
    q.quote_date,
    q.price_minor AS quote_price_minor,
    q.unit_scale_exponent AS quote_unit_scale_exponent,
    CASE
        WHEN q.quote_id IS NULL THEN NULL::bigint
        ELSE ROUND(
            l.remaining_qty_minor::numeric
            * q.price_minor::numeric
            * power(10::numeric, q.unit_scale_exponent - l.qty_scale_exponent),
            0
        )::bigint
    END AS market_value_minor,
    CASE
        WHEN q.quote_id IS NULL THEN NULL::bigint
        ELSE (
            ROUND(
                l.remaining_qty_minor::numeric
                * q.price_minor::numeric
                * power(10::numeric, q.unit_scale_exponent - l.qty_scale_exponent),
                0
            )::bigint - l.remaining_cost_minor
        )
    END AS unrealized_gain_loss_minor
FROM accounting.gl_inventory_cost_lots l
JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
LEFT JOIN LATERAL (
    SELECT pq.quote_id, pq.source_code, pq.quote_side, pq.quote_date,
           pq.price_minor, pq.unit_scale_exponent
    FROM market_intel.price_quotes pq
    WHERE pq.asset_class_code = l.asset_class_code
      AND pq.quote_currency_code = l.currency_code
      AND pq.priced_unit_code = l.unit_code
      AND market_intel.fn_source_allowed_for_runtime(pq.source_code)
      AND pq.quote_side IN ('OFFICIAL_FIXING', 'MID', 'BID')
    ORDER BY pq.quote_date DESC,
             pq.effective_ts DESC,
             CASE pq.quote_side WHEN 'OFFICIAL_FIXING' THEN 1 WHEN 'MID' THEN 2 ELSE 3 END ASC,
             pq.quote_id DESC
    LIMIT 1
) q ON TRUE;

CREATE OR REPLACE FUNCTION accounting.fn_guard_valuation_snapshot()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = accounting, ref_data, market_intel, pg_catalog
AS $$
DECLARE
    v_lot   RECORD;
    v_pq    RECORD;
    v_prev  RECORD;
    v_batch RECORD;
BEGIN
    IF TG_OP IN ('UPDATE', 'DELETE') THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: gl_valuation_snapshots is immutable (% forbidden); insert a superseding snapshot instead.', TG_OP;
    END IF;

    NEW.maker_id   := btrim(NEW.maker_id);
    NEW.checker_id := btrim(NEW.checker_id);
    IF NEW.checker_id = NEW.maker_id THEN
        RAISE EXCEPTION 'VALUATION_4EYES_REQUIRED: maker_id and checker_id must be distinct after trimming.'
            USING ERRCODE = '23514';
    END IF;

    SELECT o.org_path INTO NEW.home_org_path
    FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', NEW.office_code;
    END IF;

    -- Validate lot_id first so price_quote unit check can verify v_lot.unit_code
    IF NEW.lot_id IS NOT NULL THEN
        SELECT ledger_code, office_code, gl_account_id, asset_class_code, currency_code, unit_code
        INTO v_lot
        FROM accounting.gl_inventory_cost_lots
        WHERE lot_id = NEW.lot_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'COST_LOT_NOT_FOUND: lot_id % does not exist.', NEW.lot_id;
        END IF;
        IF v_lot.ledger_code <> NEW.ledger_code
           OR v_lot.office_code <> NEW.office_code
           OR v_lot.gl_account_id <> NEW.gl_account_id
           OR v_lot.asset_class_code <> NEW.asset_class_code
           OR v_lot.currency_code <> NEW.currency_code THEN
            RAISE EXCEPTION 'VALUATION_LOT_MISMATCH: snapshot dimensions do not match lot_id %.', NEW.lot_id;
        END IF;
    END IF;

    -- [P0-04] Verify quote existence, asset class, currency, unit_code, AND runtime-allowed trust tier
    IF NEW.price_quote_id IS NOT NULL THEN
        SELECT quote_id, source_code, asset_class_code, quote_currency_code, priced_unit_code
        INTO v_pq
        FROM market_intel.price_quotes
        WHERE quote_id = NEW.price_quote_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'PRICE_QUOTE_NOT_FOUND: market_intel.price_quotes.quote_id % does not exist.', NEW.price_quote_id;
        END IF;
        IF NOT market_intel.fn_source_allowed_for_runtime(v_pq.source_code) THEN
            RAISE EXCEPTION 'PRICE_QUOTE_INVALID_OR_UNTRUSTED: source % is inactive or DEMO_SYNTHETIC and forbidden for valuation snapshots.', v_pq.source_code;
        END IF;
        IF v_pq.asset_class_code <> NEW.asset_class_code OR v_pq.quote_currency_code <> NEW.currency_code THEN
            RAISE EXCEPTION 'PRICE_QUOTE_INVALID_OR_UNTRUSTED: quote % (% / %) mismatches snapshot (% / %).',
                NEW.price_quote_id, v_pq.asset_class_code, v_pq.quote_currency_code, NEW.asset_class_code, NEW.currency_code;
        END IF;
        IF NEW.lot_id IS NOT NULL AND v_pq.priced_unit_code <> v_lot.unit_code THEN
            RAISE EXCEPTION 'PRICE_QUOTE_INVALID_OR_UNTRUSTED: quote unit % mismatches lot unit %.',
                v_pq.priced_unit_code, v_lot.unit_code;
        END IF;
    END IF;

    -- [P2-04a] Superseding snapshot must stay strictly within the same scope & lot
    IF NEW.supersedes_snapshot_id IS NOT NULL THEN
        SELECT ledger_code, office_code, gl_account_id, asset_class_code, currency_code, lot_id
        INTO v_prev
        FROM accounting.gl_valuation_snapshots
        WHERE snapshot_id = NEW.supersedes_snapshot_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'VALUATION_SUPERSEDE_NOT_FOUND: snapshot % does not exist.', NEW.supersedes_snapshot_id;
        END IF;
        IF v_prev.ledger_code <> NEW.ledger_code
           OR v_prev.office_code <> NEW.office_code
           OR v_prev.gl_account_id <> NEW.gl_account_id
           OR v_prev.asset_class_code <> NEW.asset_class_code
           OR v_prev.currency_code <> NEW.currency_code
           OR v_prev.lot_id IS DISTINCT FROM NEW.lot_id THEN
            RAISE EXCEPTION 'VALUATION_SUPERSEDE_SCOPE_MISMATCH: superseding snapshot must match scope and lot_id of %.', NEW.supersedes_snapshot_id;
        END IF;
    END IF;

    -- [P2-04a] Validate posted_batch_id if supplied
    IF NEW.posted_batch_id IS NOT NULL THEN
        SELECT ledger_code, status INTO v_batch
        FROM accounting.gl_journal_batches
        WHERE batch_id = NEW.posted_batch_id;
        IF NOT FOUND OR v_batch.status <> 'POSTED' OR v_batch.ledger_code <> NEW.ledger_code THEN
            RAISE EXCEPTION 'VALUATION_BATCH_INVALID: posted_batch_id % must be a POSTED batch on ledger %.',
                NEW.posted_batch_id, NEW.ledger_code;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

-- ============================================================================
-- SECTION 5: [P0-05 + P1-02] DUAL-BASIS CASH REALIZATION & MUDHARABAH POOL
-- ============================================================================

CREATE OR REPLACE FUNCTION accounting.fn_guard_cash_realization_event()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, ref_data, pg_catalog
AS $$
DECLARE
    v_acc         RECORD;
    v_batch       RECORD;
    v_line        RECORD;
    v_settle      RECORD;
    v_orig_ev     RECORD;
    v_already     BIGINT;
    v_already_lcy BIGINT;
BEGIN
    IF TG_OP IN ('UPDATE', 'DELETE') THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: gl_cash_realization_events is immutable (% forbidden).', TG_OP;
    END IF;

    SELECT o.org_path INTO NEW.home_org_path
    FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', NEW.office_code;
    END IF;

    -- [P1-02] Lock accrual batch FOR UPDATE to eliminate concurrent over-realization races!
    SELECT batch_id, ledger_code, status, reverses_batch_id
    INTO v_batch
    FROM accounting.gl_journal_batches
    WHERE batch_id = NEW.accrual_batch_id
    FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'BATCH_NOT_FOUND: accrual_batch_id % does not exist.', NEW.accrual_batch_id;
    END IF;
    IF NEW.ledger_code <> v_batch.ledger_code THEN
        RAISE EXCEPTION 'CASH_REAL_LEDGER_MISMATCH: event ledger % does not match accrual batch ledger %.',
            NEW.ledger_code, v_batch.ledger_code;
    END IF;

    SELECT gl_code, account_class, fund_class INTO v_acc
    FROM accounting.gl_accounts WHERE id = NEW.gl_account_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'GL_ACCOUNT_NOT_FOUND: gl_account_id % does not exist.', NEW.gl_account_id;
    END IF;
    IF v_acc.fund_class = 'SOCIAL_BAITUL_MAAL' OR v_acc.gl_code IN ('262100', '262200') THEN
        RAISE EXCEPTION 'SOCIAL_FUND_CASH_REALIZATION_FORBIDDEN: SOCIAL_BAITUL_MAAL account % cannot enter commercial cash-basis realization / Mudharabah pool.', v_acc.gl_code;
    END IF;
    IF v_acc.gl_code IN ('721100', '721200', '721300', '721400') THEN
        RAISE EXCEPTION 'CKPN_NON_CASH_FORBIDDEN: impairment/CKPN provision account % is non-cash and excluded from cash-basis P&L.', v_acc.gl_code;
    END IF;
    IF v_acc.account_class NOT IN ('REVENUE', 'EXPENSE', 'EXPENSE_OR_ATTRIBUTION', 'ZAKAT_EXPENSE', 'TAX_EXPENSE') THEN
        RAISE EXCEPTION 'NON_PL_CASH_REALIZATION_FORBIDDEN: account % (class=%) is not a P&L account.', v_acc.gl_code, v_acc.account_class;
    END IF;

    SELECT batch_id, gl_account_id, office_code, currency_code, fund_pool_code, amount_minor, lcy_amount_minor
    INTO v_line
    FROM accounting.gl_journal_lines
    WHERE line_id = NEW.accrual_line_id;
    IF NOT FOUND OR v_line.batch_id <> NEW.accrual_batch_id THEN
        RAISE EXCEPTION 'ACCRUAL_LINE_MISMATCH: accrual_line_id % does not belong to accrual_batch_id %.',
            NEW.accrual_line_id, NEW.accrual_batch_id;
    END IF;
    IF v_line.gl_account_id <> NEW.gl_account_id
       OR v_line.office_code <> NEW.office_code
       OR v_line.currency_code <> NEW.currency_code
       OR v_line.fund_pool_code <> NEW.fund_pool_code THEN
        RAISE EXCEPTION 'ACCRUAL_LINE_DIM_MISMATCH: event dimensions do not match accrual_line_id %.', NEW.accrual_line_id;
    END IF;

    IF NEW.settlement_batch_id IS NOT NULL THEN
        SELECT ledger_code, status INTO v_settle
        FROM accounting.gl_journal_batches
        WHERE batch_id = NEW.settlement_batch_id;
        IF NOT FOUND OR v_settle.ledger_code <> NEW.ledger_code OR v_settle.status NOT IN ('POSTED', 'REVERSED') THEN
            RAISE EXCEPTION 'SETTLEMENT_BATCH_INVALID: settlement_batch_id % must be POSTED/REVERSED on ledger %.',
                NEW.settlement_batch_id, NEW.ledger_code;
        END IF;
    END IF;

    IF NEW.event_kind IN ('COLLECT', 'PAY') THEN
        IF v_batch.status <> 'POSTED' THEN
            RAISE EXCEPTION 'BATCH_NOT_POSTED: accrual_batch_id % is in status % (expected POSTED).', NEW.accrual_batch_id, v_batch.status;
        END IF;
        IF v_batch.reverses_batch_id IS NOT NULL THEN
            RAISE EXCEPTION 'REVERSAL_BATCH_CASH_REALIZATION_FORBIDDEN: cannot realize cash against reversing batch %.', NEW.accrual_batch_id;
        END IF;
        IF (NEW.realized_amount_minor > 0) <> (v_line.amount_minor > 0)
           OR (NEW.realized_lcy_minor > 0) <> (v_line.lcy_amount_minor > 0) THEN
            RAISE EXCEPTION 'CASH_REAL_SIGN_MISMATCH: realization sign must match accrual_line_id %.', NEW.accrual_line_id;
        END IF;

        SELECT COALESCE(SUM(realized_amount_minor), 0)::bigint,
               COALESCE(SUM(realized_lcy_minor), 0)::bigint
        INTO v_already, v_already_lcy
        FROM accounting.gl_cash_realization_events
        WHERE accrual_line_id = NEW.accrual_line_id;

        IF abs(v_already + NEW.realized_amount_minor) > abs(v_line.amount_minor)
           OR abs(v_already_lcy + NEW.realized_lcy_minor) > abs(v_line.lcy_amount_minor) THEN
            RAISE EXCEPTION 'OVER_REALIZATION_FORBIDDEN: accrual_line_id % (amount=%) already realized % + delta % exceeds accrual.',
                NEW.accrual_line_id, v_line.amount_minor, v_already, NEW.realized_amount_minor;
        END IF;
    ELSE
        -- REVERSAL_NEGATE: must exactly negate the target COLLECT/PAY row
        SELECT * INTO v_orig_ev
        FROM accounting.gl_cash_realization_events
        WHERE realization_id = NEW.reverses_realization_id;
        IF NOT FOUND OR v_orig_ev.event_kind NOT IN ('COLLECT', 'PAY') THEN
            RAISE EXCEPTION 'REVERSAL_REALIZATION_MISMATCH: reverses_realization_id % must reference an existing COLLECT/PAY event.', NEW.reverses_realization_id;
        END IF;
        IF v_orig_ev.ledger_code <> NEW.ledger_code
           OR v_orig_ev.office_code <> NEW.office_code
           OR v_orig_ev.accrual_batch_id <> NEW.accrual_batch_id
           OR v_orig_ev.accrual_line_id <> NEW.accrual_line_id
           OR v_orig_ev.gl_account_id <> NEW.gl_account_id
           OR v_orig_ev.currency_code <> NEW.currency_code
           OR v_orig_ev.fund_pool_code <> NEW.fund_pool_code
           OR NEW.realized_amount_minor <> -v_orig_ev.realized_amount_minor
           OR NEW.realized_lcy_minor <> -v_orig_ev.realized_lcy_minor THEN
            RAISE EXCEPTION 'REVERSAL_REALIZATION_MISMATCH: REVERSAL_NEGATE must exactly negate original realization %.', NEW.reverses_realization_id;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION accounting.fn_record_cash_realization(
    p_accrual_batch_id       BIGINT,
    p_settlement_batch_id    BIGINT,
    p_realization_date       DATE,
    p_collected_fraction_num BIGINT,
    p_collected_fraction_den BIGINT,
    p_idempotency_key        TEXT,
    p_maker_id               TEXT,
    p_memo                   TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = accounting, ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_batch      RECORD;
    v_ln         RECORD;
    v_already    BIGINT;
    v_already_lc BIGINT;
    v_delta      BIGINT;
    v_delta_lc   BIGINT;
    v_kind       TEXT;
    v_cnt        INT := 0;
    v_rows       JSONB := '[]'::jsonb;
    v_ev_id      UUID;
    v_rep_batch  BIGINT;
    v_rep_cnt    INT;
BEGIN
    IF p_collected_fraction_num IS NULL OR p_collected_fraction_den IS NULL
       OR p_collected_fraction_num <= 0 OR p_collected_fraction_den <= 0
       OR p_collected_fraction_num > p_collected_fraction_den THEN
        RAISE EXCEPTION 'INVALID_FRACTION: require 0 < num <= den (got %/%).', p_collected_fraction_num, p_collected_fraction_den;
    END IF;
    IF NULLIF(btrim(p_idempotency_key), '') IS NULL OR NULLIF(btrim(p_maker_id), '') IS NULL THEN
        RAISE EXCEPTION 'MISSING_AUDIT_FIELDS: idempotency_key and maker_id are required.';
    END IF;

    -- [P1-02] Idempotent replay check
    SELECT MIN(e.accrual_batch_id), COUNT(*)::int
    INTO v_rep_batch, v_rep_cnt
    FROM accounting.gl_cash_realization_events e
    WHERE e.idempotency_key LIKE (p_idempotency_key || '::L%');

    IF v_rep_cnt > 0 THEN
        IF v_rep_batch <> p_accrual_batch_id THEN
            RAISE EXCEPTION 'IDEMPOTENCY_CONFLICT: idempotency_key % already used for accrual_batch_id %.', p_idempotency_key, v_rep_batch;
        END IF;
        SELECT COALESCE(jsonb_agg(jsonb_build_object(
            'realization_id', e.realization_id,
            'gl_code', a.gl_code,
            'event_kind', e.event_kind,
            'realized_amount_minor', e.realized_amount_minor,
            'realized_lcy_minor', e.realized_lcy_minor
        ) ORDER BY e.created_at, e.realization_id), '[]'::jsonb)
        INTO v_rows
        FROM accounting.gl_cash_realization_events e
        JOIN accounting.gl_accounts a ON a.id = e.gl_account_id
        WHERE e.idempotency_key LIKE (p_idempotency_key || '::L%');
        RETURN jsonb_build_object(
            'idempotent_replay', TRUE,
            'accrual_batch_id', p_accrual_batch_id,
            'events_created', v_rep_cnt,
            'events', v_rows
        );
    END IF;

    -- Lock accrual batch FOR UPDATE
    SELECT * INTO v_batch FROM accounting.gl_journal_batches WHERE batch_id = p_accrual_batch_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'BATCH_NOT_FOUND: accrual_batch_id % does not exist.', p_accrual_batch_id;
    END IF;
    IF v_batch.status <> 'POSTED' THEN
        RAISE EXCEPTION 'BATCH_NOT_POSTED: accrual_batch_id % is in status %.', p_accrual_batch_id, v_batch.status;
    END IF;
    IF v_batch.reverses_batch_id IS NOT NULL THEN
        RAISE EXCEPTION 'REVERSAL_BATCH_CASH_REALIZATION_FORBIDDEN: cannot realize cash against reversing batch %.', p_accrual_batch_id;
    END IF;

    FOR v_ln IN
        SELECT l.*, a.gl_code, a.account_class, a.fund_class
        FROM accounting.gl_journal_lines l
        JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
        WHERE l.batch_id = p_accrual_batch_id
          AND a.account_class IN ('REVENUE', 'EXPENSE', 'EXPENSE_OR_ATTRIBUTION', 'ZAKAT_EXPENSE', 'TAX_EXPENSE')
          AND a.fund_class <> 'SOCIAL_BAITUL_MAAL'
          AND a.gl_code NOT IN ('262100', '262200', '721100', '721200', '721300', '721400')
          AND l.fund_pool_code <> 'SOCIAL_FUND'
        ORDER BY l.line_no ASC
    LOOP
        SELECT COALESCE(SUM(realized_amount_minor), 0)::bigint,
               COALESCE(SUM(realized_lcy_minor), 0)::bigint
        INTO v_already, v_already_lc
        FROM accounting.gl_cash_realization_events
        WHERE accrual_line_id = v_ln.line_id;

        IF p_collected_fraction_num = p_collected_fraction_den THEN
            v_delta    := v_ln.amount_minor - v_already;
            v_delta_lc := v_ln.lcy_amount_minor - v_already_lc;
        ELSE
            v_delta    := accounting.fn_div_round_half_even(v_ln.amount_minor::numeric * p_collected_fraction_num::numeric, p_collected_fraction_den::numeric);
            v_delta_lc := accounting.fn_div_round_half_even(v_ln.lcy_amount_minor::numeric * p_collected_fraction_num::numeric, p_collected_fraction_den::numeric);
        END IF;

        IF abs(v_already + v_delta) > abs(v_ln.amount_minor)
           OR abs(v_already_lc + v_delta_lc) > abs(v_ln.lcy_amount_minor) THEN
            RAISE EXCEPTION 'OVER_REALIZATION_FORBIDDEN: accrual_line_id % (amount=%) already realized % + delta % exceeds accrual.',
                v_ln.line_id, v_ln.amount_minor, v_already, v_delta;
        END IF;

        CONTINUE WHEN v_delta = 0 OR v_delta_lc = 0;

        v_kind := CASE WHEN v_ln.account_class = 'REVENUE' THEN 'COLLECT' ELSE 'PAY' END;

        INSERT INTO accounting.gl_cash_realization_events (
            ledger_code, office_code, accrual_batch_id, accrual_line_id,
            settlement_batch_id, gl_account_id, currency_code, fund_pool_code,
            event_kind, realization_date, realized_amount_minor, realized_lcy_minor,
            idempotency_key, maker_id, memo
        ) VALUES (
            v_batch.ledger_code, v_ln.office_code, p_accrual_batch_id, v_ln.line_id,
            p_settlement_batch_id, v_ln.gl_account_id, v_ln.currency_code, v_ln.fund_pool_code,
            v_kind, p_realization_date, v_delta, v_delta_lc,
            p_idempotency_key || '::L' || v_ln.line_no, btrim(p_maker_id), p_memo
        ) RETURNING realization_id INTO v_ev_id;

        v_cnt := v_cnt + 1;
        v_rows := v_rows || jsonb_build_array(jsonb_build_object(
            'realization_id', v_ev_id,
            'gl_code', v_ln.gl_code,
            'event_kind', v_kind,
            'realized_amount_minor', v_delta,
            'realized_lcy_minor', v_delta_lc
        ));
    END LOOP;

    IF v_cnt = 0 THEN
        RAISE EXCEPTION 'NO_ELIGIBLE_PL_LINES: accrual_batch_id % has no un-realized eligible commercial P&L lines.', p_accrual_batch_id;
    END IF;

    RETURN jsonb_build_object(
        'idempotent_replay', FALSE,
        'accrual_batch_id', p_accrual_batch_id,
        'events_created', v_cnt,
        'events', v_rows
    );
END;
$$;

-- [P0-05] Ring-fence Mudharabah Cash Pool strictly to commercial `DEPOSIT_POOL`/`QUASI_EQUITY_POOL`
--         and exclude `EXPENSE_OR_ATTRIBUTION` (611100/612300), `OWN_EQUITY`, `RIA_OBS_POOL`, `BULLION_ON_BS`,
--         and guaranteed-debt funding costs.
CREATE OR REPLACE FUNCTION reporting.fn_report_mudharabah_cash_pool(
    p_ledger_code   TEXT,
    p_office_code   TEXT,
    p_from_date     DATE,
    p_to_date       DATE,
    p_sharing_basis TEXT DEFAULT 'REVENUE_SHARING'
)
RETURNS TABLE (
    currency_code             TEXT,
    sharing_basis             TEXT,
    cash_revenue_minor        BIGINT,
    cash_direct_expense_minor BIGINT,
    distributable_pool_minor  BIGINT,
    sharia_basis_note         TEXT
)
LANGUAGE plpgsql
STABLE
SECURITY INVOKER
SET search_path = reporting, accounting, pg_catalog
AS $$
BEGIN
    IF p_sharing_basis NOT IN ('REVENUE_SHARING', 'PROFIT_SHARING') THEN
        RAISE EXCEPTION 'INVALID_SHARING_BASIS: % (expected REVENUE_SHARING or PROFIT_SHARING).', p_sharing_basis;
    END IF;

    RETURN QUERY
    WITH cash_agg AS (
        SELECT e.currency_code,
               COALESCE(SUM(CASE WHEN a.account_class = 'REVENUE' THEN -e.realized_amount_minor ELSE 0 END), 0)::bigint AS rev_cash,
               COALESCE(SUM(CASE
                   WHEN a.account_class = 'EXPENSE'
                    AND a.gl_code NOT IN (
                        '611200','611300','611700','611800','611900','611950',
                        '721100','721200','721300','721400'
                    )
                   THEN e.realized_amount_minor ELSE 0
               END), 0)::bigint AS exp_cash
        FROM accounting.gl_cash_realization_events e
        JOIN accounting.gl_accounts a ON a.id = e.gl_account_id
        WHERE e.realization_date BETWEEN p_from_date AND p_to_date
          AND (
              (p_ledger_code = 'BASE_0L' AND e.ledger_code = 'BASE_0L')
              OR (p_ledger_code <> 'BASE_0L' AND e.ledger_code IN ('BASE_0L', p_ledger_code))
          )
          AND (p_office_code IS NULL OR e.office_code = p_office_code)
          AND e.fund_pool_code IN ('DEPOSIT_POOL', 'QUASI_EQUITY_POOL')
          AND a.fund_class = 'COMMERCIAL'
        GROUP BY e.currency_code
    )
    SELECT c.currency_code,
           p_sharing_basis,
           c.rev_cash,
           c.exp_cash,
           CASE WHEN p_sharing_basis = 'REVENUE_SHARING' THEN c.rev_cash ELSE (c.rev_cash - c.exp_cash) END,
           'Fatwa DSN-MUI 14/2000 & 15/2000: cash-basis DEPOSIT_POOL/QUASI_EQUITY_POOL commercial only; EXPENSE_OR_ATTRIBUTION, OWN_EQUITY, BULLION_ON_BS, CKPN & SOCIAL_BAITUL_MAAL excluded.'::text
    FROM cash_agg c
    ORDER BY c.currency_code;
END;
$$;

-- ============================================================================
-- SECTION 6: [P1-04 + P3-01b] `fn_reverse_gl_batch(...)` INVENTORY LOT SYNC
--            + `prior_period_adjustment` ON SOFT-LOCKED FORWARD REVERSALS
-- ============================================================================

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
SET search_path = accounting, ref_data, extensions, pg_catalog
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
    v_ev             RECORD;
    v_mv             RECORD;
    v_lot            RECORD;
    v_new_qty        BIGINT;
    v_new_cost       BIGINT;
    v_new_status     TEXT;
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
        -- [P3-01b] Flag prior-period adjustment whenever forward reversal leaves original posting_date
        v_ppa := (NOT p_at_effective_date) AND (v_rev_post_date > v_orig.posting_date);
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

    -- Auto-negate linked cash realization events
    FOR v_ev IN
        SELECT e.* FROM accounting.gl_cash_realization_events e
        WHERE (e.accrual_batch_id = v_orig.batch_id OR e.settlement_batch_id = v_orig.batch_id)
          AND e.event_kind IN ('COLLECT', 'PAY')
          AND NOT EXISTS (
              SELECT 1 FROM accounting.gl_cash_realization_events r
              WHERE r.reverses_realization_id = e.realization_id
          )
        ORDER BY e.created_at ASC, e.realization_id ASC
    LOOP
        INSERT INTO accounting.gl_cash_realization_events (
            ledger_code, office_code, accrual_batch_id, accrual_line_id,
            settlement_batch_id, gl_account_id, currency_code, fund_pool_code,
            event_kind, realization_date, realized_amount_minor, realized_lcy_minor,
            reverses_realization_id, idempotency_key, maker_id, memo
        ) VALUES (
            v_ev.ledger_code, v_ev.office_code, v_ev.accrual_batch_id, v_ev.accrual_line_id,
            v_rev_base_id, v_ev.gl_account_id, v_ev.currency_code, v_ev.fund_pool_code,
            'REVERSAL_NEGATE', v_rev_post_date, -v_ev.realized_amount_minor, -v_ev.realized_lcy_minor,
            v_ev.realization_id, p_idempotency_key || '::REV_CASH::' || v_ev.realization_id::text,
            btrim(p_maker_id), 'Auto-negated by reversal of batch ' || v_orig.batch_id
        );
    END LOOP;

    -- [P1-04] Auto-reverse linked inventory cost-lot movements on the base batch
    PERFORM set_config('bss.inv_lot_internal_write', '1', true);
    FOR v_mv IN
        SELECT m.* FROM accounting.gl_inventory_lot_movements m
        WHERE m.batch_id = v_orig.batch_id
          AND m.movement_type IN ('ACQUIRE', 'REDUCE_SALE', 'REDUCE_IMPAIRMENT')
          AND NOT EXISTS (
              SELECT 1 FROM accounting.gl_inventory_lot_movements r
              WHERE r.reverses_movement_id = m.movement_id
          )
        ORDER BY m.created_at DESC, m.movement_id DESC
    LOOP
        SELECT * INTO v_lot FROM accounting.gl_inventory_cost_lots WHERE lot_id = v_mv.lot_id FOR UPDATE;
        IF v_mv.movement_type = 'ACQUIRE' THEN
            IF v_lot.remaining_qty_minor < v_mv.qty_delta_minor
               OR v_lot.remaining_cost_minor < v_mv.cost_basis_delta_minor THEN
                PERFORM set_config('bss.inv_lot_internal_write', '0', true);
                RAISE EXCEPTION 'INV_LOT_ALREADY_CONSUMED: cannot reverse ACQUIRE batch %; lot % already partially or fully consumed (rem_qty=%, acq_qty=%).',
                    v_orig.batch_id, v_lot.lot_ref_code, v_lot.remaining_qty_minor, v_mv.qty_delta_minor;
            END IF;
            v_new_qty    := v_lot.remaining_qty_minor - v_mv.qty_delta_minor;
            v_new_cost   := v_lot.remaining_cost_minor - v_mv.cost_basis_delta_minor;
            v_new_status := CASE WHEN v_new_qty = 0 THEN 'CLOSED' ELSE 'PARTIALLY_CONSUMED' END;
            UPDATE accounting.gl_inventory_cost_lots
            SET remaining_qty_minor  = v_new_qty,
                remaining_cost_minor = v_new_cost,
                lot_status           = v_new_status
            WHERE lot_id = v_lot.lot_id;
            INSERT INTO accounting.gl_inventory_lot_movements (
                lot_id, batch_id, movement_type, movement_date,
                qty_delta_minor, cost_basis_delta_minor, qty_after_minor, cost_after_minor,
                reverses_movement_id, maker_id, idempotency_key, memo
            ) VALUES (
                v_lot.lot_id, v_rev_base_id, 'REVERSAL_CANCEL', v_rev_post_date,
                -v_mv.qty_delta_minor, -v_mv.cost_basis_delta_minor, v_new_qty, v_new_cost,
                v_mv.movement_id, btrim(p_maker_id), p_idempotency_key || '::REV_LOT::' || v_mv.movement_id::text,
                'Auto-cancelled by reversal of batch ' || v_orig.batch_id
            );
        ELSE
            v_new_qty    := v_lot.remaining_qty_minor + abs(v_mv.qty_delta_minor);
            v_new_cost   := v_lot.remaining_cost_minor + abs(v_mv.cost_basis_delta_minor);
            v_new_status := CASE WHEN v_new_qty = v_lot.original_qty_minor THEN 'OPEN' ELSE 'PARTIALLY_CONSUMED' END;
            UPDATE accounting.gl_inventory_cost_lots
            SET remaining_qty_minor  = v_new_qty,
                remaining_cost_minor = v_new_cost,
                realized_pnl_minor   = realized_pnl_minor - COALESCE(v_mv.realized_pnl_minor, 0),
                lot_status           = v_new_status
            WHERE lot_id = v_lot.lot_id;
            INSERT INTO accounting.gl_inventory_lot_movements (
                lot_id, batch_id, movement_type, movement_date,
                qty_delta_minor, cost_basis_delta_minor, realized_pnl_minor,
                qty_after_minor, cost_after_minor,
                reverses_movement_id, maker_id, idempotency_key, memo
            ) VALUES (
                v_lot.lot_id, v_rev_base_id, 'REVERSAL_RESTORE', v_rev_post_date,
                abs(v_mv.qty_delta_minor), abs(v_mv.cost_basis_delta_minor),
                CASE WHEN v_mv.realized_pnl_minor IS NOT NULL THEN -v_mv.realized_pnl_minor ELSE NULL END,
                v_new_qty, v_new_cost,
                v_mv.movement_id, btrim(p_maker_id), p_idempotency_key || '::REV_LOT::' || v_mv.movement_id::text,
                'Auto-restored by reversal of batch ' || v_orig.batch_id
            );
        END IF;
    END LOOP;
    PERFORM set_config('bss.inv_lot_internal_write', '0', true);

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

        FOR v_ev IN
            SELECT e.* FROM accounting.gl_cash_realization_events e
            WHERE (e.accrual_batch_id = v_child.batch_id OR e.settlement_batch_id = v_child.batch_id)
              AND e.event_kind IN ('COLLECT', 'PAY')
              AND NOT EXISTS (
                  SELECT 1 FROM accounting.gl_cash_realization_events r
                  WHERE r.reverses_realization_id = e.realization_id
              )
            ORDER BY e.created_at ASC, e.realization_id ASC
        LOOP
            INSERT INTO accounting.gl_cash_realization_events (
                ledger_code, office_code, accrual_batch_id, accrual_line_id,
                settlement_batch_id, gl_account_id, currency_code, fund_pool_code,
                event_kind, realization_date, realized_amount_minor, realized_lcy_minor,
                reverses_realization_id, idempotency_key, maker_id, memo
            ) VALUES (
                v_ev.ledger_code, v_ev.office_code, v_ev.accrual_batch_id, v_ev.accrual_line_id,
                v_rev_child_id, v_ev.gl_account_id, v_ev.currency_code, v_ev.fund_pool_code,
                'REVERSAL_NEGATE', v_rev_post_date, -v_ev.realized_amount_minor, -v_ev.realized_lcy_minor,
                v_ev.realization_id, p_idempotency_key || '::REV_CASH::' || v_ev.realization_id::text,
                btrim(p_maker_id), 'Auto-negated by overlay reversal of batch ' || v_child.batch_id
            );
        END LOOP;

        PERFORM set_config('bss.inv_lot_internal_write', '1', true);
        FOR v_mv IN
            SELECT m.* FROM accounting.gl_inventory_lot_movements m
            WHERE m.batch_id = v_child.batch_id
              AND m.movement_type IN ('ACQUIRE', 'REDUCE_SALE', 'REDUCE_IMPAIRMENT')
              AND NOT EXISTS (
                  SELECT 1 FROM accounting.gl_inventory_lot_movements r
                  WHERE r.reverses_movement_id = m.movement_id
              )
            ORDER BY m.created_at DESC, m.movement_id DESC
        LOOP
            SELECT * INTO v_lot FROM accounting.gl_inventory_cost_lots WHERE lot_id = v_mv.lot_id FOR UPDATE;
            IF v_mv.movement_type = 'ACQUIRE' THEN
                IF v_lot.remaining_qty_minor < v_mv.qty_delta_minor
                   OR v_lot.remaining_cost_minor < v_mv.cost_basis_delta_minor THEN
                    PERFORM set_config('bss.inv_lot_internal_write', '0', true);
                    RAISE EXCEPTION 'INV_LOT_ALREADY_CONSUMED: cannot reverse overlay ACQUIRE batch %; lot % already consumed.',
                        v_child.batch_id, v_lot.lot_ref_code;
                END IF;
                v_new_qty    := v_lot.remaining_qty_minor - v_mv.qty_delta_minor;
                v_new_cost   := v_lot.remaining_cost_minor - v_mv.cost_basis_delta_minor;
                v_new_status := CASE WHEN v_new_qty = 0 THEN 'CLOSED' ELSE 'PARTIALLY_CONSUMED' END;
                UPDATE accounting.gl_inventory_cost_lots
                SET remaining_qty_minor = v_new_qty, remaining_cost_minor = v_new_cost, lot_status = v_new_status
                WHERE lot_id = v_lot.lot_id;
                INSERT INTO accounting.gl_inventory_lot_movements (
                    lot_id, batch_id, movement_type, movement_date,
                    qty_delta_minor, cost_basis_delta_minor, qty_after_minor, cost_after_minor,
                    reverses_movement_id, maker_id, idempotency_key, memo
                ) VALUES (
                    v_lot.lot_id, v_rev_child_id, 'REVERSAL_CANCEL', v_rev_post_date,
                    -v_mv.qty_delta_minor, -v_mv.cost_basis_delta_minor, v_new_qty, v_new_cost,
                    v_mv.movement_id, btrim(p_maker_id), p_idempotency_key || '::REV_LOT::' || v_mv.movement_id::text,
                    'Auto-cancelled by overlay reversal of batch ' || v_child.batch_id
                );
            ELSE
                v_new_qty    := v_lot.remaining_qty_minor + abs(v_mv.qty_delta_minor);
                v_new_cost   := v_lot.remaining_cost_minor + abs(v_mv.cost_basis_delta_minor);
                v_new_status := CASE WHEN v_new_qty = v_lot.original_qty_minor THEN 'OPEN' ELSE 'PARTIALLY_CONSUMED' END;
                UPDATE accounting.gl_inventory_cost_lots
                SET remaining_qty_minor = v_new_qty, remaining_cost_minor = v_new_cost,
                    realized_pnl_minor = realized_pnl_minor - COALESCE(v_mv.realized_pnl_minor, 0),
                    lot_status = v_new_status
                WHERE lot_id = v_lot.lot_id;
                INSERT INTO accounting.gl_inventory_lot_movements (
                    lot_id, batch_id, movement_type, movement_date,
                    qty_delta_minor, cost_basis_delta_minor, realized_pnl_minor,
                    qty_after_minor, cost_after_minor,
                    reverses_movement_id, maker_id, idempotency_key, memo
                ) VALUES (
                    v_lot.lot_id, v_rev_child_id, 'REVERSAL_RESTORE', v_rev_post_date,
                    abs(v_mv.qty_delta_minor), abs(v_mv.cost_basis_delta_minor),
                    CASE WHEN v_mv.realized_pnl_minor IS NOT NULL THEN -v_mv.realized_pnl_minor ELSE NULL END,
                    v_new_qty, v_new_cost,
                    v_mv.movement_id, btrim(p_maker_id), p_idempotency_key || '::REV_LOT::' || v_mv.movement_id::text,
                    'Auto-restored by overlay reversal of batch ' || v_child.batch_id
                );
            END IF;
        END LOOP;
        PERFORM set_config('bss.inv_lot_internal_write', '0', true);
    END LOOP;

    RETURN v_rev_base_id;
END;
$$;

-- ============================================================================
-- SECTION 7: [P1-01] `fn_post_fcy_settlement_with_fx` LEGAL-ENTITY LCY,
--            AUTHORITATIVE `business_date`, & IDEMPOTENT REPLAY
-- ============================================================================

CREATE OR REPLACE FUNCTION accounting.fn_post_fcy_settlement_with_fx(
    p_office_code          TEXT,
    p_posting_date         DATE,
    p_value_date           DATE,
    p_direction            TEXT,
    p_fcy_account_code     TEXT,
    p_fcy_currency_code    TEXT,
    p_fcy_amount_minor     BIGINT,
    p_lcy_account_code     TEXT,
    p_lcy_currency_code    TEXT,
    p_spot_lcy_minor       BIGINT,
    p_settlement_lcy_minor BIGINT,
    p_fund_pool_code       TEXT,
    p_fx_pair_ref          TEXT,
    p_idempotency_key      TEXT,
    p_maker_id             TEXT,
    p_checker_id           TEXT,
    p_memo                 TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = accounting, ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_batch_id     BIGINT;
    v_fcy_id       BIGINT;
    v_lcy_id       BIGINT;
    v_pos_id       BIGINT;
    v_eq_id        BIGINT;
    v_gain_id      BIGINT;
    v_loss_id      BIGINT;
    v_fcy_fc       TEXT;
    v_lcy_fc       TEXT;
    v_pnl          BIGINT;
    v_pnl_code     TEXT;
    v_ln_no        INT := 0;
    v_jurisdiction TEXT;
    v_base_ccy     TEXT;
    v_biz_date     DATE;
    v_existing     RECORD;
    v_line_cnt     INT;
BEGIN
    IF p_direction NOT IN ('BUY_FCY', 'SELL_FCY') THEN
        RAISE EXCEPTION 'INVALID_FX_DIRECTION: % (expected BUY_FCY or SELL_FCY).', p_direction;
    END IF;
    IF p_value_date <> p_posting_date THEN
        RAISE EXCEPTION 'SHARF_TAQABUDH_VIOLATION: DSN-MUI 28/2002 requires spot FX value_date (%) = posting_date (%). Forward/NDF prohibited.',
            p_value_date, p_posting_date;
    END IF;
    IF p_fcy_currency_code = p_lcy_currency_code THEN
        RAISE EXCEPTION 'INVALID_FX_PAIR: FCY (%) and LCY (%) must differ.', p_fcy_currency_code, p_lcy_currency_code;
    END IF;
    IF p_fcy_amount_minor <= 0 OR p_spot_lcy_minor <= 0 OR p_settlement_lcy_minor <= 0 THEN
        RAISE EXCEPTION 'INVALID_FX_AMOUNT: all FX amounts must be > 0.';
    END IF;
    IF p_fund_pool_code = 'SOCIAL_FUND' THEN
        RAISE EXCEPTION 'SOCIAL_FUND_FX_FORBIDDEN: SOCIAL_FUND cannot execute commercial FX spot trading.';
    END IF;
    IF NULLIF(btrim(p_maker_id), '') IS NULL
       OR NULLIF(btrim(p_checker_id), '') IS NULL
       OR btrim(p_checker_id) = btrim(p_maker_id) THEN
        RAISE EXCEPTION 'FX_4EYES_REQUIRED: distinct non-blank maker_id and checker_id required.';
    END IF;

    -- [P1-01] Verify office legal-entity functional base currency & authoritative business_date
    SELECT o.jurisdiction_code, le.base_currency_code
    INTO v_jurisdiction, v_base_ccy
    FROM ref_data.offices o
    JOIN ref_data.legal_entities le ON le.entity_code = o.legal_entity_code
    WHERE o.office_code = p_office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', p_office_code;
    END IF;
    IF p_lcy_currency_code <> v_base_ccy THEN
        RAISE EXCEPTION 'FX_LCY_MISMATCH: office % functional currency is %, got p_lcy_currency_code=%.',
            p_office_code, v_base_ccy, p_lcy_currency_code;
    END IF;
    v_biz_date := ref_data.fn_current_business_date(v_jurisdiction);

    IF p_direction = 'BUY_FCY' THEN
        v_pnl := p_spot_lcy_minor - p_settlement_lcy_minor;
    ELSE
        v_pnl := p_settlement_lcy_minor - p_spot_lcy_minor;
    END IF;
    v_pnl_code := CASE WHEN v_pnl > 0 THEN '524100' WHEN v_pnl < 0 THEN '711400' ELSE NULL END;

    -- [P1-01] Idempotent replay check
    SELECT batch_id, source_ref_id, posting_date
    INTO v_existing
    FROM accounting.gl_journal_batches
    WHERE ledger_code = 'BASE_0L' AND idempotency_key = p_idempotency_key;
    IF FOUND THEN
        IF v_existing.source_ref_id IS DISTINCT FROM p_fx_pair_ref OR v_existing.posting_date <> p_posting_date THEN
            RAISE EXCEPTION 'IDEMPOTENCY_CONFLICT: idempotency_key % already used with different FX parameters.', p_idempotency_key;
        END IF;
        SELECT COUNT(*)::int INTO v_line_cnt FROM accounting.gl_journal_lines WHERE batch_id = v_existing.batch_id;
        RETURN jsonb_build_object(
            'idempotent_replay', TRUE,
            'batch_id', v_existing.batch_id,
            'direction', p_direction,
            'fx_pnl_minor', v_pnl,
            'fx_pnl_gl_code', v_pnl_code,
            'lines_posted', v_line_cnt
        );
    END IF;

    SELECT id, fund_class INTO v_fcy_id, v_fcy_fc FROM accounting.gl_accounts WHERE gl_code = p_fcy_account_code;
    SELECT id, fund_class INTO v_lcy_id, v_lcy_fc FROM accounting.gl_accounts WHERE gl_code = p_lcy_account_code;
    SELECT id INTO v_pos_id  FROM accounting.gl_accounts WHERE gl_code = '831100';
    SELECT id INTO v_eq_id   FROM accounting.gl_accounts WHERE gl_code = '831200';
    SELECT id INTO v_gain_id FROM accounting.gl_accounts WHERE gl_code = '524100';
    SELECT id INTO v_loss_id FROM accounting.gl_accounts WHERE gl_code = '711400';

    IF v_fcy_id IS NULL OR v_lcy_id IS NULL THEN
        RAISE EXCEPTION 'GL_ACCOUNT_NOT_FOUND: FCY (%) or LCY (%) account missing.', p_fcy_account_code, p_lcy_account_code;
    END IF;
    IF v_fcy_fc IN ('SOCIAL_BAITUL_MAAL', 'OFF_BS_ADMIN') OR v_lcy_fc IN ('SOCIAL_BAITUL_MAAL', 'OFF_BS_ADMIN') THEN
        RAISE EXCEPTION 'FX_FUND_CLASS_FORBIDDEN: FX settlement accounts must be commercial on-BS.';
    END IF;

    INSERT INTO accounting.gl_journal_batches (
        ledger_code, posting_date, value_date, business_date,
        idempotency_key, source_module, source_ref_id, status, is_manual,
        maker_id, checker_id, description
    ) VALUES (
        'BASE_0L', p_posting_date, p_value_date, v_biz_date,
        p_idempotency_key, 'TREASURY', p_fx_pair_ref, 'POSTED', FALSE,
        btrim(p_maker_id), btrim(p_checker_id),
        COALESCE(p_memo, 'T24 Spot Sharf FX ' || p_direction || ' ' || p_fcy_currency_code || '/' || p_lcy_currency_code)
    ) RETURNING batch_id INTO v_batch_id;

    IF p_direction = 'BUY_FCY' THEN
        v_ln_no := v_ln_no + 1;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref, memo)
        VALUES (v_batch_id, v_ln_no, p_office_code, v_fcy_id, p_fcy_currency_code,  p_fcy_amount_minor,  p_spot_lcy_minor, p_fund_pool_code, p_fx_pair_ref, 'BUY FCY received');
        v_ln_no := v_ln_no + 1;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref, memo)
        VALUES (v_batch_id, v_ln_no, p_office_code, v_pos_id, p_fcy_currency_code, -p_fcy_amount_minor, -p_spot_lcy_minor, p_fund_pool_code, p_fx_pair_ref, 'T24 FX Position');
        v_ln_no := v_ln_no + 1;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref, memo)
        VALUES (v_batch_id, v_ln_no, p_office_code, v_eq_id,  p_lcy_currency_code,  p_spot_lcy_minor,       p_spot_lcy_minor,       p_fund_pool_code, p_fx_pair_ref, 'T24 FX Equivalence');
        v_ln_no := v_ln_no + 1;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref, memo)
        VALUES (v_batch_id, v_ln_no, p_office_code, v_lcy_id, p_lcy_currency_code, -p_settlement_lcy_minor, -p_settlement_lcy_minor, p_fund_pool_code, p_fx_pair_ref, 'BUY FCY LCY paid');
    ELSE
        v_ln_no := v_ln_no + 1;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref, memo)
        VALUES (v_batch_id, v_ln_no, p_office_code, v_fcy_id, p_fcy_currency_code, -p_fcy_amount_minor, -p_spot_lcy_minor, p_fund_pool_code, p_fx_pair_ref, 'SELL FCY delivered');
        v_ln_no := v_ln_no + 1;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref, memo)
        VALUES (v_batch_id, v_ln_no, p_office_code, v_pos_id, p_fcy_currency_code,  p_fcy_amount_minor,  p_spot_lcy_minor, p_fund_pool_code, p_fx_pair_ref, 'T24 FX Position');
        v_ln_no := v_ln_no + 1;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref, memo)
        VALUES (v_batch_id, v_ln_no, p_office_code, v_eq_id,  p_lcy_currency_code, -p_spot_lcy_minor,      -p_spot_lcy_minor,       p_fund_pool_code, p_fx_pair_ref, 'T24 FX Equivalence');
        v_ln_no := v_ln_no + 1;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref, memo)
        VALUES (v_batch_id, v_ln_no, p_office_code, v_lcy_id, p_lcy_currency_code,  p_settlement_lcy_minor, p_settlement_lcy_minor, p_fund_pool_code, p_fx_pair_ref, 'SELL FCY LCY received');
    END IF;

    IF v_pnl > 0 THEN
        v_ln_no := v_ln_no + 1;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref, memo)
        VALUES (v_batch_id, v_ln_no, p_office_code, v_gain_id, p_lcy_currency_code, -v_pnl, -v_pnl, p_fund_pool_code, p_fx_pair_ref, 'Realized Sharf FX gain');
    ELSIF v_pnl < 0 THEN
        v_ln_no := v_ln_no + 1;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref, memo)
        VALUES (v_batch_id, v_ln_no, p_office_code, v_loss_id, p_lcy_currency_code, abs(v_pnl), abs(v_pnl), p_fund_pool_code, p_fx_pair_ref, 'Realized Sharf FX loss');
    END IF;

    RETURN jsonb_build_object(
        'idempotent_replay', FALSE,
        'batch_id', v_batch_id,
        'direction', p_direction,
        'fx_pnl_minor', v_pnl,
        'fx_pnl_gl_code', v_pnl_code,
        'lines_posted', v_ln_no
    );
END;
$$;

-- ============================================================================
-- SECTION 8: [P2-01 + P2-02 + P2-03] RESTRICTIVE RLS, HEADER ASSERTION GUARD,
--            & CONTEXT / JOURNAL DRAWER COMPLETENESS
-- ============================================================================

-- [P2-02] Validate inputs & reject HEADER account with p_include_subtree = FALSE
CREATE OR REPLACE FUNCTION accounting.fn_assert_gl_account_balance(
    p_ledger_code           TEXT,
    p_office_code           TEXT,
    p_gl_account_code       TEXT,
    p_currency_code         TEXT,
    p_as_of_date            DATE,
    p_expected_signed_minor BIGINT,
    p_asserted_by           TEXT,
    p_include_subtree       BOOLEAN DEFAULT FALSE,
    p_fund_pool_code        TEXT DEFAULT NULL,
    p_notes                 TEXT DEFAULT NULL,
    p_raise_on_fail         BOOLEAN DEFAULT TRUE
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = accounting, ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_acc          RECORD;
    v_actual       BIGINT;
    v_status       TEXT;
    v_assertion_id UUID;
BEGIN
    IF p_ledger_code IS NULL OR p_office_code IS NULL OR p_currency_code IS NULL
       OR p_as_of_date IS NULL OR p_expected_signed_minor IS NULL
       OR NULLIF(btrim(p_asserted_by), '') IS NULL THEN
        RAISE EXCEPTION 'INVALID_ASSERTION_INPUT: ledger, office, currency, as_of_date, expected, and asserted_by are required.';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM accounting.gl_ledgers WHERE ledger_code = p_ledger_code) THEN
        RAISE EXCEPTION 'LEDGER_NOT_FOUND: %', p_ledger_code;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM ref_data.offices WHERE office_code = p_office_code) THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: %', p_office_code;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM ref_data.currencies WHERE currency_code = p_currency_code) THEN
        RAISE EXCEPTION 'CURRENCY_NOT_FOUND: %', p_currency_code;
    END IF;

    SELECT id, gl_code, hierarchy, account_usage INTO v_acc
    FROM accounting.gl_accounts
    WHERE gl_code = p_gl_account_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'GL_ACCOUNT_NOT_FOUND: %', p_gl_account_code;
    END IF;
    IF v_acc.account_usage = 'HEADER' AND NOT COALESCE(p_include_subtree, FALSE) THEN
        RAISE EXCEPTION 'HEADER_ACCOUNT_REQUIRES_SUBTREE: account % is HEADER; pass p_include_subtree = TRUE.', p_gl_account_code;
    END IF;

    SELECT COALESCE(SUM(l.amount_minor), 0)::bigint
    INTO v_actual
    FROM accounting.gl_journal_lines l
    JOIN accounting.gl_journal_batches b ON b.batch_id = l.batch_id
    JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
    WHERE b.status IN ('POSTED', 'REVERSED')
      AND b.posting_date <= p_as_of_date
      AND (
          (p_ledger_code = 'BASE_0L' AND b.ledger_code = 'BASE_0L')
          OR (p_ledger_code <> 'BASE_0L' AND b.ledger_code IN ('BASE_0L', p_ledger_code))
      )
      AND l.office_code = p_office_code
      AND l.currency_code = p_currency_code
      AND (p_fund_pool_code IS NULL OR l.fund_pool_code = p_fund_pool_code)
      AND (
          (COALESCE(p_include_subtree, FALSE) AND a.hierarchy <@ v_acc.hierarchy)
          OR (NOT COALESCE(p_include_subtree, FALSE) AND a.id = v_acc.id)
      );

    v_status := CASE WHEN v_actual = p_expected_signed_minor THEN 'PASS' ELSE 'FAIL' END;

    IF v_status = 'FAIL' AND p_raise_on_fail THEN
        RAISE EXCEPTION 'BALANCE_ASSERTION_FAILED: ledger=% office=% acct=% (subtree=%) ccy=% as_of=% expected=% actual=% variance=% (zero tolerance).',
            p_ledger_code, p_office_code, p_gl_account_code, COALESCE(p_include_subtree, FALSE), p_currency_code,
            p_as_of_date, p_expected_signed_minor, v_actual, (v_actual - p_expected_signed_minor);
    END IF;

    INSERT INTO accounting.gl_balance_assertions (
        ledger_code, office_code, gl_account_id, currency_code, fund_pool_code,
        as_of_date, include_subtree, expected_signed_minor, actual_signed_minor,
        assertion_status, tolerance_minor, asserted_by, notes
    ) VALUES (
        p_ledger_code, p_office_code, v_acc.id, p_currency_code, p_fund_pool_code,
        p_as_of_date, COALESCE(p_include_subtree, FALSE), p_expected_signed_minor, v_actual,
        v_status, 0, btrim(p_asserted_by), p_notes
    ) RETURNING assertion_id INTO v_assertion_id;

    RETURN jsonb_build_object(
        'assertion_id', v_assertion_id,
        'assertion_status', v_status,
        'expected_signed_minor', p_expected_signed_minor,
        'actual_signed_minor', v_actual,
        'variance_minor', (v_actual - p_expected_signed_minor),
        'include_subtree', COALESCE(p_include_subtree, FALSE)
    );
END;
$$;

-- [P2-03] Fix `INAU` draft `before_signed_minor` in `fn_get_batch_impact_context`
CREATE OR REPLACE FUNCTION reporting.fn_get_batch_impact_context(
    p_batch_id BIGINT
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY INVOKER
SET search_path = reporting, accounting, pg_catalog
AS $$
DECLARE
    v_batch  RECORD;
    v_scopes JSONB;
BEGIN
    SELECT batch_id, ledger_code, posting_date, value_date, business_date,
           recorded_at, approved_at, status, source_module, source_ref_id,
           gl_posting_template_code, reverses_batch_id, parent_base_batch_id, description
    INTO v_batch
    FROM accounting.gl_journal_batches
    WHERE batch_id = p_batch_id;

    IF NOT FOUND THEN
        RETURN NULL;
    END IF;

    WITH batch_delta AS (
        SELECT l.office_code, l.gl_account_id, a.gl_code, a.name AS account_name,
               l.currency_code, l.fund_pool_code,
               SUM(l.amount_minor)::bigint AS delta_signed_minor
        FROM accounting.gl_journal_lines l
        JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
        WHERE l.batch_id = p_batch_id
        GROUP BY l.office_code, l.gl_account_id, a.gl_code, a.name, l.currency_code, l.fund_pool_code
    ),
    prior_bal AS (
        SELECT d.office_code, d.gl_account_id, d.currency_code, d.fund_pool_code,
               COALESCE((
                   SELECT SUM(l2.amount_minor)::bigint
                   FROM accounting.gl_journal_lines l2
                   JOIN accounting.gl_journal_batches b2 ON b2.batch_id = l2.batch_id
                   WHERE l2.office_code = d.office_code
                     AND l2.gl_account_id = d.gl_account_id
                     AND l2.currency_code = d.currency_code
                     AND l2.fund_pool_code = d.fund_pool_code
                     AND b2.status IN ('POSTED', 'REVERSED')
                     AND (
                         (v_batch.ledger_code = 'BASE_0L' AND b2.ledger_code = 'BASE_0L')
                         OR (v_batch.ledger_code <> 'BASE_0L' AND b2.ledger_code IN ('BASE_0L', v_batch.ledger_code))
                     )
                     AND (
                         (v_batch.status = 'INAU' AND b2.posting_date <= v_batch.posting_date)
                         OR (
                             v_batch.status <> 'INAU'
                             AND (
                                 b2.posting_date < v_batch.posting_date
                                 OR (b2.posting_date = v_batch.posting_date AND b2.batch_id < p_batch_id)
                             )
                         )
                     )
               ), 0)::bigint AS before_signed_minor
        FROM batch_delta d
    )
    SELECT COALESCE(jsonb_agg(jsonb_build_object(
        'office_code', d.office_code,
        'gl_code', d.gl_code,
        'account_name', d.account_name,
        'currency_code', d.currency_code,
        'fund_pool_code', d.fund_pool_code,
        'before_signed_minor', p.before_signed_minor,
        'delta_signed_minor', d.delta_signed_minor,
        'after_signed_minor', (p.before_signed_minor + d.delta_signed_minor)
    ) ORDER BY d.office_code, d.gl_code, d.currency_code, d.fund_pool_code), '[]'::jsonb)
    INTO v_scopes
    FROM batch_delta d
    JOIN prior_bal p
      ON p.office_code = d.office_code
     AND p.gl_account_id = d.gl_account_id
     AND p.currency_code = d.currency_code
     AND p.fund_pool_code = d.fund_pool_code;

    RETURN jsonb_build_object(
        'batch_id', v_batch.batch_id,
        'ledger_code', v_batch.ledger_code,
        'posting_date', v_batch.posting_date,
        'value_date', v_batch.value_date,
        'business_date', v_batch.business_date,
        'recorded_at', v_batch.recorded_at,
        'approved_at', v_batch.approved_at,
        'status', v_batch.status,
        'source_module', v_batch.source_module,
        'source_ref_id', v_batch.source_ref_id,
        'gl_posting_template_code', v_batch.gl_posting_template_code,
        'reverses_batch_id', v_batch.reverses_batch_id,
        'parent_base_batch_id', v_batch.parent_base_batch_id,
        'description', v_batch.description,
        'impacts', v_scopes
    );
END;
$$;

-- [P2-03] Include linked EXT_* overlays and reversals regardless of their source_module / source_ref_id
CREATE OR REPLACE FUNCTION reporting.fn_get_journal_by_reference(
    p_source_module TEXT,
    p_source_ref_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY INVOKER
SET search_path = reporting, accounting, pg_catalog
AS $$
DECLARE
    v_batches JSONB;
BEGIN
    WITH anchors AS (
        SELECT b0.batch_id
        FROM accounting.gl_journal_batches b0
        WHERE b0.source_module = p_source_module
          AND b0.source_ref_id = p_source_ref_id
    ),
    rev_bases AS (
        SELECT r0.batch_id
        FROM accounting.gl_journal_batches r0
        WHERE r0.reverses_batch_id IN (SELECT batch_id FROM anchors)
    )
    SELECT COALESCE(jsonb_agg(jsonb_build_object(
        'batch_id', b.batch_id,
        'ledger_code', b.ledger_code,
        'posting_date', b.posting_date,
        'value_date', b.value_date,
        'business_date', b.business_date,
        'status', b.status,
        'parent_base_batch_id', b.parent_base_batch_id,
        'reverses_batch_id', b.reverses_batch_id,
        'description', b.description,
        'lines', (
            SELECT COALESCE(jsonb_agg(jsonb_build_object(
                'line_no', l.line_no,
                'office_code', l.office_code,
                'gl_code', a.gl_code,
                'account_name', a.name,
                'currency_code', l.currency_code,
                'amount_minor', l.amount_minor,
                'lcy_amount_minor', l.lcy_amount_minor,
                'fund_pool_code', l.fund_pool_code,
                'open_item_ref', l.open_item_ref,
                'memo', l.memo
            ) ORDER BY l.line_no), '[]'::jsonb)
            FROM accounting.gl_journal_lines l
            JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
            WHERE l.batch_id = b.batch_id
        ),
        'cash_realization_count', (
            SELECT COUNT(*)::int FROM accounting.gl_cash_realization_events e
            WHERE e.accrual_batch_id = b.batch_id OR e.settlement_batch_id = b.batch_id
        )
    ) ORDER BY (b.ledger_code <> 'BASE_0L'), b.batch_id), '[]'::jsonb)
    INTO v_batches
    FROM accounting.gl_journal_batches b
    WHERE b.batch_id IN (SELECT batch_id FROM anchors)
       OR b.parent_base_batch_id IN (SELECT batch_id FROM anchors)
       OR b.reverses_batch_id IN (SELECT batch_id FROM anchors)
       OR b.parent_base_batch_id IN (SELECT batch_id FROM rev_bases);

    RETURN jsonb_build_object(
        'source_module', p_source_module,
        'source_ref_id', p_source_ref_id,
        'batch_count', jsonb_array_length(v_batches),
        'batches', v_batches
    );
END;
$$;

-- [P2-01] Add explicit RESTRICTIVE active-actor & deny-office guardrails
DO $$
DECLARE
    v_tbl TEXT;
BEGIN
    FOREACH v_tbl IN ARRAY ARRAY[
        'gl_module_period_locks',
        'gl_inventory_cost_lots',
        'gl_valuation_snapshots',
        'gl_balance_assertions',
        'gl_cash_realization_events',
        'gl_journal_lines',
        'gl_journal_batches'
    ] LOOP
        EXECUTE format('DROP POLICY IF EXISTS p_restrict_active_actor ON accounting.%I', v_tbl);
        EXECUTE format(
            'CREATE POLICY p_restrict_active_actor ON accounting.%I AS RESTRICTIVE FOR SELECT TO app_core_runtime USING ((SELECT security_iam.fn_current_actor_is_active()))',
            v_tbl
        );
    END LOOP;

    FOREACH v_tbl IN ARRAY ARRAY[
        'gl_module_period_locks',
        'gl_inventory_cost_lots',
        'gl_valuation_snapshots',
        'gl_balance_assertions',
        'gl_cash_realization_events',
        'gl_journal_lines'
    ] LOOP
        EXECUTE format('DROP POLICY IF EXISTS p_restrict_deny_office ON accounting.%I', v_tbl);
        EXECUTE format(
            'CREATE POLICY p_restrict_deny_office ON accounting.%I AS RESTRICTIVE FOR SELECT TO app_core_runtime USING (NOT (SELECT security_iam.fn_actor_denied_office(office_code)))',
            v_tbl
        );
    END LOOP;
END;
$$;

-- Re-affirm strict least-privilege EXECUTE / SELECT grants
REVOKE ALL ON FUNCTION accounting.fn_assert_gl_batch_balanced() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
GRANT EXECUTE ON FUNCTION accounting.fn_assert_gl_batch_balanced() TO postgres, service_role;

REVOKE ALL ON FUNCTION accounting.fn_guard_module_period_lock() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION accounting.fn_validate_gl_line_insert() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION accounting.fn_guard_gl_batch_mutation() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION accounting.fn_block_inv_lot_movement_mutation() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION accounting.fn_guard_valuation_snapshot() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION accounting.fn_guard_cash_realization_event() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;

REVOKE ALL ON FUNCTION accounting.fn_book_inventory_lot_movement(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, SMALLINT, TEXT, DATE, BIGINT, BIGINT, BIGINT, TEXT, BIGINT, BIGINT, TEXT, TEXT, TEXT)
    FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
GRANT EXECUTE ON FUNCTION accounting.fn_book_inventory_lot_movement(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, SMALLINT, TEXT, DATE, BIGINT, BIGINT, BIGINT, TEXT, BIGINT, BIGINT, TEXT, TEXT, TEXT)
    TO postgres, service_role;

REVOKE ALL ON FUNCTION accounting.fn_assert_gl_account_balance(TEXT, TEXT, TEXT, TEXT, DATE, BIGINT, TEXT, BOOLEAN, TEXT, TEXT, BOOLEAN)
    FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
GRANT EXECUTE ON FUNCTION accounting.fn_assert_gl_account_balance(TEXT, TEXT, TEXT, TEXT, DATE, BIGINT, TEXT, BOOLEAN, TEXT, TEXT, BOOLEAN)
    TO postgres, service_role;

REVOKE ALL ON FUNCTION accounting.fn_record_cash_realization(BIGINT, BIGINT, DATE, BIGINT, BIGINT, TEXT, TEXT, TEXT)
    FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
GRANT EXECUTE ON FUNCTION accounting.fn_record_cash_realization(BIGINT, BIGINT, DATE, BIGINT, BIGINT, TEXT, TEXT, TEXT)
    TO postgres, service_role;

REVOKE ALL ON FUNCTION accounting.fn_reverse_gl_batch(BIGINT, TEXT, TEXT, TEXT, TEXT, BOOLEAN)
    FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
GRANT EXECUTE ON FUNCTION accounting.fn_reverse_gl_batch(BIGINT, TEXT, TEXT, TEXT, TEXT, BOOLEAN)
    TO postgres, service_role;

REVOKE ALL ON FUNCTION accounting.fn_post_fcy_settlement_with_fx(TEXT, DATE, DATE, TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT, BIGINT, BIGINT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT)
    FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
GRANT EXECUTE ON FUNCTION accounting.fn_post_fcy_settlement_with_fx(TEXT, DATE, DATE, TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT, BIGINT, BIGINT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT)
    TO postgres, service_role;

REVOKE ALL ON reporting.v_inventory_lot_mtm_valuation FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT SELECT ON reporting.v_inventory_lot_mtm_valuation TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION reporting.fn_report_mudharabah_cash_pool(TEXT, TEXT, DATE, DATE, TEXT) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION reporting.fn_report_mudharabah_cash_pool(TEXT, TEXT, DATE, DATE, TEXT) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION reporting.fn_get_batch_impact_context(BIGINT) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION reporting.fn_get_batch_impact_context(BIGINT) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION reporting.fn_get_journal_by_reference(TEXT, TEXT) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION reporting.fn_get_journal_by_reference(TEXT, TEXT) TO app_core_runtime, service_role, postgres;

COMMIT;
