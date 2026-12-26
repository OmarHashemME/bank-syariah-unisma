-- ============================================================================
-- SLICE 002: 17-SCHEMA DAG TOPOLOGY, SHARIAH FIREWALLS, FULL ATOMIC COA &
--            MULTI-GAAP STAR SCHEMA (`reporting`) — PostgreSQL 17.12
--
-- Source Decisions:
--   - Omar-approved 17-Schema DAG Topology (Research #4 + security_iam split)
--   - Unit 01 Items: 1A.1 (multi-taxonomy), 1A.5 (accounting rules),
--                    1B.3 (Star Schema replacing Fineract 3-table summary mess)
--   - Research #1: All 9 top headers + 68 atomic leaf accounts (101100..924100)
--   - Research #4: Zero FKs from `accounting` to operational schemas,
--                  Fatwa 123/2018 Baitul Maal firewall,
--                  POJK 17/2024 Pasal 17 Off-BS Penitipan Emas isolation,
--                  PSAK 401 (Rev. 2025) `Dana` & PSAK 413 readiness.
--
-- ZERO FLOAT policy: all monetary columns strictly BIGINT signed minor units.
-- 100% standard open-source PostgreSQL 17 SQL (zero Supabase vendor lock-in).
-- ============================================================================

BEGIN;

-- Ensure extensions exist in dedicated `extensions` schema
CREATE EXTENSION IF NOT EXISTS ltree WITH SCHEMA extensions;
CREATE EXTENSION IF NOT EXISTS btree_gist WITH SCHEMA extensions;

-- ----------------------------------------------------------------------------
-- 1. CREATE ALL 17 APPROVED BOUNDED-CONTEXT SCHEMAS (Strict DAG: T0 -> T5)
-- ----------------------------------------------------------------------------
-- T0: Enterprise Reference Leaf
CREATE SCHEMA IF NOT EXISTS ref_data;
COMMENT ON SCHEMA ref_data IS 'T0 Leaf Reference: legal entities, branches, currencies, Hijri/Gregorian calendars, Shariah fatwa registry, country regulatory params. Zero outgoing FKs.';

-- T1: Core Spine, Accounting, Security IAM, Platform Ops & Document Registry
CREATE SCHEMA IF NOT EXISTS party;
COMMENT ON SCHEMA party IS 'T1 Core Spine: authoritative CIF, KYC/CDD/EDD, beneficial ownership, vendor & counterparty master (BCBS 239 SSOT).';

CREATE SCHEMA IF NOT EXISTS accounting;
COMMENT ON SCHEMA accounting IS 'T1 Multi-GAAP Core GL: BASE_0L + Delta Extension Ledgers, Atomic Leaf COA, immutable double-entry journals, RAK & suspense. ZERO FKs to operational schemas.';

CREATE SCHEMA IF NOT EXISTS doc_registry;
COMMENT ON SCHEMA doc_registry IS 'T1 WORM Metadata Catalog: S3 Object Lock URIs, SHA-256 hashes, RFC 3161 tokens, retention classes & legal holds. ZERO BYTEA/pg_largeobject blobs.';

CREATE SCHEMA IF NOT EXISTS security_iam;
COMMENT ON SCHEMA security_iam IS 'T1 Governance & IAM (2nd LoD / CISO / HR): roles, role_handbook (1:1), 26 SoD rules, staff lifecycle (probation/block leave), Plt delegations & PII vault masking.';

CREATE SCHEMA IF NOT EXISTS platform_ops;
COMMENT ON SCHEMA platform_ops IS 'T1 Engineering & Audit Spine: $NAU maker-checker queues, $HIS snapshots, hash-chained audit logs, transactional outbox & idempotency keys.';

-- T2: Product & Shariah Contract Factory
CREATE SCHEMA IF NOT EXISTS product_factory;
COMMENT ON SCHEMA product_factory IS 'T2 Declarative Contract Factory: Temenos AA property classes, JSON-Schema-validated parameters, FLEXCUBE Event->Role-to-Head accounting rules.';

-- T3: Staging, Collateral & Deal-Bound Real Assets
CREATE SCHEMA IF NOT EXISTS collateral;
COMMENT ON SCHEMA collateral IS 'T3 Collateral Management (CMS): SHM/HGB/vehicle/gold/cash pledges, KJPP appraisals, Notaris/PPAT & HT-el encumbrances, LTV haircuts, AYDA.';

CREATE SCHEMA IF NOT EXISTS trade_asset;
COMMENT ON SCHEMA trade_asset IS 'T3 Real-Economy Asset Sub-Ledger: deal-bound vendor POs, 15-day Wakalah SLA, Qabdh possession proofs, transient Persediaan Murabahah & Aset Ijarah.';

CREATE SCHEMA IF NOT EXISTS origination;
COMMENT ON SCHEMA origination IS 'T3 LOS Pre-Akad Staging: financing applications, underwriting memos, committee decisions, Wa''d, SP3 & hamish jiddiyyah (isolated from live servicing).';

-- T4: Live Arrangement Sub-Ledgers & Ring-Fenced Units
CREATE SCHEMA IF NOT EXISTS funding;
COMMENT ON SCHEMA funding IS 'T4 Liabilities & Funding: Wadiah/Qard/Tawarruq deposits, Dana/Investment Accounts, asset pools, PDS profit distribution & PER/IRR ledgers.';

CREATE SCHEMA IF NOT EXISTS financing;
COMMENT ON SCHEMA financing IS 'T4 Live Financing Servicing (AA): post-akad contracts, schedules, deferred margin, DPD/Kol 1-5 arrears, restructuring/ibra & Ta''zir routing.';

CREATE SCHEMA IF NOT EXISTS bullion;
COMMENT ON SCHEMA bullion IS 'T4 Ring-Fenced Bullion Unit (POJK 17/2024 Pasal 17 & 23, Fatwa 166/2026): >=99.9% Au bars, 1:1 vault backing, non-rehypothecatable Penitipan Emas.';

CREATE SCHEMA IF NOT EXISTS social_finance;
COMMENT ON SCHEMA social_finance IS 'T4 Ring-Fenced Baitul Maal (Fatwa 123/2018, PSAK 401 Rev. 2025): Zakat, Infak/Sedekah, Wakaf, Qardhul Hasan, Ta''zir & TBDSP purification (BLOCKED from commercial P&L).';

CREATE SCHEMA IF NOT EXISTS cash_payment;
COMMENT ON SCHEMA cash_payment IS 'T4 Cash & Clearing: branch Khazanah vaults, teller drawers, idempotent BI-FAST/SKNBI/RTGS/SWIFT/DuitNow settlement batches & Nostro recon.';

CREATE SCHEMA IF NOT EXISTS treasury;
COMMENT ON SCHEMA treasury IS 'T4 Treasury & Capital Markets: PUAS (SIMA/SiKA/SiPA), commodity Murabahah, Sukuk holdings & EOD Murex/Calypso/Kondor recon hub.';

-- T5: Downstream Read-Only OLAP & Regulatory Reporting
CREATE SCHEMA IF NOT EXISTS reporting;
COMMENT ON SCHEMA reporting IS 'T5 OLAP & Regulatory DWH: multi-framework ltree taxonomies (PSAK 401/OJK/AAOIFI/BNM/SAMA), SCD2 dimensions, partitioned fact_gl_daily_balances & BCBS 239 projections.';

-- Grant USAGE on all 17 schemas to backend roles (keep anon denied)
DO $$
DECLARE
    s TEXT;
BEGIN
    FOREACH s IN ARRAY ARRAY[
        'ref_data', 'party', 'accounting', 'doc_registry', 'security_iam', 'platform_ops',
        'product_factory', 'collateral', 'trade_asset', 'origination',
        'funding', 'financing', 'bullion', 'social_finance', 'cash_payment', 'treasury',
        'reporting'
    ] LOOP
        EXECUTE format('GRANT USAGE ON SCHEMA %I TO postgres, service_role;', s);
        EXECUTE format('REVOKE ALL ON SCHEMA %I FROM anon;', s);
    END LOOP;
END;
$$;

SET LOCAL search_path = accounting, reporting, extensions, public, pg_catalog;

-- ----------------------------------------------------------------------------
-- 2. MIGRATE SLICE 001 TABLES & TRIGGER FUNCTIONS FROM `public` -> `accounting`
-- ----------------------------------------------------------------------------
DO $$
DECLARE
    t TEXT;
    fn TEXT;
BEGIN
    -- Move tables preserving all data, indexes, constraints, triggers, and RLS policies
    FOREACH t IN ARRAY ARRAY[
        'gl_ledgers',
        'gl_accounts',
        'gl_financial_activity_accounts',
        'gl_closures',
        'gl_journal_batches',
        'gl_journal_lines'
    ] LOOP
        IF EXISTS (
            SELECT 1 FROM information_schema.tables
            WHERE table_schema = 'public' AND table_name = t
        ) THEN
            EXECUTE format('ALTER TABLE public.%I SET SCHEMA accounting;', t);
        END IF;
    END LOOP;

    -- Move trigger functions (signature-free 0-arg trigger functions)
    FOREACH fn IN ARRAY ARRAY[
        'fn_validate_activity_account',
        'fn_validate_gl_closure_insert',
        'fn_validate_gl_closure_delete',
        'fn_guard_gl_batch_mutation',
        'fn_validate_gl_line_insert',
        'fn_block_gl_line_mutation',
        'fn_block_gl_account_delete',
        'fn_assert_gl_batch_balanced'
    ] LOOP
        IF EXISTS (
            SELECT 1
            FROM pg_proc p
            JOIN pg_namespace n ON n.oid = p.pronamespace
            WHERE n.nspname = 'public' AND p.proname = fn
        ) THEN
            EXECUTE format('ALTER FUNCTION public.%I() SET SCHEMA accounting;', fn);
        END IF;
    END LOOP;
END;
$$;

-- ----------------------------------------------------------------------------
-- 3. UPGRADE `accounting.gl_accounts` WITH FUND CLASS & D/C SHIFT METADATA
-- ----------------------------------------------------------------------------
ALTER TABLE accounting.gl_accounts
    ADD COLUMN IF NOT EXISTS fund_class TEXT NOT NULL DEFAULT 'COMMERCIAL'
        CHECK (fund_class IN ('COMMERCIAL', 'SOCIAL_BAITUL_MAAL', 'BULLION_ON_BS', 'OFF_BS_ADMIN')),
    ADD COLUMN IF NOT EXISTS dc_shift_pair TEXT;

COMMENT ON COLUMN accounting.gl_accounts.fund_class IS 'Statutory segregation firewall: COMMERCIAL (Baitul Tamwil), SOCIAL_BAITUL_MAAL (Fatwa 123/2018), BULLION_ON_BS (POJK 17/2024), OFF_BS_ADMIN (9xxx Penitipan Emas & memo).';
COMMENT ON COLUMN accounting.gl_accounts.dc_shift_pair IS 'Optional contra-node pair code for Debit/Credit Shift reporting (e.g., Nostro 103100 <-> Vostro 203100).';

-- Ensure `accounting.gl_accounts` check constraint & indexes are clean
CREATE INDEX IF NOT EXISTS idx_gl_accounts_fund_class ON accounting.gl_accounts (fund_class);

-- ----------------------------------------------------------------------------
-- 4. REWRITE ALL 8 `accounting.*` TRIGGER FUNCTIONS (ZERO `public.*` REFS!)
--    + ADD FATWA 123/2018 SHARIAH FIREWALL & POJK 17/2024 OBS ISOLATION
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION accounting.fn_validate_activity_account()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, extensions, pg_catalog
AS $$
DECLARE
    v_acc RECORD;
BEGIN
    SELECT account_usage, disabled, gl_code INTO v_acc
    FROM accounting.gl_accounts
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

CREATE OR REPLACE FUNCTION accounting.fn_validate_gl_closure_insert()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, extensions, pg_catalog
AS $$
DECLARE
    v_latest DATE;
BEGIN
    SELECT MAX(closing_date) INTO v_latest
    FROM accounting.gl_closures
    WHERE office_code = NEW.office_code;

    IF v_latest IS NOT NULL AND NEW.closing_date <= v_latest THEN
        RAISE EXCEPTION 'ACCOUNTING_CLOSED: new closing_date % for office % must be after latest closure %.',
            NEW.closing_date, NEW.office_code, v_latest;
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION accounting.fn_validate_gl_closure_delete()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, extensions, pg_catalog
AS $$
DECLARE
    v_latest DATE;
BEGIN
    SELECT MAX(closing_date) INTO v_latest
    FROM accounting.gl_closures
    WHERE office_code = OLD.office_code;

    IF v_latest IS NOT NULL AND OLD.closing_date < v_latest THEN
        RAISE EXCEPTION 'GL_CLOSURE_INVALID_DELETE: cannot delete closure % for office % while newer closure % exists.',
            OLD.closing_date, OLD.office_code, v_latest;
    END IF;
    RETURN OLD;
END;
$$;

CREATE OR REPLACE FUNCTION accounting.fn_guard_gl_batch_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, extensions, pg_catalog
AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: deleting gl_journal_batches (batch_id=%) is forbidden. Post a reversal batch instead.', OLD.batch_id;
    END IF;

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

    IF NOT (
        (OLD.status = 'INAU'   AND NEW.status = 'POSTED')
        OR (OLD.status = 'POSTED' AND NEW.status = 'REVERSED')
    ) THEN
        RAISE EXCEPTION 'INVALID_BATCH_TRANSITION: cannot transition batch_id=% from % to %.', OLD.batch_id, OLD.status, NEW.status;
    END IF;

    IF OLD.checker_id IS NOT NULL AND NEW.checker_id IS DISTINCT FROM OLD.checker_id THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: checker_id cannot be altered once assigned on batch_id=%.', OLD.batch_id;
    END IF;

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
BEGIN
    SELECT batch_id, posting_date, is_manual, status INTO v_batch
    FROM accounting.gl_journal_batches
    WHERE batch_id = NEW.batch_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'BATCH_NOT_FOUND: batch_id % does not exist.', NEW.batch_id;
    END IF;
    IF v_batch.status = 'REVERSED' THEN
        RAISE EXCEPTION 'BATCH_REVERSED: cannot add lines to reversed batch_id %.', NEW.batch_id;
    END IF;

    SELECT gl_code, account_class, fund_class, account_usage, disabled, manual_entries_allowed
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
    IF v_batch.is_manual AND NOT v_acc.manual_entries_allowed THEN
        RAISE EXCEPTION 'MANUAL_ENTRY_NOT_ALLOWED: account % does not allow manual journal entries.', v_acc.gl_code;
    END IF;

    -- Fatwa DSN-MUI 123/2018 line-level firewall: SOCIAL_FUND cannot touch commercial P&L
    IF NEW.fund_pool_code = 'SOCIAL_FUND'
       AND v_acc.fund_class = 'COMMERCIAL'
       AND v_acc.account_class IN ('REVENUE', 'EXPENSE', 'EXPENSE_OR_ATTRIBUTION', 'ZAKAT_EXPENSE', 'TAX_EXPENSE') THEN
        RAISE EXCEPTION 'SHARIA_FUND_COMMINGLING_VIOLATION: SOCIAL_FUND cannot post to commercial P&L account %.', v_acc.gl_code;
    END IF;

    -- Per-branch GL Closure Gate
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

CREATE OR REPLACE FUNCTION accounting.fn_block_gl_line_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, extensions, pg_catalog
AS $$
BEGIN
    RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: gl_journal_lines cannot be updated or deleted. Post a reversing journal batch instead.';
END;
$$;

CREATE OR REPLACE FUNCTION accounting.fn_block_gl_account_delete()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, extensions, pg_catalog
AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM accounting.gl_accounts WHERE parent_id = OLD.id) THEN
        RAISE EXCEPTION 'GL_ACCOUNT_HAS_CHILDREN: cannot delete GL account % with child accounts.', OLD.gl_code;
    END IF;
    IF EXISTS (SELECT 1 FROM accounting.gl_journal_lines WHERE gl_account_id = OLD.id) THEN
        RAISE EXCEPTION 'GL_ACCOUNT_HAS_ENTRIES: cannot delete GL account % referenced by journal lines.', OLD.gl_code;
    END IF;
    RETURN OLD;
END;
$$;

CREATE OR REPLACE FUNCTION accounting.fn_assert_gl_batch_balanced()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, extensions, pg_catalog
AS $$
DECLARE
    v_line_count  INT;
    v_imbalanced  RECORD;
    v_has_social  BOOLEAN;
    v_has_comm_pl BOOLEAN;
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
        RAISE EXCEPTION 'DOUBLE_ENTRY_VIOLATION: batch_id % unbalanced for office % currency % (net_orig=%, net_lcy=%). Check debits/credits and RAK clearing legs.',
            NEW.batch_id, v_imbalanced.office_code, v_imbalanced.currency_code,
            v_imbalanced.net_orig, v_imbalanced.net_lcy;
    END IF;

    -- 2. Fatwa DSN-MUI 123/2018 Firewall: SOCIAL_BAITUL_MAAL may NEVER mix with commercial P&L
    SELECT
        BOOL_OR(a.fund_class = 'SOCIAL_BAITUL_MAAL'),
        BOOL_OR(
            a.fund_class = 'COMMERCIAL'
            AND a.account_class IN ('REVENUE', 'EXPENSE', 'EXPENSE_OR_ATTRIBUTION', 'ZAKAT_EXPENSE', 'TAX_EXPENSE')
        )
    INTO v_has_social, v_has_comm_pl
    FROM accounting.gl_journal_lines l
    JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
    WHERE l.batch_id = NEW.batch_id;

    IF COALESCE(v_has_social, FALSE) AND COALESCE(v_has_comm_pl, FALSE) THEN
        RAISE EXCEPTION 'SHARIA_FUND_COMMINGLING_VIOLATION: batch_id % mixes SOCIAL_BAITUL_MAAL with commercial P&L (violates Fatwa DSN-MUI 123/2018).',
            NEW.batch_id;
    END IF;

    -- 3. POJK 17/2024 Pasal 17 Off-Balance-Sheet Isolation: OFF_BS_ADMIN (9xxx) must self-balance independently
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
        RAISE EXCEPTION 'OBS_MEMO_ISOLATION_VIOLATION: batch_id % OFF_BS_ADMIN legs (e.g., Penitipan Emas 9xxx) do not self-balance for office % currency % (net_orig=%, net_lcy=%).',
            NEW.batch_id, v_obs_imbal.office_code, v_obs_imbal.currency_code,
            v_obs_imbal.net_orig, v_obs_imbal.net_lcy;
    END IF;

    RETURN NULL;
END;
$$;

-- ----------------------------------------------------------------------------
-- 5. FULL ATOMIC LEAF CHART OF ACCOUNTS (9 Headers + 68 Leaves = 77 Accounts)
--    Source: Researches/Islamic Core Banking GL Architecture.md (Section 2.1)
-- ----------------------------------------------------------------------------
-- Step 5a: Ensure all 9 root HEADER accounts exist (non-postable)
INSERT INTO accounting.gl_accounts (
    gl_code, name, parent_id, hierarchy, account_class, fund_class, account_usage,
    normal_balance, sharia_contract_tag, delta_capable, manual_entries_allowed, description
)
VALUES
    ('100000', 'Assets (Header)', NULL, '100000'::extensions.ltree, 'ASSET', 'COMMERCIAL', 'HEADER', 'DR', 'GENERAL', FALSE, FALSE, 'Class 1: Assets & Contra-Assets — non-postable header'),
    ('200000', 'Liabilities & Social Funds (Header)', NULL, '200000'::extensions.ltree, 'LIABILITY', 'COMMERCIAL', 'HEADER', 'CR', 'GENERAL', FALSE, FALSE, 'Class 2: Liabilities & Ring-Fenced Social Funds — non-postable header'),
    ('300000', 'Participatory Investment Funds / Dana (Header)', NULL, '300000'::extensions.ltree, 'MEZZANINE_OR_LIABILITY', 'COMMERCIAL', 'HEADER', 'CR', 'GENERAL', FALSE, FALSE, 'Class 3: Dana (ID PSAK 401 Rev.2025) / Quasi-Equity (AAOIFI) / Liability (MY/SA) — non-postable'),
    ('400000', 'Owners'' Equity & Prudential Reserves (Header)', NULL, '400000'::extensions.ltree, 'EQUITY', 'COMMERCIAL', 'HEADER', 'CR', 'GENERAL', FALSE, FALSE, 'Class 4: Owners'' Equity & Prudential Reserves — non-postable header'),
    ('500000', 'Income & Revenue Streams (Header)', NULL, '500000'::extensions.ltree, 'REVENUE', 'COMMERCIAL', 'HEADER', 'CR', 'GENERAL', FALSE, FALSE, 'Class 5: Commercial Revenue Streams — non-postable header'),
    ('600000', 'Profit Distribution, Funding Costs & Ijarah Depr. (Header)', NULL, '600000'::extensions.ltree, 'EXPENSE_OR_ATTRIBUTION', 'COMMERCIAL', 'HEADER', 'DR', 'GENERAL', FALSE, FALSE, 'Class 6: Profit Attribution, Funding Costs & Ijarah Depreciation — non-postable header'),
    ('700000', 'Operating Expenses, CKPN, Corporate Zakat & Tax (Header)', NULL, '700000'::extensions.ltree, 'EXPENSE', 'COMMERCIAL', 'HEADER', 'DR', 'GENERAL', FALSE, FALSE, 'Class 7: Opex, Impairment, Corporate Zakat & Tax — non-postable header'),
    ('800000', 'Inter-Branch Clearing RAK (Header)', NULL, '800000'::extensions.ltree, 'INTERBRANCH_ASSET', 'COMMERCIAL', 'HEADER', 'DR', 'INTERBRANCH_RAK', FALSE, FALSE, 'Class 8: Inter-Branch RAK (eliminated to zero at consolidation) — non-postable header'),
    ('900000', 'Off-Balance-Sheet Memo Pairs (Header)', NULL, '900000'::extensions.ltree, 'OBS_MEMO_DR', 'OFF_BS_ADMIN', 'HEADER', 'DR', 'OFF_BS', FALSE, FALSE, 'Class 9: Self-Balancing Off-BS Memo & Custody Pairs — non-postable header')
ON CONFLICT (gl_code) DO UPDATE SET
    name = EXCLUDED.name,
    account_class = EXCLUDED.account_class,
    fund_class = EXCLUDED.fund_class,
    description = EXCLUDED.description;

-- Step 5b: Upsert all 68 atomic DETAIL leaf accounts (preserving existing Slice 001 IDs!)
WITH seed_leaves(
    gl_code, parent_code, name, account_class, fund_class, normal_balance,
    sharia_contract_tag, delta_capable, manual_entries_allowed, dc_shift_pair, description
) AS (
    VALUES
    -- CLASS 1: ASSETS & CONTRA-ASSETS (33 leaves)
    ('101100', '100000', 'Cash in Vault, ATM & Teller', 'ASSET', 'COMMERCIAL', 'DR', 'GENERAL', FALSE, TRUE, NULL, 'Physical cash across branch vaults and active teller drawers'),
    ('102100', '100000', 'Current Accounts & Statutory Reserves with Central Bank', 'ASSET', 'COMMERCIAL', 'DR', 'GENERAL', FALSE, FALSE, NULL, 'Giro BI & statutory reserve deposits'),
    ('102200', '100000', 'Sharia Monetary Placements with Central Bank (FASBIS/SBIS)', 'ASSET', 'COMMERCIAL', 'DR', 'MONETARY_OPS', FALSE, FALSE, NULL, 'Central Bank Sharia placements (FASBIS/SBIS/SAMA Murabaha)'),
    ('103100', '100000', 'Nostro / Current Accounts with Other Banks (Wadiah/Qard)', 'ASSET', 'COMMERCIAL', 'DR', 'WADIAH_QARD', FALSE, FALSE, '203100', 'Correspondent Nostro; shifts to Vostro 203100 if credit overdraft'),
    ('103200', '100000', 'Interbank Sharia Placements (SIMA / Commodity Murabaha / Wakala)', 'ASSET', 'COMMERCIAL', 'DR', 'INTERBANK_PUAS', FALSE, FALSE, NULL, 'PUAS / interbank Sharia placements'),
    ('103900', '100000', 'Allowance for Impairment (ECL/CKPN) - Due from Banks', 'CONTRA_ASSET', 'COMMERCIAL', 'CR', 'GENERAL', TRUE, FALSE, NULL, 'Contra-asset CKPN/ECL for interbank placements'),
    ('111100', '100000', 'Debt-Type Sukuk & Sharia Securities - Amortised Cost', 'ASSET', 'COMMERCIAL', 'DR', 'SUKUK', TRUE, FALSE, NULL, 'Sukuk measured at amortised cost'),
    ('111200', '100000', 'Debt-Type Sukuk - FVOCI / Fair Value Through Equity (FVTE)', 'ASSET', 'COMMERCIAL', 'DR', 'SUKUK', TRUE, FALSE, NULL, 'Sukuk measured at FVOCI/FVTE'),
    ('111300', '100000', 'Sukuk & Sharia Equities - FVTPL / FVTIS', 'ASSET', 'COMMERCIAL', 'DR', 'SUKUK', TRUE, FALSE, NULL, 'Sharia securities measured at FVTPL/FVTIS'),
    ('111400', '100000', 'Equity-Type Sharia Shares - FVOCI / FVTE (Irrevocable)', 'ASSET', 'COMMERCIAL', 'DR', 'EQUITY_SHARES', TRUE, FALSE, NULL, 'Irrevocable FVOCI/FVTE Sharia equity shares'),
    ('111900', '100000', 'Allowance for Impairment (ECL/CKPN) - Amortised Cost Securities', 'CONTRA_ASSET', 'COMMERCIAL', 'CR', 'SUKUK', TRUE, FALSE, NULL, 'Contra-asset CKPN/ECL for amortised cost securities'),
    ('121100', '100000', 'Murabaha / Mutajara / Tawarruq Financing - Gross Receivable', 'ASSET', 'COMMERCIAL', 'DR', 'MURABAHA', FALSE, FALSE, NULL, 'Gross Piutang Murabahah (principal + disclosed margin)'),
    ('121200', '100000', 'Murabaha / Tawarruq - Deferred Margin / Unearned Profit', 'CONTRA_ASSET', 'COMMERCIAL', 'CR', 'MURABAHA', TRUE, FALSE, NULL, 'Contra-asset Margin Murabahah Tangguhan (EPR vs Proportional delta)'),
    ('121300', '100000', 'Murabaha - Unamortised Direct Origination Fees & Costs (Net)', 'ASSET', 'COMMERCIAL', 'DR', 'MURABAHA', TRUE, FALSE, NULL, 'Unamortised direct origination fees/costs'),
    ('121400', '100000', 'Murabaha / Financing - Profit in Suspense (Stage 3 Non-Accrual)', 'CONTRA_ASSET', 'COMMERCIAL', 'CR', 'MURABAHA', TRUE, FALSE, NULL, 'Active in AAOIFI FAS 30; zero in IFRS 9 net-basis'),
    ('121900', '100000', 'Allowance for Impairment (ECL/CKPN) - Sale-Based Financing', 'CONTRA_ASSET', 'COMMERCIAL', 'CR', 'MURABAHA', TRUE, FALSE, NULL, 'PSAK 413 undiscounted vs IFRS 9 / FAS 30 discounted ECL'),
    ('122100', '100000', 'Istishna & Salam Financing - Gross Receivable / WIP Asset', 'ASSET', 'COMMERCIAL', 'DR', 'ISTISHNA_SALAM', FALSE, FALSE, NULL, 'Istishna/Salam gross receivable or work-in-progress'),
    ('122200', '100000', 'Istishna - Deferred Margin & Progress Billings (Termin)', 'CONTRA_ASSET', 'COMMERCIAL', 'CR', 'ISTISHNA_SALAM', TRUE, FALSE, NULL, 'Deferred margin & progress billings (Termin)'),
    ('122900', '100000', 'Allowance for Impairment (ECL/CKPN) - Istishna & Salam', 'CONTRA_ASSET', 'COMMERCIAL', 'CR', 'ISTISHNA_SALAM', TRUE, FALSE, NULL, 'Contra-asset CKPN/ECL for Istishna & Salam'),
    ('123100', '100000', 'Mudharabah Financing - Principal', 'ASSET', 'COMMERCIAL', 'DR', 'MUDHARABAH', FALSE, FALSE, NULL, 'Mudharabah financing principal'),
    ('123200', '100000', 'Musyarakah / Diminishing Musharakah (MMQ) Financing - Principal', 'ASSET', 'COMMERCIAL', 'DR', 'MUSYARAKAH', FALSE, FALSE, NULL, 'Musyarakah / MMQ bank equity share principal'),
    ('123300', '100000', 'Profit-Share Receivables from Mudharabah & Musyarakah (Dain)', 'ASSET', 'COMMERCIAL', 'DR', 'MUSYARAKAH', FALSE, FALSE, NULL, 'Accrued/due profit share receivables (Dain)'),
    ('123900', '100000', 'Allowance for Impairment (ECL/CKPN) - Participatory Financing', 'CONTRA_ASSET', 'COMMERCIAL', 'CR', 'MUSYARAKAH', TRUE, FALSE, NULL, 'Impairment allowance on participatory financing'),
    ('124100', '100000', 'Qardh Loans & Rahn Gold-Backed Financing (Principal)', 'ASSET', 'COMMERCIAL', 'DR', 'QARDH_RAHN', FALSE, FALSE, NULL, 'Qardh & Ar-Rahnu principal'),
    ('124900', '100000', 'Allowance for Impairment (ECL/CKPN) - Qardh Loans', 'CONTRA_ASSET', 'COMMERCIAL', 'CR', 'QARDH_RAHN', TRUE, FALSE, NULL, 'Impairment allowance on Qardh loans'),
    ('131100', '100000', 'Assets Acquired for Ijarah / IMBT - Historical Cost (PSAK 407 / FAS 32)', 'ASSET', 'COMMERCIAL', 'DR', 'IJARAH_IMBT', TRUE, FALSE, NULL, 'Derecognised in EXT_MY/EXT_SA for finance-lease IMBT'),
    ('131200', '100000', 'Assets Acquired for Ijarah / IMBT - Accumulated Depreciation', 'CONTRA_ASSET', 'COMMERCIAL', 'CR', 'IJARAH_IMBT', TRUE, FALSE, NULL, 'Reversed in EXT_MY/EXT_SA for finance-lease IMBT'),
    ('131300', '100000', 'Ijarah / IMBT Net Investment in Finance Lease Receivable (IFRS 16 Delta)', 'ASSET', 'COMMERCIAL', 'DR', 'IJARAH_IMBT', TRUE, FALSE, NULL, 'Populated via EXT_MY_BNM_MFRS / EXT_SA_SAMA_IFRS delta'),
    ('131400', '100000', 'Ijarah Rental Receivables (Due & Unpaid Ujrah)', 'ASSET', 'COMMERCIAL', 'DR', 'IJARAH_IMBT', FALSE, FALSE, NULL, 'Due & unpaid Ujrah rentals'),
    ('131900', '100000', 'Allowance for Impairment (ECL/CKPN) - Ijarah Assets & Receivables', 'CONTRA_ASSET', 'COMMERCIAL', 'CR', 'IJARAH_IMBT', TRUE, FALSE, NULL, 'Impairment allowance on Ijarah assets & receivables'),
    ('141100', '100000', 'Murabaha Inventory Held for Sale (Pre-Transfer)', 'ASSET', 'COMMERCIAL', 'DR', 'MURABAHA', FALSE, FALSE, NULL, 'Transient Aset Murabahah proving bank Qabdh ownership before sale'),
    ('142100', '100000', 'Physical Gold Bullion Inventory - Proprietary & Unallocated Pool (99.9% Au)', 'ASSET', 'BULLION_ON_BS', 'DR', 'BULLION_GOLD', FALSE, FALSE, NULL, 'POJK 17/2024 ring-fenced proprietary/unallocated gold vault inventory'),
    ('142200', '100000', 'Gold Financing Receivables (Pembiayaan Emas)', 'ASSET', 'BULLION_ON_BS', 'DR', 'BULLION_GOLD', FALSE, FALSE, NULL, 'POJK 17/2024 Pembiayaan Emas receivable (>=100% collateralized)'),
    ('143100', '100000', 'Foreclosed Collateral (AYDA) & Abandoned Property (Net)', 'ASSET', 'COMMERCIAL', 'DR', 'GENERAL', FALSE, FALSE, NULL, 'Agunan Yang Diambil Alih (AYDA)'),
    ('151100', '100000', 'Property, Equipment, Intangible & Lessee ROU Assets (Net)', 'ASSET', 'COMMERCIAL', 'DR', 'GENERAL', TRUE, FALSE, NULL, 'Fixed & Lessee Right-of-Use assets'),
    ('152100', '100000', 'Deferred Tax Assets & Prepaid Corporate Taxes', 'ASSET', 'COMMERCIAL', 'DR', 'GENERAL', FALSE, FALSE, NULL, 'Deferred & prepaid corporate taxes'),
    ('159100', '100000', 'Other Assets, Acceptances Receivable & Prepayments', 'ASSET', 'COMMERCIAL', 'DR', 'GENERAL', FALSE, TRUE, NULL, 'Other assets & prepayments'),

    -- CLASS 2: LIABILITIES & SOCIAL / CHARITY FUNDS (17 leaves)
    ('201100', '200000', 'Liabilities Due to Central Bank', 'LIABILITY', 'COMMERCIAL', 'CR', 'GENERAL', FALSE, FALSE, NULL, 'Central Bank funding/liquidity facilities'),
    ('203100', '200000', 'Vostro / Deposits & Placements from Other Banks (Wadiah/Qard/Murabaha)', 'LIABILITY', 'COMMERCIAL', 'CR', 'WADIAH_QARD', FALSE, FALSE, '103100', 'Vostro/interbank deposits; shifts to Nostro 103100 if debit'),
    ('211100', '200000', 'Customer Demand & Savings Deposits - Wadiah Yad Dhamanah (ID)', 'LIABILITY', 'COMMERCIAL', 'CR', 'WADIAH_DHAMANAH', FALSE, FALSE, NULL, 'Principal-guaranteed Wadiah demand & savings deposits'),
    ('211200', '200000', 'Customer Current & Savings Deposits - Qard (MY/SA/AAOIFI)', 'LIABILITY', 'COMMERCIAL', 'CR', 'QARD_DEPOSIT', FALSE, FALSE, NULL, 'Principal-guaranteed Qard current & savings deposits'),
    ('212100', '200000', 'Customer Term & CASA Deposits - Commodity Murabaha / Tawarruq', 'LIABILITY', 'COMMERCIAL', 'CR', 'TAWARRUQ', FALSE, FALSE, NULL, 'Tawarruq/Commodity Murabaha deposits (MY/SA)'),
    ('213100', '200000', 'Customer Unallocated Gold Savings Liability (Simpanan Emas - Qardh)', 'LIABILITY', 'BULLION_ON_BS', 'CR', 'BULLION_GOLD', FALSE, FALSE, NULL, 'On-BS Simpanan Emas (Qardh without stipulated return)'),
    ('214100', '200000', 'Security Deposits (Hamish Jiddiyyah / Urbun / Cash Margin)', 'LIABILITY', 'COMMERCIAL', 'CR', 'GENERAL', FALSE, FALSE, NULL, 'Security deposits & earnest money'),
    ('221100', '200000', 'Non-Participatory Sukuk Issued (Ijarah/Murabaha) & Term Borrowings', 'LIABILITY', 'COMMERCIAL', 'CR', 'SUKUK', FALSE, FALSE, NULL, 'Non-participatory Sukuk liabilities'),
    ('231100', '200000', 'Undistributed Revenue Sharing / Accrued Profit Payable to Depositors & IAH', 'LIABILITY', 'COMMERCIAL', 'CR', 'MUDHARABAH_MUTLAQAH', TRUE, FALSE, NULL, 'PDS undistributed profit payable'),
    ('241100', '200000', 'Provision for Credit Commitments & Kafalah Guarantees (ECL / PSAK 413)', 'LIABILITY', 'COMMERCIAL', 'CR', 'KAFALAH', TRUE, FALSE, NULL, 'Off-BS credit commitment & Kafalah ECL provision'),
    ('251100', '200000', 'Income Tax Payable & Deferred Tax Liabilities', 'LIABILITY', 'COMMERCIAL', 'CR', 'GENERAL', FALSE, FALSE, NULL, 'Current & deferred income tax liabilities'),
    ('252100', '200000', 'Corporate Zakat Payable (Bank Entity Obligation)', 'LIABILITY', 'COMMERCIAL', 'CR', 'ZAKAT_CORP', TRUE, FALSE, NULL, 'Entity-level Corporate Zakat payable'),
    ('261100', '200000', 'External Zakat Funds Payable (Employee & Customer Muzakki Pool)', 'LIABILITY', 'SOCIAL_BAITUL_MAAL', 'CR', 'BAITUL_MAAL_ZAKAT', FALSE, FALSE, NULL, 'Ring-fenced external Zakat (PSAK 401 Rev.2025 Laporan Perubahan Dana Sosial)'),
    ('262100', '200000', 'Dana Kebajikan - Late Payment Fines (Ta''zir / Gharamah)', 'LIABILITY', 'SOCIAL_BAITUL_MAAL', 'CR', 'CHARITY_TAZIR', FALSE, FALSE, NULL, 'Ring-fenced social charity — BLOCKED from commercial P&L (Fatwa 123/2018)'),
    ('262200', '200000', 'Dana Kebajikan - Non-Halal / SNC Income Purification (TBDSP)', 'LIABILITY', 'SOCIAL_BAITUL_MAAL', 'CR', 'CHARITY_TBDSP', FALSE, FALSE, NULL, 'Unavoidable conventional interest & SNC purification (Fatwa 123/2018)'),
    ('262300', '200000', 'Dana Kebajikan - Infaq, Sadaqah, Waqf Cash & Qardhul Hasan Pool', 'LIABILITY', 'SOCIAL_BAITUL_MAAL', 'CR', 'BAITUL_MAAL_ZISWAF', FALSE, FALSE, NULL, 'Ring-fenced ZISWAF & Qardhul Hasan social pool'),
    ('299100', '200000', 'Other Liabilities, Lessee Lease Liabilities & Employee Benefits', 'LIABILITY', 'COMMERCIAL', 'CR', 'GENERAL', TRUE, TRUE, NULL, 'Other liabilities & accruals'),

    -- CLASS 3: PARTICIPATORY INVESTMENT FUNDS / DANA (8 leaves)
    ('311100', '300000', 'Unrestricted Mudharabah Investment Accounts - Non-Bank (Dana)', 'MEZZANINE_OR_LIABILITY', 'COMMERCIAL', 'CR', 'MUDHARABAH_MUTLAQAH', FALSE, FALSE, NULL, 'Dana (ID PSAK 401) / Quasi-Equity (AAOIFI) / Investment Account Liability (MY/SA)'),
    ('311200', '300000', 'Unrestricted Mudharabah Investment Accounts - Interbank (SIMA)', 'MEZZANINE_OR_LIABILITY', 'COMMERCIAL', 'CR', 'MUDHARABAH_MUTLAQAH', FALSE, FALSE, NULL, 'Interbank SIMA Mudharabah investment pool'),
    ('312100', '300000', 'Unrestricted Wakala bi al-Istithmar Investment Accounts (Controlled)', 'MEZZANINE_OR_LIABILITY', 'COMMERCIAL', 'CR', 'WAKALAH_ISTITHMAR', FALSE, FALSE, NULL, 'Included in ID PSAK 401 (Rev.2025) Dana mezzanine element'),
    ('313100', '300000', 'Restricted Mudharabah Investment Accounts - Executing (On-BS)', 'MEZZANINE_OR_LIABILITY', 'COMMERCIAL', 'CR', 'MUDHARABAH_MUQAYYADAH', FALSE, FALSE, NULL, 'On-BS executing restricted investment accounts'),
    ('314100', '300000', 'Participatory Sukuk Issued (Mudharabah / Musyarakah / SiPA)', 'MEZZANINE_OR_LIABILITY', 'COMMERCIAL', 'CR', 'SUKUK', FALSE, FALSE, NULL, 'Participatory Sukuk & SiPA funding'),
    ('321100', '300000', 'Profit Equalisation Reserve (PER) - IAH Portion (AAOIFI FAS 35)', 'MEZZANINE_RESERVE', 'COMMERCIAL', 'CR', 'MUDHARABAH_MUTLAQAH', TRUE, FALSE, NULL, 'Active in AAOIFI; PROHIBITED in Malaysia (BNM 2014 IA PD §13.5)'),
    ('321200', '300000', 'Investment Risk Reserve (IRR) - IAH Loss Buffer (AAOIFI FAS 35)', 'MEZZANINE_RESERVE', 'COMMERCIAL', 'CR', 'MUDHARABAH_MUTLAQAH', TRUE, FALSE, NULL, 'Active in AAOIFI; PROHIBITED in Malaysia'),
    ('322100', '300000', 'Fair Value Reserve (FVTE / OCI) - Quasi-Equity Holders (FAS 33)', 'MEZZANINE_RESERVE', 'COMMERCIAL', 'CR', 'MUDHARABAH_MUTLAQAH', TRUE, FALSE, NULL, 'Required in AAOIFI FAS 33; rolled into Equity OCI in IFRS/PSAK'),

    -- CLASS 4: OWNERS' EQUITY & PRUDENTIAL RESERVES (8 leaves)
    ('411100', '400000', 'Paid-Up Ordinary Share Capital & Share Premium (APIC)', 'EQUITY', 'COMMERCIAL', 'CR', 'EQUITY', FALSE, FALSE, NULL, 'Paid-up share capital & APIC'),
    ('412100', '400000', 'Perpetual Tier 1 Capital Sukuk (Subordinated Mudaraba AT1)', 'EQUITY', 'COMMERCIAL', 'CR', 'SUKUK_AT1', FALSE, FALSE, NULL, 'Perpetual AT1 Sukuk classified as equity'),
    ('421100', '400000', 'Statutory Reserve (SAMA 25% / ID Legal Reserve)', 'EQUITY', 'COMMERCIAL', 'CR', 'EQUITY', TRUE, FALSE, NULL, 'Mandatory statutory reserve'),
    ('422100', '400000', 'Regulatory Credit Reserve (BNM 1% Floor / OJK PPKA-CKPN Memo)', 'EQUITY', 'COMMERCIAL', 'CR', 'EQUITY', TRUE, FALSE, NULL, 'Appropriated in MY; memo/KPMM in ID'),
    ('423100', '400000', 'Fair Value Reserve (FVOCI / FVTE) - Owners'' Equity Portion', 'EQUITY', 'COMMERCIAL', 'CR', 'EQUITY', TRUE, FALSE, NULL, 'Owners'' equity FVOCI/FVTE reserve'),
    ('424100', '400000', 'Fixed Asset Revaluation, FX Translation & Actuarial OCI Reserves', 'EQUITY', 'COMMERCIAL', 'CR', 'EQUITY', FALSE, FALSE, NULL, 'Other comprehensive income reserves'),
    ('431100', '400000', 'Retained Earnings (Unappropriated) & Current Year Profit', 'EQUITY', 'COMMERCIAL', 'CR', 'EQUITY', TRUE, FALSE, NULL, 'Retained earnings & current year profit'),
    ('441100', '400000', 'Non-Controlling Interests (NCI)', 'EQUITY', 'COMMERCIAL', 'CR', 'EQUITY', FALSE, FALSE, NULL, 'Minority / non-controlling interests'),

    -- CLASS 5: INCOME & REVENUE STREAMS (9 leaves)
    ('511100', '500000', 'Murabaha / Mutajara / Tawarruq Margin Income (Amortised)', 'REVENUE', 'COMMERCIAL', 'CR', 'MURABAHA', TRUE, FALSE, NULL, 'Amortised Murabahah/Tawarruq margin revenue'),
    ('511200', '500000', 'Istishna & Salam Margin Income', 'REVENUE', 'COMMERCIAL', 'CR', 'ISTISHNA_SALAM', TRUE, FALSE, NULL, 'Istishna & Salam margin revenue'),
    ('512100', '500000', 'Mudharabah & Musyarakah Profit-Sharing Income', 'REVENUE', 'COMMERCIAL', 'CR', 'MUSYARAKAH', FALSE, FALSE, NULL, 'Profit-sharing income from participatory financing'),
    ('513100', '500000', 'Ijarah & IMBT Gross Rental Income', 'REVENUE', 'COMMERCIAL', 'CR', 'IJARAH_IMBT', TRUE, FALSE, NULL, 'Gross Ujrah rental or IFRS 16 finance lease income'),
    ('514100', '500000', 'Income from Sukuk, Central Bank & Interbank Sharia Placements', 'REVENUE', 'COMMERCIAL', 'CR', 'SUKUK', FALSE, FALSE, NULL, 'Treasury & Sukuk yield income'),
    ('521100', '500000', 'Fee & Commission Income (Wakalah, Kafalah, Trade, Custody Ujrah)', 'REVENUE', 'COMMERCIAL', 'CR', 'FEE_UJRAH', FALSE, FALSE, NULL, 'Lawful fee & commission revenue'),
    ('522100', '500000', 'Channeling / Off-BS Restricted IA Agency Fee (Ujrah)', 'REVENUE', 'COMMERCIAL', 'CR', 'WAKALAH_CHANNEL', FALSE, FALSE, NULL, 'Agency fee on off-BS restricted pools'),
    ('523100', '500000', 'Actual Loss Compensation Income - Ta''widh (Real Cost Only)', 'REVENUE', 'COMMERCIAL', 'CR', 'TAWIDH', FALSE, FALSE, NULL, 'Permitted Ta''widh strictly covering actual incurred loss'),
    ('524100', '500000', 'Foreign Exchange (Sharf) & Bullion Gold Trading Gains (Net)', 'REVENUE', 'COMMERCIAL', 'CR', 'SHARF_BULLION', FALSE, FALSE, NULL, 'Net FX Sharf & proprietary bullion trading gains'),

    -- CLASS 6: PROFIT DISTRIBUTION, FUNDING COSTS & IJARAH DEPRECIATION (5 leaves)
    ('611100', '600000', 'Profit Distributed / Attributable to Unrestricted IAH (Bagi Hasil)', 'EXPENSE_OR_ATTRIBUTION', 'COMMERCIAL', 'DR', 'MUDHARABAH_MUTLAQAH', TRUE, FALSE, NULL, 'Hak Pihak Ketiga atas Bagi Hasil / IAH attribution'),
    ('611200', '600000', 'Discretionary Bonus / Hibah on Wadiah & Qard Deposits', 'EXPENSE', 'COMMERCIAL', 'DR', 'WADIAH_DHAMANAH', FALSE, FALSE, NULL, 'Discretionary Hibah/bonus (never pre-stipulated)'),
    ('611300', '600000', 'Profit Expense on Tawarruq Deposits, Interbank & Non-Part. Sukuk', 'EXPENSE', 'COMMERCIAL', 'DR', 'TAWARRUQ', FALSE, FALSE, NULL, 'Contractual profit expense on Tawarruq/Sukuk liabilities'),
    ('612100', '600000', 'Net Transfer to / (Release from) PER & IRR (AAOIFI FAS 35)', 'EXPENSE_OR_ATTRIBUTION', 'COMMERCIAL', 'DR', 'MUDHARABAH_MUTLAQAH', TRUE, FALSE, NULL, 'PER/IRR appropriation (AAOIFI only; zero in MY/ID)'),
    ('613100', '600000', 'Depreciation Expense on Ijarah / IMBT Leased Assets (PSAK 407 / FAS 32)', 'EXPENSE', 'COMMERCIAL', 'DR', 'IJARAH_IMBT', TRUE, FALSE, NULL, 'Eliminated in EXT_MY/EXT_SA for finance-lease IMBT'),

    -- CLASS 7: OPERATING EXPENSES, CKPN, CORPORATE ZAKAT & TAX (5 leaves)
    ('711100', '700000', 'Personnel, General & Administrative Operating Expenses', 'EXPENSE', 'COMMERCIAL', 'DR', 'GENERAL', FALSE, TRUE, NULL, 'Staff & general administrative expenses'),
    ('712100', '700000', 'Depreciation & Amortisation - Premises, Equipment & Lessee ROU', 'EXPENSE', 'COMMERCIAL', 'DR', 'GENERAL', TRUE, FALSE, NULL, 'Premises, equipment & ROU depreciation'),
    ('721100', '700000', 'Impairment Charge / (Reversal) on Financing, Securities & Kafalah (CKPN/ECL)', 'EXPENSE', 'COMMERCIAL', 'DR', 'GENERAL', TRUE, FALSE, NULL, 'CKPN (PSAK 413 undiscounted) / ECL (IFRS 9 / FAS 30)'),
    ('731100', '700000', 'Corporate Zakat Expense (Entity-Level Obligation)', 'ZAKAT_EXPENSE', 'COMMERCIAL', 'DR', 'ZAKAT_CORP', TRUE, FALSE, NULL, 'Dedicated P&L category in PSAK 401 (Rev.2025), MY & SA'),
    ('741100', '700000', 'Corporate Income Tax Expense (Current & Deferred)', 'TAX_EXPENSE', 'COMMERCIAL', 'DR', 'GENERAL', FALSE, FALSE, NULL, 'Corporate income tax expense'),

    -- CLASS 8: INTER-BRANCH CLEARING RAK (4 leaves)
    ('811100', '800000', 'RAK Receivable - Due from Head Office', 'INTERBRANCH_ASSET', 'COMMERCIAL', 'DR', 'INTERBRANCH_RAK', FALSE, FALSE, NULL, 'Branch claim on Head Office hub (must net to 0 at consolidation)'),
    ('811200', '800000', 'RAK Receivable - Due from Branch (HO Books)', 'INTERBRANCH_ASSET', 'COMMERCIAL', 'DR', 'INTERBRANCH_RAK', FALSE, FALSE, NULL, 'HO hub claim on branch (POJK 2/2022 180-day aging monitored)'),
    ('821100', '800000', 'RAK Payable - Due to Head Office', 'INTERBRANCH_LIABILITY', 'COMMERCIAL', 'CR', 'INTERBRANCH_RAK', FALSE, FALSE, NULL, 'Branch obligation to Head Office hub'),
    ('821200', '800000', 'RAK Payable - Due to Branch (HO Books)', 'INTERBRANCH_LIABILITY', 'COMMERCIAL', 'CR', 'INTERBRANCH_RAK', FALSE, FALSE, NULL, 'HO hub obligation to branch'),

    -- CLASS 9: OFF-BALANCE-SHEET MEMO PAIRS (8 leaves — must self-balance independently!)
    ('911100', '900000', 'OBS Memo Asset - Restricted Investment Accounts (Channeling / FAS 46 AUM)', 'OBS_MEMO_DR', 'OFF_BS_ADMIN', 'DR', 'MUDHARABAH_MUQAYYADAH', FALSE, FALSE, NULL, 'Off-BS executing/channeling RIA asset memo'),
    ('921100', '900000', 'OBS Memo Contra - Restricted IAH Claims', 'OBS_MEMO_CR', 'OFF_BS_ADMIN', 'CR', 'MUDHARABAH_MUQAYYADAH', FALSE, FALSE, NULL, 'Off-BS executing/channeling RIA contra claim'),
    ('912100', '900000', 'OBS Memo Asset - Allocated Gold Custody (Penitipan Emas 1:1)', 'OBS_MEMO_DR', 'OFF_BS_ADMIN', 'DR', 'BULLION_CUSTODY', FALSE, FALSE, NULL, 'POJK 17/2024 Pasal 17 non-rehypothecatable gold custody memo DR'),
    ('922100', '900000', 'OBS Memo Contra - Customer Allocated Gold Custody Claims', 'OBS_MEMO_CR', 'OFF_BS_ADMIN', 'CR', 'BULLION_CUSTODY', FALSE, FALSE, NULL, 'Bankruptcy-remote customer custody gold claim CR'),
    ('913100', '900000', 'OBS Memo Asset - Undrawn Commitments, L/C & Kafalah Guarantees Issued', 'OBS_MEMO_DR', 'OFF_BS_ADMIN', 'DR', 'KAFALAH', FALSE, FALSE, NULL, 'Contingent commitments, LC & Kafalah memo DR'),
    ('923100', '900000', 'OBS Memo Contra - Commitments & Contingencies Counter-Account', 'OBS_MEMO_CR', 'OFF_BS_ADMIN', 'CR', 'KAFALAH', FALSE, FALSE, NULL, 'Contingent commitments, LC & Kafalah memo CR'),
    ('914100', '900000', 'OBS Memo Asset - Uncollected NPF Margin in Settlement', 'OBS_MEMO_DR', 'OFF_BS_ADMIN', 'DR', 'MURABAHA', FALSE, FALSE, NULL, 'Pendapatan dalam Penyelesaian (ID NPF memo DR)'),
    ('924100', '900000', 'OBS Memo Contra - Deferred Claim on NPF Margin in Settlement', 'OBS_MEMO_CR', 'OFF_BS_ADMIN', 'CR', 'MURABAHA', FALSE, FALSE, NULL, 'Pendapatan dalam Penyelesaian contra CR')
)
INSERT INTO accounting.gl_accounts (
    gl_code, name, parent_id, hierarchy, account_class, fund_class, account_usage,
    normal_balance, sharia_contract_tag, delta_capable, manual_entries_allowed, dc_shift_pair, description
)
SELECT
    s.gl_code,
    s.name,
    p.id,
    (s.parent_code || '.' || s.gl_code)::extensions.ltree,
    s.account_class,
    s.fund_class,
    'DETAIL',
    s.normal_balance,
    s.sharia_contract_tag,
    s.delta_capable,
    s.manual_entries_allowed,
    s.dc_shift_pair,
    s.description
FROM seed_leaves s
JOIN accounting.gl_accounts p ON p.gl_code = s.parent_code
ON CONFLICT (gl_code) DO UPDATE SET
    name = EXCLUDED.name,
    parent_id = EXCLUDED.parent_id,
    hierarchy = EXCLUDED.hierarchy,
    account_class = EXCLUDED.account_class,
    fund_class = EXCLUDED.fund_class,
    normal_balance = EXCLUDED.normal_balance,
    sharia_contract_tag = EXCLUDED.sharia_contract_tag,
    delta_capable = EXCLUDED.delta_capable,
    manual_entries_allowed = EXCLUDED.manual_entries_allowed,
    dc_shift_pair = EXCLUDED.dc_shift_pair,
    description = EXCLUDED.description;

-- Step 5c: Expand Financial Activity Switchboard Wiring
INSERT INTO accounting.gl_financial_activity_accounts (activity_code, gl_account_id, description)
VALUES
    ('DANA_KEBAJIKAN_NON_HALAL', (SELECT id FROM accounting.gl_accounts WHERE gl_code = '262200'), 'Mandatory TBDSP purification destination for non-halal/SNC income'),
    ('BAITUL_MAAL_ZAKAT_POOL',   (SELECT id FROM accounting.gl_accounts WHERE gl_code = '261100'), 'External Zakat muzakki pool for LAZ/BAZNAS disbursement'),
    ('BULLION_CUSTODY_OBS_DR',   (SELECT id FROM accounting.gl_accounts WHERE gl_code = '912100'), 'Off-BS Penitipan Emas 1:1 custody asset memo (POJK 17/2024 Pasal 17)'),
    ('BULLION_CUSTODY_OBS_CR',   (SELECT id FROM accounting.gl_accounts WHERE gl_code = '922100'), 'Off-BS Penitipan Emas 1:1 customer claim memo'),
    ('CKPN_SALE_FINANCING',      (SELECT id FROM accounting.gl_accounts WHERE gl_code = '121900'), 'Contra-asset CKPN/ECL allowance for sale-based financing'),
    ('CKPN_EXPENSE',             (SELECT id FROM accounting.gl_accounts WHERE gl_code = '721100'), 'Impairment charge/reversal P&L expense account')
ON CONFLICT (activity_code) DO NOTHING;

-- ----------------------------------------------------------------------------
-- 6. UNIT 01 ITEM 1A.5: `gl_accounting_rules` & `gl_accounting_rule_tags`
--    Restricted manual journal templates (fixing Fineract multi-leg dead flags)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS accounting.gl_accounting_rules (
    rule_id                 BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    rule_code               TEXT NOT NULL UNIQUE,
    name                    TEXT NOT NULL,
    office_code             TEXT, -- NULL means applicable across all offices
    debit_account_id        BIGINT REFERENCES accounting.gl_accounts(id) ON DELETE RESTRICT,
    credit_account_id       BIGINT REFERENCES accounting.gl_accounts(id) ON DELETE RESTRICT,
    allow_multiple_debits   BOOLEAN NOT NULL DEFAULT FALSE,
    allow_multiple_credits  BOOLEAN NOT NULL DEFAULT FALSE,
    description             TEXT NOT NULL,
    is_active               BOOLEAN NOT NULL DEFAULT TRUE,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

CREATE TABLE IF NOT EXISTS accounting.gl_accounting_rule_tags (
    tag_id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    rule_id        BIGINT NOT NULL REFERENCES accounting.gl_accounting_rules(rule_id) ON DELETE CASCADE,
    side           TEXT NOT NULL CHECK (side IN ('DR', 'CR')),
    gl_account_id  BIGINT NOT NULL REFERENCES accounting.gl_accounts(id) ON DELETE RESTRICT,
    UNIQUE (rule_id, side, gl_account_id)
);

-- Guard: accounting rules & tags must reference active DETAIL accounts and obey Fatwa 123/2018
CREATE OR REPLACE FUNCTION accounting.fn_validate_accounting_rule()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, extensions, pg_catalog
AS $$
DECLARE
    v_dr RECORD;
    v_cr RECORD;
BEGIN
    IF NEW.debit_account_id IS NOT NULL THEN
        SELECT gl_code, account_usage, disabled, fund_class, account_class INTO v_dr
        FROM accounting.gl_accounts WHERE id = NEW.debit_account_id;
        IF NOT FOUND OR v_dr.account_usage <> 'DETAIL' OR v_dr.disabled THEN
            RAISE EXCEPTION 'INVALID_RULE_ACCOUNT: debit account must be an active DETAIL account.';
        END IF;
    END IF;

    IF NEW.credit_account_id IS NOT NULL THEN
        SELECT gl_code, account_usage, disabled, fund_class, account_class INTO v_cr
        FROM accounting.gl_accounts WHERE id = NEW.credit_account_id;
        IF NOT FOUND OR v_cr.account_usage <> 'DETAIL' OR v_cr.disabled THEN
            RAISE EXCEPTION 'INVALID_RULE_ACCOUNT: credit account must be an active DETAIL account.';
        END IF;
    END IF;

    IF NEW.debit_account_id IS NOT NULL AND NEW.credit_account_id IS NOT NULL THEN
        IF (v_dr.fund_class = 'SOCIAL_BAITUL_MAAL' AND v_cr.fund_class = 'COMMERCIAL'
                AND v_cr.account_class IN ('REVENUE','EXPENSE','EXPENSE_OR_ATTRIBUTION','ZAKAT_EXPENSE','TAX_EXPENSE'))
        OR (v_cr.fund_class = 'SOCIAL_BAITUL_MAAL' AND v_dr.fund_class = 'COMMERCIAL'
                AND v_dr.account_class IN ('REVENUE','EXPENSE','EXPENSE_OR_ATTRIBUTION','ZAKAT_EXPENSE','TAX_EXPENSE')) THEN
            RAISE EXCEPTION 'SHARIA_FUND_COMMINGLING_VIOLATION: accounting rule % cannot link SOCIAL_BAITUL_MAAL with commercial P&L.', NEW.rule_code;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_validate_accounting_rule ON accounting.gl_accounting_rules;
CREATE TRIGGER trg_validate_accounting_rule
    BEFORE INSERT OR UPDATE ON accounting.gl_accounting_rules
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_validate_accounting_rule();

CREATE OR REPLACE FUNCTION accounting.fn_validate_accounting_rule_tag()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, extensions, pg_catalog
AS $$
DECLARE
    v_acc RECORD;
BEGIN
    SELECT gl_code, account_usage, disabled INTO v_acc
    FROM accounting.gl_accounts WHERE id = NEW.gl_account_id;
    IF NOT FOUND OR v_acc.account_usage <> 'DETAIL' OR v_acc.disabled THEN
        RAISE EXCEPTION 'INVALID_RULE_TAG_ACCOUNT: account % must be active DETAIL.', NEW.gl_account_id;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_validate_accounting_rule_tag ON accounting.gl_accounting_rule_tags;
CREATE TRIGGER trg_validate_accounting_rule_tag
    BEFORE INSERT OR UPDATE ON accounting.gl_accounting_rule_tags
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_validate_accounting_rule_tag();

-- Seed 2 operational accounting rules
INSERT INTO accounting.gl_accounting_rules (
    rule_code, name, office_code, debit_account_id, credit_account_id,
    allow_multiple_debits, allow_multiple_credits, description
)
VALUES
    (
        'RULE_TAZIR_COLLECTION',
        'Collect Ta''zir Late-Payment Fine to Dana Kebajikan',
        NULL,
        (SELECT id FROM accounting.gl_accounts WHERE gl_code = '101100'),
        (SELECT id FROM accounting.gl_accounts WHERE gl_code = '262100'),
        FALSE,
        FALSE,
        'Strict Sharia template: DR Cash (101100) / CR Dana Kebajikan Ta''zir (262100) — never bank revenue.'
    ),
    (
        'RULE_CASH_VAULT_REPLENISH',
        'Branch Cash Vault Replenishment via Head Office RAK',
        NULL,
        (SELECT id FROM accounting.gl_accounts WHERE gl_code = '101100'),
        (SELECT id FROM accounting.gl_accounts WHERE gl_code = '821100'),
        TRUE,
        TRUE,
        'Multi-leg template supporting Hub-and-Spoke RAK vault replenishment.'
    )
ON CONFLICT (rule_code) DO NOTHING;

-- RLS on the 2 new accounting tables
DO $$
DECLARE
    t TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY['gl_accounting_rules', 'gl_accounting_rule_tags'] LOOP
        EXECUTE format('ALTER TABLE accounting.%I ENABLE ROW LEVEL SECURITY;', t);
        EXECUTE format('ALTER TABLE accounting.%I FORCE ROW LEVEL SECURITY;', t);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON accounting.%I;', t);
        EXECUTE format(
            'CREATE POLICY backend_full_access ON accounting.%I FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);',
            t
        );
    END LOOP;
END;
$$;

-- ----------------------------------------------------------------------------
-- 7. SCHEMA `reporting` — STAR SCHEMA & MULTI-FRAMEWORK `ltree` TAXONOMIES
--    Unit 01 Items 1A.1 (multi-taxonomy) + 1B.3 (clean Star Schema)
-- ----------------------------------------------------------------------------

-- 7.1 Reporting Frameworks Catalog
CREATE TABLE IF NOT EXISTS reporting.dim_reporting_frameworks (
    framework_code         TEXT PRIMARY KEY,
    jurisdiction           TEXT NOT NULL,
    framework_name         TEXT NOT NULL,
    extension_ledger_code  TEXT, -- Logical link to accounting.gl_ledgers (no hard FK up to accounting needed)
    effective_from         DATE NOT NULL,
    description            TEXT NOT NULL
);

INSERT INTO reporting.dim_reporting_frameworks (
    framework_code, jurisdiction, framework_name, extension_ledger_code, effective_from, description
)
VALUES
    ('ID_PSAK401_2027', 'ID', 'Indonesia PSAK 401 (Rev. 2025) & PSAK 413', 'EXT_ID_PSAK',      '2027-01-01', 'Mezzanine Dana element (Mudharabah/Musyarakah/Wakalah), undiscounted CKPN, Laporan Perubahan Dana Sosial.'),
    ('ID_OJK_PUB',      'ID', 'Indonesia OJK Prudential Publication (PPKA)', 'EXT_OJK_PRUD',     '2024-01-01', 'OJK KPMM/PPKA prudential reporting view.'),
    ('AAOIFI_FAS1R',    'BH', 'AAOIFI FAS 1R / FAS 45 / FAS 46',             'EXT_AAOIFI',       '2025-01-01', 'Mezzanine Quasi-Equity, PER/IRR reserves (FAS 35), off-BS AUM statement (FAS 46).'),
    ('MY_BNM_MFRS',     'MY', 'Malaysia BNM Policy Doc & MFRS 9/16',         'EXT_MY_BNM_MFRS',  '2024-01-01', 'Separate Investment Accounts Liability, 1% Regulatory Reserve, PER/IRR prohibited, TVM-discounted ECL.'),
    ('SA_SAMA_IFRS',    'SA', 'Saudi Arabia SAMA / SOCPA IFRS 9/16',         'EXT_SA_SAMA_IFRS', '2024-01-01', 'Customers'' Deposits incl. PSIA, 25% Statutory Reserve, TVM-discounted IFRS 9 ECL.')
ON CONFLICT (framework_code) DO NOTHING;

-- 7.2 Date Dimension (2026-01-01 .. 2027-12-31)
CREATE TABLE IF NOT EXISTS reporting.dim_date (
    date_key        INT PRIMARY KEY,
    calendar_date   DATE NOT NULL UNIQUE,
    fiscal_year     SMALLINT NOT NULL,
    fiscal_quarter  SMALLINT NOT NULL,
    fiscal_month    SMALLINT NOT NULL,
    is_month_end    BOOLEAN NOT NULL,
    is_year_end     BOOLEAN NOT NULL
);

INSERT INTO reporting.dim_date (date_key, calendar_date, fiscal_year, fiscal_quarter, fiscal_month, is_month_end, is_year_end)
SELECT
    TO_CHAR(d, 'YYYYMMDD')::INT,
    d::DATE,
    EXTRACT(YEAR FROM d)::SMALLINT,
    EXTRACT(QUARTER FROM d)::SMALLINT,
    EXTRACT(MONTH FROM d)::SMALLINT,
    (d::DATE = (DATE_TRUNC('month', d) + INTERVAL '1 month - 1 day')::DATE),
    (EXTRACT(MONTH FROM d) = 12 AND EXTRACT(DAY FROM d) = 31)
FROM generate_series(DATE '2026-01-01', DATE '2027-12-31', INTERVAL '1 day') AS g(d)
ON CONFLICT (date_key) DO NOTHING;

-- 7.3 Office / Branch Hierarchy Dimension (SCD Type 2, Malang Raya realistic tree)
CREATE TABLE IF NOT EXISTS reporting.dim_office (
    office_sk     BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    office_id     TEXT NOT NULL,
    office_name   TEXT NOT NULL,
    office_type   TEXT NOT NULL CHECK (office_type IN ('HO', 'REGIONAL', 'AREA', 'BRANCH', 'SUB_BRANCH', 'OUTLET')),
    jurisdiction  TEXT NOT NULL,
    org_path      extensions.ltree NOT NULL,
    valid_range   DATERANGE NOT NULL,
    is_current    BOOLEAN NOT NULL DEFAULT TRUE,
    EXCLUDE USING GIST (office_id WITH =, valid_range WITH &&)
);

CREATE INDEX IF NOT EXISTS idx_dim_office_path ON reporting.dim_office USING GIST (org_path);

INSERT INTO reporting.dim_office (office_id, office_name, office_type, jurisdiction, org_path, valid_range, is_current)
SELECT v.office_id, v.office_name, v.office_type, v.jurisdiction, v.org_path::extensions.ltree, '[2020-01-01,)'::DATERANGE, TRUE
FROM (VALUES
    ('HO-00',               'Kantor Pusat Jakarta',                    'HO',         'ID', 'HO_00'),
    ('RO-VIII-SBY',         'Regional Office VIII Surabaya',           'REGIONAL',   'ID', 'HO_00.RO_VIII_SBY'),
    ('AREA-MLG',            'Area Malang',                             'AREA',       'ID', 'HO_00.RO_VIII_SBY.AREA_MLG'),
    ('KC-MLG-SOETTA',       'KC Malang Soekarno-Hatta (Main Branch)',  'BRANCH',     'ID', 'HO_00.RO_VIII_SBY.AREA_MLG.KC_MLG_SOETTA'),
    ('KCP-MLG-SOETTA',      'KCP Malang Soekarno-Hatta',               'SUB_BRANCH', 'ID', 'HO_00.RO_VIII_SBY.AREA_MLG.KC_MLG_SOETTA.KCP_MLG_SOETTA'),
    ('KCP-MLG-PASAR-BESAR', 'KCP Malang Pasar Besar',                  'SUB_BRANCH', 'ID', 'HO_00.RO_VIII_SBY.AREA_MLG.KC_MLG_SOETTA.KCP_MLG_PASAR_BESAR'),
    ('KCP-MLG-DINOYO',      'KCP Malang Dinoyo (Near UNISMA)',         'SUB_BRANCH', 'ID', 'HO_00.RO_VIII_SBY.AREA_MLG.KC_MLG_SOETTA.KCP_MLG_DINOYO'),
    ('KCP-MLG-BATU',        'KCP Kota Batu',                           'SUB_BRANCH', 'ID', 'HO_00.RO_VIII_SBY.AREA_MLG.KC_MLG_SOETTA.KCP_MLG_BATU'),
    ('KCP-MLG-KEPANJEN',    'KCP Kepanjen Malang Selatan',             'SUB_BRANCH', 'ID', 'HO_00.RO_VIII_SBY.AREA_MLG.KC_MLG_SOETTA.KCP_MLG_KEPANJEN')
) AS v(office_id, office_name, office_type, jurisdiction, org_path)
WHERE NOT EXISTS (
    SELECT 1 FROM reporting.dim_office o WHERE o.office_id = v.office_id AND o.is_current = TRUE
);

-- 7.4 Atomic GL Account Dimension (SCD Type 2, synced from accounting.gl_accounts)
CREATE TABLE IF NOT EXISTS reporting.dim_gl_account (
    account_sk       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    account_code     TEXT NOT NULL,
    account_name     TEXT NOT NULL,
    normal_balance   CHAR(2) NOT NULL CHECK (normal_balance IN ('DR', 'CR')),
    account_class    TEXT NOT NULL,
    fund_class       TEXT NOT NULL,
    sharia_contract  TEXT NOT NULL,
    is_off_bs        BOOLEAN NOT NULL DEFAULT FALSE,
    valid_range      DATERANGE NOT NULL,
    is_current       BOOLEAN NOT NULL DEFAULT TRUE,
    EXCLUDE USING GIST (account_code WITH =, valid_range WITH &&)
);

INSERT INTO reporting.dim_gl_account (
    account_code, account_name, normal_balance, account_class, fund_class,
    sharia_contract, is_off_bs, valid_range, is_current
)
SELECT
    a.gl_code,
    a.name,
    a.normal_balance,
    a.account_class,
    a.fund_class,
    a.sharia_contract_tag,
    (a.fund_class = 'OFF_BS_ADMIN'),
    '[2020-01-01,)'::DATERANGE,
    TRUE
FROM accounting.gl_accounts a
WHERE a.account_usage = 'DETAIL'
  AND NOT EXISTS (
      SELECT 1 FROM reporting.dim_gl_account d WHERE d.account_code = a.gl_code AND d.is_current = TRUE
  );

-- 7.5 Multi-Framework Taxonomy Tree (`ltree` Materialized Path)
CREATE TABLE IF NOT EXISTS reporting.dim_reporting_framework_node (
    node_sk         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    framework_code  TEXT NOT NULL REFERENCES reporting.dim_reporting_frameworks(framework_code) ON DELETE RESTRICT,
    statement_type  TEXT NOT NULL CHECK (statement_type IN ('BS', 'PL', 'QUASI_EQUITY_ATTR', 'OBS_AUM', 'SOCIAL_FUND', 'MEMO')),
    node_code       TEXT NOT NULL,
    node_name       TEXT NOT NULL,
    node_path       extensions.ltree NOT NULL,
    semantic_tag    TEXT,
    display_order   INT NOT NULL,
    display_sign    SMALLINT NOT NULL CHECK (display_sign IN (1, -1)),
    valid_range     DATERANGE NOT NULL,
    UNIQUE (framework_code, node_code, valid_range)
);

CREATE INDEX IF NOT EXISTS idx_tax_node_path ON reporting.dim_reporting_framework_node USING GIST (node_path);

-- Seed Balance Sheet & Social Fund nodes for ALL 4 primary jurisdictions
INSERT INTO reporting.dim_reporting_framework_node (
    framework_code, statement_type, node_code, node_name, node_path, semantic_tag, display_order, display_sign, valid_range
)
SELECT v.fw, v.st, v.nc, v.nn, v.np::extensions.ltree, v.stag, v.dord, v.dsign, '[2025-01-01,)'::DATERANGE
FROM (VALUES
    -- INDONESIA: PSAK 401 (Rev. 2025) & PSAK 413
    ('ID_PSAK401_2027', 'BS', 'BS_ASSETS',               'Aset',                               'BS.ASSETS',                        'TOTAL_ASSETS',      100,  1),
    ('ID_PSAK401_2027', 'BS', 'BS_ASSETS_CASH',          'Kas & Penempatan',                   'BS.ASSETS.CASH',                   NULL,                110,  1),
    ('ID_PSAK401_2027', 'BS', 'BS_ASSETS_MURABAHAH_NET', 'Piutang Murabahah (Neto)',           'BS.ASSETS.MURABAHAH_NET',          'MURABAHAH_NET',     120,  1),
    ('ID_PSAK401_2027', 'BS', 'BS_ASSETS_IJARAH',        'Aset Ijarah / IMBT (Neto)',          'BS.ASSETS.IJARAH',                 NULL,                130,  1),
    ('ID_PSAK401_2027', 'BS', 'BS_ASSETS_INV_BULLION',   'Persediaan Murabahah & Emas Bulion', 'BS.ASSETS.INV_BULLION',            NULL,                140,  1),
    ('ID_PSAK401_2027', 'BS', 'BS_LIABILITIES',          'Liabilitas',                         'BS.LIABILITIES',                   'TOTAL_LIAB',        200, -1),
    ('ID_PSAK401_2027', 'BS', 'BS_LIAB_DEPOSITS',        'Simpanan Wadiah & Vostro',           'BS.LIABILITIES.DEPOSITS',          NULL,                210, -1),
    ('ID_PSAK401_2027', 'BS', 'BS_LIAB_SOCIAL',          'Dana Sosial (Laporan Terpisah)',     'BS.LIABILITIES.SOCIAL_FUND',       'SOCIAL_FUND',       220, -1),
    ('ID_PSAK401_2027', 'BS', 'BS_MEZZANINE',            'Dana (Mezzanine PSAK 401 Rev.2025)', 'BS.MEZZANINE',                     'TOTAL_DANA',        300, -1),
    ('ID_PSAK401_2027', 'BS', 'BS_MEZZ_DANA',            'Dana Mudharabah / Wakalah',          'BS.MEZZANINE.DANA',                'DANA_MEZZANINE',    310, -1),
    ('ID_PSAK401_2027', 'BS', 'BS_EQUITY',               'Ekuitas',                            'BS.EQUITY',                        'TOTAL_EQUITY',      400, -1),
    ('ID_PSAK401_2027', 'BS', 'BS_EQ_CAPITAL',           'Modal Disetor & Cadangan',           'BS.EQUITY.CAPITAL_RESERVES',       NULL,                410, -1),
    ('ID_PSAK401_2027', 'SOCIAL_FUND', 'SF_BAITUL_MAAL', 'Laporan Perubahan Dana Sosial',      'SF.DANA_SOSIAL',                   'SOCIAL_STATEMENT',  900, -1),

    -- AAOIFI: FAS 1R / FAS 45 / FAS 46
    ('AAOIFI_FAS1R',    'BS', 'BS_ASSETS',               'Assets',                             'BS.ASSETS',                        'TOTAL_ASSETS',      100,  1),
    ('AAOIFI_FAS1R',    'BS', 'BS_ASSETS_CASH',          'Cash & Balances with Banks',         'BS.ASSETS.CASH',                   NULL,                110,  1),
    ('AAOIFI_FAS1R',    'BS', 'BS_ASSETS_FINANCING',     'Financing Contracts (Net)',          'BS.ASSETS.FINANCING_NET',          'FINANCING_NET',     120,  1),
    ('AAOIFI_FAS1R',    'BS', 'BS_ASSETS_COMMODITY',     'Inventory & Bullion',                'BS.ASSETS.INVENTORY',              NULL,                130,  1),
    ('AAOIFI_FAS1R',    'BS', 'BS_LIABILITIES',          'Liabilities',                        'BS.LIABILITIES',                   'TOTAL_LIAB',        200, -1),
    ('AAOIFI_FAS1R',    'BS', 'BS_LIAB_CURRENT',         'Customers'' Current Accounts',       'BS.LIABILITIES.CURRENT_ACCOUNTS',  NULL,                210, -1),
    ('AAOIFI_FAS1R',    'BS', 'BS_LIAB_OTHER',           'Other Liabilities (Charity)',        'BS.LIABILITIES.OTHER_CHARITY',     NULL,                220, -1),
    ('AAOIFI_FAS1R',    'BS', 'BS_QUASI_EQUITY',         'Quasi-Equity (FAS 45)',              'BS.QUASI_EQUITY',                  'QUASI_EQUITY',      300, -1),
    ('AAOIFI_FAS1R',    'BS', 'BS_OWNERS_EQUITY',        'Owners'' Equity',                    'BS.OWNERS_EQUITY',                 'TOTAL_EQUITY',      400, -1),
    ('AAOIFI_FAS1R',    'BS', 'BS_EQ_CAPITAL',           'Share Capital & Reserves',           'BS.OWNERS_EQUITY.CAPITAL',         NULL,                410, -1),

    -- MALAYSIA: BNM / MFRS 9 & 16
    ('MY_BNM_MFRS',     'BS', 'BS_ASSETS',               'Assets',                             'BS.ASSETS',                        'TOTAL_ASSETS',      100,  1),
    ('MY_BNM_MFRS',     'BS', 'BS_ASSETS_CASH',          'Cash & Short-Term Funds',            'BS.ASSETS.CASH',                   NULL,                110,  1),
    ('MY_BNM_MFRS',     'BS', 'BS_ASSETS_FINANCING',     'Financing, Advances & Others (Net)', 'BS.ASSETS.FINANCING_NET',          'FINANCING_NET',     120,  1),
    ('MY_BNM_MFRS',     'BS', 'BS_ASSETS_OTHER',         'Other Assets / Inventory',           'BS.ASSETS.OTHER',                  NULL,                130,  1),
    ('MY_BNM_MFRS',     'BS', 'BS_LIABILITIES',          'Liabilities',                        'BS.LIABILITIES',                   'TOTAL_LIAB',        200, -1),
    ('MY_BNM_MFRS',     'BS', 'BS_LIAB_DEPOSITS',        'Deposits from Customers',            'BS.LIABILITIES.DEPOSITS',          NULL,                210, -1),
    ('MY_BNM_MFRS',     'BS', 'BS_LIAB_IA',              'Investment Accounts of Customers',   'BS.LIABILITIES.INVESTMENT_ACCOUNTS','IA_LIABILITY',     220, -1),
    ('MY_BNM_MFRS',     'BS', 'BS_LIAB_OTHER',           'Other Liabilities (Charity)',        'BS.LIABILITIES.OTHER',             NULL,                230, -1),
    ('MY_BNM_MFRS',     'BS', 'BS_EQUITY',               'Equity',                             'BS.EQUITY',                        'TOTAL_EQUITY',      400, -1),
    ('MY_BNM_MFRS',     'BS', 'BS_EQ_CAPITAL',           'Share Capital & Regulatory Reserve', 'BS.EQUITY.CAPITAL_REG_RES',        NULL,                410, -1),

    -- SAUDI ARABIA: SAMA / SOCPA IFRS 9 & 16
    ('SA_SAMA_IFRS',    'BS', 'BS_ASSETS',               'Assets',                             'BS.ASSETS',                        'TOTAL_ASSETS',      100,  1),
    ('SA_SAMA_IFRS',    'BS', 'BS_ASSETS_CASH',          'Cash & Balances with Central Banks', 'BS.ASSETS.CASH',                   NULL,                110,  1),
    ('SA_SAMA_IFRS',    'BS', 'BS_ASSETS_FINANCING',     'Financing, Net (IFRS 9 / 16)',       'BS.ASSETS.FINANCING_NET',          'FINANCING_NET',     120,  1),
    ('SA_SAMA_IFRS',    'BS', 'BS_ASSETS_OTHER',         'Other Assets / Inventory',           'BS.ASSETS.OTHER',                  NULL,                130,  1),
    ('SA_SAMA_IFRS',    'BS', 'BS_LIABILITIES',          'Liabilities',                        'BS.LIABILITIES',                   'TOTAL_LIAB',        200, -1),
    ('SA_SAMA_IFRS',    'BS', 'BS_LIAB_CUST_DEPOSITS',   'Customers'' Deposits (incl. PSIA)',  'BS.LIABILITIES.CUSTOMERS_DEPOSITS','CUST_DEPOSITS',     210, -1),
    ('SA_SAMA_IFRS',    'BS', 'BS_LIAB_OTHER',           'Other Liabilities (Charity)',        'BS.LIABILITIES.OTHER',             NULL,                220, -1),
    ('SA_SAMA_IFRS',    'BS', 'BS_EQUITY',               'Equity',                             'BS.EQUITY',                        'TOTAL_EQUITY',      400, -1),
    ('SA_SAMA_IFRS',    'BS', 'BS_EQ_CAPITAL',           'Share Capital & 25% Statutory Res.', 'BS.EQUITY.CAPITAL_STAT_RES',       NULL,                410, -1)
) AS v(fw, st, nc, nn, np, stag, dord, dsign)
ON CONFLICT (framework_code, node_code, valid_range) DO NOTHING;

-- 7.6 Partitioned Account-to-Taxonomy Bridge (PG 17 Partitioned `EXCLUDE USING GIST`!)
CREATE TABLE IF NOT EXISTS reporting.bridge_account_taxonomy_map (
    framework_code     TEXT NOT NULL,
    statement_type     TEXT NOT NULL DEFAULT 'BS' CHECK (statement_type IN ('BS', 'PL', 'QUASI_EQUITY_ATTR', 'OBS_AUM', 'SOCIAL_FUND', 'MEMO')),
    account_code       TEXT NOT NULL,
    fund_pool_filter   TEXT NOT NULL DEFAULT '*',
    balance_condition  TEXT NOT NULL DEFAULT 'ALL' CHECK (balance_condition IN ('ALL', 'DEBIT_ONLY', 'CREDIT_ONLY')),
    node_sk            BIGINT NOT NULL REFERENCES reporting.dim_reporting_framework_node(node_sk) ON DELETE RESTRICT,
    sign_multiplier    SMALLINT NOT NULL DEFAULT 1 CHECK (sign_multiplier IN (1, -1)),
    valid_range        DATERANGE NOT NULL,
    EXCLUDE USING GIST (
        framework_code WITH =,
        statement_type WITH =,
        account_code WITH =,
        fund_pool_filter WITH =,
        balance_condition WITH =,
        valid_range WITH &&
    )
) PARTITION BY LIST (framework_code);

CREATE TABLE IF NOT EXISTS reporting.bridge_map_id_2027 PARTITION OF reporting.bridge_account_taxonomy_map FOR VALUES IN ('ID_PSAK401_2027');
CREATE TABLE IF NOT EXISTS reporting.bridge_map_id_ojk  PARTITION OF reporting.bridge_account_taxonomy_map FOR VALUES IN ('ID_OJK_PUB');
CREATE TABLE IF NOT EXISTS reporting.bridge_map_aaoifi  PARTITION OF reporting.bridge_account_taxonomy_map FOR VALUES IN ('AAOIFI_FAS1R');
CREATE TABLE IF NOT EXISTS reporting.bridge_map_my_bnm  PARTITION OF reporting.bridge_account_taxonomy_map FOR VALUES IN ('MY_BNM_MFRS');
CREATE TABLE IF NOT EXISTS reporting.bridge_map_sa_sama PARTITION OF reporting.bridge_account_taxonomy_map FOR VALUES IN ('SA_SAMA_IFRS');

-- Seed account-to-taxonomy mappings (including D/C shift on Nostro 103100 <-> Vostro 203100!)
INSERT INTO reporting.bridge_account_taxonomy_map (
    framework_code, statement_type, account_code, fund_pool_filter, balance_condition, node_sk, sign_multiplier, valid_range
)
SELECT v.fw, n.statement_type, v.acc, '*', v.bcond, n.node_sk, 1, '[2025-01-01,)'::DATERANGE
FROM (VALUES
    -- INDONESIA PSAK 401 (Rev. 2025)
    ('ID_PSAK401_2027', '101100', 'ALL',         'BS_ASSETS_CASH'),
    ('ID_PSAK401_2027', '103100', 'DEBIT_ONLY',  'BS_ASSETS_CASH'),
    ('ID_PSAK401_2027', '103100', 'CREDIT_ONLY', 'BS_LIAB_DEPOSITS'),
    ('ID_PSAK401_2027', '203100', 'ALL',         'BS_LIAB_DEPOSITS'),
    ('ID_PSAK401_2027', '121100', 'ALL',         'BS_ASSETS_MURABAHAH_NET'),
    ('ID_PSAK401_2027', '121200', 'ALL',         'BS_ASSETS_MURABAHAH_NET'),
    ('ID_PSAK401_2027', '121900', 'ALL',         'BS_ASSETS_MURABAHAH_NET'),
    ('ID_PSAK401_2027', '131100', 'ALL',         'BS_ASSETS_IJARAH'),
    ('ID_PSAK401_2027', '131200', 'ALL',         'BS_ASSETS_IJARAH'),
    ('ID_PSAK401_2027', '141100', 'ALL',         'BS_ASSETS_INV_BULLION'),
    ('ID_PSAK401_2027', '142100', 'ALL',         'BS_ASSETS_INV_BULLION'),
    ('ID_PSAK401_2027', '211100', 'ALL',         'BS_LIAB_DEPOSITS'),
    ('ID_PSAK401_2027', '211200', 'ALL',         'BS_LIAB_DEPOSITS'),
    ('ID_PSAK401_2027', '262100', 'ALL',         'BS_LIAB_SOCIAL'),
    ('ID_PSAK401_2027', '262100', 'ALL',         'SF_BAITUL_MAAL'),
    ('ID_PSAK401_2027', '311100', 'ALL',         'BS_MEZZ_DANA'),
    ('ID_PSAK401_2027', '312100', 'ALL',         'BS_MEZZ_DANA'),
    ('ID_PSAK401_2027', '411100', 'ALL',         'BS_EQ_CAPITAL'),
    ('ID_PSAK401_2027', '421100', 'ALL',         'BS_EQ_CAPITAL'),
    ('ID_PSAK401_2027', '422100', 'ALL',         'BS_EQ_CAPITAL'),
    ('ID_PSAK401_2027', '431100', 'ALL',         'BS_EQ_CAPITAL'),

    -- AAOIFI FAS 1R / 45
    ('AAOIFI_FAS1R',    '101100', 'ALL',         'BS_ASSETS_CASH'),
    ('AAOIFI_FAS1R',    '103100', 'DEBIT_ONLY',  'BS_ASSETS_CASH'),
    ('AAOIFI_FAS1R',    '103100', 'CREDIT_ONLY', 'BS_LIAB_CURRENT'),
    ('AAOIFI_FAS1R',    '121100', 'ALL',         'BS_ASSETS_FINANCING'),
    ('AAOIFI_FAS1R',    '121200', 'ALL',         'BS_ASSETS_FINANCING'),
    ('AAOIFI_FAS1R',    '121900', 'ALL',         'BS_ASSETS_FINANCING'),
    ('AAOIFI_FAS1R',    '131100', 'ALL',         'BS_ASSETS_FINANCING'),
    ('AAOIFI_FAS1R',    '131200', 'ALL',         'BS_ASSETS_FINANCING'),
    ('AAOIFI_FAS1R',    '141100', 'ALL',         'BS_ASSETS_COMMODITY'),
    ('AAOIFI_FAS1R',    '142100', 'ALL',         'BS_ASSETS_COMMODITY'),
    ('AAOIFI_FAS1R',    '211100', 'ALL',         'BS_LIAB_CURRENT'),
    ('AAOIFI_FAS1R',    '211200', 'ALL',         'BS_LIAB_CURRENT'),
    ('AAOIFI_FAS1R',    '262100', 'ALL',         'BS_LIAB_OTHER'),
    ('AAOIFI_FAS1R',    '311100', 'ALL',         'BS_QUASI_EQUITY'),
    ('AAOIFI_FAS1R',    '312100', 'ALL',         'BS_QUASI_EQUITY'),
    ('AAOIFI_FAS1R',    '411100', 'ALL',         'BS_EQ_CAPITAL'),
    ('AAOIFI_FAS1R',    '431100', 'ALL',         'BS_EQ_CAPITAL'),

    -- MALAYSIA BNM / MFRS
    ('MY_BNM_MFRS',     '101100', 'ALL',         'BS_ASSETS_CASH'),
    ('MY_BNM_MFRS',     '103100', 'DEBIT_ONLY',  'BS_ASSETS_CASH'),
    ('MY_BNM_MFRS',     '103100', 'CREDIT_ONLY', 'BS_LIAB_DEPOSITS'),
    ('MY_BNM_MFRS',     '121100', 'ALL',         'BS_ASSETS_FINANCING'),
    ('MY_BNM_MFRS',     '121200', 'ALL',         'BS_ASSETS_FINANCING'),
    ('MY_BNM_MFRS',     '121900', 'ALL',         'BS_ASSETS_FINANCING'),
    ('MY_BNM_MFRS',     '131300', 'ALL',         'BS_ASSETS_FINANCING'),
    ('MY_BNM_MFRS',     '141100', 'ALL',         'BS_ASSETS_OTHER'),
    ('MY_BNM_MFRS',     '142100', 'ALL',         'BS_ASSETS_OTHER'),
    ('MY_BNM_MFRS',     '211100', 'ALL',         'BS_LIAB_DEPOSITS'),
    ('MY_BNM_MFRS',     '211200', 'ALL',         'BS_LIAB_DEPOSITS'),
    ('MY_BNM_MFRS',     '262100', 'ALL',         'BS_LIAB_OTHER'),
    ('MY_BNM_MFRS',     '311100', 'ALL',         'BS_LIAB_IA'),
    ('MY_BNM_MFRS',     '312100', 'ALL',         'BS_LIAB_IA'),
    ('MY_BNM_MFRS',     '411100', 'ALL',         'BS_EQ_CAPITAL'),
    ('MY_BNM_MFRS',     '422100', 'ALL',         'BS_EQ_CAPITAL'),
    ('MY_BNM_MFRS',     '431100', 'ALL',         'BS_EQ_CAPITAL'),

    -- SAUDI ARABIA SAMA / IFRS
    ('SA_SAMA_IFRS',    '101100', 'ALL',         'BS_ASSETS_CASH'),
    ('SA_SAMA_IFRS',    '103100', 'DEBIT_ONLY',  'BS_ASSETS_CASH'),
    ('SA_SAMA_IFRS',    '103100', 'CREDIT_ONLY', 'BS_LIAB_CUST_DEPOSITS'),
    ('SA_SAMA_IFRS',    '121100', 'ALL',         'BS_ASSETS_FINANCING'),
    ('SA_SAMA_IFRS',    '121200', 'ALL',         'BS_ASSETS_FINANCING'),
    ('SA_SAMA_IFRS',    '121900', 'ALL',         'BS_ASSETS_FINANCING'),
    ('SA_SAMA_IFRS',    '131300', 'ALL',         'BS_ASSETS_FINANCING'),
    ('SA_SAMA_IFRS',    '141100', 'ALL',         'BS_ASSETS_OTHER'),
    ('SA_SAMA_IFRS',    '142100', 'ALL',         'BS_ASSETS_OTHER'),
    ('SA_SAMA_IFRS',    '211100', 'ALL',         'BS_LIAB_CUST_DEPOSITS'),
    ('SA_SAMA_IFRS',    '211200', 'ALL',         'BS_LIAB_CUST_DEPOSITS'),
    ('SA_SAMA_IFRS',    '262100', 'ALL',         'BS_LIAB_OTHER'),
    ('SA_SAMA_IFRS',    '311100', 'ALL',         'BS_LIAB_CUST_DEPOSITS'),
    ('SA_SAMA_IFRS',    '312100', 'ALL',         'BS_LIAB_CUST_DEPOSITS'),
    ('SA_SAMA_IFRS',    '411100', 'ALL',         'BS_EQ_CAPITAL'),
    ('SA_SAMA_IFRS',    '421100', 'ALL',         'BS_EQ_CAPITAL'),
    ('SA_SAMA_IFRS',    '431100', 'ALL',         'BS_EQ_CAPITAL')
) AS v(fw, acc, bcond, ncode)
JOIN reporting.dim_reporting_framework_node n
  ON n.framework_code = v.fw
 AND n.node_code = v.ncode
 AND n.valid_range = '[2025-01-01,)'::DATERANGE
WHERE NOT EXISTS (
    SELECT 1 FROM reporting.bridge_account_taxonomy_map m
    WHERE m.framework_code = v.fw
      AND m.statement_type = n.statement_type
      AND m.account_code = v.acc
      AND m.fund_pool_filter = '*'
      AND m.balance_condition = v.bcond
      AND m.node_sk = n.node_sk
);

-- 7.7 Daily GL Balances Fact Table (Range-Partitioned by `balance_date`)
CREATE TABLE IF NOT EXISTS reporting.fact_gl_daily_balances (
    balance_date       DATE NOT NULL,
    ledger_code        TEXT NOT NULL,
    office_sk          BIGINT NOT NULL REFERENCES reporting.dim_office(office_sk) ON DELETE RESTRICT,
    account_sk         BIGINT NOT NULL REFERENCES reporting.dim_gl_account(account_sk) ON DELETE RESTRICT,
    account_code       TEXT NOT NULL,
    currency_code      TEXT NOT NULL,
    fund_pool_code     TEXT NOT NULL,
    dr_movement_minor  BIGINT NOT NULL DEFAULT 0,
    cr_movement_minor  BIGINT NOT NULL DEFAULT 0,
    closing_bal_minor  BIGINT NOT NULL,
    lcy_closing_minor  BIGINT NOT NULL,
    PRIMARY KEY (balance_date, ledger_code, office_sk, account_sk, currency_code, fund_pool_code)
) PARTITION BY RANGE (balance_date);

CREATE TABLE IF NOT EXISTS reporting.fact_gl_daily_balances_2026_11 PARTITION OF reporting.fact_gl_daily_balances
    FOR VALUES FROM ('2026-11-01') TO ('2026-12-01');
CREATE TABLE IF NOT EXISTS reporting.fact_gl_daily_balances_2026_12 PARTITION OF reporting.fact_gl_daily_balances
    FOR VALUES FROM ('2026-12-01') TO ('2027-01-01');
CREATE TABLE IF NOT EXISTS reporting.fact_gl_daily_balances_2027_01 PARTITION OF reporting.fact_gl_daily_balances
    FOR VALUES FROM ('2027-01-01') TO ('2027-02-01');
CREATE TABLE IF NOT EXISTS reporting.fact_gl_daily_balances_default PARTITION OF reporting.fact_gl_daily_balances DEFAULT;

CREATE INDEX IF NOT EXISTS idx_fact_bal_lookup
    ON reporting.fact_gl_daily_balances (balance_date, ledger_code, account_code, fund_pool_code);

-- 7.8 PG 17 `MERGE ... RETURNING merge_action()` Daily Fact Projection Function
CREATE OR REPLACE FUNCTION reporting.fn_refresh_fact_gl_daily_balances(p_date DATE)
RETURNS TABLE(inserted_count BIGINT, updated_count BIGINT)
LANGUAGE plpgsql
SET search_path = reporting, accounting, extensions, pg_catalog
AS $$
BEGIN
    RETURN QUERY
    WITH daily_deltas AS (
        SELECT
            b.posting_date AS balance_date,
            b.ledger_code,
            o.office_sk,
            da.account_sk,
            ga.gl_code AS account_code,
            l.currency_code,
            l.fund_pool_code,
            SUM(CASE WHEN l.amount_minor > 0 THEN l.amount_minor ELSE 0 END)::BIGINT AS dr_mov,
            SUM(CASE WHEN l.amount_minor < 0 THEN -l.amount_minor ELSE 0 END)::BIGINT AS cr_mov,
            SUM(l.amount_minor)::BIGINT AS net_orig,
            SUM(l.lcy_amount_minor)::BIGINT AS net_lcy
        FROM accounting.gl_journal_batches b
        JOIN accounting.gl_journal_lines l ON l.batch_id = b.batch_id
        JOIN accounting.gl_accounts ga ON ga.id = l.gl_account_id
        JOIN reporting.dim_office o ON o.office_id = l.office_code AND o.valid_range @> b.posting_date
        JOIN reporting.dim_gl_account da ON da.account_code = ga.gl_code AND da.valid_range @> b.posting_date
        WHERE b.posting_date = p_date
          AND b.status = 'POSTED'
        GROUP BY 1, 2, 3, 4, 5, 6, 7
    ),
    prior_balances AS (
        SELECT
            f.ledger_code, f.office_sk, f.account_sk, f.account_code,
            f.currency_code, f.fund_pool_code,
            f.closing_bal_minor, f.lcy_closing_minor
        FROM reporting.fact_gl_daily_balances f
        WHERE f.balance_date = (p_date - 1)
    ),
    combined AS (
        SELECT
            p_date AS balance_date,
            COALESCE(d.ledger_code, p.ledger_code) AS ledger_code,
            COALESCE(d.office_sk, p.office_sk) AS office_sk,
            COALESCE(d.account_sk, p.account_sk) AS account_sk,
            COALESCE(d.account_code, p.account_code) AS account_code,
            COALESCE(d.currency_code, p.currency_code) AS currency_code,
            COALESCE(d.fund_pool_code, p.fund_pool_code) AS fund_pool_code,
            COALESCE(d.dr_mov, 0)::BIGINT AS dr_movement_minor,
            COALESCE(d.cr_mov, 0)::BIGINT AS cr_movement_minor,
            (COALESCE(p.closing_bal_minor, 0) + COALESCE(d.net_orig, 0))::BIGINT AS closing_bal_minor,
            (COALESCE(p.lcy_closing_minor, 0) + COALESCE(d.net_lcy, 0))::BIGINT AS lcy_closing_minor
        FROM prior_balances p
        FULL OUTER JOIN daily_deltas d
          USING (ledger_code, office_sk, account_sk, currency_code, fund_pool_code)
    ),
    merged AS (
        MERGE INTO reporting.fact_gl_daily_balances AS tgt
        USING combined AS src
           ON (tgt.balance_date   = src.balance_date
           AND tgt.ledger_code    = src.ledger_code
           AND tgt.office_sk      = src.office_sk
           AND tgt.account_sk     = src.account_sk
           AND tgt.currency_code  = src.currency_code
           AND tgt.fund_pool_code = src.fund_pool_code)
        WHEN MATCHED THEN
            UPDATE SET
                dr_movement_minor = src.dr_movement_minor,
                cr_movement_minor = src.cr_movement_minor,
                closing_bal_minor = src.closing_bal_minor,
                lcy_closing_minor = src.lcy_closing_minor
        WHEN NOT MATCHED THEN
            INSERT (
                balance_date, ledger_code, office_sk, account_sk, account_code,
                currency_code, fund_pool_code, dr_movement_minor, cr_movement_minor,
                closing_bal_minor, lcy_closing_minor
            )
            VALUES (
                src.balance_date, src.ledger_code, src.office_sk, src.account_sk, src.account_code,
                src.currency_code, src.fund_pool_code, src.dr_movement_minor, src.cr_movement_minor,
                src.closing_bal_minor, src.lcy_closing_minor
            )
        RETURNING merge_action() AS action_taken
    )
    SELECT
        COUNT(*) FILTER (WHERE action_taken = 'INSERT')::BIGINT,
        COUNT(*) FILTER (WHERE action_taken = 'UPDATE')::BIGINT
    FROM merged;
END;
$$;

-- 7.9 Multi-Standard Balance Sheet Roll-Up Function (`BASE_0L` + Extension Delta + `ltree`)
CREATE OR REPLACE FUNCTION reporting.fn_get_balance_sheet(
    p_framework_code TEXT,
    p_balance_date   DATE
)
RETURNS TABLE(
    node_path       TEXT,
    node_code       TEXT,
    node_name       TEXT,
    reported_minor  BIGINT
)
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = reporting, extensions, pg_catalog
AS $$
    WITH fw AS (
        SELECT framework_code, extension_ledger_code
        FROM reporting.dim_reporting_frameworks
        WHERE framework_code = p_framework_code
    ),
    effective_balances AS (
        SELECT
            f.account_code,
            f.fund_pool_code,
            SUM(f.lcy_closing_minor)::BIGINT AS net_lcy_minor
        FROM reporting.fact_gl_daily_balances f
        CROSS JOIN fw
        WHERE f.balance_date = p_balance_date
          AND f.ledger_code IN ('BASE_0L', fw.extension_ledger_code)
          AND f.account_code NOT LIKE '8%' -- Consolidate & eliminate RAK
        GROUP BY f.account_code, f.fund_pool_code
    )
    SELECT
        parent.node_path::TEXT,
        parent.node_code,
        parent.node_name,
        SUM(b.net_lcy_minor * m.sign_multiplier * parent.display_sign)::BIGINT AS reported_minor
    FROM effective_balances b
    JOIN reporting.bridge_account_taxonomy_map m
      ON m.framework_code = p_framework_code
     AND m.statement_type = 'BS'
     AND m.account_code = b.account_code
     AND (m.fund_pool_filter = '*' OR m.fund_pool_filter = b.fund_pool_code)
     AND m.valid_range @> p_balance_date
     AND (
         m.balance_condition = 'ALL'
         OR (m.balance_condition = 'DEBIT_ONLY'  AND b.net_lcy_minor > 0)
         OR (m.balance_condition = 'CREDIT_ONLY' AND b.net_lcy_minor < 0)
     )
    JOIN reporting.dim_reporting_framework_node leaf
      ON leaf.node_sk = m.node_sk
     AND leaf.statement_type = 'BS'
    JOIN reporting.dim_reporting_framework_node parent
      ON parent.framework_code = leaf.framework_code
     AND parent.statement_type = 'BS'
     AND parent.node_path @> leaf.node_path
     AND parent.valid_range @> p_balance_date
    GROUP BY parent.display_order, parent.node_path, parent.node_code, parent.node_name
    ORDER BY parent.display_order;
$$;

-- 7.10 Live Ledger Summary View (`WITH (security_invoker = true)`)
CREATE OR REPLACE VIEW reporting.v_live_ledger_summary
WITH (security_invoker = true) AS
SELECT
    b.ledger_code,
    l.office_code,
    a.gl_code,
    a.name AS account_name,
    a.fund_class,
    l.currency_code,
    SUM(CASE WHEN l.amount_minor > 0 THEN l.amount_minor ELSE 0 END)::BIGINT AS total_dr_minor,
    SUM(CASE WHEN l.amount_minor < 0 THEN -l.amount_minor ELSE 0 END)::BIGINT AS total_cr_minor,
    SUM(l.amount_minor)::BIGINT AS net_balance_minor
FROM accounting.gl_journal_batches b
JOIN accounting.gl_journal_lines l ON l.batch_id = b.batch_id
JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
WHERE b.status = 'POSTED'
GROUP BY b.ledger_code, l.office_code, a.gl_code, a.name, a.fund_class, l.currency_code;

-- 7.11 Enable + FORCE ROW LEVEL SECURITY on ALL `reporting` tables & partitions
DO $$
DECLARE
    tbl RECORD;
BEGIN
    FOR tbl IN
        SELECT tablename
        FROM pg_tables
        WHERE schemaname = 'reporting'
    LOOP
        EXECUTE format('ALTER TABLE reporting.%I ENABLE ROW LEVEL SECURITY;', tbl.tablename);
        EXECUTE format('ALTER TABLE reporting.%I FORCE ROW LEVEL SECURITY;', tbl.tablename);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON reporting.%I;', tbl.tablename);
        EXECUTE format(
            'CREATE POLICY backend_full_access ON reporting.%I FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);',
            tbl.tablename
        );
    END LOOP;
END;
$$;

COMMIT;
