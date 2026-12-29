-- ============================================================================
-- SLICE 019: DETERMINISTIC RECONCILIATION ENGINE + FUND LINEAGE +
--            SYNCHRONOUS BALANCE MONITORS (`Wave 2A-1 Part 2: Blnk + Formance`)
-- Targets: PostgreSQL 17.12 (Supabase `bss-core-banking`)
-- Adds 10 strictly acyclic T1 `accounting` tables (`250 -> 260`, `missing_rls = 0`):
--   Reconciliation Engine (6 tables):
--     1. `accounting.recon_matching_rules`      (4 canonical rules seeded)
--     2. `accounting.recon_statement_imports`   (MT940/CAMT.053/BI-FAST/QRIS/Vault headers)
--     3. `accounting.recon_external_entries`    (immutable external statement lines)
--     4. `accounting.recon_runs`                (statement, sub-ledger<->GL, & RAK runs)
--     5. `accounting.recon_matches`             (1:1, 1:N, N:1 w/ 4 partial UNIQUE indexes)
--     6. `accounting.recon_exceptions`          (WAIVED_4EYES / ADJUSTMENT_POSTED guards)
--   Fund Lineage Engine (2 tables + 1 reporting view):
--     7. `accounting.gl_fund_lots`              (FIFO_RESTRICTED, LOCKED_CORPUS, PROPORTIONAL_HAMILTON)
--     8. `accounting.gl_fund_lot_allocations`   (strictly append-only lot consumption ledger)
--     +  `reporting.v_fund_lineage_pool_attribution` (`security_invoker = true`)
--   Balance Monitors (2 tables + synchronous trigger):
--     9. `accounting.gl_balance_monitors`       (EDGE / LEVEL threshold definitions)
--    10. `accounting.gl_balance_monitor_events` (immutable breach/recovery event log)
--
-- Also:
--   - Widens `platform_ops.user_notifications.category` CHECK in-place (+0 tables in `platform_ops`!)
--   - Adds `lineage_policy` column on `accounting.gl_accounts`
--   - Wires `fn_apply_line_to_fund_lineage` into GL posting triggers (preserves exact `018_verify` CHECK 5 tokens!)
--   - ZERO physical FKs from `accounting` outside `('accounting', 'ref_data')`
--   - Account `262100` is ALWAYS `صندوق الأموال الخيرية (Dana Kebajikan)`
-- ============================================================================

BEGIN;
SET LOCAL search_path = accounting, ref_data, security_iam, platform_ops, funding, financing, social_finance, product_factory, reporting, extensions, public, pg_catalog;

-- ============================================================================
-- SECTION 1: WIDEN `platform_ops.user_notifications.category` CHECK IN-PLACE
-- (Zero new tables in `platform_ops`; preserves `platform_ops = 16`!)
-- ============================================================================

ALTER TABLE platform_ops.user_notifications
    DROP CONSTRAINT IF EXISTS user_notifications_category_check;

ALTER TABLE platform_ops.user_notifications
    ADD CONSTRAINT user_notifications_category_check
    CHECK (category IN (
        'APPROVAL_4EYES', 'WAKALAH_15D_SLA', 'EWS_COVENANT',
        'BULLION_RECON', 'BULK_IMPORT', 'SYSTEM_COB',
        'BALANCE_MONITOR', 'GL_RECON_VARIANCE'
    ));

-- ============================================================================
-- SECTION 2: DETERMINISTIC RECONCILIATION ENGINE (6 TABLES + 2 FUNCTIONS)
-- ============================================================================

-- 2.1 Matching Rules
CREATE TABLE IF NOT EXISTS accounting.recon_matching_rules (
    rule_code              TEXT PRIMARY KEY CHECK (rule_code ~ '^[A-Z0-9_]+$'),
    rule_name              TEXT NOT NULL,
    match_cardinality      TEXT NOT NULL CHECK (match_cardinality IN ('ONE_TO_ONE', 'ONE_TO_MANY', 'MANY_TO_ONE')),
    match_on_reference     BOOLEAN NOT NULL DEFAULT TRUE,
    match_on_amount_exact  BOOLEAN NOT NULL DEFAULT TRUE,
    amount_tolerance_minor BIGINT NOT NULL DEFAULT 0 CHECK (amount_tolerance_minor >= 0),
    date_window_days       INT NOT NULL DEFAULT 30 CHECK (date_window_days >= 0 AND date_window_days <= 366),
    max_aging_days         INT NOT NULL DEFAULT 180 CHECK (max_aging_days >= 0),
    require_sign_mirror    BOOLEAN NOT NULL DEFAULT TRUE,
    is_active              BOOLEAN NOT NULL DEFAULT TRUE,
    created_at             TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

DROP TRIGGER IF EXISTS trg_recon_rule_no_delete ON accounting.recon_matching_rules;
CREATE TRIGGER trg_recon_rule_no_delete
    BEFORE DELETE ON accounting.recon_matching_rules
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_block_audit_erasure();

-- 2.2 External Statement Imports (Header)
CREATE TABLE IF NOT EXISTS accounting.recon_statement_imports (
    import_id             UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
    office_code           TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path         extensions.ltree NOT NULL,
    source_channel        TEXT NOT NULL CHECK (source_channel IN (
        'NOSTRO_MT940', 'NOSTRO_CAMT053', 'BI_FAST', 'QRIS', 'SWIFT', 'CASH_VAULT_COUNT', 'MANUAL_CSV'
    )),
    gl_account_id         BIGINT NOT NULL REFERENCES accounting.gl_accounts(id) ON DELETE RESTRICT,
    currency_code         TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    statement_date        DATE NOT NULL,
    statement_ref         TEXT NOT NULL,
    file_sha256_hex       TEXT CHECK (file_sha256_hex IS NULL OR file_sha256_hex ~ '^[0-9a-f]{64}$'),
    opening_balance_minor BIGINT NOT NULL DEFAULT 0,
    closing_balance_minor BIGINT NOT NULL DEFAULT 0,
    line_count            INT NOT NULL DEFAULT 0 CHECK (line_count >= 0),
    status                TEXT NOT NULL DEFAULT 'IMPORTED' CHECK (status IN (
        'IMPORTED', 'RECONCILING', 'RECONCILED', 'EXCEPTION_OPEN', 'SUPERSEDED'
    )),
    imported_by           TEXT NOT NULL DEFAULT 'SYSTEM',
    created_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (source_channel, gl_account_id, currency_code, statement_date, statement_ref)
);

CREATE INDEX IF NOT EXISTS idx_recon_imp_org
    ON accounting.recon_statement_imports USING GIST (home_org_path);
CREATE INDEX IF NOT EXISTS idx_recon_imp_acct_dt
    ON accounting.recon_statement_imports (gl_account_id, currency_code, statement_date);

CREATE OR REPLACE FUNCTION accounting.fn_stamp_accounting_org_path()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, ref_data, extensions, pg_catalog
AS $$
BEGIN
    IF NEW.office_code IS NOT NULL THEN
        SELECT org_path INTO NEW.home_org_path
        FROM ref_data.offices
        WHERE office_code = NEW.office_code;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', NEW.office_code;
        END IF;
    ELSE
        NEW.home_org_path := NULL;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_recon_imp_org ON accounting.recon_statement_imports;
CREATE TRIGGER trg_recon_imp_org
    BEFORE INSERT OR UPDATE OF office_code ON accounting.recon_statement_imports
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_stamp_accounting_org_path();

DROP TRIGGER IF EXISTS trg_recon_imp_no_delete ON accounting.recon_statement_imports;
CREATE TRIGGER trg_recon_imp_no_delete
    BEFORE DELETE ON accounting.recon_statement_imports
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_block_audit_erasure();

-- 2.3 External Statement Entries (Immutable Lines)
CREATE TABLE IF NOT EXISTS accounting.recon_external_entries (
    ext_entry_id        UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
    import_id           UUID NOT NULL REFERENCES accounting.recon_statement_imports(import_id) ON DELETE RESTRICT,
    line_no             INT NOT NULL CHECK (line_no >= 1),
    value_date          DATE NOT NULL,
    booking_date        DATE NOT NULL,
    currency_code       TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    signed_amount_minor BIGINT NOT NULL CHECK (signed_amount_minor <> 0),
    reference_code      TEXT,
    batch_ref_code      TEXT,
    counterparty_name   TEXT,
    narrative           TEXT,
    payload_hash_hex    TEXT,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (import_id, line_no)
);

CREATE INDEX IF NOT EXISTS idx_recon_ext_ref
    ON accounting.recon_external_entries (import_id, reference_code)
    WHERE reference_code IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_recon_ext_batch_ref
    ON accounting.recon_external_entries (import_id, batch_ref_code)
    WHERE batch_ref_code IS NOT NULL;

CREATE OR REPLACE FUNCTION accounting.fn_guard_recon_ext_entry()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, pg_catalog
AS $$
DECLARE
    v_imp_ccy TEXT;
BEGIN
    IF TG_OP IN ('UPDATE', 'DELETE') THEN
        RAISE EXCEPTION 'NO_AUDIT_ERASURE: accounting.recon_external_entries is strictly immutable.'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    SELECT currency_code INTO v_imp_ccy
    FROM accounting.recon_statement_imports
    WHERE import_id = NEW.import_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'RECON_IMPORT_NOT_FOUND: import_id % does not exist.', NEW.import_id;
    END IF;
    IF NEW.currency_code <> v_imp_ccy THEN
        RAISE EXCEPTION 'RECON_CURRENCY_MISMATCH: external entry currency % <> import currency %.',
            NEW.currency_code, v_imp_ccy;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_recon_ext_guard ON accounting.recon_external_entries;
CREATE TRIGGER trg_recon_ext_guard
    BEFORE INSERT OR UPDATE OR DELETE ON accounting.recon_external_entries
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_guard_recon_ext_entry();

CREATE OR REPLACE FUNCTION accounting.fn_trg_recon_ext_bump_count()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, pg_catalog
AS $$
BEGIN
    UPDATE accounting.recon_statement_imports
    SET line_count = line_count + 1,
        updated_at = clock_timestamp()
    WHERE import_id = NEW.import_id;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_recon_ext_bump_count ON accounting.recon_external_entries;
CREATE TRIGGER trg_recon_ext_bump_count
    AFTER INSERT ON accounting.recon_external_entries
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_trg_recon_ext_bump_count();

-- 2.4 Reconciliation Runs
CREATE TABLE IF NOT EXISTS accounting.recon_runs (
    run_id                    UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
    run_kind                  TEXT NOT NULL CHECK (run_kind IN ('EXTERNAL_STATEMENT', 'SUBLEDGER_VS_GL', 'RAK_INTERBRANCH')),
    import_id                 UUID REFERENCES accounting.recon_statement_imports(import_id) ON DELETE RESTRICT,
    rule_code                 TEXT REFERENCES accounting.recon_matching_rules(rule_code) ON DELETE RESTRICT,
    office_code               TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path             extensions.ltree NOT NULL,
    gl_account_id             BIGINT REFERENCES accounting.gl_accounts(id) ON DELETE RESTRICT,
    currency_code             TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    as_of_date                DATE NOT NULL,
    dry_run                   BOOLEAN NOT NULL DEFAULT FALSE,
    status                    TEXT NOT NULL CHECK (status IN ('BALANCED', 'VARIANCE_OPEN', 'AGED_ITEMS_OPEN', 'DRY_RUN_COMPLETE')),
    matched_groups            INT NOT NULL DEFAULT 0 CHECK (matched_groups >= 0),
    matched_ext_entries       INT NOT NULL DEFAULT 0 CHECK (matched_ext_entries >= 0),
    matched_gl_lines          INT NOT NULL DEFAULT 0 CHECK (matched_gl_lines >= 0),
    exception_count           INT NOT NULL DEFAULT 0 CHECK (exception_count >= 0),
    gl_balance_minor          BIGINT NOT NULL DEFAULT 0,
    counterpart_balance_minor BIGINT NOT NULL DEFAULT 0,
    variance_minor            BIGINT NOT NULL DEFAULT 0,
    summary_json              JSONB NOT NULL DEFAULT '{}'::jsonb,
    executed_by               TEXT NOT NULL DEFAULT 'SYSTEM',
    created_at                TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

CREATE INDEX IF NOT EXISTS idx_recon_runs_org
    ON accounting.recon_runs USING GIST (home_org_path);
CREATE INDEX IF NOT EXISTS idx_recon_runs_asof
    ON accounting.recon_runs (office_code, currency_code, as_of_date);

DROP TRIGGER IF EXISTS trg_recon_runs_org ON accounting.recon_runs;
CREATE TRIGGER trg_recon_runs_org
    BEFORE INSERT OR UPDATE OF office_code ON accounting.recon_runs
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_stamp_accounting_org_path();

DROP TRIGGER IF EXISTS trg_recon_runs_no_delete ON accounting.recon_runs;
CREATE TRIGGER trg_recon_runs_no_delete
    BEFORE DELETE ON accounting.recon_runs
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_block_audit_erasure();

-- 2.5 Reconciliation Matches (1:1, 1:N, N:1 with 4 Partial UNIQUE Exclusivity Indexes!)
CREATE TABLE IF NOT EXISTS accounting.recon_matches (
    match_id          UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
    run_id            UUID NOT NULL REFERENCES accounting.recon_runs(run_id) ON DELETE RESTRICT,
    match_group_id    UUID NOT NULL,
    rule_code         TEXT NOT NULL REFERENCES accounting.recon_matching_rules(rule_code) ON DELETE RESTRICT,
    match_cardinality TEXT NOT NULL CHECK (match_cardinality IN ('ONE_TO_ONE', 'ONE_TO_MANY', 'MANY_TO_ONE')),
    ext_entry_id      UUID REFERENCES accounting.recon_external_entries(ext_entry_id) ON DELETE RESTRICT,
    gl_line_id        BIGINT REFERENCES accounting.gl_journal_lines(line_id) ON DELETE RESTRICT,
    currency_code     TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    ext_amount_minor  BIGINT,
    gl_amount_minor   BIGINT,
    status            TEXT NOT NULL DEFAULT 'MATCHED' CHECK (status IN ('MATCHED', 'UNMATCHED_REVERSED')),
    created_at        TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_recon_match_member CHECK (ext_entry_id IS NOT NULL OR gl_line_id IS NOT NULL)
);

-- 4 partial UNIQUE exclusivity indexes across paired (1:1) and solo (1:N / N:1) rows
CREATE UNIQUE INDEX IF NOT EXISTS uq_recon_match_ext_pair
    ON accounting.recon_matches (ext_entry_id)
    WHERE status = 'MATCHED' AND ext_entry_id IS NOT NULL AND gl_line_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS uq_recon_match_gl_pair
    ON accounting.recon_matches (gl_line_id)
    WHERE status = 'MATCHED' AND gl_line_id IS NOT NULL AND ext_entry_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS uq_recon_match_ext_solo
    ON accounting.recon_matches (ext_entry_id)
    WHERE status = 'MATCHED' AND ext_entry_id IS NOT NULL AND gl_line_id IS NULL;
CREATE UNIQUE INDEX IF NOT EXISTS uq_recon_match_gl_solo
    ON accounting.recon_matches (gl_line_id)
    WHERE status = 'MATCHED' AND gl_line_id IS NOT NULL AND ext_entry_id IS NULL;

CREATE INDEX IF NOT EXISTS idx_recon_matches_run
    ON accounting.recon_matches (run_id, match_group_id);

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

    -- Cross-mode exclusivity (blocks matching same entry once as pair and once as solo!)
    IF NEW.status = 'MATCHED' THEN
        IF NEW.ext_entry_id IS NOT NULL AND EXISTS (
            SELECT 1 FROM accounting.recon_matches
            WHERE status = 'MATCHED'
              AND ext_entry_id = NEW.ext_entry_id
              AND match_id IS DISTINCT FROM NEW.match_id
        ) THEN
            RAISE EXCEPTION 'RECON_DOUBLE_MATCH_FORBIDDEN: ext_entry_id % is already actively matched.', NEW.ext_entry_id;
        END IF;
        IF NEW.gl_line_id IS NOT NULL AND EXISTS (
            SELECT 1 FROM accounting.recon_matches
            WHERE status = 'MATCHED'
              AND gl_line_id = NEW.gl_line_id
              AND match_id IS DISTINCT FROM NEW.match_id
        ) THEN
            RAISE EXCEPTION 'RECON_DOUBLE_MATCH_FORBIDDEN: gl_line_id % is already actively matched.', NEW.gl_line_id;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_recon_match_guard ON accounting.recon_matches;
CREATE TRIGGER trg_recon_match_guard
    BEFORE INSERT OR UPDATE OR DELETE ON accounting.recon_matches
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_guard_recon_match();

-- 2.6 Reconciliation Exceptions (with 4-Eyes Waiver & Adjustment Batch Guards!)
CREATE TABLE IF NOT EXISTS accounting.recon_exceptions (
    exception_id             UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
    run_id                   UUID NOT NULL REFERENCES accounting.recon_runs(run_id) ON DELETE RESTRICT,
    office_code              TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path            extensions.ltree NOT NULL,
    exception_type           TEXT NOT NULL CHECK (exception_type IN (
        'UNMATCHED_EXTERNAL', 'UNMATCHED_GL', 'AMOUNT_VARIANCE', 'CURRENCY_MISMATCH',
        'UNPOSTED_SUBLEDGER_TXN', 'SUBLEDGER_GL_VARIANCE', 'RAK_AGING_OVER_180D'
    )),
    severity                 TEXT NOT NULL DEFAULT 'HIGH' CHECK (severity IN ('LOW', 'MEDIUM', 'HIGH', 'CRITICAL')),
    ext_entry_id             UUID REFERENCES accounting.recon_external_entries(ext_entry_id) ON DELETE RESTRICT,
    gl_line_id               BIGINT REFERENCES accounting.gl_journal_lines(line_id) ON DELETE RESTRICT,
    currency_code            TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    variance_minor           BIGINT NOT NULL DEFAULT 0,
    reference_code           TEXT,
    aging_days               INT NOT NULL DEFAULT 0 CHECK (aging_days >= 0),
    detail_json              JSONB NOT NULL DEFAULT '{}'::jsonb,
    resolution_status        TEXT NOT NULL DEFAULT 'OPEN' CHECK (resolution_status IN (
        'OPEN', 'INVESTIGATING', 'ADJUSTMENT_POSTED', 'WAIVED_4EYES', 'CLOSED_AUTO'
    )),
    resolution_gl_batch_id   BIGINT REFERENCES accounting.gl_journal_batches(batch_id) ON DELETE RESTRICT,
    waiver_approval_ticket_id UUID,
    resolution_note          TEXT,
    resolved_at              TIMESTAMPTZ,
    created_at               TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_recon_exc_waiver_ticket
    ON accounting.recon_exceptions (waiver_approval_ticket_id)
    WHERE waiver_approval_ticket_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_recon_exc_org
    ON accounting.recon_exceptions USING GIST (home_org_path);
CREATE INDEX IF NOT EXISTS idx_recon_exc_open
    ON accounting.recon_exceptions (resolution_status, office_code)
    WHERE resolution_status IN ('OPEN', 'INVESTIGATING');

CREATE OR REPLACE FUNCTION accounting.fn_guard_recon_exception()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, ref_data, platform_ops, extensions, pg_catalog
AS $$
DECLARE
    v_batch_stat TEXT;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'NO_AUDIT_ERASURE: accounting.recon_exceptions cannot be deleted.'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    SELECT org_path INTO NEW.home_org_path FROM ref_data.offices WHERE office_code = NEW.office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', NEW.office_code;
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
        SELECT status INTO v_batch_stat
        FROM accounting.gl_journal_batches
        WHERE batch_id = NEW.resolution_gl_batch_id;
        IF NOT FOUND OR v_batch_stat <> 'POSTED' THEN
            RAISE EXCEPTION 'ADJUSTMENT_BATCH_INVALID: batch_id % must exist in POSTED status.', NEW.resolution_gl_batch_id;
        END IF;
        NEW.resolved_at := COALESCE(NEW.resolved_at, clock_timestamp());
    ELSIF NEW.resolution_status = 'CLOSED_AUTO' THEN
        NEW.resolved_at := COALESCE(NEW.resolved_at, clock_timestamp());
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_recon_exc_guard ON accounting.recon_exceptions;
CREATE TRIGGER trg_recon_exc_guard
    BEFORE INSERT OR UPDATE OR DELETE ON accounting.recon_exceptions
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_guard_recon_exception();

-- 2.7 Deterministic Statement Reconciliation Engine (1:1 -> 1:N -> N:1, bank mirror sign!)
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
    v_as_of           DATE;
    v_win_1to1        INT := 30;
    v_win_1ton        INT := 30;
    v_win_nto1        INT := 30;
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
    v_ext_sum         BIGINT;
    v_ext_ids         UUID[];
    v_pending_matches JSONB := '[]'::jsonb;
    v_pending_excs    JSONB := '[]'::jsonb;
    v_m               JSONB;
BEGIN
    SELECT * INTO v_imp FROM accounting.recon_statement_imports WHERE import_id = p_import_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'RECON_IMPORT_NOT_FOUND: import_id % does not exist.', p_import_id;
    END IF;

    v_as_of := COALESCE(p_as_of_date, v_imp.statement_date);

    SELECT COALESCE((SELECT date_window_days FROM accounting.recon_matching_rules WHERE rule_code = 'NOSTRO_EXACT_1TO1' AND is_active), 30),
           COALESCE((SELECT date_window_days FROM accounting.recon_matching_rules WHERE rule_code = 'RAIL_BATCH_1TON'   AND is_active), 30),
           COALESCE((SELECT date_window_days FROM accounting.recon_matching_rules WHERE rule_code = 'RAIL_SPLIT_NTO1'   AND is_active), 30)
    INTO v_win_1to1, v_win_1ton, v_win_nto1;

    -- Totals in scope (bank statement mirror: ext + gl = 0 when balanced)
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
      AND b.posting_date BETWEEN (v_as_of - GREATEST(v_win_1to1, v_win_1ton, v_win_nto1)) AND v_as_of
      AND NOT EXISTS (
          SELECT 1 FROM accounting.recon_matches m
          WHERE m.status = 'MATCHED' AND m.gl_line_id = l.line_id
      );

    -- PASS 1: EXACT ONE-TO-ONE (NOSTRO_EXACT_1TO1)
    FOR v_ext IN
        SELECT e.*
        FROM accounting.recon_external_entries e
        WHERE e.import_id = p_import_id
          AND COALESCE(NULLIF(trim(e.reference_code), ''), '') <> ''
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
          AND l.open_item_ref = v_ext.reference_code
          AND l.amount_minor = -v_ext.signed_amount_minor
          AND abs(v_ext.value_date - b.posting_date) <= v_win_1to1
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
                'match_group_id', v_grp_id,
                'rule_code', 'NOSTRO_EXACT_1TO1',
                'match_cardinality', 'ONE_TO_ONE',
                'ext_entry_id', v_ext.ext_entry_id,
                'gl_line_id', v_gl.line_id,
                'ext_amount_minor', v_ext.signed_amount_minor,
                'gl_amount_minor', v_gl.amount_minor
            );
        END IF;
    END LOOP;

    -- PASS 2: ONE-TO-MANY (RAIL_BATCH_1TON: 1 external batch <-> >=2 GL lines)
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
          AND abs(v_ext.value_date - b.posting_date) <= v_win_1ton
          AND NOT (l.line_id = ANY(v_used_gl))
          AND NOT EXISTS (SELECT 1 FROM accounting.recon_matches m WHERE m.status = 'MATCHED' AND m.gl_line_id = l.line_id);

        IF v_gl_ids IS NOT NULL AND array_length(v_gl_ids, 1) >= 2 AND v_gl_sum = -v_ext.signed_amount_minor THEN
            v_grp_id := extensions.gen_random_uuid();
            v_used_ext := array_append(v_used_ext, v_ext.ext_entry_id);
            v_used_gl  := v_used_gl || v_gl_ids;
            v_match_groups := v_match_groups + 1;
            v_matched_ext  := v_matched_ext + 1;
            v_matched_gl   := v_matched_gl + array_length(v_gl_ids, 1);

            v_pending_matches := v_pending_matches || jsonb_build_object(
                'match_group_id', v_grp_id,
                'rule_code', 'RAIL_BATCH_1TON',
                'match_cardinality', 'ONE_TO_MANY',
                'ext_entry_id', v_ext.ext_entry_id,
                'gl_line_id', NULL,
                'ext_amount_minor', v_ext.signed_amount_minor,
                'gl_amount_minor', NULL
            );

            FOR v_gl IN
                SELECT line_id, amount_minor FROM accounting.gl_journal_lines
                WHERE line_id = ANY(v_gl_ids) ORDER BY line_id ASC
            LOOP
                v_pending_matches := v_pending_matches || jsonb_build_object(
                    'match_group_id', v_grp_id,
                    'rule_code', 'RAIL_BATCH_1TON',
                    'match_cardinality', 'ONE_TO_MANY',
                    'ext_entry_id', NULL,
                    'gl_line_id', v_gl.line_id,
                    'ext_amount_minor', NULL,
                    'gl_amount_minor', v_gl.amount_minor
                );
            END LOOP;
        END IF;
    END LOOP;

    -- PASS 3: MANY-TO-ONE (RAIL_SPLIT_NTO1: >=2 external split entries <-> 1 GL line)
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
          AND l.amount_minor = -v_grp.ext_sum
          AND abs(v_grp.min_val_dt - b.posting_date) <= v_win_nto1
          AND abs(v_grp.max_val_dt - b.posting_date) <= v_win_nto1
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

            FOR v_ext IN
                SELECT ext_entry_id, signed_amount_minor FROM accounting.recon_external_entries
                WHERE ext_entry_id = ANY(v_grp.ext_ids) ORDER BY line_no ASC
            LOOP
                v_pending_matches := v_pending_matches || jsonb_build_object(
                    'match_group_id', v_grp_id,
                    'rule_code', 'RAIL_SPLIT_NTO1',
                    'match_cardinality', 'MANY_TO_ONE',
                    'ext_entry_id', v_ext.ext_entry_id,
                    'gl_line_id', NULL,
                    'ext_amount_minor', v_ext.signed_amount_minor,
                    'gl_amount_minor', NULL
                );
            END LOOP;

            v_pending_matches := v_pending_matches || jsonb_build_object(
                'match_group_id', v_grp_id,
                'rule_code', 'RAIL_SPLIT_NTO1',
                'match_cardinality', 'MANY_TO_ONE',
                'ext_entry_id', NULL,
                'gl_line_id', v_gl.line_id,
                'ext_amount_minor', NULL,
                'gl_amount_minor', v_gl.amount_minor
            );
        END IF;
    END LOOP;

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
            'ext_entry_id', v_ext.ext_entry_id,
            'gl_line_id', NULL,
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
          AND b.posting_date BETWEEN (v_as_of - GREATEST(v_win_1to1, v_win_1ton, v_win_nto1)) AND v_as_of
          AND NOT (l.line_id = ANY(v_used_gl))
          AND NOT EXISTS (SELECT 1 FROM accounting.recon_matches m WHERE m.status = 'MATCHED' AND m.gl_line_id = l.line_id)
        ORDER BY b.posting_date ASC, l.line_id ASC
    LOOP
        v_exc_cnt := v_exc_cnt + 1;
        v_pending_excs := v_pending_excs || jsonb_build_object(
            'exception_type', 'UNMATCHED_GL',
            'severity', CASE WHEN (v_as_of - v_gl.posting_date) > 30 THEN 'CRITICAL' ELSE 'HIGH' END,
            'ext_entry_id', NULL,
            'gl_line_id', v_gl.line_id,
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
        jsonb_build_object(
            'dry_run', p_dry_run,
            'pending_matches_count', jsonb_array_length(v_pending_matches),
            'pending_exceptions_count', jsonb_array_length(v_pending_excs)
        )
    );

    IF NOT p_dry_run THEN
        FOR v_m IN SELECT value FROM jsonb_array_elements(v_pending_matches) LOOP
            INSERT INTO accounting.recon_matches (
                run_id, match_group_id, rule_code, match_cardinality,
                ext_entry_id, gl_line_id, currency_code,
                ext_amount_minor, gl_amount_minor, status
            ) VALUES (
                v_run_id,
                (v_m->>'match_group_id')::UUID,
                v_m->>'rule_code',
                v_m->>'match_cardinality',
                NULLIF(v_m->>'ext_entry_id', '')::UUID,
                NULLIF(v_m->>'gl_line_id', '')::BIGINT,
                v_imp.currency_code,
                NULLIF(v_m->>'ext_amount_minor', '')::BIGINT,
                NULLIF(v_m->>'gl_amount_minor', '')::BIGINT,
                'MATCHED'
            );
        END LOOP;

        FOR v_m IN SELECT value FROM jsonb_array_elements(v_pending_excs) LOOP
            INSERT INTO accounting.recon_exceptions (
                run_id, office_code, home_org_path, exception_type, severity,
                ext_entry_id, gl_line_id, currency_code,
                variance_minor, reference_code, aging_days
            ) VALUES (
                v_run_id, v_imp.office_code, v_imp.home_org_path,
                v_m->>'exception_type', v_m->>'severity',
                NULLIF(v_m->>'ext_entry_id', '')::UUID,
                NULLIF(v_m->>'gl_line_id', '')::BIGINT,
                v_imp.currency_code,
                (v_m->>'variance_minor')::BIGINT,
                NULLIF(v_m->>'reference_code', ''),
                (v_m->>'aging_days')::INT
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
                'recon-var:' || v_run_id::TEXT,
                'GL_RECON_VARIANCE',
                'accounting',
                v_run_id::TEXT,
                jsonb_build_object(
                    'run_id', v_run_id,
                    'import_id', p_import_id,
                    'office_code', v_imp.office_code,
                    'currency_code', v_imp.currency_code,
                    'exception_count', v_exc_cnt,
                    'variance_minor', v_variance
                )
            );
        END IF;
    END IF;

    RETURN v_run_id;
END;
$$;

-- 2.8 Sub-Ledger <-> GL Reconciliation + Unposted Txns + RAK Aging > 180d
CREATE OR REPLACE FUNCTION accounting.fn_run_subledger_gl_recon(
    p_office_code   TEXT,
    p_currency_code TEXT,
    p_as_of_date    DATE DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = accounting, ref_data, platform_ops, funding, financing, social_finance, product_factory, extensions, pg_catalog
AS $$
DECLARE
    v_office_path   extensions.ltree;
    v_jurisdiction  TEXT;
    v_as_of         DATE;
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
    v_as_of := COALESCE(p_as_of_date, ref_data.fn_current_business_date(v_jurisdiction));

    INSERT INTO accounting.recon_runs (
        run_id, run_kind, rule_code, office_code, home_org_path,
        currency_code, as_of_date, dry_run, status
    ) VALUES (
        v_run_id, 'SUBLEDGER_VS_GL', 'RAK_OPEN_ITEM_180D', p_office_code, v_office_path,
        p_currency_code, v_as_of, FALSE, 'BALANCED'
    );

    -- 1. funding.deposit_accounts vs GL (CR normal balance)
    FOR r IN
        WITH sub AS (
            SELECT dp.control_gl_code AS gl_code, SUM(da.ledger_balance_minor)::BIGINT AS sub_bal
            FROM funding.deposit_accounts da
            JOIN product_factory.deposit_products dp ON dp.product_id = da.product_id
            WHERE da.office_code = p_office_code
              AND da.currency_code = p_currency_code
              AND da.status <> 'SUBMITTED'
            GROUP BY dp.control_gl_code
        ),
        gl AS (
            SELECT a.gl_code,
                   COALESCE(SUM(CASE WHEN a.normal_balance = 'DR' THEN v.dr_volume_minor - v.cr_volume_minor
                                     ELSE v.cr_volume_minor - v.dr_volume_minor END), 0)::BIGINT AS gl_bal
            FROM accounting.gl_account_volumes v
            JOIN accounting.gl_accounts a ON a.id = v.gl_account_id
            WHERE v.ledger_code = 'BASE_0L'
              AND v.office_code = p_office_code
              AND v.currency_code = p_currency_code
            GROUP BY a.gl_code
        )
        SELECT COALESCE(sub.gl_code, gl.gl_code) AS gl_code,
               COALESCE(sub.sub_bal, 0)::BIGINT AS sub_bal,
               COALESCE(gl.gl_bal, 0)::BIGINT AS gl_bal
        FROM sub
        FULL OUTER JOIN gl ON gl.gl_code = sub.gl_code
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

    -- 2. social_finance.custodial_funds vs GL (catches phantom GL balances!)
    FOR r IN
        WITH sub AS (
            SELECT cf.control_gl_code AS gl_code, SUM(cf.balance_minor)::BIGINT AS sub_bal
            FROM social_finance.custodial_funds cf
            WHERE cf.office_code = p_office_code
              AND cf.currency_code = p_currency_code
            GROUP BY cf.control_gl_code
        ),
        gl AS (
            SELECT a.gl_code,
                   COALESCE(SUM(CASE WHEN a.normal_balance = 'DR' THEN v.dr_volume_minor - v.cr_volume_minor
                                     ELSE v.cr_volume_minor - v.dr_volume_minor END), 0)::BIGINT AS gl_bal
            FROM accounting.gl_account_volumes v
            JOIN accounting.gl_accounts a ON a.id = v.gl_account_id
            WHERE v.ledger_code = 'BASE_0L'
              AND v.office_code = p_office_code
              AND v.currency_code = p_currency_code
            GROUP BY a.gl_code
        )
        SELECT COALESCE(sub.gl_code, gl.gl_code) AS gl_code,
               COALESCE(sub.sub_bal, 0)::BIGINT AS sub_bal,
               COALESCE(gl.gl_bal, 0)::BIGINT AS gl_bal
        FROM sub
        FULL OUTER JOIN gl ON gl.gl_code = sub.gl_code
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

    -- 3. financing.contracts vs GL (active on-balance contracts; catches phantom GL balances!)
    FOR r IN
        WITH sub AS (
            SELECT fp.control_gl_code AS gl_code, SUM(fc.outstanding_principal_minor)::BIGINT AS sub_bal
            FROM financing.contracts fc
            JOIN product_factory.financing_products fp ON fp.product_id = fc.product_id
            WHERE fc.office_code = p_office_code
              AND fc.currency_code = p_currency_code
              AND fc.lifecycle_status IN ('ACTIVE', 'RESTRUCTURED_ACTIVE')
            GROUP BY fp.control_gl_code
        ),
        gl AS (
            SELECT a.gl_code,
                   COALESCE(SUM(CASE WHEN a.normal_balance = 'DR' THEN v.dr_volume_minor - v.cr_volume_minor
                                     ELSE v.cr_volume_minor - v.dr_volume_minor END), 0)::BIGINT AS gl_bal
            FROM accounting.gl_account_volumes v
            JOIN accounting.gl_accounts a ON a.id = v.gl_account_id
            WHERE v.ledger_code = 'BASE_0L'
              AND v.office_code = p_office_code
              AND v.currency_code = p_currency_code
            GROUP BY a.gl_code
        )
        SELECT COALESCE(sub.gl_code, gl.gl_code) AS gl_code,
               COALESCE(sub.sub_bal, 0)::BIGINT AS sub_bal,
               COALESCE(gl.gl_bal, 0)::BIGINT AS gl_bal
        FROM sub
        FULL OUTER JOIN gl ON gl.gl_code = sub.gl_code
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

    -- 4. Unposted Sub-Ledger Transactions (gl_batch_ref_id / gl_batch_ref IS NULL)
    SELECT COUNT(*), COALESCE(SUM(amount_minor), 0)::BIGINT
    INTO v_unp_cnt, v_unp_sum
    FROM funding.deposit_transactions
    WHERE office_code = p_office_code
      AND currency_code = p_currency_code
      AND business_date <= v_as_of
      AND gl_batch_ref_id IS NULL;
    IF v_unp_cnt > 0 THEN
        v_exc_cnt := v_exc_cnt + 1;
        INSERT INTO accounting.recon_exceptions (
            run_id, office_code, home_org_path, exception_type, severity,
            currency_code, variance_minor, reference_code, detail_json
        ) VALUES (
            v_run_id, p_office_code, v_office_path, 'UNPOSTED_SUBLEDGER_TXN', 'HIGH',
            p_currency_code, v_unp_sum, 'UNPOSTED:deposit_transactions',
            jsonb_build_object('table', 'funding.deposit_transactions', 'unposted_count', v_unp_cnt, 'unposted_sum_minor', v_unp_sum)
        );
    END IF;

    SELECT COUNT(*), COALESCE(SUM(fm.amount_minor), 0)::BIGINT
    INTO v_unp_cnt, v_unp_sum
    FROM social_finance.fund_movements fm
    JOIN social_finance.custodial_funds cf ON cf.fund_id = fm.fund_id
    WHERE cf.office_code = p_office_code
      AND cf.currency_code = p_currency_code
      AND fm.business_date <= v_as_of
      AND fm.gl_batch_ref_id IS NULL;
    IF v_unp_cnt > 0 THEN
        v_exc_cnt := v_exc_cnt + 1;
        INSERT INTO accounting.recon_exceptions (
            run_id, office_code, home_org_path, exception_type, severity,
            currency_code, variance_minor, reference_code, detail_json
        ) VALUES (
            v_run_id, p_office_code, v_office_path, 'UNPOSTED_SUBLEDGER_TXN', 'HIGH',
            p_currency_code, v_unp_sum, 'UNPOSTED:fund_movements',
            jsonb_build_object('table', 'social_finance.fund_movements', 'unposted_count', v_unp_cnt, 'unposted_sum_minor', v_unp_sum)
        );
    END IF;

    SELECT COUNT(*), COALESCE(SUM(amount_minor), 0)::BIGINT
    INTO v_unp_cnt, v_unp_sum
    FROM financing.contract_transactions
    WHERE office_code = p_office_code
      AND currency_code = p_currency_code
      AND business_date <= v_as_of
      AND gl_batch_ref IS NULL;
    IF v_unp_cnt > 0 THEN
        v_exc_cnt := v_exc_cnt + 1;
        INSERT INTO accounting.recon_exceptions (
            run_id, office_code, home_org_path, exception_type, severity,
            currency_code, variance_minor, reference_code, detail_json
        ) VALUES (
            v_run_id, p_office_code, v_office_path, 'UNPOSTED_SUBLEDGER_TXN', 'HIGH',
            p_currency_code, v_unp_sum, 'UNPOSTED:contract_transactions',
            jsonb_build_object('table', 'financing.contract_transactions', 'unposted_count', v_unp_cnt, 'unposted_sum_minor', v_unp_sum)
        );
    END IF;

    -- 5. RAK Open Items aged > 180 days
    FOR r IN
        SELECT l.open_item_ref,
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
        GROUP BY l.open_item_ref
        HAVING SUM(l.amount_minor) <> 0
           AND (v_as_of - MIN(b.posting_date)) > 180
        ORDER BY oldest_dt ASC, l.open_item_ref ASC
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
            jsonb_build_object('oldest_posting_date', r.oldest_dt, 'open_item_ref', r.open_item_ref)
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
        summary_json = jsonb_build_object(
            'rak_aged_open', v_rak_aged,
            'exception_count', v_exc_cnt,
            'subledger_total_minor', v_total_sub,
            'gl_total_minor', v_total_gl
        )
    WHERE run_id = v_run_id;

    IF v_exc_cnt > 0 THEN
        INSERT INTO platform_ops.outbox_events (
            idempotency_key, event_type, aggregate_schema, aggregate_id, payload_json
        ) VALUES (
            'recon-sub-var:' || v_run_id::TEXT,
            'GL_RECON_VARIANCE',
            'accounting',
            v_run_id::TEXT,
            jsonb_build_object(
                'run_id', v_run_id,
                'office_code', p_office_code,
                'currency_code', p_currency_code,
                'exception_count', v_exc_cnt,
                'variance_minor', v_total_var,
                'rak_aged_open', v_rak_aged
            )
        );
    END IF;

    RETURN v_run_id;
END;
$$;

-- Seed 4 canonical matching rules
INSERT INTO accounting.recon_matching_rules (
    rule_code, rule_name, match_cardinality, match_on_reference, match_on_amount_exact,
    amount_tolerance_minor, date_window_days, max_aging_days, require_sign_mirror, is_active
) VALUES
    ('NOSTRO_EXACT_1TO1',  'Nostro / Cash Mirror Exact 1:1',            'ONE_TO_ONE',  TRUE, TRUE, 0, 30, 180, TRUE, TRUE),
    ('RAIL_BATCH_1TON',    'Payment Rail Batch 1 External : N GL',      'ONE_TO_MANY', TRUE, TRUE, 0, 30, 180, TRUE, TRUE),
    ('RAIL_SPLIT_NTO1',    'Payment Rail Split N External : 1 GL',      'MANY_TO_ONE', TRUE, TRUE, 0, 30, 180, TRUE, TRUE),
    ('RAK_OPEN_ITEM_180D', 'RAK Inter-Branch Open Item 180-Day Aging',  'ONE_TO_ONE',  TRUE, TRUE, 0, 30, 180, TRUE, TRUE)
ON CONFLICT (rule_code) DO NOTHING;

-- ============================================================================
-- SECTION 3: FUND LINEAGE ENGINE (2 TABLES + VIEW + TRIGGER WIRING)
-- ============================================================================

ALTER TABLE accounting.gl_accounts
    ADD COLUMN IF NOT EXISTS lineage_policy TEXT NOT NULL DEFAULT 'NONE';

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conname = 'gl_accounts_lineage_policy_check'
          AND conrelid = 'accounting.gl_accounts'::regclass
    ) THEN
        ALTER TABLE accounting.gl_accounts
            ADD CONSTRAINT gl_accounts_lineage_policy_check
            CHECK (lineage_policy IN ('NONE', 'FIFO_RESTRICTED', 'LOCKED_CORPUS', 'PROPORTIONAL_HAMILTON'));
    END IF;
END;
$$;

-- Social & restricted accounts enforce strict lot lineage; 263100 Perpetual Waqf is locked!
UPDATE accounting.gl_accounts
SET lineage_policy = 'FIFO_RESTRICTED'
WHERE gl_code IN ('261100', '262100', '262200', '262300', '263200');

UPDATE accounting.gl_accounts
SET lineage_policy = 'LOCKED_CORPUS'
WHERE gl_code = '263100';

-- 3.1 Fund Lots
CREATE TABLE IF NOT EXISTS accounting.gl_fund_lots (
    lot_id                 UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
    ledger_code            TEXT NOT NULL DEFAULT 'BASE_0L' REFERENCES accounting.gl_ledgers(ledger_code) ON DELETE RESTRICT,
    office_code            TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path          extensions.ltree NOT NULL,
    gl_account_id          BIGINT NOT NULL REFERENCES accounting.gl_accounts(id) ON DELETE RESTRICT,
    currency_code          TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    fund_pool_code         TEXT NOT NULL CHECK (fund_pool_code IN ('OWN_EQUITY', 'DEPOSIT_POOL', 'QUASI_EQUITY_POOL', 'RIA_OBS_POOL', 'SOCIAL_FUND')),
    origin_batch_id        BIGINT NOT NULL REFERENCES accounting.gl_journal_batches(batch_id) ON DELETE RESTRICT,
    origin_line_id         BIGINT NOT NULL UNIQUE REFERENCES accounting.gl_journal_lines(line_id) ON DELETE RESTRICT,
    lineage_policy         TEXT NOT NULL CHECK (lineage_policy IN ('FIFO_RESTRICTED', 'LOCKED_CORPUS', 'PROPORTIONAL_HAMILTON')),
    source_tag             TEXT,
    acquired_date          DATE NOT NULL,
    haul_due_date          DATE,
    original_amount_minor  BIGINT NOT NULL CHECK (original_amount_minor > 0),
    consumed_amount_minor  BIGINT NOT NULL DEFAULT 0 CHECK (consumed_amount_minor >= 0),
    remaining_amount_minor BIGINT GENERATED ALWAYS AS (original_amount_minor - consumed_amount_minor) STORED,
    lot_status             TEXT NOT NULL DEFAULT 'OPEN' CHECK (lot_status IN ('OPEN', 'PARTIALLY_CONSUMED', 'EXHAUSTED', 'LOCKED_PERPETUAL')),
    created_at             TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at             TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_fund_lot_bounds CHECK (consumed_amount_minor <= original_amount_minor)
);

CREATE INDEX IF NOT EXISTS idx_fund_lots_fifo
    ON accounting.gl_fund_lots (ledger_code, office_code, gl_account_id, currency_code, fund_pool_code, acquired_date, created_at)
    WHERE lot_status IN ('OPEN', 'PARTIALLY_CONSUMED');
CREATE INDEX IF NOT EXISTS idx_fund_lots_org
    ON accounting.gl_fund_lots USING GIST (home_org_path);

DROP TRIGGER IF EXISTS trg_fund_lots_org ON accounting.gl_fund_lots;
CREATE TRIGGER trg_fund_lots_org
    BEFORE INSERT OR UPDATE OF office_code ON accounting.gl_fund_lots
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_stamp_accounting_org_path();

DROP TRIGGER IF EXISTS trg_fund_lots_no_delete ON accounting.gl_fund_lots;
CREATE TRIGGER trg_fund_lots_no_delete
    BEFORE DELETE ON accounting.gl_fund_lots
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_block_audit_erasure();

-- 3.2 Fund Lot Allocations (Strictly Append-Only)
CREATE TABLE IF NOT EXISTS accounting.gl_fund_lot_allocations (
    allocation_id      UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
    lot_id             UUID NOT NULL REFERENCES accounting.gl_fund_lots(lot_id) ON DELETE RESTRICT,
    consuming_batch_id BIGINT NOT NULL REFERENCES accounting.gl_journal_batches(batch_id) ON DELETE RESTRICT,
    consuming_line_id  BIGINT NOT NULL REFERENCES accounting.gl_journal_lines(line_id) ON DELETE RESTRICT,
    policy_applied     TEXT NOT NULL CHECK (policy_applied IN ('FIFO_RESTRICTED', 'PROPORTIONAL_HAMILTON')),
    allocated_minor    BIGINT NOT NULL CHECK (allocated_minor > 0),
    created_at         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (lot_id, consuming_line_id)
);

CREATE INDEX IF NOT EXISTS idx_fund_lot_alloc_line
    ON accounting.gl_fund_lot_allocations (consuming_line_id);

DROP TRIGGER IF EXISTS trg_fund_lot_alloc_immutable ON accounting.gl_fund_lot_allocations;
CREATE TRIGGER trg_fund_lot_alloc_immutable
    BEFORE UPDATE OR DELETE ON accounting.gl_fund_lot_allocations
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_block_audit_erasure();

-- 3.3 Fund Lineage Applicator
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
    v_acc          RECORD;
    v_is_inflow    BOOLEAN;
    v_mag          BIGINT;
    v_rem_to_alloc BIGINT;
    v_take         BIGINT;
    v_lot          RECORD;
    v_lot_arr      UUID[] := ARRAY[]::UUID[];
    v_legs         JSONB  := '[]'::jsonb;
    v_idx          INT    := 0;
    v_total_rem    BIGINT := 0;
    v_alloc        RECORD;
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

    IF v_is_inflow THEN
        -- Idempotent guard for same-TX INAU -> POSTED deferred triggers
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

    -- Outflow paths (idempotent guard for same-TX INAU -> POSTED deferred triggers)
    IF EXISTS (SELECT 1 FROM accounting.gl_fund_lot_allocations WHERE consuming_line_id = p_line_id) THEN
        RETURN;
    END IF;
    IF v_acc.lineage_policy = 'LOCKED_CORPUS' THEN
        -- CRITICAL: Must contain BOTH tokens for Slice 018 CHECK 5 backward compatibility!
        RAISE EXCEPTION 'GL_NORMAL_BALANCE_FLOOR_BREACHED: WAQF_CORPUS_LOT_LOCKED: perpetual % lot cannot be consumed (office=%, ccy=%, amount=%).',
            v_acc.gl_code, p_office_code, p_currency_code, v_mag;
    ELSIF v_acc.lineage_policy = 'FIFO_RESTRICTED' THEN
        v_rem_to_alloc := v_mag;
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
    END IF;
END;
$$;

-- Re-wire GL line & batch triggers:
--   1) Volume counters (`gl_account_volumes`) & balance monitors stay IMMEDIATE/synchronous.
--   2) Fund lineage (`gl_fund_lots`) runs in a DEFERRABLE INITIALLY DEFERRED constraint
--      trigger named `trg_zz_*` so double-entry & Fatwa 123/2018 Shariah Firewall
--      (`trg_assert_gl_batch_balanced_ln`) ALWAYS fire FIRST!
CREATE OR REPLACE FUNCTION accounting.fn_trg_gl_line_update_volume()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, pg_catalog
AS $$
DECLARE
    v_ledger TEXT;
    v_status TEXT;
BEGIN
    SELECT ledger_code, status
    INTO v_ledger, v_status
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
        ORDER BY gl_account_id, office_code, currency_code, fund_pool_code, line_id
    LOOP
        PERFORM accounting.fn_apply_line_to_gl_volume(
            NEW.ledger_code, r.office_code, r.gl_account_id, r.currency_code, r.fund_pool_code, r.amount_minor
        );
    END LOOP;
    RETURN NEW;
END;
$$;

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

    IF v_status = 'POSTED' THEN
        PERFORM accounting.fn_apply_line_to_fund_lineage(
            v_ledger, NEW.batch_id, NEW.line_id, NEW.office_code, NEW.gl_account_id,
            NEW.currency_code, NEW.fund_pool_code, NEW.amount_minor, v_post_dt,
            NEW.open_item_ref, NEW.memo
        );
    END IF;
    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_zz_gl_line_apply_lineage ON accounting.gl_journal_lines;
CREATE CONSTRAINT TRIGGER trg_zz_gl_line_apply_lineage
    AFTER INSERT ON accounting.gl_journal_lines
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_trg_gl_line_apply_lineage();

CREATE OR REPLACE FUNCTION accounting.fn_trg_gl_batch_post_apply_lineage()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, pg_catalog
AS $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT line_id, office_code, gl_account_id, currency_code, fund_pool_code, amount_minor, open_item_ref, memo
        FROM accounting.gl_journal_lines
        WHERE batch_id = NEW.batch_id
        ORDER BY line_id ASC
    LOOP
        PERFORM accounting.fn_apply_line_to_fund_lineage(
            NEW.ledger_code, NEW.batch_id, r.line_id, r.office_code, r.gl_account_id,
            r.currency_code, r.fund_pool_code, r.amount_minor, NEW.posting_date,
            r.open_item_ref, r.memo
        );
    END LOOP;
    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_zz_gl_batch_post_apply_lineage ON accounting.gl_journal_batches;
CREATE CONSTRAINT TRIGGER trg_zz_gl_batch_post_apply_lineage
    AFTER UPDATE OF status ON accounting.gl_journal_batches
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW
    WHEN (OLD.status = 'INAU' AND NEW.status = 'POSTED')
    EXECUTE FUNCTION accounting.fn_trg_gl_batch_post_apply_lineage();

-- 3.4 T5 Reporting Attribution View (Decision 3: commingled Mudharabah Mutlaqah pool view!)
CREATE OR REPLACE VIEW reporting.v_fund_lineage_pool_attribution
WITH (security_invoker = true) AS
SELECT
    l.ledger_code,
    l.office_code,
    l.currency_code,
    l.fund_pool_code,
    a.gl_code,
    a.name AS gl_name,
    l.lineage_policy,
    COUNT(*) FILTER (WHERE l.lot_status IN ('OPEN', 'PARTIALLY_CONSUMED', 'LOCKED_PERPETUAL')) AS active_lot_count,
    MIN(l.acquired_date) FILTER (WHERE l.lot_status IN ('OPEN', 'PARTIALLY_CONSUMED', 'LOCKED_PERPETUAL')) AS earliest_acquired_date,
    MIN(l.haul_due_date) FILTER (WHERE l.lot_status IN ('OPEN', 'PARTIALLY_CONSUMED') AND l.haul_due_date IS NOT NULL) AS next_haul_due_date,
    COALESCE(SUM(l.original_amount_minor), 0)::BIGINT  AS total_original_minor,
    COALESCE(SUM(l.consumed_amount_minor), 0)::BIGINT  AS total_consumed_minor,
    COALESCE(SUM(l.remaining_amount_minor), 0)::BIGINT AS total_remaining_minor
FROM accounting.gl_fund_lots l
JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
GROUP BY l.ledger_code, l.office_code, l.currency_code, l.fund_pool_code, a.gl_code, a.name, l.lineage_policy;

-- ============================================================================
-- SECTION 4: SYNCHRONOUS BALANCE MONITORS (2 TABLES + TRIGGER)
-- ============================================================================

CREATE TABLE IF NOT EXISTS accounting.gl_balance_monitors (
    monitor_id                   UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
    monitor_code                 TEXT NOT NULL UNIQUE CHECK (monitor_code ~ '^[A-Z0-9_]+$'),
    monitor_name                 TEXT NOT NULL,
    ledger_code                  TEXT NOT NULL DEFAULT 'BASE_0L' REFERENCES accounting.gl_ledgers(ledger_code) ON DELETE RESTRICT,
    office_code                  TEXT REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path                extensions.ltree,
    gl_account_id                BIGINT NOT NULL REFERENCES accounting.gl_accounts(id) ON DELETE RESTRICT,
    currency_code                TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    fund_pool_code               TEXT CHECK (fund_pool_code IS NULL OR fund_pool_code IN (
        'OWN_EQUITY', 'DEPOSIT_POOL', 'QUASI_EQUITY_POOL', 'RIA_OBS_POOL', 'SOCIAL_FUND'
    )),
    comparator                   TEXT NOT NULL CHECK (comparator IN ('LT', 'LTE', 'GT', 'GTE')),
    threshold_minor              BIGINT NOT NULL,
    alert_mode                   TEXT NOT NULL DEFAULT 'EDGE' CHECK (alert_mode IN ('EDGE', 'LEVEL')),
    severity                     TEXT NOT NULL DEFAULT 'ACTION_REQUIRED' CHECK (severity IN (
        'INFO', 'ACTION_REQUIRED', 'SHARIA_ALERT', 'EWS_BREACH', 'SLA_EXPIRING'
    )),
    notify_user_id               UUID,
    notify_staff_id              UUID,
    is_breached_state            BOOLEAN NOT NULL DEFAULT FALSE,
    breached_scopes_json         JSONB   NOT NULL DEFAULT '{}'::jsonb,
    last_evaluated_balance_minor BIGINT,
    last_triggered_at            TIMESTAMPTZ,
    is_active                    BOOLEAN NOT NULL DEFAULT TRUE,
    created_at                   TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                   TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

ALTER TABLE accounting.gl_balance_monitors
    ADD COLUMN IF NOT EXISTS breached_scopes_json JSONB NOT NULL DEFAULT '{}'::jsonb;

CREATE INDEX IF NOT EXISTS idx_bmon_lookup
    ON accounting.gl_balance_monitors (ledger_code, gl_account_id, currency_code)
    WHERE is_active = TRUE;
CREATE INDEX IF NOT EXISTS idx_bmon_org
    ON accounting.gl_balance_monitors USING GIST (home_org_path)
    WHERE home_org_path IS NOT NULL;

DROP TRIGGER IF EXISTS trg_bmon_org ON accounting.gl_balance_monitors;
CREATE TRIGGER trg_bmon_org
    BEFORE INSERT OR UPDATE OF office_code ON accounting.gl_balance_monitors
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_stamp_accounting_org_path();

DROP TRIGGER IF EXISTS trg_bmon_no_delete ON accounting.gl_balance_monitors;
CREATE TRIGGER trg_bmon_no_delete
    BEFORE DELETE ON accounting.gl_balance_monitors
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_block_audit_erasure();

CREATE TABLE IF NOT EXISTS accounting.gl_balance_monitor_events (
    event_id               UUID PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
    monitor_id             UUID NOT NULL REFERENCES accounting.gl_balance_monitors(monitor_id) ON DELETE RESTRICT,
    office_code            TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    gl_account_id          BIGINT NOT NULL REFERENCES accounting.gl_accounts(id) ON DELETE RESTRICT,
    currency_code          TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    fund_pool_code         TEXT NOT NULL,
    observed_balance_minor BIGINT NOT NULL,
    threshold_minor        BIGINT NOT NULL,
    comparator             TEXT NOT NULL,
    alert_mode             TEXT NOT NULL,
    transition_kind        TEXT NOT NULL CHECK (transition_kind IN ('BREACH_ENTERED', 'BREACH_PERSISTING', 'RECOVERED')),
    outbox_event_id        UUID,
    notification_id        UUID,
    state_version          BIGINT NOT NULL,
    recorded_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

CREATE INDEX IF NOT EXISTS idx_bmon_evt_mon
    ON accounting.gl_balance_monitor_events (monitor_id, recorded_at DESC);

DROP TRIGGER IF EXISTS trg_bmon_evt_immutable ON accounting.gl_balance_monitor_events;
CREATE TRIGGER trg_bmon_evt_immutable
    BEFORE UPDATE OR DELETE ON accounting.gl_balance_monitor_events
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_block_audit_erasure();

-- Synchronous AFTER trigger on `accounting.gl_account_volumes`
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

            IF v_mon.notify_user_id IS NOT NULL AND v_mon.notify_staff_id IS NOT NULL THEN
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

DROP TRIGGER IF EXISTS trg_gl_vol_eval_monitors ON accounting.gl_account_volumes;
CREATE TRIGGER trg_gl_vol_eval_monitors
    AFTER INSERT OR UPDATE ON accounting.gl_account_volumes
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_trg_evaluate_gl_balance_monitors();

-- ============================================================================
-- SECTION 5: FORCE RLS, GRANTS, LEAST-PRIVILEGE RPCs, & DOCUMENTATION
-- ============================================================================

DO $$
DECLARE
    v_tbl TEXT;
BEGIN
    FOREACH v_tbl IN ARRAY ARRAY[
        'recon_matching_rules', 'recon_statement_imports', 'recon_external_entries',
        'recon_runs', 'recon_matches', 'recon_exceptions',
        'gl_fund_lots', 'gl_fund_lot_allocations',
        'gl_balance_monitors', 'gl_balance_monitor_events'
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

-- Catalog read policy
DROP POLICY IF EXISTS p_recon_rules_read ON accounting.recon_matching_rules;
CREATE POLICY p_recon_rules_read ON accounting.recon_matching_rules
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING ((SELECT security_iam.fn_current_actor_is_active()));

-- Office-scoped RLS policies for `app_core_runtime`
DROP POLICY IF EXISTS p_recon_imp_select ON accounting.recon_statement_imports;
CREATE POLICY p_recon_imp_select ON accounting.recon_statement_imports
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING (
        (SELECT security_iam.fn_current_actor_is_active())
        AND NOT (SELECT security_iam.fn_actor_denied_office(office_code))
        AND EXISTS (
            SELECT 1 FROM security_iam.user_role_assignments ura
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

DROP POLICY IF EXISTS p_recon_ext_select ON accounting.recon_external_entries;
CREATE POLICY p_recon_ext_select ON accounting.recon_external_entries
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING (EXISTS (SELECT 1 FROM accounting.recon_statement_imports i WHERE i.import_id = recon_external_entries.import_id));

DROP POLICY IF EXISTS p_recon_runs_select ON accounting.recon_runs;
CREATE POLICY p_recon_runs_select ON accounting.recon_runs
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING (
        (SELECT security_iam.fn_current_actor_is_active())
        AND NOT (SELECT security_iam.fn_actor_denied_office(office_code))
        AND EXISTS (
            SELECT 1 FROM security_iam.user_role_assignments ura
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

DROP POLICY IF EXISTS p_recon_matches_select ON accounting.recon_matches;
CREATE POLICY p_recon_matches_select ON accounting.recon_matches
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING (EXISTS (SELECT 1 FROM accounting.recon_runs r WHERE r.run_id = recon_matches.run_id));

DROP POLICY IF EXISTS p_recon_exc_select ON accounting.recon_exceptions;
CREATE POLICY p_recon_exc_select ON accounting.recon_exceptions
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING (
        (SELECT security_iam.fn_current_actor_is_active())
        AND NOT (SELECT security_iam.fn_actor_denied_office(office_code))
        AND EXISTS (
            SELECT 1 FROM security_iam.user_role_assignments ura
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

DROP POLICY IF EXISTS p_fund_lots_select ON accounting.gl_fund_lots;
CREATE POLICY p_fund_lots_select ON accounting.gl_fund_lots
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING (
        (SELECT security_iam.fn_current_actor_is_active())
        AND NOT (SELECT security_iam.fn_actor_denied_office(office_code))
        AND EXISTS (
            SELECT 1 FROM security_iam.user_role_assignments ura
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

DROP POLICY IF EXISTS p_fund_lot_alloc_select ON accounting.gl_fund_lot_allocations;
CREATE POLICY p_fund_lot_alloc_select ON accounting.gl_fund_lot_allocations
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING (EXISTS (SELECT 1 FROM accounting.gl_fund_lots l WHERE l.lot_id = gl_fund_lot_allocations.lot_id));

DROP POLICY IF EXISTS p_bmon_select ON accounting.gl_balance_monitors;
CREATE POLICY p_bmon_select ON accounting.gl_balance_monitors
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING (
        (SELECT security_iam.fn_current_actor_is_active())
        AND (office_code IS NULL OR NOT (SELECT security_iam.fn_actor_denied_office(office_code)))
        AND EXISTS (
            SELECT 1 FROM security_iam.user_role_assignments ura
            JOIN security_iam.roles r ON r.role_code = ura.role_code
            JOIN ref_data.offices ou  ON ou.office_code = ura.scoped_office_code
            WHERE ura.user_id = (SELECT security_iam.current_actor_id())
              AND ura.role_code = (SELECT security_iam.current_active_role())
              AND ura.status = 'ACTIVE' AND now() <@ ura.valid_period
              AND (
                  r.default_scope = 'INSTITUTION_WIDE'
                  OR (office_code IS NOT NULL AND r.default_scope = 'SUBTREE'      AND home_org_path <@ ou.org_path)
                  OR (office_code IS NOT NULL AND r.default_scope = 'EXACT_OFFICE' AND home_org_path =  ou.org_path)
              )
        )
    );

DROP POLICY IF EXISTS p_bmon_evt_select ON accounting.gl_balance_monitor_events;
CREATE POLICY p_bmon_evt_select ON accounting.gl_balance_monitor_events
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING (
        NOT (SELECT security_iam.fn_actor_denied_office(office_code))
        AND EXISTS (SELECT 1 FROM accounting.gl_balance_monitors m WHERE m.monitor_id = gl_balance_monitor_events.monitor_id)
    );

-- View grants
REVOKE ALL ON reporting.v_fund_lineage_pool_attribution FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT SELECT ON reporting.v_fund_lineage_pool_attribution TO app_core_runtime, service_role, postgres;

-- Function privileges (least privilege!)
REVOKE ALL ON FUNCTION accounting.fn_run_statement_reconciliation(UUID, DATE, BOOLEAN)
    FROM PUBLIC, anon, authenticated, app_core_runtime, dba_maint_group;
GRANT EXECUTE ON FUNCTION accounting.fn_run_statement_reconciliation(UUID, DATE, BOOLEAN)
    TO service_role, postgres;

REVOKE ALL ON FUNCTION accounting.fn_run_subledger_gl_recon(TEXT, TEXT, DATE)
    FROM PUBLIC, anon, authenticated, app_core_runtime, dba_maint_group;
GRANT EXECUTE ON FUNCTION accounting.fn_run_subledger_gl_recon(TEXT, TEXT, DATE)
    TO service_role, postgres;

REVOKE ALL ON FUNCTION accounting.fn_apply_line_to_fund_lineage(TEXT, BIGINT, BIGINT, TEXT, BIGINT, TEXT, TEXT, BIGINT, DATE, TEXT, TEXT)
    FROM PUBLIC, anon, authenticated, app_core_runtime, dba_maint_group;
GRANT EXECUTE ON FUNCTION accounting.fn_apply_line_to_fund_lineage(TEXT, BIGINT, BIGINT, TEXT, BIGINT, TEXT, TEXT, BIGINT, DATE, TEXT, TEXT)
    TO service_role, postgres;

-- Table comments (all 10 new tables)
COMMENT ON TABLE accounting.recon_matching_rules IS 'Deterministic reconciliation matching rules supporting 1:1, 1:N, N:1 cardinalities, date windows, and 180-day RAK aging.';
COMMENT ON TABLE accounting.recon_statement_imports IS 'External bank statement/payment rail/vault count import headers (MT940, CAMT.053, BI-FAST, QRIS, SWIFT, Cash Vault).';
COMMENT ON TABLE accounting.recon_external_entries IS 'Strictly immutable external statement lines validated against import header currency.';
COMMENT ON TABLE accounting.recon_runs IS 'Audit trail of deterministic reconciliation executions (EXTERNAL_STATEMENT, SUBLEDGER_VS_GL, RAK_INTERBRANCH).';
COMMENT ON TABLE accounting.recon_matches IS '1:1, 1:N, and N:1 reconciliation matches guarded by 4 partial UNIQUE exclusivity indexes and cross-mode currency checks.';
COMMENT ON TABLE accounting.recon_exceptions IS 'Open/resolved reconciliation discrepancies requiring 4-eyes approval ticket for WAIVED_4EYES or POSTED batch for ADJUSTMENT_POSTED.';
COMMENT ON TABLE accounting.gl_fund_lots IS 'Restricted fund lot lineage tracker supporting FIFO_RESTRICTED (incl. 354-day lunar Haul on 261100 Zakat), LOCKED_CORPUS (263100 Perpetual Waqf), and PROPORTIONAL_HAMILTON.';
COMMENT ON TABLE accounting.gl_fund_lot_allocations IS 'Strictly append-only audit log mapping each outflow GL line to consumed fund lots.';
COMMENT ON TABLE accounting.gl_balance_monitors IS 'Declarative GL balance threshold monitors supporting EDGE (transition-only) and LEVEL (persisting breach) alerting.';
COMMENT ON TABLE accounting.gl_balance_monitor_events IS 'Strictly append-only breach/recovery transition log linked logically to platform_ops.outbox_events and user_notifications.';

COMMIT;
