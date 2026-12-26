-- ============================================================================
-- SLICE 008: `party` — UNIFIED CIF, LOCKED PII VAULT, CORPORATE/SUPPLIER KYC,
--            IDENTIFIERS, ADDRESSES, TRANSFERS & SHARIA-GUARDED PARTY FEES
--            (PostgreSQL 17.12 | Schema: `party`, Tier T1.5)
--
-- Source Decisions: docs/FINERACT_TO_SUPABASE_DECISIONS.md (Unit 05B: 5B.10-5B.17)
-- Fixes ALL critical hazards from Apache Fineract `m_client*` & adds BSS advantages:
--   1. BREAKS Fineract's `m_client <-> m_savings_account` circular FK permanently!
--      (`party` sits in T1 with ZERO FKs into `accounting`, `product_factory`,
--      `funding`, `financing`, `collateral`, or `reporting`.)
--   2. ISOLATES sensitive PII (`NIK/NPWP/DOB/Mobile/Mother's Maiden Name`) inside
--      `party.party_pii_vault` (`REVOKE ALL` from runtime/DBA!) with audited
--      verification-only RPC `party.verify_party_mother_maiden_name()`.
--   3. CARRIES FORWARD BSS Fiqh-superior `solvency_status` (`SOLVENT` vs
--      `INSOLVENT_DISTRESSED`): blocks `TAZIR_CHARITY` penalties on distressed /
--      insolvent customers in SQL (`SHARIA_INSOLVENT_TAZIR_FORBIDDEN`)!
--   4. ENFORCES Fatwa DSN-MUI 123/2018 (`TAZIR_CHARITY -> '262100'` ONLY),
--      anti-self-dealing (`own_and_related_cif_ids`), duplicate active NIK SHA-256
--      prevention, & 4-eyes branch transfer auto-updating `home_org_path`.
--
-- Strict Acyclic DAG:
--   T1.5 `party` -> `party`, `ref_data`, `security_iam`, `platform_ops`, `doc_registry` ONLY.
--   ZERO FLOAT. ENABLE + FORCE RLS. Rich Arabic+English PostgreSQL COMMENTs.
-- ============================================================================

BEGIN;

GRANT USAGE ON SCHEMA party TO app_core_runtime, postgres, service_role;

-- ----------------------------------------------------------------------------
-- 0. SHARED NO-DELETE / APPEND-ONLY GUARD
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION party.fn_block_audit_erasure()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = party, pg_catalog
AS $$
BEGIN
    RAISE EXCEPTION 'NO_AUDIT_ERASURE: % on party.% is strictly forbidden.', TG_OP, TG_TABLE_NAME;
END;
$$;

-- ----------------------------------------------------------------------------
-- 1. `party.parties` (Unified CIF — Replaces `m_client`, ZERO inline PII!)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS party.parties (
    party_id                     UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    cif_no                       TEXT NOT NULL UNIQUE CHECK (char_length(cif_no) BETWEEN 3 AND 40),
    external_id                  TEXT UNIQUE,
    jurisdiction_code            TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    home_office_code             TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path                extensions.ltree NOT NULL,
    party_kind                   TEXT NOT NULL CHECK (party_kind IN (
                                     'INDIVIDUAL', 'CORPORATE', 'SME_MICRO',
                                     'GOVERNMENT', 'WAQF_NAZIR', 'LAZ_SOCIAL_PARTNER'
                                 )),
    party_roles                  TEXT[] NOT NULL DEFAULT ARRAY['CUSTOMER']::TEXT[] CHECK (
                                     cardinality(party_roles) >= 1
                                     AND party_roles <@ ARRAY[
                                         'CUSTOMER', 'SUPPLIER', 'INVESTOR', 'GUARANTOR',
                                         'STAFF', 'VENDOR', 'CORRESPONDENT_BANK'
                                     ]::TEXT[]
                                 ),
    legal_name                   TEXT NOT NULL CHECK (char_length(trim(legal_name)) >= 2),
    display_name                 TEXT NOT NULL,
    kyc_status                   TEXT NOT NULL DEFAULT 'PENDING' CHECK (kyc_status IN (
                                     'PENDING', 'ACTIVE', 'ON_HOLD', 'DORMANT', 'CLOSED', 'BLACKLISTED'
                                 )),
    kyc_tier                     TEXT NOT NULL DEFAULT 'CDD_STANDARD' CHECK (kyc_tier IN (
                                     'SDD_SIMPLIFIED', 'CDD_STANDARD', 'EDD_HIGH_RISK'
                                 )),
    solvency_status              TEXT NOT NULL DEFAULT 'SOLVENT' CHECK (solvency_status IN (
                                     'SOLVENT', 'INSOLVENT_DISTRESSED'
                                 )),
    is_pep                       BOOLEAN NOT NULL DEFAULT FALSE,
    is_staff_flag                BOOLEAN NOT NULL DEFAULT FALSE,
    linked_staff_id              UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    single_obligor_limit_minor   BIGINT CHECK (single_obligor_limit_minor IS NULL OR single_obligor_limit_minor > 0),
    relationship_officer_staff_id UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    office_joining_date          DATE NOT NULL DEFAULT DATE '2026-12-25',
    activated_on                 DATE,
    closed_on                    DATE,
    version                      INT NOT NULL DEFAULT 1 CHECK (version >= 1),
    created_by_uid               UUID REFERENCES security_iam.app_users(user_id) ON DELETE RESTRICT,
    created_at                   TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                   TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_party_closed_after_active CHECK (
        closed_on IS NULL OR activated_on IS NULL OR closed_on >= activated_on
    )
);

COMMENT ON TABLE party.parties IS
    'سجل العميل والطرف الموحّد (CIF — بديل m_client): يدعم الأفراد والشركات والموردين والوقف والضامن بلا أي بيانات PII مكشوفة، ويكسر FK الدائري مع الودائع، ويحمل حالة الملاءة (solvency_status) الشرعية لمنع الغرامات على المُعسر.';
COMMENT ON COLUMN party.parties.solvency_status IS
    'SOLVENT = موسر (تُفرض عليه Ta''zir لبيت المال عند المماطلة فقط)، INSOLVENT_DISTRESSED = معسر (يُحرم فرض Ta''zir عليه عملاً بقوله تعالى: فنظرة إلى ميسرة).';
COMMENT ON COLUMN party.parties.single_obligor_limit_minor IS
    'سقف التركز الائتماني الموحّد للعميل الواحد (BMPD) بأصغر وحدة عملة صحيحة BIGINT (صفر FLOAT).';

CREATE INDEX IF NOT EXISTS idx_party_home_path_gist ON party.parties USING GIST (home_org_path);
CREATE INDEX IF NOT EXISTS idx_party_office_status ON party.parties (home_office_code, kyc_status);

CREATE OR REPLACE FUNCTION party.fn_sync_party_office_and_version()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = party, ref_data, extensions, pg_catalog
AS $$
BEGIN
    SELECT org_path, jurisdiction_code
    INTO NEW.home_org_path, NEW.jurisdiction_code
    FROM ref_data.offices
    WHERE office_code = NEW.home_office_code;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: home_office_code % does not exist.', NEW.home_office_code;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        NEW.version := OLD.version + 1;
        NEW.updated_at := clock_timestamp();
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_parties_sync_office ON party.parties;
CREATE TRIGGER trg_parties_sync_office
    BEFORE INSERT OR UPDATE ON party.parties
    FOR EACH ROW EXECUTE FUNCTION party.fn_sync_party_office_and_version();

DROP TRIGGER IF EXISTS trg_parties_no_delete ON party.parties;
CREATE TRIGGER trg_parties_no_delete
    BEFORE DELETE ON party.parties
    FOR EACH ROW EXECUTE FUNCTION party.fn_block_audit_erasure();

-- ----------------------------------------------------------------------------
-- 2. `party.party_pii_vault` + `party_pii_access_audit` + Verification RPC
--    Matches `security_iam.staff_pii_vault` pattern from Slice 004!
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS party.party_pii_vault (
    party_id              UUID PRIMARY KEY REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    national_id_plain     TEXT NOT NULL,
    tax_id_plain          TEXT,
    date_of_birth         DATE,
    mobile_no             TEXT,
    email_address         TEXT,
    mother_maiden_salted  TEXT NOT NULL, -- Salted bcrypt hash via extensions.crypt()
    recorded_at           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE party.party_pii_vault IS
    'خزنة البيانات الشخصية الحسّاسة للعميل (UU PDP 27/2022 / PDPA / PDPL): مسحوبة الصلاحيات تماماً (REVOKE ALL) عن runtime وDBA، ولا يُسمح بفحص اسم الأم (Nama Ibu Kandung) إلا عبر دالة تحقق TRUE/FALSE مسجّلة.';

REVOKE ALL ON party.party_pii_vault FROM PUBLIC, anon, authenticated, app_core_runtime, dba_maint_group;

CREATE TABLE IF NOT EXISTS party.party_pii_access_audit (
    audit_id      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    event_ts      TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    actor_uid     UUID,
    active_role   TEXT,
    target_party  UUID NOT NULL,
    action_type   TEXT NOT NULL,
    match_result  BOOLEAN
);

COMMENT ON TABLE party.party_pii_access_audit IS
    'سجل تدقيق إلحاق فقط لكل محاولة تحقق أو وصول إلى خزنة PII للعملاء.';

DROP TRIGGER IF EXISTS trg_party_pii_audit_immutable ON party.party_pii_access_audit;
CREATE TRIGGER trg_party_pii_audit_immutable
    BEFORE UPDATE OR DELETE ON party.party_pii_access_audit
    FOR EACH ROW EXECUTE FUNCTION party.fn_block_audit_erasure();

-- Verification-only RPC (enforces explicit caller office/active/DENY scope so
-- SECURITY DEFINER owner BYPASSRLS can NEVER enumerate invisible CIFs!)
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
    -- Fail-closed visibility check matching party.parties FORCE RLS policies exactly
    -- (cannot rely on bare SELECT inside SECURITY DEFINER when owner has BYPASSRLS!)
    SELECT EXISTS (
        SELECT 1
        FROM party.parties p
        WHERE p.party_id = p_party_id
          AND security_iam.fn_current_actor_is_active()
          AND NOT EXISTS (
              SELECT 1
              FROM security_iam.user_permission_overrides d
              WHERE d.user_id = v_actor
                AND d.is_active = TRUE
                AND d.effect = 'DENY'
                AND d.override_type = 'OFFICE'
                AND d.target_key = p.home_office_code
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
                    OR (r.default_scope = 'SUBTREE'      AND p.home_org_path <@ ou.org_path)
                    OR (r.default_scope = 'EXACT_OFFICE' AND p.home_org_path =  ou.org_path)
                )
          )
    ) INTO v_visible;

    IF NOT v_visible THEN
        RETURN FALSE;
    END IF;

    SELECT mother_maiden_salted INTO v_hash
    FROM party.party_pii_vault
    WHERE party_id = p_party_id;

    IF v_hash IS NOT NULL THEN
        v_match := (extensions.crypt(upper(trim(p_candidate)), v_hash) = v_hash);
    END IF;

    INSERT INTO party.party_pii_access_audit (actor_uid, active_role, target_party, action_type, match_result)
    VALUES (v_actor, v_role, p_party_id, 'VERIFY_MOTHER_MAIDEN_NAME', v_match);

    RETURN v_match;
END;
$$;

REVOKE ALL ON FUNCTION party.verify_party_mother_maiden_name(UUID, TEXT) FROM PUBLIC, anon, dba_maint_group;
GRANT EXECUTE ON FUNCTION party.verify_party_mother_maiden_name(UUID, TEXT) TO app_core_runtime, service_role, postgres;

-- ----------------------------------------------------------------------------
-- 3. `party.party_corporate_profiles` (Replaces `m_client_non_person` + BSS SupplierProfile + BO)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS party.party_corporate_profiles (
    party_id                     UUID PRIMARY KEY REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    legal_form                   TEXT NOT NULL, -- e.g., PT, CV, Koperasi, Yayasan, Sdn Bhd, CJSC
    incorporation_no             TEXT NOT NULL, -- Akta / NIB / CR Number
    incorporation_valid_until    DATE,
    business_line_code           TEXT,          -- KBLI / MSIC / ISIC
    beneficial_owners_json       JSONB NOT NULL DEFAULT '[]'::JSONB, -- POJK 8/2023 BO registry
    supplier_verification_status TEXT NOT NULL DEFAULT 'UNVERIFIED' CHECK (supplier_verification_status IN (
                                     'UNVERIFIED', 'VERIFIED', 'SUSPENDED', 'BLACKLISTED'
                                 )),
    supplier_trade_license_ref   TEXT,
    supplier_settlement_bank_ref TEXT,
    supplier_allowed_categories  TEXT[] NOT NULL DEFAULT '{}'::TEXT[],
    supplier_verified_by_uid     UUID REFERENCES security_iam.app_users(user_id) ON DELETE RESTRICT,
    supplier_verified_at         TIMESTAMPTZ,
    remarks                      TEXT,
    updated_at                   TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE party.party_corporate_profiles IS
    'ملف الشركات والموردين والمؤسسات (بديل m_client_non_person + BSS SupplierProfile): يشمل رقم التأسيس، فئات السلع المسموحة للمورد، وبيانات المستفيد الحقيقي (Beneficial Owner / POJK 8/2023).';

CREATE OR REPLACE FUNCTION party.fn_guard_corporate_profile_kind()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = party, pg_catalog
AS $$
DECLARE
    v_kind TEXT;
BEGIN
    SELECT party_kind INTO v_kind FROM party.parties WHERE party_id = NEW.party_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'PARTY_NOT_FOUND: party_id % does not exist.', NEW.party_id;
    END IF;
    IF v_kind = 'INDIVIDUAL' THEN
        RAISE EXCEPTION 'CORPORATE_PROFILE_INVALID_KIND: party_id % is INDIVIDUAL and cannot hold a corporate profile.', NEW.party_id;
    END IF;
    NEW.updated_at := clock_timestamp();
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_party_corporate_kind ON party.party_corporate_profiles;
CREATE TRIGGER trg_party_corporate_kind
    BEFORE INSERT OR UPDATE ON party.party_corporate_profiles
    FOR EACH ROW EXECUTE FUNCTION party.fn_guard_corporate_profile_kind();

-- ----------------------------------------------------------------------------
-- 4. `party.party_identifiers` (Replaces `m_client_identifier`)
--    Multi-jurisdiction IDs, masked display + SHA-256 unique active dedup!
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS party.party_identifiers (
    identifier_id      UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    party_id           UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    jurisdiction_code  TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    doc_type           TEXT NOT NULL CHECK (doc_type IN (
                           'ID_NIK_KTP', 'ID_NPWP', 'ID_NIB', 'MY_MYKAD',
                           'SA_NATIONAL_ID', 'SA_IQAMA', 'BH_CPR',
                           'PASSPORT', 'DRIVING_LICENSE', 'DEED_AKTA'
                       )),
    doc_number_masked  TEXT NOT NULL,
    doc_number_sha256  CHAR(64) NOT NULL CHECK (doc_number_sha256 ~ '^[0-9a-f]{64}$'),
    document_id        UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    issued_on          DATE,
    expires_on         DATE,
    status             TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'EXPIRED', 'REVOKED', 'SUPERSEDED')),
    created_at         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_id_expiry_after_issue CHECK (expires_on IS NULL OR issued_on IS NULL OR expires_on >= issued_on)
);

COMMENT ON TABLE party.party_identifiers IS
    'مستندات هوية العميل متعددة الدول (بديل m_client_identifier): تخزّن النسخة المقنّعة وبصمة SHA-256 الفريدة لمنع فتح حسابَين بنفس NIK/Passport نشط، وترتبط بفهرس WORM doc_registry.';

CREATE UNIQUE INDEX IF NOT EXISTS uq_party_active_identifier
    ON party.party_identifiers (jurisdiction_code, doc_type, doc_number_sha256)
    WHERE status = 'ACTIVE';

-- ----------------------------------------------------------------------------
-- 5. `party.party_addresses` (Replaces `m_client_address`)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS party.party_addresses (
    address_id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    party_id           UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    address_type       TEXT NOT NULL CHECK (address_type IN (
                           'LEGAL_KTP', 'RESIDENTIAL_DOMISILI', 'OFFICE_BUSINESS',
                           'CORRESPONDENCE', 'REGISTERED_HQ'
                       )),
    jurisdiction_code  TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    street_line_1      TEXT NOT NULL,
    street_line_2      TEXT,
    kelurahan_desa     TEXT,
    kecamatan          TEXT,
    city_kabupaten     TEXT NOT NULL,
    province_state     TEXT NOT NULL,
    postal_code        TEXT,
    is_primary         BOOLEAN NOT NULL DEFAULT FALSE,
    is_active          BOOLEAN NOT NULL DEFAULT TRUE,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE party.party_addresses IS
    'عناوين العميل (بديل m_client_address) مع دعم العنوان القانوني والفعلي (KTP / Domisili) وقيد فريد لعنوان أساسي واحد نشط لكل نوع.';

CREATE UNIQUE INDEX IF NOT EXISTS uq_party_primary_address
    ON party.party_addresses (party_id, address_type)
    WHERE is_primary = TRUE AND is_active = TRUE;

-- ----------------------------------------------------------------------------
-- 6. `party.party_office_transfers` (Replaces `m_client_transfer_details`)
--    4-Eyes transfer + anti-self-dealing + auto-updates `parties.home_office_code`!
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS party.party_office_transfers (
    transfer_id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    party_id                UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    from_office_code        TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    to_office_code          TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    proposed_transfer_date  DATE NOT NULL,
    status                  TEXT NOT NULL DEFAULT 'PROPOSED' CHECK (status IN (
                                'PROPOSED', 'APPROVED_COMPLETED', 'REJECTED', 'CANCELLED'
                            )),
    approval_ticket_id      UUID REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    maker_staff_id          UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    checker_staff_id        UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    reason_note             TEXT NOT NULL,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    completed_at            TIMESTAMPTZ,
    CONSTRAINT chk_transfer_distinct_offices CHECK (from_office_code <> to_office_code),
    CONSTRAINT chk_transfer_maker_checker CHECK (checker_staff_id IS NULL OR checker_staff_id <> maker_staff_id),
    CONSTRAINT chk_transfer_approved_needs_checker CHECK (
        status <> 'APPROVED_COMPLETED' OR checker_staff_id IS NOT NULL
    )
);

COMMENT ON TABLE party.party_office_transfers IS
    'طلبات نقل العميل بين الفروع (بديل m_client_transfer_details): تفرض Maker-Checker وتمنع التعامل الذاتي (own_and_related_cif_ids) وتحدّث فرع العميل ومسار ltree تلقائياً عند الاعتماد.';

DROP TRIGGER IF EXISTS trg_party_transfers_no_delete ON party.party_office_transfers;
CREATE TRIGGER trg_party_transfers_no_delete
    BEFORE DELETE ON party.party_office_transfers
    FOR EACH ROW EXECUTE FUNCTION party.fn_block_audit_erasure();

CREATE OR REPLACE FUNCTION party.fn_guard_party_office_transfer()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = party, security_iam, pg_catalog
AS $$
DECLARE
    v_current_office TEXT;
BEGIN
    -- Anti-self-dealing: block employee from proposing/approving transfer of own or related CIF!
    IF EXISTS (
        SELECT 1 FROM security_iam.staff s
        WHERE s.staff_id = NEW.maker_staff_id
          AND NEW.party_id = ANY(s.own_and_related_cif_ids)
    ) OR (
        NEW.checker_staff_id IS NOT NULL AND EXISTS (
            SELECT 1 FROM security_iam.staff s
            WHERE s.staff_id = NEW.checker_staff_id
              AND NEW.party_id = ANY(s.own_and_related_cif_ids)
        )
    ) THEN
        RAISE EXCEPTION 'SELF_DEALING_CIF_BLOCKED: staff cannot make or approve transfer on own/related CIF %.', NEW.party_id;
    END IF;

    IF TG_OP = 'INSERT' THEN
        SELECT home_office_code INTO v_current_office FROM party.parties WHERE party_id = NEW.party_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'PARTY_NOT_FOUND: party_id % does not exist.', NEW.party_id;
        END IF;
        IF v_current_office <> NEW.from_office_code THEN
            RAISE EXCEPTION 'TRANSFER_ORIGIN_MISMATCH: party % currently belongs to %, not %.',
                NEW.party_id, v_current_office, NEW.from_office_code;
        END IF;
    ELSIF TG_OP = 'UPDATE' THEN
        IF OLD.status IN ('APPROVED_COMPLETED', 'REJECTED', 'CANCELLED') THEN
            RAISE EXCEPTION 'TERMINAL_TRANSFER_IMMUTABLE: transfer % is already %.', OLD.transfer_id, OLD.status;
        END IF;
        IF NEW.status = 'APPROVED_COMPLETED' AND OLD.status = 'PROPOSED' THEN
            NEW.completed_at := COALESCE(NEW.completed_at, clock_timestamp());
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_party_transfers_guard ON party.party_office_transfers;
CREATE TRIGGER trg_party_transfers_guard
    BEFORE INSERT OR UPDATE ON party.party_office_transfers
    FOR EACH ROW EXECUTE FUNCTION party.fn_guard_party_office_transfer();

CREATE OR REPLACE FUNCTION party.fn_apply_party_office_transfer()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = party, pg_catalog
AS $$
BEGIN
    IF NEW.status = 'APPROVED_COMPLETED' AND (TG_OP = 'INSERT' OR OLD.status = 'PROPOSED') THEN
        UPDATE party.parties
        SET home_office_code    = NEW.to_office_code,
            office_joining_date = NEW.proposed_transfer_date
        WHERE party_id = NEW.party_id;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_party_transfers_apply ON party.party_office_transfers;
CREATE TRIGGER trg_party_transfers_apply
    AFTER INSERT OR UPDATE OF status ON party.party_office_transfers
    FOR EACH ROW EXECUTE FUNCTION party.fn_apply_party_office_transfer();

-- ----------------------------------------------------------------------------
-- 7. PARTY-LEVEL FEES (`m_client_charge`, `m_client_transaction`, `m_client_charge_paid_by`)
--    Enforces Fatwa 123/2018 (`TAZIR_CHARITY -> '262100'`) & INSOLVENT Ta'zir Ban!
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS party.party_fee_charges (
    charge_id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    party_id            UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    office_code         TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    currency_code       TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    charge_sharia_kind  TEXT NOT NULL CHECK (charge_sharia_kind IN ('UJRAH_SERVICE', 'TAZIR_CHARITY')),
    target_gl_code      TEXT NOT NULL, -- Logical GL pointer (zero FK to accounting!)
    amount_minor        BIGINT NOT NULL CHECK (amount_minor > 0),
    amount_paid_minor   BIGINT NOT NULL DEFAULT 0 CHECK (amount_paid_minor >= 0),
    amount_waived_minor BIGINT NOT NULL DEFAULT 0 CHECK (amount_waived_minor >= 0),
    due_date            DATE NOT NULL,
    status              TEXT NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING', 'PARTIALLY_PAID', 'PAID', 'WAIVED', 'CANCELLED')),
    maker_staff_id      UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    waived_by_staff_id  UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    approval_ticket_id  UUID REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    description         TEXT,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_party_charge_tazir_gl CHECK (
        charge_sharia_kind <> 'TAZIR_CHARITY' OR target_gl_code = '262100'
    ),
    CONSTRAINT chk_party_charge_paid_le_amt CHECK (
        (amount_paid_minor + amount_waived_minor) <= amount_minor
    ),
    CONSTRAINT chk_party_charge_waiver_4eyes CHECK (
        waived_by_staff_id IS NULL OR waived_by_staff_id <> maker_staff_id
    )
);

COMMENT ON TABLE party.party_fee_charges IS
    'رسوم مستوى العميل (بديل m_client_charge): تفصل أجرة الخدمة (UJRAH_SERVICE) عن غرامة التأخر الخيرية (TAZIR_CHARITY -> 262100 فقط بموجب Fatwa 123/2018)، وتحظر فرض الغرامة على العميل المُعسر.';

DROP TRIGGER IF EXISTS trg_party_fee_charges_no_delete ON party.party_fee_charges;
CREATE TRIGGER trg_party_fee_charges_no_delete
    BEFORE DELETE ON party.party_fee_charges
    FOR EACH ROW EXECUTE FUNCTION party.fn_block_audit_erasure();

CREATE OR REPLACE FUNCTION party.fn_guard_party_fee_charge()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = party, security_iam, pg_catalog
AS $$
DECLARE
    v_solvency TEXT;
BEGIN
    SELECT solvency_status INTO v_solvency FROM party.parties WHERE party_id = NEW.party_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'PARTY_NOT_FOUND: party_id % does not exist.', NEW.party_id;
    END IF;

    IF NEW.charge_sharia_kind = 'TAZIR_CHARITY' AND v_solvency = 'INSOLVENT_DISTRESSED' THEN
        RAISE EXCEPTION 'SHARIA_INSOLVENT_TAZIR_FORBIDDEN: cannot levy Ta''zir penalty on INSOLVENT_DISTRESSED party %.', NEW.party_id;
    END IF;

    IF EXISTS (
        SELECT 1 FROM security_iam.staff s
        WHERE s.staff_id = NEW.maker_staff_id
          AND NEW.party_id = ANY(s.own_and_related_cif_ids)
    ) OR (
        NEW.waived_by_staff_id IS NOT NULL AND EXISTS (
            SELECT 1 FROM security_iam.staff s
            WHERE s.staff_id = NEW.waived_by_staff_id
              AND NEW.party_id = ANY(s.own_and_related_cif_ids)
        )
    ) THEN
        RAISE EXCEPTION 'SELF_DEALING_CIF_BLOCKED: staff cannot create or waive fee charge on own/related CIF %.', NEW.party_id;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_party_fee_charges_guard ON party.party_fee_charges;
CREATE TRIGGER trg_party_fee_charges_guard
    BEFORE INSERT OR UPDATE ON party.party_fee_charges
    FOR EACH ROW EXECUTE FUNCTION party.fn_guard_party_fee_charge();

CREATE TABLE IF NOT EXISTS party.party_fee_transactions (
    txn_id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    party_id              UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    office_code           TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    currency_code         TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    txn_type              TEXT NOT NULL CHECK (txn_type IN ('PAY_CHARGE', 'WAIVE_CHARGE', 'REVERSAL')),
    amount_minor          BIGINT NOT NULL CHECK (amount_minor > 0),
    business_date         DATE NOT NULL,
    idempotency_key       TEXT NOT NULL UNIQUE CHECK (char_length(idempotency_key) BETWEEN 1 AND 255),
    reverses_txn_id       UUID REFERENCES party.party_fee_transactions(txn_id) ON DELETE RESTRICT,
    gl_batch_ref_id       BIGINT, -- Logical GL pointer (zero FK to accounting!)
    recorded_by_staff_id  UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    note                  TEXT,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_party_txn_reversal_ref CHECK (txn_type <> 'REVERSAL' OR reverses_txn_id IS NOT NULL)
);

COMMENT ON TABLE party.party_fee_transactions IS
    'حركات رسوم العميل (بديل m_client_transaction): إلحاق فقط (Append-Only)، والإلغاء يتم بحركة REVERSAL مرتبطة بالأصل.';

DROP TRIGGER IF EXISTS trg_party_fee_txns_immutable ON party.party_fee_transactions;
CREATE TRIGGER trg_party_fee_txns_immutable
    BEFORE UPDATE OR DELETE ON party.party_fee_transactions
    FOR EACH ROW EXECUTE FUNCTION party.fn_block_audit_erasure();

CREATE TABLE IF NOT EXISTS party.party_charge_settlements (
    settlement_id  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    txn_id         UUID NOT NULL REFERENCES party.party_fee_transactions(txn_id) ON DELETE RESTRICT,
    charge_id      UUID NOT NULL REFERENCES party.party_fee_charges(charge_id) ON DELETE RESTRICT,
    amount_minor   BIGINT NOT NULL CHECK (amount_minor > 0),
    created_at     TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE party.party_charge_settlements IS
    'توزيع كل حركة سداد أو إعفاء على رسم العميل المحدد (بديل m_client_charge_paid_by) — إلحاق فقط.';

DROP TRIGGER IF EXISTS trg_party_charge_settlements_immutable ON party.party_charge_settlements;
CREATE TRIGGER trg_party_charge_settlements_immutable
    BEFORE UPDATE OR DELETE ON party.party_charge_settlements
    FOR EACH ROW EXECUTE FUNCTION party.fn_block_audit_erasure();

-- ----------------------------------------------------------------------------
-- 8. ENABLE + FORCE RLS + OFFICE-SCOPED INITPLAN POLICIES
-- ----------------------------------------------------------------------------
DO $$
DECLARE
    t TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY[
        'parties',
        'party_pii_vault',
        'party_pii_access_audit',
        'party_corporate_profiles',
        'party_identifiers',
        'party_addresses',
        'party_office_transfers',
        'party_fee_charges',
        'party_fee_transactions',
        'party_charge_settlements'
    ] LOOP
        EXECUTE format('ALTER TABLE party.%I ENABLE ROW LEVEL SECURITY;', t);
        EXECUTE format('ALTER TABLE party.%I FORCE ROW LEVEL SECURITY;', t);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON party.%I;', t);
        EXECUTE format(
            'CREATE POLICY backend_full_access ON party.%I FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);',
            t
        );
    END LOOP;
END;
$$;

-- Runtime read grants on non-vault tables ONLY (party_pii_vault stays 100% revoked!)
GRANT SELECT ON
    party.parties,
    party.party_corporate_profiles,
    party.party_identifiers,
    party.party_addresses,
    party.party_office_transfers,
    party.party_fee_charges,
    party.party_fee_transactions,
    party.party_charge_settlements
TO app_core_runtime;

REVOKE ALL ON party.party_pii_vault FROM PUBLIC, anon, authenticated, app_core_runtime, dba_maint_group;

-- RLS on `party.parties`
DROP POLICY IF EXISTS r_party_actor_active ON party.parties;
CREATE POLICY r_party_actor_active ON party.parties
AS RESTRICTIVE FOR ALL TO app_core_runtime
USING ((SELECT security_iam.fn_current_actor_is_active()));

DROP POLICY IF EXISTS r_party_explicit_deny_office ON party.parties;
CREATE POLICY r_party_explicit_deny_office ON party.parties
AS RESTRICTIVE FOR ALL TO app_core_runtime
USING (
    NOT EXISTS (
        SELECT 1
        FROM security_iam.user_permission_overrides d
        WHERE d.user_id = (SELECT security_iam.current_actor_id())
          AND d.is_active = TRUE
          AND d.effect = 'DENY'
          AND d.override_type = 'OFFICE'
          AND d.target_key = party.parties.home_office_code
          AND now() <@ d.valid_period
    )
);

DROP POLICY IF EXISTS p_party_office_scope ON party.parties;
CREATE POLICY p_party_office_scope ON party.parties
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
              OR (r.default_scope = 'SUBTREE'      AND party.parties.home_org_path <@ ou.org_path)
              OR (r.default_scope = 'EXACT_OFFICE' AND party.parties.home_org_path =  ou.org_path)
          )
    )
);

-- RLS on child tables keyed by `party_id` (inherits exact party visibility via RLS!)
DO $$
DECLARE
    t TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY[
        'party_corporate_profiles',
        'party_identifiers',
        'party_addresses',
        'party_office_transfers',
        'party_fee_charges',
        'party_fee_transactions'
    ] LOOP
        EXECUTE format('DROP POLICY IF EXISTS r_child_actor_active ON party.%I;', t);
        EXECUTE format(
            'CREATE POLICY r_child_actor_active ON party.%I AS RESTRICTIVE FOR ALL TO app_core_runtime USING ((SELECT security_iam.fn_current_actor_is_active()));',
            t
        );
        EXECUTE format('DROP POLICY IF EXISTS p_child_party_scope ON party.%I;', t);
        EXECUTE format(
            'CREATE POLICY p_child_party_scope ON party.%I AS PERMISSIVE FOR SELECT TO app_core_runtime USING (EXISTS (SELECT 1 FROM party.parties p WHERE p.party_id = party.%I.party_id));',
            t, t
        );
    END LOOP;
END;
$$;

DROP POLICY IF EXISTS r_settlement_actor_active ON party.party_charge_settlements;
CREATE POLICY r_settlement_actor_active ON party.party_charge_settlements
AS RESTRICTIVE FOR ALL TO app_core_runtime
USING ((SELECT security_iam.fn_current_actor_is_active()));

DROP POLICY IF EXISTS p_settlement_party_scope ON party.party_charge_settlements;
CREATE POLICY p_settlement_party_scope ON party.party_charge_settlements
AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (SELECT 1 FROM party.party_fee_charges c WHERE c.charge_id = party.party_charge_settlements.charge_id));

COMMIT;
