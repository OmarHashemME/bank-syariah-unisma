-- ============================================================================
-- SLICE 013: `treasury` — UNIT 07 (9/9 Fineract Share/Member Equity Tables)
--            + ISLAMIC UNIT CLASSES (BUS / Koperasi / Mudharabah / Musyarakah /
--            CWLS / AT1 Sukuk) + HAMILTON DIVIDENDS + `6C.8–6C.14` SUKUK &
--            PORTFOLIO TRANSFER HOOK (Anti-`Bai' al-Dayn` Firewall)
--
-- Adds:
--   - 2 tables in `T2 product_factory` (23 -> 25)
--   - 8 tables in `T4 treasury` (0 -> 8)
--   - Total new tables: 10 (all ENABLE + FORCE RLS)
--
-- Strict Acyclic DAG & Zero-Regression Laws:
--   - ZERO FKs leaving `treasury` or `product_factory` toward `accounting`,
--     `market_intel`, or `reporting`.
--   - ZERO inserts into `batch_jobs`, `cob_business_steps`, `roles`, `offices`.
--   - ZERO FLOAT/REAL/DOUBLE; money strictly `BIGINT` minor units.
--   - Uses exact verified `BAI_AL_DAYN` rule from `ref_data.evaluate_sharia_policy`.
-- ============================================================================

BEGIN;
SET LOCAL search_path = treasury, product_factory, extensions, public, pg_catalog;

GRANT USAGE ON SCHEMA treasury TO app_core_runtime, postgres, service_role;

-- ============================================================================
-- SECTION 0: SCHEMA-LOCAL HELPERS (AUDIT ERASURE GUARD + OFFICE/PATH SYNC)
-- ============================================================================

CREATE OR REPLACE FUNCTION treasury.fn_block_audit_erasure()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = treasury, pg_catalog
AS $$
BEGIN
    RAISE EXCEPTION 'NO_AUDIT_ERASURE: %.% is immutable / append-only (% blocked).',
        TG_TABLE_SCHEMA, TG_TABLE_NAME, TG_OP
        USING ERRCODE = 'insufficient_privilege';
END;
$$;

CREATE OR REPLACE FUNCTION treasury.fn_sync_office_path()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = treasury, ref_data, extensions, pg_catalog
AS $$
BEGIN
    SELECT o.org_path, o.jurisdiction_code
    INTO NEW.home_org_path, NEW.jurisdiction_code
    FROM ref_data.offices o
    WHERE o.office_code = NEW.office_code;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', NEW.office_code;
    END IF;
    RETURN NEW;
END;
$$;

-- Trigger-only helper to verify linked deposit account owner & currency under FORCE RLS
CREATE OR REPLACE FUNCTION funding.fn_trg_verify_deposit_owner_currency(
    p_account_id    UUID,
    p_party_id      UUID,
    p_currency_code TEXT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = funding, pg_catalog
AS $$
BEGIN
    IF pg_catalog.pg_trigger_depth() = 0 THEN
        RAISE EXCEPTION 'DIRECT_CALL_FORBIDDEN: fn_trg_verify_deposit_owner_currency is trigger-only.'
            USING ERRCODE = 'insufficient_privilege';
    END IF;
    RETURN EXISTS (
        SELECT 1
        FROM funding.deposit_accounts da
        WHERE da.account_id = p_account_id
          AND da.party_id = p_party_id
          AND da.currency_code = p_currency_code
    );
END;
$$;

-- Trigger-only helper to verify settlement deposit txn matches account/amount/direction
CREATE OR REPLACE FUNCTION funding.fn_trg_verify_equity_deposit_txn(
    p_txn_id     UUID,
    p_account_id UUID,
    p_party_id   UUID,
    p_currency   TEXT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = funding, pg_catalog
AS $$
BEGIN
    IF pg_catalog.pg_trigger_depth() = 0 THEN
        RAISE EXCEPTION 'DIRECT_CALL_FORBIDDEN: fn_trg_verify_equity_deposit_txn is trigger-only.'
            USING ERRCODE = 'insufficient_privilege';
    END IF;
    RETURN EXISTS (
        SELECT 1
        FROM funding.deposit_transactions dt
        JOIN funding.deposit_accounts da ON da.account_id = dt.account_id
        WHERE dt.txn_id = p_txn_id
          AND da.party_id = p_party_id
          AND dt.currency_code = p_currency
          AND (p_account_id IS NULL OR dt.account_id = p_account_id)
    );
END;
$$;

-- Trigger-only helper to resolve contract type + office policy profile for `Bai' al-Dayn` check
CREATE OR REPLACE FUNCTION financing.fn_trg_get_contract_transfer_meta(p_contract_id UUID)
RETURNS TABLE (
    sharia_contract_type TEXT,
    policy_profile_code  TEXT,
    office_code          TEXT,
    currency_code        TEXT
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = financing, pg_catalog
AS $$
BEGIN
    IF pg_catalog.pg_trigger_depth() = 0 THEN
        RAISE EXCEPTION 'DIRECT_CALL_FORBIDDEN: fn_trg_get_contract_transfer_meta is trigger-only.'
            USING ERRCODE = 'insufficient_privilege';
    END IF;
    RETURN QUERY
    SELECT c.sharia_contract_type, c.sharia_policy_profile_code, c.office_code, c.currency_code
    FROM financing.contracts c
    WHERE c.contract_id = p_contract_id;
END;
$$;

-- ============================================================================
-- SECTION 1: `T2 product_factory` (2 NEW TABLES: 7A.1 & 7A.2)
-- ============================================================================

-- 1.1 `product_factory.equity_and_unit_classes` (7A.1)
CREATE TABLE IF NOT EXISTS product_factory.equity_and_unit_classes (
    unit_class_id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    class_code              TEXT NOT NULL UNIQUE CHECK (class_code ~ '^[A-Z0-9_-]+$'),
    short_name              TEXT NOT NULL UNIQUE CHECK (char_length(short_name) <= 16),
    display_name            TEXT NOT NULL,
    jurisdiction_code       TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    currency_code           TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    unit_class_kind         TEXT NOT NULL CHECK (unit_class_kind IN (
                                'BUS_COMMON_EQUITY',
                                'KOPERASI_MEMBER_EQUITY',
                                'MUDHARABAH_INVESTMENT_UNIT',
                                'MUSYARAKAH_POOL_UNIT',
                                'CASH_WAQF_CERTIFICATE_CWLS',
                                'AT1_PERPETUAL_SUKUK'
                            )),
    is_guaranteed_return    BOOLEAN NOT NULL DEFAULT FALSE CHECK (is_guaranteed_return = FALSE),
    is_redeemable_principal BOOLEAN NOT NULL DEFAULT TRUE,
    par_value_minor         BIGINT NOT NULL CHECK (par_value_minor > 0),
    total_authorized_units  BIGINT NOT NULL CHECK (total_authorized_units > 0),
    total_issued_units      BIGINT NOT NULL DEFAULT 0 CHECK (
                                total_issued_units >= 0 AND total_issued_units <= total_authorized_units
                            ),
    min_units_per_holder    BIGINT NOT NULL DEFAULT 1 CHECK (min_units_per_holder >= 1),
    max_units_per_holder    BIGINT CHECK (max_units_per_holder IS NULL OR max_units_per_holder >= min_units_per_holder),
    lockin_period_days      INT NOT NULL DEFAULT 0 CHECK (lockin_period_days >= 0),
    holder_visibility_rights JSONB NOT NULL DEFAULT '{"can_view_nav": true, "can_view_impact_report": true, "can_view_dividends": true}'::JSONB,
    capital_gl_code         TEXT NOT NULL, -- Logical GL pointer (zero FK to accounting!)
    premium_gl_code         TEXT,
    dividend_gl_code        TEXT NOT NULL,
    dps_approval_doc_id     UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    dps_approved_by_staff_id UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    status                  TEXT NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT', 'PENDING_DPS', 'ACTIVE', 'RETIRED')),
    created_at              TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at              TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_cwls_perpetual_gl CHECK (
        unit_class_kind <> 'CASH_WAQF_CERTIFICATE_CWLS'
        OR (is_redeemable_principal = FALSE AND capital_gl_code = '263100' AND dividend_gl_code = '263200')
    ),
    CONSTRAINT chk_at1_non_redeemable CHECK (
        unit_class_kind <> 'AT1_PERPETUAL_SUKUK'
        OR (is_redeemable_principal = FALSE AND capital_gl_code = '412100')
    )
);

COMMENT ON TABLE product_factory.equity_and_unit_classes IS
    'فئات الأسهم والوحدات الشرعية (بديل m_share_product): تدعم أسهم البنك وحصص التعاونية ووحدات المضاربة/المشاركة وشهادات الوقف CWLS وصكوك AT1، مع حظر قاطع للعائد المضمون (is_guaranteed_return = FALSE) وبوابة اعتماد DPS.';

CREATE OR REPLACE FUNCTION product_factory.fn_guard_equity_unit_class()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = product_factory, doc_registry, security_iam, pg_catalog
AS $$
BEGIN
    IF NEW.status = 'ACTIVE' THEN
        IF NEW.dps_approval_doc_id IS NULL OR NOT doc_registry.fn_document_exists(NEW.dps_approval_doc_id) THEN
            RAISE EXCEPTION 'DPS_APPROVAL_DOC_REQUIRED: activating unit class % requires valid dps_approval_doc_id.', NEW.class_code;
        END IF;
        IF NOT security_iam.fn_staff_has_active_role(NEW.dps_approved_by_staff_id, 'DPS_SC_MEM') THEN
            RAISE EXCEPTION 'DPS_ROLE_REQUIRED: activating unit class % requires active DPS_SC_MEM approval.', NEW.class_code;
        END IF;
    END IF;
    IF TG_OP = 'UPDATE' THEN
        NEW.updated_at := clock_timestamp();
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_equity_unit_class_guard ON product_factory.equity_and_unit_classes;
CREATE TRIGGER trg_equity_unit_class_guard
    BEFORE INSERT OR UPDATE ON product_factory.equity_and_unit_classes
    FOR EACH ROW EXECUTE FUNCTION product_factory.fn_guard_equity_unit_class();

-- 1.2 `product_factory.equity_share_class_charges` (7A.2)
CREATE TABLE IF NOT EXISTS product_factory.equity_share_class_charges (
    unit_class_id UUID NOT NULL REFERENCES product_factory.equity_and_unit_classes(unit_class_id) ON DELETE RESTRICT,
    charge_code   TEXT NOT NULL REFERENCES product_factory.charge_definitions(charge_code) ON DELETE RESTRICT,
    applies_on    TEXT NOT NULL CHECK (applies_on IN ('SUBSCRIPTION', 'REDEMPTION', 'TRANSFER')),
    created_at    TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (unit_class_id, charge_code, applies_on)
);

CREATE OR REPLACE FUNCTION product_factory.fn_guard_equity_class_charge()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = product_factory, pg_catalog
AS $$
DECLARE
    v_uc product_factory.equity_and_unit_classes%ROWTYPE;
    v_ch product_factory.charge_definitions%ROWTYPE;
BEGIN
    SELECT * INTO v_uc FROM product_factory.equity_and_unit_classes WHERE unit_class_id = NEW.unit_class_id;
    SELECT * INTO v_ch FROM product_factory.charge_definitions WHERE charge_code = NEW.charge_code;

    IF v_ch.jurisdiction_code <> v_uc.jurisdiction_code OR v_ch.currency_code <> v_uc.currency_code THEN
        RAISE EXCEPTION 'CHARGE_SCOPE_MISMATCH: charge % (% / %) <> unit class % (% / %).',
            NEW.charge_code, v_ch.jurisdiction_code, v_ch.currency_code,
            v_uc.class_code, v_uc.jurisdiction_code, v_uc.currency_code;
    END IF;
    IF v_ch.charge_sharia_kind <> 'UJRAH_SERVICE' THEN
        RAISE EXCEPTION 'EQUITY_CHARGE_UJRAH_ONLY: equity/unit class charges must be UJRAH_SERVICE (got %).',
            v_ch.charge_sharia_kind;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_equity_class_charge_guard ON product_factory.equity_share_class_charges;
CREATE TRIGGER trg_equity_class_charge_guard
    BEFORE INSERT OR UPDATE ON product_factory.equity_share_class_charges
    FOR EACH ROW EXECUTE FUNCTION product_factory.fn_guard_equity_class_charge();

-- ============================================================================
-- SECTION 2: `T4 treasury` (8 NEW TABLES: 7A.3–7A.9 + 6C.8–6C.14)
-- ============================================================================

-- 2.1 `treasury.equity_share_valuations` (7A.3 — Append-Only NAV History)
CREATE TABLE IF NOT EXISTS treasury.equity_share_valuations (
    valuation_id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    unit_class_id        UUID NOT NULL REFERENCES product_factory.equity_and_unit_classes(unit_class_id) ON DELETE RESTRICT,
    jurisdiction_code    TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    effective_date       DATE NOT NULL,
    nav_per_unit_minor   BIGINT NOT NULL CHECK (nav_per_unit_minor > 0),
    currency_code        TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    valuation_method     TEXT NOT NULL CHECK (valuation_method IN (
                             'BOOK_VALUE_NAV', 'MARKET_EXCHANGE', 'INDEPENDENT_APPRAISAL', 'PAR_FIXED'
                         )),
    evidence_doc_id      UUID NOT NULL REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    recorded_by_staff_id UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    approval_ticket_id   UUID REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (unit_class_id, effective_date)
);

CREATE OR REPLACE FUNCTION treasury.fn_guard_equity_valuation()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = treasury, product_factory, doc_registry, pg_catalog
AS $$
DECLARE v_uc product_factory.equity_and_unit_classes%ROWTYPE;
BEGIN
    SELECT * INTO v_uc FROM product_factory.equity_and_unit_classes WHERE unit_class_id = NEW.unit_class_id;
    IF NEW.currency_code <> v_uc.currency_code THEN
        RAISE EXCEPTION 'VALUATION_CURRENCY_MISMATCH: expected %, got %.', v_uc.currency_code, NEW.currency_code;
    END IF;
    NEW.jurisdiction_code := v_uc.jurisdiction_code;
    IF NOT doc_registry.fn_document_exists(NEW.evidence_doc_id) THEN
        RAISE EXCEPTION 'EVIDENCE_DOC_REQUIRED: valuation requires valid evidence_doc_id.';
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_eq_val_guard ON treasury.equity_share_valuations;
CREATE TRIGGER trg_eq_val_guard
    BEFORE INSERT ON treasury.equity_share_valuations
    FOR EACH ROW EXECUTE FUNCTION treasury.fn_guard_equity_valuation();

DROP TRIGGER IF EXISTS trg_eq_val_immutable ON treasury.equity_share_valuations;
CREATE TRIGGER trg_eq_val_immutable
    BEFORE UPDATE OR DELETE ON treasury.equity_share_valuations
    FOR EACH ROW EXECUTE FUNCTION treasury.fn_block_audit_erasure();

-- As-of NAV resolver (fixes Fineract `businessDate` vs `closedDate` pricing bug!)
CREATE OR REPLACE FUNCTION treasury.fn_get_nav_as_of(
    p_unit_class_id UUID,
    p_as_of_date    DATE
)
RETURNS BIGINT
LANGUAGE sql
STABLE
SET search_path = treasury, product_factory, pg_catalog
AS $$
    SELECT COALESCE(
        (SELECT v.nav_per_unit_minor
         FROM treasury.equity_share_valuations v
         WHERE v.unit_class_id = p_unit_class_id
           AND v.effective_date <= p_as_of_date
         ORDER BY v.effective_date DESC, v.created_at DESC
         LIMIT 1),
        (SELECT u.par_value_minor
         FROM product_factory.equity_and_unit_classes u
         WHERE u.unit_class_id = p_unit_class_id)
    );
$$;

-- 2.2 `treasury.shareholder_accounts` (7A.4 — UNIQUE account_no!)
CREATE TABLE IF NOT EXISTS treasury.shareholder_accounts (
    share_account_id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    account_no                TEXT NOT NULL UNIQUE CHECK (char_length(account_no) BETWEEN 6 AND 34),
    unit_class_id             UUID NOT NULL REFERENCES product_factory.equity_and_unit_classes(unit_class_id) ON DELETE RESTRICT,
    party_id                  UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    linked_deposit_account_id UUID REFERENCES funding.deposit_accounts(account_id) ON DELETE RESTRICT,
    office_code               TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path             extensions.ltree NOT NULL,
    jurisdiction_code         TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    currency_code             TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    status                    TEXT NOT NULL DEFAULT 'SUBMITTED' CHECK (status IN (
                                  'SUBMITTED', 'APPROVED', 'ACTIVE', 'CLOSED', 'REJECTED'
                              )),
    approved_units            BIGINT NOT NULL DEFAULT 0 CHECK (approved_units >= 0),
    pending_units             BIGINT NOT NULL DEFAULT 0 CHECK (pending_units >= 0),
    activated_on              DATE,
    closed_on                 DATE,
    opened_by_staff_id        UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    approval_ticket_id        UUID REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    version                   INT NOT NULL DEFAULT 1 CHECK (version >= 1),
    created_at                TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_sh_acct_dates CHECK (closed_on IS NULL OR activated_on IS NULL OR closed_on >= activated_on)
);

CREATE INDEX IF NOT EXISTS idx_sh_acct_path_gist ON treasury.shareholder_accounts USING GIST (home_org_path);
CREATE INDEX IF NOT EXISTS idx_sh_acct_class_party ON treasury.shareholder_accounts (unit_class_id, party_id);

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

    IF security_iam.fn_staff_is_self_dealing_party(NEW.opened_by_staff_id, NEW.party_id) THEN
        RAISE EXCEPTION 'SELF_DEALING_CIF_BLOCKED: staff % cannot open shareholder account for own/related CIF.',
            NEW.opened_by_staff_id;
    END IF;

    IF NEW.linked_deposit_account_id IS NOT NULL
       AND NOT funding.fn_trg_verify_deposit_owner_currency(NEW.linked_deposit_account_id, NEW.party_id, NEW.currency_code) THEN
        RAISE EXCEPTION 'LINKED_DEPOSIT_MISMATCH: linked deposit account must belong to same party and currency.';
    END IF;

    IF (TG_OP = 'INSERT' AND NEW.status IN ('ACTIVE', 'CLOSED'))
       OR (TG_OP = 'UPDATE' AND OLD.status IS DISTINCT FROM NEW.status AND NEW.status IN ('ACTIVE', 'CLOSED')) THEN
        IF NEW.approval_ticket_id IS NULL OR NOT platform_ops.fn_approval_ticket_is_approved(NEW.approval_ticket_id) THEN
            RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: transitioning shareholder account to % requires approved approval_ticket_id.',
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

DROP TRIGGER IF EXISTS trg_sh_acct_guard ON treasury.shareholder_accounts;
CREATE TRIGGER trg_sh_acct_guard
    BEFORE INSERT OR UPDATE ON treasury.shareholder_accounts
    FOR EACH ROW EXECUTE FUNCTION treasury.fn_guard_shareholder_account();

DROP TRIGGER IF EXISTS trg_sh_acct_no_delete ON treasury.shareholder_accounts;
CREATE TRIGGER trg_sh_acct_no_delete
    BEFORE DELETE ON treasury.shareholder_accounts
    FOR EACH ROW EXECUTE FUNCTION treasury.fn_block_audit_erasure();

-- 2.3 `treasury.shareholder_transactions` (7A.5 — Append-Only, Linked Deposit Settlement!)
CREATE TABLE IF NOT EXISTS treasury.shareholder_transactions (
    txn_id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    share_account_id          UUID NOT NULL REFERENCES treasury.shareholder_accounts(share_account_id) ON DELETE RESTRICT,
    txn_type                  TEXT NOT NULL CHECK (txn_type IN (
                                  'SUBSCRIPTION_REQUEST', 'SUBSCRIPTION_APPROVE', 'SUBSCRIPTION_REJECT',
                                  'REDEMPTION_SETTLE', 'CHARGE_PAYMENT', 'REVERSAL'
                              )),
    units                     BIGINT NOT NULL CHECK (units > 0),
    unit_price_minor          BIGINT NOT NULL CHECK (unit_price_minor > 0),
    gross_amount_minor        BIGINT NOT NULL CHECK (gross_amount_minor = units * unit_price_minor),
    fee_amount_minor          BIGINT NOT NULL DEFAULT 0 CHECK (fee_amount_minor >= 0),
    net_amount_minor          BIGINT NOT NULL CHECK (net_amount_minor >= 0),
    business_date             DATE NOT NULL,
    settlement_deposit_txn_id UUID REFERENCES funding.deposit_transactions(txn_id) ON DELETE RESTRICT,
    reverses_txn_id           UUID REFERENCES treasury.shareholder_transactions(txn_id) ON DELETE RESTRICT,
    gl_batch_ref_id           BIGINT, -- Logical GL pointer (zero FK to accounting!)
    idempotency_key           TEXT NOT NULL UNIQUE CHECK (char_length(idempotency_key) BETWEEN 1 AND 255),
    recorded_by_staff_id      UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    approval_ticket_id        UUID REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    created_at                TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_sh_txn_reversal_ref CHECK (txn_type <> 'REVERSAL' OR reverses_txn_id IS NOT NULL)
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_sh_txn_single_reversal
    ON treasury.shareholder_transactions (reverses_txn_id)
    WHERE reverses_txn_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_sh_txn_acct_date ON treasury.shareholder_transactions (share_account_id, business_date);

CREATE OR REPLACE FUNCTION treasury.fn_apply_shareholder_transaction()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = treasury, product_factory, funding, platform_ops, pg_catalog
AS $$
DECLARE
    v_acct treasury.shareholder_accounts%ROWTYPE;
    v_uc   product_factory.equity_and_unit_classes%ROWTYPE;
BEGIN
    SELECT * INTO v_acct
    FROM treasury.shareholder_accounts
    WHERE share_account_id = NEW.share_account_id
    FOR UPDATE;

    SELECT * INTO v_uc
    FROM product_factory.equity_and_unit_classes
    WHERE unit_class_id = v_acct.unit_class_id
    FOR UPDATE;

    IF v_acct.status NOT IN ('ACTIVE', 'APPROVED') AND NEW.txn_type NOT IN ('SUBSCRIPTION_REQUEST', 'SUBSCRIPTION_REJECT') THEN
        RAISE EXCEPTION 'SHARE_ACCOUNT_NOT_ACTIVE: account % is %.', v_acct.account_no, v_acct.status;
    END IF;

    CASE NEW.txn_type
        WHEN 'SUBSCRIPTION_REQUEST' THEN
            UPDATE treasury.shareholder_accounts
            SET pending_units = pending_units + NEW.units
            WHERE share_account_id = v_acct.share_account_id;

        WHEN 'SUBSCRIPTION_APPROVE' THEN
            IF NEW.approval_ticket_id IS NULL OR NOT platform_ops.fn_approval_ticket_is_approved(NEW.approval_ticket_id) THEN
                RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: SUBSCRIPTION_APPROVE requires approved approval_ticket_id.';
            END IF;
            IF NEW.settlement_deposit_txn_id IS NULL
               OR NOT funding.fn_trg_verify_equity_deposit_txn(NEW.settlement_deposit_txn_id, v_acct.linked_deposit_account_id, v_acct.party_id, v_acct.currency_code) THEN
                RAISE EXCEPTION 'SETTLEMENT_DEPOSIT_TXN_REQUIRED: SUBSCRIPTION_APPROVE must link valid deposit settlement txn for party.';
            END IF;
            IF v_acct.pending_units < NEW.units THEN
                RAISE EXCEPTION 'INSUFFICIENT_PENDING_UNITS: pending % < approved %.', v_acct.pending_units, NEW.units;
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
            IF NOT v_uc.is_redeemable_principal THEN
                RAISE EXCEPTION 'SHARIA_WAQF_REDEMPTION_FORBIDDEN: unit class % (%) principal is non-redeemable / perpetual.',
                    v_uc.class_code, v_uc.unit_class_kind;
            END IF;
            IF NEW.approval_ticket_id IS NULL OR NOT platform_ops.fn_approval_ticket_is_approved(NEW.approval_ticket_id) THEN
                RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: REDEMPTION_SETTLE requires approved approval_ticket_id.';
            END IF;
            IF NEW.settlement_deposit_txn_id IS NULL
               OR NOT funding.fn_trg_verify_equity_deposit_txn(NEW.settlement_deposit_txn_id, v_acct.linked_deposit_account_id, v_acct.party_id, v_acct.currency_code) THEN
                RAISE EXCEPTION 'SETTLEMENT_DEPOSIT_TXN_REQUIRED: REDEMPTION_SETTLE must link valid deposit settlement txn for party.';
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

        WHEN 'CHARGE_PAYMENT', 'REVERSAL' THEN
            NULL;
    END CASE;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_sh_txn_apply ON treasury.shareholder_transactions;
CREATE TRIGGER trg_sh_txn_apply
    BEFORE INSERT ON treasury.shareholder_transactions
    FOR EACH ROW EXECUTE FUNCTION treasury.fn_apply_shareholder_transaction();

DROP TRIGGER IF EXISTS trg_sh_txn_immutable ON treasury.shareholder_transactions;
CREATE TRIGGER trg_sh_txn_immutable
    BEFORE UPDATE OR DELETE ON treasury.shareholder_transactions
    FOR EACH ROW EXECUTE FUNCTION treasury.fn_block_audit_erasure();

-- 2.4 `treasury.shareholder_charges` (7A.6)
CREATE TABLE IF NOT EXISTS treasury.shareholder_charges (
    charge_id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    share_account_id   UUID NOT NULL REFERENCES treasury.shareholder_accounts(share_account_id) ON DELETE RESTRICT,
    charge_code        TEXT NOT NULL REFERENCES product_factory.charge_definitions(charge_code) ON DELETE RESTRICT,
    amount_minor       BIGINT NOT NULL CHECK (amount_minor > 0),
    paid_minor         BIGINT NOT NULL DEFAULT 0 CHECK (paid_minor >= 0 AND paid_minor <= amount_minor),
    waived_minor       BIGINT NOT NULL DEFAULT 0 CHECK (waived_minor >= 0 AND paid_minor + waived_minor <= amount_minor),
    status             TEXT NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING', 'PARTIALLY_PAID', 'PAID', 'WAIVED')),
    maker_staff_id     UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    waived_by_staff_id UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_sh_charge_waiver_4eyes CHECK (waived_by_staff_id IS NULL OR waived_by_staff_id <> maker_staff_id)
);

-- 2.5 `treasury.shareholder_charge_settlements` (7A.7 — Append-Only)
CREATE TABLE IF NOT EXISTS treasury.shareholder_charge_settlements (
    settlement_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    charge_id     UUID NOT NULL REFERENCES treasury.shareholder_charges(charge_id) ON DELETE RESTRICT,
    share_txn_id  UUID NOT NULL REFERENCES treasury.shareholder_transactions(txn_id) ON DELETE RESTRICT,
    amount_minor  BIGINT NOT NULL CHECK (amount_minor > 0),
    created_at    TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

CREATE OR REPLACE FUNCTION treasury.fn_apply_sh_charge_settlement()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = treasury, pg_catalog
AS $$
DECLARE
    v_ch treasury.shareholder_charges%ROWTYPE;
    v_new_paid BIGINT;
BEGIN
    SELECT * INTO v_ch FROM treasury.shareholder_charges WHERE charge_id = NEW.charge_id FOR UPDATE;
    v_new_paid := v_ch.paid_minor + NEW.amount_minor;
    IF v_new_paid + v_ch.waived_minor > v_ch.amount_minor THEN
        RAISE EXCEPTION 'CHARGE_OVERPAYMENT: paid % + waived % > amount %.', v_new_paid, v_ch.waived_minor, v_ch.amount_minor;
    END IF;
    UPDATE treasury.shareholder_charges
    SET paid_minor = v_new_paid,
        status     = CASE
                         WHEN v_new_paid + v_ch.waived_minor = v_ch.amount_minor THEN 'PAID'
                         ELSE 'PARTIALLY_PAID'
                     END,
        updated_at = clock_timestamp()
    WHERE charge_id = NEW.charge_id;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_sh_charge_settle ON treasury.shareholder_charge_settlements;
CREATE TRIGGER trg_sh_charge_settle
    BEFORE INSERT ON treasury.shareholder_charge_settlements
    FOR EACH ROW EXECUTE FUNCTION treasury.fn_apply_sh_charge_settlement();

DROP TRIGGER IF EXISTS trg_sh_charge_settle_immutable ON treasury.shareholder_charge_settlements;
CREATE TRIGGER trg_sh_charge_settle_immutable
    BEFORE UPDATE OR DELETE ON treasury.shareholder_charge_settlements
    FOR EACH ROW EXECUTE FUNCTION treasury.fn_block_audit_erasure();

-- 2.6 `treasury.dividend_declarations` (7A.8 — UU PT 40/2007 Capital-Preservation Gate!)
CREATE TABLE IF NOT EXISTS treasury.dividend_declarations (
    declaration_id                       UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    unit_class_id                        UUID NOT NULL REFERENCES product_factory.equity_and_unit_classes(unit_class_id) ON DELETE RESTRICT,
    jurisdiction_code                    TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    currency_code                        TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    fiscal_period_start                  DATE NOT NULL,
    fiscal_period_end                    DATE NOT NULL CHECK (fiscal_period_end >= fiscal_period_start),
    declaration_date                     DATE NOT NULL,
    distributable_profit_minor           BIGINT NOT NULL CHECK (distributable_profit_minor > 0),
    statutory_reserve_appropriated_minor BIGINT NOT NULL DEFAULT 0 CHECK (statutory_reserve_appropriated_minor >= 0),
    corporate_zakat_appropriated_minor   BIGINT NOT NULL DEFAULT 0 CHECK (corporate_zakat_appropriated_minor >= 0),
    total_declared_dividend_minor        BIGINT NOT NULL CHECK (total_declared_dividend_minor > 0),
    rups_resolution_doc_id               UUID NOT NULL REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    approval_ticket_id                   UUID NOT NULL REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    status                               TEXT NOT NULL DEFAULT 'DECLARED' CHECK (status IN (
                                             'DECLARED', 'ALLOCATED', 'PAID_OUT', 'CANCELLED'
                                         )),
    declared_by_staff_id                 UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    gl_batch_ref_id                      BIGINT,
    created_at                           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_uu_pt_capital_preservation CHECK (
        total_declared_dividend_minor
        <= distributable_profit_minor - statutory_reserve_appropriated_minor - corporate_zakat_appropriated_minor
    )
);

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
    IF NOT platform_ops.fn_approval_ticket_is_approved(NEW.approval_ticket_id) THEN
        RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: dividend declaration requires approved approval_ticket_id.';
    END IF;
    IF TG_OP = 'UPDATE' THEN
        NEW.updated_at := clock_timestamp();
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_div_decl_guard ON treasury.dividend_declarations;
CREATE TRIGGER trg_div_decl_guard
    BEFORE INSERT OR UPDATE ON treasury.dividend_declarations
    FOR EACH ROW EXECUTE FUNCTION treasury.fn_guard_dividend_declaration();

DROP TRIGGER IF EXISTS trg_div_decl_no_delete ON treasury.dividend_declarations;
CREATE TRIGGER trg_div_decl_no_delete
    BEFORE DELETE ON treasury.dividend_declarations
    FOR EACH ROW EXECUTE FUNCTION treasury.fn_block_audit_erasure();

-- 2.7 `treasury.dividend_payout_items` (7A.9 — Hamilton Largest-Remainder, Share-Days > 0!)
CREATE TABLE IF NOT EXISTS treasury.dividend_payout_items (
    payout_item_id        UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    declaration_id        UUID NOT NULL REFERENCES treasury.dividend_declarations(declaration_id) ON DELETE RESTRICT,
    share_account_id      UUID NOT NULL REFERENCES treasury.shareholder_accounts(share_account_id) ON DELETE RESTRICT,
    share_days            BIGINT NOT NULL CHECK (share_days > 0),
    entitled_amount_minor BIGINT NOT NULL CHECK (entitled_amount_minor >= 0),
    withholding_tax_minor BIGINT NOT NULL DEFAULT 0 CHECK (
                              withholding_tax_minor >= 0 AND withholding_tax_minor <= entitled_amount_minor
                          ),
    net_payout_minor      BIGINT GENERATED ALWAYS AS (entitled_amount_minor - withholding_tax_minor) STORED,
    deposit_txn_id        UUID REFERENCES funding.deposit_transactions(txn_id) ON DELETE RESTRICT,
    status                TEXT NOT NULL DEFAULT 'COMPUTED' CHECK (status IN ('COMPUTED', 'PAID', 'REVERSED')),
    gl_batch_ref_id       BIGINT,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (declaration_id, share_account_id)
);

-- Pure SQL Hamilton Largest-Remainder dividend allocator (ZERO rounding leakage!)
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
    v_floor_sum BIGINT := 0;
    v_residual  BIGINT;
    v_alloc_sum BIGINT;
    v_row_cnt   INT;
BEGIN
    SELECT * INTO v_decl
    FROM treasury.dividend_declarations
    WHERE declaration_id = p_declaration_id
    FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'DECLARATION_NOT_FOUND: %', p_declaration_id;
    END IF;
    IF v_decl.status <> 'DECLARED' THEN
        RAISE EXCEPTION 'DECLARATION_ALREADY_PROCESSED: status is % (expected DECLARED).', v_decl.status;
    END IF;
    IF jsonb_typeof(p_share_days_json) <> 'array' OR jsonb_array_length(p_share_days_json) = 0 THEN
        RAISE EXCEPTION 'INVALID_SHARE_DAYS_INPUT: expected non-empty JSON array.';
    END IF;

    SELECT COUNT(*), COALESCE(SUM(sd.share_days::NUMERIC), 0)
    INTO v_bad_days, v_sum_days
    FROM jsonb_to_recordset(p_share_days_json) AS sd(share_account_id UUID, share_days BIGINT)
    WHERE sd.share_days IS NULL OR sd.share_days <= 0 OR sd.share_account_id IS NULL;

    IF v_bad_days > 0 THEN
        RAISE EXCEPTION 'INVALID_SHARE_DAYS: every shareholder entry must have share_account_id and share_days > 0.';
    END IF;

    SELECT COALESCE(SUM(sd.share_days::NUMERIC), 0), COUNT(*)
    INTO v_sum_days, v_row_cnt
    FROM jsonb_to_recordset(p_share_days_json) AS sd(share_account_id UUID, share_days BIGINT);

    -- Reject mismatched unit classes
    IF EXISTS (
        SELECT 1
        FROM jsonb_to_recordset(p_share_days_json) AS sd(share_account_id UUID, share_days BIGINT)
        LEFT JOIN treasury.shareholder_accounts sa ON sa.share_account_id = sd.share_account_id
        WHERE sa.share_account_id IS NULL OR sa.unit_class_id <> v_decl.unit_class_id
    ) THEN
        RAISE EXCEPTION 'SHARE_ACCOUNT_CLASS_MISMATCH: one or more accounts do not belong to declaration unit_class_id.';
    END IF;

    WITH raw_calc AS (
        SELECT
            sd.share_account_id,
            sd.share_days,
            (v_decl.total_declared_dividend_minor::NUMERIC * sd.share_days::NUMERIC) AS numerator
        FROM jsonb_to_recordset(p_share_days_json) AS sd(share_account_id UUID, share_days BIGINT)
    ),
    floored AS (
        SELECT
            share_account_id,
            share_days,
            trunc(numerator / v_sum_days)::BIGINT AS floor_amt,
            mod(numerator, v_sum_days)            AS rem_num
        FROM raw_calc
    ),
    ranked AS (
        SELECT
            share_account_id,
            share_days,
            floor_amt,
            SUM(floor_amt) OVER () AS sum_floors,
            ROW_NUMBER() OVER (ORDER BY rem_num DESC, share_account_id ASC) AS rn
        FROM floored
    )
    INSERT INTO treasury.dividend_payout_items (
        declaration_id, share_account_id, share_days, entitled_amount_minor
    )
    SELECT
        p_declaration_id,
        r.share_account_id,
        r.share_days,
        r.floor_amt + CASE WHEN r.rn <= (v_decl.total_declared_dividend_minor - r.sum_floors) THEN 1 ELSE 0 END
    FROM ranked r;

    SELECT COALESCE(SUM(entitled_amount_minor), 0)
    INTO v_alloc_sum
    FROM treasury.dividend_payout_items
    WHERE declaration_id = p_declaration_id;

    IF v_alloc_sum <> v_decl.total_declared_dividend_minor THEN
        RAISE EXCEPTION 'HAMILTON_CONSERVATION_ERROR: allocated % <> declared %.',
            v_alloc_sum, v_decl.total_declared_dividend_minor;
    END IF;

    UPDATE treasury.dividend_declarations
    SET status = 'ALLOCATED', updated_at = clock_timestamp()
    WHERE declaration_id = p_declaration_id;

    RETURN v_alloc_sum;
END;
$$;

-- 2.8 `treasury.sukuk_and_pool_transfers` (6C.8–6C.14 — Anti-`Bai' al-Dayn` Firewall!)
CREATE TABLE IF NOT EXISTS treasury.sukuk_and_pool_transfers (
    transfer_id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    transfer_ref               TEXT NOT NULL UNIQUE CHECK (char_length(transfer_ref) BETWEEN 3 AND 64),
    jurisdiction_code          TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    office_code                TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path              extensions.ltree NOT NULL,
    transfer_kind              TEXT NOT NULL CHECK (transfer_kind IN (
                                   'ASSET_BACKED_SUKUK_POOL', 'HAWALA_PAR_TRANSFER', 'JOINT_FINANCING_CHANNELING'
                               )),
    external_investor_party_id UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    linked_contract_id         UUID REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    currency_code              TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    nominal_principal_minor    BIGINT NOT NULL CHECK (nominal_principal_minor > 0),
    transfer_price_minor       BIGINT NOT NULL CHECK (transfer_price_minor > 0),
    purchase_price_ratio_bps   INT NOT NULL CHECK (purchase_price_ratio_bps > 0),
    aaoifi_ss62_compliant      BOOLEAN NOT NULL DEFAULT FALSE,
    underlying_asset_doc_id    UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    dps_approved_by_staff_id   UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    approval_ticket_id         UUID REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    status                     TEXT NOT NULL DEFAULT 'PROPOSED' CHECK (status IN (
                                   'PROPOSED', 'ACTIVE', 'BUYBACK_SETTLED', 'CANCELLED'
                               )),
    gl_batch_ref_id            BIGINT,
    recorded_by_staff_id       UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    created_at                 TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                 TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

CREATE INDEX IF NOT EXISTS idx_sukuk_transfer_path_gist ON treasury.sukuk_and_pool_transfers USING GIST (home_org_path);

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
    v_pol            RECORD;
BEGIN
    SELECT o.org_path, o.jurisdiction_code, o.sharia_policy_profile_code
    INTO NEW.home_org_path, NEW.jurisdiction_code, v_office_profile
    FROM ref_data.offices o
    WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', NEW.office_code;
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

    IF NEW.transfer_kind = 'ASSET_BACKED_SUKUK_POOL' AND NEW.status = 'ACTIVE' THEN
        IF NEW.underlying_asset_doc_id IS NULL OR NOT doc_registry.fn_document_exists(NEW.underlying_asset_doc_id) THEN
            RAISE EXCEPTION 'SUKUK_ASSET_DOC_REQUIRED: active ASSET_BACKED_SUKUK_POOL requires underlying_asset_doc_id.';
        END IF;
        IF NOT security_iam.fn_staff_has_active_role(NEW.dps_approved_by_staff_id, 'DPS_SC_MEM') THEN
            RAISE EXCEPTION 'DPS_ROLE_REQUIRED: active ASSET_BACKED_SUKUK_POOL requires active DPS_SC_MEM approval.';
        END IF;
    END IF;

    -- Anti-`Bai' al-Dayn` Firewall via `ref_data.evaluate_sharia_policy(..., 'BAI_AL_DAYN', ...)`
    IF (NEW.transfer_price_minor <> NEW.nominal_principal_minor OR NEW.purchase_price_ratio_bps <> 10000)
       AND (
           NEW.transfer_kind = 'HAWALA_PAR_TRANSFER'
           OR v_contract_type IN ('MURABAHA', 'MUTAJARA', 'TAWARRUQ', 'QARDH')
       )
       AND NEW.transfer_kind <> 'ASSET_BACKED_SUKUK_POOL'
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

DROP TRIGGER IF EXISTS trg_sukuk_transfer_guard ON treasury.sukuk_and_pool_transfers;
CREATE TRIGGER trg_sukuk_transfer_guard
    BEFORE INSERT OR UPDATE ON treasury.sukuk_and_pool_transfers
    FOR EACH ROW EXECUTE FUNCTION treasury.fn_guard_sukuk_transfer();

DROP TRIGGER IF EXISTS trg_sukuk_transfer_no_delete ON treasury.sukuk_and_pool_transfers;
CREATE TRIGGER trg_sukuk_transfer_no_delete
    BEFORE DELETE ON treasury.sukuk_and_pool_transfers
    FOR EACH ROW EXECUTE FUNCTION treasury.fn_block_audit_erasure();

-- ============================================================================
-- SECTION 3: UNIVERSAL `ENABLE + FORCE RLS` & STRICT PRIVILEGE HARDENING
-- ============================================================================

DO $$
DECLARE t TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY['equity_and_unit_classes', 'equity_share_class_charges'] LOOP
        EXECUTE format('ALTER TABLE product_factory.%I ENABLE ROW LEVEL SECURITY;', t);
        EXECUTE format('ALTER TABLE product_factory.%I FORCE ROW LEVEL SECURITY;', t);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON product_factory.%I;', t);
        EXECUTE format('CREATE POLICY backend_full_access ON product_factory.%I FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);', t);
        EXECUTE format('DROP POLICY IF EXISTS r_actor_active ON product_factory.%I;', t);
        EXECUTE format('CREATE POLICY r_actor_active ON product_factory.%I AS RESTRICTIVE FOR ALL TO app_core_runtime USING ((SELECT security_iam.fn_current_actor_is_active()));', t);
    END LOOP;

    FOREACH t IN ARRAY ARRAY[
        'equity_share_valuations', 'shareholder_accounts', 'shareholder_transactions',
        'shareholder_charges', 'shareholder_charge_settlements',
        'dividend_declarations', 'dividend_payout_items', 'sukuk_and_pool_transfers'
    ] LOOP
        EXECUTE format('ALTER TABLE treasury.%I ENABLE ROW LEVEL SECURITY;', t);
        EXECUTE format('ALTER TABLE treasury.%I FORCE ROW LEVEL SECURITY;', t);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON treasury.%I;', t);
        EXECUTE format('CREATE POLICY backend_full_access ON treasury.%I FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);', t);
        EXECUTE format('DROP POLICY IF EXISTS r_actor_active ON treasury.%I;', t);
        EXECUTE format('CREATE POLICY r_actor_active ON treasury.%I AS RESTRICTIVE FOR ALL TO app_core_runtime USING ((SELECT security_iam.fn_current_actor_is_active()));', t);
    END LOOP;

    -- Explicit DENY OFFICE on office-scoped tables
    FOREACH t IN ARRAY ARRAY['shareholder_accounts', 'sukuk_and_pool_transfers'] LOOP
        EXECUTE format('DROP POLICY IF EXISTS r_deny_office ON treasury.%I;', t);
        EXECUTE format('CREATE POLICY r_deny_office ON treasury.%I AS RESTRICTIVE FOR ALL TO app_core_runtime USING (NOT (SELECT security_iam.fn_actor_denied_office(treasury.%I.office_code)));', t, t);
        EXECUTE format('DROP POLICY IF EXISTS p_office_scope ON treasury.%I;', t);
        EXECUTE format($POL$
            CREATE POLICY p_office_scope ON treasury.%I
            AS PERMISSIVE FOR SELECT TO app_core_runtime
            USING (EXISTS (
                SELECT 1
                FROM security_iam.user_role_assignments ura
                JOIN security_iam.roles r ON r.role_code = ura.role_code
                JOIN ref_data.offices ou  ON ou.office_code = ura.scoped_office_code
                WHERE ura.user_id = (SELECT security_iam.current_actor_id())
                  AND ura.role_code = (SELECT security_iam.current_active_role())
                  AND ura.status = 'ACTIVE'
                  AND now() <@ ura.valid_period
                  AND (
                      r.default_scope = 'INSTITUTION_WIDE'
                      OR (r.default_scope = 'SUBTREE'      AND treasury.%I.home_org_path <@ ou.org_path)
                      OR (r.default_scope = 'EXACT_OFFICE' AND treasury.%I.home_org_path =  ou.org_path)
                  )
            ));
        $POL$, t, t, t);
    END LOOP;

    -- Jurisdiction-scoped catalogs & declarations
    FOREACH t IN ARRAY ARRAY['equity_share_valuations', 'dividend_declarations'] LOOP
        EXECUTE format('DROP POLICY IF EXISTS p_jurisdiction_scope ON treasury.%I;', t);
        EXECUTE format($POL$
            CREATE POLICY p_jurisdiction_scope ON treasury.%I
            AS PERMISSIVE FOR SELECT TO app_core_runtime
            USING (EXISTS (
                SELECT 1
                FROM security_iam.user_role_assignments ura
                JOIN security_iam.roles r ON r.role_code = ura.role_code
                JOIN ref_data.offices ou  ON ou.office_code = ura.scoped_office_code
                WHERE ura.user_id = (SELECT security_iam.current_actor_id())
                  AND ura.role_code = (SELECT security_iam.current_active_role())
                  AND ura.status = 'ACTIVE'
                  AND now() <@ ura.valid_period
                  AND (
                      r.default_scope = 'INSTITUTION_WIDE'
                      OR ou.jurisdiction_code = treasury.%I.jurisdiction_code
                  )
            ));
        $POL$, t, t);
    END LOOP;
END;
$$;

DROP POLICY IF EXISTS p_uc_jurisdiction ON product_factory.equity_and_unit_classes;
CREATE POLICY p_uc_jurisdiction ON product_factory.equity_and_unit_classes
AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (
    SELECT 1
    FROM security_iam.user_role_assignments ura
    JOIN security_iam.roles r ON r.role_code = ura.role_code
    JOIN ref_data.offices ou  ON ou.office_code = ura.scoped_office_code
    WHERE ura.user_id = (SELECT security_iam.current_actor_id())
      AND ura.role_code = (SELECT security_iam.current_active_role())
      AND ura.status = 'ACTIVE'
      AND now() <@ ura.valid_period
      AND (r.default_scope = 'INSTITUTION_WIDE' OR ou.jurisdiction_code = product_factory.equity_and_unit_classes.jurisdiction_code)
));

DROP POLICY IF EXISTS p_ucc_parent ON product_factory.equity_share_class_charges;
CREATE POLICY p_ucc_parent ON product_factory.equity_share_class_charges
AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (
    SELECT 1 FROM product_factory.equity_and_unit_classes u
    WHERE u.unit_class_id = product_factory.equity_share_class_charges.unit_class_id
));

-- 1-hop child inheritance from `shareholder_accounts`
DROP POLICY IF EXISTS p_sh_txn_parent ON treasury.shareholder_transactions;
CREATE POLICY p_sh_txn_parent ON treasury.shareholder_transactions
AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (SELECT 1 FROM treasury.shareholder_accounts sa WHERE sa.share_account_id = treasury.shareholder_transactions.share_account_id));

DROP POLICY IF EXISTS p_sh_chg_parent ON treasury.shareholder_charges;
CREATE POLICY p_sh_chg_parent ON treasury.shareholder_charges
AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (SELECT 1 FROM treasury.shareholder_accounts sa WHERE sa.share_account_id = treasury.shareholder_charges.share_account_id));

DROP POLICY IF EXISTS p_sh_chg_settle_parent ON treasury.shareholder_charge_settlements;
CREATE POLICY p_sh_chg_settle_parent ON treasury.shareholder_charge_settlements
AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (SELECT 1 FROM treasury.shareholder_charges sc WHERE sc.charge_id = treasury.shareholder_charge_settlements.charge_id));

DROP POLICY IF EXISTS p_div_item_parent ON treasury.dividend_payout_items;
CREATE POLICY p_div_item_parent ON treasury.dividend_payout_items
AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (SELECT 1 FROM treasury.shareholder_accounts sa WHERE sa.share_account_id = treasury.dividend_payout_items.share_account_id));

GRANT SELECT ON ALL TABLES IN SCHEMA treasury, product_factory TO app_core_runtime;
GRANT ALL ON ALL TABLES IN SCHEMA treasury, product_factory TO postgres, service_role;

REVOKE ALL ON FUNCTION funding.fn_trg_verify_deposit_owner_currency(UUID, UUID, TEXT) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION funding.fn_trg_verify_deposit_owner_currency(UUID, UUID, TEXT) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION funding.fn_trg_verify_equity_deposit_txn(UUID, UUID, UUID, TEXT) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION funding.fn_trg_verify_equity_deposit_txn(UUID, UUID, UUID, TEXT) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION financing.fn_trg_get_contract_transfer_meta(UUID) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION financing.fn_trg_get_contract_transfer_meta(UUID) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION treasury.fn_get_nav_as_of(UUID, DATE) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION treasury.fn_get_nav_as_of(UUID, DATE) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION treasury.fn_allocate_dividends_hamilton(UUID, JSONB) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION treasury.fn_allocate_dividends_hamilton(UUID, JSONB) TO app_core_runtime, service_role, postgres;

COMMIT;
