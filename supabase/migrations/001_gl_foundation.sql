-- ============================================================================
-- SLICE 001: CORE GENERAL LEDGER FOUNDATION (PostgreSQL 17.12 / Supabase)
-- Source Decisions: docs/FINERACT_TO_SUPABASE_DECISIONS.md (Unit 01)
--   - 1A.1 acc_gl_account                -> gl_accounts (ADAPT)
--   - 1A.2 acc_gl_journal_entry          -> gl_ledgers + gl_journal_batches + gl_journal_lines (ADAPT)
--   - 1A.3 acc_gl_closure                -> gl_closures (ADAPT)
--   - 1A.4 acc_gl_financial_activity_... -> gl_financial_activity_accounts (ADAPT)
--   - 1B.4 m_external_asset_owner_*      -> external_owner_id & fund_pool_code hooks (DEFER)
-- ZERO FLOAT policy: all monetary columns strictly BIGINT signed minor units (DR > 0, CR < 0).
-- ============================================================================

BEGIN;

-- Ensure extensions live cleanly in Supabase's dedicated `extensions` schema
CREATE EXTENSION IF NOT EXISTS ltree WITH SCHEMA extensions;
CREATE EXTENSION IF NOT EXISTS btree_gist WITH SCHEMA extensions;

-- ----------------------------------------------------------------------------
-- 1. gl_ledgers — Neutral Universal Base + Extension Delta Ledgers
--    Maps to: SAP S/4HANA Base + Extension Pattern (Omar approved Neutral BASE_0L)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.gl_ledgers (
    ledger_code       TEXT PRIMARY KEY,
    ledger_type       TEXT NOT NULL CHECK (ledger_type IN ('LEADING_BASE', 'EXTENSION_DELTA')),
    base_ledger_code  TEXT REFERENCES public.gl_ledgers(ledger_code) ON DELETE RESTRICT,
    accounting_std    TEXT NOT NULL,
    description       TEXT NOT NULL,
    is_active         BOOLEAN NOT NULL DEFAULT TRUE,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_ledger_base_link CHECK (
        (ledger_type = 'LEADING_BASE' AND base_ledger_code IS NULL)
        OR (ledger_type = 'EXTENSION_DELTA' AND base_ledger_code IS NOT NULL)
    )
);

-- ----------------------------------------------------------------------------
-- 2. gl_accounts — Atomic Leaf Chart of Accounts (COA)
--    Maps to: Fineract `acc_gl_account` (1A.1 ADAPT) + Research #1 Atomic Leaves
--    NOTE: Reporting hierarchies (PSAK/AAOIFI/BNM/SAMA) live separately in Slice 002!
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.gl_accounts (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    gl_code                 TEXT NOT NULL UNIQUE,
    name                    TEXT NOT NULL,
    parent_id               BIGINT REFERENCES public.gl_accounts(id) ON DELETE RESTRICT,
    hierarchy               extensions.ltree NOT NULL,
    account_class           TEXT NOT NULL CHECK (account_class IN (
                                'ASSET', 'CONTRA_ASSET', 'LIABILITY',
                                'MEZZANINE_OR_LIABILITY', 'MEZZANINE_RESERVE',
                                'EQUITY', 'REVENUE', 'EXPENSE',
                                'EXPENSE_OR_ATTRIBUTION', 'ZAKAT_EXPENSE', 'TAX_EXPENSE',
                                'INTERBRANCH_ASSET', 'INTERBRANCH_LIABILITY',
                                'OBS_MEMO_DR', 'OBS_MEMO_CR'
                            )),
    account_usage           TEXT NOT NULL CHECK (account_usage IN ('HEADER', 'DETAIL')),
    normal_balance          CHAR(2) NOT NULL CHECK (normal_balance IN ('DR', 'CR')),
    sharia_contract_tag     TEXT NOT NULL DEFAULT 'GENERAL',
    delta_capable           BOOLEAN NOT NULL DEFAULT FALSE,
    manual_entries_allowed  BOOLEAN NOT NULL DEFAULT TRUE,
    disabled                BOOLEAN NOT NULL DEFAULT FALSE,
    description             TEXT,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_no_self_parent CHECK (parent_id IS NULL OR parent_id <> id),
    CONSTRAINT chk_header_no_manual CHECK (NOT (account_usage = 'HEADER' AND manual_entries_allowed = TRUE))
);

CREATE INDEX IF NOT EXISTS idx_gl_accounts_parent ON public.gl_accounts (parent_id);
CREATE INDEX IF NOT EXISTS idx_gl_accounts_hierarchy ON public.gl_accounts USING GIST (hierarchy);

-- ----------------------------------------------------------------------------
-- 3. gl_financial_activity_accounts — Institution Wiring Switchboard
--    Maps to: Fineract `acc_gl_financial_activity_account` (1A.4 ADAPT)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.gl_financial_activity_accounts (
    id             BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    activity_code  TEXT NOT NULL UNIQUE,
    gl_account_id  BIGINT NOT NULL REFERENCES public.gl_accounts(id) ON DELETE RESTRICT,
    description    TEXT NOT NULL,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

-- Guard: Financial activity must point to an active DETAIL account (never HEADER or disabled)
CREATE OR REPLACE FUNCTION public.fn_validate_activity_account()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_acc RECORD;
BEGIN
    SELECT account_usage, disabled, gl_code INTO v_acc
    FROM public.gl_accounts
    WHERE id = NEW.gl_account_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'GL_ACCOUNT_NOT_FOUND: account id % does not exist.', NEW.gl_account_id;
    END IF;
    IF v_acc.account_usage <> 'DETAIL' THEN
        RAISE EXCEPTION 'INVALID_ACTIVITY_ACCOUNT: % (%) must be DETAIL, not HEADER.', v_acc.gl_code, NEW.activity_code;
    END IF;
    IF v_acc.disabled THEN
        RAISE EXCEPTION 'GL_ACCOUNT_DISABLED: % (%) is disabled.', v_acc.gl_code, NEW.activity_code;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_validate_activity_account ON public.gl_financial_activity_accounts;
CREATE TRIGGER trg_validate_activity_account
    BEFORE INSERT OR UPDATE ON public.gl_financial_activity_accounts
    FOR EACH ROW EXECUTE FUNCTION public.fn_validate_activity_account();

-- ----------------------------------------------------------------------------
-- 4. gl_closures — Per-Branch Accounting Period Locks
--    Maps to: Fineract `acc_gl_closure` (1A.3 ADAPT, dead `is_deleted` removed)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.gl_closures (
    id            BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    office_code   TEXT NOT NULL,
    closing_date  DATE NOT NULL,
    comments      TEXT,
    created_by    TEXT NOT NULL,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (office_code, closing_date)
);

CREATE INDEX IF NOT EXISTS idx_gl_closures_office_date ON public.gl_closures (office_code, closing_date DESC);

-- Guard: New closure must be strictly newer than the latest closure for the same office
CREATE OR REPLACE FUNCTION public.fn_validate_gl_closure_insert()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_latest DATE;
BEGIN
    SELECT MAX(closing_date) INTO v_latest
    FROM public.gl_closures
    WHERE office_code = NEW.office_code;

    IF v_latest IS NOT NULL AND NEW.closing_date <= v_latest THEN
        RAISE EXCEPTION 'ACCOUNTING_CLOSED: new closing_date % for office % must be after latest closure %.',
            NEW.closing_date, NEW.office_code, v_latest;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_validate_gl_closure_insert ON public.gl_closures;
CREATE TRIGGER trg_validate_gl_closure_insert
    BEFORE INSERT ON public.gl_closures
    FOR EACH ROW EXECUTE FUNCTION public.fn_validate_gl_closure_insert();

-- Guard: Only the latest closure for an office can be deleted (reopened)
CREATE OR REPLACE FUNCTION public.fn_validate_gl_closure_delete()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_latest DATE;
BEGIN
    SELECT MAX(closing_date) INTO v_latest
    FROM public.gl_closures
    WHERE office_code = OLD.office_code;

    IF v_latest IS NOT NULL AND OLD.closing_date < v_latest THEN
        RAISE EXCEPTION 'GL_CLOSURE_INVALID_DELETE: cannot delete closure % for office % while newer closure % exists.',
            OLD.closing_date, OLD.office_code, v_latest;
    END IF;
    RETURN OLD;
END;
$$;

DROP TRIGGER IF EXISTS trg_validate_gl_closure_delete ON public.gl_closures;
CREATE TRIGGER trg_validate_gl_closure_delete
    BEFORE DELETE ON public.gl_closures
    FOR EACH ROW EXECUTE FUNCTION public.fn_validate_gl_closure_delete();

-- ----------------------------------------------------------------------------
-- 5. gl_journal_batches — Immutable Journal Header (T24 INAU -> POSTED -> REVERSED)
--    Maps to: Fineract `acc_gl_journal_entry` header concerns (1A.2 ADAPT)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.gl_journal_batches (
    batch_id           BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    batch_uuid         UUID NOT NULL DEFAULT gen_random_uuid() UNIQUE,
    ledger_code        TEXT NOT NULL REFERENCES public.gl_ledgers(ledger_code) ON DELETE RESTRICT,
    posting_date       DATE NOT NULL,
    value_date         DATE NOT NULL,
    business_date      DATE NOT NULL,
    idempotency_key    TEXT NOT NULL,
    source_module      TEXT NOT NULL,
    source_ref_id      TEXT,
    status             TEXT NOT NULL DEFAULT 'POSTED' CHECK (status IN ('INAU', 'POSTED', 'REVERSED')),
    is_manual          BOOLEAN NOT NULL DEFAULT FALSE,
    maker_id           TEXT NOT NULL,
    checker_id         TEXT,
    reverses_batch_id  BIGINT REFERENCES public.gl_journal_batches(batch_id) ON DELETE RESTRICT,
    description        TEXT NOT NULL,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    posted_at          TIMESTAMPTZ,
    UNIQUE (ledger_code, idempotency_key),
    CONSTRAINT chk_maker_checker_distinct CHECK (checker_id IS NULL OR checker_id <> maker_id),
    CONSTRAINT chk_manual_requires_checker CHECK (NOT (is_manual = TRUE AND status = 'POSTED' AND checker_id IS NULL)),
    CONSTRAINT chk_no_self_reversal CHECK (reverses_batch_id IS NULL OR reverses_batch_id <> batch_id)
);

-- A single original batch can be reversed at most once
CREATE UNIQUE INDEX IF NOT EXISTS uq_gl_batches_single_reversal
    ON public.gl_journal_batches (reverses_batch_id)
    WHERE reverses_batch_id IS NOT NULL;

-- Immutability guard on journal batch headers: NO DELETE ever; ONLY valid state transitions
CREATE OR REPLACE FUNCTION public.fn_guard_gl_batch_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: deleting gl_journal_batches (batch_id=%) is forbidden. Post a reversal batch instead.', OLD.batch_id;
    END IF;

    -- Prevent mutating any immutable identity, date, ledger, or audit column
    IF NEW.batch_id          <> OLD.batch_id
    OR NEW.batch_uuid        <> OLD.batch_uuid
    OR NEW.ledger_code       <> OLD.ledger_code
    OR NEW.posting_date      <> OLD.posting_date
    OR NEW.value_date        <> OLD.value_date
    OR NEW.business_date     <> OLD.business_date
    OR NEW.idempotency_key   <> OLD.idempotency_key
    OR NEW.source_module     <> OLD.source_module
    OR NEW.source_ref_id     IS DISTINCT FROM OLD.source_ref_id
    OR NEW.is_manual         <> OLD.is_manual
    OR NEW.maker_id          <> OLD.maker_id
    OR NEW.reverses_batch_id IS DISTINCT FROM OLD.reverses_batch_id
    OR NEW.description       <> OLD.description
    OR NEW.created_at        <> OLD.created_at THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: immutable columns on gl_journal_batches (batch_id=%) cannot be modified.', OLD.batch_id;
    END IF;

    -- Only permit INAU -> POSTED or POSTED -> REVERSED
    IF NOT (
        (OLD.status = 'INAU'   AND NEW.status = 'POSTED')
        OR (OLD.status = 'POSTED' AND NEW.status = 'REVERSED')
    ) THEN
        RAISE EXCEPTION 'INVALID_BATCH_TRANSITION: cannot transition batch_id=% from % to %.', OLD.batch_id, OLD.status, NEW.status;
    END IF;

    -- Once checker_id is recorded, it cannot be changed
    IF OLD.checker_id IS NOT NULL AND NEW.checker_id IS DISTINCT FROM OLD.checker_id THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: checker_id cannot be altered once assigned on batch_id=%.', OLD.batch_id;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_guard_gl_batch_mutation ON public.gl_journal_batches;
CREATE TRIGGER trg_guard_gl_batch_mutation
    BEFORE UPDATE OR DELETE ON public.gl_journal_batches
    FOR EACH ROW EXECUTE FUNCTION public.fn_guard_gl_batch_mutation();

-- ----------------------------------------------------------------------------
-- 6. gl_journal_lines — Strictly Append-Only Double-Entry Lines
--    Signed BIGINT Minor Units: DEBIT > 0, CREDIT < 0 (ZERO FLOAT!)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.gl_journal_lines (
    line_id                   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    batch_id                  BIGINT NOT NULL REFERENCES public.gl_journal_batches(batch_id) ON DELETE RESTRICT,
    line_no                   SMALLINT NOT NULL CHECK (line_no >= 1),
    office_code               TEXT NOT NULL,
    counterparty_office_code  TEXT,
    gl_account_id             BIGINT NOT NULL REFERENCES public.gl_accounts(id) ON DELETE RESTRICT,
    currency_code             TEXT NOT NULL CHECK (char_length(currency_code) >= 3),
    amount_minor              BIGINT NOT NULL CHECK (amount_minor <> 0),
    lcy_amount_minor          BIGINT NOT NULL CHECK (lcy_amount_minor <> 0),
    fund_pool_code            TEXT NOT NULL DEFAULT 'OWN_EQUITY' CHECK (fund_pool_code IN (
                                  'OWN_EQUITY', 'DEPOSIT_POOL', 'QUASI_EQUITY_POOL',
                                  'RIA_OBS_POOL', 'SOCIAL_FUND'
                              )),
    external_owner_id         TEXT, -- Future hook for Unit 01 1B.4 (Channeling / Sukuk)
    open_item_ref             TEXT, -- Mandatory tracking hook for RAK 180-day aging (POJK 2/2022 Pasal 43)
    memo                      TEXT,
    UNIQUE (batch_id, line_no)
);

CREATE INDEX IF NOT EXISTS idx_gl_lines_batch ON public.gl_journal_lines (batch_id);
CREATE INDEX IF NOT EXISTS idx_gl_lines_office_acc ON public.gl_journal_lines (office_code, gl_account_id, currency_code);
CREATE INDEX IF NOT EXISTS idx_gl_lines_rak_open ON public.gl_journal_lines (open_item_ref) WHERE open_item_ref IS NOT NULL;

-- Pre-insert guard on lines: account must be DETAIL/active + manual flag + GL Closure Gate!
CREATE OR REPLACE FUNCTION public.fn_validate_gl_line_insert()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_acc    RECORD;
    v_batch  RECORD;
    v_closed DATE;
BEGIN
    SELECT batch_id, posting_date, is_manual, status INTO v_batch
    FROM public.gl_journal_batches
    WHERE batch_id = NEW.batch_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'BATCH_NOT_FOUND: batch_id % does not exist.', NEW.batch_id;
    END IF;
    IF v_batch.status = 'REVERSED' THEN
        RAISE EXCEPTION 'BATCH_REVERSED: cannot add lines to reversed batch_id %.', NEW.batch_id;
    END IF;

    SELECT gl_code, account_usage, disabled, manual_entries_allowed INTO v_acc
    FROM public.gl_accounts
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
    IF v_batch.is_manual AND NOT v_acc.manual_entries_allowed THEN
        RAISE EXCEPTION 'MANUAL_ENTRY_NOT_ALLOWED: account % does not allow manual journal entries.', v_acc.gl_code;
    END IF;

    -- Per-branch GL Closure Gate
    SELECT MAX(closing_date) INTO v_closed
    FROM public.gl_closures
    WHERE office_code = NEW.office_code;

    IF v_closed IS NOT NULL AND v_batch.posting_date <= v_closed THEN
        RAISE EXCEPTION 'ACCOUNTING_CLOSED: cannot post on % for office % (closed through %).',
            v_batch.posting_date, NEW.office_code, v_closed;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_validate_gl_line_insert ON public.gl_journal_lines;
CREATE TRIGGER trg_validate_gl_line_insert
    BEFORE INSERT ON public.gl_journal_lines
    FOR EACH ROW EXECUTE FUNCTION public.fn_validate_gl_line_insert();

-- Unconditional Append-Only guard on gl_journal_lines
CREATE OR REPLACE FUNCTION public.fn_block_gl_line_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: gl_journal_lines cannot be updated or deleted. Post a reversing journal batch instead.';
END;
$$;

DROP TRIGGER IF EXISTS trg_block_gl_line_mutation ON public.gl_journal_lines;
CREATE TRIGGER trg_block_gl_line_mutation
    BEFORE UPDATE OR DELETE ON public.gl_journal_lines
    FOR EACH ROW EXECUTE FUNCTION public.fn_block_gl_line_mutation();

-- Prevent deleting any GL account that has children or journal lines (extra explicit message)
CREATE OR REPLACE FUNCTION public.fn_block_gl_account_delete()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM public.gl_accounts WHERE parent_id = OLD.id) THEN
        RAISE EXCEPTION 'GL_ACCOUNT_HAS_CHILDREN: cannot delete GL account % with child accounts.', OLD.gl_code;
    END IF;
    IF EXISTS (SELECT 1 FROM public.gl_journal_lines WHERE gl_account_id = OLD.id) THEN
        RAISE EXCEPTION 'GL_ACCOUNT_HAS_ENTRIES: cannot delete GL account % referenced by journal lines.', OLD.gl_code;
    END IF;
    RETURN OLD;
END;
$$;

DROP TRIGGER IF EXISTS trg_block_gl_account_delete ON public.gl_accounts;
CREATE TRIGGER trg_block_gl_account_delete
    BEFORE DELETE ON public.gl_accounts
    FOR EACH ROW EXECUTE FUNCTION public.fn_block_gl_account_delete();

-- ----------------------------------------------------------------------------
-- 7. Deferred Commit-Time Double-Entry & Per-Branch/Currency RAK Balancer
--    Fires on COMMIT (both header insert & line insert) so empty headers AND
--    unbalanced batches AND cross-branch entries missing RAK legs ALL FAIL!
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_assert_gl_batch_balanced()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_line_count  INT;
    v_imbalanced  RECORD;
BEGIN
    SELECT COUNT(*) INTO v_line_count
    FROM public.gl_journal_lines
    WHERE batch_id = NEW.batch_id;

    IF v_line_count < 2 THEN
        RAISE EXCEPTION 'DOUBLE_ENTRY_VIOLATION: batch_id % requires at least 2 journal lines (found %).',
            NEW.batch_id, v_line_count;
    END IF;

    SELECT office_code, currency_code,
           SUM(amount_minor)     AS net_orig,
           SUM(lcy_amount_minor) AS net_lcy
    INTO v_imbalanced
    FROM public.gl_journal_lines
    WHERE batch_id = NEW.batch_id
    GROUP BY office_code, currency_code
    HAVING SUM(amount_minor) <> 0 OR SUM(lcy_amount_minor) <> 0
    LIMIT 1;

    IF FOUND THEN
        RAISE EXCEPTION 'DOUBLE_ENTRY_VIOLATION: batch_id % unbalanced for office % currency % (net_orig=%, net_lcy=%). Check debits/credits and RAK clearing legs.',
            NEW.batch_id, v_imbalanced.office_code, v_imbalanced.currency_code,
            v_imbalanced.net_orig, v_imbalanced.net_lcy;
    END IF;

    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_assert_gl_batch_balanced_hdr ON public.gl_journal_batches;
CREATE CONSTRAINT TRIGGER trg_assert_gl_batch_balanced_hdr
    AFTER INSERT ON public.gl_journal_batches
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION public.fn_assert_gl_batch_balanced();

DROP TRIGGER IF EXISTS trg_assert_gl_batch_balanced_ln ON public.gl_journal_lines;
CREATE CONSTRAINT TRIGGER trg_assert_gl_batch_balanced_ln
    AFTER INSERT ON public.gl_journal_lines
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION public.fn_assert_gl_batch_balanced();

-- ----------------------------------------------------------------------------
-- 8. Row-Level Security (ENABLE + FORCE RLS on all 6 tables)
--    Locked down by default: `anon` gets zero access; `service_role`/`postgres`
--    operate safely until Unit 02 adds branch-scoped `authenticated` policies.
-- ----------------------------------------------------------------------------
DO $$
DECLARE
    t TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY[
        'gl_ledgers',
        'gl_accounts',
        'gl_financial_activity_accounts',
        'gl_closures',
        'gl_journal_batches',
        'gl_journal_lines'
    ] LOOP
        EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY;', t);
        EXECUTE format('ALTER TABLE public.%I FORCE ROW LEVEL SECURITY;', t);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON public.%I;', t);
        EXECUTE format(
            'CREATE POLICY backend_full_access ON public.%I FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);',
            t
        );
    END LOOP;
END;
$$;

-- ----------------------------------------------------------------------------
-- 9. Starter Seed Data (Idempotent — Neutral BASE_0L + 13 Atomic Islamic Leaves)
-- ----------------------------------------------------------------------------
INSERT INTO public.gl_ledgers (ledger_code, ledger_type, base_ledger_code, accounting_std, description)
VALUES
    ('BASE_0L',         'LEADING_BASE',    NULL,      'UNIVERSAL_NEUTRAL', 'Neutral Universal Operational Ledger (country-agnostic economic truth)'),
    ('EXT_ID_PSAK',     'EXTENSION_DELTA', 'BASE_0L', 'ID_PSAK_401_413',   'Indonesia PSAK 401 (Rev. 2025) / PSAK 402-407 / PSAK 413 delta adjustments'),
    ('EXT_OJK_PRUD',    'EXTENSION_DELTA', 'BASE_0L', 'ID_OJK_PPKA',       'Indonesia OJK POJK 2/2022 PPKA prudential adjustments for KPMM'),
    ('EXT_AAOIFI',      'EXTENSION_DELTA', 'BASE_0L', 'AAOIFI_FAS_1R_47',  'AAOIFI FAS 1R / 28 / 30 / 32 / 33 / 35 (PER/IRR & Stage 3 suspense) deltas'),
    ('EXT_MY_BNM_MFRS', 'EXTENSION_DELTA', 'BASE_0L', 'MY_BNM_MFRS',       'Malaysia BNM / MFRS 9 & 16 & 1% Regulatory Reserve deltas'),
    ('EXT_SA_SAMA_IFRS','EXTENSION_DELTA', 'BASE_0L', 'SA_SAMA_IFRS',      'Saudi Arabia SAMA / SOCPA IFRS 9 & 16 & 25% Statutory Reserve deltas')
ON CONFLICT (ledger_code) DO NOTHING;

-- Root HEADER account first
INSERT INTO public.gl_accounts (
    gl_code, name, parent_id, hierarchy, account_class, account_usage,
    normal_balance, sharia_contract_tag, delta_capable, manual_entries_allowed, description
)
VALUES
    ('100000', 'Assets (Header)', NULL, '100000'::extensions.ltree, 'ASSET', 'HEADER', 'DR', 'GENERAL', FALSE, FALSE, 'Top-level Asset header — non-postable')
ON CONFLICT (gl_code) DO NOTHING;

-- 12 starter DETAIL leaf accounts mapped cleanly to Research #1 atomic codes
INSERT INTO public.gl_accounts (
    gl_code, name, parent_id, hierarchy, account_class, account_usage,
    normal_balance, sharia_contract_tag, delta_capable, manual_entries_allowed, description
)
VALUES
    ('101100', 'Cash in Vault, ATM & Teller', (SELECT id FROM public.gl_accounts WHERE gl_code = '100000'), '100000.101100'::extensions.ltree, 'ASSET', 'DETAIL', 'DR', 'GENERAL', FALSE, TRUE, 'Physical cash across branch vaults and active teller drawers'),
    ('121100', 'Murabaha Financing - Gross Receivable', (SELECT id FROM public.gl_accounts WHERE gl_code = '100000'), '100000.121100'::extensions.ltree, 'ASSET', 'DETAIL', 'DR', 'MURABAHA', FALSE, FALSE, 'Gross Piutang Murabahah (principal + disclosed margin)'),
    ('121200', 'Murabaha - Deferred Margin / Unearned Profit', (SELECT id FROM public.gl_accounts WHERE gl_code = '100000'), '100000.121200'::extensions.ltree, 'CONTRA_ASSET', 'DETAIL', 'CR', 'MURABAHA', TRUE, FALSE, 'Contra-asset Margin Murabahah Tangguhan'),
    ('121900', 'Allowance for Impairment (CKPN/ECL) - Sale Financing', (SELECT id FROM public.gl_accounts WHERE gl_code = '100000'), '100000.121900'::extensions.ltree, 'CONTRA_ASSET', 'DETAIL', 'CR', 'GENERAL', TRUE, FALSE, 'Contra-asset Cadangan CKPN/ECL deducted under Assets'),
    ('141100', 'Murabaha Inventory Held for Sale (Pre-Transfer)', (SELECT id FROM public.gl_accounts WHERE gl_code = '100000'), '100000.141100'::extensions.ltree, 'ASSET', 'DETAIL', 'DR', 'MURABAHA', FALSE, FALSE, 'Aset Murabahah proving bank Qabd ownership before onward sale'),
    ('211100', 'Customer Deposits - Wadiah Yad Dhamanah', NULL, '200000.211100'::extensions.ltree, 'LIABILITY', 'DETAIL', 'CR', 'WADIAH_DHAMANAH', FALSE, FALSE, 'Principal-guaranteed customer demand & savings deposits'),
    ('262100', 'Dana Kebajikan - Late Payment Fines (Ta''zir)', NULL, '200000.262100'::extensions.ltree, 'LIABILITY', 'DETAIL', 'CR', 'CHARITY_TAZIR', FALSE, FALSE, 'Ring-fenced social/charity liability — NEVER bank revenue'),
    ('311100', 'Unrestricted Mudharabah Investment Accounts', NULL, '300000.311100'::extensions.ltree, 'MEZZANINE_OR_LIABILITY', 'DETAIL', 'CR', 'MUDHARABAH_MUTLAQAH', FALSE, FALSE, 'DST/Dana (ID PSAK) / Quasi-Equity (AAOIFI) / Liability (MY/SA)'),
    ('811100', 'RAK Receivable - Due from Head Office', NULL, '800000.811100'::extensions.ltree, 'INTERBRANCH_ASSET', 'DETAIL', 'DR', 'INTERBRANCH_RAK', FALSE, FALSE, 'Branch claim on Head Office hub (must net to 0 at consolidation)'),
    ('811200', 'RAK Receivable - Due from Branch (HO Books)', NULL, '800000.811200'::extensions.ltree, 'INTERBRANCH_ASSET', 'DETAIL', 'DR', 'INTERBRANCH_RAK', FALSE, FALSE, 'HO hub claim on branch (POJK 2/2022 180-day aging monitored)'),
    ('821100', 'RAK Payable - Due to Head Office', NULL, '800000.821100'::extensions.ltree, 'INTERBRANCH_LIABILITY', 'DETAIL', 'CR', 'INTERBRANCH_RAK', FALSE, FALSE, 'Branch obligation to Head Office hub'),
    ('821200', 'RAK Payable - Due to Branch (HO Books)', NULL, '800000.821200'::extensions.ltree, 'INTERBRANCH_LIABILITY', 'DETAIL', 'CR', 'INTERBRANCH_RAK', FALSE, FALSE, 'HO hub obligation to branch')
ON CONFLICT (gl_code) DO NOTHING;

-- Financial Activity Switchboard Wiring
INSERT INTO public.gl_financial_activity_accounts (activity_code, gl_account_id, description)
VALUES
    ('CASH_AT_MAINVAULT',   (SELECT id FROM public.gl_accounts WHERE gl_code = '101100'), 'Default physical cash vault & teller control account'),
    ('RAK_DUE_FROM_HO',     (SELECT id FROM public.gl_accounts WHERE gl_code = '811100'), 'Branch-side RAK receivable from Head Office hub'),
    ('RAK_DUE_FROM_BRANCH', (SELECT id FROM public.gl_accounts WHERE gl_code = '811200'), 'HO-side RAK receivable from originating/transacting branch'),
    ('RAK_DUE_TO_HO',       (SELECT id FROM public.gl_accounts WHERE gl_code = '821100'), 'Branch-side RAK payable to Head Office hub'),
    ('RAK_DUE_TO_BRANCH',   (SELECT id FROM public.gl_accounts WHERE gl_code = '821200'), 'HO-side RAK payable to originating/transacting branch'),
    ('DANA_KEBAJIKAN_TAZIR',(SELECT id FROM public.gl_accounts WHERE gl_code = '262100'), 'Mandatory charity destination for late-payment Ta''zir fines')
ON CONFLICT (activity_code) DO NOTHING;

COMMIT;
