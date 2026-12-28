-- ============================================================================
-- SLICE 010: `product_factory` FINANCING CATALOG (+15 = 23)
--            + `collateral` (T3.1: 4) + `origination` (T3.2: 7)
--            + `trade_asset` (T3.3: 4) = 30 NEW TABLES
--            + `008`/`009` 6-EYES CARBON AUDIT PATCHES
--            (PostgreSQL 17.12 | Unit 06 Foundation: 77/77 Decided)
--
-- Strict 17-Schema Acyclic DAG (ZERO upward T3->T4 FKs, ZERO accounting/reporting FKs):
--   T2   `product_factory` -> T0, T1
--   T3.1 `collateral`      -> T0, T1, T2
--   T3.2 `origination`     -> T0, T1, T2, T3.1
--   T3.3 `trade_asset`     -> T0, T1, T2, T3.1, T3.2
--   T4   `funding`         -> downward nullable FKs to T3 (`wad_id`, `lien_id`)
--
-- Non-Negotiable Laws:
--   - ZERO FLOAT for money or rates (strict BIGINT minor units & integer bps).
--   - IDR minor_unit_exponent = 2 => Rp 5,000,000,000 = 500,000,000,000 minor units!
--   - Real `DPS_SC_MEM` role check on active templates, products & allocation rules.
--   - Universal Stage-1 `البَدَلان` + first-class `Wa'd / Muwa'adah` (`OFF_BALANCE_MEMO`).
--   - `Bai' al-'Inah` firewall (`supplier_party_id <> applicant_party_id`).
--   - OJK 15-day Wakalah SLA + `Salam` upfront capital rule (NO prior Qabdh!).
--   - `ENABLE + FORCE ROW LEVEL SECURITY` + Arabic COMMENTs on ALL 30 new tables.
--   - Charitable penalty pool 262100 = صندوق الأموال الخيرية (Dana Kebajikan).
-- ============================================================================

BEGIN;

-- ============================================================================
-- 0. PRE-FLIGHT PATCHES & CROSS-SCHEMA `SECURITY DEFINER` HELPERS
-- ============================================================================

-- 0.1 Expand `party.parties.party_roles` CHECK to support CHANNEL_PARTNER, APPRAISER_KJPP, NOTARIS_PPAT
DO $$
DECLARE
    v_con TEXT;
BEGIN
    FOR v_con IN
        SELECT conname
        FROM pg_constraint
        WHERE conrelid = 'party.parties'::regclass
          AND contype = 'c'
          AND pg_get_constraintdef(oid) LIKE '%party_roles%'
    LOOP
        EXECUTE format('ALTER TABLE party.parties DROP CONSTRAINT %I;', v_con);
    END LOOP;
END;
$$;

ALTER TABLE party.parties
    ADD CONSTRAINT chk_party_roles_allowed CHECK (
        cardinality(party_roles) >= 1
        AND party_roles <@ ARRAY[
            'CUSTOMER', 'SUPPLIER', 'INVESTOR', 'GUARANTOR',
            'STAFF', 'VENDOR', 'CORRESPONDENT_BANK',
            'CHANNEL_PARTNER', 'APPRAISER_KJPP', 'NOTARIS_PPAT'
        ]::TEXT[]
    );

-- 0.2 Grant USAGE on T3 schemas (Carbon Catch #2.2)
GRANT USAGE ON SCHEMA collateral, origination, trade_asset TO app_core_runtime, postgres, service_role;

-- 0.3 Narrow boolean-returning SECURITY DEFINER helpers (safe under FORCE RLS!)
CREATE OR REPLACE FUNCTION security_iam.fn_staff_has_active_role(
    p_staff_id   UUID,
    p_role_code  TEXT
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = security_iam, pg_catalog
AS $$
    SELECT CASE
        WHEN p_staff_id IS NULL OR p_role_code IS NULL THEN FALSE
        ELSE EXISTS (
            SELECT 1
            FROM security_iam.user_role_assignments ura
            WHERE ura.staff_id = p_staff_id
              AND ura.role_code = p_role_code
              AND ura.status = 'ACTIVE'
              AND now() <@ ura.valid_period
        )
    END;
$$;

REVOKE ALL ON FUNCTION security_iam.fn_staff_has_active_role(UUID, TEXT) FROM PUBLIC, anon, dba_maint_group;
GRANT EXECUTE ON FUNCTION security_iam.fn_staff_has_active_role(UUID, TEXT) TO app_core_runtime, service_role, postgres;

-- Checks DENY OFFICE overrides across BOTH actor's user_id AND any sibling user_id sharing staff_id!
CREATE OR REPLACE FUNCTION security_iam.fn_actor_denied_office(
    p_office_code  TEXT
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = security_iam, pg_catalog
AS $$
    SELECT CASE
        WHEN security_iam.current_actor_id() IS NULL OR p_office_code IS NULL THEN FALSE
        ELSE EXISTS (
            SELECT 1
            FROM security_iam.user_permission_overrides d
            WHERE d.is_active = TRUE
              AND d.effect = 'DENY'
              AND d.override_type = 'OFFICE'
              AND d.target_key = p_office_code
              AND now() <@ d.valid_period
              AND (
                  d.user_id = security_iam.current_actor_id()
                  OR d.user_id IN (
                      SELECT u2.user_id
                      FROM security_iam.app_users u1
                      JOIN security_iam.app_users u2 ON u2.staff_id = u1.staff_id
                      WHERE u1.user_id = security_iam.current_actor_id()
                  )
              )
        )
    END;
$$;

REVOKE ALL ON FUNCTION security_iam.fn_actor_denied_office(TEXT) FROM PUBLIC, anon, dba_maint_group;
GRANT EXECUTE ON FUNCTION security_iam.fn_actor_denied_office(TEXT) TO app_core_runtime, service_role, postgres;

CREATE OR REPLACE FUNCTION security_iam.fn_staff_is_self_dealing_party(
    p_staff_id  UUID,
    p_party_id  UUID
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = security_iam, party, pg_catalog
AS $$
    SELECT CASE
        WHEN p_staff_id IS NULL OR p_party_id IS NULL THEN FALSE
        ELSE EXISTS (
            SELECT 1
            FROM security_iam.staff s
            WHERE s.staff_id = p_staff_id
              AND p_party_id = ANY(s.own_and_related_cif_ids)
        ) OR EXISTS (
            SELECT 1
            FROM party.parties p
            WHERE p.party_id = p_party_id
              AND p.linked_staff_id = p_staff_id
        )
    END;
$$;

REVOKE ALL ON FUNCTION security_iam.fn_staff_is_self_dealing_party(UUID, UUID) FROM PUBLIC, anon, dba_maint_group;
GRANT EXECUTE ON FUNCTION security_iam.fn_staff_is_self_dealing_party(UUID, UUID) TO app_core_runtime, service_role, postgres;

CREATE OR REPLACE FUNCTION doc_registry.fn_document_exists(p_doc_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = doc_registry, pg_catalog
AS $$
    SELECT CASE
        WHEN p_doc_id IS NULL THEN FALSE
        ELSE EXISTS (SELECT 1 FROM doc_registry.documents WHERE document_id = p_doc_id)
    END;
$$;

REVOKE ALL ON FUNCTION doc_registry.fn_document_exists(UUID) FROM PUBLIC, anon, dba_maint_group;
GRANT EXECUTE ON FUNCTION doc_registry.fn_document_exists(UUID) TO app_core_runtime, service_role, postgres;

CREATE OR REPLACE FUNCTION platform_ops.fn_approval_ticket_is_approved(p_ticket_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = platform_ops, pg_catalog
AS $$
    SELECT CASE
        WHEN p_ticket_id IS NULL THEN FALSE
        ELSE EXISTS (
            SELECT 1 FROM platform_ops.approval_tickets
            WHERE ticket_id = p_ticket_id
              AND status IN ('EXECUTING', 'APPROVED_EXECUTED')
        )
    END;
$$;

REVOKE ALL ON FUNCTION platform_ops.fn_approval_ticket_is_approved(UUID) FROM PUBLIC, anon, dba_maint_group;
GRANT EXECUTE ON FUNCTION platform_ops.fn_approval_ticket_is_approved(UUID) TO app_core_runtime, service_role, postgres;

-- 0.4 Patch `funding.deposit_accounts` RLS with missing `DENY OFFICE` RESTRICTIVE policy (Carbon Catch #2.4)
DROP POLICY IF EXISTS r_dep_explicit_deny_office ON funding.deposit_accounts;
CREATE POLICY r_dep_explicit_deny_office ON funding.deposit_accounts
AS RESTRICTIVE FOR ALL TO app_core_runtime
USING (NOT (SELECT security_iam.fn_actor_denied_office(funding.deposit_accounts.office_code)));

-- 0.5 Shared non-deletion guard helpers for T3 schemas
CREATE OR REPLACE FUNCTION collateral.fn_block_audit_erasure()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = collateral, pg_catalog AS $$
BEGIN
    RAISE EXCEPTION 'NO_AUDIT_ERASURE: % on collateral.% is strictly forbidden.', TG_OP, TG_TABLE_NAME;
END;
$$;

CREATE OR REPLACE FUNCTION origination.fn_block_audit_erasure()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = origination, pg_catalog AS $$
BEGIN
    RAISE EXCEPTION 'NO_AUDIT_ERASURE: % on origination.% is strictly forbidden.', TG_OP, TG_TABLE_NAME;
END;
$$;

CREATE OR REPLACE FUNCTION trade_asset.fn_block_audit_erasure()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = trade_asset, pg_catalog AS $$
BEGIN
    RAISE EXCEPTION 'NO_AUDIT_ERASURE: % on trade_asset.% is strictly forbidden.', TG_OP, TG_TABLE_NAME;
END;
$$;

-- ============================================================================
-- 1. TIER T2: `product_factory` FINANCING CATALOG (15 New Tables -> 23 Total)
-- ============================================================================

-- 1.1 `contract_templates` (2E.2 — Contract_Corpus inside T2 + UU 24/2009 Pasal 31!)
CREATE TABLE IF NOT EXISTS product_factory.contract_templates (
    template_id                        UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    template_code                      TEXT NOT NULL CHECK (template_code ~ '^[A-Z0-9_-]+$'),
    template_version                   INT NOT NULL CHECK (template_version >= 1),
    jurisdiction_code                  TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    template_category                  TEXT NOT NULL CHECK (template_category IN (
                                           'AKAD_CONTRACT', 'PRECONTRACT_WAD', 'LOS_FORM',
                                           'COLLATERAL_LPA', 'WAKALAH_MANDATE'
                                       )),
    sharia_contract_type               TEXT CHECK (sharia_contract_type IS NULL OR sharia_contract_type IN (
                                           'MURABAHA', 'MUTAJARA', 'TAWARRUQ', 'ISTISHNA', 'SALAM',
                                           'IJARAH', 'IMBT', 'IJARAH_MULTIJASA',
                                           'MUSYARAKAH_MMQ', 'MUDHARABAH_FINANCING', 'QARDH'
                                       )),
    subject_matter_class               TEXT CHECK (subject_matter_class IS NULL OR subject_matter_class IN (
                                           'AYN_ASSET', 'MANFAAH_SERVICE', 'DHIMMAH_OBLIGATION', 'SHIRKAH_PARTICIPATORY'
                                       )),
    governing_language                 TEXT NOT NULL CHECK (governing_language IN ('id', 'en', 'ar', 'ms')),
    prevailing_language_clause_present BOOLEAN NOT NULL DEFAULT FALSE,
    schema_json                        JSONB NOT NULL DEFAULT '{}'::JSONB,
    dps_approval_doc_id                UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    dps_approved_by_staff_id           UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    is_active                          BOOLEAN NOT NULL DEFAULT FALSE,
    created_at                         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (template_code, template_version),
    CONSTRAINT chk_id_uu_24_2009 CHECK (
        jurisdiction_code <> 'ID'
        OR (governing_language = 'id' AND prevailing_language_clause_present = TRUE)
    )
);

COMMENT ON TABLE product_factory.contract_templates IS
    'قوالب العقود والنماذج الإسلامية (Contract_Corpus — بند 2E.2 داخل T2): تفرض قانون اللغة الإندونيسي UU 24/2009 Pasal 31 واعتماد عضو DPS_SC_MEM النشط قبل التفعيل.';

CREATE OR REPLACE FUNCTION product_factory.fn_guard_dps_active_template()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = product_factory, security_iam, doc_registry, pg_catalog AS $$
BEGIN
    IF NEW.is_active THEN
        IF NEW.dps_approval_doc_id IS NULL OR NOT doc_registry.fn_document_exists(NEW.dps_approval_doc_id) THEN
            RAISE EXCEPTION 'DPS_APPROVAL_DOC_REQUIRED: active template % requires a valid dps_approval_doc_id.', NEW.template_code;
        END IF;
        IF NOT security_iam.fn_staff_has_active_role(NEW.dps_approved_by_staff_id, 'DPS_SC_MEM') THEN
            RAISE EXCEPTION 'DPS_ROLE_REQUIRED: staff % does not hold an active DPS_SC_MEM role to activate template %.',
                NEW.dps_approved_by_staff_id, NEW.template_code;
        END IF;
    END IF;
    IF TG_OP = 'UPDATE' THEN
        NEW.updated_at := clock_timestamp();
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_contract_templates_dps ON product_factory.contract_templates;
CREATE TRIGGER trg_contract_templates_dps
    BEFORE INSERT OR UPDATE ON product_factory.contract_templates
    FOR EACH ROW EXECUTE FUNCTION product_factory.fn_guard_dps_active_template();

-- 1.2 `financing_products` (6A.1 — 11 Fiqh-Pure Contracts + 4 Subject-Matter Classes)
CREATE TABLE IF NOT EXISTS product_factory.financing_products (
    product_id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    product_code                TEXT NOT NULL UNIQUE CHECK (product_code ~ '^[A-Z0-9_-]+$'),
    short_name                  TEXT NOT NULL UNIQUE CHECK (char_length(short_name) <= 16),
    display_name                TEXT NOT NULL,
    jurisdiction_code           TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    currency_code               TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    sharia_contract_type        TEXT NOT NULL CHECK (sharia_contract_type IN (
                                    'MURABAHA', 'MUTAJARA', 'TAWARRUQ', 'ISTISHNA', 'SALAM',
                                    'IJARAH', 'IMBT', 'IJARAH_MULTIJASA',
                                    'MUSYARAKAH_MMQ', 'MUDHARABAH_FINANCING', 'QARDH'
                                )),
    subject_matter_class        TEXT NOT NULL CHECK (subject_matter_class IN (
                                    'AYN_ASSET', 'MANFAAH_SERVICE', 'DHIMMAH_OBLIGATION', 'SHIRKAH_PARTICIPATORY'
                                )),
    precondition_mode           TEXT NOT NULL CHECK (precondition_mode IN (
                                    'DIRECT_PO_QABDH_FIRST', 'WAKALAH_QABDH_FIRST',
                                    'UPFRONT_RASUL_MAL_NO_PRIOR_ASSET', 'MANUFACTURE_SPEC_PROGRESS',
                                    'OWN_ASSET_OR_USUFRUCT_FIRST', 'OWN_SERVICE_RIGHT_FIRST',
                                    'PARTNERSHIP_CAPITAL_POOL', 'PRINCIPAL_ONLY_ZERO_MARKUP'
                                )),
    accounting_basis            TEXT NOT NULL CHECK (accounting_basis IN ('ACCRUAL_PERIODIC', 'ACCRUAL_UPFRONT', 'CASH_BASED')),
    allow_deferred_items        BOOLEAN GENERATED ALWAYS AS (accounting_basis <> 'CASH_BASED') STORED,
    pricing_method              TEXT NOT NULL CHECK (pricing_method IN (
                                    'FIXED_SALE_MARGIN', 'PROPORTIONAL_EFFECTIVE',
                                    'RENT_REVIEW_INDEXED', 'PROFIT_SHARING_NISBAH', 'ZERO_RETURN_QARDH'
                                )),
    early_settlement_policy     TEXT NOT NULL CHECK (early_settlement_policy IN ('IBRA_DISCRETIONARY', 'PRO_RATA_RENT', 'PAR_SETTLEMENT')),
    allow_floating_benchmark    BOOLEAN NOT NULL DEFAULT FALSE,
    wakalah_max_days            INT CHECK (wakalah_max_days IS NULL OR wakalah_max_days BETWEEN 1 AND 90),
    min_principal_minor         BIGINT NOT NULL CHECK (min_principal_minor > 0),
    default_principal_minor     BIGINT NOT NULL,
    max_principal_minor         BIGINT NOT NULL,
    min_tenor_months            INT NOT NULL CHECK (min_tenor_months >= 1),
    max_tenor_months            INT NOT NULL,
    default_margin_or_ujrah_bps INT NOT NULL DEFAULT 0 CHECK (default_margin_or_ujrah_bps >= 0),
    default_bank_nisbah_bps     INT CHECK (default_bank_nisbah_bps IS NULL OR default_bank_nisbah_bps BETWEEN 1 AND 9999),
    default_customer_nisbah_bps INT CHECK (default_customer_nisbah_bps IS NULL OR default_customer_nisbah_bps BETWEEN 1 AND 9999),
    default_template_id         UUID REFERENCES product_factory.contract_templates(template_id) ON DELETE RESTRICT,
    control_gl_code             TEXT NOT NULL, -- Logical pointer ONLY (zero FK to accounting!)
    dps_approval_doc_id         UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    dps_approved_by_staff_id    UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    status                      TEXT NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT', 'PENDING_DPS', 'ACTIVE', 'RETIRED')),
    created_at                  TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                  TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (product_id, accounting_basis),
    CONSTRAINT chk_fp_principal_band CHECK (
        default_principal_minor >= min_principal_minor
        AND max_principal_minor >= default_principal_minor
    ),
    CONSTRAINT chk_fp_tenor_band CHECK (max_tenor_months >= min_tenor_months),
    CONSTRAINT chk_gold_qardh_only CHECK (currency_code <> 'GOLD_G' OR sharia_contract_type = 'QARDH'),
    CONSTRAINT chk_id_wakalah_15d CHECK (
        jurisdiction_code <> 'ID' OR wakalah_max_days IS NULL OR wakalah_max_days <= 15
    ),
    CONSTRAINT chk_fiqh_contract_matrix CHECK (
        (sharia_contract_type IN ('MURABAHA', 'MUTAJARA', 'TAWARRUQ')
            AND subject_matter_class = 'AYN_ASSET'
            AND precondition_mode IN ('DIRECT_PO_QABDH_FIRST', 'WAKALAH_QABDH_FIRST')
            AND allow_floating_benchmark = FALSE
            AND pricing_method IN ('FIXED_SALE_MARGIN', 'PROPORTIONAL_EFFECTIVE'))
        OR (sharia_contract_type = 'SALAM'
            AND subject_matter_class = 'AYN_ASSET'
            AND precondition_mode = 'UPFRONT_RASUL_MAL_NO_PRIOR_ASSET'
            AND allow_floating_benchmark = FALSE
            AND pricing_method IN ('FIXED_SALE_MARGIN', 'PROPORTIONAL_EFFECTIVE'))
        OR (sharia_contract_type = 'ISTISHNA'
            AND subject_matter_class = 'AYN_ASSET'
            AND precondition_mode = 'MANUFACTURE_SPEC_PROGRESS'
            AND allow_floating_benchmark = FALSE
            AND pricing_method IN ('FIXED_SALE_MARGIN', 'PROPORTIONAL_EFFECTIVE'))
        OR (sharia_contract_type IN ('IJARAH', 'IMBT')
            AND subject_matter_class = 'MANFAAH_SERVICE'
            AND precondition_mode = 'OWN_ASSET_OR_USUFRUCT_FIRST')
        OR (sharia_contract_type = 'IJARAH_MULTIJASA'
            AND subject_matter_class = 'MANFAAH_SERVICE'
            AND precondition_mode = 'OWN_SERVICE_RIGHT_FIRST'
            AND allow_floating_benchmark = FALSE)
        OR (sharia_contract_type IN ('MUSYARAKAH_MMQ', 'MUDHARABAH_FINANCING')
            AND subject_matter_class = 'SHIRKAH_PARTICIPATORY'
            AND precondition_mode = 'PARTNERSHIP_CAPITAL_POOL'
            AND pricing_method = 'PROFIT_SHARING_NISBAH'
            AND default_margin_or_ujrah_bps = 0
            AND default_bank_nisbah_bps IS NOT NULL
            AND default_customer_nisbah_bps IS NOT NULL
            AND (default_bank_nisbah_bps + default_customer_nisbah_bps) = 10000)
        OR (sharia_contract_type = 'QARDH'
            AND subject_matter_class = 'DHIMMAH_OBLIGATION'
            AND precondition_mode = 'PRINCIPAL_ONLY_ZERO_MARKUP'
            AND pricing_method = 'ZERO_RETURN_QARDH'
            AND default_margin_or_ujrah_bps = 0
            AND allow_floating_benchmark = FALSE)
    )
);

COMMENT ON TABLE product_factory.financing_products IS
    'كتالوج منتجات التمويل الإسلامية الـ 11 النقية فقهياً (بديل m_product_loan + m_wc_loan_product): يفصل العقود حسب التصنيف الفقهي الرباعي، يمنع الربط العائم على المرابحة والسلم والاستصناع والقرض، ويقصر الذهب GOLD_G على القرض الحسن، ويفرض اعتماد عضو DPS_SC_MEM النشط قبل التفعيل.';

CREATE OR REPLACE FUNCTION product_factory.fn_guard_financing_product()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = product_factory, security_iam, doc_registry, pg_catalog AS $$
BEGIN
    IF NEW.status = 'ACTIVE' THEN
        IF NEW.dps_approval_doc_id IS NULL OR NOT doc_registry.fn_document_exists(NEW.dps_approval_doc_id) THEN
            RAISE EXCEPTION 'DPS_APPROVAL_DOC_REQUIRED: active product % requires a valid dps_approval_doc_id.', NEW.product_code;
        END IF;
        IF NOT security_iam.fn_staff_has_active_role(NEW.dps_approved_by_staff_id, 'DPS_SC_MEM') THEN
            RAISE EXCEPTION 'DPS_ROLE_REQUIRED: staff % does not hold an active DPS_SC_MEM role to activate product %.',
                NEW.dps_approved_by_staff_id, NEW.product_code;
        END IF;
    END IF;
    IF TG_OP = 'UPDATE' THEN
        NEW.updated_at := clock_timestamp();
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_financing_products_guard ON product_factory.financing_products;
CREATE TRIGGER trg_financing_products_guard
    BEFORE INSERT OR UPDATE ON product_factory.financing_products
    FOR EACH ROW EXECUTE FUNCTION product_factory.fn_guard_financing_product();

-- 1.3 `financing_product_charges` (6A.2)
CREATE TABLE IF NOT EXISTS product_factory.financing_product_charges (
    product_id     UUID NOT NULL REFERENCES product_factory.financing_products(product_id) ON DELETE CASCADE,
    charge_code    TEXT NOT NULL REFERENCES product_factory.charge_definitions(charge_code) ON DELETE RESTRICT,
    charge_timing  TEXT NOT NULL CHECK (charge_timing IN ('AT_ORIGINATION', 'AT_DISBURSEMENT', 'INSTALLMENT_BASED', 'OVERDUE_ONLY', 'AT_SETTLEMENT')),
    is_mandatory   BOOLEAN NOT NULL DEFAULT FALSE,
    PRIMARY KEY (product_id, charge_code)
);

COMMENT ON TABLE product_factory.financing_product_charges IS
    'ربط منتج التمويل برسوم الخدمة والغرامات الخيرية (بديل m_product_loan_charge): يفرض تطابق الدولة والعملة ويوجّه Ta''zir حصراً إلى صندوق الأموال الخيرية (Dana Kebajikan — 262100).';

CREATE OR REPLACE FUNCTION product_factory.fn_guard_fpc_jurisdiction_currency()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = product_factory, pg_catalog AS $$
DECLARE
    v_p_jur TEXT; v_p_ccy TEXT; v_c_jur TEXT; v_c_ccy TEXT;
BEGIN
    SELECT jurisdiction_code, currency_code INTO v_p_jur, v_p_ccy FROM product_factory.financing_products WHERE product_id = NEW.product_id;
    SELECT jurisdiction_code, currency_code INTO v_c_jur, v_c_ccy FROM product_factory.charge_definitions WHERE charge_code = NEW.charge_code;
    IF v_p_jur <> v_c_jur OR v_p_ccy <> v_c_ccy THEN
        RAISE EXCEPTION 'CHARGE_PRODUCT_MISMATCH: charge % (%/%) <> product (%/%)', NEW.charge_code, v_c_jur, v_c_ccy, v_p_jur, v_p_ccy;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_fpc_match ON product_factory.financing_product_charges;
CREATE TRIGGER trg_fpc_match
    BEFORE INSERT OR UPDATE ON product_factory.financing_product_charges
    FOR EACH ROW EXECUTE FUNCTION product_factory.fn_guard_fpc_jurisdiction_currency();

-- 1.4 `financing_product_overrides` (6A.3 + 6D.15)
CREATE TABLE IF NOT EXISTS product_factory.financing_product_overrides (
    product_id                  UUID PRIMARY KEY REFERENCES product_factory.financing_products(product_id) ON DELETE CASCADE,
    allow_margin_override       BOOLEAN NOT NULL DEFAULT FALSE,
    allow_tenor_override        BOOLEAN NOT NULL DEFAULT FALSE,
    allow_grace_override        BOOLEAN NOT NULL DEFAULT FALSE,
    allow_waterfall_override    BOOLEAN NOT NULL DEFAULT FALSE,
    allow_schedule_gap_override BOOLEAN NOT NULL DEFAULT FALSE,
    updated_at                  TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE product_factory.financing_product_overrides IS
    'صلاحيات تعديل الفرع لبعض شروط المنتج (بديل m_product_loan_configurable_attributes): الثوابت الشرعية غير قابلة للتجاوز إطلاقاً.';

-- 1.5 `financing_product_collateral_rules` (6A.4)
CREATE TABLE IF NOT EXISTS product_factory.financing_product_collateral_rules (
    product_id                    UUID PRIMARY KEY REFERENCES product_factory.financing_products(product_id) ON DELETE CASCADE,
    max_ftv_bps                   INT NOT NULL CHECK (max_ftv_bps BETWEEN 100 AND 10000),
    min_collateral_coverage_bps   INT NOT NULL DEFAULT 10000 CHECK (min_collateral_coverage_bps >= 0),
    min_own_hamish_jiddiyyah_bps  INT NOT NULL DEFAULT 0 CHECK (min_own_hamish_jiddiyyah_bps BETWEEN 0 AND 10000),
    min_guarantor_hold_bps        INT NOT NULL DEFAULT 0 CHECK (min_guarantor_hold_bps BETWEEN 0 AND 10000),
    kjpp_external_threshold_minor BIGINT NOT NULL DEFAULT 500000000000 CHECK (kjpp_external_threshold_minor > 0), -- Rp 5B (IDR minor_unit_exponent=2)
    updated_at                    TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE product_factory.financing_product_collateral_rules IS
    'قواعد الضمانات وهامش الجدية وتقييم KJPP الخارجي (بديل m_product_loan_guarantee_details): سقف Rp 5B في إندونيسيا = 500,000,000,000 وحدة صغرى.';

-- 1.6 `financing_schedule_policies` (6A.6)
CREATE TABLE IF NOT EXISTS product_factory.financing_schedule_policies (
    product_id                  UUID PRIMARY KEY REFERENCES product_factory.financing_products(product_id) ON DELETE CASCADE,
    allow_variable_installments BOOLEAN NOT NULL DEFAULT FALSE,
    min_gap_days                INT NOT NULL DEFAULT 1 CHECK (min_gap_days >= 1),
    max_gap_days                INT NOT NULL DEFAULT 366 CHECK (max_gap_days >= min_gap_days),
    allow_balloon               BOOLEAN NOT NULL DEFAULT FALSE,
    allow_multi_tranche         BOOLEAN NOT NULL DEFAULT FALSE,
    max_tranches                INT NOT NULL DEFAULT 1 CHECK (max_tranches >= 1),
    month_end_clamp_mode        TEXT NOT NULL DEFAULT 'CLAMP_TO_MONTH_END' CHECK (month_end_clamp_mode IN ('CLAMP_TO_MONTH_END', 'ROLL_NEXT_BUSINESS_DAY'))
);

COMMENT ON TABLE product_factory.financing_schedule_policies IS
    'سياسات جدولة الأقساط الموسمية والمتغيرة والصرف المرحلي (بديل m_product_loan_variable_installment_config).';

-- 1.7 `financing_customer_tier_rules` (6A.7 — INT4RANGE + GiST)
CREATE TABLE IF NOT EXISTS product_factory.financing_customer_tier_rules (
    tier_rule_id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    product_id            UUID NOT NULL REFERENCES product_factory.financing_products(product_id) ON DELETE CASCADE,
    cycle_range           INT4RANGE NOT NULL CHECK (NOT isempty(cycle_range) AND lower(cycle_range) >= 1),
    min_amount_minor      BIGINT NOT NULL CHECK (min_amount_minor > 0),
    default_amount_minor  BIGINT NOT NULL,
    max_amount_minor      BIGINT NOT NULL CHECK (max_amount_minor >= default_amount_minor AND default_amount_minor >= min_amount_minor),
    margin_discount_bps   INT NOT NULL DEFAULT 0 CHECK (margin_discount_bps BETWEEN 0 AND 2000),
    EXCLUDE USING GIST (product_id WITH =, cycle_range WITH &&)
);

COMMENT ON TABLE product_factory.financing_customer_tier_rules IS
    'سلّم تدرّج الثقة للعميل المتكرر (بديل m_product_loan_variations_borrower_cycle): يمنع تداخل الدورات بـ INT4RANGE + EXCLUDE USING GIST.';

-- 1.8 `product_credit_bureau_rules` (6A.8)
CREATE TABLE IF NOT EXISTS product_factory.product_credit_bureau_rules (
    product_id                   UUID NOT NULL REFERENCES product_factory.financing_products(product_id) ON DELETE CASCADE,
    bureau_code                  TEXT NOT NULL REFERENCES ref_data.credit_bureau_registry(bureau_code) ON DELETE RESTRICT,
    is_mandatory                 BOOLEAN NOT NULL DEFAULT TRUE,
    stale_period_days            INT NOT NULL DEFAULT 30 CHECK (stale_period_days BETWEEN 1 AND 365),
    allow_failure_override_4eyes BOOLEAN NOT NULL DEFAULT FALSE,
    PRIMARY KEY (product_id, bureau_code)
);

COMMENT ON TABLE product_factory.product_credit_bureau_rules IS
    'إلزامية فحص مكتب الائتمان الوطني (SLIK OJK / CCRIS / SIMAH — بديل m_creditbureau_loanproduct_mapping) مع منع التجاوز الصامت عند تعطل الخادم.';

CREATE OR REPLACE FUNCTION product_factory.fn_guard_cb_rule_jurisdiction()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = product_factory, ref_data, pg_catalog AS $$
DECLARE v_p_jur TEXT; v_b_jur TEXT;
BEGIN
    SELECT jurisdiction_code INTO v_p_jur FROM product_factory.financing_products WHERE product_id = NEW.product_id;
    SELECT jurisdiction_code INTO v_b_jur FROM ref_data.credit_bureau_registry WHERE bureau_code = NEW.bureau_code;
    IF v_p_jur <> v_b_jur THEN
        RAISE EXCEPTION 'CREDIT_BUREAU_JURISDICTION_MISMATCH: bureau % (%) <> product (%).', NEW.bureau_code, v_b_jur, v_p_jur;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_cb_rule_jurisdiction ON product_factory.product_credit_bureau_rules;
CREATE TRIGGER trg_cb_rule_jurisdiction
    BEFORE INSERT OR UPDATE ON product_factory.product_credit_bureau_rules
    FOR EACH ROW EXECUTE FUNCTION product_factory.fn_guard_cb_rule_jurisdiction();

-- 1.9 `financing_pricing_incentives` (6A.9 — fixes `entiry_type` typo!)
CREATE TABLE IF NOT EXISTS product_factory.financing_pricing_incentives (
    incentive_id     UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    product_id       UUID NOT NULL REFERENCES product_factory.financing_products(product_id) ON DELETE CASCADE,
    entity_type      TEXT NOT NULL CHECK (entity_type IN ('CUSTOMER_SEGMENT', 'INSTITUTION_STAFF', 'GREEN_FINANCING', 'REPEAT_CUSTOMER')),
    attribute_code   TEXT NOT NULL,
    condition_op     TEXT NOT NULL CHECK (condition_op IN ('EQ', 'NEQ', 'GTE', 'LTE', 'IN')),
    attribute_value  TEXT NOT NULL,
    incentive_kind   TEXT NOT NULL CHECK (incentive_kind IN ('MARGIN_DISCOUNT_BPS', 'UJRAH_FEE_WAIVER_BPS', 'FIXED_REBATE_MINOR')),
    incentive_value  BIGINT NOT NULL CHECK (incentive_value > 0),
    valid_range      DATERANGE NOT NULL CHECK (NOT isempty(valid_range)),
    is_active        BOOLEAN NOT NULL DEFAULT TRUE
);

COMMENT ON TABLE product_factory.financing_pricing_incentives IS
    'حوافز وخصومات التسعير المشروطة للفئات الخاصة (بديل m_interest_incentives مع إصلاح خطأ entiry_type).';

-- 1.10 `financing_allocation_rules` (6B.5 + 6B.7 + 2D.7 — HORIZONTAL & VERTICAL + DPS gate!)
CREATE TABLE IF NOT EXISTS product_factory.financing_allocation_rules (
    rule_id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    product_id               UUID NOT NULL REFERENCES product_factory.financing_products(product_id) ON DELETE CASCADE,
    jurisdiction_code        TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    direction                TEXT NOT NULL CHECK (direction IN ('PAYMENT_WATERFALL', 'CREDIT_REVERSAL_WATERFALL')),
    transaction_type         TEXT NOT NULL CHECK (transaction_type IN ('DEFAULT', 'REPAYMENT', 'EARLY_SETTLEMENT_IBRA', 'CHARGEBACK', 'REFUND', 'WRITEOFF_RECOVERY')),
    processing_mode          TEXT NOT NULL CHECK (processing_mode IN ('HORIZONTAL', 'VERTICAL')),
    bucket_order             TEXT[] NOT NULL CHECK (
                                 cardinality(bucket_order) >= 1
                                 AND bucket_order <@ ARRAY['PRINCIPAL', 'MARGIN_OR_UJRAH', 'UJRAH_FEE', 'TAWIDH_ACTUAL_LOSS', 'TAZIR_DANA_KEBAJIKAN']::TEXT[]
                             ),
    future_installment_rule  TEXT NOT NULL DEFAULT 'NEXT_INSTALLMENT' CHECK (future_installment_rule IN ('NEXT_INSTALLMENT', 'LAST_INSTALLMENT', 'PROPORTIONAL_REAMORTIZE')),
    dps_approved_by_staff_id UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    is_active                BOOLEAN NOT NULL DEFAULT FALSE,
    UNIQUE (product_id, direction, transaction_type)
);

COMMENT ON TABLE product_factory.financing_allocation_rules IS
    'قواعد شلال السداد والاسترداد الشرعي على مستوى المنتج (يدعم الوضعين HORIZONTAL وVERTICAL حسب الدولة والبنك والاتفاق باعتماد DPS_SC_MEM).';

CREATE OR REPLACE FUNCTION product_factory.fn_guard_allocation_rule()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = product_factory, security_iam, pg_catalog AS $$
DECLARE
    v_contract TEXT;
    v_distinct INT;
BEGIN
    SELECT COUNT(DISTINCT b) INTO v_distinct FROM unnest(NEW.bucket_order) AS b;
    IF v_distinct <> cardinality(NEW.bucket_order) THEN
        RAISE EXCEPTION 'ALLOCATION_DUPLICATE_BUCKET: bucket_order contains duplicate entries.';
    END IF;
    SELECT sharia_contract_type INTO v_contract FROM product_factory.financing_products WHERE product_id = NEW.product_id;
    IF NEW.future_installment_rule = 'PROPORTIONAL_REAMORTIZE'
       AND v_contract IN ('MURABAHA', 'MUTAJARA', 'TAWARRUQ', 'SALAM', 'ISTISHNA', 'QARDH') THEN
        RAISE EXCEPTION 'REAMORTIZE_FORBIDDEN_ON_FIXED_DEBT: % cannot use PROPORTIONAL_REAMORTIZE waterfall.', v_contract;
    END IF;
    IF NEW.is_active AND NOT security_iam.fn_staff_has_active_role(NEW.dps_approved_by_staff_id, 'DPS_SC_MEM') THEN
        RAISE EXCEPTION 'DPS_ROLE_REQUIRED: active allocation rule requires an active DPS_SC_MEM approval.';
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_financing_allocation_guard ON product_factory.financing_allocation_rules;
CREATE TRIGGER trg_financing_allocation_guard
    BEFORE INSERT OR UPDATE ON product_factory.financing_allocation_rules
    FOR EACH ROW EXECUTE FUNCTION product_factory.fn_guard_allocation_rule();

-- 1.11 `financing_product_benchmarks` (2D.2 — Bans Floating on Fixed Contracts!)
CREATE TABLE IF NOT EXISTS product_factory.financing_product_benchmarks (
    product_id      UUID NOT NULL REFERENCES product_factory.financing_products(product_id) ON DELETE CASCADE,
    benchmark_code  TEXT NOT NULL REFERENCES ref_data.benchmark_rates(benchmark_code) ON DELETE RESTRICT,
    usage_mode      TEXT NOT NULL CHECK (usage_mode IN ('PRE_CONTRACT_PRICING_ONLY', 'PERIODIC_IJARAH_RENT_REVIEW', 'SHADOW_YIELD_ANALYTICS')),
    spread_bps      INT NOT NULL DEFAULT 0 CHECK (spread_bps BETWEEN -2000 AND 5000),
    PRIMARY KEY (product_id, benchmark_code)
);

COMMENT ON TABLE product_factory.financing_product_benchmarks IS
    'ربط المنتج بمؤشر مرجعي (BI-Rate / IndONIA / SAIBOR / KLIBOR): يُقصر على التسعير قبل العقد أو التحليل المحاسبي العكسي، ولا يُسمح بالمراجعة الدورية إلا في الإجارة/IMBT فقط.';

CREATE OR REPLACE FUNCTION product_factory.fn_guard_product_benchmark()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = product_factory, pg_catalog AS $$
DECLARE v_contract TEXT; v_float BOOLEAN;
BEGIN
    SELECT sharia_contract_type, allow_floating_benchmark INTO v_contract, v_float
    FROM product_factory.financing_products WHERE product_id = NEW.product_id;
    IF NEW.usage_mode = 'PERIODIC_IJARAH_RENT_REVIEW'
       AND NOT (v_contract IN ('IJARAH', 'IMBT') AND v_float = TRUE) THEN
        RAISE EXCEPTION 'FLOATING_BENCHMARK_FORBIDDEN: contract % cannot bind periodic benchmark review.', v_contract;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_product_benchmark_guard ON product_factory.financing_product_benchmarks;
CREATE TRIGGER trg_product_benchmark_guard
    BEFORE INSERT OR UPDATE ON product_factory.financing_product_benchmarks
    FOR EACH ROW EXECUTE FUNCTION product_factory.fn_guard_product_benchmark();

-- 1.12 `delinquency_buckets` (6C.1)
CREATE TABLE IF NOT EXISTS product_factory.delinquency_buckets (
    bucket_id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    jurisdiction_code TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    bucket_code       TEXT NOT NULL UNIQUE CHECK (bucket_code ~ '^[A-Z0-9_-]+$'),
    bucket_name       TEXT NOT NULL,
    grace_days        INT NOT NULL DEFAULT 0 CHECK (grace_days >= 0),
    is_active         BOOLEAN NOT NULL DEFAULT TRUE
);

COMMENT ON TABLE product_factory.delinquency_buckets IS
    'سلّات تصنيف التعثر متعددة الدول (بديل m_delinquency_bucket): تُوحّد أيام السماح بين العقد والقسط وتزيل تسرّب WORKING_CAPITAL.';

-- 1.13 `delinquency_ranges` (6C.3)
CREATE TABLE IF NOT EXISTS product_factory.delinquency_ranges (
    range_id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    jurisdiction_code     TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    range_code            TEXT NOT NULL CHECK (range_code ~ '^[A-Z0-9_-]+$'),
    classification_name   TEXT NOT NULL,
    kol_code              TEXT, -- e.g. KOL_1 .. KOL_5 (POJK 40/2019)
    min_age_days          INT NOT NULL CHECK (min_age_days >= 0),
    max_age_days          INT CHECK (max_age_days IS NULL OR max_age_days >= min_age_days),
    is_npa_trigger        BOOLEAN NOT NULL DEFAULT FALSE,
    default_provision_bps INT NOT NULL DEFAULT 0 CHECK (default_provision_bps BETWEEN 0 AND 10000),
    UNIQUE (jurisdiction_code, range_code)
);

COMMENT ON TABLE product_factory.delinquency_ranges IS
    'درجات التعثر ونسب المخصص الافتراضية (POJK 40/2019 Kolektibilitas 1–5 / BNM / SAMA — بديل m_delinquency_range).';

-- 1.14 `delinquency_bucket_ranges` (6C.2 — GiST exclusion scoped PER bucket_id!)
CREATE TABLE IF NOT EXISTS product_factory.delinquency_bucket_ranges (
    bucket_range_id  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    bucket_id        UUID NOT NULL REFERENCES product_factory.delinquency_buckets(bucket_id) ON DELETE CASCADE,
    range_id         UUID NOT NULL REFERENCES product_factory.delinquency_ranges(range_id) ON DELETE RESTRICT,
    dpd_range        INT4RANGE NOT NULL CHECK (NOT isempty(dpd_range) AND lower(dpd_range) >= 0),
    UNIQUE (bucket_id, range_id),
    EXCLUDE USING GIST (bucket_id WITH =, dpd_range WITH &&)
);

COMMENT ON TABLE product_factory.delinquency_bucket_ranges IS
    'ربط السلّة بدرجاتها مع منع تداخل أيام التأخير داخل كل سلّة على حدة (يسمح بوجود سلّة تجزئة شهرية وسلّة ميكرو أسبوعية في نفس الدولة!).';

CREATE OR REPLACE FUNCTION product_factory.fn_guard_bucket_range_jurisdiction()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = product_factory, pg_catalog AS $$
DECLARE v_b_jur TEXT; v_r_jur TEXT;
BEGIN
    SELECT jurisdiction_code INTO v_b_jur FROM product_factory.delinquency_buckets WHERE bucket_id = NEW.bucket_id;
    SELECT jurisdiction_code INTO v_r_jur FROM product_factory.delinquency_ranges  WHERE range_id  = NEW.range_id;
    IF v_b_jur <> v_r_jur THEN
        RAISE EXCEPTION 'DELINQUENCY_JURISDICTION_MISMATCH: bucket (%) <> range (%).', v_b_jur, v_r_jur;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_bucket_range_jur ON product_factory.delinquency_bucket_ranges;
CREATE TRIGGER trg_bucket_range_jur
    BEFORE INSERT OR UPDATE ON product_factory.delinquency_bucket_ranges
    FOR EACH ROW EXECUTE FUNCTION product_factory.fn_guard_bucket_range_jurisdiction();

-- 1.15 `covenant_breach_rules` (6D.21 + 2E.5 — Zero Ribawi Rate Hikes!)
CREATE TABLE IF NOT EXISTS product_factory.covenant_breach_rules (
    rule_id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    jurisdiction_code        TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    rule_code                TEXT NOT NULL UNIQUE CHECK (rule_code ~ '^[A-Z0-9_-]+$'),
    metric_kind              TEXT NOT NULL CHECK (metric_kind IN ('MIN_CASH_COLLECTION_BPS', 'SALES_VOLUME_RATIO_BPS', 'DSCR_FLOOR_BPS', 'ZAKAT_HAWL_AUDIT')),
    eval_frequency           TEXT NOT NULL CHECK (eval_frequency IN ('WEEKLY', 'MONTHLY', 'QUARTERLY', 'ANNUAL_HAWL')),
    near_breach_threshold_bps INT NOT NULL CHECK (near_breach_threshold_bps BETWEEN 0 AND 10000),
    breach_threshold_bps     INT NOT NULL CHECK (breach_threshold_bps BETWEEN 0 AND 10000),
    breach_action            TEXT NOT NULL CHECK (breach_action IN (
                                 'EWS_ALERT_ONLY', 'FREEZE_UNDRAWN_TRANCHE',
                                 'REQUEST_ADDITIONAL_RAHN', 'RESTRUCTURING_REVIEW', 'PRODUCTIVE_ZAKAT_AUDIT'
                             )),
    is_active                BOOLEAN NOT NULL DEFAULT TRUE
);

COMMENT ON TABLE product_factory.covenant_breach_rules IS
    'قواعد العهود المالية والإنذار المبكر لتمويل رأس المال العامل (بديل m_wc_near_breach + 2E.5): بلا أي زيادة ربوية في السعر!';

-- ============================================================================
-- 2. TIER T3.1: `collateral` (4 Tables — Zero FKs to origination/trade_asset/T4!)
-- ============================================================================

-- 2.1 `collateral_assets` (5B.18)
CREATE TABLE IF NOT EXISTS collateral.collateral_assets (
    collateral_id                 UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    collateral_no                 TEXT NOT NULL UNIQUE CHECK (char_length(collateral_no) >= 3),
    jurisdiction_code             TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    office_code                   TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path                 extensions.ltree NOT NULL,
    owner_party_id                UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    collateral_kind               TEXT NOT NULL CHECK (collateral_kind IN (
                                      'LAND_BUILDING_SHM', 'STRATA_SHGB', 'VEHICLE_BPKB',
                                      'MACHINERY_EQUIPMENT', 'INVENTORY_STOCK', 'GOLD_BULLION',
                                      'CASH_DEPOSIT_LIEN', 'SUKUK_SECURITIES', 'CORPORATE_GUARANTEE'
                                  )),
    legal_title_no                TEXT,
    currency_code                 TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    latest_market_value_minor     BIGINT NOT NULL DEFAULT 0 CHECK (latest_market_value_minor >= 0),
    latest_liquidation_value_minor BIGINT NOT NULL DEFAULT 0 CHECK (latest_liquidation_value_minor >= 0),
    latest_appraisal_date         DATE,
    ownership_doc_id              UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    status                        TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'PLEDGED', 'IN_FORECLOSURE', 'LIQUIDATED', 'RELEASED')),
    created_at                    TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                    TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE collateral.collateral_assets IS
    'سجل الأصول المرهونة والضمانات (بديل m_client_collateral_management — بند 5B.18): مفصول في T3 بلا أي FK صاعد إلى العقود.';

CREATE OR REPLACE FUNCTION collateral.fn_sync_collateral_office()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = collateral, ref_data, extensions, pg_catalog AS $$
DECLARE v_jur TEXT;
BEGIN
    SELECT org_path, jurisdiction_code INTO NEW.home_org_path, v_jur
    FROM ref_data.offices WHERE office_code = NEW.office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: %', NEW.office_code;
    END IF;
    IF v_jur <> NEW.jurisdiction_code THEN
        RAISE EXCEPTION 'OFFICE_JURISDICTION_MISMATCH: office % (%) <> collateral (%)', NEW.office_code, v_jur, NEW.jurisdiction_code;
    END IF;
    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_collateral_assets_office ON collateral.collateral_assets;
CREATE TRIGGER trg_collateral_assets_office
    BEFORE INSERT OR UPDATE OF office_code, jurisdiction_code ON collateral.collateral_assets
    FOR EACH ROW EXECUTE FUNCTION collateral.fn_sync_collateral_office();

DROP TRIGGER IF EXISTS trg_collateral_assets_no_del ON collateral.collateral_assets;
CREATE TRIGGER trg_collateral_assets_no_del
    BEFORE DELETE ON collateral.collateral_assets
    FOR EACH ROW EXECUTE FUNCTION collateral.fn_block_audit_erasure();

-- 2.2 `collateral_appraisals` (Append-Only! Enforces OJK Rp 5B KJPP gate!)
CREATE TABLE IF NOT EXISTS collateral.collateral_appraisals (
    appraisal_id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    collateral_id           UUID NOT NULL REFERENCES collateral.collateral_assets(collateral_id) ON DELETE RESTRICT,
    appraisal_kind          TEXT NOT NULL CHECK (appraisal_kind IN ('INTERNAL_AO', 'EXTERNAL_KJPP')),
    appraiser_staff_id      UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    external_kjpp_party_id  UUID REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    appraisal_date          DATE NOT NULL,
    valid_until_date        DATE NOT NULL CHECK (valid_until_date > appraisal_date),
    currency_code           TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    market_value_minor      BIGINT NOT NULL CHECK (market_value_minor > 0),
    liquidation_value_minor BIGINT NOT NULL CHECK (liquidation_value_minor > 0 AND liquidation_value_minor <= market_value_minor),
    haircut_bps             INT NOT NULL CHECK (haircut_bps BETWEEN 0 AND 10000),
    report_doc_id           UUID NOT NULL REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_appraisal_actor CHECK (
        (appraisal_kind = 'INTERNAL_AO'   AND appraiser_staff_id IS NOT NULL)
        OR (appraisal_kind = 'EXTERNAL_KJPP' AND external_kjpp_party_id IS NOT NULL)
    )
);

COMMENT ON TABLE collateral.collateral_appraisals IS
    'تقييمات الضمانات (LPA داخلي / KJPP خارجي مستقل — إلحاق فقط): يفرض تقييم KJPP خارجياً في إندونيسيا للأصول التي تبلغ قيمتها Rp 5B (500,000,000,000 وحدة صغرى) فأكثر.';

DROP TRIGGER IF EXISTS trg_appraisals_append_only ON collateral.collateral_appraisals;
CREATE TRIGGER trg_appraisals_append_only
    BEFORE UPDATE OR DELETE ON collateral.collateral_appraisals
    FOR EACH ROW EXECUTE FUNCTION collateral.fn_block_audit_erasure();

CREATE OR REPLACE FUNCTION collateral.fn_guard_and_sync_appraisal()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = collateral, pg_catalog AS $$
DECLARE v_asset collateral.collateral_assets%ROWTYPE;
BEGIN
    SELECT * INTO v_asset FROM collateral.collateral_assets WHERE collateral_id = NEW.collateral_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'COLLATERAL_NOT_FOUND: %', NEW.collateral_id;
    END IF;
    IF v_asset.currency_code <> NEW.currency_code THEN
        RAISE EXCEPTION 'APPRAISAL_CURRENCY_MISMATCH: appraisal % <> asset %', NEW.currency_code, v_asset.currency_code;
    END IF;
    -- OJK rule: IDR Rp 5,000,000,000 = 500,000,000,000 minor units (exponent 2)
    IF v_asset.jurisdiction_code = 'ID'
       AND NEW.currency_code = 'IDR'
       AND NEW.market_value_minor >= 500000000000
       AND NEW.appraisal_kind <> 'EXTERNAL_KJPP' THEN
        RAISE EXCEPTION 'KJPP_EXTERNAL_APPRAISAL_REQUIRED: ID collateral valued at % minor units (>= Rp 5B) requires EXTERNAL_KJPP appraisal.', NEW.market_value_minor;
    END IF;
    UPDATE collateral.collateral_assets
    SET latest_market_value_minor      = NEW.market_value_minor,
        latest_liquidation_value_minor = NEW.liquidation_value_minor,
        latest_appraisal_date          = NEW.appraisal_date,
        updated_at                     = clock_timestamp()
    WHERE collateral_id = NEW.collateral_id;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_appraisals_guard ON collateral.collateral_appraisals;
CREATE TRIGGER trg_appraisals_guard
    BEFORE INSERT ON collateral.collateral_appraisals
    FOR EACH ROW EXECUTE FUNCTION collateral.fn_guard_and_sync_appraisal();

-- 2.3 `collateral_liens` (HT-el / SKMHT / Fidusia / Rahn / Kafalah)
CREATE TABLE IF NOT EXISTS collateral.collateral_liens (
    lien_id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    collateral_id        UUID NOT NULL REFERENCES collateral.collateral_assets(collateral_id) ON DELETE RESTRICT,
    lien_type            TEXT NOT NULL CHECK (lien_type IN ('HT_EL', 'SKMHT', 'FIDUSIA', 'RAHN_CUSTODY', 'GADAI_CASH_HOLD', 'KAFALAH_DEED')),
    lien_rank            SMALLINT NOT NULL CHECK (lien_rank BETWEEN 1 AND 5),
    guarantor_party_id   UUID REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    pledged_amount_minor BIGINT NOT NULL CHECK (pledged_amount_minor > 0),
    registration_ref     TEXT,
    notary_name          TEXT,
    deed_doc_id          UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    status               TEXT NOT NULL DEFAULT 'PENDING_PERFECTION' CHECK (status IN ('PENDING_PERFECTION', 'PERFECTED_ACTIVE', 'RELEASED', 'EXECUTED')),
    created_at           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE collateral.collateral_liens IS
    'القيود القانونية للرهن والكفالة (HT-el / Fidusia / Rahn / Kafalah): يمنع تكرار المرتبة الأولى ويحمي من تجاوز قيمة التصفية.';

CREATE UNIQUE INDEX IF NOT EXISTS uq_collateral_active_rank
    ON collateral.collateral_liens (collateral_id, lien_rank)
    WHERE status IN ('PENDING_PERFECTION', 'PERFECTED_ACTIVE');

CREATE OR REPLACE FUNCTION collateral.fn_guard_collateral_lien()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = collateral, pg_catalog AS $$
DECLARE
    v_asset collateral.collateral_assets%ROWTYPE;
    v_total BIGINT;
BEGIN
    SELECT * INTO v_asset FROM collateral.collateral_assets WHERE collateral_id = NEW.collateral_id FOR UPDATE;
    IF NEW.lien_type = 'KAFALAH_DEED' THEN
        IF NEW.guarantor_party_id IS NULL OR NEW.guarantor_party_id = v_asset.owner_party_id THEN
            RAISE EXCEPTION 'INVALID_KAFALAH_GUARANTOR: KAFALAH_DEED requires a distinct third-party guarantor.';
        END IF;
    END IF;
    IF NEW.status IN ('PENDING_PERFECTION', 'PERFECTED_ACTIVE') AND v_asset.latest_liquidation_value_minor > 0 THEN
        SELECT COALESCE(SUM(pledged_amount_minor), 0) INTO v_total
        FROM collateral.collateral_liens
        WHERE collateral_id = NEW.collateral_id
          AND status IN ('PENDING_PERFECTION', 'PERFECTED_ACTIVE')
          AND lien_id <> NEW.lien_id;
        IF (v_total + NEW.pledged_amount_minor) > v_asset.latest_liquidation_value_minor THEN
            RAISE EXCEPTION 'COLLATERAL_OVER_PLEDGED: total liens % > liquidation value %.',
                (v_total + NEW.pledged_amount_minor), v_asset.latest_liquidation_value_minor;
        END IF;
    END IF;
    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_collateral_liens_guard ON collateral.collateral_liens;
CREATE TRIGGER trg_collateral_liens_guard
    BEFORE INSERT OR UPDATE ON collateral.collateral_liens
    FOR EACH ROW EXECUTE FUNCTION collateral.fn_guard_collateral_lien();

DROP TRIGGER IF EXISTS trg_collateral_liens_no_del ON collateral.collateral_liens;
CREATE TRIGGER trg_collateral_liens_no_del
    BEFORE DELETE ON collateral.collateral_liens
    FOR EACH ROW EXECUTE FUNCTION collateral.fn_block_audit_erasure();

-- 2.4 `foreclosed_assets_ayda` (AYDA — logical `source_contract_ref` ONLY, zero T4 FK!)
CREATE TABLE IF NOT EXISTS collateral.foreclosed_assets_ayda (
    ayda_id                     UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    jurisdiction_code           TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    office_code                 TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path               extensions.ltree NOT NULL,
    collateral_id               UUID NOT NULL REFERENCES collateral.collateral_assets(collateral_id) ON DELETE RESTRICT,
    source_contract_ref         UUID, -- Logical pointer ONLY (no upward FK to T4 financing!)
    acquisition_date            DATE NOT NULL,
    currency_code               TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    carrying_amount_minor       BIGINT NOT NULL CHECK (carrying_amount_minor >= 0),
    net_realizable_value_minor  BIGINT NOT NULL CHECK (net_realizable_value_minor >= 0),
    mandatory_disposal_deadline DATE NOT NULL CHECK (mandatory_disposal_deadline > acquisition_date),
    disposal_status             TEXT NOT NULL DEFAULT 'HELD_FOR_SALE' CHECK (disposal_status IN ('HELD_FOR_SALE', 'SOLD', 'IMPAIRED_WRITTEN_DOWN')),
    sale_proceeds_minor         BIGINT CHECK (sale_proceeds_minor IS NULL OR sale_proceeds_minor >= 0),
    created_at                  TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                  TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE collateral.foreclosed_assets_ayda IS
    'الأصول المستولى عليها للتصفية (AYDA — POJK 40/2019): تحمل مرجعاً منطقياً للعقد فقط دون FK صاعد نحو T4.';

DROP TRIGGER IF EXISTS trg_ayda_office ON collateral.foreclosed_assets_ayda;
CREATE TRIGGER trg_ayda_office
    BEFORE INSERT OR UPDATE OF office_code, jurisdiction_code ON collateral.foreclosed_assets_ayda
    FOR EACH ROW EXECUTE FUNCTION collateral.fn_sync_collateral_office();

DROP TRIGGER IF EXISTS trg_ayda_no_del ON collateral.foreclosed_assets_ayda;
CREATE TRIGGER trg_ayda_no_del
    BEFORE DELETE ON collateral.foreclosed_assets_ayda
    FOR EACH ROW EXECUTE FUNCTION collateral.fn_block_audit_erasure();

-- ============================================================================
-- 3. TIER T3.2: `origination` (7 Tables — Omar's Stages 1–2 + Wa'd + Counter-Values)
-- ============================================================================

CREATE OR REPLACE FUNCTION origination.fn_sync_office_path()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = origination, ref_data, extensions, pg_catalog AS $$
DECLARE v_jur TEXT;
BEGIN
    SELECT org_path, jurisdiction_code INTO NEW.home_org_path, v_jur
    FROM ref_data.offices WHERE office_code = NEW.office_code;
    IF NOT FOUND THEN RAISE EXCEPTION 'OFFICE_NOT_FOUND: %', NEW.office_code; END IF;
    IF v_jur <> NEW.jurisdiction_code THEN
        RAISE EXCEPTION 'OFFICE_JURISDICTION_MISMATCH: office % (%) <> row (%)', NEW.office_code, v_jur, NEW.jurisdiction_code;
    END IF;
    RETURN NEW;
END;
$$;

-- 3.1 `origination_channels` (6C.15 — Dealer/Developer/Agent with `coverage_org_path`!)
CREATE TABLE IF NOT EXISTS origination.origination_channels (
    channel_id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    channel_code         TEXT NOT NULL UNIQUE CHECK (channel_code ~ '^[A-Z0-9_-]+$'),
    party_id             UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    jurisdiction_code    TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    coverage_office_code TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    coverage_org_path    extensions.ltree NOT NULL,
    channel_type         TEXT NOT NULL CHECK (channel_type IN (
                             'AUTO_DEALER', 'PROPERTY_DEVELOPER', 'LAKU_PANDAI_AGENT',
                             'BMT_PARTNER', 'FINTECH_AGGREGATOR', 'CORPORATE_BROKER'
                         )),
    commission_ujrah_bps INT NOT NULL DEFAULT 0 CHECK (commission_ujrah_bps BETWEEN 0 AND 2000),
    status               TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'SUSPENDED', 'TERMINATED')),
    created_at           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE origination.origination_channels IS
    'قنوات الوساطة وجلب التمويل (بديل m_loan_originator): يرتبط المطور/المعرض بـ party.parties كمورّد/شريك وبنطاق coverage_org_path مرئي لفروع المنطقة، ويتصل بـ trade_asset لإصدار أمر الشراء PO مباشرةً!';

CREATE OR REPLACE FUNCTION origination.fn_guard_channel()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = origination, ref_data, party, extensions, pg_catalog AS $$
DECLARE v_kyc TEXT; v_roles TEXT[]; v_jur TEXT;
BEGIN
    SELECT org_path, jurisdiction_code INTO NEW.coverage_org_path, v_jur
    FROM ref_data.offices WHERE office_code = NEW.coverage_office_code;
    IF NOT FOUND OR v_jur <> NEW.jurisdiction_code THEN
        RAISE EXCEPTION 'CHANNEL_OFFICE_JURISDICTION_MISMATCH: % / %', NEW.coverage_office_code, NEW.jurisdiction_code;
    END IF;
    SELECT kyc_status, party_roles INTO v_kyc, v_roles FROM party.parties WHERE party_id = NEW.party_id;
    IF v_kyc <> 'ACTIVE' OR NOT (v_roles && ARRAY['SUPPLIER', 'VENDOR', 'CHANNEL_PARTNER']::TEXT[]) THEN
        RAISE EXCEPTION 'INVALID_CHANNEL_PARTY: party % must be ACTIVE with SUPPLIER/VENDOR/CHANNEL_PARTNER role.', NEW.party_id;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_orig_channels_guard ON origination.origination_channels;
CREATE TRIGGER trg_orig_channels_guard
    BEFORE INSERT OR UPDATE ON origination.origination_channels
    FOR EACH ROW EXECUTE FUNCTION origination.fn_guard_channel();

DROP TRIGGER IF EXISTS trg_orig_channels_no_del ON origination.origination_channels;
CREATE TRIGGER trg_orig_channels_no_del
    BEFORE DELETE ON origination.origination_channels
    FOR EACH ROW EXECUTE FUNCTION origination.fn_block_audit_erasure();

-- 3.2 `financing_applications` (6A.10 LOS Decomposition — Stages 1–2!)
CREATE TABLE IF NOT EXISTS origination.financing_applications (
    application_id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    application_no                TEXT NOT NULL UNIQUE CHECK (char_length(application_no) >= 3),
    jurisdiction_code             TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    office_code                   TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path                 extensions.ltree NOT NULL,
    applicant_party_id            UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    product_id                    UUID NOT NULL REFERENCES product_factory.financing_products(product_id) ON DELETE RESTRICT,
    sharia_contract_type          TEXT NOT NULL,
    currency_code                 TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    requested_amount_minor        BIGINT NOT NULL CHECK (requested_amount_minor > 0),
    approved_amount_minor         BIGINT CHECK (approved_amount_minor IS NULL OR approved_amount_minor > 0),
    proposed_margin_or_ujrah_minor BIGINT NOT NULL DEFAULT 0 CHECK (proposed_margin_or_ujrah_minor >= 0),
    proposed_tenor_months         INT NOT NULL CHECK (proposed_tenor_months >= 1),
    dsr_bps                       INT CHECK (dsr_bps IS NULL OR dsr_bps BETWEEN 0 AND 10000),
    five_c_assessment_json        JSONB NOT NULL DEFAULT '{}'::JSONB,
    slik_check_status             TEXT NOT NULL DEFAULT 'PENDING' CHECK (slik_check_status IN ('PENDING', 'KOL_1_CLEAR', 'KOL_2_WATCH', 'ADVERSE_REJECT', 'OVERRIDE_4EYES')),
    slik_checked_on               DATE,
    slik_report_doc_id            UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    target_deposit_account_ref    UUID, -- Logical pointer ONLY (no upward T4 FK!)
    rm_staff_id                   UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    approval_ticket_id            UUID REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    lifecycle_stage               TEXT NOT NULL DEFAULT 'PRE_CONTRACT_NEGOTIATION' CHECK (lifecycle_stage IN (
                                      'PRE_CONTRACT_NEGOTIATION', 'PROMISE_WAD_ISSUED',
                                      'PRECONDITION_FULFILLMENT', 'READY_FOR_AKAD',
                                      'CONVERTED_TO_CONTRACT', 'REJECTED', 'WITHDRAWN', 'EXPIRED'
                                  )),
    version                       INT NOT NULL DEFAULT 1 CHECK (version >= 1),
    created_at                    TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                    TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE origination.financing_applications IS
    'طلبات التمويل (LOS — تفكيك m_loan من 155 عموداً): يجمع Formulir Permohonan وتحليل 5C/DSR وفحص SLIK والمراحل الأربع قبل إبرام العقد، مع منع التعامل الذاتي (own_and_related_cif_ids).';

CREATE OR REPLACE FUNCTION origination.fn_guard_application()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = origination, ref_data, product_factory, security_iam, extensions, pg_catalog AS $$
DECLARE v_prod product_factory.financing_products%ROWTYPE; v_jur TEXT;
BEGIN
    SELECT org_path, jurisdiction_code INTO NEW.home_org_path, v_jur
    FROM ref_data.offices WHERE office_code = NEW.office_code;
    IF NOT FOUND OR v_jur <> NEW.jurisdiction_code THEN
        RAISE EXCEPTION 'APP_OFFICE_JURISDICTION_MISMATCH: % / %', NEW.office_code, NEW.jurisdiction_code;
    END IF;
    SELECT * INTO v_prod FROM product_factory.financing_products WHERE product_id = NEW.product_id;
    IF v_prod.jurisdiction_code <> NEW.jurisdiction_code
       OR v_prod.currency_code <> NEW.currency_code
       OR v_prod.sharia_contract_type <> NEW.sharia_contract_type THEN
        RAISE EXCEPTION 'APP_PRODUCT_MISMATCH: application contract/currency/jurisdiction must match product %.', v_prod.product_code;
    END IF;
    IF security_iam.fn_staff_is_self_dealing_party(NEW.rm_staff_id, NEW.applicant_party_id) THEN
        RAISE EXCEPTION 'SELF_DEALING_CIF_BLOCKED: RM % cannot originate financing for own/related CIF %.', NEW.rm_staff_id, NEW.applicant_party_id;
    END IF;
    IF TG_OP = 'UPDATE' THEN
        NEW.version := OLD.version + 1;
        NEW.updated_at := clock_timestamp();
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_fin_apps_guard ON origination.financing_applications;
CREATE TRIGGER trg_fin_apps_guard
    BEFORE INSERT OR UPDATE ON origination.financing_applications
    FOR EACH ROW EXECUTE FUNCTION origination.fn_guard_application();

DROP TRIGGER IF EXISTS trg_fin_apps_no_del ON origination.financing_applications;
CREATE TRIGGER trg_fin_apps_no_del
    BEFORE DELETE ON origination.financing_applications
    FOR EACH ROW EXECUTE FUNCTION origination.fn_block_audit_erasure();

-- 3.3 `application_counter_values` (Omar's Universal Step 1: العلم التام بالبَدَلَين!)
CREATE TABLE IF NOT EXISTS origination.application_counter_values (
    counter_value_id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    application_id             UUID NOT NULL UNIQUE REFERENCES origination.financing_applications(application_id) ON DELETE RESTRICT,
    subject_matter_class       TEXT NOT NULL CHECK (subject_matter_class IN ('AYN_ASSET', 'MANFAAH_SERVICE', 'DHIMMAH_OBLIGATION', 'SHIRKAH_PARTICIPATORY')),
    madhhab_rule_set           TEXT NOT NULL CHECK (madhhab_rule_set IN ('ID_DSN_MUI_SHAFII', 'AAOIFI_STANDARD', 'MY_BNM_SAC', 'SA_SAMA_HANBALI', 'HANAFI_CLASSICAL', 'MALIKI_CLASSICAL')),
    required_precondition_mode TEXT NOT NULL,
    currency_code              TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    disclosed_cost_minor       BIGINT CHECK (disclosed_cost_minor IS NULL OR disclosed_cost_minor > 0),
    margin_or_ujrah_minor      BIGINT NOT NULL DEFAULT 0 CHECK (margin_or_ujrah_minor >= 0),
    total_price_minor          BIGINT CHECK (total_price_minor IS NULL OR total_price_minor > 0),
    principal_minor            BIGINT CHECK (principal_minor IS NULL OR principal_minor > 0),
    customer_nisbah_bps        INT CHECK (customer_nisbah_bps IS NULL OR customer_nisbah_bps BETWEEN 1 AND 9999),
    bank_nisbah_bps            INT CHECK (bank_nisbah_bps IS NULL OR bank_nisbah_bps BETWEEN 1 AND 9999),
    object_description         TEXT NOT NULL CHECK (char_length(trim(object_description)) >= 5),
    object_sku                 TEXT,
    object_qty_minor           BIGINT CHECK (object_qty_minor IS NULL OR object_qty_minor > 0),
    object_unit                TEXT,
    quality_grade_spec         TEXT,
    delivery_place             TEXT,
    delivery_deadline          DATE,
    created_at                 TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                 TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE origination.application_counter_values IS
    'الخطوة الأولى الموحّدة «العلم التام بالبَدَلَين»: توثّق الثمن والمبيع/المنفعة وصفاً نافياً للجهالة والغرر على حسب المذهب والمرجعية، وتُجمَّد بمجرّد إصدار الوعد Wa''d أو تقدّم مرحلة الطلب.';

-- 3.4 `contract_promises_wad` (Omar's First-Class Wa'd / Muwa'adah Entity!)
CREATE TABLE IF NOT EXISTS origination.contract_promises_wad (
    wad_id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    application_id          UUID NOT NULL REFERENCES origination.financing_applications(application_id) ON DELETE RESTRICT,
    promise_structure       TEXT NOT NULL CHECK (promise_structure IN ('UNILATERAL_WAD', 'BILATERAL_MUWAADAH')),
    promise_kind            TEXT NOT NULL CHECK (promise_kind IN ('WAD_PURCHASE_MPO', 'WAD_IMBT_TITLE_TRANSFER', 'WAD_MMQ_UNIT_BUYOUT', 'WAD_LEASE_ORDER')),
    bindingness_mode        TEXT NOT NULL CHECK (bindingness_mode IN ('MULZIM_UNILATERAL', 'GHAYR_MULZIM_NON_BINDING', 'BINDING_BOTH_PARTIES')),
    madhhab_basis           TEXT NOT NULL,
    promisor_party_id       UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    promisee_party_id       UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    currency_code           TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    promised_price_minor    BIGINT NOT NULL CHECK (promised_price_minor > 0),
    hamish_jiddiyyah_minor  BIGINT NOT NULL DEFAULT 0 CHECK (hamish_jiddiyyah_minor >= 0),
    actual_proven_loss_minor BIGINT NOT NULL DEFAULT 0 CHECK (actual_proven_loss_minor >= 0),
    loss_proof_doc_id       UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    accounting_effect       TEXT NOT NULL DEFAULT 'OFF_BALANCE_MEMO' CHECK (accounting_effect = 'OFF_BALANCE_MEMO'),
    valid_until_date        DATE NOT NULL,
    status                  TEXT NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT', 'ISSUED', 'FULFILLED_BY_AKAD', 'BREACHED_ACTUAL_LOSS_SETTLED', 'EXPIRED', 'REVOKED')),
    signed_doc_id           UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at              TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_wad_no_bilateral_binding CHECK (
        NOT (promise_structure = 'BILATERAL_MUWAADAH' AND bindingness_mode = 'BINDING_BOTH_PARTIES')
    ),
    CONSTRAINT chk_wad_distinct_parties CHECK (promisor_party_id <> promisee_party_id),
    CONSTRAINT chk_wad_loss_le_hamish CHECK (actual_proven_loss_minor <= hamish_jiddiyyah_minor),
    CONSTRAINT chk_wad_loss_needs_proof CHECK (actual_proven_loss_minor = 0 OR loss_proof_doc_id IS NOT NULL)
);

COMMENT ON TABLE origination.contract_promises_wad IS
    'كيان الوعد والمواعدة المستقل (Wa''d / Muwa''adah — خارج الميزانية OFF_BALANCE_MEMO): يمنع المواعدة الثنائية الملزمة في البيوع (AAOIFI SS 8 / DSN-MUI 85/2012) ويحصر الخصم من هامش الجدية في الضرر الفعلي المثبت بمستند.';

-- Trigger for `application_counter_values` (depends on `contract_promises_wad` existing!)
CREATE OR REPLACE FUNCTION origination.fn_guard_counter_values()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = origination, product_factory, pg_catalog AS $$
DECLARE
    v_app  origination.financing_applications%ROWTYPE;
    v_prod product_factory.financing_products%ROWTYPE;
BEGIN
    SELECT * INTO v_app FROM origination.financing_applications WHERE application_id = COALESCE(NEW.application_id, OLD.application_id);
    IF TG_OP IN ('UPDATE', 'DELETE') THEN
        IF v_app.lifecycle_stage <> 'PRE_CONTRACT_NEGOTIATION'
           OR EXISTS (SELECT 1 FROM origination.contract_promises_wad w WHERE w.application_id = v_app.application_id AND w.status IN ('ISSUED', 'FULFILLED_BY_AKAD')) THEN
            RAISE EXCEPTION 'COUNTER_VALUES_FROZEN: cannot % counter-values after Stage 1 / ISSUED Wa''d for application %.', TG_OP, v_app.application_no;
        END IF;
        IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
    END IF;

    SELECT * INTO v_prod FROM product_factory.financing_products WHERE product_id = v_app.product_id;
    IF NEW.subject_matter_class <> v_prod.subject_matter_class
       OR NEW.required_precondition_mode <> v_prod.precondition_mode
       OR NEW.currency_code <> v_prod.currency_code THEN
        RAISE EXCEPTION 'COUNTER_VALUES_PRODUCT_MISMATCH: counter-values must match product % Fiqh specs.', v_prod.product_code;
    END IF;

    IF v_prod.sharia_contract_type = 'MURABAHA' THEN
        IF NEW.disclosed_cost_minor IS NULL OR NEW.total_price_minor IS NULL
           OR NEW.total_price_minor <> (NEW.disclosed_cost_minor + NEW.margin_or_ujrah_minor) THEN
            RAISE EXCEPTION 'MURABAHA_COST_DISCLOSURE_VIOLATION: disclosed_cost_minor + margin_or_ujrah_minor must equal total_price_minor.';
        END IF;
    ELSIF v_prod.sharia_contract_type = 'SALAM' THEN
        IF NEW.object_qty_minor IS NULL OR NEW.quality_grade_spec IS NULL
           OR NEW.delivery_place IS NULL OR NEW.delivery_deadline IS NULL THEN
            RAISE EXCEPTION 'SALAM_JAHALAH_VIOLATION: Salam requires qty, quality_grade_spec, delivery_place, and delivery_deadline.';
        END IF;
    ELSIF v_prod.sharia_contract_type = 'QARDH' THEN
        IF NEW.margin_or_ujrah_minor <> 0 OR NEW.principal_minor IS NULL OR NEW.total_price_minor <> NEW.principal_minor THEN
            RAISE EXCEPTION 'QARDH_ZERO_MARKUP_VIOLATION: Qardh margin must be 0 and total_price must equal principal.';
        END IF;
    ELSIF v_prod.sharia_contract_type = 'MUDHARABAH_FINANCING' THEN
        IF NEW.margin_or_ujrah_minor <> 0
           OR NEW.customer_nisbah_bps IS NULL OR NEW.bank_nisbah_bps IS NULL
           OR (NEW.customer_nisbah_bps + NEW.bank_nisbah_bps) <> 10000 THEN
            RAISE EXCEPTION 'MUDHARABAH_NISBAH_VIOLATION: Mudharabah requires zero fixed margin and nisbah sum = 10000 bps.';
        END IF;
    END IF;
    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_counter_values_guard ON origination.application_counter_values;
CREATE TRIGGER trg_counter_values_guard
    BEFORE INSERT OR UPDATE OR DELETE ON origination.application_counter_values
    FOR EACH ROW EXECUTE FUNCTION origination.fn_guard_counter_values();

CREATE OR REPLACE FUNCTION origination.fn_guard_wad_immutability()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = origination, pg_catalog AS $$
BEGIN
    IF TG_OP = 'UPDATE' AND OLD.status IN ('ISSUED', 'FULFILLED_BY_AKAD', 'BREACHED_ACTUAL_LOSS_SETTLED') THEN
        IF NEW.promised_price_minor   <> OLD.promised_price_minor
           OR NEW.promisor_party_id   <> OLD.promisor_party_id
           OR NEW.promisee_party_id   <> OLD.promisee_party_id
           OR NEW.promise_structure   <> OLD.promise_structure
           OR NEW.bindingness_mode    <> OLD.bindingness_mode
           OR NEW.hamish_jiddiyyah_minor <> OLD.hamish_jiddiyyah_minor THEN
            RAISE EXCEPTION 'WAD_TERMS_IMMUTABLE: issued Wa''d % core terms cannot be modified.', OLD.wad_id;
        END IF;
    END IF;
    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_wad_guard ON origination.contract_promises_wad;
CREATE TRIGGER trg_wad_guard
    BEFORE INSERT OR UPDATE ON origination.contract_promises_wad
    FOR EACH ROW EXECUTE FUNCTION origination.fn_guard_wad_immutability();

DROP TRIGGER IF EXISTS trg_wad_no_del ON origination.contract_promises_wad;
CREATE TRIGGER trg_wad_no_del
    BEFORE DELETE ON origination.contract_promises_wad
    FOR EACH ROW EXECUTE FUNCTION origination.fn_block_audit_erasure();

-- 3.5 `application_limit_history` (6A.11 — Append-Only!)
CREATE TABLE IF NOT EXISTS origination.application_limit_history (
    history_id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    application_id       UUID NOT NULL REFERENCES origination.financing_applications(application_id) ON DELETE RESTRICT,
    old_approved_minor   BIGINT,
    new_approved_minor   BIGINT NOT NULL CHECK (new_approved_minor > 0),
    approval_ticket_id   UUID REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    changed_by_staff_id  UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    reason_note          TEXT NOT NULL,
    recorded_at          TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE origination.application_limit_history IS
    'سجل إلحاقي لتعديلات اللجنة على السقف المعتمد (بديل m_loan_approved_amount_history).';

DROP TRIGGER IF EXISTS trg_app_limit_hist_ao ON origination.application_limit_history;
CREATE TRIGGER trg_app_limit_hist_ao
    BEFORE UPDATE OR DELETE ON origination.application_limit_history
    FOR EACH ROW EXECUTE FUNCTION origination.fn_block_audit_erasure();

-- 3.6 `application_channel_links` (6C.16)
CREATE TABLE IF NOT EXISTS origination.application_channel_links (
    link_id        UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    application_id UUID NOT NULL REFERENCES origination.financing_applications(application_id) ON DELETE RESTRICT,
    channel_id     UUID NOT NULL REFERENCES origination.origination_channels(channel_id) ON DELETE RESTRICT,
    linked_at      TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (application_id, channel_id)
);

COMMENT ON TABLE origination.application_channel_links IS
    'ربط طلب التمويل بالقناة/الشريك الذي جلبه (بديل m_loan_originator_mapping + m_wc_loan_originator_mapping موحداً!).';

-- 3.7 `application_collateral_links`
CREATE TABLE IF NOT EXISTS origination.application_collateral_links (
    link_id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    application_id           UUID NOT NULL REFERENCES origination.financing_applications(application_id) ON DELETE RESTRICT,
    collateral_id            UUID NOT NULL REFERENCES collateral.collateral_assets(collateral_id) ON DELETE RESTRICT,
    allocated_coverage_minor BIGINT NOT NULL CHECK (allocated_coverage_minor > 0),
    linked_at                TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (application_id, collateral_id)
);

COMMENT ON TABLE origination.application_collateral_links IS
    'تخصيص ضمانات T3.1 لتغطية طلب التمويل T3.2.';

-- ============================================================================
-- 4. TIER T3.3: `trade_asset` (4 Tables — Stage 2 Qabdh & OJK 15-Day Wakalah!)
-- ============================================================================

CREATE OR REPLACE FUNCTION trade_asset.fn_sync_office_path()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = trade_asset, ref_data, extensions, pg_catalog AS $$
DECLARE v_jur TEXT;
BEGIN
    SELECT org_path, jurisdiction_code INTO NEW.home_org_path, v_jur
    FROM ref_data.offices WHERE office_code = NEW.office_code;
    IF NOT FOUND OR v_jur <> NEW.jurisdiction_code THEN
        RAISE EXCEPTION 'TRADE_ASSET_OFFICE_MISMATCH: % / %', NEW.office_code, NEW.jurisdiction_code;
    END IF;
    RETURN NEW;
END;
$$;

-- 4.1 `purchase_orders` (Blocks Bai' al-'Inah + requires VERIFIED supplier!)
CREATE TABLE IF NOT EXISTS trade_asset.purchase_orders (
    po_id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    po_no                TEXT NOT NULL UNIQUE CHECK (char_length(po_no) >= 3),
    jurisdiction_code    TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    office_code          TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path        extensions.ltree NOT NULL,
    supplier_party_id    UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    application_id       UUID REFERENCES origination.financing_applications(application_id) ON DELETE RESTRICT,
    channel_id           UUID REFERENCES origination.origination_channels(channel_id) ON DELETE RESTRICT,
    item_sku             TEXT NOT NULL,
    item_description     TEXT NOT NULL,
    ordered_qty_minor    BIGINT NOT NULL CHECK (ordered_qty_minor > 0),
    received_qty_minor   BIGINT NOT NULL DEFAULT 0 CHECK (received_qty_minor >= 0),
    unit_cost_minor      BIGINT NOT NULL CHECK (unit_cost_minor > 0),
    total_cost_minor     BIGINT NOT NULL CHECK (total_cost_minor > 0),
    currency_code        TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    status               TEXT NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT', 'APPROVED', 'PARTIALLY_RECEIVED', 'RECEIVED_QABDH', 'CANCELLED')),
    approval_ticket_id   UUID REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    created_by_staff_id  UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_po_qty_conservation CHECK (received_qty_minor <= ordered_qty_minor)
);

COMMENT ON TABLE trade_asset.purchase_orders IS
    'أوامر شراء السلع للمرابحة والإجارة (Stage 2): تمنع بيع العينة المحرّم (supplier <> applicant) وتفرض توثيق المورّد وتربط الشريك/المعرض مباشرةً بطلب المرابحة.';

CREATE OR REPLACE FUNCTION trade_asset.fn_guard_purchase_order()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = trade_asset, ref_data, party, origination, security_iam, extensions, pg_catalog AS $$
DECLARE
    v_jur  TEXT;
    v_sup  party.parties%ROWTYPE;
    v_app  origination.financing_applications%ROWTYPE;
    v_ver  TEXT;
BEGIN
    SELECT org_path, jurisdiction_code INTO NEW.home_org_path, v_jur
    FROM ref_data.offices WHERE office_code = NEW.office_code;
    IF NOT FOUND OR v_jur <> NEW.jurisdiction_code THEN
        RAISE EXCEPTION 'PO_OFFICE_JURISDICTION_MISMATCH: % / %', NEW.office_code, NEW.jurisdiction_code;
    END IF;
    SELECT * INTO v_sup FROM party.parties WHERE party_id = NEW.supplier_party_id;
    IF v_sup.kyc_status <> 'ACTIVE' OR NOT (v_sup.party_roles && ARRAY['SUPPLIER', 'VENDOR']::TEXT[]) THEN
        RAISE EXCEPTION 'INVALID_SUPPLIER: supplier % must be ACTIVE with SUPPLIER/VENDOR role.', NEW.supplier_party_id;
    END IF;
    IF v_sup.party_kind <> 'INDIVIDUAL' THEN
        SELECT supplier_verification_status INTO v_ver
        FROM party.party_corporate_profiles WHERE party_id = NEW.supplier_party_id;
        IF COALESCE(v_ver, 'UNVERIFIED') <> 'VERIFIED' THEN
            RAISE EXCEPTION 'UNVERIFIED_SUPPLIER: corporate supplier % status is % (VERIFIED required).', NEW.supplier_party_id, COALESCE(v_ver, 'MISSING');
        END IF;
    END IF;
    IF security_iam.fn_staff_is_self_dealing_party(NEW.created_by_staff_id, NEW.supplier_party_id) THEN
        RAISE EXCEPTION 'SELF_DEALING_SUPPLIER_BLOCKED: staff % cannot issue PO to own/related CIF %.', NEW.created_by_staff_id, NEW.supplier_party_id;
    END IF;
    IF NEW.application_id IS NOT NULL THEN
        SELECT * INTO v_app FROM origination.financing_applications WHERE application_id = NEW.application_id;
        IF NEW.supplier_party_id = v_app.applicant_party_id THEN
            RAISE EXCEPTION 'SHARIA_BAI_AL_INAH_FORBIDDEN: PO supplier cannot equal financing applicant %!', v_app.applicant_party_id;
        END IF;
        IF security_iam.fn_staff_is_self_dealing_party(NEW.created_by_staff_id, v_app.applicant_party_id) THEN
            RAISE EXCEPTION 'SELF_DEALING_APP_BLOCKED: staff % cannot issue PO for own/related applicant %.', NEW.created_by_staff_id, v_app.applicant_party_id;
        END IF;
    END IF;
    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_po_guard ON trade_asset.purchase_orders;
CREATE TRIGGER trg_po_guard
    BEFORE INSERT OR UPDATE ON trade_asset.purchase_orders
    FOR EACH ROW EXECUTE FUNCTION trade_asset.fn_guard_purchase_order();

DROP TRIGGER IF EXISTS trg_po_no_del ON trade_asset.purchase_orders;
CREATE TRIGGER trg_po_no_del
    BEFORE DELETE ON trade_asset.purchase_orders
    FOR EACH ROW EXECUTE FUNCTION trade_asset.fn_block_audit_erasure();

-- 4.2 `goods_receipts_qabdh` (Append-Only proof of Qabdh!)
CREATE TABLE IF NOT EXISTS trade_asset.goods_receipts_qabdh (
    grn_id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    po_id                UUID NOT NULL REFERENCES trade_asset.purchase_orders(po_id) ON DELETE RESTRICT,
    qabdh_type           TEXT NOT NULL CHECK (qabdh_type IN ('HAQIQI_PHYSICAL_WAREHOUSE', 'HUKMI_CONSTRUCTIVE_TITLE', 'WAKALAH_AGENT_RECEIPT')),
    accepted_qty_minor   BIGINT NOT NULL CHECK (accepted_qty_minor > 0),
    rejected_qty_minor   BIGINT NOT NULL DEFAULT 0 CHECK (rejected_qty_minor >= 0),
    receipt_cost_minor   BIGINT NOT NULL CHECK (receipt_cost_minor > 0),
    qabdh_date           DATE NOT NULL,
    inspection_doc_id    UUID NOT NULL REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    verified_by_staff_id UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE trade_asset.goods_receipts_qabdh IS
    'سندات القبض الشرعي (Qabdh — إلحاق فقط): تقفل أمر الشراء FOR UPDATE وتمنع استلام كمية أكبر من المطلوب.';

DROP TRIGGER IF EXISTS trg_grn_ao ON trade_asset.goods_receipts_qabdh;
CREATE TRIGGER trg_grn_ao
    BEFORE UPDATE OR DELETE ON trade_asset.goods_receipts_qabdh
    FOR EACH ROW EXECUTE FUNCTION trade_asset.fn_block_audit_erasure();

CREATE OR REPLACE FUNCTION trade_asset.fn_apply_grn_qabdh()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = trade_asset, pg_catalog AS $$
DECLARE v_po trade_asset.purchase_orders%ROWTYPE; v_new_qty BIGINT;
BEGIN
    SELECT * INTO v_po FROM trade_asset.purchase_orders WHERE po_id = NEW.po_id FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'PO_NOT_FOUND: %', NEW.po_id; END IF;
    IF v_po.status IN ('CANCELLED', 'RECEIVED_QABDH') THEN
        RAISE EXCEPTION 'PO_INVALID_STATUS_FOR_QABDH: PO % is %.', v_po.po_no, v_po.status;
    END IF;
    v_new_qty := v_po.received_qty_minor + NEW.accepted_qty_minor;
    IF v_new_qty > v_po.ordered_qty_minor THEN
        RAISE EXCEPTION 'QABDH_OVER_RECEIPT_FORBIDDEN: accepted total % > ordered % on PO %.', v_new_qty, v_po.ordered_qty_minor, v_po.po_no;
    END IF;
    UPDATE trade_asset.purchase_orders
    SET received_qty_minor = v_new_qty,
        status = CASE WHEN v_new_qty = ordered_qty_minor THEN 'RECEIVED_QABDH' ELSE 'PARTIALLY_RECEIVED' END,
        updated_at = clock_timestamp()
    WHERE po_id = NEW.po_id;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_grn_apply ON trade_asset.goods_receipts_qabdh;
CREATE TRIGGER trg_grn_apply
    BEFORE INSERT ON trade_asset.goods_receipts_qabdh
    FOR EACH ROW EXECUTE FUNCTION trade_asset.fn_apply_grn_qabdh();

-- 4.3 `asset_inventory_lots` (Strict qty conservation & anti-cross-application theft!)
CREATE TABLE IF NOT EXISTS trade_asset.asset_inventory_lots (
    lot_id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    lot_no               TEXT NOT NULL UNIQUE CHECK (char_length(lot_no) >= 3),
    jurisdiction_code    TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    office_code          TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path        extensions.ltree NOT NULL,
    source_type          TEXT NOT NULL CHECK (source_type IN ('MURABAHA_PROCUREMENT', 'IJARAH_ASSET_ACQUISITION', 'SALAM_DELIVERY', 'ISTISHNA_DELIVERY')),
    source_po_id         UUID REFERENCES trade_asset.purchase_orders(po_id) ON DELETE RESTRICT,
    bound_application_id UUID REFERENCES origination.financing_applications(application_id) ON DELETE RESTRICT,
    sku                  TEXT NOT NULL,
    item_name            TEXT NOT NULL,
    grade_spec           TEXT,
    initial_qty_minor    BIGINT NOT NULL CHECK (initial_qty_minor > 0),
    owned_qty_minor      BIGINT NOT NULL CHECK (owned_qty_minor >= 0),
    reserved_qty_minor   BIGINT NOT NULL DEFAULT 0 CHECK (reserved_qty_minor >= 0),
    consumed_qty_minor   BIGINT NOT NULL DEFAULT 0 CHECK (consumed_qty_minor >= 0),
    total_cost_minor     BIGINT NOT NULL CHECK (total_cost_minor > 0),
    currency_code        TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    status               TEXT NOT NULL DEFAULT 'AVAILABLE' CHECK (status IN ('AVAILABLE', 'RESERVED_FOR_AKAD', 'SOLD_CONSUMED', 'LEASED_ACTIVE', 'QUARANTINED')),
    created_at           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_lot_qty_conservation CHECK (
        initial_qty_minor = (owned_qty_minor + consumed_qty_minor)
        AND reserved_qty_minor <= owned_qty_minor
    )
);

COMMENT ON TABLE trade_asset.asset_inventory_lots IS
    'دُفعات المخزون والأصول الحقيقية المملوكة للبنك قبل بيع المرابحة أو تأجير الإجارة: تحفظ توازن الكمية وتمنع سحب دُفعة مرتبطة بطلب عميل آخر.';

CREATE OR REPLACE FUNCTION trade_asset.fn_guard_inventory_lot()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = trade_asset, pg_catalog AS $$
BEGIN
    IF TG_OP = 'UPDATE' AND OLD.bound_application_id IS NOT NULL
       AND NEW.bound_application_id IS DISTINCT FROM OLD.bound_application_id THEN
        RAISE EXCEPTION 'CROSS_APPLICATION_LOT_THEFT_FORBIDDEN: lot % is bound to application % and cannot be reassigned to %.',
            OLD.lot_no, OLD.bound_application_id, NEW.bound_application_id;
    END IF;
    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_lots_office ON trade_asset.asset_inventory_lots;
CREATE TRIGGER trg_lots_office
    BEFORE INSERT OR UPDATE OF office_code, jurisdiction_code ON trade_asset.asset_inventory_lots
    FOR EACH ROW EXECUTE FUNCTION trade_asset.fn_sync_office_path();

DROP TRIGGER IF EXISTS trg_lots_guard ON trade_asset.asset_inventory_lots;
CREATE TRIGGER trg_lots_guard
    BEFORE UPDATE ON trade_asset.asset_inventory_lots
    FOR EACH ROW EXECUTE FUNCTION trade_asset.fn_guard_inventory_lot();

DROP TRIGGER IF EXISTS trg_lots_no_del ON trade_asset.asset_inventory_lots;
CREATE TRIGGER trg_lots_no_del
    BEFORE DELETE ON trade_asset.asset_inventory_lots
    FOR EACH ROW EXECUTE FUNCTION trade_asset.fn_block_audit_erasure();

-- 4.4 `wakalah_purchase_mandates` (Enforces OJK 15-day SLA + Bai' al-'Inah firewall!)
CREATE TABLE IF NOT EXISTS trade_asset.wakalah_purchase_mandates (
    mandate_id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    mandate_no            TEXT NOT NULL UNIQUE CHECK (char_length(mandate_no) >= 3),
    jurisdiction_code     TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    office_code           TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path         extensions.ltree NOT NULL,
    application_id        UUID NOT NULL REFERENCES origination.financing_applications(application_id) ON DELETE RESTRICT,
    agent_party_id        UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    supplier_party_id     UUID REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    mandate_date          DATE NOT NULL,
    sla_days              INT NOT NULL CHECK (sla_days BETWEEN 1 AND 90),
    sla_due_date          DATE GENERATED ALWAYS AS (mandate_date + sla_days) STORED,
    funds_disbursed_minor BIGINT NOT NULL CHECK (funds_disbursed_minor > 0),
    currency_code         TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    invoice_doc_id        UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    qabdh_evidence_doc_id UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    verified_by_staff_id  UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    receipt_verified_on   DATE,
    status                TEXT NOT NULL DEFAULT 'ISSUED' CHECK (status IN ('ISSUED', 'FUNDS_RELEASED_TO_AGENT', 'RECEIPT_VERIFIED_QABDH', 'SLA_BREACHED_SNC', 'REFUNDED_CANCELLED')),
    created_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE trade_asset.wakalah_purchase_mandates IS
    'تفويضات وكالة الشراء (Wakalah — مهلة OJK 15 يوماً في إندونيسيا): تشترط الفاتورة ودليل القبض والمراجع قبل RECEIPT_VERIFIED_QABDH وتمنع بيع العينة.';

CREATE INDEX IF NOT EXISTS idx_wakalah_open_sla
    ON trade_asset.wakalah_purchase_mandates (status, sla_due_date)
    WHERE status IN ('ISSUED', 'FUNDS_RELEASED_TO_AGENT');

CREATE OR REPLACE FUNCTION trade_asset.fn_guard_wakalah_mandate()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = trade_asset, ref_data, origination, product_factory, extensions, pg_catalog AS $$
DECLARE
    v_jur  TEXT;
    v_app  origination.financing_applications%ROWTYPE;
    v_max  INT;
BEGIN
    SELECT org_path, jurisdiction_code INTO NEW.home_org_path, v_jur
    FROM ref_data.offices WHERE office_code = NEW.office_code;
    IF NOT FOUND OR v_jur <> NEW.jurisdiction_code THEN
        RAISE EXCEPTION 'WAKALAH_OFFICE_MISMATCH: % / %', NEW.office_code, NEW.jurisdiction_code;
    END IF;
    SELECT * INTO v_app FROM origination.financing_applications WHERE application_id = NEW.application_id;
    SELECT wakalah_max_days INTO v_max FROM product_factory.financing_products WHERE product_id = v_app.product_id;

    IF NEW.jurisdiction_code = 'ID' AND NEW.sla_days > LEAST(COALESCE(v_max, 15), 15) THEN
        RAISE EXCEPTION 'OJK_WAKALAH_SLA_EXCEEDED: ID Wakalah SLA % days exceeds statutory 15-day maximum.', NEW.sla_days;
    ELSIF v_max IS NOT NULL AND NEW.sla_days > v_max THEN
        RAISE EXCEPTION 'PRODUCT_WAKALAH_SLA_EXCEEDED: SLA % days exceeds product max %.', NEW.sla_days, v_max;
    END IF;
    IF NEW.supplier_party_id IS NOT NULL AND NEW.supplier_party_id = v_app.applicant_party_id THEN
        RAISE EXCEPTION 'SHARIA_BAI_AL_INAH_FORBIDDEN: Wakalah supplier cannot equal financing applicant %.', v_app.applicant_party_id;
    END IF;
    IF NEW.status = 'RECEIPT_VERIFIED_QABDH'
       AND (NEW.invoice_doc_id IS NULL OR NEW.qabdh_evidence_doc_id IS NULL OR NEW.verified_by_staff_id IS NULL) THEN
        RAISE EXCEPTION 'WAKALAH_QABDH_EVIDENCE_REQUIRED: RECEIPT_VERIFIED_QABDH requires invoice_doc_id, qabdh_evidence_doc_id, and verified_by_staff_id.';
    END IF;
    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_wakalah_guard ON trade_asset.wakalah_purchase_mandates;
CREATE TRIGGER trg_wakalah_guard
    BEFORE INSERT OR UPDATE ON trade_asset.wakalah_purchase_mandates
    FOR EACH ROW EXECUTE FUNCTION trade_asset.fn_guard_wakalah_mandate();

DROP TRIGGER IF EXISTS trg_wakalah_no_del ON trade_asset.wakalah_purchase_mandates;
CREATE TRIGGER trg_wakalah_no_del
    BEFORE DELETE ON trade_asset.wakalah_purchase_mandates
    FOR EACH ROW EXECUTE FUNCTION trade_asset.fn_block_audit_erasure();

-- ============================================================================
-- 5. LEGAL DOWNWARD `T4 -> T3` LINK ON `funding.account_holds`
-- ============================================================================
DO $$
DECLARE v_con TEXT;
BEGIN
    FOR v_con IN
        SELECT conname FROM pg_constraint
        WHERE conrelid = 'funding.account_holds'::regclass
          AND contype = 'c'
          AND pg_get_constraintdef(oid) LIKE '%hold_reason%'
    LOOP
        EXECUTE format('ALTER TABLE funding.account_holds DROP CONSTRAINT %I;', v_con);
    END LOOP;
END;
$$;

ALTER TABLE funding.account_holds
    ADD CONSTRAINT chk_hold_reason_allowed CHECK (hold_reason IN (
        'COURT_ORDER', 'PPATK_FREEZE', 'COLLATERAL_CASH_LIEN',
        'HAMISH_JIDDIYYAH', 'FINANCING_GUARANTOR', 'PENDING_PAYMENT', 'OTHER_AUTHORIZED'
    ));

ALTER TABLE funding.account_holds
    ADD COLUMN IF NOT EXISTS linked_wad_id UUID REFERENCES origination.contract_promises_wad(wad_id) ON DELETE RESTRICT,
    ADD COLUMN IF NOT EXISTS linked_collateral_lien_id UUID REFERENCES collateral.collateral_liens(lien_id) ON DELETE RESTRICT;

-- ============================================================================
-- 6. ENABLE + FORCE RLS ON ALL 30 NEW TABLES + `InitPlan` + `DENY OFFICE`
-- ============================================================================
DO $$
DECLARE t TEXT;
BEGIN
    -- T2 product_factory (15 new tables)
    FOREACH t IN ARRAY ARRAY[
        'contract_templates', 'financing_products', 'financing_product_charges',
        'financing_product_overrides', 'financing_product_collateral_rules',
        'financing_schedule_policies', 'financing_customer_tier_rules',
        'product_credit_bureau_rules', 'financing_pricing_incentives',
        'financing_allocation_rules', 'financing_product_benchmarks',
        'delinquency_buckets', 'delinquency_ranges', 'delinquency_bucket_ranges',
        'covenant_breach_rules'
    ] LOOP
        EXECUTE format('ALTER TABLE product_factory.%I ENABLE ROW LEVEL SECURITY;', t);
        EXECUTE format('ALTER TABLE product_factory.%I FORCE ROW LEVEL SECURITY;', t);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON product_factory.%I;', t);
        EXECUTE format('CREATE POLICY backend_full_access ON product_factory.%I FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);', t);
        EXECUTE format('DROP POLICY IF EXISTS runtime_read_catalog ON product_factory.%I;', t);
        EXECUTE format('CREATE POLICY runtime_read_catalog ON product_factory.%I FOR SELECT TO app_core_runtime USING (true);', t);
    END LOOP;

    -- T3.1 collateral (4 tables)
    FOREACH t IN ARRAY ARRAY['collateral_assets', 'collateral_appraisals', 'collateral_liens', 'foreclosed_assets_ayda'] LOOP
        EXECUTE format('ALTER TABLE collateral.%I ENABLE ROW LEVEL SECURITY;', t);
        EXECUTE format('ALTER TABLE collateral.%I FORCE ROW LEVEL SECURITY;', t);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON collateral.%I;', t);
        EXECUTE format('CREATE POLICY backend_full_access ON collateral.%I FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);', t);
    END LOOP;

    -- T3.2 origination (7 tables)
    FOREACH t IN ARRAY ARRAY[
        'origination_channels', 'financing_applications', 'application_counter_values',
        'contract_promises_wad', 'application_limit_history',
        'application_channel_links', 'application_collateral_links'
    ] LOOP
        EXECUTE format('ALTER TABLE origination.%I ENABLE ROW LEVEL SECURITY;', t);
        EXECUTE format('ALTER TABLE origination.%I FORCE ROW LEVEL SECURITY;', t);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON origination.%I;', t);
        EXECUTE format('CREATE POLICY backend_full_access ON origination.%I FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);', t);
    END LOOP;

    -- T3.3 trade_asset (4 tables)
    FOREACH t IN ARRAY ARRAY['purchase_orders', 'goods_receipts_qabdh', 'asset_inventory_lots', 'wakalah_purchase_mandates'] LOOP
        EXECUTE format('ALTER TABLE trade_asset.%I ENABLE ROW LEVEL SECURITY;', t);
        EXECUTE format('ALTER TABLE trade_asset.%I FORCE ROW LEVEL SECURITY;', t);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON trade_asset.%I;', t);
        EXECUTE format('CREATE POLICY backend_full_access ON trade_asset.%I FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);', t);
    END LOOP;
END;
$$;

GRANT SELECT ON ALL TABLES IN SCHEMA product_factory, collateral, origination, trade_asset TO app_core_runtime;

-- Operational root policies (ACTIVE + DENY OFFICE + EXACT/SUBTREE/INSTITUTION_WIDE)
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT * FROM (VALUES
            ('collateral',  'collateral_assets'),
            ('collateral',  'foreclosed_assets_ayda'),
            ('origination', 'financing_applications'),
            ('trade_asset', 'purchase_orders'),
            ('trade_asset', 'asset_inventory_lots'),
            ('trade_asset', 'wakalah_purchase_mandates')
        ) AS x(sch, tbl)
    LOOP
        EXECUTE format('DROP POLICY IF EXISTS r_actor_active ON %I.%I;', r.sch, r.tbl);
        EXECUTE format('CREATE POLICY r_actor_active ON %I.%I AS RESTRICTIVE FOR ALL TO app_core_runtime USING ((SELECT security_iam.fn_current_actor_is_active()));', r.sch, r.tbl);
        EXECUTE format('DROP POLICY IF EXISTS r_deny_office ON %I.%I;', r.sch, r.tbl);
        EXECUTE format('CREATE POLICY r_deny_office ON %I.%I AS RESTRICTIVE FOR ALL TO app_core_runtime USING (NOT (SELECT security_iam.fn_actor_denied_office(%I.%I.office_code)));', r.sch, r.tbl, r.sch, r.tbl);
        EXECUTE format('DROP POLICY IF EXISTS p_office_scope ON %I.%I;', r.sch, r.tbl);
        EXECUTE format(
            'CREATE POLICY p_office_scope ON %I.%I AS PERMISSIVE FOR SELECT TO app_core_runtime USING (EXISTS (' ||
            'SELECT 1 FROM security_iam.user_role_assignments ura ' ||
            'JOIN security_iam.roles rl ON rl.role_code = ura.role_code ' ||
            'JOIN ref_data.offices ou ON ou.office_code = ura.scoped_office_code ' ||
            'WHERE ura.user_id = (SELECT security_iam.current_actor_id()) ' ||
            'AND ura.role_code = (SELECT security_iam.current_active_role()) ' ||
            'AND ura.status = ''ACTIVE'' AND now() <@ ura.valid_period ' ||
            'AND (rl.default_scope = ''INSTITUTION_WIDE'' ' ||
            'OR (rl.default_scope = ''SUBTREE'' AND %I.%I.home_org_path <@ ou.org_path) ' ||
            'OR (rl.default_scope = ''EXACT_OFFICE'' AND %I.%I.home_org_path = ou.org_path))));',
            r.sch, r.tbl, r.sch, r.tbl, r.sch, r.tbl
        );
    END LOOP;
END;
$$;

-- Multi-branch dealer/channel visibility via `coverage_org_path` (Carbon Catch #2.4)
DROP POLICY IF EXISTS r_chan_actor_active ON origination.origination_channels;
CREATE POLICY r_chan_actor_active ON origination.origination_channels
AS RESTRICTIVE FOR ALL TO app_core_runtime
USING ((SELECT security_iam.fn_current_actor_is_active()));

DROP POLICY IF EXISTS p_chan_coverage_scope ON origination.origination_channels;
CREATE POLICY p_chan_coverage_scope ON origination.origination_channels
AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (
    EXISTS (
        SELECT 1
        FROM security_iam.user_role_assignments ura
        JOIN security_iam.roles rl ON rl.role_code = ura.role_code
        JOIN ref_data.offices ou   ON ou.office_code = ura.scoped_office_code
        WHERE ura.user_id = (SELECT security_iam.current_actor_id())
          AND ura.role_code = (SELECT security_iam.current_active_role())
          AND ura.status = 'ACTIVE'
          AND now() <@ ura.valid_period
          AND (
              rl.default_scope = 'INSTITUTION_WIDE'
              OR ou.org_path <@ origination.origination_channels.coverage_org_path
              OR origination.origination_channels.coverage_org_path <@ ou.org_path
          )
    )
);

-- Inherited child table RLS policies
DO $$
DECLARE r RECORD;
BEGIN
    FOR r IN
        SELECT * FROM (VALUES
            ('collateral',  'collateral_appraisals',        'collateral',  'collateral_assets',      'collateral_id'),
            ('collateral',  'collateral_liens',             'collateral',  'collateral_assets',      'collateral_id'),
            ('origination', 'application_counter_values',   'origination', 'financing_applications', 'application_id'),
            ('origination', 'contract_promises_wad',        'origination', 'financing_applications', 'application_id'),
            ('origination', 'application_limit_history',    'origination', 'financing_applications', 'application_id'),
            ('origination', 'application_channel_links',    'origination', 'financing_applications', 'application_id'),
            ('origination', 'application_collateral_links', 'origination', 'financing_applications', 'application_id'),
            ('trade_asset', 'goods_receipts_qabdh',         'trade_asset', 'purchase_orders',        'po_id')
        ) AS x(sch, tbl, psch, ptbl, fk)
    LOOP
        EXECUTE format('DROP POLICY IF EXISTS p_child_scope ON %I.%I;', r.sch, r.tbl);
        EXECUTE format(
            'CREATE POLICY p_child_scope ON %I.%I FOR SELECT TO app_core_runtime USING (EXISTS (SELECT 1 FROM %I.%I p WHERE p.%I = %I.%I.%I));',
            r.sch, r.tbl, r.psch, r.ptbl, r.fk, r.sch, r.tbl, r.fk
        );
    END LOOP;
END;
$$;

COMMIT;
