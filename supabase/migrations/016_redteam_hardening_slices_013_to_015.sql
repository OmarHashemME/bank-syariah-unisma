-- ============================================================================
-- SLICE 016: XHIGH RED-TEAM HARDENING OF SLICES 013–015
--
-- Seals 12 genuine exploitable defects caught by XHigh adversarial review:
--   A. `treasury` (Slice 013):
--      1. Double-spend + direction/amount mismatch on `settlement_deposit_txn_id`
--      2. Real `REVERSAL` balance restoration + `min_units_per_holder` + `lockin_period_days` + `net_amount_minor` conservation
--      3. `dividend_payout_items` overallocation / immutability / strict payout match + CWLS Wakif profit ban
--      4. Dead `treasury.fn_sync_office_path()` cleanup
--      5. Closed `Bai' al-Dayn` discount bypasses (`JOINT_FINANCING_CHANNELING`, pure-debt contract wrapped in Sukuk pool), `ratio_bps` math, self-dealing, & `ACTIVE` approval gate
--   B. `social_finance` & `bullion` (Slice 014):
--      6. `fund_movements` strict `movement_kind <-> direction/fund_kind` matrix + `reverses_movement_id` mirror + Tahbis al-Asl drain ban even via fake `REVERSAL` + cumulative `AMIL <= 12.5%` cap directly on movements
--      7. `zakat_asnaf_allocations` balance ceiling + `NO_AUDIT_ERASURE` delete locks on Zakat/Waqf
--      8. `impact_scorecards` `answers_json` array check + enumerator self-dealing block
--      9. `bullion` POJK 17/2024 >=99.9% purity gate (`22K Dinar` only in `RAHN_PLEDGED_OBS_915100`), Rahn collateral link, `BUL_UNIT` on movements & recon, strict direction matrix, real `REVERSAL` mirror, `custody_accounts` delete lock
--   C. `party` & `platform_ops` (Slice 015):
--     10. `party.client_groups` cascading `ltree` child path updates on reparenting + delete locks + incoming `party_relationships` RLS visibility
--     11. `platform_ops.bulk_import_jobs` `error_report_doc_id` validation
--     12. `platform_ops.user_notifications` `(user_id, staff_id)` pair check + immutable content + auto-stamped `read_at`
-- ============================================================================

BEGIN;
SET LOCAL search_path = treasury, social_finance, bullion, party, platform_ops, extensions, public, pg_catalog;

-- ============================================================================
-- PART A: HARDENING `Slice 013` (`treasury`)
-- ============================================================================

-- A.1 Block double-spending the same deposit settlement txn across equity txns
CREATE UNIQUE INDEX IF NOT EXISTS uq_sh_txn_settlement_dep_once
    ON treasury.shareholder_transactions (settlement_deposit_txn_id)
    WHERE settlement_deposit_txn_id IS NOT NULL;

-- A.1b Strict 6-arg trigger-only deposit settlement verifier (owner + currency + direction + exact amount)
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
    );
END;
$$;

REVOKE ALL ON FUNCTION funding.fn_trg_verify_equity_deposit_txn_strict(UUID, UUID, UUID, TEXT, TEXT, BIGINT)
    FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION funding.fn_trg_verify_equity_deposit_txn_strict(UUID, UUID, UUID, TEXT, TEXT, BIGINT)
    TO app_core_runtime, service_role, postgres;

-- A.2 Harden `treasury.fn_apply_shareholder_transaction()`:
--     net conservation, min_units_per_holder, lockin_period_days, strict deposit direction/amount, REAL REVERSAL
CREATE OR REPLACE FUNCTION treasury.fn_apply_shareholder_transaction()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = treasury, product_factory, funding, platform_ops, pg_catalog
AS $$
DECLARE
    v_acct treasury.shareholder_accounts%ROWTYPE;
    v_uc   product_factory.equity_and_unit_classes%ROWTYPE;
    v_orig treasury.shareholder_transactions%ROWTYPE;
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
            IF NEW.approval_ticket_id IS NULL OR NOT platform_ops.fn_approval_ticket_is_approved(NEW.approval_ticket_id) THEN
                RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: SUBSCRIPTION_APPROVE requires approved approval_ticket_id.';
            END IF;
            IF NOT funding.fn_trg_verify_equity_deposit_txn_strict(
                NEW.settlement_deposit_txn_id, v_acct.linked_deposit_account_id,
                v_acct.party_id, v_acct.currency_code, 'DEBIT', NEW.net_amount_minor
            ) THEN
                RAISE EXCEPTION 'SETTLEMENT_DEPOSIT_TXN_INVALID: SUBSCRIPTION_APPROVE requires matching DEBIT deposit txn for exact net_amount_minor (%).',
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
            IF NEW.net_amount_minor <> (NEW.gross_amount_minor - NEW.fee_amount_minor) THEN
                RAISE EXCEPTION 'NET_AMOUNT_CONSERVATION_ERROR: redemption net (%) must equal gross (%) - fee (%).',
                    NEW.net_amount_minor, NEW.gross_amount_minor, NEW.fee_amount_minor;
            END IF;
            IF NOT v_uc.is_redeemable_principal THEN
                RAISE EXCEPTION 'SHARIA_WAQF_REDEMPTION_FORBIDDEN: unit class % (%) principal is non-redeemable / perpetual.',
                    v_uc.class_code, v_uc.unit_class_kind;
            END IF;
            IF v_uc.lockin_period_days > 0 AND v_acct.activated_on IS NOT NULL
               AND NEW.business_date < (v_acct.activated_on + v_uc.lockin_period_days) THEN
                RAISE EXCEPTION 'LOCKIN_PERIOD_ACTIVE: cannot redeem before % (% day lock-in).',
                    (v_acct.activated_on + v_uc.lockin_period_days), v_uc.lockin_period_days;
            END IF;
            IF NEW.approval_ticket_id IS NULL OR NOT platform_ops.fn_approval_ticket_is_approved(NEW.approval_ticket_id) THEN
                RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: REDEMPTION_SETTLE requires approved approval_ticket_id.';
            END IF;
            IF NOT funding.fn_trg_verify_equity_deposit_txn_strict(
                NEW.settlement_deposit_txn_id, v_acct.linked_deposit_account_id,
                v_acct.party_id, v_acct.currency_code, 'CREDIT', NEW.net_amount_minor
            ) THEN
                RAISE EXCEPTION 'SETTLEMENT_DEPOSIT_TXN_INVALID: REDEMPTION_SETTLE requires matching CREDIT deposit txn for exact net_amount_minor (%).',
                    NEW.net_amount_minor;
            END IF;
            IF v_acct.approved_units < NEW.units THEN
                RAISE EXCEPTION 'INSUFFICIENT_APPROVED_UNITS: approved % < redemption %.', v_acct.approved_units, NEW.units;
            END IF;
            UPDATE treasury.shareholder_accounts
            SET approved_units = approved_units - NEW.units
            WHERE share_account_id = v_acct.share_account_id;
            UPDATE product_factory.equity_and_unit_classes
            SET total_issued_units = total_issued_units - NEW.units
            WHERE unit_class_id = v_uc.unit_class_id;

        WHEN 'CHARGE_PAYMENT' THEN
            NULL;

        WHEN 'REVERSAL' THEN
            IF NEW.approval_ticket_id IS NULL OR NOT platform_ops.fn_approval_ticket_is_approved(NEW.approval_ticket_id) THEN
                RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: equity REVERSAL requires approved approval_ticket_id.';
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
                UPDATE treasury.shareholder_accounts
                SET pending_units = pending_units - NEW.units
                WHERE share_account_id = v_acct.share_account_id;
            ELSIF v_orig.txn_type = 'SUBSCRIPTION_APPROVE' THEN
                IF v_acct.approved_units < NEW.units THEN
                    RAISE EXCEPTION 'INSUFFICIENT_APPROVED_UNITS: approved % < reversal %.', v_acct.approved_units, NEW.units;
                END IF;
                UPDATE treasury.shareholder_accounts
                SET approved_units = approved_units - NEW.units
                WHERE share_account_id = v_acct.share_account_id;
                UPDATE product_factory.equity_and_unit_classes
                SET total_issued_units = total_issued_units - NEW.units
                WHERE unit_class_id = v_uc.unit_class_id;
            ELSIF v_orig.txn_type = 'REDEMPTION_SETTLE' THEN
                IF v_uc.total_issued_units + NEW.units > v_uc.total_authorized_units THEN
                    RAISE EXCEPTION 'AUTHORIZED_UNITS_EXCEEDED: reversing redemption exceeds authorized units.';
                END IF;
                UPDATE treasury.shareholder_accounts
                SET approved_units = approved_units + NEW.units
                WHERE share_account_id = v_acct.share_account_id;
                UPDATE product_factory.equity_and_unit_classes
                SET total_issued_units = total_issued_units + NEW.units
                WHERE unit_class_id = v_uc.unit_class_id;
            END IF;
    END CASE;

    RETURN NEW;
END;
$$;

-- A.3 Harden `treasury.dividend_payout_items` (overallocation, immutability, strict payout, CWLS ban)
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

    SELECT * INTO v_decl
    FROM treasury.dividend_declarations
    WHERE declaration_id = NEW.declaration_id
    FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'DECLARATION_NOT_FOUND: %', NEW.declaration_id;
    END IF;

    SELECT * INTO v_sa
    FROM treasury.shareholder_accounts
    WHERE share_account_id = NEW.share_account_id;
    IF NOT FOUND OR v_sa.unit_class_id <> v_decl.unit_class_id THEN
        RAISE EXCEPTION 'SHARE_ACCOUNT_CLASS_MISMATCH: payout account does not belong to declaration unit class.';
    END IF;

    SELECT * INTO v_uc
    FROM product_factory.equity_and_unit_classes
    WHERE unit_class_id = v_decl.unit_class_id;

    -- CWLS perpetual Cash Waqf yield must go to Mauquf 'Alaih (263200), NEVER Wakif personal deposit!
    IF v_uc.unit_class_kind = 'CASH_WAQF_CERTIFICATE_CWLS' AND NEW.deposit_txn_id IS NOT NULL THEN
        RAISE EXCEPTION 'SHARIA_CWLS_WAKIF_PROFIT_FORBIDDEN: CWLS yield belongs to Mauquf ''Alaih (263200), not Wakif personal deposit payout.';
    END IF;

    IF TG_OP = 'INSERT' THEN
        SELECT COALESCE(SUM(entitled_amount_minor), 0)
        INTO v_cursum
        FROM treasury.dividend_payout_items
        WHERE declaration_id = NEW.declaration_id;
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
            RAISE EXCEPTION 'DIVIDEND_DEPOSIT_TXN_INVALID: PAID status requires matching CREDIT deposit txn for exact net_payout_minor (%).',
                NEW.net_payout_minor;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_div_payout_guard ON treasury.dividend_payout_items;
CREATE TRIGGER trg_div_payout_guard
    BEFORE INSERT OR UPDATE OR DELETE ON treasury.dividend_payout_items
    FOR EACH ROW EXECUTE FUNCTION treasury.fn_guard_dividend_payout_item();

-- A.4 Drop unused dead helper
DROP FUNCTION IF EXISTS treasury.fn_sync_office_path();

-- A.5 Close ALL Bai' al-Dayn discount bypasses + self-dealing + ratio math + ACTIVE approval gate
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
BEGIN
    SELECT o.org_path, o.jurisdiction_code, o.sharia_policy_profile_code
    INTO NEW.home_org_path, NEW.jurisdiction_code, v_office_profile
    FROM ref_data.offices o
    WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', NEW.office_code;
    END IF;

    IF security_iam.fn_staff_is_self_dealing_party(NEW.recorded_by_staff_id, NEW.external_investor_party_id) THEN
        RAISE EXCEPTION 'SELF_DEALING_CIF_BLOCKED: staff % cannot record transfer for own/related investor CIF.',
            NEW.recorded_by_staff_id;
    END IF;

    v_expected_bps := ROUND((NEW.transfer_price_minor::NUMERIC * 10000::NUMERIC) / NEW.nominal_principal_minor::NUMERIC)::INT;
    IF ABS(NEW.purchase_price_ratio_bps - v_expected_bps) > 1 THEN
        RAISE EXCEPTION 'TRANSFER_RATIO_MISMATCH: purchase_price_ratio_bps (%) <> expected (%) from transfer_price/nominal.',
            NEW.purchase_price_ratio_bps, v_expected_bps;
    END IF;

    IF NEW.linked_contract_id IS NOT NULL THEN
        SELECT m.sharia_contract_type, m.policy_profile_code, m.office_code, m.currency_code
        INTO v_contract_type, v_c_profile, v_c_office, v_c_ccy
        FROM financing.fn_trg_get_contract_transfer_meta(NEW.linked_contract_id) m;
        IF v_c_ccy IS NOT NULL AND v_c_ccy <> NEW.currency_code THEN
            RAISE EXCEPTION 'TRANSFER_CURRENCY_MISMATCH: expected %, got %.', v_c_ccy, NEW.currency_code;
        END IF;
        v_office_profile := COALESCE(v_c_profile, v_office_profile);
    END IF;

    IF NEW.status = 'ACTIVE' THEN
        IF NEW.approval_ticket_id IS NULL OR NOT platform_ops.fn_approval_ticket_is_approved(NEW.approval_ticket_id) THEN
            RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: activating transfer % requires approved approval_ticket_id.', NEW.transfer_ref;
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

    -- Hardened Anti-`Bai' al-Dayn` Firewall:
    -- Blocks non-par pricing on HAWALA_PAR_TRANSFER, JOINT_FINANCING_CHANNELING,
    -- AND ANY pure-debt contract (even if wrapped as ASSET_BACKED_SUKUK_POOL!).
    IF (NEW.transfer_price_minor <> NEW.nominal_principal_minor OR NEW.purchase_price_ratio_bps <> 10000)
       AND (
           NEW.transfer_kind IN ('HAWALA_PAR_TRANSFER', 'JOINT_FINANCING_CHANNELING')
           OR (NEW.linked_contract_id IS NOT NULL AND v_contract_type IN ('MURABAHA', 'MUTAJARA', 'TAWARRUQ', 'QARDH'))
       )
    THEN
        SELECT * INTO v_pol
        FROM ref_data.evaluate_sharia_policy(
            v_office_profile,
            'BAI_AL_DAYN',
            ref_data.fn_current_business_date(NEW.jurisdiction_code),
            jsonb_build_object(
                'debt_status', 'MUSTAQIRR_CONFIRMED',
                'regulated_icm_market', FALSE,
                'settlement_type', 'SPOT'
            )
        );
        IF NOT COALESCE(v_pol.is_compliant, FALSE) THEN
            RAISE EXCEPTION 'SHARIA_BAI_AL_DAYN_FORBIDDEN: % (profile=%, verdict=%, failed=%).',
                v_pol.primary_citation, v_office_profile, v_pol.verdict, v_pol.failed_guards;
        END IF;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        NEW.updated_at := clock_timestamp();
    END IF;
    RETURN NEW;
END;
$$;

-- ============================================================================
-- PART B: HARDENING `Slice 014` (`social_finance` & `bullion`)
-- ============================================================================

-- B.1 `social_finance.fund_movements`: add `reverses_movement_id` mirror link
ALTER TABLE social_finance.fund_movements
    ADD COLUMN IF NOT EXISTS reverses_movement_id UUID REFERENCES social_finance.fund_movements(movement_id) ON DELETE RESTRICT;

CREATE UNIQUE INDEX IF NOT EXISTS uq_sf_mvmt_single_reversal
    ON social_finance.fund_movements (reverses_movement_id)
    WHERE reverses_movement_id IS NOT NULL;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conname = 'chk_sf_mvmt_reversal_ref'
          AND conrelid = 'social_finance.fund_movements'::regclass
    ) THEN
        ALTER TABLE social_finance.fund_movements
            ADD CONSTRAINT chk_sf_mvmt_reversal_ref
            CHECK (movement_kind <> 'REVERSAL' OR reverses_movement_id IS NOT NULL);
    END IF;
END;
$$;

CREATE OR REPLACE FUNCTION social_finance.fn_apply_social_fund_movement()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = social_finance, platform_ops, pg_catalog
AS $$
DECLARE
    v_fund          social_finance.custodial_funds%ROWTYPE;
    v_orig          social_finance.fund_movements%ROWTYPE;
    v_new_bal       BIGINT;
    v_zakat_inflows BIGINT;
    v_amil_used     BIGINT;
    v_amil_cap      BIGINT;
BEGIN
    SELECT * INTO v_fund FROM social_finance.custodial_funds WHERE fund_id = NEW.fund_id FOR UPDATE;
    IF v_fund.status <> 'ACTIVE' THEN
        RAISE EXCEPTION 'SOCIAL_FUND_NOT_ACTIVE: fund % is %.', v_fund.fund_code, v_fund.status;
    END IF;

    -- Strict `movement_kind` <-> `direction` AND `fund_kind` matrix
    IF NEW.movement_kind = 'REVERSAL' THEN
        IF NEW.approval_ticket_id IS NULL OR NOT platform_ops.fn_approval_ticket_is_approved(NEW.approval_ticket_id) THEN
            RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: social fund REVERSAL requires approved approval_ticket_id.';
        END IF;
        SELECT * INTO v_orig FROM social_finance.fund_movements WHERE movement_id = NEW.reverses_movement_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'REVERSAL_ORIGINAL_NOT_FOUND: %', NEW.reverses_movement_id;
        END IF;
        IF v_orig.movement_kind = 'REVERSAL'
           OR v_orig.fund_id <> NEW.fund_id
           OR v_orig.amount_minor <> NEW.amount_minor
           OR v_orig.direction = NEW.direction THEN
            RAISE EXCEPTION 'REVERSAL_MIRROR_MISMATCH: reversal must mirror original non-reversal movement on same fund/amount with opposite direction.';
        END IF;
        -- Tahbis al-Asl hard lock: once perpetual Waqf certificate exists, even REVERSAL cannot debit 263100!
        IF v_fund.is_perpetual_principal AND NEW.direction = 'DEBIT'
           AND EXISTS (
               SELECT 1 FROM social_finance.waqf_certificates_and_projects w
               WHERE w.fund_id = v_fund.fund_id AND w.status = 'ACTIVE'
           )
        THEN
            RAISE EXCEPTION 'WAQF_PERPETUAL_PRINCIPAL_INVIOLABLE: active Waqf certificate locks 263100 principal against reversal debit.';
        END IF;
    ELSE
        -- Domain-specific `fund_kind` checks (preserve exact error messages!)
        IF NEW.movement_kind IN ('SOCIAL_QH_DISBURSEMENT', 'SOCIAL_QH_WRITEOFF')
           AND v_fund.fund_kind <> 'QARDHUL_HASAN_REVOLVING' THEN
            RAISE EXCEPTION 'SOCIAL_QH_POOL_REQUIRED: % requires QARDHUL_HASAN_REVOLVING (262400), got %.',
                NEW.movement_kind, v_fund.fund_kind;
        END IF;
        IF NEW.movement_kind IN ('ASNAF_DISBURSEMENT', 'AMIL_FEE_DEDUCTION')
           AND v_fund.fund_kind NOT IN ('ZAKAT_TRUST_MUZAKKI', 'ZAKAT_CORPORATE_POOL') THEN
            RAISE EXCEPTION 'ZAKAT_FUND_REQUIRED: % requires Zakat fund (261100/252100), got %.',
                NEW.movement_kind, v_fund.fund_kind;
        END IF;
        IF NEW.movement_kind = 'MAUQUF_ALAIH_DISBURSEMENT'
           AND v_fund.fund_kind NOT IN ('CASH_WAQF_DISTRIBUTABLE_YIELD', 'CASH_WAQF_PERPETUAL') THEN
            RAISE EXCEPTION 'WAQF_YIELD_FUND_REQUIRED: MAUQUF_ALAIH_DISBURSEMENT requires 263200 fund, got %.',
                v_fund.fund_kind;
        END IF;

        -- Unconditional Tahbis al-Asl block for any non-reversal debit on 263100
        IF v_fund.is_perpetual_principal AND NEW.direction = 'DEBIT' THEN
            RAISE EXCEPTION 'WAQF_PERPETUAL_PRINCIPAL_INVIOLABLE: Tahbis al-Asl forbids debiting perpetual Cash Waqf fund % (263100).',
                v_fund.fund_code;
        END IF;

        IF NEW.movement_kind = 'MAUQUF_ALAIH_DISBURSEMENT'
           AND v_fund.fund_kind <> 'CASH_WAQF_DISTRIBUTABLE_YIELD' THEN
            RAISE EXCEPTION 'WAQF_YIELD_FUND_REQUIRED: MAUQUF_ALAIH_DISBURSEMENT requires 263200 fund, got %.',
                v_fund.fund_kind;
        END IF;
        IF NEW.movement_kind = 'DANA_KEBAJIKAN_DISBURSEMENT'
           AND v_fund.fund_kind NOT IN ('DANA_KEBAJIKAN_TAZIR', 'DANA_KEBAJIKAN_TBDSP', 'INFAQ_SADAQAH') THEN
            RAISE EXCEPTION 'DANA_KEBAJIKAN_POOL_REQUIRED: % invalid for fund %.', NEW.movement_kind, v_fund.fund_kind;
        END IF;

        -- Strict direction & inflow fund_kind enforcement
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
                IF NEW.direction <> 'CREDIT' OR v_fund.fund_kind <> 'CASH_WAQF_PERPETUAL' THEN
                    RAISE EXCEPTION 'SOCIAL_MOVEMENT_DIRECTION_MISMATCH: WAQF_ENDOWMENT_IN must be CREDIT on CASH_WAQF_PERPETUAL (263100).';
                END IF;
            WHEN 'WAQF_YIELD_CREDITED' THEN
                IF NEW.direction <> 'CREDIT' OR v_fund.fund_kind <> 'CASH_WAQF_DISTRIBUTABLE_YIELD' THEN
                    RAISE EXCEPTION 'SOCIAL_MOVEMENT_DIRECTION_MISMATCH: WAQF_YIELD_CREDITED must be CREDIT on CASH_WAQF_DISTRIBUTABLE_YIELD (263200).';
                END IF;
            WHEN 'SOCIAL_QH_REPAYMENT' THEN
                IF NEW.direction <> 'CREDIT' OR v_fund.fund_kind <> 'QARDHUL_HASAN_REVOLVING' THEN
                    RAISE EXCEPTION 'SOCIAL_MOVEMENT_DIRECTION_MISMATCH: SOCIAL_QH_REPAYMENT must be CREDIT on QARDHUL_HASAN_REVOLVING (262400).';
                END IF;
            WHEN 'ASNAF_DISBURSEMENT', 'AMIL_FEE_DEDUCTION', 'MAUQUF_ALAIH_DISBURSEMENT',
                 'SOCIAL_QH_DISBURSEMENT', 'SOCIAL_QH_WRITEOFF', 'DANA_KEBAJIKAN_DISBURSEMENT' THEN
                IF NEW.direction <> 'DEBIT' THEN
                    RAISE EXCEPTION 'SOCIAL_MOVEMENT_DIRECTION_MISMATCH: % must be DEBIT.', NEW.movement_kind;
                END IF;
            ELSE
                RAISE EXCEPTION 'SOCIAL_MOVEMENT_DIRECTION_MISMATCH: unknown movement_kind %.', NEW.movement_kind;
        END CASE;

        -- Enforce cumulative Amil <= 12.5% (1/8) cap directly on fund_movements!
        IF NEW.movement_kind = 'AMIL_FEE_DEDUCTION' THEN
            SELECT COALESCE(SUM(amount_minor), 0) INTO v_zakat_inflows
            FROM social_finance.fund_movements
            WHERE fund_id = NEW.fund_id AND movement_kind = 'MUZAKKI_INFLOW' AND direction = 'CREDIT';

            SELECT COALESCE(SUM(amount_minor), 0) INTO v_amil_used
            FROM social_finance.fund_movements
            WHERE fund_id = NEW.fund_id AND movement_kind = 'AMIL_FEE_DEDUCTION' AND direction = 'DEBIT';

            v_amil_cap := trunc((v_zakat_inflows::NUMERIC * 1250::NUMERIC) / 10000::NUMERIC)::BIGINT;
            IF (v_amil_used + NEW.amount_minor) > v_amil_cap THEN
                RAISE EXCEPTION 'AMIL_MOVEMENT_CAP_EXCEEDED: cumulative Amil fees (% + %) exceed 12.5%% Sharia cap (%).',
                    v_amil_used, NEW.amount_minor, v_amil_cap;
            END IF;
        END IF;
    END IF;

    IF NEW.direction = 'DEBIT' THEN
        IF NEW.movement_kind <> 'REVERSAL' THEN
            IF NEW.approval_ticket_id IS NULL OR NOT platform_ops.fn_approval_ticket_is_approved(NEW.approval_ticket_id) THEN
                RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: social disbursement/writeoff requires approved approval_ticket_id.';
            END IF;
        END IF;
        IF v_fund.balance_minor < NEW.amount_minor THEN
            RAISE EXCEPTION 'SOCIAL_FUND_INSUFFICIENT_BALANCE: balance % < debit %.', v_fund.balance_minor, NEW.amount_minor;
        END IF;
        v_new_bal := v_fund.balance_minor - NEW.amount_minor;
    ELSE
        v_new_bal := v_fund.balance_minor + NEW.amount_minor;
    END IF;

    UPDATE social_finance.custodial_funds
    SET balance_minor = v_new_bal
    WHERE fund_id = v_fund.fund_id;

    NEW.balance_after_minor := v_new_bal;
    RETURN NEW;
END;
$$;

-- B.2 Zakat batch balance ceiling + delete locks
CREATE OR REPLACE FUNCTION social_finance.fn_guard_zakat_batch()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = social_finance, security_iam, platform_ops, pg_catalog
AS $$
DECLARE v_fund social_finance.custodial_funds%ROWTYPE;
BEGIN
    SELECT * INTO v_fund FROM social_finance.custodial_funds WHERE fund_id = NEW.fund_id;
    IF v_fund.fund_kind NOT IN ('ZAKAT_TRUST_MUZAKKI', 'ZAKAT_CORPORATE_POOL') THEN
        RAISE EXCEPTION 'ZAKAT_FUND_REQUIRED: 8-Asnaf batch requires Zakat fund, got %.', v_fund.fund_kind;
    END IF;
    IF NEW.status IN ('PLANNED', 'ALLOCATED') AND NEW.total_distributable_minor > v_fund.balance_minor THEN
        RAISE EXCEPTION 'ZAKAT_BATCH_EXCEEDS_FUND_BALANCE: batch % > fund balance %.',
            NEW.total_distributable_minor, v_fund.balance_minor;
    END IF;
    NEW.jurisdiction_code := v_fund.jurisdiction_code;
    NEW.currency_code := v_fund.currency_code;
    IF NOT platform_ops.fn_approval_ticket_is_approved(NEW.approval_ticket_id) THEN
        RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: Zakat 8-Asnaf batch requires approved approval_ticket_id.';
    END IF;
    IF NOT security_iam.fn_staff_has_active_role(NEW.dps_approved_by_staff_id, 'DPS_SC_MEM') THEN
        RAISE EXCEPTION 'DPS_ROLE_REQUIRED: Zakat 8-Asnaf batch requires active DPS_SC_MEM approval.';
    END IF;
    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_zakat_batch_no_delete ON social_finance.zakat_asnaf_allocations;
CREATE TRIGGER trg_zakat_batch_no_delete
    BEFORE DELETE ON social_finance.zakat_asnaf_allocations
    FOR EACH ROW EXECUTE FUNCTION social_finance.fn_block_audit_erasure();

DROP TRIGGER IF EXISTS trg_zakat_line_no_delete ON social_finance.zakat_asnaf_allocation_lines;
CREATE TRIGGER trg_zakat_line_no_delete
    BEFORE DELETE ON social_finance.zakat_asnaf_allocation_lines
    FOR EACH ROW EXECUTE FUNCTION social_finance.fn_block_audit_erasure();

DROP TRIGGER IF EXISTS trg_waqf_cert_no_delete ON social_finance.waqf_certificates_and_projects;
CREATE TRIGGER trg_waqf_cert_no_delete
    BEFORE DELETE ON social_finance.waqf_certificates_and_projects
    FOR EACH ROW EXECUTE FUNCTION social_finance.fn_block_audit_erasure();

-- B.3 `impact_scorecards`: answers_json array check + enumerator self-dealing block
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conname = 'chk_scorecard_answers_array'
          AND conrelid = 'social_finance.impact_scorecards'::regclass
    ) THEN
        ALTER TABLE social_finance.impact_scorecards
            ADD CONSTRAINT chk_scorecard_answers_array
            CHECK (jsonb_typeof(answers_json) = 'array');
    END IF;
END;
$$;

CREATE OR REPLACE FUNCTION social_finance.fn_sync_scorecard_office()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = social_finance, ref_data, security_iam, extensions, pg_catalog
AS $$
BEGIN
    SELECT o.org_path, o.jurisdiction_code INTO NEW.home_org_path, NEW.jurisdiction_code
    FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN RAISE EXCEPTION 'OFFICE_NOT_FOUND: %', NEW.office_code; END IF;
    IF security_iam.fn_staff_is_self_dealing_party(NEW.enumerator_staff_id, NEW.party_id) THEN
        RAISE EXCEPTION 'SELF_DEALING_CIF_BLOCKED: enumerator % cannot score own/related CIF.',
            NEW.enumerator_staff_id;
    END IF;
    RETURN NEW;
END;
$$;

-- B.4 `bullion`: `reverses_movement_id`, delete lock, POJK 17/2024 purity, BUL_UNIT, direction, mirror reversal
ALTER TABLE bullion.gold_movements
    ADD COLUMN IF NOT EXISTS reverses_movement_id UUID REFERENCES bullion.gold_movements(movement_id) ON DELETE RESTRICT;

CREATE UNIQUE INDEX IF NOT EXISTS uq_gold_mvmt_single_reversal
    ON bullion.gold_movements (reverses_movement_id)
    WHERE reverses_movement_id IS NOT NULL;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conname = 'chk_gold_mvmt_reversal_ref'
          AND conrelid = 'bullion.gold_movements'::regclass
    ) THEN
        ALTER TABLE bullion.gold_movements
            ADD CONSTRAINT chk_gold_mvmt_reversal_ref
            CHECK (movement_kind <> 'REVERSAL' OR reverses_movement_id IS NOT NULL);
    END IF;
END;
$$;

DROP TRIGGER IF EXISTS trg_bullion_acct_no_delete ON bullion.custody_accounts;
CREATE TRIGGER trg_bullion_acct_no_delete
    BEFORE DELETE ON bullion.custody_accounts
    FOR EACH ROW EXECUTE FUNCTION bullion.fn_block_audit_erasure();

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

    -- POJK 17/2024 Pasal 23: at least one custodian must hold active non-concurrent `BUL_UNIT` role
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
        IF OLD.custody_ring = 'CUSTOMER_PENITIPAN_OBS_912100'
           AND NEW.custody_ring <> 'CUSTOMER_PENITIPAN_OBS_912100' THEN
            RAISE EXCEPTION 'BULLION_RING_COMMINGLING_FORBIDDEN: customer Penitipan Emas (912100) cannot be reclassified/commingled!';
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
    v_new_total   BIGINT;
    v_new_pledged BIGINT;
BEGIN
    SELECT * INTO v_acct FROM bullion.custody_accounts WHERE bullion_account_id = NEW.bullion_account_id FOR UPDATE;
    IF v_acct.status <> 'ACTIVE' THEN
        RAISE EXCEPTION 'BULLION_ACCOUNT_NOT_ACTIVE: account % is %.', v_acct.account_no, v_acct.status;
    END IF;

    -- POJK 17/2024 Pasal 23: recording officer must hold active BUL_UNIT role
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
        IF COALESCE(NEW.fiat_settlement_minor, 0) <= 0 THEN
            RAISE EXCEPTION 'SPOT_FIAT_SETTLEMENT_REQUIRED: spot trade must carry positive fiat_settlement_minor.';
        END IF;
    END IF;

    v_new_total := v_acct.total_fine_weight_mg;
    v_new_pledged := v_acct.pledged_weight_mg;

    IF NEW.movement_kind = 'REVERSAL' THEN
        IF NEW.approval_ticket_id IS NULL OR NOT platform_ops.fn_approval_ticket_is_approved(NEW.approval_ticket_id) THEN
            RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: bullion REVERSAL requires approved approval_ticket_id.';
        END IF;
        SELECT * INTO v_orig FROM bullion.gold_movements WHERE movement_id = NEW.reverses_movement_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'REVERSAL_ORIGINAL_NOT_FOUND: %', NEW.reverses_movement_id;
        END IF;
        IF v_orig.movement_kind = 'REVERSAL'
           OR v_orig.bullion_account_id <> NEW.bullion_account_id
           OR v_orig.fine_weight_mg <> NEW.fine_weight_mg
           OR v_orig.direction = NEW.direction THEN
            RAISE EXCEPTION 'REVERSAL_MIRROR_MISMATCH: reversal must mirror original non-reversal movement on same account/weight with opposite direction.';
        END IF;

        IF v_orig.movement_kind = 'RAHN_PLEDGE_LOCK' THEN
            IF v_new_pledged < NEW.fine_weight_mg THEN
                RAISE EXCEPTION 'BULLION_EXCESS_UNLOCK: pledged % mg < reversal % mg.', v_new_pledged, NEW.fine_weight_mg;
            END IF;
            v_new_pledged := v_new_pledged - NEW.fine_weight_mg;
        ELSIF v_orig.movement_kind = 'RAHN_RELEASE_UNLOCK' THEN
            IF (v_new_total - v_new_pledged) < NEW.fine_weight_mg THEN
                RAISE EXCEPTION 'BULLION_INSUFFICIENT_AVAILABLE_WEIGHT: available % mg < reversal lock % mg.',
                    (v_new_total - v_new_pledged), NEW.fine_weight_mg;
            END IF;
            v_new_pledged := v_new_pledged + NEW.fine_weight_mg;
        ELSIF NEW.direction = 'CREDIT' THEN
            v_new_total := v_new_total + NEW.fine_weight_mg;
        ELSE
            IF (v_new_total - v_new_pledged) < NEW.fine_weight_mg THEN
                RAISE EXCEPTION 'BULLION_INSUFFICIENT_WEIGHT: available % mg < reversal debit % mg.',
                    (v_new_total - v_new_pledged), NEW.fine_weight_mg;
            END IF;
            v_new_total := v_new_total - NEW.fine_weight_mg;
        END IF;
    ELSE
        -- Strict `movement_kind` <-> `direction` matrix
        CASE NEW.movement_kind
            WHEN 'PHYSICAL_DEPOSIT_CUSTODY', 'SPOT_PURCHASE_T0', 'BULLION_QARDH_REPAY_EXACT_WEIGHT', 'RAHN_RELEASE_UNLOCK' THEN
                IF NEW.direction <> 'CREDIT' THEN
                    RAISE EXCEPTION 'BULLION_MOVEMENT_DIRECTION_MISMATCH: % must be CREDIT.', NEW.movement_kind;
                END IF;
            WHEN 'PHYSICAL_WITHDRAWAL_CUSTODY', 'SPOT_SALE_T0', 'BULLION_QARDH_DISBURSE', 'RAHN_PLEDGE_LOCK' THEN
                IF NEW.direction <> 'DEBIT' THEN
                    RAISE EXCEPTION 'BULLION_MOVEMENT_DIRECTION_MISMATCH: % must be DEBIT.', NEW.movement_kind;
                END IF;
            ELSE
                RAISE EXCEPTION 'BULLION_MOVEMENT_DIRECTION_MISMATCH: unknown movement_kind %.', NEW.movement_kind;
        END CASE;

        IF NEW.movement_kind = 'RAHN_PLEDGE_LOCK' THEN
            IF v_acct.account_kind = 'PENITIPAN_ALLOCATED_OBS' THEN
                RAISE EXCEPTION 'BULLION_PENITIPAN_NON_REHYPOTHECATABLE: Penitipan Emas (912100) cannot be pledged (POJK 17/2024 Pasal 17).';
            END IF;
            IF NEW.approval_ticket_id IS NULL OR NOT platform_ops.fn_approval_ticket_is_approved(NEW.approval_ticket_id) THEN
                RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: RAHN_PLEDGE_LOCK requires approved approval_ticket_id.';
            END IF;
            IF (v_new_total - v_new_pledged) < NEW.fine_weight_mg THEN
                RAISE EXCEPTION 'BULLION_INSUFFICIENT_AVAILABLE_WEIGHT: available % mg < lock % mg.',
                    (v_new_total - v_new_pledged), NEW.fine_weight_mg;
            END IF;
            v_new_pledged := v_new_pledged + NEW.fine_weight_mg;
        ELSIF NEW.movement_kind = 'RAHN_RELEASE_UNLOCK' THEN
            IF NEW.approval_ticket_id IS NULL OR NOT platform_ops.fn_approval_ticket_is_approved(NEW.approval_ticket_id) THEN
                RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: RAHN_RELEASE_UNLOCK requires approved approval_ticket_id.';
            END IF;
            IF v_new_pledged < NEW.fine_weight_mg THEN
                RAISE EXCEPTION 'BULLION_EXCESS_UNLOCK: pledged % mg < unlock % mg.', v_new_pledged, NEW.fine_weight_mg;
            END IF;
            v_new_pledged := v_new_pledged - NEW.fine_weight_mg;
        ELSIF NEW.movement_kind = 'PHYSICAL_WITHDRAWAL_CUSTODY' THEN
            IF NEW.approval_ticket_id IS NULL OR NOT platform_ops.fn_approval_ticket_is_approved(NEW.approval_ticket_id) THEN
                RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: PHYSICAL_WITHDRAWAL_CUSTODY requires approved approval_ticket_id.';
            END IF;
            IF (v_new_total - v_new_pledged) < NEW.fine_weight_mg THEN
                RAISE EXCEPTION 'BULLION_INSUFFICIENT_WEIGHT: available % mg < debit % mg.',
                    (v_new_total - v_new_pledged), NEW.fine_weight_mg;
            END IF;
            v_new_total := v_new_total - NEW.fine_weight_mg;
        ELSIF NEW.direction = 'CREDIT' THEN
            v_new_total := v_new_total + NEW.fine_weight_mg;
        ELSE
            IF (v_new_total - v_new_pledged) < NEW.fine_weight_mg THEN
                RAISE EXCEPTION 'BULLION_INSUFFICIENT_WEIGHT: available % mg < debit % mg.',
                    (v_new_total - v_new_pledged), NEW.fine_weight_mg;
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
    RETURN NEW;
END;
$$;

-- ============================================================================
-- PART C: HARDENING `Slice 015` (`party` & `platform_ops`)
-- ============================================================================

-- C.1 Cascade `ltree` child paths on `party.client_groups` reparenting + delete locks
CREATE OR REPLACE FUNCTION party.fn_cascade_client_group_paths()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = party, extensions, pg_catalog
AS $$
BEGIN
    UPDATE party.client_groups
    SET updated_at = clock_timestamp()
    WHERE parent_group_id = NEW.group_id;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_client_group_cascade_path ON party.client_groups;
CREATE TRIGGER trg_client_group_cascade_path
    AFTER UPDATE ON party.client_groups
    FOR EACH ROW
    WHEN (OLD.group_path IS DISTINCT FROM NEW.group_path)
    EXECUTE FUNCTION party.fn_cascade_client_group_paths();

DROP TRIGGER IF EXISTS trg_client_group_no_delete ON party.client_groups;
CREATE TRIGGER trg_client_group_no_delete
    BEFORE DELETE ON party.client_groups
    FOR EACH ROW EXECUTE FUNCTION party.fn_block_audit_erasure();

DROP TRIGGER IF EXISTS trg_party_rel_no_delete ON party.party_relationships;
CREATE TRIGGER trg_party_rel_no_delete
    BEFORE DELETE ON party.party_relationships
    FOR EACH ROW EXECUTE FUNCTION party.fn_block_audit_erasure();

-- Allow branch RMs to see incoming relationships where `to_party_id` is in their visible branch scope
DROP POLICY IF EXISTS p_prel_parent ON party.party_relationships;
CREATE POLICY p_prel_parent ON party.party_relationships AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (
    SELECT 1 FROM party.parties p
    WHERE p.party_id = party.party_relationships.from_party_id
       OR p.party_id = party.party_relationships.to_party_id
));

-- C.2 Validate `error_report_doc_id` on `platform_ops.bulk_import_jobs`
CREATE OR REPLACE FUNCTION platform_ops.fn_sync_bulk_import()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = platform_ops, ref_data, doc_registry, extensions, pg_catalog
AS $$
BEGIN
    SELECT o.org_path, o.jurisdiction_code INTO NEW.home_org_path, NEW.jurisdiction_code
    FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN RAISE EXCEPTION 'OFFICE_NOT_FOUND: %', NEW.office_code; END IF;
    IF NOT doc_registry.fn_document_exists(NEW.source_doc_id) THEN
        RAISE EXCEPTION 'SOURCE_DOC_REQUIRED: bulk import requires valid source_doc_id.';
    END IF;
    IF NEW.error_report_doc_id IS NOT NULL AND NOT doc_registry.fn_document_exists(NEW.error_report_doc_id) THEN
        RAISE EXCEPTION 'ERROR_REPORT_DOC_INVALID: error_report_doc_id % does not exist.', NEW.error_report_doc_id;
    END IF;
    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

-- C.3 `platform_ops.user_notifications`: verify `(user_id, staff_id)` pair + immutable content + auto `read_at`
CREATE OR REPLACE FUNCTION security_iam.fn_trg_verify_user_staff_pair(
    p_user_id  UUID,
    p_staff_id UUID
)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = security_iam, pg_catalog
AS $$
BEGIN
    IF pg_catalog.pg_trigger_depth() = 0 THEN
        RAISE EXCEPTION 'DIRECT_CALL_FORBIDDEN: fn_trg_verify_user_staff_pair is trigger-only.'
            USING ERRCODE = 'insufficient_privilege';
    END IF;
    RETURN EXISTS (
        SELECT 1
        FROM security_iam.app_users u
        WHERE u.user_id = p_user_id
          AND u.staff_id = p_staff_id
    );
END;
$$;

REVOKE ALL ON FUNCTION security_iam.fn_trg_verify_user_staff_pair(UUID, UUID)
    FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION security_iam.fn_trg_verify_user_staff_pair(UUID, UUID)
    TO app_core_runtime, service_role, postgres;

CREATE OR REPLACE FUNCTION platform_ops.fn_sync_notif_office()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = platform_ops, ref_data, security_iam, extensions, pg_catalog
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NOT security_iam.fn_trg_verify_user_staff_pair(NEW.recipient_user_id, NEW.recipient_staff_id) THEN
            RAISE EXCEPTION 'NOTIFICATION_USER_STAFF_MISMATCH: user_id % does not belong to staff_id %.',
                NEW.recipient_user_id, NEW.recipient_staff_id;
        END IF;
        SELECT o.org_path INTO NEW.home_org_path FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
        IF NOT FOUND THEN RAISE EXCEPTION 'OFFICE_NOT_FOUND: %', NEW.office_code; END IF;
    ELSIF TG_OP = 'UPDATE' THEN
        IF NEW.recipient_user_id  IS DISTINCT FROM OLD.recipient_user_id
           OR NEW.recipient_staff_id IS DISTINCT FROM OLD.recipient_staff_id
           OR NEW.office_code        IS DISTINCT FROM OLD.office_code
           OR NEW.severity           IS DISTINCT FROM OLD.severity
           OR NEW.category           IS DISTINCT FROM OLD.category
           OR NEW.title              IS DISTINCT FROM OLD.title
           OR NEW.message_body       IS DISTINCT FROM OLD.message_body THEN
            RAISE EXCEPTION 'NOTIFICATION_CONTENT_IMMUTABLE: only is_read and read_at may be updated.';
        END IF;
        IF NEW.is_read = TRUE AND NEW.read_at IS NULL THEN
            NEW.read_at := clock_timestamp();
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_notif_sync ON platform_ops.user_notifications;
CREATE TRIGGER trg_notif_sync
    BEFORE INSERT OR UPDATE ON platform_ops.user_notifications
    FOR EACH ROW EXECUTE FUNCTION platform_ops.fn_sync_notif_office();

COMMIT;
