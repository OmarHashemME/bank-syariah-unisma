-- ============================================================================
-- SLICE 017b: CARBON DOUBLE-SEAL CLOSURE OF `Apache Fineract R01_v2` (PG 17.12)
-- Closes ALL 11 verified findings from Carbon's independent Double-Seal Audit
-- of `Slice 017` (subagent `3e05f4ff`, Verdict `HOLD — 88/100`) + write-skew lock:
--   - 2 CRITICAL (P0):
--       [NEW-P0-01] Freeze parent ledger container core fields on UPDATE:
--                   (`equity_and_unit_classes`, `custodial_funds`, `custody_accounts`)
--       [NEW-P0-02] Prevent delivered bar resurrection on out-of-order deposit REVERSAL,
--                   freeze `vault_inventory_bars.owner_party_id`, include `TABUNGAN_EMAS_ALLOCATED_OBS`
--                   in `912100` reconciliation, and verify `142100` `BULLION_TRADING_SPOT` ledger.
--   - 4 HIGH (P1):
--       [NEW-P1-01] Dual-clock anti-spoofing (`LEAST`/`GREATEST` with `ref_data.fn_current_business_date`)
--                   on CWLS/AT1 reversal, Perpetual Waqf reversal, Muaqqat maturity, & equity lock-in.
--       [NEW-P1-02] Close 3 asymmetric `treasury` bypasses: reverse-order CREDIT deposit double-use,
--                   reversed `CHARGE_PAYMENT` settling charges, and `dividend_payout_items` UPDATE tampering.
--       [NEW-P1-03] Single-use partial UNIQUE ticket indexes on `shareholder_accounts` &
--                   `sukuk_and_pool_transfers`, `ACTIVE <-> CLOSED` ticket replay ban, & non-self Zakat DPS check.
--       [NEW-P1-04] Single-reversal UNIQUE index + reversal mirror validation + `FOR UPDATE` write-skew lock
--                   on `funding.deposit_transactions` / `fn_trg_verify_equity_deposit_txn_strict`.
--   - 4 MEDIUM (P2):
--       [NEW-P2-01] Exclude reversed Muaqqat returns from principal cap; lock allocated `dividend_declarations`.
--       [NEW-P2-02] `client_groups` parent UPDATE downward child `group_level` & `jurisdiction_code` checks.
--       [NEW-P2-03] Lock `impact_survey_questions` once scorecards exist; explicit `<51%` Sukuk tangibility check.
--       [NEW-P2-04] Tighten `webhook_subscriptions` SSRF regex (`0.x`, IPv6 literals, numeric/hex hosts, `#`, ws).
--   - 1 LOW (P3):
--       [NEW-P3-01] Revoke `party_family_pii_vault` from `dba_maint_group`, revoke `authenticated` on
--                   `verify_party_mother_maiden_name`, freeze `notification_id` PK, tighten `COMPLETED_WITH_ERRORS`.
--
-- Strict Acyclic DAG & Zero-Regression Laws:
--   - ZERO upward/circular FKs (`004_verify` clean!)
--   - `245 / 245` base tables `ENABLE + FORCE RLS` (`missing_rls = 0`)
--   - ZERO changes to `002..017` verify suites
-- ============================================================================

BEGIN;
SET LOCAL search_path = treasury, social_finance, bullion, party, platform_ops, funding, accounting, product_factory, ref_data, extensions, public, pg_catalog;

-- ============================================================================
-- SECTION 1: `[NEW-P0-01]` FREEZE PARENT LEDGER CONTAINER CORE FIELDS
-- ============================================================================

-- 1.1 `product_factory.equity_and_unit_classes`
CREATE OR REPLACE FUNCTION product_factory.fn_guard_equity_unit_class()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = product_factory, doc_registry, security_iam, accounting, pg_catalog
AS $$
BEGIN
    IF TG_OP = 'UPDATE' AND (
        NEW.unit_class_kind            IS DISTINCT FROM OLD.unit_class_kind
        OR NEW.is_redeemable_principal IS DISTINCT FROM OLD.is_redeemable_principal
        OR NEW.currency_code           IS DISTINCT FROM OLD.currency_code
        OR NEW.jurisdiction_code       IS DISTINCT FROM OLD.jurisdiction_code
        OR NEW.par_value_minor         IS DISTINCT FROM OLD.par_value_minor
    ) THEN
        RAISE EXCEPTION 'UNIT_CLASS_CORE_IMMUTABLE: unit_class_kind, is_redeemable_principal, currency, jurisdiction, and par_value cannot be altered.';
    END IF;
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

-- 1.2 `social_finance.custodial_funds`
CREATE OR REPLACE FUNCTION social_finance.fn_sync_fund_office()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = social_finance, ref_data, extensions, pg_catalog
AS $$
BEGIN
    IF TG_OP = 'UPDATE' AND (
        NEW.fund_kind                  IS DISTINCT FROM OLD.fund_kind
        OR NEW.is_perpetual_principal  IS DISTINCT FROM OLD.is_perpetual_principal
        OR NEW.control_gl_code         IS DISTINCT FROM OLD.control_gl_code
        OR NEW.currency_code           IS DISTINCT FROM OLD.currency_code
    ) THEN
        RAISE EXCEPTION 'SOCIAL_FUND_CORE_IMMUTABLE: fund_kind, is_perpetual_principal, control_gl_code, and currency_code are immutable.';
    END IF;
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

-- 1.3 `bullion.custody_accounts`
CREATE OR REPLACE FUNCTION bullion.fn_sync_bullion_acct()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = bullion, ref_data, extensions, pg_catalog
AS $$
BEGIN
    IF TG_OP = 'UPDATE' AND (
        NEW.account_kind       IS DISTINCT FROM OLD.account_kind
        OR NEW.control_gl_code IS DISTINCT FROM OLD.control_gl_code
        OR NEW.party_id        IS DISTINCT FROM OLD.party_id
    ) THEN
        RAISE EXCEPTION 'BULLION_ACCOUNT_CORE_IMMUTABLE: account_kind, control_gl_code, and party_id are immutable.';
    END IF;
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

-- ============================================================================
-- SECTION 2: `[NEW-P1-04]` + WRITE-SKEW LOCK ON `funding.deposit_transactions`
-- ============================================================================

CREATE UNIQUE INDEX IF NOT EXISTS uq_dep_txn_single_reversal
    ON funding.deposit_transactions (reverses_txn_id)
    WHERE reverses_txn_id IS NOT NULL;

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
VOLATILE
SECURITY DEFINER
SET search_path = funding, pg_catalog
AS $$
DECLARE
    v_dep_acct_id UUID;
BEGIN
    IF pg_catalog.pg_trigger_depth() = 0 THEN
        RAISE EXCEPTION 'DIRECT_CALL_FORBIDDEN: fn_trg_verify_equity_deposit_txn_strict is trigger-only.'
            USING ERRCODE = 'insufficient_privilege';
    END IF;
    IF p_txn_id IS NULL THEN
        RETURN FALSE;
    END IF;

    -- Serialize against concurrent deposit reversal via shared parent deposit_accounts row lock
    SELECT dt.account_id INTO v_dep_acct_id
    FROM funding.deposit_transactions dt
    WHERE dt.txn_id = p_txn_id;
    IF NOT FOUND THEN
        RETURN FALSE;
    END IF;
    PERFORM 1 FROM funding.deposit_accounts da
    WHERE da.account_id = v_dep_acct_id
    FOR UPDATE;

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

REVOKE ALL ON FUNCTION funding.fn_trg_verify_equity_deposit_txn_strict(UUID, UUID, UUID, TEXT, TEXT, BIGINT)
    FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION funding.fn_trg_verify_equity_deposit_txn_strict(UUID, UUID, UUID, TEXT, TEXT, BIGINT)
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
    -- Lock parent deposit_accounts FIRST to serialize against fn_trg_verify_equity_deposit_txn_strict
    SELECT * INTO v_acct
    FROM funding.deposit_accounts
    WHERE account_id = NEW.account_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'DEPOSIT_ACCOUNT_NOT_FOUND: account_id % does not exist.', NEW.account_id;
    END IF;

    IF NEW.reverses_txn_id IS NOT NULL THEN
        SELECT * INTO v_orig FROM funding.deposit_transactions WHERE txn_id = NEW.reverses_txn_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'REVERSAL_TARGET_NOT_FOUND: txn % does not exist.', NEW.reverses_txn_id;
        END IF;
        IF NEW.txn_type <> 'REVERSAL'
           OR v_orig.txn_type = 'REVERSAL'
           OR v_orig.account_id <> NEW.account_id
           OR v_orig.amount_minor <> NEW.amount_minor
           OR v_orig.direction = NEW.direction THEN
            RAISE EXCEPTION 'DEPOSIT_REVERSAL_MIRROR_MISMATCH: deposit REVERSAL must mirror original non-reversal txn on same account/amount with opposite direction.';
        END IF;
        IF v_orig.is_transfer_leg
           AND COALESCE(current_setting('funding.in_paired_transfer_reversal', true), 'off') <> 'on' THEN
            RAISE EXCEPTION 'TRANSFER_LEG_REVERSAL_BLOCKED: transfer-linked txn % cannot be undone independently; reverse the paired transfer instead.', NEW.reverses_txn_id;
        END IF;
        IF treasury.fn_trg_is_deposit_txn_consumed(NEW.reverses_txn_id) THEN
            RAISE EXCEPTION 'DEPOSIT_TXN_CONSUMED_BY_TREASURY: deposit txn % is bound to active treasury settlement; reverse treasury settlement first.', NEW.reverses_txn_id;
        END IF;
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

-- ============================================================================
-- SECTION 3: `[NEW-P1-01, NEW-P1-02, NEW-P1-03, NEW-P2-01, NEW-P2-03]` `treasury`
-- ============================================================================

-- 3.1 Single-use ticket indexes on `shareholder_accounts` & `sukuk_and_pool_transfers`
CREATE UNIQUE INDEX IF NOT EXISTS uq_sh_acct_ticket_once
    ON treasury.shareholder_accounts (approval_ticket_id)
    WHERE approval_ticket_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS uq_sukuk_transfer_ticket_once
    ON treasury.sukuk_and_pool_transfers (approval_ticket_id)
    WHERE approval_ticket_id IS NOT NULL;

-- 3.2 `treasury.fn_guard_shareholder_account` (`ACTIVE <-> CLOSED` ticket replay ban)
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
        IF TG_OP = 'UPDATE' AND OLD.status IN ('ACTIVE', 'CLOSED')
           AND NEW.approval_ticket_id IS NOT DISTINCT FROM OLD.approval_ticket_id THEN
            RAISE EXCEPTION 'APPROVAL_TICKET_REPLAY_FORBIDDEN: transitioning % -> % requires a fresh approval_ticket_id.',
                OLD.status, NEW.status;
        END IF;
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

-- 3.3 `treasury.fn_apply_shareholder_transaction` (dual-clock + reverse-order CREDIT double-use guard)
CREATE OR REPLACE FUNCTION treasury.fn_apply_shareholder_transaction()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = treasury, product_factory, funding, platform_ops, ref_data, pg_catalog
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

    -- [NEW-P1-02]: Symmetric reverse-order check against dividend_payout_items
    IF NEW.settlement_deposit_txn_id IS NOT NULL AND EXISTS (
        SELECT 1 FROM treasury.dividend_payout_items dpi
        WHERE dpi.deposit_txn_id = NEW.settlement_deposit_txn_id
    ) THEN
        RAISE EXCEPTION 'DEPOSIT_TXN_DOUBLE_USE: settlement_deposit_txn_id % already bound to dividend_payout_items.',
            NEW.settlement_deposit_txn_id;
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
                -- [NEW-P1-01]: Dual-clock anti-spoofing on equity lock-in
                IF v_lock_base IS NOT NULL
                   AND LEAST(NEW.business_date, ref_data.fn_current_business_date(v_acct.jurisdiction_code)) < (v_lock_base + v_uc.lockin_period_days) THEN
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
                -- [NEW-P1-01]: Dual-clock anti-spoofing on perpetual CWLS / AT1 unwind
                IF NOT v_uc.is_redeemable_principal
                   AND GREATEST(NEW.business_date, ref_data.fn_current_business_date(v_acct.jurisdiction_code)) > v_orig.business_date THEN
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

-- 3.4 `treasury.fn_apply_sh_charge_settlement` (block already-reversed `CHARGE_PAYMENT`)
CREATE OR REPLACE FUNCTION treasury.fn_apply_sh_charge_settlement()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = treasury, pg_catalog
AS $$
DECLARE
    v_ch       treasury.shareholder_charges%ROWTYPE;
    v_txn      treasury.shareholder_transactions%ROWTYPE;
    v_used     BIGINT;
    v_new_paid BIGINT;
BEGIN
    SELECT * INTO v_ch FROM treasury.shareholder_charges WHERE charge_id = NEW.charge_id FOR UPDATE;
    SELECT * INTO v_txn FROM treasury.shareholder_transactions WHERE txn_id = NEW.share_txn_id;
    IF NOT FOUND OR v_txn.share_account_id <> v_ch.share_account_id OR v_txn.txn_type <> 'CHARGE_PAYMENT'
       OR EXISTS (SELECT 1 FROM treasury.shareholder_transactions r WHERE r.reverses_txn_id = v_txn.txn_id) THEN
        RAISE EXCEPTION 'CHARGE_SETTLEMENT_TXN_INVALID: share_txn_id must be an active unreversed CHARGE_PAYMENT on the same shareholder account.';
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

-- 3.5 `treasury.fn_guard_dividend_declaration` (`[NEW-P2-01]` lock allocated declaration)
CREATE OR REPLACE FUNCTION treasury.fn_guard_dividend_declaration()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = treasury, product_factory, doc_registry, platform_ops, pg_catalog
AS $$
DECLARE v_uc product_factory.equity_and_unit_classes%ROWTYPE;
BEGIN
    IF TG_OP = 'UPDATE' AND OLD.status <> 'DECLARED' AND (
        NEW.unit_class_id IS DISTINCT FROM OLD.unit_class_id
        OR NEW.total_declared_dividend_minor IS DISTINCT FROM OLD.total_declared_dividend_minor
    ) THEN
        RAISE EXCEPTION 'DIVIDEND_DECLARATION_LOCKED: unit_class_id and total_declared_dividend_minor cannot change once status is %.', OLD.status;
    END IF;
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

-- 3.6 `treasury.fn_guard_dividend_payout_item` (`[NEW-P1-02]` lock UPDATE on COMPUTED/REVERSED/PAID)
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
        IF NEW.declaration_id           IS DISTINCT FROM OLD.declaration_id
           OR NEW.share_account_id      IS DISTINCT FROM OLD.share_account_id
           OR NEW.share_days            IS DISTINCT FROM OLD.share_days
           OR NEW.entitled_amount_minor IS DISTINCT FROM OLD.entitled_amount_minor THEN
            RAISE EXCEPTION 'DIVIDEND_ENTITLEMENT_IMMUTABLE: declaration_id, share_account_id, share_days, and entitled_amount_minor cannot be altered.';
        END IF;
        IF OLD.status = 'REVERSED' THEN
            RAISE EXCEPTION 'DIVIDEND_REVERSED_TERMINAL: REVERSED payout item cannot be reactivated or modified.';
        END IF;
        IF OLD.status = 'PAID' AND (
            NEW.status <> 'REVERSED'
            OR NEW.withholding_tax_minor IS DISTINCT FROM OLD.withholding_tax_minor
            OR NEW.deposit_txn_id        IS DISTINCT FROM OLD.deposit_txn_id
        ) THEN
            RAISE EXCEPTION 'DIVIDEND_PAID_IMMUTABLE: PAID payout item can only transition status to REVERSED with tax/deposit_txn unchanged.';
        END IF;
    END IF;

    IF NEW.status = 'PAID' THEN
        IF v_uc.unit_class_kind = 'CASH_WAQF_CERTIFICATE_CWLS' THEN
            RAISE EXCEPTION 'SHARIA_CWLS_WAKIF_PROFIT_FORBIDDEN: cannot mark CWLS payout PAID to shareholder account.';
        END IF;
        -- Compute net payout explicitly: PostgreSQL evaluates GENERATED columns AFTER BEFORE triggers!
        IF NOT funding.fn_trg_verify_equity_deposit_txn_strict(
            NEW.deposit_txn_id, v_sa.linked_deposit_account_id,
            v_sa.party_id, v_sa.currency_code, 'CREDIT',
            (NEW.entitled_amount_minor - COALESCE(NEW.withholding_tax_minor, 0))
        ) THEN
            RAISE EXCEPTION 'DIVIDEND_DEPOSIT_TXN_INVALID: PAID status requires active unreversed CREDIT deposit txn for exact net_payout_minor (%).',
                (NEW.entitled_amount_minor - COALESCE(NEW.withholding_tax_minor, 0));
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

-- 3.7 `treasury.fn_guard_sukuk_transfer` (`[NEW-P2-03]` explicit `<51%` tangibility check)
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
              AND (
                  (NEW.linked_contract_id IS NULL AND COALESCE(NEW.tangible_asset_ratio_bps, 0) < 5100)
                  OR (NEW.tangible_asset_ratio_bps IS NOT NULL AND NEW.tangible_asset_ratio_bps < 5100)
              ) THEN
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
-- SECTION 4: `[NEW-P1-01, NEW-P1-03, NEW-P2-01, NEW-P2-03]` `social_finance`
-- ============================================================================

CREATE OR REPLACE FUNCTION social_finance.fn_apply_social_fund_movement()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = social_finance, platform_ops, ref_data, pg_catalog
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
        -- [NEW-P1-01]: Dual-clock anti-spoofing on perpetual 263100 Waqf reversal
        IF v_fund.is_perpetual_principal AND NEW.direction = 'DEBIT' AND (
            GREATEST(NEW.business_date, ref_data.fn_current_business_date(v_fund.jurisdiction_code)) > v_orig.business_date
            OR EXISTS (
                SELECT 1 FROM social_finance.waqf_certificates_and_projects w
                WHERE w.fund_id = v_fund.fund_id AND w.waqf_duration_kind = 'PERPETUAL_MUABBAD'
            )
        ) THEN
            RAISE EXCEPTION 'WAQF_PERPETUAL_PRINCIPAL_INVIOLABLE: perpetual 263100 Waqf principal is locked against reversal debit.';
        END IF;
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
                -- [NEW-P1-01]: Dual-clock anti-spoofing on TEMPORARY_MUAQQAT maturity return
                IF LEAST(NEW.business_date, ref_data.fn_current_business_date(v_fund.jurisdiction_code)) < v_cert.maturity_date THEN
                    RAISE EXCEPTION 'WAQF_NOT_YET_MATURED: cannot return principal before maturity_date (%).', v_cert.maturity_date;
                END IF;
                -- [NEW-P2-01]: Exclude reversed returns so cert principal is restored cleanly
                SELECT COALESCE(SUM(m.amount_minor), 0) INTO v_cert_ret_sum
                FROM social_finance.fund_movements m
                WHERE m.linked_waqf_cert_id = v_cert.waqf_cert_id
                  AND m.movement_kind = 'WAQF_MUAQQAT_MATURITY_RETURN'
                  AND NOT EXISTS (
                      SELECT 1 FROM social_finance.fund_movements r
                      WHERE r.reverses_movement_id = m.movement_id
                  );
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

-- [NEW-P1-03]: Non-self DPS check on `zakat_asnaf_allocations`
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
    IF NOT platform_ops.fn_trg_verify_approval_ticket(NEW.approval_ticket_id, 'social_finance', 'zakat_asnaf_allocations', NEW.dps_approved_by_staff_id) THEN
        RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: Zakat 8-Asnaf batch requires target-bound non-self approved approval_ticket_id.';
    END IF;
    IF NOT security_iam.fn_staff_has_active_role(NEW.dps_approved_by_staff_id, 'DPS_SC_MEM') THEN
        RAISE EXCEPTION 'DPS_ROLE_REQUIRED: Zakat 8-Asnaf batch requires active DPS_SC_MEM approval.';
    END IF;
    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

-- [NEW-P2-03]: Lock `impact_survey_questions` once `impact_scorecards` reference the survey
CREATE OR REPLACE FUNCTION social_finance.fn_lock_used_survey_def()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = social_finance, pg_catalog
AS $$
DECLARE v_survey_id UUID;
BEGIN
    IF TG_TABLE_NAME IN ('impact_lookup_tables', 'impact_survey_questions') THEN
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

DROP TRIGGER IF EXISTS trg_question_lock_used ON social_finance.impact_survey_questions;
CREATE TRIGGER trg_question_lock_used
    BEFORE UPDATE OR DELETE ON social_finance.impact_survey_questions
    FOR EACH ROW EXECUTE FUNCTION social_finance.fn_lock_used_survey_def();

-- ============================================================================
-- SECTION 5: `[NEW-P0-02]` `bullion` BAR STATE MACHINE & `912100`/`142100` RECON
-- ============================================================================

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
        IF NEW.custody_ring      IS DISTINCT FROM OLD.custody_ring
           OR NEW.sku_code       IS DISTINCT FROM OLD.sku_code
           OR NEW.serial_number  IS DISTINCT FROM OLD.serial_number
           OR NEW.owner_party_id IS DISTINCT FROM OLD.owner_party_id THEN
            RAISE EXCEPTION 'BULLION_BAR_IMMUTABLE_IDENTITY: custody_ring, sku_code, serial_number, and owner_party_id are immutable.';
        END IF;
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

    IF NEW.movement_kind IN ('SPOT_PURCHASE_T0', 'SPOT_SALE_T0')
       AND (NEW.settlement_date - NEW.business_date) > 2 THEN
        RAISE EXCEPTION 'SHARIA_SARF_SPOT_T2_EXCEEDED: spot gold settlement lag % days exceeds T+2 limit.',
            (NEW.settlement_date - NEW.business_date);
    END IF;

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
            IF v_orig.movement_kind = 'BULLION_QARDH_DISBURSE' THEN
                IF v_new_total < NEW.fine_weight_mg THEN RAISE EXCEPTION 'BULLION_QARDH_OVERPAYMENT: outstanding % < reversal %.', v_new_total, NEW.fine_weight_mg; END IF;
                v_new_total := v_new_total - NEW.fine_weight_mg;
            ELSE
                v_new_total := v_new_total + NEW.fine_weight_mg;
            END IF;
        ELSE
            -- [NEW-P0-02]: Strict bar state guards block resurrecting delivered bars!
            IF v_orig.bar_id IS NOT NULL AND v_acct.account_kind = 'PENITIPAN_ALLOCATED_OBS' THEN
                SELECT * INTO v_bar FROM bullion.vault_inventory_bars WHERE bar_id = v_orig.bar_id FOR UPDATE;
                IF v_orig.movement_kind = 'PHYSICAL_DEPOSIT_CUSTODY' THEN
                    IF v_bar.status <> 'ALLOCATED_CUSTODY' THEN
                        RAISE EXCEPTION 'BULLION_BAR_STATE_CONFLICT: cannot reverse custody deposit of bar % in status %.', v_bar.serial_number, v_bar.status;
                    END IF;
                    UPDATE bullion.vault_inventory_bars SET status = 'IN_VAULT' WHERE bar_id = v_bar.bar_id;
                ELSIF v_orig.movement_kind = 'PHYSICAL_WITHDRAWAL_CUSTODY' THEN
                    IF v_bar.status <> 'RELEASED_DELIVERED' THEN
                        RAISE EXCEPTION 'BULLION_BAR_STATE_CONFLICT: cannot reverse custody withdrawal of bar % in status %.', v_bar.serial_number, v_bar.status;
                    END IF;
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
            IF NOT platform_ops.fn_trg_verify_approval_ticket(NEW.approval_ticket_id, 'bullion', 'gold_movements', NEW.recorded_by_staff_id) THEN
                RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: BULLION_QARDH_DISBURSE requires target-bound non-self approved approval_ticket_id.';
            END IF;
            v_new_total := v_new_total + NEW.fine_weight_mg;
        ELSIF NEW.movement_kind = 'BULLION_QARDH_REPAY_EXACT_WEIGHT' THEN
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

    -- [NEW-P0-02]: Include both 912100 account kinds + verify 142100 proprietary spot ledger
    IF NEW.custody_ring = 'CUSTOMER_PENITIPAN_OBS_912100' THEN
        SELECT COALESCE(SUM(ca.total_fine_weight_mg), 0)::BIGINT INTO v_actual_ledger_mg
        FROM bullion.custody_accounts ca
        WHERE ca.jurisdiction_code = NEW.jurisdiction_code
          AND ca.account_kind IN ('PENITIPAN_ALLOCATED_OBS', 'TABUNGAN_EMAS_ALLOCATED_OBS')
          AND ca.status <> 'CLOSED';
        IF NEW.ledger_liability_fine_mg <> v_actual_ledger_mg THEN
            RAISE EXCEPTION 'BULLION_RECON_MANUAL_MISMATCH: reported 912100 liability % mg <> actual ledger % mg.',
                NEW.ledger_liability_fine_mg, v_actual_ledger_mg;
        END IF;
    ELSIF NEW.custody_ring = 'BANK_PROPRIETARY_ON_BS_142100' THEN
        SELECT COALESCE(SUM(ca.total_fine_weight_mg), 0)::BIGINT INTO v_actual_ledger_mg
        FROM bullion.custody_accounts ca
        WHERE ca.jurisdiction_code = NEW.jurisdiction_code
          AND ca.account_kind = 'BULLION_TRADING_SPOT'
          AND ca.status <> 'CLOSED';
        IF NEW.ledger_liability_fine_mg <> v_actual_ledger_mg THEN
            RAISE EXCEPTION 'BULLION_RECON_MANUAL_MISMATCH: reported 142100 ledger % mg <> actual spot ledger % mg.',
                NEW.ledger_liability_fine_mg, v_actual_ledger_mg;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

-- ============================================================================
-- SECTION 6: `[NEW-P2-02, NEW-P2-04, NEW-P3-01]` `party` & `platform_ops`
-- ============================================================================

-- 6.1 `[NEW-P2-02]` `client_groups` parent UPDATE downward child/membership validation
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
        -- Check cycles FIRST so cyclic reparenting raises GROUP_CYCLE_FORBIDDEN before downward level check
        IF TG_OP = 'UPDATE' AND (v_parent.group_path <@ OLD.group_path) THEN
            RAISE EXCEPTION 'GROUP_CYCLE_FORBIDDEN: cannot reparent group % under its own descendant.', NEW.group_code;
        END IF;
        IF v_parent.group_level >= NEW.group_level THEN
            RAISE EXCEPTION 'GROUP_LEVEL_INVALID: child level % must exceed parent level %.', NEW.group_level, v_parent.group_level;
        END IF;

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
        IF NEW.group_level IS DISTINCT FROM OLD.group_level AND EXISTS (
            SELECT 1 FROM party.client_groups c
            WHERE c.parent_group_id = NEW.group_id AND c.group_level <= NEW.group_level
        ) THEN
            RAISE EXCEPTION 'GROUP_LEVEL_INVALID: raising group_level to % violates existing child group_level.', NEW.group_level;
        END IF;
        IF NEW.jurisdiction_code IS DISTINCT FROM OLD.jurisdiction_code THEN
            IF EXISTS (
                SELECT 1 FROM party.client_groups c
                WHERE c.parent_group_id = NEW.group_id AND c.jurisdiction_code <> NEW.jurisdiction_code
            ) THEN
                RAISE EXCEPTION 'GROUP_JURISDICTION_MISMATCH: cannot move group % to jurisdiction % while children belong to another jurisdiction.',
                    NEW.group_code, NEW.jurisdiction_code;
            END IF;
            IF EXISTS (
                SELECT 1 FROM party.client_group_memberships m
                JOIN party.parties p ON p.party_id = m.party_id
                WHERE m.group_id = NEW.group_id AND m.is_active AND p.jurisdiction_code <> NEW.jurisdiction_code
            ) THEN
                RAISE EXCEPTION 'GROUP_JURISDICTION_MISMATCH: cannot move group % to jurisdiction % while active members belong to another jurisdiction.',
                    NEW.group_code, NEW.jurisdiction_code;
            END IF;
        END IF;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        NEW.version    := OLD.version + 1;
        NEW.updated_at := clock_timestamp();
    END IF;
    RETURN NEW;
END;
$$;

-- 6.2 `[NEW-P2-04]` Tighten `webhook_subscriptions` SSRF regex
ALTER TABLE platform_ops.webhook_subscriptions DROP CONSTRAINT IF EXISTS chk_webhook_url_safe;
ALTER TABLE platform_ops.webhook_subscriptions
    ADD CONSTRAINT chk_webhook_url_safe CHECK (
        target_url ~ '^https://'
        AND target_url !~ '^https://[^/]*@'
        AND target_url !~ '\?'
        AND target_url !~ '[[:space:]#]'
        AND target_url !~* '^https://(0\.|\[|[0-9]+(:|/|$)|0x[0-9a-f]+)'
        AND target_url !~* '^https://(localhost|127\.|10\.|169\.254\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[01])\.|\[::1\])'
        AND target_url !~* '^https://[^/]*\.(local|internal)(:|/|$)'
    );

-- 6.3 `[NEW-P3-01]` Privilege & constraint polish
REVOKE ALL ON party.party_family_pii_vault FROM dba_maint_group;
REVOKE EXECUTE ON FUNCTION party.verify_party_mother_maiden_name(UUID, TEXT)
    FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION party.verify_party_mother_maiden_name(UUID, TEXT)
    TO app_core_runtime, service_role, postgres;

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
        IF NEW.notification_id        IS DISTINCT FROM OLD.notification_id
           OR NEW.recipient_user_id   IS DISTINCT FROM OLD.recipient_user_id
           OR NEW.recipient_staff_id  IS DISTINCT FROM OLD.recipient_staff_id
           OR NEW.office_code         IS DISTINCT FROM OLD.office_code
           OR NEW.home_org_path       IS DISTINCT FROM OLD.home_org_path
           OR NEW.severity            IS DISTINCT FROM OLD.severity
           OR NEW.category            IS DISTINCT FROM OLD.category
           OR NEW.entity_domain       IS DISTINCT FROM OLD.entity_domain
           OR NEW.entity_id           IS DISTINCT FROM OLD.entity_id
           OR NEW.title               IS DISTINCT FROM OLD.title
           OR NEW.message_body        IS DISTINCT FROM OLD.message_body
           OR NEW.created_at          IS DISTINCT FROM OLD.created_at
           OR NEW.expires_at          IS DISTINCT FROM OLD.expires_at THEN
            RAISE EXCEPTION 'NOTIFICATION_CONTENT_IMMUTABLE: only is_read and read_at may be updated.';
        END IF;
        IF NEW.is_read = TRUE AND NEW.read_at IS NULL THEN
            NEW.read_at := clock_timestamp();
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

ALTER TABLE platform_ops.bulk_import_jobs DROP CONSTRAINT IF EXISTS chk_import_terminal_counts;
ALTER TABLE platform_ops.bulk_import_jobs
    ADD CONSTRAINT chk_import_terminal_counts CHECK (
        (status NOT IN ('COMPLETED', 'COMPLETED_WITH_ERRORS') OR success_rows + failed_rows = total_rows)
        AND (status <> 'COMPLETED' OR failed_rows = 0)
        AND (status <> 'COMPLETED_WITH_ERRORS' OR failed_rows > 0)
    );

COMMIT;
