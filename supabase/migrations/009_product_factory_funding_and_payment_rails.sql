-- ============================================================================
-- SLICE 009: `product_factory` (T2) + `funding` (T4) + `cash_payment` RAILS (T4)
--            + `security_iam.verify_staff_mother_maiden_name` ENUMERATION PATCH
--            (PostgreSQL 17.12 | Closes Unit 05: 35/35 + 1C.2 + 2C.5 + 2E.3)
--
-- Strict Acyclic DAG (ZERO circular FKs, ZERO FKs to `accounting`/`reporting`):
--   T2 `product_factory` -> `ref_data`, `security_iam`, `platform_ops`, `doc_registry`
--   T4 `funding`         -> `ref_data`, `security_iam`, `platform_ops`, `doc_registry`,
--                           `party`, `product_factory`
--   T4 `cash_payment`    -> `ref_data`, `security_iam`, `platform_ops`, `funding`
--
-- Non-Negotiable Laws:
--   - ZERO FLOAT for money or rates (strict BIGINT minor units & integer bps).
--   - ZERO ribawi interest or overdraft columns anywhere in `funding`.
--   - Supports ALL 6 Islamic deposit/investment contracts + PER/IRR jurisdiction gate.
--   - `deposit_transactions` strictly Append-Only; `lockInIdOrder` atomic transfers;
--     paired reversal only; month-end clamping; unified `account_holds` ledger.
--   - `ENABLE + FORCE ROW LEVEL SECURITY` on ALL 26 new tables + Arabic COMMENTs.
-- ============================================================================

BEGIN;

-- ============================================================================
-- 0. SECURITY PATCH (SLICE 004): Close BYPASSRLS Enumeration in Staff PII RPC
-- ============================================================================
CREATE OR REPLACE FUNCTION security_iam.verify_staff_mother_maiden_name(
    p_staff_id   UUID,
    p_candidate  TEXT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = security_iam, ref_data, extensions, pg_catalog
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
        FROM security_iam.staff s
        WHERE s.staff_id = p_staff_id
          AND security_iam.fn_current_actor_is_active()
          AND NOT EXISTS (
              SELECT 1
              FROM security_iam.user_permission_overrides d
              WHERE d.user_id = v_actor
                AND d.is_active = TRUE
                AND d.effect = 'DENY'
                AND d.override_type = 'OFFICE'
                AND d.target_key = s.home_office_code
                AND now() <@ d.valid_period
          )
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
                    OR (r.default_scope = 'SUBTREE'      AND s.home_org_path <@ ou.org_path)
                    OR (r.default_scope = 'EXACT_OFFICE' AND s.home_org_path =  ou.org_path)
                )
          )
    ) INTO v_visible;

    IF NOT v_visible THEN
        RETURN FALSE;
    END IF;

    SELECT mother_maiden_salted INTO v_hash
    FROM security_iam.staff_pii_vault
    WHERE staff_id = p_staff_id;

    IF v_hash IS NOT NULL THEN
        v_match := (extensions.crypt(upper(trim(p_candidate)), v_hash) = v_hash);
    END IF;

    INSERT INTO security_iam.pii_access_audit (actor_uid, active_role, target_staff, action_type, match_result)
    VALUES (v_actor, v_role, p_staff_id, 'VERIFY_MOTHER_MAIDEN_NAME', v_match);

    RETURN v_match;
END;
$$;

REVOKE ALL ON FUNCTION security_iam.verify_staff_mother_maiden_name(UUID, TEXT) FROM PUBLIC, anon, dba_maint_group;
GRANT EXECUTE ON FUNCTION security_iam.verify_staff_mother_maiden_name(UUID, TEXT) TO app_core_runtime, service_role, postgres;

-- Schema grants
GRANT USAGE ON SCHEMA product_factory, funding TO app_core_runtime, postgres, service_role;

-- ============================================================================
-- 1. TIER T2: `product_factory` (8 Tables)
-- ============================================================================

-- 1.1 `charge_definitions` (Unit 02D.1 — Fatwa 123/2018 Ta'zir -> 262100 ONLY)
CREATE TABLE IF NOT EXISTS product_factory.charge_definitions (
    charge_code          TEXT PRIMARY KEY CHECK (charge_code ~ '^[A-Z0-9_]+$'),
    jurisdiction_code    TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    currency_code        TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    charge_name          TEXT NOT NULL,
    charge_sharia_kind   TEXT NOT NULL CHECK (charge_sharia_kind IN ('UJRAH_SERVICE', 'TAZIR_CHARITY', 'TAWIDH_ACTUAL_LOSS')),
    target_gl_code       TEXT NOT NULL, -- Logical GL pointer (zero FK to accounting!)
    calculation_mode     TEXT NOT NULL CHECK (calculation_mode IN ('FLAT_MINOR', 'PERCENT_BPS')),
    default_amount_minor BIGINT CHECK (default_amount_minor IS NULL OR default_amount_minor >= 0),
    default_rate_bps     INT CHECK (default_rate_bps IS NULL OR default_rate_bps BETWEEN 0 AND 10000),
    is_active            BOOLEAN NOT NULL DEFAULT TRUE,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_charge_tazir_gl CHECK (
        charge_sharia_kind <> 'TAZIR_CHARITY' OR target_gl_code = '262100'
    )
);

COMMENT ON TABLE product_factory.charge_definitions IS
    'تعريفات الرسوم والغرامات (بديل m_charge): تفصل أجرة الخدمة الفعلية (UJRAH_SERVICE) عن غرامة التأخر الخيرية (TAZIR_CHARITY -> 262100 فقط بموجب Fatwa DSN-MUI 123/2018) والتعويض الفعلي (TAWIDH_ACTUAL_LOSS).';

-- 1.2 `deposit_products` (5A.1 — 6 Islamic Deposit/Investment Contracts + DPS Gate + PER/IRR Gate)
CREATE TABLE IF NOT EXISTS product_factory.deposit_products (
    product_id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    product_code                 TEXT NOT NULL UNIQUE CHECK (product_code ~ '^[A-Z0-9_-]+$'),
    short_name                   TEXT NOT NULL UNIQUE CHECK (char_length(short_name) <= 16),
    display_name                 TEXT NOT NULL,
    jurisdiction_code            TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    currency_code                TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    deposit_category             TEXT NOT NULL CHECK (deposit_category IN ('DEMAND_SAVINGS', 'CURRENT_GIRO', 'TERM_DEPOSIT', 'RECURRING_SAVINGS')),
    akad_type                    TEXT NOT NULL CHECK (akad_type IN (
                                     'WADIAH_YAD_DHAMANAH',
                                     'QARDH_DEPOSIT',
                                     'MUDHARABAH_MUTLAQAH',
                                     'MUDHARABAH_MUQAYYADAH',
                                     'WAKALAH_BIL_ISTITHMAR',
                                     'TAWARRUQ_COMMODITY_MURABAHA_DEPOSIT'
                                 )),
    fund_pool_code               TEXT,
    default_customer_nisbah_bps  INT CHECK (default_customer_nisbah_bps IS NULL OR default_customer_nisbah_bps BETWEEN 1 AND 9999),
    default_bank_nisbah_bps      INT CHECK (default_bank_nisbah_bps IS NULL OR default_bank_nisbah_bps BETWEEN 1 AND 9999),
    allow_discretionary_hibah    BOOLEAN NOT NULL DEFAULT FALSE,
    profit_sharing_method        TEXT NOT NULL DEFAULT 'NONE' CHECK (profit_sharing_method IN ('REVENUE_SHARING', 'PROFIT_AND_LOSS_SHARING', 'NONE')),
    uses_per_irr                 BOOLEAN NOT NULL DEFAULT FALSE,
    min_opening_balance_minor    BIGINT NOT NULL DEFAULT 0 CHECK (min_opening_balance_minor >= 0),
    min_required_balance_minor   BIGINT NOT NULL DEFAULT 0 CHECK (min_required_balance_minor >= 0),
    enforce_min_balance          BOOLEAN NOT NULL DEFAULT TRUE,
    lockin_period_days           INT NOT NULL DEFAULT 0 CHECK (lockin_period_days >= 0),
    withhold_tax                 BOOLEAN NOT NULL DEFAULT FALSE,
    tax_group_code               TEXT REFERENCES ref_data.tax_groups(tax_group_code) ON DELETE RESTRICT,
    days_to_inactive             INT NOT NULL DEFAULT 180 CHECK (days_to_inactive > 0),
    days_to_dormant              INT NOT NULL DEFAULT 365 CHECK (days_to_dormant > days_to_inactive),
    days_to_escheat_notice       INT NOT NULL DEFAULT 1825 CHECK (days_to_escheat_notice > days_to_dormant),
    control_gl_code              TEXT NOT NULL, -- Logical GL pointer (e.g. 211100 / 211400 / 311100 / 213100)
    dps_approval_doc_id          UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    dps_approved_by_staff_id     UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    status                       TEXT NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT', 'PENDING_DPS', 'ACTIVE', 'RETIRED')),
    created_at                   TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                   TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    -- Strict Fiqh parameter guards
    CONSTRAINT chk_mudharabah_nisbah_sum CHECK (
        akad_type NOT IN ('MUDHARABAH_MUTLAQAH', 'MUDHARABAH_MUQAYYADAH')
        OR (
            default_customer_nisbah_bps IS NOT NULL
            AND default_bank_nisbah_bps IS NOT NULL
            AND (default_customer_nisbah_bps + default_bank_nisbah_bps) = 10000
        )
    ),
    CONSTRAINT chk_wadiah_qardh_no_nisbah CHECK (
        akad_type NOT IN ('WADIAH_YAD_DHAMANAH', 'QARDH_DEPOSIT')
        OR (default_customer_nisbah_bps IS NULL AND default_bank_nisbah_bps IS NULL)
    ),
    CONSTRAINT chk_hibah_wadiah_only CHECK (
        allow_discretionary_hibah = FALSE OR akad_type = 'WADIAH_YAD_DHAMANAH'
    ),
    CONSTRAINT chk_product_active_needs_dps CHECK (
        status <> 'ACTIVE' OR dps_approved_by_staff_id IS NOT NULL
    )
);

COMMENT ON TABLE product_factory.deposit_products IS
    'مصنع منتجات الودائع والاستثمار الإسلامية (بديل m_savings_product): يدعم العقود الـ 6 (وديعة، قرض، مضاربة مطلقة ومقيّدة، وكالة استثمار، تورّق)، ويفرض موافقة DPS قبل التفعيل (POJK 2/2024)، ويمنع أي فائدة أو سحب على المكشوف ربوي.';

CREATE OR REPLACE FUNCTION product_factory.fn_guard_deposit_product_per_irr()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = product_factory, ref_data, pg_catalog
AS $$
DECLARE
    v_allowed BOOLEAN;
BEGIN
    IF NEW.uses_per_irr THEN
        SELECT per_irr_allowed INTO v_allowed
        FROM ref_data.jurisdictions
        WHERE jurisdiction_code = NEW.jurisdiction_code;

        IF NOT COALESCE(v_allowed, FALSE) THEN
            RAISE EXCEPTION 'PER_IRR_FORBIDDEN_IN_JURISDICTION: product % cannot enable PER/IRR in jurisdiction %.',
                NEW.product_code, NEW.jurisdiction_code;
        END IF;
    END IF;
    IF TG_OP = 'UPDATE' THEN
        NEW.updated_at := clock_timestamp();
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_deposit_products_per_irr ON product_factory.deposit_products;
CREATE TRIGGER trg_deposit_products_per_irr
    BEFORE INSERT OR UPDATE ON product_factory.deposit_products
    FOR EACH ROW EXECUTE FUNCTION product_factory.fn_guard_deposit_product_per_irr();

-- 1.3 `deposit_product_charges` (5A.2)
CREATE TABLE IF NOT EXISTS product_factory.deposit_product_charges (
    product_id   UUID NOT NULL REFERENCES product_factory.deposit_products(product_id) ON DELETE CASCADE,
    charge_code  TEXT NOT NULL REFERENCES product_factory.charge_definitions(charge_code) ON DELETE RESTRICT,
    PRIMARY KEY (product_id, charge_code)
);

-- 1.4 `nisbah_tier_charts` (5B.1 + 5B.3)
CREATE TABLE IF NOT EXISTS product_factory.nisbah_tier_charts (
    chart_id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    product_id         UUID NOT NULL REFERENCES product_factory.deposit_products(product_id) ON DELETE RESTRICT,
    chart_name         TEXT NOT NULL,
    currency_code      TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    valid_range        DATERANGE NOT NULL CHECK (NOT isempty(valid_range)),
    is_primary_amount  BOOLEAN NOT NULL DEFAULT FALSE,
    description        TEXT,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    EXCLUDE USING GIST (product_id WITH =, currency_code WITH =, valid_range WITH &&)
);

COMMENT ON TABLE product_factory.nisbah_tier_charts IS
    'جداول شرائح النسبة (بديل m_interest_rate_chart): بنطاق DATERANGE + EXCLUDE USING GIST يمنع تداخل جدولين لنفس المنتج والعملة.';

-- 1.5 `nisbah_tier_slabs` (5B.2 — strict bps sum = 10000!)
CREATE TABLE IF NOT EXISTS product_factory.nisbah_tier_slabs (
    slab_id                 UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    chart_id                UUID NOT NULL REFERENCES product_factory.nisbah_tier_charts(chart_id) ON DELETE CASCADE,
    description             TEXT,
    min_tenor_days          INT NOT NULL DEFAULT 0 CHECK (min_tenor_days >= 0),
    max_tenor_days          INT CHECK (max_tenor_days IS NULL OR max_tenor_days >= min_tenor_days),
    amount_from_minor       BIGINT NOT NULL DEFAULT 0 CHECK (amount_from_minor >= 0),
    amount_to_minor         BIGINT CHECK (amount_to_minor IS NULL OR amount_to_minor >= amount_from_minor),
    customer_nisbah_bps     INT NOT NULL CHECK (customer_nisbah_bps BETWEEN 1 AND 9999),
    bank_nisbah_bps         INT NOT NULL CHECK (bank_nisbah_bps BETWEEN 1 AND 9999),
    indicative_eqv_rate_bps INT CHECK (indicative_eqv_rate_bps IS NULL OR indicative_eqv_rate_bps BETWEEN 0 AND 10000),
    CONSTRAINT chk_slab_nisbah_sum CHECK ((customer_nisbah_bps + bank_nisbah_bps) = 10000)
);

COMMENT ON TABLE product_factory.nisbah_tier_slabs IS
    'شرائح النسبة المتدرجة حسب المدة والمبلغ (بديل m_interest_rate_slab): مجموع حصة العميل والبنك يساوي 10000 نقطة أساس بدقة تامة بلا FLOAT.';

-- 1.6 `nisbah_incentive_rules` (5B.6 — fixes Fineract typo `entiry_type` -> `entity_type`)
CREATE TABLE IF NOT EXISTS product_factory.nisbah_incentive_rules (
    incentive_id        UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    slab_id             UUID NOT NULL REFERENCES product_factory.nisbah_tier_slabs(slab_id) ON DELETE CASCADE,
    entity_type         TEXT NOT NULL CHECK (entity_type IN ('CUSTOMER_SEGMENT', 'AGE_BAND', 'LOYALTY_TIER', 'PAYROLL_LINKED')),
    attribute_name      TEXT NOT NULL,
    condition_operator  TEXT NOT NULL CHECK (condition_operator IN ('EQ', 'GTE', 'LTE', 'IN')),
    attribute_value     TEXT NOT NULL,
    incentive_kind      TEXT NOT NULL CHECK (incentive_kind IN ('NISBAH_BONUS_BPS', 'DISCRETIONARY_HIBAH_NOTE')),
    bonus_bps           INT CHECK (bonus_bps IS NULL OR bonus_bps BETWEEN 0 AND 5000)
);

-- 1.7 `term_deposit_rules` (Unit 01 1C.2a — ZERO ribawi pre-closure penalty interest!)
CREATE TABLE IF NOT EXISTS product_factory.term_deposit_rules (
    product_id                    UUID PRIMARY KEY REFERENCES product_factory.deposit_products(product_id) ON DELETE CASCADE,
    min_term_days                 INT NOT NULL CHECK (min_term_days >= 1),
    max_term_days                 INT NOT NULL CHECK (max_term_days >= min_term_days),
    term_multiple_days            INT CHECK (term_multiple_days IS NULL OR term_multiple_days >= 1),
    min_deposit_minor             BIGINT NOT NULL CHECK (min_deposit_minor > 0),
    max_deposit_minor             BIGINT CHECK (max_deposit_minor IS NULL OR max_deposit_minor >= min_deposit_minor),
    pre_closure_admin_fee_minor   BIGINT NOT NULL DEFAULT 0 CHECK (pre_closure_admin_fee_minor >= 0),
    forfeit_incomplete_period_profit BOOLEAN NOT NULL DEFAULT TRUE,
    default_aro_mode              TEXT NOT NULL DEFAULT 'NON_ARO' CHECK (default_aro_mode IN ('ARO_PRINCIPAL', 'ARO_PRINCIPAL_AND_PROFIT', 'NON_ARO'))
);

COMMENT ON TABLE product_factory.term_deposit_rules IS
    'قواعد الودائع الاستثمارية لأجل (Deposito Mudharabah — بديل m_deposit_product_term_and_preclosure): خالية تماماً من الفائدة الجزائية الربوية (pre_closure_penal_interest)، وتكتفي برسوم إدارية فعلية أو عدم احتساب ربح الفترة غير المكتملة.';

-- 1.8 `recurring_deposit_rules` (5B.7 — Tabungan Haji / Umrah / Pendidikan)
CREATE TABLE IF NOT EXISTS product_factory.recurring_deposit_rules (
    product_id                             UUID PRIMARY KEY REFERENCES product_factory.deposit_products(product_id) ON DELETE CASCADE,
    is_mandatory_installment               BOOLEAN NOT NULL DEFAULT TRUE,
    allow_partial_withdrawal               BOOLEAN NOT NULL DEFAULT FALSE,
    adjust_advance_towards_future_payments BOOLEAN NOT NULL DEFAULT TRUE,
    default_frequency                      TEXT NOT NULL DEFAULT 'MONTHLY' CHECK (default_frequency IN ('WEEKLY', 'MONTHLY', 'QUARTERLY')),
    min_installment_minor                  BIGINT NOT NULL CHECK (min_installment_minor > 0)
);

-- ============================================================================
-- 2. TIER T4: `funding` (16 Tables + Atomic Transfers & Month-End Clamping)
-- ============================================================================

CREATE OR REPLACE FUNCTION funding.fn_block_audit_erasure()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = funding, pg_catalog
AS $$
BEGIN
    RAISE EXCEPTION 'NO_AUDIT_ERASURE: % on funding.% is strictly forbidden.', TG_OP, TG_TABLE_NAME;
END;
$$;

-- 2.1 `investment_pools` (PDS Pool Foundation for Mudharabah / Wakalah!)
CREATE TABLE IF NOT EXISTS funding.investment_pools (
    pool_code          TEXT PRIMARY KEY CHECK (pool_code ~ '^[A-Z0-9_-]+$'),
    jurisdiction_code  TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    currency_code      TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    pool_name          TEXT NOT NULL,
    pool_kind          TEXT NOT NULL CHECK (pool_kind IN ('UNRESTRICTED_GENERAL', 'RESTRICTED_MUQAYYADAH', 'WAKALAH_POOL')),
    per_irr_enabled    BOOLEAN NOT NULL DEFAULT FALSE,
    per_balance_minor  BIGINT NOT NULL DEFAULT 0 CHECK (per_balance_minor >= 0),
    irr_balance_minor  BIGINT NOT NULL DEFAULT 0 CHECK (irr_balance_minor >= 0),
    is_active          BOOLEAN NOT NULL DEFAULT TRUE,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE funding.investment_pools IS
    'مجمّعات الأموال الاستثمارية (Mudharabah / Wakalah Pools): الأساس الشرعي لتوزيع الأرباح (PDS) بحسب الإيراد الفعلي والرصيد اليومي الموزون، مع احتياطي PER/IRR المقيّد بالدول المسموح بها فقط (ID/BH).';

CREATE OR REPLACE FUNCTION funding.fn_guard_pool_per_irr()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = funding, ref_data, pg_catalog
AS $$
DECLARE
    v_allowed BOOLEAN;
BEGIN
    IF NEW.per_irr_enabled THEN
        SELECT per_irr_allowed INTO v_allowed
        FROM ref_data.jurisdictions
        WHERE jurisdiction_code = NEW.jurisdiction_code;

        IF NOT COALESCE(v_allowed, FALSE) THEN
            RAISE EXCEPTION 'PER_IRR_FORBIDDEN_IN_JURISDICTION: pool % cannot enable PER/IRR in jurisdiction %.',
                NEW.pool_code, NEW.jurisdiction_code;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_investment_pools_per_irr ON funding.investment_pools;
CREATE TRIGGER trg_investment_pools_per_irr
    BEFORE INSERT OR UPDATE ON funding.investment_pools
    FOR EACH ROW EXECUTE FUNCTION funding.fn_guard_pool_per_irr();

-- 2.2 `deposit_accounts` (5A.3 — Breaks Circular FK with `party`, ZERO Overdraft!)
CREATE TABLE IF NOT EXISTS funding.deposit_accounts (
    account_id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    account_no                  TEXT NOT NULL UNIQUE CHECK (char_length(account_no) BETWEEN 6 AND 34),
    external_id                 TEXT UNIQUE,
    party_id                    UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    product_id                  UUID NOT NULL REFERENCES product_factory.deposit_products(product_id) ON DELETE RESTRICT,
    office_code                 TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path               extensions.ltree NOT NULL,
    currency_code               TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    pool_code                   TEXT REFERENCES funding.investment_pools(pool_code) ON DELETE RESTRICT,
    is_default_for_party        BOOLEAN NOT NULL DEFAULT FALSE,
    status                      TEXT NOT NULL DEFAULT 'SUBMITTED' CHECK (status IN (
                                    'SUBMITTED', 'APPROVED', 'ACTIVE', 'MATURED',
                                    'CLOSED', 'PRE_MATURE_CLOSED', 'REJECTED', 'WITHDRAWN'
                                )),
    sub_status                  TEXT NOT NULL DEFAULT 'NONE' CHECK (sub_status IN (
                                    'NONE', 'INACTIVE', 'DORMANT', 'ESCHEAT_PENDING_NOTICE',
                                    'ESCHEATED', 'BLOCK_ALL', 'BLOCK_DEBIT', 'BLOCK_CREDIT'
                                )),
    ledger_balance_minor        BIGINT NOT NULL DEFAULT 0 CHECK (ledger_balance_minor >= 0),
    active_holds_minor          BIGINT NOT NULL DEFAULT 0 CHECK (active_holds_minor >= 0),
    min_required_balance_minor  BIGINT NOT NULL DEFAULT 0 CHECK (min_required_balance_minor >= 0),
    withdrawable_balance_minor  BIGINT GENERATED ALWAYS AS (
                                    GREATEST(ledger_balance_minor - active_holds_minor - min_required_balance_minor, 0)
                                ) STORED,
    activated_on                DATE,
    last_closed_business_date   DATE,
    last_activity_date          DATE,
    escheat_notice_sent_on      DATE,
    closed_on                   DATE,
    reason_for_block            TEXT,
    approval_ticket_id          UUID REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    version                     INT NOT NULL DEFAULT 1 CHECK (version >= 1),
    created_at                  TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                  TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_escheat_requires_notice CHECK (
        sub_status <> 'ESCHEATED' OR escheat_notice_sent_on IS NOT NULL
    )
);

COMMENT ON TABLE funding.deposit_accounts IS
    'حسابات الودائع والتوفير والاستثمار (بديل m_savings_account): يكسر الـ FK الدائري مع party، يمنع السحب على المكشوف الربوي (ledger_balance_minor >= 0)، يحسب withdrawable_balance_minor تلقائياً، ويهيّئ last_closed_business_date منذ يوم التفعيل.';

CREATE UNIQUE INDEX IF NOT EXISTS uq_party_default_deposit_account
    ON funding.deposit_accounts (party_id, currency_code)
    WHERE is_default_for_party = TRUE;
CREATE INDEX IF NOT EXISTS idx_deposit_home_path_gist ON funding.deposit_accounts USING GIST (home_org_path);

CREATE OR REPLACE FUNCTION funding.fn_sync_deposit_account()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = funding, ref_data, extensions, pg_catalog
AS $$
BEGIN
    SELECT org_path INTO NEW.home_org_path FROM ref_data.offices WHERE office_code = NEW.office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', NEW.office_code;
    END IF;

    IF NEW.status = 'ACTIVE' AND NEW.activated_on IS NOT NULL AND NEW.last_closed_business_date IS NULL THEN
        NEW.last_closed_business_date := NEW.activated_on - 1;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        NEW.version := OLD.version + 1;
        NEW.updated_at := clock_timestamp();
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_deposit_accounts_sync ON funding.deposit_accounts;
CREATE TRIGGER trg_deposit_accounts_sync
    BEFORE INSERT OR UPDATE ON funding.deposit_accounts
    FOR EACH ROW EXECUTE FUNCTION funding.fn_sync_deposit_account();

DROP TRIGGER IF EXISTS trg_deposit_accounts_no_delete ON funding.deposit_accounts;
CREATE TRIGGER trg_deposit_accounts_no_delete
    BEFORE DELETE ON funding.deposit_accounts
    FOR EACH ROW EXECUTE FUNCTION funding.fn_block_audit_erasure();

-- 2.3 `deposit_daily_balance_snapshots` (PDS Daily Weighted Balance Feed)
CREATE TABLE IF NOT EXISTS funding.deposit_daily_balance_snapshots (
    account_id                UUID NOT NULL REFERENCES funding.deposit_accounts(account_id) ON DELETE RESTRICT,
    business_date             DATE NOT NULL,
    pool_code                 TEXT REFERENCES funding.investment_pools(pool_code) ON DELETE RESTRICT,
    eod_balance_minor         BIGINT NOT NULL CHECK (eod_balance_minor >= 0),
    eligible_for_pds_minor    BIGINT NOT NULL CHECK (eligible_for_pds_minor >= 0),
    created_at                TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (account_id, business_date)
);

-- 2.4 `deposit_account_nisbah_snapshots` (5B.4 + 5B.5 — Frozen Contract Nisbah!)
CREATE TABLE IF NOT EXISTS funding.deposit_account_nisbah_snapshots (
    snapshot_id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    account_id           UUID NOT NULL REFERENCES funding.deposit_accounts(account_id) ON DELETE RESTRICT,
    source_chart_id      UUID REFERENCES product_factory.nisbah_tier_charts(chart_id) ON DELETE RESTRICT,
    effective_range      DATERANGE NOT NULL CHECK (NOT isempty(effective_range)),
    customer_nisbah_bps  INT NOT NULL CHECK (customer_nisbah_bps BETWEEN 1 AND 9999),
    bank_nisbah_bps      INT NOT NULL CHECK (bank_nisbah_bps BETWEEN 1 AND 9999),
    captured_at          TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_snap_nisbah_sum CHECK ((customer_nisbah_bps + bank_nisbah_bps) = 10000),
    EXCLUDE USING GIST (account_id WITH =, effective_range WITH &&)
);

-- 2.5 `term_deposit_details` (Unit 01 1C.2b — Deposito Mudharabah ARO, ZERO penal interest)
CREATE TABLE IF NOT EXISTS funding.term_deposit_details (
    account_id                  UUID PRIMARY KEY REFERENCES funding.deposit_accounts(account_id) ON DELETE RESTRICT,
    principal_amount_minor      BIGINT NOT NULL CHECK (principal_amount_minor > 0),
    term_days                   INT NOT NULL CHECK (term_days >= 1),
    start_date                  DATE NOT NULL,
    maturity_date               DATE NOT NULL,
    aro_mode                    TEXT NOT NULL CHECK (aro_mode IN ('ARO_PRINCIPAL', 'ARO_PRINCIPAL_AND_PROFIT', 'NON_ARO')),
    payout_linked_account_id    UUID REFERENCES funding.deposit_accounts(account_id) ON DELETE RESTRICT,
    transfer_profit_to_linked   BOOLEAN NOT NULL DEFAULT FALSE,
    is_matured                  BOOLEAN NOT NULL DEFAULT FALSE,
    CONSTRAINT chk_td_maturity_gt_start CHECK (maturity_date > start_date)
);

-- 2.6 `recurring_deposit_details` (5B.8 — Tabungan Haji / Umrah / Pendidikan)
CREATE TABLE IF NOT EXISTS funding.recurring_deposit_details (
    account_id                             UUID PRIMARY KEY REFERENCES funding.deposit_accounts(account_id) ON DELETE RESTRICT,
    recommended_installment_minor          BIGINT NOT NULL CHECK (recommended_installment_minor > 0),
    is_mandatory                           BOOLEAN NOT NULL DEFAULT TRUE,
    allow_partial_withdrawal               BOOLEAN NOT NULL DEFAULT FALSE,
    adjust_advance_towards_future_payments BOOLEAN NOT NULL DEFAULT TRUE,
    target_maturity_date                   DATE,
    overdue_installments_count             INT NOT NULL DEFAULT 0 CHECK (overdue_installments_count >= 0),
    total_overdue_minor                    BIGINT NOT NULL DEFAULT 0 CHECK (total_overdue_minor >= 0)
);

-- 2.7 `recurring_deposit_schedules` (5B.9)
CREATE TABLE IF NOT EXISTS funding.recurring_deposit_schedules (
    schedule_id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    account_id          UUID NOT NULL REFERENCES funding.deposit_accounts(account_id) ON DELETE RESTRICT,
    installment_no      INT NOT NULL CHECK (installment_no >= 1),
    due_date            DATE NOT NULL,
    expected_minor      BIGINT NOT NULL CHECK (expected_minor > 0),
    paid_minor          BIGINT NOT NULL DEFAULT 0 CHECK (paid_minor >= 0),
    is_completed        BOOLEAN NOT NULL DEFAULT FALSE,
    completed_on_date   DATE,
    UNIQUE (account_id, installment_no)
);

-- 2.8 `deposit_account_charges` (5A.4 — Fatwa 123/2018 + INSOLVENT Ta'zir Ban)
CREATE TABLE IF NOT EXISTS funding.deposit_account_charges (
    charge_id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    account_id          UUID NOT NULL REFERENCES funding.deposit_accounts(account_id) ON DELETE RESTRICT,
    charge_code         TEXT NOT NULL REFERENCES product_factory.charge_definitions(charge_code) ON DELETE RESTRICT,
    charge_sharia_kind  TEXT NOT NULL CHECK (charge_sharia_kind IN ('UJRAH_SERVICE', 'TAZIR_CHARITY', 'TAWIDH_ACTUAL_LOSS')),
    target_gl_code      TEXT NOT NULL,
    amount_minor        BIGINT NOT NULL CHECK (amount_minor > 0),
    amount_paid_minor   BIGINT NOT NULL DEFAULT 0 CHECK (amount_paid_minor >= 0),
    amount_waived_minor BIGINT NOT NULL DEFAULT 0 CHECK (amount_waived_minor >= 0),
    due_date            DATE NOT NULL,
    status              TEXT NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING', 'PARTIALLY_PAID', 'PAID', 'WAIVED', 'CANCELLED')),
    maker_staff_id      UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    waived_by_staff_id  UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    approval_ticket_id  UUID REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_dep_charge_tazir_gl CHECK (charge_sharia_kind <> 'TAZIR_CHARITY' OR target_gl_code = '262100'),
    CONSTRAINT chk_dep_charge_waiver_4eyes CHECK (waived_by_staff_id IS NULL OR waived_by_staff_id <> maker_staff_id)
);

-- 2.9 `deposit_transactions` (5A.6 — STRICTLY APPEND-ONLY, ZERO BACKDATED REWRITE!)
CREATE TABLE IF NOT EXISTS funding.deposit_transactions (
    txn_id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    account_id              UUID NOT NULL REFERENCES funding.deposit_accounts(account_id) ON DELETE RESTRICT,
    office_code             TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    currency_code           TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    txn_type                TEXT NOT NULL CHECK (txn_type IN (
                                'DEPOSIT', 'WITHDRAWAL', 'PROFIT_DISTRIBUTION', 'HIBAH_BONUS',
                                'WITHHOLDING_TAX', 'UJRAH_FEE', 'INTERNAL_TRANSFER', 'REVERSAL', 'ESCHEAT_SWEEP'
                            )),
    direction               TEXT NOT NULL CHECK (direction IN ('CREDIT', 'DEBIT')),
    amount_minor            BIGINT NOT NULL CHECK (amount_minor > 0),
    balance_after_minor     BIGINT, -- Immutable snapshot stamped at exact insert time!
    business_date           DATE NOT NULL,
    value_date              DATE NOT NULL,
    idempotency_key         TEXT NOT NULL UNIQUE CHECK (char_length(idempotency_key) BETWEEN 1 AND 255),
    is_transfer_leg         BOOLEAN NOT NULL DEFAULT FALSE,
    reverses_txn_id         UUID REFERENCES funding.deposit_transactions(txn_id) ON DELETE RESTRICT,
    gl_batch_ref_id         BIGINT, -- Logical GL pointer (zero FK to accounting!)
    recorded_by_staff_id    UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    note                    TEXT,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_dep_txn_reversal_ref CHECK (txn_type <> 'REVERSAL' OR reverses_txn_id IS NOT NULL)
);

COMMENT ON TABLE funding.deposit_transactions IS
    'حركات الودائع (بديل m_savings_account_transaction): إلحاق فقط (Append-Only — يُحظر UPDATE/DELETE نهائياً لمنع إعادة كتابة التاريخ التي كان يفعلها Fineract!). يُحظر عكس طرف واحد من تحويل زوجي بمفرده.';

CREATE INDEX IF NOT EXISTS idx_dep_txns_account_date ON funding.deposit_transactions (account_id, business_date, created_at);

DROP TRIGGER IF EXISTS trg_deposit_txns_immutable ON funding.deposit_transactions;
CREATE TRIGGER trg_deposit_txns_immutable
    BEFORE UPDATE OR DELETE ON funding.deposit_transactions
    FOR EACH ROW EXECUTE FUNCTION funding.fn_block_audit_erasure();

CREATE OR REPLACE FUNCTION funding.fn_apply_deposit_transaction()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = funding, pg_catalog
AS $$
DECLARE
    v_acct  funding.deposit_accounts%ROWTYPE;
    v_orig  funding.deposit_transactions%ROWTYPE;
    v_new_bal BIGINT;
BEGIN
    -- Block un-paired reversal of a transfer-linked leg!
    IF NEW.reverses_txn_id IS NOT NULL THEN
        SELECT * INTO v_orig FROM funding.deposit_transactions WHERE txn_id = NEW.reverses_txn_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'REVERSAL_TARGET_NOT_FOUND: txn % does not exist.', NEW.reverses_txn_id;
        END IF;
        IF v_orig.is_transfer_leg
           AND COALESCE(current_setting('funding.in_paired_transfer_reversal', true), 'off') <> 'on' THEN
            RAISE EXCEPTION 'TRANSFER_LEG_REVERSAL_BLOCKED: transfer-linked txn % cannot be undone independently; reverse the paired transfer instead.', NEW.reverses_txn_id;
        END IF;
    END IF;

    -- Row-lock account for atomic balance update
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

DROP TRIGGER IF EXISTS trg_deposit_txns_apply ON funding.deposit_transactions;
CREATE TRIGGER trg_deposit_txns_apply
    BEFORE INSERT ON funding.deposit_transactions
    FOR EACH ROW EXECUTE FUNCTION funding.fn_apply_deposit_transaction();

-- 2.10 `deposit_charge_settlements` (5A.5 — Append-Only)
CREATE TABLE IF NOT EXISTS funding.deposit_charge_settlements (
    settlement_id  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    txn_id         UUID NOT NULL REFERENCES funding.deposit_transactions(txn_id) ON DELETE RESTRICT,
    charge_id      UUID NOT NULL REFERENCES funding.deposit_account_charges(charge_id) ON DELETE RESTRICT,
    amount_minor   BIGINT NOT NULL CHECK (amount_minor > 0),
    created_at     TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

DROP TRIGGER IF EXISTS trg_dep_charge_settlements_immutable ON funding.deposit_charge_settlements;
CREATE TRIGGER trg_dep_charge_settlements_immutable
    BEFORE UPDATE OR DELETE ON funding.deposit_charge_settlements
    FOR EACH ROW EXECUTE FUNCTION funding.fn_block_audit_erasure();

-- 2.11 `deposit_transaction_taxes` (5A.7 — Append-Only)
CREATE TABLE IF NOT EXISTS funding.deposit_transaction_taxes (
    tax_row_id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    txn_id              UUID NOT NULL REFERENCES funding.deposit_transactions(txn_id) ON DELETE RESTRICT,
    tax_component_code  TEXT NOT NULL REFERENCES ref_data.tax_components(tax_component_code) ON DELETE RESTRICT,
    tax_amount_minor    BIGINT NOT NULL CHECK (tax_amount_minor > 0),
    created_at          TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

DROP TRIGGER IF EXISTS trg_dep_txn_taxes_immutable ON funding.deposit_transaction_taxes;
CREATE TRIGGER trg_dep_txn_taxes_immutable
    BEFORE UPDATE OR DELETE ON funding.deposit_transaction_taxes
    FOR EACH ROW EXECUTE FUNCTION funding.fn_block_audit_erasure();

-- 2.12 `deposit_officer_history` (5A.8 — Non-overlapping DATERANGE)
CREATE TABLE IF NOT EXISTS funding.deposit_officer_history (
    history_id        UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    account_id        UUID NOT NULL REFERENCES funding.deposit_accounts(account_id) ON DELETE RESTRICT,
    officer_staff_id  UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    assigned_range    DATERANGE NOT NULL CHECK (NOT isempty(assigned_range)),
    created_at        TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    EXCLUDE USING GIST (account_id WITH =, assigned_range WITH &&)
);

-- 2.13 `account_holds` (5A.10 — Unifies Fineract's Dual Hold Columns!)
CREATE TABLE IF NOT EXISTS funding.account_holds (
    hold_id                 UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    account_id              UUID NOT NULL REFERENCES funding.deposit_accounts(account_id) ON DELETE RESTRICT,
    hold_reason             TEXT NOT NULL CHECK (hold_reason IN (
                                'COURT_ORDER', 'PPATK_FREEZE', 'COLLATERAL_CASH_LIEN',
                                'FINANCING_GUARANTOR', 'PENDING_PAYMENT', 'OTHER_AUTHORIZED'
                            )),
    original_amount_minor   BIGINT NOT NULL CHECK (original_amount_minor > 0),
    released_amount_minor   BIGINT NOT NULL DEFAULT 0 CHECK (released_amount_minor >= 0),
    captured_amount_minor   BIGINT NOT NULL DEFAULT 0 CHECK (captured_amount_minor >= 0),
    remaining_amount_minor  BIGINT GENERATED ALWAYS AS (
                                original_amount_minor - released_amount_minor - captured_amount_minor
                            ) STORED,
    status                  TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'PARTIALLY_RELEASED', 'RELEASED', 'CAPTURED')),
    external_ref            TEXT,
    placed_by_staff_id      UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    released_by_staff_id    UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at              TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_hold_release_le_orig CHECK ((released_amount_minor + captured_amount_minor) <= original_amount_minor),
    CONSTRAINT chk_hold_4eyes_release CHECK (released_by_staff_id IS NULL OR released_by_staff_id <> placed_by_staff_id)
);

COMMENT ON TABLE funding.account_holds IS
    'سجل الحجز الموحّد على أرصدة الودائع (يدمج عمودَي الحجز المزدوجَين في Fineract: on_hold_funds + savings_hold): يخصم تلقائياً من الرصيد القابل للسحب ويفرض 4-Eyes عند التحرير.';

DROP TRIGGER IF EXISTS trg_account_holds_no_delete ON funding.account_holds;
CREATE TRIGGER trg_account_holds_no_delete
    BEFORE DELETE ON funding.account_holds
    FOR EACH ROW EXECUTE FUNCTION funding.fn_block_audit_erasure();

CREATE OR REPLACE FUNCTION funding.fn_sync_account_hold_balance()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = funding, pg_catalog
AS $$
DECLARE
    v_acct       funding.deposit_accounts%ROWTYPE;
    v_delta_hold BIGINT;
BEGIN
    SELECT * INTO v_acct
    FROM funding.deposit_accounts
    WHERE account_id = NEW.account_id
    FOR UPDATE;

    IF TG_OP = 'INSERT' THEN
        IF v_acct.withdrawable_balance_minor < NEW.original_amount_minor THEN
            RAISE EXCEPTION 'INSUFFICIENT_WITHDRAWABLE_FOR_HOLD: account % withdrawable=% < hold=%.',
                v_acct.account_no, v_acct.withdrawable_balance_minor, NEW.original_amount_minor;
        END IF;
        UPDATE funding.deposit_accounts
        SET active_holds_minor = active_holds_minor + NEW.original_amount_minor
        WHERE account_id = NEW.account_id;
    ELSIF TG_OP = 'UPDATE' THEN
        v_delta_hold := (NEW.original_amount_minor - NEW.released_amount_minor - NEW.captured_amount_minor)
                      - (OLD.original_amount_minor - OLD.released_amount_minor - OLD.captured_amount_minor);
        UPDATE funding.deposit_accounts
        SET active_holds_minor = GREATEST(active_holds_minor + v_delta_hold, 0)
        WHERE account_id = NEW.account_id;
        NEW.updated_at := clock_timestamp();
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_account_holds_sync ON funding.account_holds;
CREATE TRIGGER trg_account_holds_sync
    BEFORE INSERT OR UPDATE ON funding.account_holds
    FOR EACH ROW EXECUTE FUNCTION funding.fn_sync_account_hold_balance();

-- 2.14 `account_transfers` (5A.11 + 5A.14) + `lockInIdOrder` Atomic Functions
CREATE TABLE IF NOT EXISTS funding.account_transfers (
    transfer_id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    source_domain          TEXT NOT NULL CHECK (source_domain IN ('FUNDING', 'FINANCING', 'TREASURY', 'SOCIAL_FINANCE')),
    source_account_id      UUID NOT NULL,
    dest_domain            TEXT NOT NULL CHECK (dest_domain IN ('FUNDING', 'FINANCING', 'TREASURY', 'SOCIAL_FINANCE')),
    dest_account_id        UUID NOT NULL,
    source_txn_id          UUID REFERENCES funding.deposit_transactions(txn_id) ON DELETE RESTRICT,
    dest_txn_id            UUID REFERENCES funding.deposit_transactions(txn_id) ON DELETE RESTRICT,
    currency_code          TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    amount_minor           BIGINT NOT NULL CHECK (amount_minor > 0),
    business_date          DATE NOT NULL,
    idempotency_key        TEXT NOT NULL UNIQUE CHECK (char_length(idempotency_key) BETWEEN 1 AND 255),
    is_reversed            BOOLEAN NOT NULL DEFAULT FALSE,
    reversed_at            TIMESTAMPTZ,
    reversal_reason        TEXT,
    description            TEXT,
    created_by_staff_id    UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    created_at             TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_transfer_distinct_accts CHECK (NOT (source_domain = dest_domain AND source_account_id = dest_account_id))
);

COMMENT ON TABLE funding.account_transfers IS
    'التحويلات الداخلية المزدوجة (بديل m_account_transfer_details/transaction): تستبدل الأعمدة الفارغة المتناثرة بأزواج (domain, account_id)، وتُنفَّذ بترتيب قفل تصاعدي (lockInIdOrder) لمنع الـ Deadlocks.';

DROP TRIGGER IF EXISTS trg_account_transfers_no_delete ON funding.account_transfers;
CREATE TRIGGER trg_account_transfers_no_delete
    BEFORE DELETE ON funding.account_transfers
    FOR EACH ROW EXECUTE FUNCTION funding.fn_block_audit_erasure();

CREATE OR REPLACE FUNCTION funding.fn_execute_internal_transfer(
    p_from_account_id     UUID,
    p_to_account_id       UUID,
    p_amount_minor        BIGINT,
    p_business_date       DATE,
    p_idempotency_key     TEXT,
    p_staff_id            UUID DEFAULT NULL,
    p_description         TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SET search_path = funding, pg_catalog
AS $$
DECLARE
    v_first      funding.deposit_accounts%ROWTYPE;
    v_second     funding.deposit_accounts%ROWTYPE;
    v_from       funding.deposit_accounts%ROWTYPE;
    v_to         funding.deposit_accounts%ROWTYPE;
    v_debit_txn  UUID;
    v_credit_txn UUID;
    v_trf_id     UUID;
BEGIN
    IF p_from_account_id = p_to_account_id THEN
        RAISE EXCEPTION 'SELF_TRANSFER_FORBIDDEN: source and destination account cannot be identical.';
    END IF;
    IF p_amount_minor <= 0 THEN
        RAISE EXCEPTION 'INVALID_AMOUNT: transfer amount must be > 0.';
    END IF;

    -- DEADLOCK PREVENTION (`lockInIdOrder` — Fineract algorithms.md §8.1!)
    SELECT * INTO v_first  FROM funding.deposit_accounts WHERE account_id = LEAST(p_from_account_id, p_to_account_id) FOR UPDATE;
    SELECT * INTO v_second FROM funding.deposit_accounts WHERE account_id = GREATEST(p_from_account_id, p_to_account_id) FOR UPDATE;

    IF v_first.account_id IS NULL OR v_second.account_id IS NULL THEN
        RAISE EXCEPTION 'TRANSFER_ACCOUNT_NOT_FOUND: one or both deposit accounts do not exist.';
    END IF;

    IF v_first.account_id = p_from_account_id THEN
        v_from := v_first; v_to := v_second;
    ELSE
        v_from := v_second; v_to := v_first;
    END IF;

    IF v_from.currency_code <> v_to.currency_code THEN
        RAISE EXCEPTION 'CURRENCY_MISMATCH: cannot transfer between % and %.', v_from.currency_code, v_to.currency_code;
    END IF;

    INSERT INTO funding.deposit_transactions (
        account_id, office_code, currency_code, txn_type, direction,
        amount_minor, business_date, value_date, idempotency_key,
        is_transfer_leg, recorded_by_staff_id, note
    ) VALUES (
        v_from.account_id, v_from.office_code, v_from.currency_code, 'INTERNAL_TRANSFER', 'DEBIT',
        p_amount_minor, p_business_date, p_business_date, p_idempotency_key || ':DR',
        TRUE, p_staff_id, p_description
    ) RETURNING txn_id INTO v_debit_txn;

    INSERT INTO funding.deposit_transactions (
        account_id, office_code, currency_code, txn_type, direction,
        amount_minor, business_date, value_date, idempotency_key,
        is_transfer_leg, recorded_by_staff_id, note
    ) VALUES (
        v_to.account_id, v_to.office_code, v_to.currency_code, 'INTERNAL_TRANSFER', 'CREDIT',
        p_amount_minor, p_business_date, p_business_date, p_idempotency_key || ':CR',
        TRUE, p_staff_id, p_description
    ) RETURNING txn_id INTO v_credit_txn;

    INSERT INTO funding.account_transfers (
        source_domain, source_account_id, dest_domain, dest_account_id,
        source_txn_id, dest_txn_id, currency_code, amount_minor,
        business_date, idempotency_key, description, created_by_staff_id
    ) VALUES (
        'FUNDING', v_from.account_id, 'FUNDING', v_to.account_id,
        v_debit_txn, v_credit_txn, v_from.currency_code, p_amount_minor,
        p_business_date, p_idempotency_key, p_description, p_staff_id
    ) RETURNING transfer_id INTO v_trf_id;

    RETURN v_trf_id;
END;
$$;

CREATE OR REPLACE FUNCTION funding.fn_reverse_internal_transfer(
    p_transfer_id     UUID,
    p_business_date   DATE,
    p_reason          TEXT,
    p_staff_id        UUID DEFAULT NULL
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SET search_path = funding, pg_catalog
AS $$
DECLARE
    v_trf funding.account_transfers%ROWTYPE;
    v_src funding.deposit_accounts%ROWTYPE;
    v_dst funding.deposit_accounts%ROWTYPE;
BEGIN
    SELECT * INTO v_trf FROM funding.account_transfers WHERE transfer_id = p_transfer_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'TRANSFER_NOT_FOUND: transfer % does not exist.', p_transfer_id;
    END IF;
    IF v_trf.is_reversed THEN
        RAISE EXCEPTION 'TRANSFER_ALREADY_REVERSED: transfer % is already reversed.', p_transfer_id;
    END IF;

    -- Lock in ascending ID order
    PERFORM 1 FROM funding.deposit_accounts WHERE account_id IN (v_trf.source_account_id, v_trf.dest_account_id) ORDER BY account_id FOR UPDATE;
    SELECT * INTO v_src FROM funding.deposit_accounts WHERE account_id = v_trf.source_account_id;
    SELECT * INTO v_dst FROM funding.deposit_accounts WHERE account_id = v_trf.dest_account_id;

    PERFORM set_config('funding.in_paired_transfer_reversal', 'on', true);

    INSERT INTO funding.deposit_transactions (
        account_id, office_code, currency_code, txn_type, direction,
        amount_minor, business_date, value_date, idempotency_key,
        is_transfer_leg, reverses_txn_id, recorded_by_staff_id, note
    ) VALUES (
        v_dst.account_id, v_dst.office_code, v_trf.currency_code, 'REVERSAL', 'DEBIT',
        v_trf.amount_minor, p_business_date, p_business_date, v_trf.idempotency_key || ':REV:DR',
        TRUE, v_trf.dest_txn_id, p_staff_id, p_reason
    );

    INSERT INTO funding.deposit_transactions (
        account_id, office_code, currency_code, txn_type, direction,
        amount_minor, business_date, value_date, idempotency_key,
        is_transfer_leg, reverses_txn_id, recorded_by_staff_id, note
    ) VALUES (
        v_src.account_id, v_src.office_code, v_trf.currency_code, 'REVERSAL', 'CREDIT',
        v_trf.amount_minor, p_business_date, p_business_date, v_trf.idempotency_key || ':REV:CR',
        TRUE, v_trf.source_txn_id, p_staff_id, p_reason
    );

    PERFORM set_config('funding.in_paired_transfer_reversal', 'off', true);

    UPDATE funding.account_transfers
    SET is_reversed = TRUE, reversed_at = clock_timestamp(), reversal_reason = p_reason
    WHERE transfer_id = p_transfer_id;

    RETURN TRUE;
END;
$$;

-- 2.15 `standing_instructions` (5A.12) + Month-End Clamping + `standing_instruction_runs` (5A.13)
CREATE OR REPLACE FUNCTION funding.fn_clamp_day_of_month(
    p_year  INT,
    p_month INT,
    p_day   INT
)
RETURNS DATE
LANGUAGE sql
IMMUTABLE
SET search_path = pg_catalog
AS $$
    SELECT make_date(
        p_year,
        p_month,
        LEAST(
            GREATEST(p_day, 1),
            EXTRACT(DAY FROM (make_date(p_year, p_month, 1) + interval '1 month - 1 day'))::INT
        )
    );
$$;

CREATE TABLE IF NOT EXISTS funding.standing_instructions (
    instruction_id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    instruction_name        TEXT NOT NULL,
    source_account_id       UUID NOT NULL REFERENCES funding.deposit_accounts(account_id) ON DELETE RESTRICT,
    dest_domain             TEXT NOT NULL CHECK (dest_domain IN ('FUNDING', 'FINANCING', 'SOCIAL_FINANCE')),
    dest_account_id         UUID NOT NULL,
    currency_code           TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    amount_minor            BIGINT NOT NULL CHECK (amount_minor > 0),
    recurrence_type         TEXT NOT NULL CHECK (recurrence_type IN ('DAILY', 'WEEKLY', 'MONTHLY', 'QUARTERLY')),
    recurrence_day_of_month SMALLINT CHECK (recurrence_day_of_month IS NULL OR recurrence_day_of_month BETWEEN 1 AND 31),
    allow_partial_transfer  BOOLEAN NOT NULL DEFAULT FALSE,
    valid_range             DATERANGE NOT NULL CHECK (NOT isempty(valid_range)),
    status                  TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'DISABLED', 'CLOSED')),
    last_run_date           DATE,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

CREATE TABLE IF NOT EXISTS funding.standing_instruction_runs (
    run_id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    instruction_id          UUID NOT NULL REFERENCES funding.standing_instructions(instruction_id) ON DELETE RESTRICT,
    scheduled_business_date DATE NOT NULL,
    executed_amount_minor   BIGINT NOT NULL DEFAULT 0 CHECK (executed_amount_minor >= 0),
    status                  TEXT NOT NULL CHECK (status IN ('SUCCEEDED', 'PARTIAL', 'FAILED_INSUFFICIENT_FUNDS', 'FAILED_ERROR')),
    transfer_id             UUID REFERENCES funding.account_transfers(transfer_id) ON DELETE RESTRICT,
    error_message           TEXT,
    executed_at             TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (instruction_id, scheduled_business_date)
);

DROP TRIGGER IF EXISTS trg_standing_runs_immutable ON funding.standing_instruction_runs;
CREATE TRIGGER trg_standing_runs_immutable
    BEFORE UPDATE OR DELETE ON funding.standing_instruction_runs
    FOR EACH ROW EXECUTE FUNCTION funding.fn_block_audit_erasure();

-- ============================================================================
-- 3. TIER T4: `cash_payment` EXTENSIONS (Unit 02 `2C.5` & `2E.3` — 2 Tables)
-- ============================================================================

CREATE TABLE IF NOT EXISTS cash_payment.payment_details (
    payment_detail_id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    payment_method_code        TEXT NOT NULL REFERENCES ref_data.payment_methods(payment_method_code) ON DELETE RESTRICT,
    office_code                TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    channel_code               TEXT NOT NULL CHECK (channel_code IN ('BRANCH_TELLER', 'MOBILE_APP', 'INTERNET_BANKING', 'ATM', 'QRIS_POS', 'API_HOST_TO_HOST')),
    clearing_ref               TEXT,
    counterparty_bank_code     TEXT,
    counterparty_account_masked TEXT,
    created_at                 TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE cash_payment.payment_details IS
    'تفاصيل قنوات الدفع والمقاصة (بديل m_payment_detail — بند 2C.5 من الوحدة 02).';

CREATE TABLE IF NOT EXISTS cash_payment.payment_proxy_aliases (
    alias_id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    jurisdiction_code          TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    office_code                TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    rail_code                  TEXT NOT NULL CHECK (rail_code IN ('ID_BI_FAST', 'MY_DUITNOW', 'SA_SARIE', 'BH_FAWRI_PLUS')),
    alias_type                 TEXT NOT NULL CHECK (alias_type IN ('PHONE_E164', 'EMAIL', 'NATIONAL_ID_HASH', 'MERCHANT_QRIS')),
    alias_value_normalized     TEXT NOT NULL,
    linked_deposit_account_id  UUID NOT NULL REFERENCES funding.deposit_accounts(account_id) ON DELETE RESTRICT,
    status                     TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'SUSPENDED', 'REVOKED')),
    created_at                 TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE cash_payment.payment_proxy_aliases IS
    'دليل معرّفات الدفع الفوري متعددة الدول (بديل interop_identifier — بند 2E.3: BI-FAST Proxy / DuitNow ID / SARIE Alias / Fawri+).';

CREATE UNIQUE INDEX IF NOT EXISTS uq_active_payment_proxy_alias
    ON cash_payment.payment_proxy_aliases (jurisdiction_code, rail_code, alias_type, alias_value_normalized)
    WHERE status = 'ACTIVE';

-- ============================================================================
-- 4. ENABLE + FORCE RLS ON ALL 26 NEW TABLES + INITPLAN RUNTIME POLICIES
-- ============================================================================
DO $$
DECLARE
    t TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY[
        'charge_definitions', 'deposit_products', 'deposit_product_charges',
        'nisbah_tier_charts', 'nisbah_tier_slabs', 'nisbah_incentive_rules',
        'term_deposit_rules', 'recurring_deposit_rules'
    ] LOOP
        EXECUTE format('ALTER TABLE product_factory.%I ENABLE ROW LEVEL SECURITY;', t);
        EXECUTE format('ALTER TABLE product_factory.%I FORCE ROW LEVEL SECURITY;', t);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON product_factory.%I;', t);
        EXECUTE format('CREATE POLICY backend_full_access ON product_factory.%I FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);', t);
        EXECUTE format('DROP POLICY IF EXISTS runtime_read_catalog ON product_factory.%I;', t);
        EXECUTE format('CREATE POLICY runtime_read_catalog ON product_factory.%I FOR SELECT TO app_core_runtime USING (true);', t);
    END LOOP;

    FOREACH t IN ARRAY ARRAY[
        'investment_pools', 'deposit_accounts', 'deposit_daily_balance_snapshots',
        'deposit_account_nisbah_snapshots', 'term_deposit_details',
        'recurring_deposit_details', 'recurring_deposit_schedules',
        'deposit_account_charges', 'deposit_charge_settlements',
        'deposit_transactions', 'deposit_transaction_taxes',
        'deposit_officer_history', 'account_holds', 'account_transfers',
        'standing_instructions', 'standing_instruction_runs'
    ] LOOP
        EXECUTE format('ALTER TABLE funding.%I ENABLE ROW LEVEL SECURITY;', t);
        EXECUTE format('ALTER TABLE funding.%I FORCE ROW LEVEL SECURITY;', t);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON funding.%I;', t);
        EXECUTE format('CREATE POLICY backend_full_access ON funding.%I FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);', t);
    END LOOP;

    FOREACH t IN ARRAY ARRAY['payment_details', 'payment_proxy_aliases'] LOOP
        EXECUTE format('ALTER TABLE cash_payment.%I ENABLE ROW LEVEL SECURITY;', t);
        EXECUTE format('ALTER TABLE cash_payment.%I FORCE ROW LEVEL SECURITY;', t);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON cash_payment.%I;', t);
        EXECUTE format('CREATE POLICY backend_full_access ON cash_payment.%I FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);', t);
    END LOOP;
END;
$$;

GRANT SELECT ON ALL TABLES IN SCHEMA product_factory, funding TO app_core_runtime;
GRANT SELECT ON cash_payment.payment_details, cash_payment.payment_proxy_aliases TO app_core_runtime;

DROP POLICY IF EXISTS runtime_read_pools ON funding.investment_pools;
CREATE POLICY runtime_read_pools ON funding.investment_pools FOR SELECT TO app_core_runtime USING (true);

DROP POLICY IF EXISTS r_dep_actor_active ON funding.deposit_accounts;
CREATE POLICY r_dep_actor_active ON funding.deposit_accounts
AS RESTRICTIVE FOR ALL TO app_core_runtime
USING ((SELECT security_iam.fn_current_actor_is_active()));

DROP POLICY IF EXISTS p_dep_office_scope ON funding.deposit_accounts;
CREATE POLICY p_dep_office_scope ON funding.deposit_accounts
AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (
    EXISTS (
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
              OR (r.default_scope = 'SUBTREE'      AND funding.deposit_accounts.home_org_path <@ ou.org_path)
              OR (r.default_scope = 'EXACT_OFFICE' AND funding.deposit_accounts.home_org_path =  ou.org_path)
          )
    )
);

-- Inherit deposit_accounts office scope on child tables
DO $$
DECLARE
    t TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY[
        'deposit_daily_balance_snapshots', 'deposit_account_nisbah_snapshots',
        'term_deposit_details', 'recurring_deposit_details', 'recurring_deposit_schedules',
        'deposit_account_charges', 'deposit_transactions', 'deposit_officer_history',
        'account_holds'
    ] LOOP
        EXECUTE format('DROP POLICY IF EXISTS p_dep_child_scope ON funding.%I;', t);
        EXECUTE format(
            'CREATE POLICY p_dep_child_scope ON funding.%I FOR SELECT TO app_core_runtime USING (EXISTS (SELECT 1 FROM funding.deposit_accounts a WHERE a.account_id = funding.%I.account_id));',
            t, t
        );
    END LOOP;
END;
$$;

DROP POLICY IF EXISTS p_cash_paydet_scope ON cash_payment.payment_details;
CREATE POLICY p_cash_paydet_scope ON cash_payment.payment_details
FOR SELECT TO app_core_runtime
USING (
    (SELECT security_iam.fn_current_actor_is_active())
    AND EXISTS (
        SELECT 1 FROM security_iam.user_role_assignments ura
        JOIN security_iam.roles r ON r.role_code = ura.role_code
        JOIN ref_data.offices ou  ON ou.office_code = ura.scoped_office_code
        JOIN ref_data.offices tgt ON tgt.office_code = cash_payment.payment_details.office_code
        WHERE ura.user_id = (SELECT security_iam.current_actor_id())
          AND ura.role_code = (SELECT security_iam.current_active_role())
          AND ura.status = 'ACTIVE' AND now() <@ ura.valid_period
          AND (r.default_scope = 'INSTITUTION_WIDE' OR (r.default_scope = 'SUBTREE' AND tgt.org_path <@ ou.org_path) OR (r.default_scope = 'EXACT_OFFICE' AND tgt.org_path = ou.org_path))
    )
);

DROP POLICY IF EXISTS p_cash_alias_scope ON cash_payment.payment_proxy_aliases;
CREATE POLICY p_cash_alias_scope ON cash_payment.payment_proxy_aliases
FOR SELECT TO app_core_runtime
USING (EXISTS (SELECT 1 FROM funding.deposit_accounts a WHERE a.account_id = cash_payment.payment_proxy_aliases.linked_deposit_account_id));

COMMIT;
