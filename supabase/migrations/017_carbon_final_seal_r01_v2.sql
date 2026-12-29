-- ============================================================================
-- SLICE 017: CARBON FINAL SEAL OF `Apache Fineract R01_v2` (PG 17.12)
-- Closes ALL 23 verified findings from Carbon's independent Red-Team Audit:
--   - 4 CRITICAL (P0):
--       [P0-01] `BULLION_QARDH_FINANCING` (142200) inverted Asset sign math + custody account_kind guard
--       [P0-02] 2-step `263100` Perpetual Cash Waqf drain, CWLS/AT1 reversal unwind, & `TEMPORARY_MUAQQAT` maturity return
--       [P0-03] `party.party_family_pii_vault` quarantine (cleartext `MOTHER` + drop unsalted `national_id_sha256` & `date_of_birth`)
--       [P0-04] Physical 1:1 bar-to-movement conservation & anti-spoofing `reconciliation_snapshots`
--   - 8 HIGH (P1):
--       [P1-01] Net `AMIL <= 12.5%` cap, ban self-Amil on `252100`, Zakat batch lock/sum, immutable allocation lines
--       [P1-02] Closed `Bai' al-Dayn` bypasses (`ISTISHNA/SALAM/IJARAH_MULTIJASA` + `tangible_asset_ratio_bps >= 5100`), 4 `CLASSICAL_*` verdicts, & `MY_BNM_SAC` regulated ICM pass
--       [P1-03] Block reversed deposit txns minting equity, reverse-consume lock, `UNIQUE(deposit_txn_id)` on dividends, verify `share_txn_id` in charge settlements, handle `SUBSCRIPTION_REJECT`/`CHARGE_PAYMENT` reversals
--       [P1-04] Target-bound single-use `platform_ops.fn_trg_verify_approval_ticket` + partial UNIQUE ticket indexes
--       [P1-05] Sibling-account `DENY OFFICE` patch on `party.parties` + `verify_party_mother_maiden_name` + COI veto on `party_relationships`
--       [P1-06] `webhook_subscriptions` SSRF/userinfo/query/header-value firewall + `INSTITUTION_WIDE` RLS + `NO_AUDIT_ERASURE`
--       [P1-07] `client_groups` `-` vs `_` `ltree` collision ban + immutable `group_code` + ancestor chain `FOR UPDATE` locking
--       [P1-08] `vault_inventory_bars` immutable `custody_ring/sku_code/serial_number` (`Ghalq al-Rahn` ban), strict `RAHN_PLEDGE_LOCK`, & non-gold fiat currency on Spot `T+2`
--   - 8 MEDIUM (P2): [P2-01]..[P2-08]
--   - 3 LOW / INFO (P3): [P3-01] 16 indexes, [P3-02] 32 table comments + REVOKE mutating Hamilton from `app_core_runtime`
--
-- Strict Acyclic DAG & Zero-Regression Laws:
--   - ZERO upward/circular FKs (`004_verify` clean!)
--   - ZERO changes to `002..012` verify suites
--   - `245 / 245` base tables `ENABLE + FORCE RLS`
-- ============================================================================

BEGIN;
SET LOCAL search_path = treasury, social_finance, bullion, party, platform_ops, funding, accounting, product_factory, ref_data, extensions, public, pg_catalog;

-- ============================================================================
-- SECTION 1: `[P1-04]` TARGET-BOUND APPROVAL TICKET VERIFIER & SINGLE-USE INDEXES
-- ============================================================================

CREATE OR REPLACE FUNCTION platform_ops.fn_trg_verify_approval_ticket(
    p_ticket_id       UUID,
    p_expected_schema TEXT,
    p_expected_table  TEXT,
    p_actor_staff_id  UUID DEFAULT NULL
)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = platform_ops, pg_catalog
AS $$
BEGIN
    IF pg_catalog.pg_trigger_depth() = 0 THEN
        RAISE EXCEPTION 'DIRECT_CALL_FORBIDDEN: fn_trg_verify_approval_ticket is trigger-only.'
            USING ERRCODE = 'insufficient_privilege';
    END IF;
    IF p_ticket_id IS NULL THEN
        RETURN FALSE;
    END IF;
    RETURN EXISTS (
        SELECT 1
        FROM platform_ops.approval_tickets t
        WHERE t.ticket_id = p_ticket_id
          AND t.status IN ('EXECUTING', 'APPROVED_EXECUTED')
          AND t.target_schema = p_expected_schema
          AND t.target_table  = p_expected_table
          AND (p_actor_staff_id IS NULL OR t.maker_staff_id <> p_actor_staff_id)
    );
END;
$$;

REVOKE ALL ON FUNCTION platform_ops.fn_trg_verify_approval_ticket(UUID, TEXT, TEXT, UUID)
    FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION platform_ops.fn_trg_verify_approval_ticket(UUID, TEXT, TEXT, UUID)
    TO app_core_runtime, service_role, postgres;

CREATE UNIQUE INDEX IF NOT EXISTS uq_sh_txn_ticket_once
    ON treasury.shareholder_transactions (approval_ticket_id)
    WHERE approval_ticket_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS uq_div_decl_ticket_once
    ON treasury.dividend_declarations (approval_ticket_id);
CREATE UNIQUE INDEX IF NOT EXISTS uq_sf_mvmt_ticket_once
    ON social_finance.fund_movements (approval_ticket_id)
    WHERE approval_ticket_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS uq_zakat_batch_ticket_once
    ON social_finance.zakat_asnaf_allocations (approval_ticket_id);
CREATE UNIQUE INDEX IF NOT EXISTS uq_gold_mvmt_ticket_once
    ON bullion.gold_movements (approval_ticket_id)
    WHERE approval_ticket_id IS NOT NULL;

-- ============================================================================
-- SECTION 2: `[P2-07]` ADD `'TREASURY'` TO COB LEASES & STEP LOG
-- ============================================================================

ALTER TABLE platform_ops.cob_account_leases
    DROP CONSTRAINT IF EXISTS cob_account_leases_account_domain_check;
ALTER TABLE platform_ops.cob_account_leases
    ADD CONSTRAINT cob_account_leases_account_domain_check
    CHECK (account_domain IN ('FINANCING', 'WORKING_CAPITAL', 'FUNDING', 'BULLION', 'SOCIAL_FINANCE', 'TREASURY'));

ALTER TABLE platform_ops.cob_step_execution_log
    DROP CONSTRAINT IF EXISTS cob_step_execution_log_account_domain_check;
ALTER TABLE platform_ops.cob_step_execution_log
    ADD CONSTRAINT cob_step_execution_log_account_domain_check
    CHECK (account_domain IN ('FINANCING', 'WORKING_CAPITAL', 'FUNDING', 'BULLION', 'SOCIAL_FINANCE', 'TREASURY'));

-- ============================================================================
-- SECTION 3: `[P2-03]` GL DETAIL HELPER & `[P1-02]` CLASSICAL `BAI_AL_DAYN`
-- ============================================================================

CREATE OR REPLACE FUNCTION accounting.fn_trg_detail_gl_code_exists(p_gl_code TEXT)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = accounting, pg_catalog
AS $$
BEGIN
    IF pg_catalog.pg_trigger_depth() = 0 THEN
        RAISE EXCEPTION 'DIRECT_CALL_FORBIDDEN: fn_trg_detail_gl_code_exists is trigger-only.'
            USING ERRCODE = 'insufficient_privilege';
    END IF;
    IF p_gl_code IS NULL THEN
        RETURN FALSE;
    END IF;
    RETURN EXISTS (
        SELECT 1
        FROM accounting.gl_accounts a
        WHERE a.gl_code = p_gl_code
          AND a.account_usage = 'DETAIL'
          AND a.disabled = FALSE
    );
END;
$$;

REVOKE ALL ON FUNCTION accounting.fn_trg_detail_gl_code_exists(TEXT)
    FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION accounting.fn_trg_detail_gl_code_exists(TEXT)
    TO app_core_runtime, service_role, postgres;

INSERT INTO ref_data.sharia_policy_verdicts (
    profile_code, rule_code, verdict, effective_period, primary_citation, condition_spec
) VALUES
    ('CLASSICAL_HANAFI',  'BAI_AL_DAYN', 'FORBIDDEN', '[1900-01-01,infinity)', 'Hanafi fiqh: sale of monetary debt to a non-debtor at discount is void (Hawalah at par only)', '{}'::jsonb),
    ('CLASSICAL_MALIKI',  'BAI_AL_DAYN', 'FORBIDDEN', '[1900-01-01,infinity)', 'Maliki fiqh: discounted cash debt sale barred; strict conditions for non-cash debt swap', '{}'::jsonb),
    ('CLASSICAL_SHAFII',  'BAI_AL_DAYN', 'FORBIDDEN', '[1900-01-01,infinity)', 'Shafi''i fiqh: discounted monetary debt trading barred (par Hawalah only)', '{}'::jsonb),
    ('CLASSICAL_HANBALI', 'BAI_AL_DAYN', 'FORBIDDEN', '[1900-01-01,infinity)', 'Hanbali fiqh: discounted monetary debt sale barred (par Hawalah only)', '{}'::jsonb)
ON CONFLICT DO NOTHING;

-- ============================================================================
-- SECTION 4: `product_factory` + `treasury` + `funding` SEAM
--            (`[P0-02]`, `[P1-02]`, `[P1-03]`, `[P1-04]`, `[P2-01..P2-03]`, `[P2-08]`)
-- ============================================================================

-- 4.1 `product_factory.equity_and_unit_classes`
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conname = 'chk_uc_vis_object'
          AND conrelid = 'product_factory.equity_and_unit_classes'::regclass
    ) THEN
        ALTER TABLE product_factory.equity_and_unit_classes
            ADD CONSTRAINT chk_uc_vis_object CHECK (jsonb_typeof(holder_visibility_rights) = 'object');
    END IF;
END;
$$;

CREATE OR REPLACE FUNCTION product_factory.fn_guard_equity_unit_class()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = product_factory, doc_registry, security_iam, accounting, pg_catalog
AS $$
BEGIN
    IF NOT accounting.fn_trg_detail_gl_code_exists(NEW.capital_gl_code) THEN
        RAISE EXCEPTION 'INVALID_GL_CODE: capital_gl_code % is not an active DETAIL account.', NEW.capital_gl_code;
    END IF;
    IF NOT accounting.fn_trg_detail_gl_code_exists(NEW.dividend_gl_code) THEN
        RAISE EXCEPTION 'INVALID_GL_CODE: dividend_gl_code % is not an active DETAIL account.', NEW.dividend_gl_code;
    END IF;
    IF NEW.premium_gl_code IS NOT NULL AND NOT accounting.fn_trg_detail_gl_code_exists(NEW.premium_gl_code) THEN
        RAISE EXCEPTION 'INVALID_GL_CODE: premium_gl_code % is not an active DETAIL account.', NEW.premium_gl_code;
    END IF;
    IF NEW.status = 'ACTIVE' THEN
        IF NEW.dps_approval_doc_id IS NULL OR NOT doc_registry.fn_document_exists(NEW.dps_approval_doc_id) THEN
            RAISE EXCEPTION 'DPS_APPROVAL_DOC_REQUIRED: activating unit class % requires valid dps_approval_doc_id.', NEW.class_code;
        END IF;
        IF NOT security_iam.fn_staff_has_active_role(NEW.dps_approved_by_staff_id, 'DPS_SC_MEM') THEN
            RAISE EXCEPTION 'DPS_ROLE_REQUIRED: activating unit class % requires active DPS_SC_MEM approval.', NEW.class_code;
        END IF;
    END IF;
    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION product_factory.fn_block_equity_class_delete()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = product_factory, pg_catalog
AS $$
BEGIN
    RAISE EXCEPTION 'NO_AUDIT_ERASURE: %.% cannot be deleted.', TG_TABLE_SCHEMA, TG_TABLE_NAME
        USING ERRCODE = 'insufficient_privilege';
END;
$$;

DROP TRIGGER IF EXISTS trg_equity_unit_class_no_delete ON product_factory.equity_and_unit_classes;
CREATE TRIGGER trg_equity_unit_class_no_delete
    BEFORE DELETE ON product_factory.equity_and_unit_classes
    FOR EACH ROW EXECUTE FUNCTION product_factory.fn_block_equity_class_delete();

-- 4.2 `[P1-03]` Deposit settlement strict verifier + reverse-consumption lock (ZERO FK funding -> treasury!)
CREATE OR REPLACE FUNCTION funding.fn_trg_verify_equity_deposit_txn_strict(
    p_txn_id                UUID,
    p_account_id            UUID,
    p_party_id              UUID,
    p_currency              TEXT,
    p_expected_direction    TEXT,
    p_expected_amount_minor BIGINT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = funding, pg_catalog
AS $$
BEGIN
    IF pg_catalog.pg_trigger_depth() = 0 THEN
        RAISE EXCEPTION 'DIRECT_CALL_FORBIDDEN: fn_trg_verify_equity_deposit_txn_strict is trigger-only.'
            USING ERRCODE = 'insufficient_privilege';
    END IF;
    IF p_txn_id IS NULL THEN
        RETURN FALSE;
    END IF;
    RETURN EXISTS (
        SELECT 1
        FROM funding.deposit_transactions dt
        JOIN funding.deposit_accounts da ON da.account_id = dt.account_id
        WHERE dt.txn_id = p_txn_id
          AND da.party_id = p_party_id
          AND dt.currency_code = p_currency
          AND (p_account_id IS NULL OR dt.account_id = p_account_id)
          AND dt.direction = p_expected_direction
          AND dt.amount_minor = p_expected_amount_minor
          AND dt.txn_type <> 'REVERSAL'
          AND NOT EXISTS (
              SELECT 1 FROM funding.deposit_transactions rev
              WHERE rev.reverses_txn_id = dt.txn_id
          )
    );
END;
$$;

CREATE OR REPLACE FUNCTION treasury.fn_trg_is_deposit_txn_consumed(p_txn_id UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = treasury, pg_catalog
AS $$
BEGIN
    IF pg_catalog.pg_trigger_depth() = 0 THEN
        RAISE EXCEPTION 'DIRECT_CALL_FORBIDDEN: fn_trg_is_deposit_txn_consumed is trigger-only.'
            USING ERRCODE = 'insufficient_privilege';
    END IF;
    IF p_txn_id IS NULL THEN
        RETURN FALSE;
    END IF;
    RETURN EXISTS (
        SELECT 1
        FROM treasury.shareholder_transactions st
        WHERE st.settlement_deposit_txn_id = p_txn_id
          AND st.txn_type <> 'REVERSAL'
          AND NOT EXISTS (
              SELECT 1 FROM treasury.shareholder_transactions r
              WHERE r.reverses_txn_id = st.txn_id
          )
    ) OR EXISTS (
        SELECT 1
        FROM treasury.dividend_payout_items dpi
        WHERE dpi.deposit_txn_id = p_txn_id
          AND dpi.status = 'PAID'
    );
END;
$$;

REVOKE ALL ON FUNCTION treasury.fn_trg_is_deposit_txn_consumed(UUID)
    FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION treasury.fn_trg_is_deposit_txn_consumed(UUID)
    TO app_core_runtime, service_role, postgres;

CREATE OR REPLACE FUNCTION funding.fn_apply_deposit_transaction()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = funding, treasury, pg_catalog
AS $$
DECLARE
    v_acct    funding.deposit_accounts%ROWTYPE;
    v_orig    funding.deposit_transactions%ROWTYPE;
    v_new_bal BIGINT;
BEGIN
    IF NEW.reverses_txn_id IS NOT NULL THEN
        SELECT * INTO v_orig FROM funding.deposit_transactions WHERE txn_id = NEW.reverses_txn_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'REVERSAL_TARGET_NOT_FOUND: txn % does not exist.', NEW.reverses_txn_id;
        END IF;
        IF v_orig.is_transfer_leg
           AND COALESCE(current_setting('funding.in_paired_transfer_reversal', true), 'off') <> 'on' THEN
            RAISE EXCEPTION 'TRANSFER_LEG_REVERSAL_BLOCKED: transfer-linked txn % cannot be undone independently; reverse the paired transfer instead.', NEW.reverses_txn_id;
        END IF;
        IF treasury.fn_trg_is_deposit_txn_consumed(NEW.reverses_txn_id) THEN
            RAISE EXCEPTION 'DEPOSIT_TXN_CONSUMED_BY_TREASURY: deposit txn % is bound to active treasury settlement; reverse treasury settlement first.', NEW.reverses_txn_id;
        END IF;
    END IF;

    SELECT * INTO v_acct
    FROM funding.deposit_accounts
    WHERE account_id = NEW.account_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'DEPOSIT_ACCOUNT_NOT_FOUND: account_id % does not exist.', NEW.account_id;
    END IF;
    IF v_acct.status NOT IN ('ACTIVE', 'MATURED') THEN
        RAISE EXCEPTION 'DEPOSIT_ACCOUNT_NOT_ACTIVE: account % is in status %.', v_acct.account_no, v_acct.status;
    END IF;
    IF v_acct.currency_code <> NEW.currency_code THEN
        RAISE EXCEPTION 'CURRENCY_MISMATCH: txn currency % <> account currency %.', NEW.currency_code, v_acct.currency_code;
    END IF;
    IF v_acct.sub_status = 'BLOCK_ALL' THEN
        RAISE EXCEPTION 'ACCOUNT_BLOCKED_ALL: account % is fully blocked.', v_acct.account_no;
    END IF;
    IF NEW.direction = 'DEBIT' AND v_acct.sub_status = 'BLOCK_DEBIT' THEN
        RAISE EXCEPTION 'ACCOUNT_BLOCKED_DEBIT: debits are blocked on account %.', v_acct.account_no;
    END IF;
    IF NEW.direction = 'CREDIT' AND v_acct.sub_status = 'BLOCK_CREDIT' THEN
        RAISE EXCEPTION 'ACCOUNT_BLOCKED_CREDIT: credits are blocked on account %.', v_acct.account_no;
    END IF;

    IF NEW.direction = 'DEBIT' THEN
        IF v_acct.withdrawable_balance_minor < NEW.amount_minor THEN
            RAISE EXCEPTION 'INSUFFICIENT_WITHDRAWABLE_BALANCE: account % withdrawable=% < debit=% (no ribawi overdraft allowed!).',
                v_acct.account_no, v_acct.withdrawable_balance_minor, NEW.amount_minor;
        END IF;
        v_new_bal := v_acct.ledger_balance_minor - NEW.amount_minor;
    ELSE
        v_new_bal := v_acct.ledger_balance_minor + NEW.amount_minor;
    END IF;

    UPDATE funding.deposit_accounts
    SET ledger_balance_minor = v_new_bal,
        last_activity_date   = GREATEST(COALESCE(last_activity_date, NEW.business_date), NEW.business_date)
    WHERE account_id = NEW.account_id;

    NEW.balance_after_minor := v_new_bal;
    RETURN NEW;
END;
$$;

-- 4.3 `treasury.shareholder_accounts` (`[P1-04, P2-01, P2-02]`)
CREATE OR REPLACE FUNCTION treasury.fn_guard_shareholder_account()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = treasury, product_factory, ref_data, security_iam, funding, platform_ops, extensions, pg_catalog
AS $$
DECLARE v_uc product_factory.equity_and_unit_classes%ROWTYPE;
BEGIN
    SELECT o.org_path, o.jurisdiction_code
    INTO NEW.home_org_path, NEW.jurisdiction_code
    FROM ref_data.offices o
    WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', NEW.office_code;
    END IF;

    SELECT * INTO v_uc FROM product_factory.equity_and_unit_classes WHERE unit_class_id = NEW.unit_class_id;
    IF v_uc.status <> 'ACTIVE' THEN
        RAISE EXCEPTION 'UNIT_CLASS_NOT_ACTIVE: unit class % is %.', v_uc.class_code, v_uc.status;
    END IF;
    IF v_uc.jurisdiction_code <> NEW.jurisdiction_code OR v_uc.currency_code <> NEW.currency_code THEN
        RAISE EXCEPTION 'SHARE_ACCOUNT_SCOPE_MISMATCH: account (% / %) <> unit class (% / %).',
            NEW.jurisdiction_code, NEW.currency_code, v_uc.jurisdiction_code, v_uc.currency_code;
    END IF;

    IF TG_OP = 'INSERT' THEN
        NEW.approved_units := 0;
        NEW.pending_units  := 0;
    END IF;

    IF security_iam.fn_staff_is_self_dealing_party(NEW.opened_by_staff_id, NEW.party_id) THEN
        RAISE EXCEPTION 'SELF_DEALING_CIF_BLOCKED: staff % cannot open shareholder account for own/related CIF.',
            NEW.opened_by_staff_id;
    END IF;

    IF NEW.linked_deposit_account_id IS NOT NULL
       AND NOT funding.fn_trg_verify_deposit_owner_currency(NEW.linked_deposit_account_id, NEW.party_id, NEW.currency_code) THEN
        RAISE EXCEPTION 'LINKED_DEPOSIT_MISMATCH: linked deposit account must belong to same party and currency.';
    END IF;

    IF NEW.status = 'ACTIVE' AND NEW.activated_on IS NULL THEN
        NEW.activated_on := ref_data.fn_current_business_date(NEW.jurisdiction_code);
    END IF;

    IF (TG_OP = 'INSERT' AND NEW.status IN ('ACTIVE', 'CLOSED'))
       OR (TG_OP = 'UPDATE' AND OLD.status IS DISTINCT FROM NEW.status AND NEW.status IN ('ACTIVE', 'CLOSED')) THEN
        IF NOT platform_ops.fn_trg_verify_approval_ticket(NEW.approval_ticket_id, 'treasury', 'shareholder_accounts', NEW.opened_by_staff_id) THEN
            RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: transitioning shareholder account to % requires target-bound non-self approved approval_ticket_id.',
                NEW.status;
        END IF;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        NEW.version := OLD.version + 1;
        NEW.updated_at := clock_timestamp();
    END IF;
    RETURN NEW;
END;
$$;

-- 4.4 `treasury.shareholder_transactions` (`[P0-02, P1-03, P1-04, P2-01]`)
CREATE OR REPLACE FUNCTION treasury.fn_apply_shareholder_transaction()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = treasury, product_factory, funding, platform_ops, pg_catalog
AS $$
DECLARE
    v_acct       treasury.shareholder_accounts%ROWTYPE;
    v_uc         product_factory.equity_and_unit_classes%ROWTYPE;
    v_orig       treasury.shareholder_transactions%ROWTYPE;
    v_lock_base  DATE;
    v_rem_units  BIGINT;
BEGIN
    SELECT * INTO v_acct
    FROM treasury.shareholder_accounts
    WHERE share_account_id = NEW.share_account_id
    FOR UPDATE;

    SELECT * INTO v_uc
    FROM product_factory.equity_and_unit_classes
    WHERE unit_class_id = v_acct.unit_class_id
    FOR UPDATE;

    IF v_acct.status NOT IN ('ACTIVE', 'APPROVED')
       AND NEW.txn_type NOT IN ('SUBSCRIPTION_REQUEST', 'SUBSCRIPTION_REJECT') THEN
        RAISE EXCEPTION 'SHARE_ACCOUNT_NOT_ACTIVE: account % is %.', v_acct.account_no, v_acct.status;
    END IF;

    CASE NEW.txn_type
        WHEN 'SUBSCRIPTION_REQUEST' THEN
            IF NEW.net_amount_minor <> (NEW.gross_amount_minor + NEW.fee_amount_minor) THEN
                RAISE EXCEPTION 'NET_AMOUNT_CONSERVATION_ERROR: subscription net (%) must equal gross (%) + fee (%).',
                    NEW.net_amount_minor, NEW.gross_amount_minor, NEW.fee_amount_minor;
            END IF;
            UPDATE treasury.shareholder_accounts
            SET pending_units = pending_units + NEW.units
            WHERE share_account_id = v_acct.share_account_id;

        WHEN 'SUBSCRIPTION_APPROVE' THEN
            IF NEW.net_amount_minor <> (NEW.gross_amount_minor + NEW.fee_amount_minor) THEN
                RAISE EXCEPTION 'NET_AMOUNT_CONSERVATION_ERROR: subscription net (%) must equal gross (%) + fee (%).',
                    NEW.net_amount_minor, NEW.gross_amount_minor, NEW.fee_amount_minor;
            END IF;
            IF NOT platform_ops.fn_trg_verify_approval_ticket(NEW.approval_ticket_id, 'treasury', 'shareholder_transactions', NEW.recorded_by_staff_id) THEN
                RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: SUBSCRIPTION_APPROVE requires target-bound non-self approved approval_ticket_id.';
            END IF;
            IF NOT funding.fn_trg_verify_equity_deposit_txn_strict(
                NEW.settlement_deposit_txn_id, v_acct.linked_deposit_account_id,
                v_acct.party_id, v_acct.currency_code, 'DEBIT', NEW.net_amount_minor
            ) THEN
                RAISE EXCEPTION 'SETTLEMENT_DEPOSIT_TXN_INVALID: SUBSCRIPTION_APPROVE requires active unreversed DEBIT deposit txn for exact net_amount_minor (%).',
                    NEW.net_amount_minor;
            END IF;
            IF v_acct.pending_units < NEW.units THEN
                RAISE EXCEPTION 'INSUFFICIENT_PENDING_UNITS: pending % < approved %.', v_acct.pending_units, NEW.units;
            END IF;
            IF (v_acct.approved_units + NEW.units) < v_uc.min_units_per_holder THEN
                RAISE EXCEPTION 'MIN_UNITS_PER_HOLDER_NOT_MET: % < min_units_per_holder %.',
                    v_acct.approved_units + NEW.units, v_uc.min_units_per_holder;
            END IF;
            IF v_uc.total_issued_units + NEW.units > v_uc.total_authorized_units THEN
                RAISE EXCEPTION 'AUTHORIZED_UNITS_EXCEEDED: issued % + % > authorized %.',
                    v_uc.total_issued_units, NEW.units, v_uc.total_authorized_units;
            END IF;
            IF v_uc.max_units_per_holder IS NOT NULL AND (v_acct.approved_units + NEW.units) > v_uc.max_units_per_holder THEN
                RAISE EXCEPTION 'HOLDER_UNIT_CAP_EXCEEDED: % > max_units_per_holder %.',
                    v_acct.approved_units + NEW.units, v_uc.max_units_per_holder;
            END IF;
            UPDATE treasury.shareholder_accounts
            SET pending_units  = pending_units - NEW.units,
                approved_units = approved_units + NEW.units
            WHERE share_account_id = v_acct.share_account_id;
            UPDATE product_factory.equity_and_unit_classes
            SET total_issued_units = total_issued_units + NEW.units
            WHERE unit_class_id = v_uc.unit_class_id;

        WHEN 'SUBSCRIPTION_REJECT' THEN
            IF v_acct.pending_units < NEW.units THEN
                RAISE EXCEPTION 'INSUFFICIENT_PENDING_UNITS: pending % < rejected %.', v_acct.pending_units, NEW.units;
            END IF;
            UPDATE treasury.shareholder_accounts
            SET pending_units = pending_units - NEW.units
            WHERE share_account_id = v_acct.share_account_id;

        WHEN 'REDEMPTION_SETTLE' THEN
            IF v_acct.status <> 'ACTIVE' THEN
                RAISE EXCEPTION 'SHARE_ACCOUNT_NOT_ACTIVE: redemption requires ACTIVE account (got %).', v_acct.status;
            END IF;
            IF NEW.net_amount_minor <> (NEW.gross_amount_minor - NEW.fee_amount_minor) THEN
                RAISE EXCEPTION 'NET_AMOUNT_CONSERVATION_ERROR: redemption net (%) must equal gross (%) - fee (%).',
                    NEW.net_amount_minor, NEW.gross_amount_minor, NEW.fee_amount_minor;
            END IF;
            IF NOT v_uc.is_redeemable_principal THEN
                RAISE EXCEPTION 'SHARIA_WAQF_REDEMPTION_FORBIDDEN: unit class % (%) principal is non-redeemable / perpetual.',
                    v_uc.class_code, v_uc.unit_class_kind;
            END IF;
            IF v_uc.lockin_period_days > 0 THEN
                SELECT GREATEST(
                    v_acct.activated_on,
                    COALESCE((
                        SELECT MAX(t.business_date)
                        FROM treasury.shareholder_transactions t
                        WHERE t.share_account_id = v_acct.share_account_id
                          AND t.txn_type = 'SUBSCRIPTION_APPROVE'
                          AND NOT EXISTS (
                              SELECT 1 FROM treasury.shareholder_transactions r
                              WHERE r.reverses_txn_id = t.txn_id
                          )
                    ), v_acct.activated_on)
                ) INTO v_lock_base;
                IF v_lock_base IS NOT NULL AND NEW.business_date < (v_lock_base + v_uc.lockin_period_days) THEN
                    RAISE EXCEPTION 'LOCKIN_PERIOD_ACTIVE: cannot redeem before % (% day lock-in).',
                        (v_lock_base + v_uc.lockin_period_days), v_uc.lockin_period_days;
                END IF;
            END IF;
            IF NOT platform_ops.fn_trg_verify_approval_ticket(NEW.approval_ticket_id, 'treasury', 'shareholder_transactions', NEW.recorded_by_staff_id) THEN
                RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: REDEMPTION_SETTLE requires target-bound non-self approved approval_ticket_id.';
            END IF;
            IF NOT funding.fn_trg_verify_equity_deposit_txn_strict(
                NEW.settlement_deposit_txn_id, v_acct.linked_deposit_account_id,
                v_acct.party_id, v_acct.currency_code, 'CREDIT', NEW.net_amount_minor
            ) THEN
                RAISE EXCEPTION 'SETTLEMENT_DEPOSIT_TXN_INVALID: REDEMPTION_SETTLE requires active unreversed CREDIT deposit txn for exact net_amount_minor (%).',
                    NEW.net_amount_minor;
            END IF;
            IF v_acct.approved_units < NEW.units THEN
                RAISE EXCEPTION 'INSUFFICIENT_APPROVED_UNITS: approved % < redemption %.', v_acct.approved_units, NEW.units;
            END IF;
            v_rem_units := v_acct.approved_units - NEW.units;
            IF v_rem_units > 0 AND v_rem_units < v_uc.min_units_per_holder THEN
                RAISE EXCEPTION 'MIN_UNITS_PER_HOLDER_BREACH: partial redemption leaves % units (< min %); redeem all or keep minimum.',
                    v_rem_units, v_uc.min_units_per_holder;
            END IF;
            UPDATE treasury.shareholder_accounts
            SET approved_units = v_rem_units
            WHERE share_account_id = v_acct.share_account_id;
            UPDATE product_factory.equity_and_unit_classes
            SET total_issued_units = total_issued_units - NEW.units
            WHERE unit_class_id = v_uc.unit_class_id;

        WHEN 'CHARGE_PAYMENT' THEN
            NULL;

        WHEN 'REVERSAL' THEN
            IF NOT platform_ops.fn_trg_verify_approval_ticket(NEW.approval_ticket_id, 'treasury', 'shareholder_transactions', NEW.recorded_by_staff_id) THEN
                RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: equity REVERSAL requires target-bound non-self approved approval_ticket_id.';
            END IF;
            SELECT * INTO v_orig
            FROM treasury.shareholder_transactions
            WHERE txn_id = NEW.reverses_txn_id;
            IF NOT FOUND THEN
                RAISE EXCEPTION 'REVERSAL_ORIGINAL_NOT_FOUND: %', NEW.reverses_txn_id;
            END IF;
            IF v_orig.txn_type = 'REVERSAL'
               OR v_orig.share_account_id <> NEW.share_account_id
               OR v_orig.units <> NEW.units
               OR v_orig.gross_amount_minor <> NEW.gross_amount_minor THEN
                RAISE EXCEPTION 'REVERSAL_MIRROR_MISMATCH: reversal must mirror original non-reversal txn on same account/units/gross.';
            END IF;

            IF v_orig.txn_type = 'SUBSCRIPTION_REQUEST' THEN
                IF v_acct.pending_units < NEW.units THEN
                    RAISE EXCEPTION 'INSUFFICIENT_PENDING_UNITS: pending % < reversal %.', v_acct.pending_units, NEW.units;
                END IF;
                UPDATE treasury.shareholder_accounts SET pending_units = pending_units - NEW.units WHERE share_account_id = v_acct.share_account_id;
            ELSIF v_orig.txn_type = 'SUBSCRIPTION_REJECT' THEN
                UPDATE treasury.shareholder_accounts SET pending_units = pending_units + NEW.units WHERE share_account_id = v_acct.share_account_id;
            ELSIF v_orig.txn_type = 'SUBSCRIPTION_APPROVE' THEN
                -- [P0-02]: Perpetual CWLS / AT1 principal cannot be unwound after issuance day!
                IF NOT v_uc.is_redeemable_principal AND NEW.business_date > v_orig.business_date THEN
                    RAISE EXCEPTION 'SHARIA_PERPETUAL_PRINCIPAL_REVERSAL_FORBIDDEN: non-redeemable % (%) cannot be reversed after issuance day (%).',
                        v_uc.class_code, v_uc.unit_class_kind, v_orig.business_date;
                END IF;
                IF v_acct.approved_units < NEW.units THEN
                    RAISE EXCEPTION 'INSUFFICIENT_APPROVED_UNITS: approved % < reversal %.', v_acct.approved_units, NEW.units;
                END IF;
                UPDATE treasury.shareholder_accounts SET approved_units = approved_units - NEW.units WHERE share_account_id = v_acct.share_account_id;
                UPDATE product_factory.equity_and_unit_classes SET total_issued_units = total_issued_units - NEW.units WHERE unit_class_id = v_uc.unit_class_id;
            ELSIF v_orig.txn_type = 'REDEMPTION_SETTLE' THEN
                IF v_uc.total_issued_units + NEW.units > v_uc.total_authorized_units THEN
                    RAISE EXCEPTION 'AUTHORIZED_UNITS_EXCEEDED: reversing redemption exceeds authorized units.';
                END IF;
                UPDATE treasury.shareholder_accounts SET approved_units = approved_units + NEW.units WHERE share_account_id = v_acct.share_account_id;
                UPDATE product_factory.equity_and_unit_classes SET total_issued_units = total_issued_units + NEW.units WHERE unit_class_id = v_uc.unit_class_id;
            ELSIF v_orig.txn_type = 'CHARGE_PAYMENT' THEN
                IF EXISTS (SELECT 1 FROM treasury.shareholder_charge_settlements s WHERE s.share_txn_id = v_orig.txn_id) THEN
                    RAISE EXCEPTION 'CHARGE_PAYMENT_REVERSAL_FORBIDDEN: charge settlement already linked to txn %.', v_orig.txn_id;
                END IF;
            END IF;
    END CASE;

    RETURN NEW;
END;
$$;

-- 4.5 `treasury.shareholder_charges` & `shareholder_charge_settlements` (`[P1-03, P2-08]`)
DROP TRIGGER IF EXISTS trg_sh_charges_no_delete ON treasury.shareholder_charges;
CREATE TRIGGER trg_sh_charges_no_delete
    BEFORE DELETE ON treasury.shareholder_charges
    FOR EACH ROW EXECUTE FUNCTION treasury.fn_block_audit_erasure();

CREATE OR REPLACE FUNCTION treasury.fn_apply_sh_charge_settlement()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = treasury, pg_catalog
AS $$
DECLARE
    v_ch      treasury.shareholder_charges%ROWTYPE;
    v_txn     treasury.shareholder_transactions%ROWTYPE;
    v_used    BIGINT;
    v_new_paid BIGINT;
BEGIN
    SELECT * INTO v_ch FROM treasury.shareholder_charges WHERE charge_id = NEW.charge_id FOR UPDATE;
    SELECT * INTO v_txn FROM treasury.shareholder_transactions WHERE txn_id = NEW.share_txn_id;
    IF NOT FOUND OR v_txn.share_account_id <> v_ch.share_account_id OR v_txn.txn_type <> 'CHARGE_PAYMENT' THEN
        RAISE EXCEPTION 'CHARGE_SETTLEMENT_TXN_INVALID: share_txn_id must be a CHARGE_PAYMENT on the same shareholder account.';
    END IF;
    SELECT COALESCE(SUM(amount_minor), 0) INTO v_used
    FROM treasury.shareholder_charge_settlements WHERE share_txn_id = NEW.share_txn_id;
    IF (v_used + NEW.amount_minor) > v_txn.net_amount_minor THEN
        RAISE EXCEPTION 'CHARGE_TXN_EXHAUSTED: settled % + % > CHARGE_PAYMENT net %.', v_used, NEW.amount_minor, v_txn.net_amount_minor;
    END IF;
    v_new_paid := v_ch.paid_minor + NEW.amount_minor;
    IF v_new_paid + v_ch.waived_minor > v_ch.amount_minor THEN
        RAISE EXCEPTION 'CHARGE_OVERPAYMENT: paid % + waived % > amount %.', v_new_paid, v_ch.waived_minor, v_ch.amount_minor;
    END IF;
    UPDATE treasury.shareholder_charges
    SET paid_minor = v_new_paid,
        status     = CASE WHEN v_new_paid + v_ch.waived_minor = v_ch.amount_minor THEN 'PAID' ELSE 'PARTIALLY_PAID' END,
        updated_at = clock_timestamp()
    WHERE charge_id = NEW.charge_id;
    RETURN NEW;
END;
$$;

-- 4.6 `treasury.dividend_declarations` & `dividend_payout_items` (`[P1-03, P1-04, P2-03, P3-02]`)
CREATE UNIQUE INDEX IF NOT EXISTS uq_div_payout_dep_txn_once
    ON treasury.dividend_payout_items (deposit_txn_id)
    WHERE deposit_txn_id IS NOT NULL;

CREATE OR REPLACE FUNCTION treasury.fn_guard_dividend_declaration()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = treasury, product_factory, doc_registry, platform_ops, pg_catalog
AS $$
DECLARE v_uc product_factory.equity_and_unit_classes%ROWTYPE;
BEGIN
    SELECT * INTO v_uc FROM product_factory.equity_and_unit_classes WHERE unit_class_id = NEW.unit_class_id;
    IF NEW.jurisdiction_code <> v_uc.jurisdiction_code OR NEW.currency_code <> v_uc.currency_code THEN
        RAISE EXCEPTION 'DIVIDEND_SCOPE_MISMATCH: declaration (% / %) <> unit class (% / %).',
            NEW.jurisdiction_code, NEW.currency_code, v_uc.jurisdiction_code, v_uc.currency_code;
    END IF;
    IF NOT doc_registry.fn_document_exists(NEW.rups_resolution_doc_id) THEN
        RAISE EXCEPTION 'RUPS_DOC_REQUIRED: dividend declaration requires valid rups_resolution_doc_id.';
    END IF;
    IF NOT platform_ops.fn_trg_verify_approval_ticket(NEW.approval_ticket_id, 'treasury', 'dividend_declarations', NEW.declared_by_staff_id) THEN
        RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: dividend declaration requires target-bound non-self approved approval_ticket_id.';
    END IF;
    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION treasury.fn_guard_dividend_payout_item()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = treasury, product_factory, funding, pg_catalog
AS $$
DECLARE
    v_decl   treasury.dividend_declarations%ROWTYPE;
    v_sa     treasury.shareholder_accounts%ROWTYPE;
    v_uc     product_factory.equity_and_unit_classes%ROWTYPE;
    v_cursum BIGINT;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'NO_AUDIT_ERASURE: treasury.dividend_payout_items cannot be deleted.'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    SELECT * INTO v_decl FROM treasury.dividend_declarations WHERE declaration_id = NEW.declaration_id FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'DECLARATION_NOT_FOUND: %', NEW.declaration_id; END IF;

    SELECT * INTO v_sa FROM treasury.shareholder_accounts WHERE share_account_id = NEW.share_account_id;
    IF NOT FOUND OR v_sa.unit_class_id <> v_decl.unit_class_id THEN
        RAISE EXCEPTION 'SHARE_ACCOUNT_CLASS_MISMATCH: payout account does not belong to declaration unit class.';
    END IF;

    SELECT * INTO v_uc FROM product_factory.equity_and_unit_classes WHERE unit_class_id = v_decl.unit_class_id;

    IF v_uc.unit_class_kind = 'CASH_WAQF_CERTIFICATE_CWLS' AND NEW.deposit_txn_id IS NOT NULL THEN
        RAISE EXCEPTION 'SHARIA_CWLS_WAKIF_PROFIT_FORBIDDEN: CWLS yield belongs to Mauquf ''Alaih (263200), not Wakif personal deposit payout.';
    END IF;

    IF NEW.deposit_txn_id IS NOT NULL AND EXISTS (
        SELECT 1 FROM treasury.shareholder_transactions st
        WHERE st.settlement_deposit_txn_id = NEW.deposit_txn_id
    ) THEN
        RAISE EXCEPTION 'DEPOSIT_TXN_DOUBLE_USE: deposit_txn_id % already bound to shareholder_transactions.', NEW.deposit_txn_id;
    END IF;

    IF TG_OP = 'INSERT' THEN
        SELECT COALESCE(SUM(entitled_amount_minor), 0) INTO v_cursum
        FROM treasury.dividend_payout_items
        WHERE declaration_id = NEW.declaration_id AND status <> 'REVERSED';
        IF (v_cursum + NEW.entitled_amount_minor) > v_decl.total_declared_dividend_minor THEN
            RAISE EXCEPTION 'DIVIDEND_OVERALLOCATION_FORBIDDEN: allocated % + % > declared %.',
                v_cursum, NEW.entitled_amount_minor, v_decl.total_declared_dividend_minor;
        END IF;
    ELSIF TG_OP = 'UPDATE' THEN
        IF OLD.status = 'PAID' THEN
            IF NEW.status <> 'REVERSED'
               OR NEW.entitled_amount_minor <> OLD.entitled_amount_minor
               OR NEW.withholding_tax_minor <> OLD.withholding_tax_minor
               OR NEW.share_account_id <> OLD.share_account_id
               OR NEW.declaration_id <> OLD.declaration_id THEN
                RAISE EXCEPTION 'DIVIDEND_PAID_IMMUTABLE: PAID payout item can only transition status to REVERSED with amounts unchanged.';
            END IF;
        END IF;
    END IF;

    IF NEW.status = 'PAID' THEN
        IF v_uc.unit_class_kind = 'CASH_WAQF_CERTIFICATE_CWLS' THEN
            RAISE EXCEPTION 'SHARIA_CWLS_WAKIF_PROFIT_FORBIDDEN: cannot mark CWLS payout PAID to shareholder account.';
        END IF;
        IF NOT funding.fn_trg_verify_equity_deposit_txn_strict(
            NEW.deposit_txn_id, v_sa.linked_deposit_account_id,
            v_sa.party_id, v_sa.currency_code, 'CREDIT', NEW.net_payout_minor
        ) THEN
            RAISE EXCEPTION 'DIVIDEND_DEPOSIT_TXN_INVALID: PAID status requires active unreversed CREDIT deposit txn for exact net_payout_minor (%).',
                NEW.net_payout_minor;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION treasury.fn_allocate_dividends_hamilton(
    p_declaration_id  UUID,
    p_share_days_json JSONB
)
RETURNS BIGINT
LANGUAGE plpgsql
SET search_path = treasury, pg_catalog
AS $$
DECLARE
    v_decl      treasury.dividend_declarations%ROWTYPE;
    v_sum_days  NUMERIC := 0;
    v_bad_days  INT;
    v_alloc_sum BIGINT;
BEGIN
    SELECT * INTO v_decl FROM treasury.dividend_declarations WHERE declaration_id = p_declaration_id FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'DECLARATION_NOT_FOUND: %', p_declaration_id; END IF;
    IF v_decl.status <> 'DECLARED' THEN
        RAISE EXCEPTION 'DECLARATION_ALREADY_PROCESSED: status is % (expected DECLARED).', v_decl.status;
    END IF;
    IF jsonb_typeof(p_share_days_json) <> 'array' OR jsonb_array_length(p_share_days_json) = 0 THEN
        RAISE EXCEPTION 'INVALID_SHARE_DAYS_INPUT: expected non-empty JSON array.';
    END IF;

    SELECT COUNT(*) INTO v_bad_days
    FROM jsonb_to_recordset(p_share_days_json) AS sd(share_account_id UUID, share_days BIGINT)
    WHERE sd.share_days IS NULL OR sd.share_days <= 0 OR sd.share_account_id IS NULL;
    IF v_bad_days > 0 THEN
        RAISE EXCEPTION 'INVALID_SHARE_DAYS: every shareholder entry must have share_account_id and share_days > 0.';
    END IF;

    -- [P2-03]: Reject mismatched classes, REJECTED/SUBMITTED accounts, and 0-unit never-subscribed accounts
    IF EXISTS (
        SELECT 1
        FROM jsonb_to_recordset(p_share_days_json) AS sd(share_account_id UUID, share_days BIGINT)
        LEFT JOIN treasury.shareholder_accounts sa ON sa.share_account_id = sd.share_account_id
        WHERE sa.share_account_id IS NULL
           OR sa.unit_class_id <> v_decl.unit_class_id
           OR sa.status NOT IN ('ACTIVE', 'CLOSED')
           OR (sa.approved_units = 0 AND NOT EXISTS (
               SELECT 1 FROM treasury.shareholder_transactions t
               WHERE t.share_account_id = sa.share_account_id AND t.txn_type = 'SUBSCRIPTION_APPROVE'
           ))
    ) THEN
        RAISE EXCEPTION 'SHARE_ACCOUNT_INELIGIBLE: all dividend recipients must be ACTIVE/CLOSED class members with approved subscription history.';
    END IF;

    SELECT COALESCE(SUM(sd.share_days::NUMERIC), 0) INTO v_sum_days
    FROM jsonb_to_recordset(p_share_days_json) AS sd(share_account_id UUID, share_days BIGINT);

    WITH raw_calc AS (
        SELECT sd.share_account_id, sd.share_days,
               (v_decl.total_declared_dividend_minor::NUMERIC * sd.share_days::NUMERIC) AS numerator
        FROM jsonb_to_recordset(p_share_days_json) AS sd(share_account_id UUID, share_days BIGINT)
    ),
    floored AS (
        SELECT share_account_id, share_days,
               trunc(numerator / v_sum_days)::BIGINT AS floor_amt,
               mod(numerator, v_sum_days) AS rem_num
        FROM raw_calc
    ),
    ranked AS (
        SELECT share_account_id, share_days, floor_amt,
               SUM(floor_amt) OVER () AS sum_floors,
               ROW_NUMBER() OVER (ORDER BY rem_num DESC, share_account_id ASC) AS rn
        FROM floored
    )
    INSERT INTO treasury.dividend_payout_items (declaration_id, share_account_id, share_days, entitled_amount_minor)
    SELECT p_declaration_id, r.share_account_id, r.share_days,
           r.floor_amt + CASE WHEN r.rn <= (v_decl.total_declared_dividend_minor - r.sum_floors) THEN 1 ELSE 0 END
    FROM ranked r;

    SELECT COALESCE(SUM(entitled_amount_minor), 0) INTO v_alloc_sum
    FROM treasury.dividend_payout_items WHERE declaration_id = p_declaration_id;

    IF v_alloc_sum <> v_decl.total_declared_dividend_minor THEN
        RAISE EXCEPTION 'HAMILTON_CONSERVATION_ERROR: allocated % <> declared %.', v_alloc_sum, v_decl.total_declared_dividend_minor;
    END IF;

    UPDATE treasury.dividend_declarations SET status = 'ALLOCATED', updated_at = clock_timestamp()
    WHERE declaration_id = p_declaration_id;
    RETURN v_alloc_sum;
END;
$$;

REVOKE EXECUTE ON FUNCTION treasury.fn_allocate_dividends_hamilton(UUID, JSONB) FROM app_core_runtime;

-- 4.7 `treasury.sukuk_and_pool_transfers` (`[P1-02, P1-04]`)
ALTER TABLE treasury.sukuk_and_pool_transfers
    ADD COLUMN IF NOT EXISTS tangible_asset_ratio_bps INT CHECK (tangible_asset_ratio_bps IS NULL OR tangible_asset_ratio_bps BETWEEN 0 AND 10000),
    ADD COLUMN IF NOT EXISTS is_regulated_icm_market  BOOLEAN NOT NULL DEFAULT FALSE;

CREATE OR REPLACE FUNCTION treasury.fn_guard_sukuk_transfer()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = treasury, ref_data, financing, doc_registry, security_iam, platform_ops, extensions, pg_catalog
AS $$
DECLARE
    v_office_profile TEXT;
    v_contract_type  TEXT;
    v_c_profile      TEXT;
    v_c_office       TEXT;
    v_c_ccy          TEXT;
    v_expected_bps   INT;
    v_pol            RECORD;
    v_check_bayn     BOOLEAN := FALSE;
BEGIN
    SELECT o.org_path, o.jurisdiction_code, o.sharia_policy_profile_code
    INTO NEW.home_org_path, NEW.jurisdiction_code, v_office_profile
    FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', NEW.office_code; END IF;

    IF security_iam.fn_staff_is_self_dealing_party(NEW.recorded_by_staff_id, NEW.external_investor_party_id) THEN
        RAISE EXCEPTION 'SELF_DEALING_CIF_BLOCKED: staff % cannot record transfer for own/related investor CIF.', NEW.recorded_by_staff_id;
    END IF;

    v_expected_bps := ROUND((NEW.transfer_price_minor::NUMERIC * 10000::NUMERIC) / NEW.nominal_principal_minor::NUMERIC)::INT;
    IF ABS(NEW.purchase_price_ratio_bps - v_expected_bps) > 1 THEN
        RAISE EXCEPTION 'TRANSFER_RATIO_MISMATCH: purchase_price_ratio_bps (%) <> expected (%).', NEW.purchase_price_ratio_bps, v_expected_bps;
    END IF;

    IF NEW.linked_contract_id IS NOT NULL THEN
        SELECT m.sharia_contract_type, m.policy_profile_code, m.office_code, m.currency_code
        INTO v_contract_type, v_c_profile, v_c_office, v_c_ccy
        FROM financing.fn_trg_get_contract_transfer_meta(NEW.linked_contract_id) m;
        IF v_c_ccy IS NOT NULL AND v_c_ccy <> NEW.currency_code THEN
            RAISE EXCEPTION 'TRANSFER_CURRENCY_MISMATCH: expected %, got %.', v_c_ccy, NEW.currency_code;
        END IF;
        v_office_profile := COALESCE(v_c_profile, v_office_profile);
        IF v_contract_type = 'SALAM' THEN
            RAISE EXCEPTION 'SHARIA_SALAM_PRE_QABDH_TRANSFER_FORBIDDEN: Salam receivable cannot be transferred prior to Qabdh (AAOIFI SS 10 / DSN-MUI 05/2000).';
        END IF;
    END IF;

    IF NEW.status = 'ACTIVE' THEN
        IF NOT platform_ops.fn_trg_verify_approval_ticket(NEW.approval_ticket_id, 'treasury', 'sukuk_and_pool_transfers', NEW.recorded_by_staff_id) THEN
            RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: activating transfer % requires target-bound non-self approved approval_ticket_id.', NEW.transfer_ref;
        END IF;
    END IF;

    IF NEW.transfer_kind = 'ASSET_BACKED_SUKUK_POOL' AND NEW.status = 'ACTIVE' THEN
        IF NEW.underlying_asset_doc_id IS NULL OR NOT doc_registry.fn_document_exists(NEW.underlying_asset_doc_id) THEN
            RAISE EXCEPTION 'SUKUK_ASSET_DOC_REQUIRED: active ASSET_BACKED_SUKUK_POOL requires underlying_asset_doc_id.';
        END IF;
        IF NOT security_iam.fn_staff_has_active_role(NEW.dps_approved_by_staff_id, 'DPS_SC_MEM') THEN
            RAISE EXCEPTION 'DPS_ROLE_REQUIRED: active ASSET_BACKED_SUKUK_POOL requires active DPS_SC_MEM approval.';
        END IF;
    END IF;

    IF (NEW.transfer_price_minor <> NEW.nominal_principal_minor OR NEW.purchase_price_ratio_bps <> 10000) THEN
        IF NEW.transfer_kind IN ('HAWALA_PAR_TRANSFER', 'JOINT_FINANCING_CHANNELING') THEN
            v_check_bayn := TRUE;
        ELSIF NEW.linked_contract_id IS NOT NULL
              AND v_contract_type IN ('MURABAHA', 'MUTAJARA', 'TAWARRUQ', 'QARDH', 'ISTISHNA', 'SALAM', 'IJARAH_MULTIJASA') THEN
            v_check_bayn := TRUE;
        ELSIF NEW.transfer_kind = 'ASSET_BACKED_SUKUK_POOL'
              AND NEW.linked_contract_id IS NULL
              AND COALESCE(NEW.tangible_asset_ratio_bps, 0) < 5100 THEN
            v_check_bayn := TRUE;
        END IF;
    END IF;

    IF v_check_bayn THEN
        SELECT * INTO v_pol
        FROM ref_data.evaluate_sharia_policy(
            v_office_profile,
            'BAI_AL_DAYN',
            ref_data.fn_current_business_date(NEW.jurisdiction_code),
            jsonb_build_object(
                'debt_status', 'MUSTAQIRR_CONFIRMED',
                'regulated_icm_market', NEW.is_regulated_icm_market,
                'settlement_type', 'SPOT'
            )
        );
        IF NOT COALESCE(v_pol.is_compliant, FALSE) THEN
            RAISE EXCEPTION 'SHARIA_BAI_AL_DAYN_FORBIDDEN: % (profile=%, verdict=%, failed=%).',
                v_pol.primary_citation, v_office_profile, v_pol.verdict, v_pol.failed_guards;
        END IF;
    END IF;

    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

-- ============================================================================
-- SECTION 5: `social_finance` & `reporting`
--            (`[P0-02]`, `[P1-01]`, `[P1-04]`, `[P2-02]`, `[P2-04]`, `[P3-02]`)
-- ============================================================================

-- 5.1 Widen `social_finance.custodial_funds` to distinguish `CASH_WAQF_TEMPORARY_MUAQQAT`
ALTER TABLE social_finance.custodial_funds DROP CONSTRAINT IF EXISTS custodial_funds_fund_kind_check;
ALTER TABLE social_finance.custodial_funds
    ADD CONSTRAINT custodial_funds_fund_kind_check
    CHECK (fund_kind IN (
        'ZAKAT_TRUST_MUZAKKI', 'ZAKAT_CORPORATE_POOL',
        'DANA_KEBAJIKAN_TAZIR', 'DANA_KEBAJIKAN_TBDSP',
        'INFAQ_SADAQAH', 'QARDHUL_HASAN_REVOLVING',
        'CASH_WAQF_PERPETUAL', 'CASH_WAQF_TEMPORARY_MUAQQAT', 'CASH_WAQF_DISTRIBUTABLE_YIELD'
    ));

ALTER TABLE social_finance.custodial_funds DROP CONSTRAINT IF EXISTS chk_social_fund_coa_exact;
ALTER TABLE social_finance.custodial_funds
    ADD CONSTRAINT chk_social_fund_coa_exact CHECK (
        (fund_kind = 'ZAKAT_TRUST_MUZAKKI'           AND control_gl_code = '261100') OR
        (fund_kind = 'ZAKAT_CORPORATE_POOL'          AND control_gl_code = '252100') OR
        (fund_kind = 'DANA_KEBAJIKAN_TAZIR'          AND control_gl_code = '262100') OR
        (fund_kind = 'DANA_KEBAJIKAN_TBDSP'          AND control_gl_code = '262200') OR
        (fund_kind = 'INFAQ_SADAQAH'                 AND control_gl_code = '262300') OR
        (fund_kind = 'QARDHUL_HASAN_REVOLVING'       AND control_gl_code = '262400') OR
        (fund_kind = 'CASH_WAQF_PERPETUAL'           AND control_gl_code = '263100') OR
        (fund_kind = 'CASH_WAQF_TEMPORARY_MUAQQAT'   AND control_gl_code = '263100') OR
        (fund_kind = 'CASH_WAQF_DISTRIBUTABLE_YIELD' AND control_gl_code = '263200')
    );

CREATE OR REPLACE FUNCTION social_finance.fn_sync_fund_office()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = social_finance, ref_data, extensions, pg_catalog
AS $$
BEGIN
    SELECT o.org_path, o.jurisdiction_code INTO NEW.home_org_path, NEW.jurisdiction_code
    FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', NEW.office_code; END IF;
    IF TG_OP = 'INSERT' THEN
        NEW.balance_minor := 0; -- [P2-02] Force zero opening balance!
    ELSIF TG_OP = 'UPDATE' THEN
        NEW.version := OLD.version + 1;
        NEW.updated_at := clock_timestamp();
    END IF;
    RETURN NEW;
END;
$$;

-- 5.2 Harden `social_finance.waqf_certificates_and_projects` (`[P0-02]`)
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conname = 'chk_waqf_perpetual_never_matured'
          AND conrelid = 'social_finance.waqf_certificates_and_projects'::regclass
    ) THEN
        ALTER TABLE social_finance.waqf_certificates_and_projects
            ADD CONSTRAINT chk_waqf_perpetual_never_matured
            CHECK (waqf_duration_kind <> 'PERPETUAL_MUABBAD' OR status <> 'MATURED_RETURNED');
    END IF;
END;
$$;

CREATE OR REPLACE FUNCTION social_finance.fn_guard_waqf_cert()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = social_finance, ref_data, extensions, pg_catalog
AS $$
DECLARE v_fund social_finance.custodial_funds%ROWTYPE;
BEGIN
    SELECT o.org_path, o.jurisdiction_code INTO NEW.home_org_path, NEW.jurisdiction_code
    FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN RAISE EXCEPTION 'OFFICE_NOT_FOUND: %', NEW.office_code; END IF;

    SELECT * INTO v_fund FROM social_finance.custodial_funds WHERE fund_id = NEW.fund_id;
    IF NEW.currency_code <> v_fund.currency_code THEN
        RAISE EXCEPTION 'WAQF_CURRENCY_MISMATCH: cert (%) <> fund (%).', NEW.currency_code, v_fund.currency_code;
    END IF;
    IF NEW.waqf_duration_kind = 'PERPETUAL_MUABBAD' AND v_fund.fund_kind <> 'CASH_WAQF_PERPETUAL' THEN
        RAISE EXCEPTION 'WAQF_FUND_REQUIRED: PERPETUAL_MUABBAD requires CASH_WAQF_PERPETUAL (263100) fund.';
    END IF;
    IF NEW.waqf_duration_kind = 'TEMPORARY_MUAQQAT' AND v_fund.fund_kind <> 'CASH_WAQF_TEMPORARY_MUAQQAT' THEN
        RAISE EXCEPTION 'WAQF_FUND_REQUIRED: TEMPORARY_MUAQQAT requires CASH_WAQF_TEMPORARY_MUAQQAT (263100) fund.';
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NEW.fund_id            IS DISTINCT FROM OLD.fund_id
           OR NEW.wakif_party_id     IS DISTINCT FROM OLD.wakif_party_id
           OR NEW.waqf_duration_kind IS DISTINCT FROM OLD.waqf_duration_kind
           OR NEW.principal_minor    IS DISTINCT FROM OLD.principal_minor
           OR NEW.endowment_date     IS DISTINCT FROM OLD.endowment_date
           OR NEW.maturity_date      IS DISTINCT FROM OLD.maturity_date
           OR NEW.currency_code      IS DISTINCT FROM OLD.currency_code THEN
            RAISE EXCEPTION 'WAQF_CERT_IMMUTABLE: core Waqf certificate terms cannot be altered after issuance.';
        END IF;
        IF NEW.status = 'MATURED_RETURNED' AND OLD.status <> 'MATURED_RETURNED' THEN
            IF NEW.waqf_duration_kind <> 'TEMPORARY_MUAQQAT' THEN
                RAISE EXCEPTION 'WAQF_PERPETUAL_CANNOT_MATURE: PERPETUAL_MUABBAD certificate can never mature/return.';
            END IF;
            IF ref_data.fn_current_business_date(NEW.jurisdiction_code) < NEW.maturity_date THEN
                RAISE EXCEPTION 'WAQF_NOT_YET_MATURED: cannot return TEMPORARY_MUAQQAT before maturity_date (%).', NEW.maturity_date;
            END IF;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

-- 5.3 Harden `social_finance.fund_movements` (`[P0-02, P1-01, P1-04]`)
ALTER TABLE social_finance.fund_movements
    ADD COLUMN IF NOT EXISTS linked_waqf_cert_id UUID REFERENCES social_finance.waqf_certificates_and_projects(waqf_cert_id) ON DELETE RESTRICT;

ALTER TABLE social_finance.fund_movements DROP CONSTRAINT IF EXISTS fund_movements_movement_kind_check;
ALTER TABLE social_finance.fund_movements
    ADD CONSTRAINT fund_movements_movement_kind_check
    CHECK (movement_kind IN (
        'MUZAKKI_INFLOW', 'TAZIR_SWEEP_IN', 'TBDSP_PURIFICATION_IN',
        'INFAQ_INFLOW', 'WAQF_ENDOWMENT_IN', 'WAQF_YIELD_CREDITED',
        'ASNAF_DISBURSEMENT', 'MAUQUF_ALAIH_DISBURSEMENT', 'WAQF_MUAQQAT_MATURITY_RETURN',
        'SOCIAL_QH_DISBURSEMENT', 'SOCIAL_QH_REPAYMENT', 'SOCIAL_QH_WRITEOFF',
        'AMIL_FEE_DEDUCTION', 'DANA_KEBAJIKAN_DISBURSEMENT', 'REVERSAL'
    ));

CREATE OR REPLACE FUNCTION social_finance.fn_apply_social_fund_movement()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = social_finance, platform_ops, pg_catalog
AS $$
DECLARE
    v_fund         social_finance.custodial_funds%ROWTYPE;
    v_orig         social_finance.fund_movements%ROWTYPE;
    v_cert         social_finance.waqf_certificates_and_projects%ROWTYPE;
    v_new_bal      BIGINT;
    v_net_inflows  BIGINT;
    v_net_amil     BIGINT;
    v_amil_cap     BIGINT;
    v_cert_ret_sum BIGINT;
BEGIN
    SELECT * INTO v_fund FROM social_finance.custodial_funds WHERE fund_id = NEW.fund_id FOR UPDATE;
    IF v_fund.status <> 'ACTIVE' THEN
        RAISE EXCEPTION 'SOCIAL_FUND_NOT_ACTIVE: fund % is %.', v_fund.fund_code, v_fund.status;
    END IF;

    -- Helper values for NET Zakat inflow & NET Amil used (immune to phantom inflow+reversal inflation!)
    IF NEW.movement_kind IN ('AMIL_FEE_DEDUCTION', 'REVERSAL') THEN
        SELECT COALESCE(SUM(
            CASE
                WHEN m.movement_kind = 'MUZAKKI_INFLOW' THEN m.amount_minor
                WHEN m.movement_kind = 'REVERSAL' AND o.movement_kind = 'MUZAKKI_INFLOW' THEN -m.amount_minor
                ELSE 0
            END
        ), 0),
        COALESCE(SUM(
            CASE
                WHEN m.movement_kind = 'AMIL_FEE_DEDUCTION' THEN m.amount_minor
                WHEN m.movement_kind = 'REVERSAL' AND o.movement_kind = 'AMIL_FEE_DEDUCTION' THEN -m.amount_minor
                ELSE 0
            END
        ), 0)
        INTO v_net_inflows, v_net_amil
        FROM social_finance.fund_movements m
        LEFT JOIN social_finance.fund_movements o ON o.movement_id = m.reverses_movement_id
        WHERE m.fund_id = NEW.fund_id;
    END IF;

    IF NEW.movement_kind = 'REVERSAL' THEN
        IF NOT platform_ops.fn_trg_verify_approval_ticket(NEW.approval_ticket_id, 'social_finance', 'fund_movements', NEW.recorded_by_staff_id) THEN
            RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: social fund REVERSAL requires target-bound non-self approved approval_ticket_id.';
        END IF;
        SELECT * INTO v_orig FROM social_finance.fund_movements WHERE movement_id = NEW.reverses_movement_id;
        IF NOT FOUND THEN RAISE EXCEPTION 'REVERSAL_ORIGINAL_NOT_FOUND: %', NEW.reverses_movement_id; END IF;
        IF v_orig.movement_kind = 'REVERSAL'
           OR v_orig.fund_id <> NEW.fund_id
           OR v_orig.amount_minor <> NEW.amount_minor
           OR v_orig.direction = NEW.direction THEN
            RAISE EXCEPTION 'REVERSAL_MIRROR_MISMATCH: reversal must mirror original non-reversal movement on same fund/amount with opposite direction.';
        END IF;
        -- [P0-02]: Permanent Tahbis al-Asl lock regardless of certificate status OR next-day reversal!
        IF v_fund.is_perpetual_principal AND NEW.direction = 'DEBIT' AND (
            NEW.business_date > v_orig.business_date
            OR EXISTS (
                SELECT 1 FROM social_finance.waqf_certificates_and_projects w
                WHERE w.fund_id = v_fund.fund_id AND w.waqf_duration_kind = 'PERPETUAL_MUABBAD'
            )
        ) THEN
            RAISE EXCEPTION 'WAQF_PERPETUAL_PRINCIPAL_INVIOLABLE: perpetual 263100 Waqf principal is locked against reversal debit.';
        END IF;
        -- [P1-01]: Reversing a MUZAKKI_INFLOW must not leave cumulative net Amil above 12.5% of remaining net inflows!
        IF v_orig.movement_kind = 'MUZAKKI_INFLOW' THEN
            v_amil_cap := trunc((GREATEST(v_net_inflows - NEW.amount_minor, 0)::NUMERIC * 1250::NUMERIC) / 10000::NUMERIC)::BIGINT;
            IF v_net_amil > v_amil_cap THEN
                RAISE EXCEPTION 'AMIL_MOVEMENT_CAP_EXCEEDED: reversing inflow leaves net Amil (%) above 12.5%% cap (%).', v_net_amil, v_amil_cap;
            END IF;
        END IF;
    ELSE
        IF NEW.movement_kind IN ('SOCIAL_QH_DISBURSEMENT', 'SOCIAL_QH_WRITEOFF')
           AND v_fund.fund_kind <> 'QARDHUL_HASAN_REVOLVING' THEN
            RAISE EXCEPTION 'SOCIAL_QH_POOL_REQUIRED: % requires QARDHUL_HASAN_REVOLVING (262400), got %.', NEW.movement_kind, v_fund.fund_kind;
        END IF;
        IF NEW.movement_kind IN ('ASNAF_DISBURSEMENT', 'AMIL_FEE_DEDUCTION')
           AND v_fund.fund_kind NOT IN ('ZAKAT_TRUST_MUZAKKI', 'ZAKAT_CORPORATE_POOL') THEN
            RAISE EXCEPTION 'ZAKAT_FUND_REQUIRED: % requires Zakat fund (261100/252100), got %.', NEW.movement_kind, v_fund.fund_kind;
        END IF;
        IF NEW.movement_kind = 'AMIL_FEE_DEDUCTION' AND v_fund.fund_kind = 'ZAKAT_CORPORATE_POOL' THEN
            RAISE EXCEPTION 'SHARIA_CORPORATE_ZAKAT_SELF_AMIL_FORBIDDEN: bank cannot deduct Amil fee from its own corporate Zakat (252100).';
        END IF;
        IF v_fund.is_perpetual_principal AND NEW.direction = 'DEBIT' THEN
            RAISE EXCEPTION 'WAQF_PERPETUAL_PRINCIPAL_INVIOLABLE: Tahbis al-Asl forbids debiting perpetual Cash Waqf fund % (263100).', v_fund.fund_code;
        END IF;
        IF NEW.movement_kind = 'MAUQUF_ALAIH_DISBURSEMENT'
           AND v_fund.fund_kind <> 'CASH_WAQF_DISTRIBUTABLE_YIELD' THEN
            RAISE EXCEPTION 'WAQF_YIELD_FUND_REQUIRED: MAUQUF_ALAIH_DISBURSEMENT requires 263200 fund, got %.', v_fund.fund_kind;
        END IF;
        IF NEW.movement_kind = 'DANA_KEBAJIKAN_DISBURSEMENT'
           AND v_fund.fund_kind NOT IN ('DANA_KEBAJIKAN_TAZIR', 'DANA_KEBAJIKAN_TBDSP', 'INFAQ_SADAQAH') THEN
            RAISE EXCEPTION 'DANA_KEBAJIKAN_POOL_REQUIRED: % invalid for fund %.', NEW.movement_kind, v_fund.fund_kind;
        END IF;

        CASE NEW.movement_kind
            WHEN 'MUZAKKI_INFLOW' THEN
                IF NEW.direction <> 'CREDIT' OR v_fund.fund_kind NOT IN ('ZAKAT_TRUST_MUZAKKI', 'ZAKAT_CORPORATE_POOL') THEN
                    RAISE EXCEPTION 'SOCIAL_MOVEMENT_DIRECTION_MISMATCH: MUZAKKI_INFLOW must be CREDIT on Zakat fund.';
                END IF;
            WHEN 'TAZIR_SWEEP_IN' THEN
                IF NEW.direction <> 'CREDIT' OR v_fund.fund_kind <> 'DANA_KEBAJIKAN_TAZIR' THEN
                    RAISE EXCEPTION 'SOCIAL_MOVEMENT_DIRECTION_MISMATCH: TAZIR_SWEEP_IN must be CREDIT on DANA_KEBAJIKAN_TAZIR (262100).';
                END IF;
            WHEN 'TBDSP_PURIFICATION_IN' THEN
                IF NEW.direction <> 'CREDIT' OR v_fund.fund_kind <> 'DANA_KEBAJIKAN_TBDSP' THEN
                    RAISE EXCEPTION 'SOCIAL_MOVEMENT_DIRECTION_MISMATCH: TBDSP_PURIFICATION_IN must be CREDIT on DANA_KEBAJIKAN_TBDSP (262200).';
                END IF;
            WHEN 'INFAQ_INFLOW' THEN
                IF NEW.direction <> 'CREDIT' OR v_fund.fund_kind <> 'INFAQ_SADAQAH' THEN
                    RAISE EXCEPTION 'SOCIAL_MOVEMENT_DIRECTION_MISMATCH: INFAQ_INFLOW must be CREDIT on INFAQ_SADAQAH (262300).';
                END IF;
            WHEN 'WAQF_ENDOWMENT_IN' THEN
                IF NEW.direction <> 'CREDIT' OR v_fund.fund_kind NOT IN ('CASH_WAQF_PERPETUAL', 'CASH_WAQF_TEMPORARY_MUAQQAT') THEN
                    RAISE EXCEPTION 'SOCIAL_MOVEMENT_DIRECTION_MISMATCH: WAQF_ENDOWMENT_IN must be CREDIT on 263100 Waqf fund.';
                END IF;
            WHEN 'WAQF_YIELD_CREDITED' THEN
                IF NEW.direction <> 'CREDIT' OR v_fund.fund_kind <> 'CASH_WAQF_DISTRIBUTABLE_YIELD' THEN
                    RAISE EXCEPTION 'SOCIAL_MOVEMENT_DIRECTION_MISMATCH: WAQF_YIELD_CREDITED must be CREDIT on CASH_WAQF_DISTRIBUTABLE_YIELD (263200).';
                END IF;
            WHEN 'SOCIAL_QH_REPAYMENT' THEN
                IF NEW.direction <> 'CREDIT' OR v_fund.fund_kind <> 'QARDHUL_HASAN_REVOLVING' THEN
                    RAISE EXCEPTION 'SOCIAL_MOVEMENT_DIRECTION_MISMATCH: SOCIAL_QH_REPAYMENT must be CREDIT on QARDHUL_HASAN_REVOLVING (262400).';
                END IF;
            WHEN 'WAQF_MUAQQAT_MATURITY_RETURN' THEN
                IF NEW.direction <> 'DEBIT' OR v_fund.fund_kind <> 'CASH_WAQF_TEMPORARY_MUAQQAT' THEN
                    RAISE EXCEPTION 'SOCIAL_MOVEMENT_DIRECTION_MISMATCH: WAQF_MUAQQAT_MATURITY_RETURN must be DEBIT on CASH_WAQF_TEMPORARY_MUAQQAT.';
                END IF;
                IF NEW.linked_waqf_cert_id IS NULL THEN
                    RAISE EXCEPTION 'WAQF_CERT_REQUIRED: WAQF_MUAQQAT_MATURITY_RETURN requires linked_waqf_cert_id.';
                END IF;
                SELECT * INTO v_cert FROM social_finance.waqf_certificates_and_projects WHERE waqf_cert_id = NEW.linked_waqf_cert_id FOR UPDATE;
                IF NOT FOUND OR v_cert.fund_id <> NEW.fund_id OR v_cert.waqf_duration_kind <> 'TEMPORARY_MUAQQAT' THEN
                    RAISE EXCEPTION 'WAQF_CERT_INVALID: linked certificate must be TEMPORARY_MUAQQAT on same fund.';
                END IF;
                IF NEW.business_date < v_cert.maturity_date THEN
                    RAISE EXCEPTION 'WAQF_NOT_YET_MATURED: cannot return principal before maturity_date (%).', v_cert.maturity_date;
                END IF;
                SELECT COALESCE(SUM(amount_minor), 0) INTO v_cert_ret_sum
                FROM social_finance.fund_movements
                WHERE linked_waqf_cert_id = v_cert.waqf_cert_id AND movement_kind = 'WAQF_MUAQQAT_MATURITY_RETURN';
                IF (v_cert_ret_sum + NEW.amount_minor) > v_cert.principal_minor THEN
                    RAISE EXCEPTION 'WAQF_RETURN_EXCEEDS_PRINCIPAL: returned % + % > principal %.', v_cert_ret_sum, NEW.amount_minor, v_cert.principal_minor;
                END IF;
            WHEN 'ASNAF_DISBURSEMENT', 'AMIL_FEE_DEDUCTION', 'MAUQUF_ALAIH_DISBURSEMENT',
                 'SOCIAL_QH_DISBURSEMENT', 'SOCIAL_QH_WRITEOFF', 'DANA_KEBAJIKAN_DISBURSEMENT' THEN
                IF NEW.direction <> 'DEBIT' THEN
                    RAISE EXCEPTION 'SOCIAL_MOVEMENT_DIRECTION_MISMATCH: % must be DEBIT.', NEW.movement_kind;
                END IF;
            ELSE
                RAISE EXCEPTION 'SOCIAL_MOVEMENT_DIRECTION_MISMATCH: unknown movement_kind %.', NEW.movement_kind;
        END CASE;

        IF NEW.movement_kind = 'AMIL_FEE_DEDUCTION' THEN
            v_amil_cap := trunc((GREATEST(v_net_inflows, 0)::NUMERIC * 1250::NUMERIC) / 10000::NUMERIC)::BIGINT;
            IF (v_net_amil + NEW.amount_minor) > v_amil_cap THEN
                RAISE EXCEPTION 'AMIL_MOVEMENT_CAP_EXCEEDED: net Amil (% + %) exceeds 12.5%% Sharia cap (%) of net inflows (%).',
                    v_net_amil, NEW.amount_minor, v_amil_cap, v_net_inflows;
            END IF;
        END IF;
    END IF;

    IF NEW.direction = 'DEBIT' THEN
        IF NEW.movement_kind <> 'REVERSAL' THEN
            IF NOT platform_ops.fn_trg_verify_approval_ticket(NEW.approval_ticket_id, 'social_finance', 'fund_movements', NEW.recorded_by_staff_id) THEN
                RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: social disbursement/writeoff requires target-bound non-self approved approval_ticket_id.';
            END IF;
        END IF;
        IF v_fund.balance_minor < NEW.amount_minor THEN
            RAISE EXCEPTION 'SOCIAL_FUND_INSUFFICIENT_BALANCE: balance % < debit %.', v_fund.balance_minor, NEW.amount_minor;
        END IF;
        v_new_bal := v_fund.balance_minor - NEW.amount_minor;
    ELSE
        v_new_bal := v_fund.balance_minor + NEW.amount_minor;
    END IF;

    UPDATE social_finance.custodial_funds SET balance_minor = v_new_bal WHERE fund_id = v_fund.fund_id;
    NEW.balance_after_minor := v_new_bal;
    RETURN NEW;
END;
$$;

-- 5.4 `zakat_asnaf_allocations` & immutable `zakat_asnaf_allocation_lines` (`[P1-01, P1-04, P3-02]`)
CREATE OR REPLACE FUNCTION social_finance.fn_guard_zakat_batch()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = social_finance, security_iam, platform_ops, pg_catalog
AS $$
DECLARE
    v_fund     social_finance.custodial_funds%ROWTYPE;
    v_open_sum BIGINT;
BEGIN
    SELECT * INTO v_fund FROM social_finance.custodial_funds WHERE fund_id = NEW.fund_id FOR UPDATE;
    IF v_fund.fund_kind NOT IN ('ZAKAT_TRUST_MUZAKKI', 'ZAKAT_CORPORATE_POOL') THEN
        RAISE EXCEPTION 'ZAKAT_FUND_REQUIRED: 8-Asnaf batch requires Zakat fund, got %.', v_fund.fund_kind;
    END IF;
    IF v_fund.fund_kind = 'ZAKAT_CORPORATE_POOL' AND NEW.amil_cap_bps > 0 THEN
        RAISE EXCEPTION 'SHARIA_CORPORATE_ZAKAT_SELF_AMIL_FORBIDDEN: corporate Zakat (252100) must have amil_cap_bps = 0.';
    END IF;
    IF NEW.status IN ('PLANNED', 'ALLOCATED') THEN
        SELECT COALESCE(SUM(total_distributable_minor), 0) INTO v_open_sum
        FROM social_finance.zakat_asnaf_allocations
        WHERE fund_id = NEW.fund_id
          AND status IN ('PLANNED', 'ALLOCATED')
          AND allocation_batch_id <> NEW.allocation_batch_id;
        IF (v_open_sum + NEW.total_distributable_minor) > v_fund.balance_minor THEN
            RAISE EXCEPTION 'ZAKAT_BATCH_EXCEEDS_FUND_BALANCE: open batches (%) + % > fund balance (%).',
                v_open_sum, NEW.total_distributable_minor, v_fund.balance_minor;
        END IF;
    END IF;
    NEW.jurisdiction_code := v_fund.jurisdiction_code;
    NEW.currency_code     := v_fund.currency_code;
    IF NOT platform_ops.fn_trg_verify_approval_ticket(NEW.approval_ticket_id, 'social_finance', 'zakat_asnaf_allocations', NULL) THEN
        RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: Zakat 8-Asnaf batch requires target-bound approved approval_ticket_id.';
    END IF;
    IF NOT security_iam.fn_staff_has_active_role(NEW.dps_approved_by_staff_id, 'DPS_SC_MEM') THEN
        RAISE EXCEPTION 'DPS_ROLE_REQUIRED: Zakat 8-Asnaf batch requires active DPS_SC_MEM approval.';
    END IF;
    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_zakat_line_no_delete ON social_finance.zakat_asnaf_allocation_lines;
DROP TRIGGER IF EXISTS trg_zakat_line_immutable ON social_finance.zakat_asnaf_allocation_lines;
CREATE TRIGGER trg_zakat_line_immutable
    BEFORE UPDATE OR DELETE ON social_finance.zakat_asnaf_allocation_lines
    FOR EACH ROW EXECUTE FUNCTION social_finance.fn_block_audit_erasure();

REVOKE EXECUTE ON FUNCTION social_finance.fn_allocate_zakat_8asnaf_hamilton(UUID, JSONB) FROM app_core_runtime;

-- 5.5 `impact_scorecards` & deduplicated `reporting.v_social_finance_cibest_impact` (`[P2-04]`)
CREATE UNIQUE INDEX IF NOT EXISTS uq_scorecard_single_wave
    ON social_finance.impact_scorecards (party_id, survey_id, assessment_wave)
    WHERE assessment_wave <> 'FOLLOWUP_ANNUAL';

CREATE OR REPLACE FUNCTION social_finance.fn_sync_scorecard_office()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = social_finance, ref_data, security_iam, extensions, pg_catalog
AS $$
DECLARE v_survey social_finance.impact_surveys%ROWTYPE;
BEGIN
    SELECT o.org_path, o.jurisdiction_code INTO NEW.home_org_path, NEW.jurisdiction_code
    FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN RAISE EXCEPTION 'OFFICE_NOT_FOUND: %', NEW.office_code; END IF;
    SELECT * INTO v_survey FROM social_finance.impact_surveys WHERE survey_id = NEW.survey_id;
    IF NOT FOUND OR NOT v_survey.is_active THEN
        RAISE EXCEPTION 'SURVEY_NOT_ACTIVE: survey % is missing or inactive.', NEW.survey_id;
    END IF;
    IF v_survey.jurisdiction_code <> NEW.jurisdiction_code THEN
        RAISE EXCEPTION 'SURVEY_JURISDICTION_MISMATCH: survey (%) <> office (%).', v_survey.jurisdiction_code, NEW.jurisdiction_code;
    END IF;
    IF NOT (NEW.assessment_date <@ v_survey.valid_period) THEN
        RAISE EXCEPTION 'SURVEY_EXPIRED_OR_FUTURE: assessment_date % outside survey valid_period %.', NEW.assessment_date, v_survey.valid_period;
    END IF;
    IF security_iam.fn_staff_is_self_dealing_party(NEW.enumerator_staff_id, NEW.party_id) THEN
        RAISE EXCEPTION 'SELF_DEALING_CIF_BLOCKED: enumerator % cannot score own/related CIF.', NEW.enumerator_staff_id;
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION social_finance.fn_lock_used_survey_def()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = social_finance, pg_catalog
AS $$
DECLARE v_survey_id UUID;
BEGIN
    IF TG_TABLE_NAME = 'impact_lookup_tables' THEN
        v_survey_id := OLD.survey_id;
    ELSE
        SELECT q.survey_id INTO v_survey_id FROM social_finance.impact_survey_questions q WHERE q.question_id = OLD.question_id;
    END IF;
    IF EXISTS (SELECT 1 FROM social_finance.impact_scorecards sc WHERE sc.survey_id = v_survey_id) THEN
        RAISE EXCEPTION 'SURVEY_DEF_LOCKED: cannot % %.% once impact_scorecards reference this survey.', TG_OP, TG_TABLE_SCHEMA, TG_TABLE_NAME;
    END IF;
    IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_lookup_lock_used ON social_finance.impact_lookup_tables;
CREATE TRIGGER trg_lookup_lock_used
    BEFORE UPDATE OR DELETE ON social_finance.impact_lookup_tables
    FOR EACH ROW EXECUTE FUNCTION social_finance.fn_lock_used_survey_def();

DROP TRIGGER IF EXISTS trg_resp_lock_used ON social_finance.impact_survey_responses;
CREATE TRIGGER trg_resp_lock_used
    BEFORE UPDATE OR DELETE ON social_finance.impact_survey_responses
    FOR EACH ROW EXECUTE FUNCTION social_finance.fn_lock_used_survey_def();

CREATE OR REPLACE VIEW reporting.v_social_finance_cibest_impact
WITH (security_invoker = true) AS
SELECT
    sc.jurisdiction_code,
    sc.office_code,
    sc.survey_id,
    sc.assessment_wave,
    sc.cibest_quadrant,
    COUNT(DISTINCT sc.party_id)::BIGINT                                           AS party_count,
    COUNT(DISTINCT sc.party_id) FILTER (WHERE sc.is_graduated_to_muzakki)::BIGINT AS graduated_to_muzakki_count,
    ROUND(AVG(sc.material_score)::NUMERIC, 2)                                     AS avg_material_score,
    ROUND(AVG(sc.spiritual_score)::NUMERIC, 2)                                    AS avg_spiritual_score,
    ROUND(AVG(sc.poverty_likelihood_bps)::NUMERIC, 0)::INT                        AS avg_poverty_likelihood_bps
FROM social_finance.impact_scorecards sc
GROUP BY sc.jurisdiction_code, sc.office_code, sc.survey_id, sc.assessment_wave, sc.cibest_quadrant;

-- ============================================================================
-- SECTION 6: `bullion` (`[P0-01]`, `[P0-04]`, `[P1-04]`, `[P1-08]`, `[P2-02]`, `[P2-08]`)
-- ============================================================================

DROP TRIGGER IF EXISTS trg_gold_skus_no_delete ON bullion.gold_skus;
CREATE TRIGGER trg_gold_skus_no_delete
    BEFORE DELETE ON bullion.gold_skus
    FOR EACH ROW EXECUTE FUNCTION bullion.fn_block_audit_erasure();

-- [P1-08]: Immutable custody_ring / sku_code / serial_number (closes Ghalq al-Rahn!)
CREATE OR REPLACE FUNCTION bullion.fn_guard_vault_bar()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = bullion, ref_data, security_iam, extensions, pg_catalog
AS $$
DECLARE v_sku bullion.gold_skus%ROWTYPE;
BEGIN
    SELECT o.org_path, o.jurisdiction_code INTO NEW.home_org_path, NEW.jurisdiction_code
    FROM ref_data.offices o WHERE o.office_code = NEW.vault_office_code;
    IF NOT FOUND THEN RAISE EXCEPTION 'OFFICE_NOT_FOUND: %', NEW.vault_office_code; END IF;

    IF NOT (
        security_iam.fn_staff_has_active_role(NEW.custodian_a_staff_id, 'BUL_UNIT')
        OR security_iam.fn_staff_has_active_role(NEW.custodian_b_staff_id, 'BUL_UNIT')
    ) THEN
        RAISE EXCEPTION 'POJK17_BUL_UNIT_REQUIRED: vault bar custody requires an active BUL_UNIT custodian (POJK 17/2024 Pasal 23).';
    END IF;

    SELECT * INTO v_sku FROM bullion.gold_skus WHERE sku_code = NEW.sku_code;
    IF NEW.custody_ring IN ('CUSTOMER_PENITIPAN_OBS_912100', 'BANK_PROPRIETARY_ON_BS_142100')
       AND v_sku.fineness_bps < 9990 THEN
        RAISE EXCEPTION 'POJK17_FINENESS_BELOW_9990: Bullion custody/proprietary ring requires >=99.9%% Au fineness (got % bps; 22K Dinar permitted only in RAHN_PLEDGED_OBS_915100).',
            v_sku.fineness_bps;
    END IF;
    IF NEW.custody_ring = 'RAHN_PLEDGED_OBS_915100' AND NEW.linked_collateral_id IS NULL THEN
        RAISE EXCEPTION 'RAHN_COLLATERAL_LINK_REQUIRED: RAHN_PLEDGED_OBS_915100 bar must reference collateral_assets.';
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF OLD.custody_ring = 'CUSTOMER_PENITIPAN_OBS_912100' AND NEW.custody_ring <> OLD.custody_ring THEN
            RAISE EXCEPTION 'BULLION_RING_COMMINGLING_FORBIDDEN: customer Penitipan Emas (912100) cannot be reclassified/commingled!';
        END IF;
        IF NEW.custody_ring IS DISTINCT FROM OLD.custody_ring
           OR NEW.sku_code IS DISTINCT FROM OLD.sku_code
           OR NEW.serial_number IS DISTINCT FROM OLD.serial_number THEN
            RAISE EXCEPTION 'BULLION_BAR_IMMUTABLE_IDENTITY: custody_ring (incl. Rahn 915100 anti-Ghalq al-Rahn), sku_code, and serial_number are immutable.';
        END IF;
        NEW.version := OLD.version + 1;
        NEW.updated_at := clock_timestamp();
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION bullion.fn_sync_bullion_acct()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = bullion, ref_data, extensions, pg_catalog
AS $$
BEGIN
    SELECT o.org_path, o.jurisdiction_code INTO NEW.home_org_path, NEW.jurisdiction_code
    FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN RAISE EXCEPTION 'OFFICE_NOT_FOUND: %', NEW.office_code; END IF;
    IF TG_OP = 'INSERT' THEN
        NEW.total_fine_weight_mg := 0; -- [P2-02] Force zero opening balance!
        NEW.pledged_weight_mg    := 0;
    ELSIF TG_OP = 'UPDATE' THEN
        NEW.version := OLD.version + 1;
        NEW.updated_at := clock_timestamp();
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION bullion.fn_apply_bullion_movement()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = bullion, security_iam, platform_ops, pg_catalog
AS $$
DECLARE
    v_acct        bullion.custody_accounts%ROWTYPE;
    v_orig        bullion.gold_movements%ROWTYPE;
    v_bar         bullion.vault_inventory_bars%ROWTYPE;
    v_bar_fine_mg BIGINT;
    v_new_total   BIGINT;
    v_new_pledged BIGINT;
BEGIN
    SELECT * INTO v_acct FROM bullion.custody_accounts WHERE bullion_account_id = NEW.bullion_account_id FOR UPDATE;
    IF v_acct.status <> 'ACTIVE' THEN
        RAISE EXCEPTION 'BULLION_ACCOUNT_NOT_ACTIVE: account % is %.', v_acct.account_no, v_acct.status;
    END IF;

    IF NOT security_iam.fn_staff_has_active_role(NEW.recorded_by_staff_id, 'BUL_UNIT') THEN
        RAISE EXCEPTION 'POJK17_BUL_UNIT_REQUIRED: recording bullion movement requires active BUL_UNIT role (POJK 17/2024 Pasal 23).';
    END IF;

    -- Sarf / Taqabudh spot limit FIRST (AAOIFI SS 57: <= T+2 settlement)
    IF NEW.movement_kind IN ('SPOT_PURCHASE_T0', 'SPOT_SALE_T0')
       AND (NEW.settlement_date - NEW.business_date) > 2 THEN
        RAISE EXCEPTION 'SHARIA_SARF_SPOT_T2_EXCEEDED: spot gold settlement lag % days exceeds T+2 limit.',
            (NEW.settlement_date - NEW.business_date);
    END IF;

    -- Zero Riba al-Fadl on gold-for-gold Qardh (142200)
    IF NEW.movement_kind IN ('BULLION_QARDH_DISBURSE', 'BULLION_QARDH_REPAY_EXACT_WEIGHT') THEN
        IF v_acct.account_kind <> 'BULLION_QARDH_FINANCING' THEN
            RAISE EXCEPTION 'BULLION_QARDH_ACCOUNT_REQUIRED: got %.', v_acct.account_kind;
        END IF;
        IF COALESCE(NEW.fiat_settlement_minor, 0) <> 0 THEN
            RAISE EXCEPTION 'SHARIA_GOLD_RIBA_FORBIDDEN: bullion Qardh must settle in exact fine weight only (zero fiat markup).';
        END IF;
    END IF;

    IF NEW.movement_kind IN ('SPOT_PURCHASE_T0', 'SPOT_SALE_T0') THEN
        IF v_acct.account_kind <> 'BULLION_TRADING_SPOT' THEN
            RAISE EXCEPTION 'BULLION_SPOT_ACCOUNT_REQUIRED: spot trade requires BULLION_TRADING_SPOT account, got %.', v_acct.account_kind;
        END IF;
        IF NEW.fiat_currency_code IS NULL OR NEW.fiat_currency_code IN ('GOLD_G', 'XAU')
           OR COALESCE(NEW.spot_price_per_gram_minor, 0) <= 0
           OR COALESCE(NEW.fiat_settlement_minor, 0) <= 0 THEN
            RAISE EXCEPTION 'SHARIA_SPOT_FIAT_CURRENCY_REQUIRED: spot trade requires non-gold fiat currency, positive spot price, and positive fiat settlement.';
        END IF;
    END IF;

    v_new_total   := v_acct.total_fine_weight_mg;
    v_new_pledged := v_acct.pledged_weight_mg;

    IF NEW.movement_kind = 'REVERSAL' THEN
        IF NOT platform_ops.fn_trg_verify_approval_ticket(NEW.approval_ticket_id, 'bullion', 'gold_movements', NEW.recorded_by_staff_id) THEN
            RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: bullion REVERSAL requires target-bound non-self approved approval_ticket_id.';
        END IF;
        SELECT * INTO v_orig FROM bullion.gold_movements WHERE movement_id = NEW.reverses_movement_id;
        IF NOT FOUND THEN RAISE EXCEPTION 'REVERSAL_ORIGINAL_NOT_FOUND: %', NEW.reverses_movement_id; END IF;
        IF v_orig.movement_kind = 'REVERSAL'
           OR v_orig.bullion_account_id <> NEW.bullion_account_id
           OR v_orig.fine_weight_mg <> NEW.fine_weight_mg
           OR v_orig.direction = NEW.direction THEN
            RAISE EXCEPTION 'REVERSAL_MIRROR_MISMATCH: reversal must mirror original non-reversal movement on same account/weight with opposite direction.';
        END IF;

        IF v_orig.movement_kind = 'RAHN_PLEDGE_LOCK' THEN
            IF v_new_pledged < NEW.fine_weight_mg THEN RAISE EXCEPTION 'BULLION_EXCESS_UNLOCK: pledged % < reversal %.', v_new_pledged, NEW.fine_weight_mg; END IF;
            v_new_pledged := v_new_pledged - NEW.fine_weight_mg;
        ELSIF v_orig.movement_kind = 'RAHN_RELEASE_UNLOCK' THEN
            IF (v_new_total - v_new_pledged) < NEW.fine_weight_mg THEN RAISE EXCEPTION 'BULLION_INSUFFICIENT_AVAILABLE_WEIGHT'; END IF;
            v_new_pledged := v_new_pledged + NEW.fine_weight_mg;
        ELSIF v_acct.account_kind = 'BULLION_QARDH_FINANCING' THEN
            -- [P0-01]: Mirror Asset sign math on 142200 loan principal
            IF v_orig.movement_kind = 'BULLION_QARDH_DISBURSE' THEN
                IF v_new_total < NEW.fine_weight_mg THEN RAISE EXCEPTION 'BULLION_QARDH_OVERPAYMENT: outstanding % < reversal %.', v_new_total, NEW.fine_weight_mg; END IF;
                v_new_total := v_new_total - NEW.fine_weight_mg;
            ELSE
                v_new_total := v_new_total + NEW.fine_weight_mg;
            END IF;
        ELSE
            IF v_orig.bar_id IS NOT NULL AND v_acct.account_kind = 'PENITIPAN_ALLOCATED_OBS' THEN
                SELECT * INTO v_bar FROM bullion.vault_inventory_bars WHERE bar_id = v_orig.bar_id FOR UPDATE;
                IF v_orig.movement_kind = 'PHYSICAL_DEPOSIT_CUSTODY' THEN
                    UPDATE bullion.vault_inventory_bars SET status = 'IN_VAULT' WHERE bar_id = v_bar.bar_id;
                ELSIF v_orig.movement_kind = 'PHYSICAL_WITHDRAWAL_CUSTODY' THEN
                    UPDATE bullion.vault_inventory_bars SET status = 'ALLOCATED_CUSTODY', released_on = NULL WHERE bar_id = v_bar.bar_id;
                END IF;
            END IF;
            IF NEW.direction = 'CREDIT' THEN
                v_new_total := v_new_total + NEW.fine_weight_mg;
            ELSE
                IF (v_new_total - v_new_pledged) < NEW.fine_weight_mg THEN RAISE EXCEPTION 'BULLION_INSUFFICIENT_WEIGHT: available % < reversal %.', (v_new_total - v_new_pledged), NEW.fine_weight_mg; END IF;
                v_new_total := v_new_total - NEW.fine_weight_mg;
            END IF;
        END IF;
    ELSE
        -- Strict `movement_kind` <-> `direction` matrix
        CASE NEW.movement_kind
            WHEN 'PHYSICAL_DEPOSIT_CUSTODY', 'SPOT_PURCHASE_T0', 'BULLION_QARDH_REPAY_EXACT_WEIGHT', 'RAHN_RELEASE_UNLOCK' THEN
                IF NEW.direction <> 'CREDIT' THEN RAISE EXCEPTION 'BULLION_MOVEMENT_DIRECTION_MISMATCH: % must be CREDIT.', NEW.movement_kind; END IF;
            WHEN 'PHYSICAL_WITHDRAWAL_CUSTODY', 'SPOT_SALE_T0', 'BULLION_QARDH_DISBURSE', 'RAHN_PLEDGE_LOCK' THEN
                IF NEW.direction <> 'DEBIT' THEN RAISE EXCEPTION 'BULLION_MOVEMENT_DIRECTION_MISMATCH: % must be DEBIT.', NEW.movement_kind; END IF;
            ELSE
                RAISE EXCEPTION 'BULLION_MOVEMENT_DIRECTION_MISMATCH: unknown movement_kind %.', NEW.movement_kind;
        END CASE;

        IF NEW.movement_kind IN ('PHYSICAL_DEPOSIT_CUSTODY', 'PHYSICAL_WITHDRAWAL_CUSTODY') THEN
            IF v_acct.account_kind NOT IN ('PENITIPAN_ALLOCATED_OBS', 'TABUNGAN_EMAS_ALLOCATED_OBS') THEN
                RAISE EXCEPTION 'BULLION_CUSTODY_ACCOUNT_REQUIRED: % forbidden on %.', NEW.movement_kind, v_acct.account_kind;
            END IF;
            -- [P0-04]: Mandatory 1:1 physical bar lock & exact fine weight proof for PENITIPAN_ALLOCATED_OBS!
            IF v_acct.account_kind = 'PENITIPAN_ALLOCATED_OBS' THEN
                IF NEW.bar_id IS NULL THEN
                    RAISE EXCEPTION 'BULLION_BAR_ID_REQUIRED: PENITIPAN_ALLOCATED_OBS requires physical bar_id for 1:1 POJK 17/2024 custody.';
                END IF;
                SELECT b.* INTO v_bar FROM bullion.vault_inventory_bars b WHERE b.bar_id = NEW.bar_id FOR UPDATE;
                SELECT s.fine_gold_weight_mg INTO v_bar_fine_mg FROM bullion.gold_skus s WHERE s.sku_code = v_bar.sku_code;
                IF NOT FOUND OR v_bar.owner_party_id IS DISTINCT FROM v_acct.party_id
                   OR v_bar.custody_ring <> 'CUSTOMER_PENITIPAN_OBS_912100'
                   OR v_bar_fine_mg <> NEW.fine_weight_mg THEN
                    RAISE EXCEPTION 'BULLION_BAR_WEIGHT_OR_OWNER_MISMATCH: bar must belong to account owner in 912100 ring with exact fine weight % mg (got %).',
                        v_bar_fine_mg, NEW.fine_weight_mg;
                END IF;
                IF NEW.movement_kind = 'PHYSICAL_DEPOSIT_CUSTODY' THEN
                    IF v_bar.status <> 'IN_VAULT' THEN
                        RAISE EXCEPTION 'BULLION_BAR_ALREADY_ALLOCATED: bar % is in status % (expected IN_VAULT).', v_bar.serial_number, v_bar.status;
                    END IF;
                    UPDATE bullion.vault_inventory_bars SET status = 'ALLOCATED_CUSTODY' WHERE bar_id = v_bar.bar_id;
                ELSE
                    IF v_bar.status <> 'ALLOCATED_CUSTODY' THEN
                        RAISE EXCEPTION 'BULLION_BAR_NOT_ALLOCATED: bar % is in status % (expected ALLOCATED_CUSTODY).', v_bar.serial_number, v_bar.status;
                    END IF;
                END IF;
            END IF;
        END IF;

        IF NEW.movement_kind = 'RAHN_PLEDGE_LOCK' THEN
            IF v_acct.account_kind = 'PENITIPAN_ALLOCATED_OBS' THEN
                RAISE EXCEPTION 'BULLION_PENITIPAN_NON_REHYPOTHECATABLE: Penitipan Emas (912100) cannot be pledged (POJK 17/2024 Pasal 17).';
            END IF;
            IF v_acct.account_kind <> 'TABUNGAN_EMAS_ALLOCATED_OBS' THEN
                RAISE EXCEPTION 'BULLION_RAHN_LOCK_ACCOUNT_INVALID: RAHN_PLEDGE_LOCK only permitted on TABUNGAN_EMAS_ALLOCATED_OBS (got %).', v_acct.account_kind;
            END IF;
            IF NOT platform_ops.fn_trg_verify_approval_ticket(NEW.approval_ticket_id, 'bullion', 'gold_movements', NEW.recorded_by_staff_id) THEN
                RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: RAHN_PLEDGE_LOCK requires target-bound non-self approved approval_ticket_id.';
            END IF;
            IF (v_new_total - v_new_pledged) < NEW.fine_weight_mg THEN RAISE EXCEPTION 'BULLION_INSUFFICIENT_AVAILABLE_WEIGHT'; END IF;
            v_new_pledged := v_new_pledged + NEW.fine_weight_mg;
        ELSIF NEW.movement_kind = 'RAHN_RELEASE_UNLOCK' THEN
            IF v_acct.account_kind <> 'TABUNGAN_EMAS_ALLOCATED_OBS' THEN
                RAISE EXCEPTION 'BULLION_RAHN_LOCK_ACCOUNT_INVALID: RAHN_RELEASE_UNLOCK only permitted on TABUNGAN_EMAS_ALLOCATED_OBS.';
            END IF;
            IF NOT platform_ops.fn_trg_verify_approval_ticket(NEW.approval_ticket_id, 'bullion', 'gold_movements', NEW.recorded_by_staff_id) THEN
                RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: RAHN_RELEASE_UNLOCK requires target-bound non-self approved approval_ticket_id.';
            END IF;
            IF v_new_pledged < NEW.fine_weight_mg THEN RAISE EXCEPTION 'BULLION_EXCESS_UNLOCK'; END IF;
            v_new_pledged := v_new_pledged - NEW.fine_weight_mg;
        ELSIF NEW.movement_kind = 'PHYSICAL_WITHDRAWAL_CUSTODY' THEN
            IF NOT platform_ops.fn_trg_verify_approval_ticket(NEW.approval_ticket_id, 'bullion', 'gold_movements', NEW.recorded_by_staff_id) THEN
                RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: PHYSICAL_WITHDRAWAL_CUSTODY requires target-bound non-self approved approval_ticket_id.';
            END IF;
            IF (v_new_total - v_new_pledged) < NEW.fine_weight_mg THEN
                RAISE EXCEPTION 'BULLION_INSUFFICIENT_WEIGHT: available % mg < debit % mg.', (v_new_total - v_new_pledged), NEW.fine_weight_mg;
            END IF;
            v_new_total := v_new_total - NEW.fine_weight_mg;
            IF v_acct.account_kind = 'PENITIPAN_ALLOCATED_OBS' THEN
                UPDATE bullion.vault_inventory_bars SET status = 'RELEASED_DELIVERED', released_on = NEW.business_date WHERE bar_id = NEW.bar_id;
            END IF;
        ELSIF NEW.movement_kind = 'BULLION_QARDH_DISBURSE' THEN
            -- [P0-01]: Asset 142200 principal INCREASES on disbursement (DEBIT)!
            IF NOT platform_ops.fn_trg_verify_approval_ticket(NEW.approval_ticket_id, 'bullion', 'gold_movements', NEW.recorded_by_staff_id) THEN
                RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: BULLION_QARDH_DISBURSE requires target-bound non-self approved approval_ticket_id.';
            END IF;
            v_new_total := v_new_total + NEW.fine_weight_mg;
        ELSIF NEW.movement_kind = 'BULLION_QARDH_REPAY_EXACT_WEIGHT' THEN
            -- [P0-01]: Asset 142200 principal DECREASES on repayment (CREDIT)!
            IF v_new_total < NEW.fine_weight_mg THEN
                RAISE EXCEPTION 'BULLION_QARDH_OVERPAYMENT: outstanding % mg < repayment % mg.', v_new_total, NEW.fine_weight_mg;
            END IF;
            v_new_total := v_new_total - NEW.fine_weight_mg;
        ELSIF NEW.direction = 'CREDIT' THEN
            v_new_total := v_new_total + NEW.fine_weight_mg;
        ELSE
            IF (v_new_total - v_new_pledged) < NEW.fine_weight_mg THEN
                RAISE EXCEPTION 'BULLION_INSUFFICIENT_WEIGHT: available % mg < debit % mg.', (v_new_total - v_new_pledged), NEW.fine_weight_mg;
            END IF;
            v_new_total := v_new_total - NEW.fine_weight_mg;
        END IF;
    END IF;

    UPDATE bullion.custody_accounts
    SET total_fine_weight_mg = v_new_total,
        pledged_weight_mg    = v_new_pledged
    WHERE bullion_account_id = v_acct.bullion_account_id;
    NEW.balance_after_mg := v_new_total;
    RETURN NEW;
END;
$$;

-- [P0-04]: Anti-spoofing daily 1:1 physical-to-ledger reconciliation proof
CREATE OR REPLACE FUNCTION bullion.fn_sync_recon_office()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = bullion, ref_data, security_iam, extensions, pg_catalog
AS $$
DECLARE
    v_actual_vault_mg  BIGINT;
    v_actual_ledger_mg BIGINT;
BEGIN
    SELECT o.org_path, o.jurisdiction_code INTO NEW.home_org_path, NEW.jurisdiction_code
    FROM ref_data.offices o WHERE o.office_code = NEW.vault_office_code;
    IF NOT FOUND THEN RAISE EXCEPTION 'OFFICE_NOT_FOUND: %', NEW.vault_office_code; END IF;

    IF NOT (
        security_iam.fn_staff_has_active_role(NEW.verified_by_custodian_a, 'BUL_UNIT')
        OR security_iam.fn_staff_has_active_role(NEW.verified_by_custodian_b, 'BUL_UNIT')
    ) THEN
        RAISE EXCEPTION 'POJK17_BUL_UNIT_REQUIRED: bullion reconciliation sign-off requires an active BUL_UNIT custodian.';
    END IF;

    SELECT COALESCE(SUM(s.fine_gold_weight_mg), 0)::BIGINT INTO v_actual_vault_mg
    FROM bullion.vault_inventory_bars b
    JOIN bullion.gold_skus s ON s.sku_code = b.sku_code
    WHERE b.vault_office_code = NEW.vault_office_code
      AND b.custody_ring = NEW.custody_ring
      AND b.status IN ('IN_VAULT', 'ALLOCATED_CUSTODY', 'PLEDGED_RAHN');

    IF NEW.physical_vault_fine_mg <> v_actual_vault_mg THEN
        RAISE EXCEPTION 'BULLION_RECON_MANUAL_MISMATCH: reported vault % mg <> actual physical vault bars % mg.',
            NEW.physical_vault_fine_mg, v_actual_vault_mg;
    END IF;

    IF NEW.custody_ring = 'CUSTOMER_PENITIPAN_OBS_912100' THEN
        SELECT COALESCE(SUM(ca.total_fine_weight_mg), 0)::BIGINT INTO v_actual_ledger_mg
        FROM bullion.custody_accounts ca
        WHERE ca.jurisdiction_code = NEW.jurisdiction_code
          AND ca.account_kind = 'PENITIPAN_ALLOCATED_OBS'
          AND ca.status <> 'CLOSED';
        IF NEW.ledger_liability_fine_mg <> v_actual_ledger_mg THEN
            RAISE EXCEPTION 'BULLION_RECON_MANUAL_MISMATCH: reported 912100 liability % mg <> actual ledger % mg.',
                NEW.ledger_liability_fine_mg, v_actual_ledger_mg;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

-- ============================================================================
-- SECTION 7: `party` & `platform_ops`
--            (`[P0-03]`, `[P1-05]`, `[P1-06]`, `[P1-07]`, `[P2-05]`, `[P2-06]`, `[P2-08]`)
-- ============================================================================

-- 7.1 `[P0-03]` Family PII Vault (`UU PDP 27/2022`) + Redact `MOTHER` + Drop Unsalted SHA-256 & DoB
CREATE TABLE IF NOT EXISTS party.party_family_pii_vault (
    family_member_id      UUID PRIMARY KEY REFERENCES party.party_family_members(family_member_id) ON DELETE RESTRICT,
    legal_full_name_plain TEXT NOT NULL,
    date_of_birth         DATE,
    national_id_salted    TEXT,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

ALTER TABLE party.party_family_pii_vault ENABLE ROW LEVEL SECURITY;
ALTER TABLE party.party_family_pii_vault FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS backend_full_access ON party.party_family_pii_vault;
CREATE POLICY backend_full_access ON party.party_family_pii_vault FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);
REVOKE ALL ON party.party_family_pii_vault FROM PUBLIC, anon, authenticated, app_core_runtime;
GRANT ALL ON party.party_family_pii_vault TO postgres, service_role;

ALTER TABLE party.party_family_members
    DROP COLUMN IF EXISTS date_of_birth,
    DROP COLUMN IF EXISTS national_id_sha256;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conname = 'chk_family_mother_redacted'
          AND conrelid = 'party.party_family_members'::regclass
    ) THEN
        ALTER TABLE party.party_family_members
            ADD CONSTRAINT chk_family_mother_redacted
            CHECK (relationship_kind <> 'MOTHER' OR full_name = '[REDACTED_IN_PII_VAULT]');
    END IF;
END;
$$;

DROP TRIGGER IF EXISTS trg_family_no_delete ON party.party_family_members;
CREATE TRIGGER trg_family_no_delete
    BEFORE DELETE ON party.party_family_members
    FOR EACH ROW EXECUTE FUNCTION party.fn_block_audit_erasure();

-- 7.2 `[P1-05]` Sibling-account `DENY OFFICE` patch on `party.parties`, `verify_party_mother_maiden_name`, & `party_relationships`
DROP POLICY IF EXISTS r_party_explicit_deny_office ON party.parties;
CREATE POLICY r_party_explicit_deny_office ON party.parties
AS RESTRICTIVE FOR ALL TO app_core_runtime
USING (NOT (SELECT security_iam.fn_actor_denied_office(party.parties.home_office_code)));

CREATE OR REPLACE FUNCTION party.verify_party_mother_maiden_name(
    p_party_id   UUID,
    p_candidate  TEXT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = party, security_iam, ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_hash    TEXT;
    v_match   BOOLEAN := FALSE;
    v_actor   UUID := security_iam.current_actor_id();
    v_role    TEXT := security_iam.current_active_role();
    v_visible BOOLEAN := FALSE;
BEGIN
    SELECT EXISTS (
        SELECT 1
        FROM party.parties p
        WHERE p.party_id = p_party_id
          AND security_iam.fn_current_actor_is_active()
          AND NOT security_iam.fn_actor_denied_office(p.home_office_code)
          AND EXISTS (
              SELECT 1
              FROM security_iam.user_role_assignments ura
              JOIN security_iam.roles r ON r.role_code = ura.role_code
              JOIN ref_data.offices ou  ON ou.office_code = ura.scoped_office_code
              WHERE ura.user_id = v_actor
                AND ura.role_code = v_role
                AND ura.status = 'ACTIVE'
                AND now() <@ ura.valid_period
                AND (
                    r.default_scope = 'INSTITUTION_WIDE'
                    OR (r.default_scope = 'SUBTREE'      AND p.home_org_path <@ ou.org_path)
                    OR (r.default_scope = 'EXACT_OFFICE' AND p.home_org_path =  ou.org_path)
                )
          )
    ) INTO v_visible;

    IF NOT v_visible THEN RETURN FALSE; END IF;

    SELECT mother_maiden_salted INTO v_hash FROM party.party_pii_vault WHERE party_id = p_party_id;
    IF v_hash IS NOT NULL THEN
        v_match := (extensions.crypt(upper(trim(p_candidate)), v_hash) = v_hash);
    END IF;

    INSERT INTO party.party_pii_access_audit (actor_uid, active_role, target_party, action_type, match_result)
    VALUES (v_actor, v_role, p_party_id, 'VERIFY_MOTHER_MAIDEN_NAME', v_match);
    RETURN v_match;
END;
$$;

CREATE OR REPLACE FUNCTION party.fn_party_relationship_denied(
    p_from_party_id UUID,
    p_to_party_id   UUID
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = party, security_iam, pg_catalog
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM party.parties p
        WHERE p.party_id IN (p_from_party_id, p_to_party_id)
          AND security_iam.fn_actor_denied_office(p.home_office_code)
    );
$$;

REVOKE ALL ON FUNCTION party.fn_party_relationship_denied(UUID, UUID) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION party.fn_party_relationship_denied(UUID, UUID) TO app_core_runtime, service_role, postgres;

DROP POLICY IF EXISTS r_prel_deny_office ON party.party_relationships;
CREATE POLICY r_prel_deny_office ON party.party_relationships
AS RESTRICTIVE FOR ALL TO app_core_runtime
USING (NOT (SELECT party.fn_party_relationship_denied(party.party_relationships.from_party_id, party.party_relationships.to_party_id)));

-- 7.3 `[P1-07, P2-08]` `party.client_groups` `-` vs `_` collision ban + ancestor `FOR UPDATE` + delete lock
CREATE UNIQUE INDEX IF NOT EXISTS uq_client_groups_norm_code
    ON party.client_groups (replace(group_code, '-', '_'));
CREATE UNIQUE INDEX IF NOT EXISTS uq_client_groups_path
    ON party.client_groups (group_path);

CREATE OR REPLACE FUNCTION party.fn_sync_client_group_path()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = party, ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_label  TEXT;
    v_parent party.client_groups%ROWTYPE;
    v_cur_id UUID;
    v_depth  INT := 0;
BEGIN
    IF TG_OP = 'UPDATE' AND NEW.group_code IS DISTINCT FROM OLD.group_code THEN
        RAISE EXCEPTION 'GROUP_CODE_IMMUTABLE: client_groups.group_code cannot be changed after creation.';
    END IF;

    SELECT o.org_path, o.jurisdiction_code INTO NEW.home_org_path, NEW.jurisdiction_code
    FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', NEW.office_code; END IF;

    v_label := replace(NEW.group_code, '-', '_');
    IF NEW.parent_group_id IS NULL THEN
        NEW.group_path := v_label::extensions.ltree;
    ELSE
        SELECT * INTO v_parent FROM party.client_groups WHERE group_id = NEW.parent_group_id FOR UPDATE;
        IF NOT FOUND THEN RAISE EXCEPTION 'PARENT_GROUP_NOT_FOUND: %', NEW.parent_group_id; END IF;
        IF v_parent.jurisdiction_code <> NEW.jurisdiction_code THEN
            RAISE EXCEPTION 'GROUP_JURISDICTION_MISMATCH: child (%) <> parent (%).', NEW.jurisdiction_code, v_parent.jurisdiction_code;
        END IF;
        IF v_parent.group_level >= NEW.group_level THEN
            RAISE EXCEPTION 'GROUP_LEVEL_INVALID: child level % must exceed parent level %.', NEW.group_level, v_parent.group_level;
        END IF;
        IF TG_OP = 'UPDATE' AND (v_parent.group_path <@ OLD.group_path) THEN
            RAISE EXCEPTION 'GROUP_CYCLE_FORBIDDEN: cannot reparent group % under its own descendant.', NEW.group_code;
        END IF;

        -- Lock ancestor chain FOR UPDATE to block concurrent 2-node cycles
        v_cur_id := v_parent.parent_group_id;
        WHILE v_cur_id IS NOT NULL LOOP
            v_depth := v_depth + 1;
            IF v_depth > 5 OR (TG_OP = 'UPDATE' AND v_cur_id = NEW.group_id) THEN
                RAISE EXCEPTION 'GROUP_CYCLE_FORBIDDEN: cycle or depth > 5 detected while locking ancestors.';
            END IF;
            SELECT parent_group_id INTO v_cur_id FROM party.client_groups WHERE group_id = v_cur_id FOR UPDATE;
        END LOOP;

        NEW.group_path := v_parent.group_path || v_label::extensions.ltree;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        NEW.version    := OLD.version + 1;
        NEW.updated_at := clock_timestamp();
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_cgm_no_delete ON party.client_group_memberships;
CREATE TRIGGER trg_cgm_no_delete
    BEFORE DELETE ON party.client_group_memberships
    FOR EACH ROW EXECUTE FUNCTION party.fn_block_audit_erasure();

-- 7.4 `[P1-06]` `platform_ops.webhook_subscriptions` SSRF/secret/RLS/delete lock
ALTER TABLE platform_ops.webhook_subscriptions DROP CONSTRAINT IF EXISTS webhook_subscriptions_target_url_check;
ALTER TABLE platform_ops.webhook_subscriptions DROP CONSTRAINT IF EXISTS chk_webhook_url_safe;
ALTER TABLE platform_ops.webhook_subscriptions
    ADD CONSTRAINT chk_webhook_url_safe CHECK (
        target_url ~ '^https://'
        AND target_url !~ '^https://[^/]*@'
        AND target_url !~ '\?'
        AND target_url !~* '^https://(localhost|127\.|10\.|169\.254\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[01])\.|\[::1\])'
        AND target_url !~* '^https://[^/]*\.(local|internal)(:|/|$)'
    );

ALTER TABLE platform_ops.webhook_subscriptions DROP CONSTRAINT IF EXISTS chk_webhook_no_secret_keys;
ALTER TABLE platform_ops.webhook_subscriptions
    ADD CONSTRAINT chk_webhook_no_secret_keys CHECK (
        jsonb_typeof(headers_metadata_json) = 'object'
        AND NOT jsonb_path_exists(
            headers_metadata_json,
            'strict $.** ? (@.type() == "object").keyvalue() ? (@.key like_regex "(?i)(secret|token|password|api[_-]?key|authorization|bearer|private[_-]?key|cookie|set-cookie|x-auth|hmac|signature|credential|passphrase|client_id|jwt)")'
        )
        AND NOT jsonb_path_exists(
            headers_metadata_json,
            'strict $.** ? (@.type() == "string" && @ like_regex "(?i)(bearer[[:space:]]+|basic[[:space:]]+|sk[_-](live|test)|eyJ[A-Za-z0-9_-]+\\.)")'
        )
    );

DROP POLICY IF EXISTS p_webhook_jurisdiction ON platform_ops.webhook_subscriptions;
CREATE POLICY p_webhook_jurisdiction ON platform_ops.webhook_subscriptions
AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (
    SELECT 1 FROM security_iam.user_role_assignments ura
    JOIN security_iam.roles r ON r.role_code = ura.role_code
    WHERE ura.user_id = (SELECT security_iam.current_actor_id())
      AND ura.role_code = (SELECT security_iam.current_active_role())
      AND ura.status = 'ACTIVE' AND now() <@ ura.valid_period
      AND r.default_scope = 'INSTITUTION_WIDE'
));

DROP TRIGGER IF EXISTS trg_webhook_no_delete ON platform_ops.webhook_subscriptions;
CREATE TRIGGER trg_webhook_no_delete
    BEFORE DELETE ON platform_ops.webhook_subscriptions
    FOR EACH ROW EXECUTE FUNCTION platform_ops.fn_block_audit_erasure();

-- 7.5 `[P2-05]` `platform_ops.user_notifications` full immutability + delete lock
CREATE OR REPLACE FUNCTION platform_ops.fn_sync_notif_office()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = platform_ops, ref_data, security_iam, extensions, pg_catalog
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NOT security_iam.fn_trg_verify_user_staff_pair(NEW.recipient_user_id, NEW.recipient_staff_id) THEN
            RAISE EXCEPTION 'NOTIFICATION_USER_STAFF_MISMATCH: user_id % does not belong to staff_id %.', NEW.recipient_user_id, NEW.recipient_staff_id;
        END IF;
        SELECT o.org_path INTO NEW.home_org_path FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
        IF NOT FOUND THEN RAISE EXCEPTION 'OFFICE_NOT_FOUND: %', NEW.office_code; END IF;
    ELSIF TG_OP = 'UPDATE' THEN
        IF NEW.recipient_user_id  IS DISTINCT FROM OLD.recipient_user_id
           OR NEW.recipient_staff_id IS DISTINCT FROM OLD.recipient_staff_id
           OR NEW.office_code        IS DISTINCT FROM OLD.office_code
           OR NEW.home_org_path      IS DISTINCT FROM OLD.home_org_path
           OR NEW.severity           IS DISTINCT FROM OLD.severity
           OR NEW.category           IS DISTINCT FROM OLD.category
           OR NEW.entity_domain      IS DISTINCT FROM OLD.entity_domain
           OR NEW.entity_id          IS DISTINCT FROM OLD.entity_id
           OR NEW.title              IS DISTINCT FROM OLD.title
           OR NEW.message_body       IS DISTINCT FROM OLD.message_body
           OR NEW.created_at         IS DISTINCT FROM OLD.created_at
           OR NEW.expires_at         IS DISTINCT FROM OLD.expires_at THEN
            RAISE EXCEPTION 'NOTIFICATION_CONTENT_IMMUTABLE: only is_read and read_at may be updated.';
        END IF;
        IF NEW.is_read = TRUE AND NEW.read_at IS NULL THEN
            NEW.read_at := clock_timestamp();
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_notif_no_delete ON platform_ops.user_notifications;
CREATE TRIGGER trg_notif_no_delete
    BEFORE DELETE ON platform_ops.user_notifications
    FOR EACH ROW EXECUTE FUNCTION platform_ops.fn_block_audit_erasure();

-- 7.6 `[P2-06]` `bulk_import_jobs` array/terminal conservation + `entity_notes` office parity (zero FK platform_ops -> party!)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'chk_import_errors_array' AND conrelid = 'platform_ops.bulk_import_jobs'::regclass) THEN
        ALTER TABLE platform_ops.bulk_import_jobs ADD CONSTRAINT chk_import_errors_array CHECK (jsonb_typeof(row_errors_json) = 'array');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'chk_import_terminal_counts' AND conrelid = 'platform_ops.bulk_import_jobs'::regclass) THEN
        ALTER TABLE platform_ops.bulk_import_jobs ADD CONSTRAINT chk_import_terminal_counts CHECK (
            (status NOT IN ('COMPLETED', 'COMPLETED_WITH_ERRORS') OR success_rows + failed_rows = total_rows)
            AND (status <> 'COMPLETED' OR failed_rows = 0)
        );
    END IF;
END;
$$;

CREATE OR REPLACE FUNCTION party.fn_trg_verify_party_or_group_office(
    p_entity_domain TEXT,
    p_entity_id     UUID,
    p_office_code   TEXT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = party, pg_catalog
AS $$
BEGIN
    IF pg_catalog.pg_trigger_depth() = 0 THEN
        RAISE EXCEPTION 'DIRECT_CALL_FORBIDDEN: fn_trg_verify_party_or_group_office is trigger-only.'
            USING ERRCODE = 'insufficient_privilege';
    END IF;
    IF p_entity_domain = 'PARTY' THEN
        RETURN EXISTS (SELECT 1 FROM party.parties p WHERE p.party_id = p_entity_id AND p.home_office_code = p_office_code);
    ELSIF p_entity_domain = 'CLIENT_GROUP' THEN
        RETURN EXISTS (SELECT 1 FROM party.client_groups g WHERE g.group_id = p_entity_id AND g.office_code = p_office_code);
    END IF;
    RETURN TRUE;
END;
$$;

REVOKE ALL ON FUNCTION party.fn_trg_verify_party_or_group_office(TEXT, UUID, TEXT) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION party.fn_trg_verify_party_or_group_office(TEXT, UUID, TEXT) TO app_core_runtime, service_role, postgres;

CREATE OR REPLACE FUNCTION platform_ops.fn_sync_note_office()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = platform_ops, ref_data, party, extensions, pg_catalog
AS $$
BEGIN
    SELECT o.org_path INTO NEW.home_org_path FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN RAISE EXCEPTION 'OFFICE_NOT_FOUND: %', NEW.office_code; END IF;
    IF NEW.entity_domain IN ('PARTY', 'CLIENT_GROUP')
       AND NOT party.fn_trg_verify_party_or_group_office(NEW.entity_domain, NEW.entity_id, NEW.office_code) THEN
        RAISE EXCEPTION 'NOTE_ENTITY_OFFICE_MISMATCH: % % does not belong to office %.', NEW.entity_domain, NEW.entity_id, NEW.office_code;
    END IF;
    RETURN NEW;
END;
$$;

-- ============================================================================
-- SECTION 8: `[P3-01]` 16 PERFORMANCE/RLS INDEXES & `[P3-02]` TABLE COMMENTS
-- ============================================================================

CREATE INDEX IF NOT EXISTS idx_client_groups_parent      ON party.client_groups (parent_group_id);
CREATE INDEX IF NOT EXISTS idx_party_family_party        ON party.party_family_members (party_id);
CREATE INDEX IF NOT EXISTS idx_cgm_party                 ON party.client_group_memberships (party_id);
CREATE INDEX IF NOT EXISTS idx_sh_acct_party             ON treasury.shareholder_accounts (party_id);
CREATE INDEX IF NOT EXISTS idx_sh_charges_acct           ON treasury.shareholder_charges (share_account_id);
CREATE INDEX IF NOT EXISTS idx_sh_chg_settle_chg         ON treasury.shareholder_charge_settlements (charge_id);
CREATE INDEX IF NOT EXISTS idx_sh_chg_settle_txn         ON treasury.shareholder_charge_settlements (share_txn_id);
CREATE INDEX IF NOT EXISTS idx_div_payout_sh_acct        ON treasury.dividend_payout_items (share_account_id);
CREATE INDEX IF NOT EXISTS idx_div_decl_class_status     ON treasury.dividend_declarations (unit_class_id, status);
CREATE INDEX IF NOT EXISTS idx_sukuk_linked_contract     ON treasury.sukuk_and_pool_transfers (linked_contract_id);
CREATE INDEX IF NOT EXISTS idx_zakat_alloc_fund          ON social_finance.zakat_asnaf_allocations (fund_id);
CREATE INDEX IF NOT EXISTS idx_waqf_cert_fund_status     ON social_finance.waqf_certificates_and_projects (fund_id, status);
CREATE INDEX IF NOT EXISTS idx_gold_mvmt_acct_date       ON bullion.gold_movements (bullion_account_id, business_date);
CREATE INDEX IF NOT EXISTS idx_gold_mvmt_bar             ON bullion.gold_movements (bar_id) WHERE bar_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_bullion_acct_party        ON bullion.custody_accounts (party_id);
CREATE INDEX IF NOT EXISTS idx_vault_bar_office_ring_st  ON bullion.vault_inventory_bars (vault_office_code, custody_ring, status);

COMMENT ON TABLE product_factory.equity_share_class_charges      IS 'رسوم الاكتتاب/الاسترداد الفعلية (Ujrah) المرتبطة بفئات الأسهم والوحدات الشرعية.';
COMMENT ON TABLE treasury.equity_share_valuations                IS 'سجل تقييم صافي قيمة الوحدة (NAV) الإلحاقي غير القابل للتعديل (بديل m_share_product_market_price).';
COMMENT ON TABLE treasury.shareholder_accounts                   IS 'حسابات المساهمين وحملة الوحدات (بديل m_share_account) مع UNIQUE(account_no) ومنع التعامل الذاتي.';
COMMENT ON TABLE treasury.shareholder_transactions               IS 'دفتر حركات الأسهم الإلحاقي المرتبط بتسوية الوديعة الفريدة، وعكس حقيقي، وقفل CWLS/AT1 المؤبّد.';
COMMENT ON TABLE treasury.shareholder_charges                    IS 'رسوم حسابات المساهمين مع فصل صانع الرسم عن المعفي (4-Eyes) ومنع الحذف.';
COMMENT ON TABLE treasury.shareholder_charge_settlements         IS 'سجل سداد رسوم المساهمين الإلحاقي المتحقق من CHARGE_PAYMENT على نفس الحساب.';
COMMENT ON TABLE treasury.dividend_declarations                  IS 'قرارات توزيع الأرباح (RUPS/AGM) بقيد حفظ رأس المال (UU PT 40/2007) والاحتياطي وزكاة الشركة.';
COMMENT ON TABLE treasury.dividend_payout_items                  IS 'تفاصيل استحقاق كل مساهم الموزّعة بخوارزمية هاملتون بصفر تسريب كسور ومنع عائد CWLS الشخصي للواقف.';
COMMENT ON TABLE treasury.sukuk_and_pool_transfers               IS 'خطاف الصكوك ونقل المحافظ (6C.8–6C.14) مع جدار منع بيع الدَّين بخصم (Bai al-Dayn).';
COMMENT ON TABLE social_finance.fund_movements                   IS 'دفتر حركات الصناديق الاجتماعية الإلحاقي مع حماية تحبيس الأصل (263100) وصافي سقف العاملين 12.5%.';
COMMENT ON TABLE social_finance.zakat_asnaf_allocations          IS 'دفعات توزيع الزكاة على الأصناف الثمانية المعتمدة من DPS وسقف رصيد الصندوق.';
COMMENT ON TABLE social_finance.zakat_asnaf_allocation_lines     IS 'بنود توزيع الأصناف الثمانية (إلحاق فقط — Append-Only) المحسوبة بهاملتون.';
COMMENT ON TABLE social_finance.waqf_certificates_and_projects   IS 'شهادات ومشاريع الوقف النقدي المؤبّد (263100) والمؤقّت (Wakaf Uang Berjangka).';
COMMENT ON TABLE social_finance.impact_surveys                   IS 'تعريف استبيانات الأثر الاجتماعي (PPI / CIBEST) مع إصلاح خطأ Fineract في description.';
COMMENT ON TABLE social_finance.impact_survey_questions          IS 'أسئلة ومحاور استبيانات الأثر (المادي/الروحي/الاقتصادي).';
COMMENT ON TABLE social_finance.impact_survey_responses          IS 'خيارات وإجابات أسئلة الأثر ونقاطها الصحيحة.';
COMMENT ON TABLE social_finance.impact_lookup_tables             IS 'جداول تحويل الدرجات إلى احتمالية الفقر ورباعيات CIBEST غير المتداخلة (GiST).';
COMMENT ON TABLE social_finance.impact_scorecards                IS 'لوحة قياس الأثر الطولية للتحليل الإحصائي (SPSS/Jamovi/Python) مع منع تقييم النفس وتكرار الموجات.';
COMMENT ON TABLE bullion.gold_skus                               IS 'كتالوج أصناف السبائك والدنانير الذهبية الرسمية (1g–1kg + 4.25g 22K/24K).';
COMMENT ON TABLE bullion.vault_inventory_bars                    IS 'سجل السبائك الفيزيائية بالرقم التسلسلي تحت الحراسة المزدوجة ووحدة BUL_UNIT (POJK 17/2024).';
COMMENT ON TABLE bullion.custody_accounts                        IS 'حسابات الذهب الفيزيائي المخصّص (912100) وتمويل قرض الذهب (142200) والمتاجرة الفورية (142100).';
COMMENT ON TABLE bullion.gold_movements                          IS 'دفتر حركات الذهب الإلحاقي بحفظ 1:1 فعلي للسبائك وإشارة أصول صحيحة لقرض الذهب وحارس T+2.';
COMMENT ON TABLE bullion.reconciliation_snapshots                IS 'لقطات المطابقة اليومية 1:1 المتحقق منها آلياً ضد السبائك الفعلية والدفتر (POJK 17/2024).';
COMMENT ON TABLE party.party_family_members                      IS 'أفراد أسرة العميل مع حجب اسم الأم الخام وإزالة الهوية غير المملّحة وتاريخ الميلاد.';
COMMENT ON TABLE party.party_family_pii_vault                    IS 'خزنة PII المعزولة لأفراد الأسرة (REVOKE ALL FROM app_core_runtime — UU PDP 27/2022).';
COMMENT ON TABLE party.party_relationships                       IS 'رسم بياني موحّد لعلاقات الأطراف (BO/Kafil/PEP/BMPD) بـ GiST ومنع تضارب المصالح عبر الفروع.';
COMMENT ON TABLE party.client_groups                             IS 'مجموعات العملاء الهرمية بامتداد ltree (BMPD/KUR/BMT) مع منع تصادم - و_ وقفل الدورات.';
COMMENT ON TABLE party.client_group_memberships                  IS 'عضويات العملاء في المجموعات بـ GiST زمني غير متداخل ومنع الحذف.';
COMMENT ON TABLE platform_ops.bulk_import_jobs                   IS 'مهام الاستيراد الجماعي المرتبطة بـ doc_registry منطقياً (بلا FK صاعد) مع حفظ العدادات.';
COMMENT ON TABLE platform_ops.entity_notes                       IS 'ملاحظات موحّدة إلحاقية (Append-Only) مع مطابقة الفرع لكيانات PARTY وCLIENT_GROUP.';
COMMENT ON TABLE platform_ops.webhook_subscriptions              IS 'اشتراكات Webhook المحصّنة ضد SSRF والأسرار والمقروءة على مستوى المؤسسة فقط.';
COMMENT ON TABLE platform_ops.user_notifications                 IS 'صندوق تنبيهات الموظفين الشخصي المعزول بـ RLS مع تجميد المحتوى والروابط العميقة.';

COMMIT;
