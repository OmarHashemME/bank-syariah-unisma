-- ============================================================================
-- SLICE 014: `social_finance` (10 Tables: Zakat Trust 261100, Corporate Zakat
--            252100, Dana Kebajikan 262100/262200, Infaq 262300, Social QH
--            262400, Perpetual Cash Waqf 263100/263200, 8-Asnaf Hamilton,
--            & Unit 09 PPI/CIBEST Impact Surveys)
--          + `bullion` (5 Tables: POJK 17/2024 Physical Gold SKUs, 2-Key Vault
--            `BUL_UNIT` Segregation, 1:1 Non-Rehypothecatable OBS Custody
--            `912100/915100`, Spot `T+2` Sarf Guard, & Daily 1:1 Recon)
--          + 2 `WITH (security_invoker = true)` views in `T5 reporting`
-- ============================================================================

BEGIN;
SET LOCAL search_path = social_finance, bullion, reporting, extensions, public, pg_catalog;

GRANT USAGE ON SCHEMA social_finance, bullion TO app_core_runtime, postgres, service_role;

-- ============================================================================
-- SECTION 0: SCHEMA-LOCAL HELPERS
-- ============================================================================

CREATE OR REPLACE FUNCTION social_finance.fn_block_audit_erasure()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = social_finance, pg_catalog
AS $$
BEGIN
    RAISE EXCEPTION 'NO_AUDIT_ERASURE: %.% is immutable / append-only (% blocked).',
        TG_TABLE_SCHEMA, TG_TABLE_NAME, TG_OP
        USING ERRCODE = 'insufficient_privilege';
END;
$$;

CREATE OR REPLACE FUNCTION bullion.fn_block_audit_erasure()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = bullion, pg_catalog
AS $$
BEGIN
    RAISE EXCEPTION 'NO_AUDIT_ERASURE: %.% is immutable / append-only (% blocked).',
        TG_TABLE_SCHEMA, TG_TABLE_NAME, TG_OP
        USING ERRCODE = 'insufficient_privilege';
END;
$$;

-- ============================================================================
-- SECTION 1: `T4 social_finance` (10 NEW TABLES)
-- ============================================================================

-- 1.1 `social_finance.custodial_funds` (Ring-Fenced Outside Bank Bankruptcy!)
CREATE TABLE IF NOT EXISTS social_finance.custodial_funds (
    fund_id                 UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    fund_code               TEXT NOT NULL UNIQUE CHECK (fund_code ~ '^[A-Z0-9_-]+$'),
    fund_name               TEXT NOT NULL,
    jurisdiction_code       TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    office_code             TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path           extensions.ltree NOT NULL,
    currency_code           TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    fund_kind               TEXT NOT NULL CHECK (fund_kind IN (
                                'ZAKAT_TRUST_MUZAKKI', 'ZAKAT_CORPORATE_POOL',
                                'DANA_KEBAJIKAN_TAZIR', 'DANA_KEBAJIKAN_TBDSP',
                                'INFAQ_SADAQAH', 'QARDHUL_HASAN_REVOLVING',
                                'CASH_WAQF_PERPETUAL', 'CASH_WAQF_DISTRIBUTABLE_YIELD'
                            )),
    control_gl_code         TEXT NOT NULL, -- Exact 003 COA pointer (zero FK to accounting!)
    is_ring_fenced_custodial BOOLEAN NOT NULL DEFAULT TRUE CHECK (is_ring_fenced_custodial = TRUE),
    is_perpetual_principal  BOOLEAN NOT NULL DEFAULT FALSE CHECK ((fund_kind = 'CASH_WAQF_PERPETUAL') = is_perpetual_principal),
    balance_minor           BIGINT NOT NULL DEFAULT 0 CHECK (balance_minor >= 0),
    nazir_or_laz_party_id   UUID REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    status                  TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'SUSPENDED', 'CLOSED')),
    version                 INT NOT NULL DEFAULT 1 CHECK (version >= 1),
    created_at              TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at              TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_social_fund_coa_exact CHECK (
        (fund_kind = 'ZAKAT_TRUST_MUZAKKI'           AND control_gl_code = '261100') OR
        (fund_kind = 'ZAKAT_CORPORATE_POOL'          AND control_gl_code = '252100') OR
        (fund_kind = 'DANA_KEBAJIKAN_TAZIR'          AND control_gl_code = '262100') OR
        (fund_kind = 'DANA_KEBAJIKAN_TBDSP'          AND control_gl_code = '262200') OR
        (fund_kind = 'INFAQ_SADAQAH'                 AND control_gl_code = '262300') OR
        (fund_kind = 'QARDHUL_HASAN_REVOLVING'       AND control_gl_code = '262400') OR
        (fund_kind = 'CASH_WAQF_PERPETUAL'           AND control_gl_code = '263100') OR
        (fund_kind = 'CASH_WAQF_DISTRIBUTABLE_YIELD' AND control_gl_code = '263200')
    )
);

COMMENT ON TABLE social_finance.custodial_funds IS
    'صناديق المالية الاجتماعية المعزولة ائتمانياً خارج تفليسة البنك (Boedel Pailit): الزكاة 261100/252100، صندوق الأموال الخيرية (Dana Kebajikan) 262100/262200، الإنفاق 262300، القرض الحسن الاجتماعي 262400، والوقف النقدي المؤبّد وعوائده 263100/263200.';

CREATE INDEX IF NOT EXISTS idx_social_fund_path_gist ON social_finance.custodial_funds USING GIST (home_org_path);

CREATE OR REPLACE FUNCTION social_finance.fn_sync_fund_office()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = social_finance, ref_data, extensions, pg_catalog
AS $$
BEGIN
    SELECT o.org_path, o.jurisdiction_code
    INTO NEW.home_org_path, NEW.jurisdiction_code
    FROM ref_data.offices o
    WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', NEW.office_code;
    END IF;
    IF TG_OP = 'UPDATE' THEN
        NEW.version := OLD.version + 1;
        NEW.updated_at := clock_timestamp();
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_social_fund_sync ON social_finance.custodial_funds;
CREATE TRIGGER trg_social_fund_sync
    BEFORE INSERT OR UPDATE ON social_finance.custodial_funds
    FOR EACH ROW EXECUTE FUNCTION social_finance.fn_sync_fund_office();

DROP TRIGGER IF EXISTS trg_social_fund_no_delete ON social_finance.custodial_funds;
CREATE TRIGGER trg_social_fund_no_delete
    BEFORE DELETE ON social_finance.custodial_funds
    FOR EACH ROW EXECUTE FUNCTION social_finance.fn_block_audit_erasure();

-- 1.2 `social_finance.fund_movements` (Append-Only — Tahbis al-Asl + QH Isolation!)
CREATE TABLE IF NOT EXISTS social_finance.fund_movements (
    movement_id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    fund_id                      UUID NOT NULL REFERENCES social_finance.custodial_funds(fund_id) ON DELETE RESTRICT,
    movement_kind                TEXT NOT NULL CHECK (movement_kind IN (
                                     'MUZAKKI_INFLOW', 'TAZIR_SWEEP_IN', 'TBDSP_PURIFICATION_IN',
                                     'INFAQ_INFLOW', 'WAQF_ENDOWMENT_IN', 'WAQF_YIELD_CREDITED',
                                     'ASNAF_DISBURSEMENT', 'MAUQUF_ALAIH_DISBURSEMENT',
                                     'SOCIAL_QH_DISBURSEMENT', 'SOCIAL_QH_REPAYMENT', 'SOCIAL_QH_WRITEOFF',
                                     'AMIL_FEE_DEDUCTION', 'DANA_KEBAJIKAN_DISBURSEMENT', 'REVERSAL'
                                 )),
    direction                    TEXT NOT NULL CHECK (direction IN ('CREDIT', 'DEBIT')),
    amount_minor                 BIGINT NOT NULL CHECK (amount_minor > 0),
    balance_after_minor          BIGINT,
    business_date                DATE NOT NULL,
    counterparty_party_id        UUID REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    linked_financing_contract_id UUID REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    evidence_doc_id              UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    approval_ticket_id           UUID REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    gl_batch_ref_id              BIGINT,
    idempotency_key              TEXT NOT NULL UNIQUE CHECK (char_length(idempotency_key) BETWEEN 1 AND 255),
    recorded_by_staff_id         UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    note                         TEXT,
    created_at                   TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

CREATE INDEX IF NOT EXISTS idx_social_mvmt_fund_date ON social_finance.fund_movements (fund_id, business_date);

CREATE OR REPLACE FUNCTION social_finance.fn_apply_social_fund_movement()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = social_finance, platform_ops, pg_catalog
AS $$
DECLARE
    v_fund social_finance.custodial_funds%ROWTYPE;
    v_new_bal BIGINT;
BEGIN
    SELECT * INTO v_fund FROM social_finance.custodial_funds WHERE fund_id = NEW.fund_id FOR UPDATE;
    IF v_fund.status <> 'ACTIVE' THEN
        RAISE EXCEPTION 'SOCIAL_FUND_NOT_ACTIVE: fund % is %.', v_fund.fund_code, v_fund.status;
    END IF;

    -- Tahbis al-Asl: perpetual Cash Waqf principal (263100) can NEVER be spent!
    IF v_fund.is_perpetual_principal AND NEW.direction = 'DEBIT' AND NEW.movement_kind <> 'REVERSAL' THEN
        RAISE EXCEPTION 'WAQF_PERPETUAL_PRINCIPAL_INVIOLABLE: Tahbis al-Asl forbids debiting perpetual Cash Waqf fund % (263100).',
            v_fund.fund_code;
    END IF;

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
       AND v_fund.fund_kind <> 'CASH_WAQF_DISTRIBUTABLE_YIELD' THEN
        RAISE EXCEPTION 'WAQF_YIELD_FUND_REQUIRED: MAUQUF_ALAIH_DISBURSEMENT requires 263200 fund, got %.',
            v_fund.fund_kind;
    END IF;

    IF NEW.movement_kind = 'DANA_KEBAJIKAN_DISBURSEMENT'
       AND v_fund.fund_kind NOT IN ('DANA_KEBAJIKAN_TAZIR', 'DANA_KEBAJIKAN_TBDSP', 'INFAQ_SADAQAH') THEN
        RAISE EXCEPTION 'DANA_KEBAJIKAN_POOL_REQUIRED: % invalid for fund %.', NEW.movement_kind, v_fund.fund_kind;
    END IF;

    IF NEW.direction = 'DEBIT' THEN
        IF NEW.movement_kind IN ('ASNAF_DISBURSEMENT', 'MAUQUF_ALAIH_DISBURSEMENT', 'SOCIAL_QH_DISBURSEMENT', 'SOCIAL_QH_WRITEOFF', 'AMIL_FEE_DEDUCTION', 'DANA_KEBAJIKAN_DISBURSEMENT') THEN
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

DROP TRIGGER IF EXISTS trg_social_mvmt_apply ON social_finance.fund_movements;
CREATE TRIGGER trg_social_mvmt_apply
    BEFORE INSERT ON social_finance.fund_movements
    FOR EACH ROW EXECUTE FUNCTION social_finance.fn_apply_social_fund_movement();

DROP TRIGGER IF EXISTS trg_social_mvmt_immutable ON social_finance.fund_movements;
CREATE TRIGGER trg_social_mvmt_immutable
    BEFORE UPDATE OR DELETE ON social_finance.fund_movements
    FOR EACH ROW EXECUTE FUNCTION social_finance.fn_block_audit_erasure();

-- 1.3 `social_finance.zakat_asnaf_allocations`
CREATE TABLE IF NOT EXISTS social_finance.zakat_asnaf_allocations (
    allocation_batch_id       UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    fund_id                   UUID NOT NULL REFERENCES social_finance.custodial_funds(fund_id) ON DELETE RESTRICT,
    jurisdiction_code         TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    currency_code             TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    distribution_date         DATE NOT NULL,
    total_distributable_minor BIGINT NOT NULL CHECK (total_distributable_minor > 0),
    amil_cap_bps              INT NOT NULL DEFAULT 1250 CHECK (amil_cap_bps BETWEEN 0 AND 1250), -- Max 1/8 (12.5%)
    approval_ticket_id        UUID NOT NULL REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    dps_approved_by_staff_id  UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    status                    TEXT NOT NULL DEFAULT 'PLANNED' CHECK (status IN ('PLANNED', 'ALLOCATED', 'DISBURSED', 'CANCELLED')),
    created_at                TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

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

DROP TRIGGER IF EXISTS trg_zakat_batch_guard ON social_finance.zakat_asnaf_allocations;
CREATE TRIGGER trg_zakat_batch_guard
    BEFORE INSERT OR UPDATE ON social_finance.zakat_asnaf_allocations
    FOR EACH ROW EXECUTE FUNCTION social_finance.fn_guard_zakat_batch();

-- 1.4 `social_finance.zakat_asnaf_allocation_lines`
CREATE TABLE IF NOT EXISTS social_finance.zakat_asnaf_allocation_lines (
    line_id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    allocation_batch_id UUID NOT NULL REFERENCES social_finance.zakat_asnaf_allocations(allocation_batch_id) ON DELETE RESTRICT,
    asnaf_category      TEXT NOT NULL CHECK (asnaf_category IN (
                            'FAKIR', 'MISKIN', 'AMIL', 'MUALLAF', 'RIQAB', 'GHARIMIN', 'FISABILILLAH', 'IBNU_SABIL'
                        )),
    weight_bps          INT NOT NULL CHECK (weight_bps BETWEEN 0 AND 10000),
    allocated_minor     BIGINT NOT NULL CHECK (allocated_minor >= 0),
    beneficiary_count   INT NOT NULL DEFAULT 0 CHECK (beneficiary_count >= 0),
    created_at          TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (allocation_batch_id, asnaf_category)
);

-- Pure SQL Hamilton 8-Asnaf Allocator (Amil <= 12.5%, exact 0-cent sum!)
CREATE OR REPLACE FUNCTION social_finance.fn_allocate_zakat_8asnaf_hamilton(
    p_batch_id     UUID,
    p_weights_json JSONB
)
RETURNS BIGINT
LANGUAGE plpgsql
SET search_path = social_finance, pg_catalog
AS $$
DECLARE
    v_batch     social_finance.zakat_asnaf_allocations%ROWTYPE;
    v_w_sum     INT;
    v_amil_w    INT;
    v_alloc_sum BIGINT;
BEGIN
    SELECT * INTO v_batch FROM social_finance.zakat_asnaf_allocations WHERE allocation_batch_id = p_batch_id FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'ZAKAT_BATCH_NOT_FOUND: %', p_batch_id; END IF;
    IF v_batch.status <> 'PLANNED' THEN
        RAISE EXCEPTION 'ZAKAT_BATCH_ALREADY_ALLOCATED: status is %.', v_batch.status;
    END IF;
    IF jsonb_typeof(p_weights_json) <> 'array' OR jsonb_array_length(p_weights_json) = 0 THEN
        RAISE EXCEPTION 'INVALID_WEIGHTS_INPUT: expected non-empty JSON array.';
    END IF;

    SELECT COALESCE(SUM(w.weight_bps), 0),
           COALESCE(SUM(CASE WHEN w.asnaf_category = 'AMIL' THEN w.weight_bps ELSE 0 END), 0)
    INTO v_w_sum, v_amil_w
    FROM jsonb_to_recordset(p_weights_json) AS w(asnaf_category TEXT, weight_bps INT, beneficiary_count INT);

    IF v_w_sum <> 10000 THEN
        RAISE EXCEPTION 'ASNAF_WEIGHTS_SUM_INVALID: expected 10000 bps (100%%), got %.', v_w_sum;
    END IF;
    IF v_amil_w > v_batch.amil_cap_bps THEN
        RAISE EXCEPTION 'AMIL_CAP_EXCEEDED: AMIL weight % bps exceeds Sharia cap % bps (max 1/8 = 12.5%%).',
            v_amil_w, v_batch.amil_cap_bps;
    END IF;

    WITH raw_calc AS (
        SELECT
            w.asnaf_category,
            w.weight_bps,
            COALESCE(w.beneficiary_count, 0) AS beneficiary_count,
            (v_batch.total_distributable_minor::NUMERIC * w.weight_bps::NUMERIC) AS numerator
        FROM jsonb_to_recordset(p_weights_json) AS w(asnaf_category TEXT, weight_bps INT, beneficiary_count INT)
    ),
    floored AS (
        SELECT
            asnaf_category, weight_bps, beneficiary_count,
            trunc(numerator / 10000::NUMERIC)::BIGINT AS floor_amt,
            mod(numerator, 10000::NUMERIC)            AS rem_num
        FROM raw_calc
    ),
    ranked AS (
        SELECT
            asnaf_category, weight_bps, beneficiary_count, floor_amt,
            SUM(floor_amt) OVER () AS sum_floors,
            ROW_NUMBER() OVER (ORDER BY rem_num DESC, asnaf_category ASC) AS rn
        FROM floored
    )
    INSERT INTO social_finance.zakat_asnaf_allocation_lines (
        allocation_batch_id, asnaf_category, weight_bps, allocated_minor, beneficiary_count
    )
    SELECT
        p_batch_id, r.asnaf_category, r.weight_bps,
        r.floor_amt + CASE WHEN r.rn <= (v_batch.total_distributable_minor - r.sum_floors) THEN 1 ELSE 0 END,
        r.beneficiary_count
    FROM ranked r;

    SELECT COALESCE(SUM(allocated_minor), 0) INTO v_alloc_sum
    FROM social_finance.zakat_asnaf_allocation_lines
    WHERE allocation_batch_id = p_batch_id;

    IF v_alloc_sum <> v_batch.total_distributable_minor THEN
        RAISE EXCEPTION 'HAMILTON_ZAKAT_ERROR: allocated % <> total %.', v_alloc_sum, v_batch.total_distributable_minor;
    END IF;

    UPDATE social_finance.zakat_asnaf_allocations
    SET status = 'ALLOCATED', updated_at = clock_timestamp()
    WHERE allocation_batch_id = p_batch_id;

    RETURN v_alloc_sum;
END;
$$;

-- 1.5 `social_finance.waqf_certificates_and_projects`
CREATE TABLE IF NOT EXISTS social_finance.waqf_certificates_and_projects (
    waqf_cert_id        UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    cert_no             TEXT NOT NULL UNIQUE CHECK (char_length(cert_no) BETWEEN 3 AND 64),
    fund_id             UUID NOT NULL REFERENCES social_finance.custodial_funds(fund_id) ON DELETE RESTRICT,
    wakif_party_id      UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    nazir_party_id      UUID REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    office_code         TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path       extensions.ltree NOT NULL,
    jurisdiction_code   TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    currency_code       TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    waqf_duration_kind  TEXT NOT NULL CHECK (waqf_duration_kind IN ('PERPETUAL_MUABBAD', 'TEMPORARY_MUAQQAT')),
    principal_minor     BIGINT NOT NULL CHECK (principal_minor > 0),
    endowment_date      DATE NOT NULL,
    maturity_date       DATE,
    mauquf_alaih_sector TEXT NOT NULL,
    certificate_doc_id  UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    status              TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'MATURED_RETURNED', 'TRANSFERRED')),
    created_at          TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_waqf_duration CHECK (
        (waqf_duration_kind = 'PERPETUAL_MUABBAD' AND maturity_date IS NULL)
        OR (waqf_duration_kind = 'TEMPORARY_MUAQQAT' AND maturity_date IS NOT NULL AND maturity_date > endowment_date)
    )
);

CREATE INDEX IF NOT EXISTS idx_waqf_cert_path_gist ON social_finance.waqf_certificates_and_projects USING GIST (home_org_path);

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
    IF v_fund.fund_kind <> 'CASH_WAQF_PERPETUAL' THEN
        RAISE EXCEPTION 'WAQF_FUND_REQUIRED: certificate requires CASH_WAQF_PERPETUAL (263100) fund.';
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_waqf_cert_guard ON social_finance.waqf_certificates_and_projects;
CREATE TRIGGER trg_waqf_cert_guard
    BEFORE INSERT OR UPDATE ON social_finance.waqf_certificates_and_projects
    FOR EACH ROW EXECUTE FUNCTION social_finance.fn_guard_waqf_cert();

-- 1.6 `social_finance.impact_surveys` (Unit 09 9A.17 — fixes `description` int32 bug -> TEXT!)
CREATE TABLE IF NOT EXISTS social_finance.impact_surveys (
    survey_id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    survey_code       TEXT NOT NULL UNIQUE CHECK (survey_code ~ '^[A-Z0-9_-]+$'),
    jurisdiction_code TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    methodology       TEXT NOT NULL CHECK (methodology IN ('PPI', 'CIBEST', 'ASNAF_8_INDEX', 'COMBINED_PPI_CIBEST')),
    survey_name       TEXT NOT NULL,
    description       TEXT, -- Fixes Fineract bug where description was typed int32!
    country_code      CHAR(2) NOT NULL,
    valid_period      DATERANGE NOT NULL DEFAULT daterange(CURRENT_DATE, NULL, '[)'),
    is_active         BOOLEAN NOT NULL DEFAULT TRUE,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_survey_period_nonempty CHECK (NOT isempty(valid_period))
);

-- 1.7 `social_finance.impact_survey_questions` (9A.12 + 9A.14)
CREATE TABLE IF NOT EXISTS social_finance.impact_survey_questions (
    question_id    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    survey_id      UUID NOT NULL REFERENCES social_finance.impact_surveys(survey_id) ON DELETE RESTRICT,
    component_code TEXT NOT NULL,
    question_key   TEXT NOT NULL,
    dimension_axis TEXT NOT NULL CHECK (dimension_axis IN ('MATERIAL', 'SPIRITUAL', 'DEMOGRAPHIC', 'ECONOMIC_PPI', 'GENERAL')),
    question_text  TEXT NOT NULL,
    sequence_no    INT NOT NULL CHECK (sequence_no >= 1),
    UNIQUE (survey_id, question_key)
);

-- 1.8 `social_finance.impact_survey_responses` (9A.15)
CREATE TABLE IF NOT EXISTS social_finance.impact_survey_responses (
    response_id   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    question_id   UUID NOT NULL REFERENCES social_finance.impact_survey_questions(question_id) ON DELETE RESTRICT,
    response_key  TEXT NOT NULL,
    response_text TEXT NOT NULL,
    score_points  INT NOT NULL DEFAULT 0 CHECK (score_points >= 0),
    sequence_no   INT NOT NULL CHECK (sequence_no >= 1),
    UNIQUE (question_id, response_key)
);

-- 1.9 `social_finance.impact_lookup_tables` (9A.13 + 2E.5 ppi_*)
CREATE TABLE IF NOT EXISTS social_finance.impact_lookup_tables (
    lookup_id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    survey_id              UUID NOT NULL REFERENCES social_finance.impact_surveys(survey_id) ON DELETE RESTRICT,
    lookup_key             TEXT NOT NULL,
    score_range            INT4RANGE NOT NULL,
    poverty_likelihood_bps INT CHECK (poverty_likelihood_bps IS NULL OR poverty_likelihood_bps BETWEEN 0 AND 10000),
    cibest_quadrant        TEXT CHECK (cibest_quadrant IS NULL OR cibest_quadrant IN (
                               'Q1_SEJAHTERA', 'Q2_MATERIAL_POOR', 'Q3_SPIRITUAL_POOR', 'Q4_ABSOLUTE_POOR'
                           )),
    label_text             TEXT NOT NULL,
    CONSTRAINT chk_lookup_range_nonempty CHECK (NOT isempty(score_range)),
    CONSTRAINT excl_lookup_score_overlap EXCLUDE USING GIST (
        survey_id WITH =, lookup_key WITH =, score_range WITH &&
    )
);

-- 1.10 `social_finance.impact_scorecards` (9A.16 — Longitudinal Append-Only Econometric Panel!)
CREATE TABLE IF NOT EXISTS social_finance.impact_scorecards (
    scorecard_id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    survey_id              UUID NOT NULL REFERENCES social_finance.impact_surveys(survey_id) ON DELETE RESTRICT,
    party_id               UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    office_code            TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path          extensions.ltree NOT NULL,
    jurisdiction_code      TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    linked_fund_id         UUID REFERENCES social_finance.custodial_funds(fund_id) ON DELETE RESTRICT,
    assessment_wave        TEXT NOT NULL CHECK (assessment_wave IN (
                               'BASELINE_PRE_DISBURSEMENT', 'MIDLINE_6M', 'ENDLINE_12M', 'FOLLOWUP_ANNUAL'
                           )),
    assessment_date        DATE NOT NULL,
    answers_json           JSONB NOT NULL DEFAULT '[]'::JSONB,
    total_score            INT NOT NULL DEFAULT 0 CHECK (total_score >= 0),
    material_score         INT NOT NULL DEFAULT 0 CHECK (material_score >= 0),
    spiritual_score        INT NOT NULL DEFAULT 0 CHECK (spiritual_score >= 0),
    cibest_quadrant        TEXT CHECK (cibest_quadrant IS NULL OR cibest_quadrant IN (
                               'Q1_SEJAHTERA', 'Q2_MATERIAL_POOR', 'Q3_SPIRITUAL_POOR', 'Q4_ABSOLUTE_POOR'
                           )),
    poverty_likelihood_bps INT CHECK (poverty_likelihood_bps IS NULL OR poverty_likelihood_bps BETWEEN 0 AND 10000),
    is_graduated_to_muzakki BOOLEAN NOT NULL DEFAULT FALSE,
    enumerator_staff_id    UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    created_at             TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

CREATE INDEX IF NOT EXISTS idx_scorecard_path_gist ON social_finance.impact_scorecards USING GIST (home_org_path);
CREATE INDEX IF NOT EXISTS idx_scorecard_party_wave ON social_finance.impact_scorecards (party_id, survey_id, assessment_date);

CREATE OR REPLACE FUNCTION social_finance.fn_sync_scorecard_office()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = social_finance, ref_data, extensions, pg_catalog
AS $$
BEGIN
    SELECT o.org_path, o.jurisdiction_code INTO NEW.home_org_path, NEW.jurisdiction_code
    FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN RAISE EXCEPTION 'OFFICE_NOT_FOUND: %', NEW.office_code; END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_scorecard_sync ON social_finance.impact_scorecards;
CREATE TRIGGER trg_scorecard_sync
    BEFORE INSERT ON social_finance.impact_scorecards
    FOR EACH ROW EXECUTE FUNCTION social_finance.fn_sync_scorecard_office();

DROP TRIGGER IF EXISTS trg_scorecard_immutable ON social_finance.impact_scorecards;
CREATE TRIGGER trg_scorecard_immutable
    BEFORE UPDATE OR DELETE ON social_finance.impact_scorecards
    FOR EACH ROW EXECUTE FUNCTION social_finance.fn_block_audit_erasure();

-- ============================================================================
-- SECTION 2: `T4 bullion` (5 NEW TABLES — `POJK 17/2024` GOLD & 1:1 CUSTODY)
-- ============================================================================

-- 2.1 `bullion.gold_skus`
CREATE TABLE IF NOT EXISTS bullion.gold_skus (
    sku_code                   TEXT PRIMARY KEY CHECK (sku_code ~ '^[A-Z0-9_-]+$'),
    jurisdiction_code          TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    sku_kind                   TEXT NOT NULL CHECK (sku_kind IN ('BULLION_BAR', 'GOLD_COIN_DINAR', 'CAST_INGOT')),
    manufacturer_brand         TEXT NOT NULL,
    display_name               TEXT NOT NULL,
    fineness_bps               INT NOT NULL CHECK (fineness_bps BETWEEN 9000 AND 9999),
    gross_weight_mg            BIGINT NOT NULL CHECK (gross_weight_mg > 0),
    fine_gold_weight_mg        BIGINT GENERATED ALWAYS AS ((gross_weight_mg * fineness_bps) / 10000) STORED,
    is_pojk17_bullion_eligible BOOLEAN GENERATED ALWAYS AS (sku_kind IN ('BULLION_BAR', 'CAST_INGOT') AND fineness_bps >= 9990) STORED,
    is_active                  BOOLEAN NOT NULL DEFAULT TRUE,
    created_at                 TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

INSERT INTO bullion.gold_skus (sku_code, jurisdiction_code, sku_kind, manufacturer_brand, display_name, fineness_bps, gross_weight_mg)
VALUES
    ('GOLD_BAR_1G_ANTAM',       'ID', 'BULLION_BAR',     'ANTAM_LM', 'Antam Gold Bar 1g (99.99%)',      9999,    1000),
    ('GOLD_BAR_5G_ANTAM',       'ID', 'BULLION_BAR',     'ANTAM_LM', 'Antam Gold Bar 5g (99.99%)',      9999,    5000),
    ('GOLD_BAR_10G_ANTAM',      'ID', 'BULLION_BAR',     'ANTAM_LM', 'Antam Gold Bar 10g (99.99%)',     9999,   10000),
    ('GOLD_BAR_100G_ANTAM',     'ID', 'BULLION_BAR',     'ANTAM_LM', 'Antam Gold Bar 100g (99.99%)',    9999,  100000),
    ('GOLD_BAR_1KG_ANTAM',      'ID', 'CAST_INGOT',      'ANTAM_LM', 'Antam Gold Ingot 1kg (99.99%)',   9999, 1000000),
    ('GOLD_COIN_DINAR_4250_22K','ID', 'GOLD_COIN_DINAR', 'ANTAM_LM', 'Islamic Dinar 4.25g (22K 91.7%)', 9167,    4250),
    ('GOLD_COIN_DINAR_4250_24K','ID', 'GOLD_COIN_DINAR', 'ANTAM_LM', 'Islamic Dinar 4.25g (24K 99.99%)',9999,    4250)
ON CONFLICT (sku_code) DO NOTHING;

-- 2.2 `bullion.vault_inventory_bars` (2-Key Custody + POJK 17/2024 Pasal 17 & 23!)
CREATE TABLE IF NOT EXISTS bullion.vault_inventory_bars (
    bar_id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    sku_code             TEXT NOT NULL REFERENCES bullion.gold_skus(sku_code) ON DELETE RESTRICT,
    serial_number        TEXT NOT NULL UNIQUE CHECK (char_length(serial_number) >= 3),
    assay_cert_no        TEXT NOT NULL,
    vault_office_code    TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path        extensions.ltree NOT NULL,
    jurisdiction_code    TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    custody_ring         TEXT NOT NULL CHECK (custody_ring IN (
                             'CUSTOMER_PENITIPAN_OBS_912100',
                             'RAHN_PLEDGED_OBS_915100',
                             'BANK_PROPRIETARY_ON_BS_142100'
                         )),
    owner_party_id       UUID REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    linked_collateral_id UUID REFERENCES collateral.collateral_assets(collateral_id) ON DELETE RESTRICT,
    custodian_a_staff_id UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    custodian_b_staff_id UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    status               TEXT NOT NULL DEFAULT 'IN_VAULT' CHECK (status IN (
                             'IN_VAULT', 'ALLOCATED_CUSTODY', 'PLEDGED_RAHN', 'RELEASED_DELIVERED', 'MELTED_REASSAYED'
                         )),
    received_on          DATE NOT NULL,
    released_on          DATE,
    assay_doc_id         UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    version              INT NOT NULL DEFAULT 1 CHECK (version >= 1),
    created_at           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_vault_dual_custody CHECK (custodian_a_staff_id <> custodian_b_staff_id),
    CONSTRAINT chk_vault_obs_owner CHECK (custody_ring = 'BANK_PROPRIETARY_ON_BS_142100' OR owner_party_id IS NOT NULL),
    CONSTRAINT chk_penitipan_non_rehypothecation CHECK (
        custody_ring <> 'CUSTOMER_PENITIPAN_OBS_912100' OR linked_collateral_id IS NULL
    )
);

CREATE INDEX IF NOT EXISTS idx_vault_bar_path_gist ON bullion.vault_inventory_bars USING GIST (home_org_path);

CREATE OR REPLACE FUNCTION bullion.fn_guard_vault_bar()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = bullion, ref_data, security_iam, extensions, pg_catalog
AS $$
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

DROP TRIGGER IF EXISTS trg_vault_bar_guard ON bullion.vault_inventory_bars;
CREATE TRIGGER trg_vault_bar_guard
    BEFORE INSERT OR UPDATE ON bullion.vault_inventory_bars
    FOR EACH ROW EXECUTE FUNCTION bullion.fn_guard_vault_bar();

DROP TRIGGER IF EXISTS trg_vault_bar_no_delete ON bullion.vault_inventory_bars;
CREATE TRIGGER trg_vault_bar_no_delete
    BEFORE DELETE ON bullion.vault_inventory_bars
    FOR EACH ROW EXECUTE FUNCTION bullion.fn_block_audit_erasure();

-- 2.3 `bullion.custody_accounts`
CREATE TABLE IF NOT EXISTS bullion.custody_accounts (
    bullion_account_id  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    account_no          TEXT NOT NULL UNIQUE CHECK (char_length(account_no) BETWEEN 6 AND 34),
    party_id            UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    office_code         TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path       extensions.ltree NOT NULL,
    jurisdiction_code   TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    account_kind        TEXT NOT NULL CHECK (account_kind IN (
                            'PENITIPAN_ALLOCATED_OBS', 'TABUNGAN_EMAS_ALLOCATED_OBS',
                            'BULLION_QARDH_FINANCING', 'BULLION_TRADING_SPOT'
                        )),
    control_gl_code     TEXT NOT NULL,
    total_fine_weight_mg BIGINT NOT NULL DEFAULT 0 CHECK (total_fine_weight_mg >= 0),
    pledged_weight_mg   BIGINT NOT NULL DEFAULT 0 CHECK (pledged_weight_mg >= 0 AND pledged_weight_mg <= total_fine_weight_mg),
    available_weight_mg BIGINT GENERATED ALWAYS AS (total_fine_weight_mg - pledged_weight_mg) STORED,
    status              TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'FROZEN', 'CLOSED')),
    opened_on           DATE NOT NULL,
    closed_on           DATE,
    version             INT NOT NULL DEFAULT 1 CHECK (version >= 1),
    created_at          TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_bullion_acct_coa_exact CHECK (
        (account_kind IN ('PENITIPAN_ALLOCATED_OBS', 'TABUNGAN_EMAS_ALLOCATED_OBS') AND control_gl_code = '912100') OR
        (account_kind = 'BULLION_QARDH_FINANCING' AND control_gl_code = '142200') OR
        (account_kind = 'BULLION_TRADING_SPOT'    AND control_gl_code = '142100')
    )
);

CREATE INDEX IF NOT EXISTS idx_bullion_acct_path_gist ON bullion.custody_accounts USING GIST (home_org_path);

CREATE OR REPLACE FUNCTION bullion.fn_sync_bullion_acct()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = bullion, ref_data, extensions, pg_catalog
AS $$
BEGIN
    SELECT o.org_path, o.jurisdiction_code INTO NEW.home_org_path, NEW.jurisdiction_code
    FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN RAISE EXCEPTION 'OFFICE_NOT_FOUND: %', NEW.office_code; END IF;
    IF TG_OP = 'UPDATE' THEN
        NEW.version := OLD.version + 1;
        NEW.updated_at := clock_timestamp();
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_bullion_acct_sync ON bullion.custody_accounts;
CREATE TRIGGER trg_bullion_acct_sync
    BEFORE INSERT OR UPDATE ON bullion.custody_accounts
    FOR EACH ROW EXECUTE FUNCTION bullion.fn_sync_bullion_acct();

-- 2.4 `bullion.gold_movements` (Append-Only — Sarf T+2 + Zero Riba al-Fadl on Gold Qardh!)
CREATE TABLE IF NOT EXISTS bullion.gold_movements (
    movement_id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    bullion_account_id       UUID NOT NULL REFERENCES bullion.custody_accounts(bullion_account_id) ON DELETE RESTRICT,
    bar_id                   UUID REFERENCES bullion.vault_inventory_bars(bar_id) ON DELETE RESTRICT,
    movement_kind            TEXT NOT NULL CHECK (movement_kind IN (
                                 'PHYSICAL_DEPOSIT_CUSTODY', 'PHYSICAL_WITHDRAWAL_CUSTODY',
                                 'SPOT_PURCHASE_T0', 'SPOT_SALE_T0',
                                 'BULLION_QARDH_DISBURSE', 'BULLION_QARDH_REPAY_EXACT_WEIGHT',
                                 'RAHN_PLEDGE_LOCK', 'RAHN_RELEASE_UNLOCK', 'REVERSAL'
                             )),
    direction                TEXT NOT NULL CHECK (direction IN ('CREDIT', 'DEBIT')),
    fine_weight_mg           BIGINT NOT NULL CHECK (fine_weight_mg > 0),
    balance_after_mg         BIGINT,
    spot_price_per_gram_minor BIGINT CHECK (spot_price_per_gram_minor IS NULL OR spot_price_per_gram_minor > 0),
    fiat_currency_code       TEXT REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    fiat_settlement_minor    BIGINT CHECK (fiat_settlement_minor IS NULL OR fiat_settlement_minor >= 0),
    business_date            DATE NOT NULL,
    settlement_date          DATE NOT NULL CHECK (settlement_date >= business_date),
    gl_batch_ref_id          BIGINT,
    idempotency_key          TEXT NOT NULL UNIQUE CHECK (char_length(idempotency_key) BETWEEN 1 AND 255),
    recorded_by_staff_id     UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    approval_ticket_id       UUID REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    created_at               TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

CREATE OR REPLACE FUNCTION bullion.fn_apply_bullion_movement()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = bullion, platform_ops, pg_catalog
AS $$
DECLARE
    v_acct bullion.custody_accounts%ROWTYPE;
    v_new_total BIGINT;
    v_new_pledged BIGINT;
BEGIN
    SELECT * INTO v_acct FROM bullion.custody_accounts WHERE bullion_account_id = NEW.bullion_account_id FOR UPDATE;
    IF v_acct.status <> 'ACTIVE' THEN
        RAISE EXCEPTION 'BULLION_ACCOUNT_NOT_ACTIVE: account % is %.', v_acct.account_no, v_acct.status;
    END IF;

    -- Sarf / Taqabudh spot limit (AAOIFI SS 57: <= T+2 settlement)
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

    v_new_total := v_acct.total_fine_weight_mg;
    v_new_pledged := v_acct.pledged_weight_mg;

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
        IF v_new_pledged < NEW.fine_weight_mg THEN
            RAISE EXCEPTION 'BULLION_EXCESS_UNLOCK: pledged % mg < unlock % mg.', v_new_pledged, NEW.fine_weight_mg;
        END IF;
        v_new_pledged := v_new_pledged - NEW.fine_weight_mg;
    ELSIF NEW.direction = 'CREDIT' THEN
        v_new_total := v_new_total + NEW.fine_weight_mg;
    ELSE
        IF (v_new_total - v_new_pledged) < NEW.fine_weight_mg THEN
            RAISE EXCEPTION 'BULLION_INSUFFICIENT_WEIGHT: available % mg < debit % mg.',
                (v_new_total - v_new_pledged), NEW.fine_weight_mg;
        END IF;
        v_new_total := v_new_total - NEW.fine_weight_mg;
    END IF;

    UPDATE bullion.custody_accounts
    SET total_fine_weight_mg = v_new_total,
        pledged_weight_mg    = v_new_pledged
    WHERE bullion_account_id = v_acct.bullion_account_id;

    NEW.balance_after_mg := v_new_total;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_gold_mvmt_apply ON bullion.gold_movements;
CREATE TRIGGER trg_gold_mvmt_apply
    BEFORE INSERT ON bullion.gold_movements
    FOR EACH ROW EXECUTE FUNCTION bullion.fn_apply_bullion_movement();

DROP TRIGGER IF EXISTS trg_gold_mvmt_immutable ON bullion.gold_movements;
CREATE TRIGGER trg_gold_mvmt_immutable
    BEFORE UPDATE OR DELETE ON bullion.gold_movements
    FOR EACH ROW EXECUTE FUNCTION bullion.fn_block_audit_erasure();

-- 2.5 `bullion.reconciliation_snapshots` (Append-Only Daily 1:1 Coverage Proof)
CREATE TABLE IF NOT EXISTS bullion.reconciliation_snapshots (
    recon_id                 UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    jurisdiction_code        TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    vault_office_code        TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path            extensions.ltree NOT NULL,
    business_date            DATE NOT NULL,
    custody_ring             TEXT NOT NULL CHECK (custody_ring IN (
                                 'CUSTOMER_PENITIPAN_OBS_912100',
                                 'RAHN_PLEDGED_OBS_915100',
                                 'BANK_PROPRIETARY_ON_BS_142100'
                             )),
    physical_vault_fine_mg   BIGINT NOT NULL CHECK (physical_vault_fine_mg >= 0),
    ledger_liability_fine_mg BIGINT NOT NULL CHECK (ledger_liability_fine_mg >= 0),
    variance_mg              BIGINT GENERATED ALWAYS AS (physical_vault_fine_mg - ledger_liability_fine_mg) STORED,
    is_fully_backed_1to1     BOOLEAN GENERATED ALWAYS AS (physical_vault_fine_mg >= ledger_liability_fine_mg) STORED,
    verified_by_custodian_a  UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    verified_by_custodian_b  UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    evidence_doc_id          UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    created_at               TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (vault_office_code, business_date, custody_ring),
    CONSTRAINT chk_recon_dual_signoff CHECK (verified_by_custodian_a <> verified_by_custodian_b)
);

CREATE OR REPLACE FUNCTION bullion.fn_sync_recon_office()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = bullion, ref_data, extensions, pg_catalog
AS $$
BEGIN
    SELECT o.org_path, o.jurisdiction_code INTO NEW.home_org_path, NEW.jurisdiction_code
    FROM ref_data.offices o WHERE o.office_code = NEW.vault_office_code;
    IF NOT FOUND THEN RAISE EXCEPTION 'OFFICE_NOT_FOUND: %', NEW.vault_office_code; END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_bullion_recon_sync ON bullion.reconciliation_snapshots;
CREATE TRIGGER trg_bullion_recon_sync
    BEFORE INSERT ON bullion.reconciliation_snapshots
    FOR EACH ROW EXECUTE FUNCTION bullion.fn_sync_recon_office();

DROP TRIGGER IF EXISTS trg_bullion_recon_immutable ON bullion.reconciliation_snapshots;
CREATE TRIGGER trg_bullion_recon_immutable
    BEFORE UPDATE OR DELETE ON bullion.reconciliation_snapshots
    FOR EACH ROW EXECUTE FUNCTION bullion.fn_block_audit_erasure();

-- ============================================================================
-- SECTION 3: TWO `WITH (security_invoker = true)` REPORTING VIEWS
-- ============================================================================

CREATE OR REPLACE VIEW reporting.v_social_finance_cibest_impact
WITH (security_invoker = true) AS
SELECT
    sc.jurisdiction_code,
    sc.office_code,
    sc.survey_id,
    sc.assessment_wave,
    sc.cibest_quadrant,
    COUNT(*)::BIGINT                                                  AS party_count,
    COUNT(*) FILTER (WHERE sc.is_graduated_to_muzakki)::BIGINT        AS graduated_to_muzakki_count,
    ROUND(AVG(sc.material_score)::NUMERIC, 2)                         AS avg_material_score,
    ROUND(AVG(sc.spiritual_score)::NUMERIC, 2)                        AS avg_spiritual_score,
    ROUND(AVG(sc.poverty_likelihood_bps)::NUMERIC, 0)::INT            AS avg_poverty_likelihood_bps
FROM social_finance.impact_scorecards sc
GROUP BY sc.jurisdiction_code, sc.office_code, sc.survey_id, sc.assessment_wave, sc.cibest_quadrant;

CREATE OR REPLACE VIEW reporting.v_bullion_1to1_coverage_status
WITH (security_invoker = true) AS
SELECT DISTINCT ON (rs.vault_office_code, rs.custody_ring)
    rs.jurisdiction_code,
    rs.vault_office_code,
    rs.custody_ring,
    rs.business_date,
    rs.physical_vault_fine_mg,
    rs.ledger_liability_fine_mg,
    rs.variance_mg,
    rs.is_fully_backed_1to1
FROM bullion.reconciliation_snapshots rs
ORDER BY rs.vault_office_code, rs.custody_ring, rs.business_date DESC;

-- ============================================================================
-- SECTION 4: UNIVERSAL `ENABLE + FORCE RLS` & STRICT PRIVILEGE HARDENING
-- ============================================================================

DO $$
DECLARE t TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY[
        'custodial_funds', 'fund_movements', 'zakat_asnaf_allocations', 'zakat_asnaf_allocation_lines',
        'waqf_certificates_and_projects', 'impact_surveys', 'impact_survey_questions',
        'impact_survey_responses', 'impact_lookup_tables', 'impact_scorecards'
    ] LOOP
        EXECUTE format('ALTER TABLE social_finance.%I ENABLE ROW LEVEL SECURITY;', t);
        EXECUTE format('ALTER TABLE social_finance.%I FORCE ROW LEVEL SECURITY;', t);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON social_finance.%I;', t);
        EXECUTE format('CREATE POLICY backend_full_access ON social_finance.%I FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);', t);
        EXECUTE format('DROP POLICY IF EXISTS r_actor_active ON social_finance.%I;', t);
        EXECUTE format('CREATE POLICY r_actor_active ON social_finance.%I AS RESTRICTIVE FOR ALL TO app_core_runtime USING ((SELECT security_iam.fn_current_actor_is_active()));', t);
    END LOOP;

    FOREACH t IN ARRAY ARRAY[
        'gold_skus', 'vault_inventory_bars', 'custody_accounts', 'gold_movements', 'reconciliation_snapshots'
    ] LOOP
        EXECUTE format('ALTER TABLE bullion.%I ENABLE ROW LEVEL SECURITY;', t);
        EXECUTE format('ALTER TABLE bullion.%I FORCE ROW LEVEL SECURITY;', t);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON bullion.%I;', t);
        EXECUTE format('CREATE POLICY backend_full_access ON bullion.%I FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);', t);
        EXECUTE format('DROP POLICY IF EXISTS r_actor_active ON bullion.%I;', t);
        EXECUTE format('CREATE POLICY r_actor_active ON bullion.%I AS RESTRICTIVE FOR ALL TO app_core_runtime USING ((SELECT security_iam.fn_current_actor_is_active()));', t);
    END LOOP;

    -- Office-scoped `social_finance` tables with DENY OFFICE
    FOREACH t IN ARRAY ARRAY['custodial_funds', 'waqf_certificates_and_projects', 'impact_scorecards'] LOOP
        EXECUTE format('DROP POLICY IF EXISTS r_deny_office ON social_finance.%I;', t);
        EXECUTE format('CREATE POLICY r_deny_office ON social_finance.%I AS RESTRICTIVE FOR ALL TO app_core_runtime USING (NOT (SELECT security_iam.fn_actor_denied_office(social_finance.%I.office_code)));', t, t);
        EXECUTE format('DROP POLICY IF EXISTS p_office_scope ON social_finance.%I;', t);
        EXECUTE format($POL$
            CREATE POLICY p_office_scope ON social_finance.%I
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
                      OR (r.default_scope = 'SUBTREE'      AND social_finance.%I.home_org_path <@ ou.org_path)
                      OR (r.default_scope = 'EXACT_OFFICE' AND social_finance.%I.home_org_path =  ou.org_path)
                  )
            ));
        $POL$, t, t, t);
    END LOOP;

    -- Office-scoped `bullion` tables with DENY OFFICE
    FOREACH t IN ARRAY ARRAY['vault_inventory_bars', 'reconciliation_snapshots'] LOOP
        EXECUTE format('DROP POLICY IF EXISTS r_deny_office ON bullion.%I;', t);
        EXECUTE format('CREATE POLICY r_deny_office ON bullion.%I AS RESTRICTIVE FOR ALL TO app_core_runtime USING (NOT (SELECT security_iam.fn_actor_denied_office(bullion.%I.vault_office_code)));', t, t);
        EXECUTE format('DROP POLICY IF EXISTS p_office_scope ON bullion.%I;', t);
        EXECUTE format($POL$
            CREATE POLICY p_office_scope ON bullion.%I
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
                      OR (r.default_scope = 'SUBTREE'      AND bullion.%I.home_org_path <@ ou.org_path)
                      OR (r.default_scope = 'EXACT_OFFICE' AND bullion.%I.home_org_path =  ou.org_path)
                  )
            ));
        $POL$, t, t, t);
    END LOOP;
END;
$$;

DROP POLICY IF EXISTS r_deny_office ON bullion.custody_accounts;
CREATE POLICY r_deny_office ON bullion.custody_accounts AS RESTRICTIVE FOR ALL TO app_core_runtime
USING (NOT (SELECT security_iam.fn_actor_denied_office(bullion.custody_accounts.office_code)));
DROP POLICY IF EXISTS p_office_scope ON bullion.custody_accounts;
CREATE POLICY p_office_scope ON bullion.custody_accounts AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (
    SELECT 1 FROM security_iam.user_role_assignments ura
    JOIN security_iam.roles r ON r.role_code = ura.role_code
    JOIN ref_data.offices ou  ON ou.office_code = ura.scoped_office_code
    WHERE ura.user_id = (SELECT security_iam.current_actor_id())
      AND ura.role_code = (SELECT security_iam.current_active_role())
      AND ura.status = 'ACTIVE' AND now() <@ ura.valid_period
      AND (r.default_scope = 'INSTITUTION_WIDE'
           OR (r.default_scope = 'SUBTREE'      AND bullion.custody_accounts.home_org_path <@ ou.org_path)
           OR (r.default_scope = 'EXACT_OFFICE' AND bullion.custody_accounts.home_org_path =  ou.org_path))
));

-- 1-hop child inheritance policies
DROP POLICY IF EXISTS p_sf_mvmt_parent ON social_finance.fund_movements;
CREATE POLICY p_sf_mvmt_parent ON social_finance.fund_movements AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (SELECT 1 FROM social_finance.custodial_funds cf WHERE cf.fund_id = social_finance.fund_movements.fund_id));

DROP POLICY IF EXISTS p_sf_zbatch_parent ON social_finance.zakat_asnaf_allocations;
CREATE POLICY p_sf_zbatch_parent ON social_finance.zakat_asnaf_allocations AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (SELECT 1 FROM social_finance.custodial_funds cf WHERE cf.fund_id = social_finance.zakat_asnaf_allocations.fund_id));

DROP POLICY IF EXISTS p_sf_zline_parent ON social_finance.zakat_asnaf_allocation_lines;
CREATE POLICY p_sf_zline_parent ON social_finance.zakat_asnaf_allocation_lines AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (SELECT 1 FROM social_finance.zakat_asnaf_allocations zb WHERE zb.allocation_batch_id = social_finance.zakat_asnaf_allocation_lines.allocation_batch_id));

DROP POLICY IF EXISTS p_gold_mvmt_parent ON bullion.gold_movements;
CREATE POLICY p_gold_mvmt_parent ON bullion.gold_movements AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (SELECT 1 FROM bullion.custody_accounts ca WHERE ca.bullion_account_id = bullion.gold_movements.bullion_account_id));

-- Jurisdiction-scoped catalog/survey definitions
DROP POLICY IF EXISTS p_survey_jurisdiction ON social_finance.impact_surveys;
CREATE POLICY p_survey_jurisdiction ON social_finance.impact_surveys AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (
    SELECT 1 FROM security_iam.user_role_assignments ura
    JOIN security_iam.roles r ON r.role_code = ura.role_code
    JOIN ref_data.offices ou  ON ou.office_code = ura.scoped_office_code
    WHERE ura.user_id = (SELECT security_iam.current_actor_id())
      AND ura.role_code = (SELECT security_iam.current_active_role())
      AND ura.status = 'ACTIVE' AND now() <@ ura.valid_period
      AND (r.default_scope = 'INSTITUTION_WIDE' OR ou.jurisdiction_code = social_finance.impact_surveys.jurisdiction_code)
));

DROP POLICY IF EXISTS p_sq_parent ON social_finance.impact_survey_questions;
CREATE POLICY p_sq_parent ON social_finance.impact_survey_questions AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (SELECT 1 FROM social_finance.impact_surveys s WHERE s.survey_id = social_finance.impact_survey_questions.survey_id));

DROP POLICY IF EXISTS p_sr_parent ON social_finance.impact_survey_responses;
CREATE POLICY p_sr_parent ON social_finance.impact_survey_responses AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (SELECT 1 FROM social_finance.impact_survey_questions q WHERE q.question_id = social_finance.impact_survey_responses.question_id));

DROP POLICY IF EXISTS p_sl_parent ON social_finance.impact_lookup_tables;
CREATE POLICY p_sl_parent ON social_finance.impact_lookup_tables AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (SELECT 1 FROM social_finance.impact_surveys s WHERE s.survey_id = social_finance.impact_lookup_tables.survey_id));

DROP POLICY IF EXISTS p_gsku_jurisdiction ON bullion.gold_skus;
CREATE POLICY p_gsku_jurisdiction ON bullion.gold_skus AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (
    SELECT 1 FROM security_iam.user_role_assignments ura
    JOIN security_iam.roles r ON r.role_code = ura.role_code
    JOIN ref_data.offices ou  ON ou.office_code = ura.scoped_office_code
    WHERE ura.user_id = (SELECT security_iam.current_actor_id())
      AND ura.role_code = (SELECT security_iam.current_active_role())
      AND ura.status = 'ACTIVE' AND now() <@ ura.valid_period
      AND (r.default_scope = 'INSTITUTION_WIDE' OR ou.jurisdiction_code = bullion.gold_skus.jurisdiction_code)
));

GRANT SELECT ON ALL TABLES IN SCHEMA social_finance, bullion TO app_core_runtime;
GRANT ALL ON ALL TABLES IN SCHEMA social_finance, bullion TO postgres, service_role;
GRANT SELECT ON reporting.v_social_finance_cibest_impact TO app_core_runtime, service_role, postgres;
GRANT SELECT ON reporting.v_bullion_1to1_coverage_status  TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION social_finance.fn_allocate_zakat_8asnaf_hamilton(UUID, JSONB) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION social_finance.fn_allocate_zakat_8asnaf_hamilton(UUID, JSONB) TO app_core_runtime, service_role, postgres;

COMMIT;
