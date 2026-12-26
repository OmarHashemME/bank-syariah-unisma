-- ============================================================================
-- SLICE 004: T0 `ref_data` + `accounting` AUDIT PATCHES + T1.2 `security_iam`
--            + T1.3 `platform_ops` + T1.4 `doc_registry` (PostgreSQL 17.12)
--
-- Jointly audited & approved by Gemini Neon (XHigh) + Gemini Carbon (High)
-- Source Decisions: docs/FINERACT_TO_SUPABASE_DECISIONS.md (Unit 02: 84/84)
--
-- Strict Acyclic DAG Order (ZERO circular foreign keys):
--   T0   : ref_data          (0 outgoing FKs)
--   T1.1 : accounting        (FK -> ref_data ONLY)
--   T1.2 : security_iam      (FK -> ref_data ONLY)
--   T1.3 : platform_ops      (FK -> ref_data, security_iam)
--   T1.4 : doc_registry      (FK -> ref_data, security_iam, platform_ops)
--   T5   : reporting         (read-only star-schema sync via explicit function)
--
-- Non-Negotiable Engineering Laws:
--   - 100% standard open-source PostgreSQL 17 SQL (no vendor lock-in).
--   - ZERO FLOAT for money (strict BIGINT minor units or integer bps).
--   - Every DATERANGE/TSTZRANGE enforces CHECK (NOT isempty(...)).
--   - Every function qualifies `extensions.*` and sets explicit `search_path`.
--   - ENABLE + FORCE ROW LEVEL SECURITY on EVERY table; InitPlan `(SELECT ...)`.
--   - Managed Supabase safe: `GRANT pg_maintain` guarded against non-superuser.
-- ============================================================================

BEGIN;

CREATE EXTENSION IF NOT EXISTS ltree WITH SCHEMA extensions;
CREATE EXTENSION IF NOT EXISTS btree_gist WITH SCHEMA extensions;
CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;

-- ----------------------------------------------------------------------------
-- 0. POSTGRESQL 17 CAPABILITY ROLES (Managed-Supabase Safe & Portable)
-- ----------------------------------------------------------------------------
DO $$
DECLARE
    r TEXT;
BEGIN
    FOREACH r IN ARRAY ARRAY[
        'app_core_runtime',
        'dba_maint_group',
        'iam_sec_admin',
        'breakglass_tier0'
    ] LOOP
        IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
            EXECUTE format(
                'CREATE ROLE %I NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOBYPASSRLS;',
                r
            );
        END IF;
    END LOOP;

    -- Guarded timeout defaults (standard PG 17 `transaction_timeout`)
    BEGIN
        EXECUTE 'ALTER ROLE app_core_runtime SET transaction_timeout = ''30s'';';
        EXECUTE 'ALTER ROLE breakglass_tier0 SET transaction_timeout = ''120s'';';
    EXCEPTION WHEN insufficient_privilege OR undefined_object THEN
        RAISE NOTICE 'MANAGED_PG_GUARD: transaction_timeout skipped on current role privilege.';
    END;

    -- Let authenticated & current migration user explicitly SET LOCAL ROLE app_core_runtime
    -- (PG 17 INHERIT FALSE, SET TRUE prevents ambient privilege escalation!)
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'authenticated') THEN
        EXECUTE 'GRANT app_core_runtime TO authenticated WITH INHERIT FALSE, SET TRUE;';
    END IF;
    EXECUTE format('GRANT app_core_runtime TO %I WITH INHERIT FALSE, SET TRUE;', current_user);

    -- Grant pg_monitor to dba_maint_group (available on Supabase)
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'pg_monitor') THEN
        BEGIN
            EXECUTE 'GRANT pg_monitor TO dba_maint_group;';
        EXCEPTION WHEN insufficient_privilege THEN
            RAISE NOTICE 'MANAGED_PG_GUARD: pg_monitor grant skipped.';
        END;
    END IF;

    -- Grant PG 17 pg_maintain conditionally (works automatically on sovereign self-hosted PG 17)
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'pg_maintain') THEN
        BEGIN
            EXECUTE 'GRANT pg_maintain TO dba_maint_group;';
        EXCEPTION WHEN insufficient_privilege THEN
            RAISE NOTICE 'MANAGED_PG_GUARD: pg_maintain requires superuser/sovereign PG17; skipped cleanly.';
        END;
    END IF;
END;
$$;

-- Hard revoke anon from all 17 banking schemas & grant USAGE to runtime/backend roles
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
        EXECUTE format('REVOKE ALL ON SCHEMA %I FROM anon, PUBLIC;', s);
        EXECUTE format('REVOKE ALL ON SCHEMA %I FROM dba_maint_group;', s);
    END LOOP;

    FOREACH s IN ARRAY ARRAY['ref_data', 'accounting', 'security_iam', 'platform_ops', 'doc_registry', 'reporting', 'extensions'] LOOP
        EXECUTE format('GRANT USAGE ON SCHEMA %I TO app_core_runtime, postgres, service_role;', s);
    END LOOP;
END;
$$;

-- ============================================================================
-- 1. TIER T0: `ref_data` — MULTI-JURISDICTION ENTERPRISE REFERENCE (0 OUT FKs)
-- ============================================================================

-- 1.1 Jurisdictions (replaces Fineract `timezones` & anchors internationalization)
CREATE TABLE IF NOT EXISTS ref_data.jurisdictions (
    jurisdiction_code          TEXT PRIMARY KEY CHECK (jurisdiction_code ~ '^[A-Z]{2,6}$'),
    country_name_en            TEXT NOT NULL,
    country_name_ar            TEXT NOT NULL,
    country_name_id            TEXT NOT NULL,
    default_currency_code      TEXT NOT NULL CHECK (char_length(default_currency_code) BETWEEN 3 AND 10),
    default_timezone           TEXT NOT NULL,
    accounting_framework       TEXT NOT NULL,
    regulator_code             TEXT NOT NULL,
    min_shariah_board_members  SMALLINT NOT NULL CHECK (min_shariah_board_members >= 3),
    max_shariah_board_ratio_pct SMALLINT CHECK (max_shariah_board_ratio_pct IS NULL OR max_shariah_board_ratio_pct BETWEEN 1 AND 100),
    per_irr_allowed            BOOLEAN NOT NULL DEFAULT FALSE,
    data_residency_required    BOOLEAN NOT NULL DEFAULT TRUE,
    is_active                  BOOLEAN NOT NULL DEFAULT TRUE,
    created_at                 TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

CREATE OR REPLACE FUNCTION ref_data.fn_validate_iana_timezone()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ref_data, pg_catalog
AS $$
DECLARE
    v_tz TEXT;
BEGIN
    IF TG_TABLE_NAME = 'jurisdictions' THEN
        v_tz := NEW.default_timezone;
    ELSIF TG_TABLE_NAME = 'business_dates' THEN
        v_tz := NEW.timezone_iana;
    END IF;

    IF v_tz IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM pg_catalog.pg_timezone_names WHERE name = v_tz
    ) THEN
        RAISE EXCEPTION 'INVALID_TIMEZONE: "%" is not a valid IANA timezone in pg_timezone_names.', v_tz;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_jurisdictions_validate_tz ON ref_data.jurisdictions;
CREATE TRIGGER trg_jurisdictions_validate_tz
    BEFORE INSERT OR UPDATE ON ref_data.jurisdictions
    FOR EACH ROW EXECUTE FUNCTION ref_data.fn_validate_iana_timezone();

INSERT INTO ref_data.jurisdictions (
    jurisdiction_code, country_name_en, country_name_ar, country_name_id,
    default_currency_code, default_timezone, accounting_framework, regulator_code,
    min_shariah_board_members, max_shariah_board_ratio_pct, per_irr_allowed, data_residency_required
) VALUES
    ('ID', 'Indonesia',    'إندونيسيا', 'Indonesia',    'IDR', 'Asia/Jakarta',       'ID_PSAK401_2027', 'OJK',  3, 50,   TRUE,  TRUE),
    ('MY', 'Malaysia',     'ماليزيا',   'Malaysia',     'MYR', 'Asia/Kuala_Lumpur',  'MY_BNM_MFRS',     'BNM',  5, NULL, FALSE, FALSE),
    ('SA', 'Saudi Arabia', 'السعودية',  'Arab Saudi',   'SAR', 'Asia/Riyadh',        'SA_SAMA_IFRS',    'SAMA', 3, NULL, FALSE, TRUE),
    ('BH', 'Bahrain',      'البحرين',   'Bahrain',      'BHD', 'Asia/Bahrain',       'AAOIFI_FAS1R',    'CBB',  3, NULL, TRUE,  FALSE)
ON CONFLICT (jurisdiction_code) DO UPDATE SET
    default_timezone = EXCLUDED.default_timezone,
    accounting_framework = EXCLUDED.accounting_framework,
    regulator_code = EXCLUDED.regulator_code,
    min_shariah_board_members = EXCLUDED.min_shariah_board_members,
    max_shariah_board_ratio_pct = EXCLUDED.max_shariah_board_ratio_pct,
    per_irr_allowed = EXCLUDED.per_irr_allowed;

-- 1.2 Currencies (merges Fineract `m_currency` + `m_organisation_currency`; supports GOLD_G & BHD)
CREATE TABLE IF NOT EXISTS ref_data.currencies (
    currency_code        TEXT PRIMARY KEY CHECK (char_length(currency_code) BETWEEN 3 AND 10 AND currency_code = upper(currency_code)),
    currency_name        TEXT NOT NULL,
    symbol               TEXT NOT NULL,
    minor_unit_exponent  SMALLINT NOT NULL CHECK (minor_unit_exponent BETWEEN 0 AND 8),
    currency_kind        TEXT NOT NULL DEFAULT 'FIAT' CHECK (currency_kind IN ('FIAT', 'BULLION_GRAM')),
    is_enabled           BOOLEAN NOT NULL DEFAULT TRUE,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

INSERT INTO ref_data.currencies (currency_code, currency_name, symbol, minor_unit_exponent, currency_kind, is_enabled)
VALUES
    ('IDR',    'Indonesian Rupiah', 'Rp',  2, 'FIAT',         TRUE),
    ('MYR',    'Malaysian Ringgit', 'RM',  2, 'FIAT',         TRUE),
    ('SAR',    'Saudi Riyal',       'SAR', 2, 'FIAT',         TRUE),
    ('BHD',    'Bahraini Dinar',    'BD',  3, 'FIAT',         TRUE),
    ('USD',    'US Dollar',         '$',   2, 'FIAT',         TRUE),
    ('SGD',    'Singapore Dollar',  'S$',  2, 'FIAT',         TRUE),
    ('GOLD_G', 'Fine Gold (>=99.9% Au Gram)', 'g Au', 6, 'BULLION_GRAM', TRUE)
ON CONFLICT (currency_code) DO UPDATE SET
    minor_unit_exponent = EXCLUDED.minor_unit_exponent,
    currency_kind = EXCLUDED.currency_kind;

-- 1.3 Legal Entities (replaces Fineract `tenants` / `tenant_server_connections` metadata ONLY — zero JDBC creds!)
CREATE TABLE IF NOT EXISTS ref_data.legal_entities (
    entity_code           TEXT PRIMARY KEY,
    jurisdiction_code     TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    legal_name            TEXT NOT NULL,
    license_type          TEXT NOT NULL CHECK (license_type IN ('BUS_ISLAMIC_COMMERCIAL', 'IB_WINDOW', 'SOVEREIGN_SUBSIDIARY', 'SIMULATOR_ENTITY')),
    regulator_license_no  TEXT,
    base_currency_code    TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    is_active             BOOLEAN NOT NULL DEFAULT TRUE,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

INSERT INTO ref_data.legal_entities (entity_code, jurisdiction_code, legal_name, license_type, regulator_license_no, base_currency_code)
VALUES
    ('BSS-ID-01', 'ID', 'PT Bank Syariah Simulator Indonesia (UNISMA Malang Edition)', 'BUS_ISLAMIC_COMMERCIAL', 'OJK-SIM-ID-001', 'IDR'),
    ('BSS-MY-01', 'MY', 'Bank Syariah Simulator Malaysia Berhad (Extension)',          'SOVEREIGN_SUBSIDIARY',   'BNM-SIM-MY-001', 'MYR'),
    ('BSS-SA-01', 'SA', 'Bank Syariah Simulator Saudi Arabia CJSC (Extension)',        'SOVEREIGN_SUBSIDIARY',   'SAMA-SIM-SA-001','SAR'),
    ('BSS-BH-01', 'BH', 'Bank Syariah Simulator Bahrain B.S.C. (Extension)',           'SOVEREIGN_SUBSIDIARY',   'CBB-SIM-BH-001', 'BHD')
ON CONFLICT (entity_code) DO NOTHING;

-- 1.4 Offices / Branch Hierarchy (`ltree` auto-computed, BSI Malang Raya authentic tree + Bullion Unit)
CREATE TABLE IF NOT EXISTS ref_data.offices (
    office_id           UUID NOT NULL UNIQUE DEFAULT gen_random_uuid(),
    office_code         TEXT PRIMARY KEY CHECK (office_code ~ '^[A-Z0-9][A-Z0-9_-]*$'),
    legal_entity_code   TEXT NOT NULL REFERENCES ref_data.legal_entities(entity_code) ON DELETE RESTRICT,
    jurisdiction_code   TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    parent_office_code  TEXT REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    office_name         TEXT NOT NULL,
    office_tier         TEXT NOT NULL CHECK (office_tier IN ('HO', 'REGIONAL', 'AREA', 'BRANCH_KC', 'SUB_BRANCH_KCP', 'OUTLET', 'SPECIAL_UNIT')),
    org_path            extensions.ltree NOT NULL UNIQUE,
    is_bullion_unit     BOOLEAN NOT NULL DEFAULT FALSE,
    address             TEXT,
    city                TEXT,
    opened_on           DATE NOT NULL DEFAULT DATE '2020-01-01',
    is_active           BOOLEAN NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_office_no_self_parent CHECK (parent_office_code IS NULL OR parent_office_code <> office_code)
);

CREATE INDEX IF NOT EXISTS idx_ref_offices_path_gist ON ref_data.offices USING GIST (org_path);
CREATE INDEX IF NOT EXISTS idx_ref_offices_parent ON ref_data.offices (parent_office_code);

CREATE OR REPLACE FUNCTION ref_data.fn_compute_office_org_path()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_label       TEXT;
    v_parent_path extensions.ltree;
BEGIN
    v_label := replace(NEW.office_code, '-', '_');
    IF NEW.parent_office_code IS NULL THEN
        NEW.org_path := v_label::extensions.ltree;
    ELSE
        SELECT org_path INTO v_parent_path
        FROM ref_data.offices
        WHERE office_code = NEW.parent_office_code;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'OFFICE_PARENT_NOT_FOUND: parent % does not exist.', NEW.parent_office_code;
        END IF;
        NEW.org_path := v_parent_path || v_label::extensions.ltree;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_offices_compute_path ON ref_data.offices;
CREATE TRIGGER trg_offices_compute_path
    BEFORE INSERT OR UPDATE OF office_code, parent_office_code ON ref_data.offices
    FOR EACH ROW EXECUTE FUNCTION ref_data.fn_compute_office_org_path();

-- Seed authentic 5-tier BSI Malang Raya hierarchy (reconciled around KC-MLG-SUPRAPTO!)
-- Preserves HO-00, KCP-MLG-SOETTA, KCP-MLG-PASAR-BESAR, KCP-MLG-DINOYO for verify backwards compat.
INSERT INTO ref_data.offices (
    office_code, legal_entity_code, jurisdiction_code, parent_office_code,
    office_name, office_tier, is_bullion_unit, address, city
) VALUES
    ('HO-00',               'BSS-ID-01', 'ID', NULL,              'Kantor Pusat Jakarta',                              'HO',             FALSE, 'Jl. Gatot Subroto, Jakarta Selatan', 'Jakarta'),
    ('HO-BULLION-01',       'BSS-ID-01', 'ID', 'HO-00',           'Satuan Kerja Khusus Bulion (Bank Emas POJK 17/2024)','SPECIAL_UNIT',  TRUE,  'Jakarta HQ — Ring-Fenced Bullion Unit', 'Jakarta'),
    ('RO-VIII-SBY',         'BSS-ID-01', 'ID', 'HO-00',           'Regional Office VIII Surabaya',                     'REGIONAL',       FALSE, 'Surabaya, Jawa Timur', 'Surabaya'),
    ('AREA-MLG',            'BSS-ID-01', 'ID', 'RO-VIII-SBY',     'Area Malang',                                       'AREA',           FALSE, 'Malang Raya, Jawa Timur', 'Malang'),
    ('KC-MLG-SUPRAPTO',     'BSS-ID-01', 'ID', 'AREA-MLG',        'BSI KC Malang Suprapto (Main Branch)',              'BRANCH_KC',      FALSE, 'Jl. Jaksa Agung Suprapto No. 48, Klojen', 'Malang'),
    ('KCP-MLG-SOETTA',      'BSS-ID-01', 'ID', 'KC-MLG-SUPRAPTO', 'BSI KCP Malang Soekarno-Hatta (Soetta)',            'SUB_BRANCH_KCP', FALSE, 'Ruko Taman Niaga Kav. 12, 15-17, Jl. Soekarno Hatta', 'Malang'),
    ('KCP-MLG-SUTOYO',      'BSS-ID-01', 'ID', 'KC-MLG-SUPRAPTO', 'BSI KCP Malang Sutoyo',                             'SUB_BRANCH_KCP', FALSE, 'Jl. Letjen Sutoyo No. 77B, Lowokwaru', 'Malang'),
    ('KCP-MLG-PASAR-BESAR', 'BSS-ID-01', 'ID', 'KC-MLG-SUPRAPTO', 'BSI KCP Malang Pasar Besar',                        'SUB_BRANCH_KCP', FALSE, 'Jl. Pasar Besar No. 138, Sukoharjo, Klojen', 'Malang'),
    ('KCP-MLG-KAWI',        'BSS-ID-01', 'ID', 'KC-MLG-SUPRAPTO', 'BSI KCP Malang Kawi / Tenes',                       'SUB_BRANCH_KCP', FALSE, 'Kawasan Kawi / Tenes, Klojen', 'Malang'),
    ('KCP-MLG-DINOYO',      'BSS-ID-01', 'ID', 'KC-MLG-SUPRAPTO', 'BSI KCP Malang Dinoyo (Campus Lab - UNISMA)',       'SUB_BRANCH_KCP', FALSE, 'Jl. MT Haryono (Near UNISMA), Dinoyo', 'Malang'),
    ('KCP-BATU-DIPO',       'BSS-ID-01', 'ID', 'KC-MLG-SUPRAPTO', 'BSI KCP Batu Diponegoro',                           'SUB_BRANCH_KCP', FALSE, 'Jl. Diponegoro No. 8, Sisir, Kota Batu', 'Batu'),
    ('KCP-MLG-KEPANJEN-1',  'BSS-ID-01', 'ID', 'KC-MLG-SUPRAPTO', 'BSI KCP Malang Kepanjen 1',                         'SUB_BRANCH_KCP', FALSE, 'Jl. Ahmad Yani No. 103B, Ardirejo, Kepanjen', 'Kab. Malang'),
    ('HO-MY-00',            'BSS-MY-01', 'MY', NULL,              'Kuala Lumpur Head Office (MY Extension)',           'HO',             FALSE, 'Menara Bank Islam, Jalan Perak', 'Kuala Lumpur'),
    ('HO-SA-00',            'BSS-SA-01', 'SA', NULL,              'Riyadh Head Office (SA Extension)',                 'HO',             FALSE, 'King Fahd Road, Riyadh', 'Riyadh'),
    ('HO-BH-00',            'BSS-BH-01', 'BH', NULL,              'Manama Head Office (BH Extension)',                 'HO',             FALSE, 'Bahrain Bay, Manama', 'Manama')
ON CONFLICT (office_code) DO UPDATE SET
    parent_office_code = EXCLUDED.parent_office_code,
    office_name = EXCLUDED.office_name,
    office_tier = EXCLUDED.office_tier,
    is_bullion_unit = EXCLUDED.is_bullion_unit,
    address = EXCLUDED.address,
    city = EXCLUDED.city;

-- 1.5 Atomic Single-Row Business Dates per Jurisdiction (fixes Fineract COB D vs D-1 split-brain)
CREATE TABLE IF NOT EXISTS ref_data.business_dates (
    jurisdiction_code        TEXT PRIMARY KEY REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    current_business_date    DATE NOT NULL,
    last_completed_cob_date  DATE NOT NULL,
    timezone_iana            TEXT NOT NULL,
    epoch_no                 BIGINT NOT NULL DEFAULT 1 CHECK (epoch_no >= 1),
    is_eod_rolling_over      BOOLEAN NOT NULL DEFAULT FALSE,
    updated_at               TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_cob_strictly_prev_day CHECK (last_completed_cob_date = current_business_date - 1)
);

DROP TRIGGER IF EXISTS trg_business_dates_validate_tz ON ref_data.business_dates;
CREATE TRIGGER trg_business_dates_validate_tz
    BEFORE INSERT OR UPDATE ON ref_data.business_dates
    FOR EACH ROW EXECUTE FUNCTION ref_data.fn_validate_iana_timezone();

INSERT INTO ref_data.business_dates (jurisdiction_code, current_business_date, last_completed_cob_date, timezone_iana, epoch_no)
VALUES
    ('ID', DATE '2026-12-25', DATE '2026-12-24', 'Asia/Jakarta',      1),
    ('MY', DATE '2026-12-25', DATE '2026-12-24', 'Asia/Kuala_Lumpur', 1),
    ('SA', DATE '2026-12-25', DATE '2026-12-24', 'Asia/Riyadh',       1),
    ('BH', DATE '2026-12-25', DATE '2026-12-24', 'Asia/Bahrain',      1)
ON CONFLICT (jurisdiction_code) DO NOTHING;

CREATE OR REPLACE FUNCTION ref_data.fn_current_business_date(p_jurisdiction TEXT DEFAULT 'ID')
RETURNS DATE
LANGUAGE sql
STABLE
SET search_path = ref_data, pg_catalog
AS $$
    SELECT current_business_date
    FROM ref_data.business_dates
    WHERE jurisdiction_code = p_jurisdiction;
$$;

-- 1.6 System Configurations (fixes Fineract `c_configuration` versionless & trap-door hazards)
CREATE TABLE IF NOT EXISTS ref_data.system_configurations (
    config_key         TEXT NOT NULL,
    jurisdiction_code  TEXT NOT NULL DEFAULT 'GLOBAL',
    is_enabled         BOOLEAN NOT NULL DEFAULT FALSE,
    value_int          BIGINT,
    value_text         TEXT,
    value_json         JSONB,
    is_trap_door       BOOLEAN NOT NULL DEFAULT FALSE,
    is_sealed          BOOLEAN NOT NULL DEFAULT FALSE,
    version            BIGINT NOT NULL DEFAULT 1 CHECK (version >= 1),
    description        TEXT NOT NULL,
    updated_at         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (config_key, jurisdiction_code),
    CONSTRAINT chk_forbid_same_maker_checker CHECK (
        NOT (config_key = 'enable-same-maker-checker' AND is_enabled = TRUE)
    )
);

CREATE OR REPLACE FUNCTION ref_data.fn_guard_system_config_update()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ref_data, pg_catalog
AS $$
BEGIN
    IF OLD.is_trap_door AND OLD.is_sealed THEN
        RAISE EXCEPTION 'TRAP_DOOR_CONFIG_LOCKED: configuration % (%) is sealed and cannot be altered.', OLD.config_key, OLD.jurisdiction_code;
    END IF;
    NEW.version := OLD.version + 1;
    NEW.updated_at := clock_timestamp();
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_system_config_guard ON ref_data.system_configurations;
CREATE TRIGGER trg_system_config_guard
    BEFORE UPDATE ON ref_data.system_configurations
    FOR EACH ROW EXECUTE FUNCTION ref_data.fn_guard_system_config_update();

INSERT INTO ref_data.system_configurations (config_key, jurisdiction_code, is_enabled, value_int, value_text, is_trap_door, is_sealed, description)
VALUES
    ('maker-checker',                        'GLOBAL', TRUE,  NULL, NULL, TRUE,  TRUE,  'Mandatory 4-eyes Maker-Checker globally sealed ON.'),
    ('enable-same-maker-checker',            'GLOBAL', FALSE, NULL, NULL, TRUE,  TRUE,  'Hard-blocked FALSE by CHECK constraint; self-approval is illegal.'),
    ('enable-business-date',                 'GLOBAL', TRUE,  NULL, NULL, TRUE,  TRUE,  'Logical simulated banking date decoupled from OS wall clock.'),
    ('enable-automatic-cob-date-adjustment', 'GLOBAL', TRUE,  NULL, NULL, FALSE, FALSE, 'COB date automatically equals current_business_date - 1.'),
    ('block-leave-min-working-days',         'ID',     TRUE,  5,    NULL, FALSE, FALSE, 'Minimum Cuti Wajib uninterrupted block leave window (OJK POJK 12/2024).'),
    ('wakalah-murabahah-sla-days',           'ID',     TRUE,  15,   NULL, FALSE, FALSE, 'OJK Murabahah mu''allaq Wakalah proof deadline (calendar days).'),
    ('allow-override-max-days',              'GLOBAL', TRUE,  30,   NULL, TRUE,  FALSE, 'Hard maximum validity window for temporary ALLOW permission overrides.')
ON CONFLICT (config_key, jurisdiction_code) DO NOTHING;

-- 1.7 Working Days, Holidays, Office Holidays & Hijri-Gregorian Calendar
CREATE TABLE IF NOT EXISTS ref_data.working_days (
    jurisdiction_code         TEXT PRIMARY KEY REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    iso_working_dow           SMALLINT[] NOT NULL CHECK (array_length(iso_working_dow, 1) BETWEEN 1 AND 7),
    repayment_reschedule_rule TEXT NOT NULL DEFAULT 'NEXT_WORKING_DAY'
        CHECK (repayment_reschedule_rule IN ('SAME_DAY', 'NEXT_WORKING_DAY', 'PREV_WORKING_DAY', 'NEXT_MEETING_DAY')),
    extend_term_for_daily     BOOLEAN NOT NULL DEFAULT FALSE
);

INSERT INTO ref_data.working_days (jurisdiction_code, iso_working_dow, repayment_reschedule_rule)
VALUES
    ('ID', ARRAY[1,2,3,4,5]::SMALLINT[], 'NEXT_WORKING_DAY'), -- Mon-Fri
    ('MY', ARRAY[1,2,3,4,5]::SMALLINT[], 'NEXT_WORKING_DAY'), -- Mon-Fri (Federal/KL)
    ('SA', ARRAY[7,1,2,3,4]::SMALLINT[], 'NEXT_WORKING_DAY'), -- Sun-Thu (ISO 7=Sun)
    ('BH', ARRAY[7,1,2,3,4]::SMALLINT[], 'NEXT_WORKING_DAY')  -- Sun-Thu
ON CONFLICT (jurisdiction_code) DO NOTHING;

CREATE TABLE IF NOT EXISTS ref_data.holidays (
    holiday_id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    jurisdiction_code  TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    holiday_name       TEXT NOT NULL,
    holiday_kind       TEXT NOT NULL CHECK (holiday_kind IN ('NATIONAL', 'ISLAMIC_LUNAR', 'REGIONAL', 'BANK_INTERNAL')),
    holiday_range      DATERANGE NOT NULL CHECK (NOT isempty(holiday_range)),
    repayment_due_date DATE,
    applies_all_offices BOOLEAN NOT NULL DEFAULT TRUE,
    status             TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('PENDING', 'ACTIVE', 'DELETED')),
    UNIQUE (jurisdiction_code, holiday_name, holiday_range)
);

CREATE TABLE IF NOT EXISTS ref_data.holiday_offices (
    holiday_id   BIGINT NOT NULL REFERENCES ref_data.holidays(holiday_id) ON DELETE CASCADE,
    office_code  TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE CASCADE,
    PRIMARY KEY (holiday_id, office_code)
);

CREATE TABLE IF NOT EXISTS ref_data.calendars_hijri_gregorian (
    jurisdiction_code  TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    gregorian_date     DATE NOT NULL,
    hijri_year         SMALLINT NOT NULL,
    hijri_month        SMALLINT NOT NULL CHECK (hijri_month BETWEEN 1 AND 12),
    hijri_day          SMALLINT NOT NULL CHECK (hijri_day BETWEEN 1 AND 30),
    sighting_status    TEXT NOT NULL DEFAULT 'PROJECTED' CHECK (sighting_status IN ('PROJECTED', 'CONFIRMED_OFFICIAL')),
    authority_note     TEXT,
    PRIMARY KEY (jurisdiction_code, gregorian_date)
);

-- Seed sample official Hijri anchor dates for 2026-2027 (multi-country moon-sighting support)
INSERT INTO ref_data.calendars_hijri_gregorian (jurisdiction_code, gregorian_date, hijri_year, hijri_month, hijri_day, sighting_status, authority_note)
VALUES
    ('ID', DATE '2026-12-25', 1448, 7, 15, 'PROJECTED', 'Kemenag RI / Hisab Imkanur Rukyat placeholder'),
    ('MY', DATE '2026-12-25', 1448, 7, 15, 'PROJECTED', 'JAKIM Malaysia placeholder'),
    ('SA', DATE '2026-12-25', 1448, 7, 15, 'PROJECTED', 'Umm al-Qura calendar placeholder'),
    ('BH', DATE '2026-12-25', 1448, 7, 15, 'PROJECTED', 'Bahrain lunar sighting placeholder')
ON CONFLICT (jurisdiction_code, gregorian_date) DO NOTHING;

-- 1.8 Normalized Code Sets / Values (replaces `m_code` / `m_code_value`)
CREATE TABLE IF NOT EXISTS ref_data.code_sets (
    code_set_code  TEXT PRIMARY KEY,
    description    TEXT NOT NULL,
    is_system      BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE IF NOT EXISTS ref_data.code_values (
    code_set_code      TEXT NOT NULL REFERENCES ref_data.code_sets(code_set_code) ON DELETE RESTRICT,
    value_code         TEXT NOT NULL,
    jurisdiction_code  TEXT NOT NULL DEFAULT 'GLOBAL',
    label_en           TEXT NOT NULL,
    label_id           TEXT NOT NULL,
    label_ar           TEXT NOT NULL,
    sort_order         INT NOT NULL DEFAULT 0,
    is_active          BOOLEAN NOT NULL DEFAULT TRUE,
    PRIMARY KEY (code_set_code, value_code, jurisdiction_code)
);

-- 1.9 Funding Sources, Payment Methods & Account Number Formats (Jurisdiction-scoped)
CREATE TABLE IF NOT EXISTS ref_data.funding_sources (
    funding_source_code  TEXT PRIMARY KEY,
    name                 TEXT NOT NULL,
    fund_class           TEXT NOT NULL CHECK (fund_class IN ('COMMERCIAL', 'SOCIAL_BAITUL_MAAL', 'BULLION_ON_BS', 'OFF_BS_ADMIN')),
    is_active            BOOLEAN NOT NULL DEFAULT TRUE
);

INSERT INTO ref_data.funding_sources (funding_source_code, name, fund_class)
VALUES
    ('OWN_EQUITY',        'Bank Shareholders'' Equity',                 'COMMERCIAL'),
    ('DEPOSIT_POOL',      'Wadiah / Qard / Tawarruq Deposits',          'COMMERCIAL'),
    ('QUASI_EQUITY_POOL', 'Mudharabah / Wakalah Dana Investment Pool',  'COMMERCIAL'),
    ('RIA_OBS_POOL',      'Restricted Executing/Channeling AUM Pool',   'OFF_BS_ADMIN'),
    ('SOCIAL_FUND',       'Ring-Fenced Baitul Maal Social Pool',        'SOCIAL_BAITUL_MAAL'),
    ('BULLION_POOL',      'Physical Gold Bullion Pool (>=99.9% Au)',    'BULLION_ON_BS')
ON CONFLICT (funding_source_code) DO NOTHING;

CREATE TABLE IF NOT EXISTS ref_data.payment_methods (
    payment_method_code  TEXT PRIMARY KEY,
    jurisdiction_code    TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    rail_name            TEXT NOT NULL,
    is_cash_payment      BOOLEAN NOT NULL DEFAULT FALSE,
    is_instant_rail      BOOLEAN NOT NULL DEFAULT FALSE,
    clearing_gl_code     TEXT, -- Plain text pointer (T0 has 0 FKs up to accounting!)
    sort_order           INT NOT NULL DEFAULT 0,
    is_active            BOOLEAN NOT NULL DEFAULT TRUE
);

INSERT INTO ref_data.payment_methods (payment_method_code, jurisdiction_code, rail_name, is_cash_payment, is_instant_rail, clearing_gl_code, sort_order)
VALUES
    ('ID_CASH',          'ID', 'Physical Cash (Khazanah / Teller)',     TRUE,  TRUE,  '101100', 10),
    ('ID_INTERNAL_BOOK', 'ID', 'Internal Book Transfer (Overbooking)',  FALSE, TRUE,  NULL,     20),
    ('ID_BI_FAST',       'ID', 'Bank Indonesia BI-FAST (Instant)',      FALSE, TRUE,  '157100', 30),
    ('ID_BI_RTGS',       'ID', 'Bank Indonesia RTGS (High-Value)',      FALSE, TRUE,  '102100', 40),
    ('ID_SKNBI',         'ID', 'Sistem Kliring Nasional BI (SKNBI)',    FALSE, FALSE, '157100', 50),
    ('ID_QRIS',          'ID', 'QRIS Merchant / Retail Payment',        FALSE, TRUE,  '157100', 60),
    ('MY_DUITNOW',       'MY', 'PayNet DuitNow Instant Transfer',       FALSE, TRUE,  '157100', 30),
    ('SA_SARIE',         'SA', 'SAMA SARIE Instant / RTGS',             FALSE, TRUE,  '157100', 30),
    ('SA_MADA',          'SA', 'mada National Card Switch',             FALSE, TRUE,  '157100', 40),
    ('BH_FAWRI_PLUS',    'BH', 'BENEFIT Fawri+ Instant Transfer',       FALSE, TRUE,  '157100', 30),
    ('INTL_SWIFT',       'BH', 'SWIFT Cross-Border (ISO 20022)',        FALSE, FALSE, '103100', 90)
ON CONFLICT (payment_method_code) DO NOTHING;

CREATE TABLE IF NOT EXISTS ref_data.account_number_formats (
    format_code        TEXT PRIMARY KEY,
    jurisdiction_code  TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    entity_type        TEXT NOT NULL CHECK (entity_type IN ('CIF', 'DEPOSIT', 'FINANCING', 'BULLION', 'SOCIAL', 'VIRTUAL_ACCOUNT')),
    pattern_template   TEXT NOT NULL, -- e.g., '{BRANCH:3}{PROD:2}{SEQ:5}' or IBAN
    uses_iban          BOOLEAN NOT NULL DEFAULT FALSE,
    example_value      TEXT NOT NULL,
    is_active          BOOLEAN NOT NULL DEFAULT TRUE
);

INSERT INTO ref_data.account_number_formats (format_code, jurisdiction_code, entity_type, pattern_template, uses_iban, example_value)
VALUES
    ('ID_DEPOSIT_10',  'ID', 'DEPOSIT',   '7{PROD:2}{SEQ:7}',                  FALSE, '7120004821'),
    ('ID_CIF_8',       'ID', 'CIF',       'C{SEQ:7}',                          FALSE, 'C0004821'),
    ('SA_IBAN_24',     'SA', 'DEPOSIT',   'SA{CHK:2}{BANK:2}{ACCT:18}',        TRUE,  'SA0380000000608010167519'),
    ('MY_ACCT_14',     'MY', 'DEPOSIT',   '{BANK:2}{BR:3}{PROD:2}{SEQ:7}',     FALSE, '12014020048219'),
    ('BH_IBAN_22',     'BH', 'DEPOSIT',   'BH{CHK:2}{BANK:4}{ACCT:14}',        TRUE,  'BH67BMAG00001299123456')
ON CONFLICT (format_code) DO NOTHING;

-- 1.10 Taxes (`DATERANGE` + `EXCLUDE USING GIST`, integer basis points, ZERO FLOAT!)
CREATE TABLE IF NOT EXISTS ref_data.tax_components (
    tax_component_code   TEXT PRIMARY KEY,
    jurisdiction_code    TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    tax_name             TEXT NOT NULL,
    tax_kind             TEXT NOT NULL CHECK (tax_kind IN ('WITHHOLDING_PROFIT', 'VAT_GST_SST', 'STAMP_DUTY', 'CORPORATE_INCOME')),
    liability_gl_code    TEXT, -- Logical reference to accounting.gl_accounts (e.g., 251100)
    is_active            BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE IF NOT EXISTS ref_data.tax_component_rates (
    rate_id             BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    tax_component_code  TEXT NOT NULL REFERENCES ref_data.tax_components(tax_component_code) ON DELETE RESTRICT,
    rate_bps            INT NOT NULL CHECK (rate_bps BETWEEN 0 AND 10000), -- 100 bps = 1.00%
    valid_range         DATERANGE NOT NULL CHECK (NOT isempty(valid_range)),
    legal_reference     TEXT NOT NULL,
    EXCLUDE USING GIST (tax_component_code WITH =, valid_range WITH &&)
);

CREATE TABLE IF NOT EXISTS ref_data.tax_groups (
    tax_group_code     TEXT PRIMARY KEY,
    jurisdiction_code  TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    group_name         TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS ref_data.tax_group_mappings (
    tax_group_code      TEXT NOT NULL REFERENCES ref_data.tax_groups(tax_group_code) ON DELETE CASCADE,
    tax_component_code  TEXT NOT NULL REFERENCES ref_data.tax_components(tax_component_code) ON DELETE RESTRICT,
    valid_range         DATERANGE NOT NULL CHECK (NOT isempty(valid_range)),
    EXCLUDE USING GIST (tax_group_code WITH =, tax_component_code WITH =, valid_range WITH &&)
);

INSERT INTO ref_data.tax_components (tax_component_code, jurisdiction_code, tax_name, tax_kind, liability_gl_code)
VALUES
    ('ID_PPH4_2_DEPOSIT', 'ID', 'PPh Pasal 4(2) Final Tax on Profit Share / Bonus', 'WITHHOLDING_PROFIT', '251100'),
    ('ID_PPN',            'ID', 'Indonesia VAT (PPN)',                              'VAT_GST_SST',        '251100'),
    ('SA_VAT',            'SA', 'Saudi Arabia ZATCA VAT',                           'VAT_GST_SST',        '251100'),
    ('MY_SST',            'MY', 'Malaysia Service Tax (SST)',                       'VAT_GST_SST',        '251100')
ON CONFLICT (tax_component_code) DO NOTHING;

INSERT INTO ref_data.tax_component_rates (tax_component_code, rate_bps, valid_range, legal_reference)
SELECT v.code, v.bps, v.vr::DATERANGE, v.ref
FROM (VALUES
    ('ID_PPH4_2_DEPOSIT', 2000, '[2020-01-01,)', 'PP No. 123/2015 (20% final tax on deposit returns > Rp 7.5M)'),
    ('ID_PPN',            1200, '[2025-01-01,)', 'UU HPP / PMK 131/2024 (12% statutory VAT baseline)'),
    ('SA_VAT',            1500, '[2020-07-01,)', 'ZATCA Saudi VAT 15% (excl. exempt margin/financial services)'),
    ('MY_SST',             800, '[2024-03-01,)', 'RMCD Malaysia Service Tax 8%')
) AS v(code, bps, vr, ref)
WHERE NOT EXISTS (
    SELECT 1 FROM ref_data.tax_component_rates r WHERE r.tax_component_code = v.code AND r.valid_range = v.vr::DATERANGE
);

-- 1.11 Benchmark Reference Rates (2D.2 ADAPT — strictly banned from floating Murabaha!)
CREATE TABLE IF NOT EXISTS ref_data.benchmark_rates (
    benchmark_code             TEXT PRIMARY KEY,
    jurisdiction_code          TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    benchmark_name             TEXT NOT NULL,
    publisher_body             TEXT NOT NULL,
    allowed_on_fixed_murabaha  BOOLEAN NOT NULL DEFAULT FALSE CHECK (allowed_on_fixed_murabaha = FALSE),
    is_active                  BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE IF NOT EXISTS ref_data.benchmark_rate_periods (
    period_id       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    benchmark_code  TEXT NOT NULL REFERENCES ref_data.benchmark_rates(benchmark_code) ON DELETE RESTRICT,
    rate_bps        INT NOT NULL CHECK (rate_bps BETWEEN 0 AND 10000),
    valid_range     DATERANGE NOT NULL CHECK (NOT isempty(valid_range)),
    source_note     TEXT,
    EXCLUDE USING GIST (benchmark_code WITH =, valid_range WITH &&)
);

INSERT INTO ref_data.benchmark_rates (benchmark_code, jurisdiction_code, benchmark_name, publisher_body, allowed_on_fixed_murabaha)
VALUES
    ('BI_RATE',   'ID', 'Bank Indonesia Policy Rate (Pricing Ref Only)', 'Bank Indonesia',          FALSE),
    ('INDONIA',   'ID', 'Indonesia Overnight Index Average',             'Bank Indonesia',          FALSE),
    ('KLIBOR_3M', 'MY', 'Kuala Lumpur Interbank Offered Rate 3M',        'Bank Negara Malaysia',    FALSE),
    ('SAIBOR_3M', 'SA', 'Saudi Arabian Interbank Offered Rate 3M',       'SAMA / Refinitiv',        FALSE)
ON CONFLICT (benchmark_code) DO NOTHING;

-- 1.12 Credit Bureau Registry (2D.6 ADAPT — ZERO API credentials/tokens in DB!)
CREATE TABLE IF NOT EXISTS ref_data.credit_bureau_registry (
    bureau_code        TEXT PRIMARY KEY,
    jurisdiction_code  TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    bureau_name        TEXT NOT NULL,
    operator_body      TEXT NOT NULL,
    non_secret_config  JSONB NOT NULL DEFAULT '{}'::JSONB, -- endpoint paths/formats ONLY; secrets live in Vault/env!
    is_mandatory       BOOLEAN NOT NULL DEFAULT TRUE,
    is_active          BOOLEAN NOT NULL DEFAULT TRUE,
    CONSTRAINT chk_bureau_no_secret_keys CHECK (
        NOT (non_secret_config ?| ARRAY['password', 'token', 'api_key', 'secret', 'client_secret'])
    )
);

INSERT INTO ref_data.credit_bureau_registry (bureau_code, jurisdiction_code, bureau_name, operator_body, non_secret_config)
VALUES
    ('ID_OJK_SLIK', 'ID', 'Sistem Layanan Informasi Keuangan (SLIK)', 'OJK',     '{"report_code": "iDeb", "cadence": "MONTHLY"}'::JSONB),
    ('MY_BNM_CCRIS','MY', 'Central Credit Reference Info System',     'BNM',     '{"report_code": "CCRIS", "cadence": "MONTHLY"}'::JSONB),
    ('SA_SIMAH',    'SA', 'Saudi Credit Bureau (SIMAH)',              'SIMAH',   '{"report_code": "SIMAH_CR", "cadence": "MONTHLY"}'::JSONB),
    ('BH_BENEFIT',  'BH', 'Bahrain Credit Reference Bureau',          'BENEFIT', '{"report_code": "BCRB", "cadence": "MONTHLY"}'::JSONB)
ON CONFLICT (bureau_code) DO NOTHING;

-- 1.13 Shariah Fatwa & Regulatory Standards Registry
CREATE TABLE IF NOT EXISTS ref_data.shariah_fatwa_registry (
    fatwa_code         TEXT PRIMARY KEY,
    jurisdiction_code  TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    issuing_body       TEXT NOT NULL,
    reference_no       TEXT NOT NULL,
    title              TEXT NOT NULL,
    effective_date     DATE NOT NULL,
    contract_tags      TEXT[] NOT NULL DEFAULT '{}'::TEXT[],
    source_url         TEXT,
    status             TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'AMENDED', 'SUPERSEDED'))
);

INSERT INTO ref_data.shariah_fatwa_registry (fatwa_code, jurisdiction_code, issuing_body, reference_no, title, effective_date, contract_tags)
VALUES
    ('DSN_04_2000',  'ID', 'DSN-MUI', '04/DSN-MUI/IV/2000',  'Murabahah',                                     DATE '2000-04-01', ARRAY['MURABAHA']),
    ('DSN_15_2000',  'ID', 'DSN-MUI', '15/DSN-MUI/IX/2000',  'Prinsip Distribusi Hasil Usaha (Revenue/Profit)',DATE '2000-09-16', ARRAY['MUDHARABAH_MUTLAQAH']),
    ('DSN_26_2002',  'ID', 'DSN-MUI', '26/DSN-MUI/III/2002', 'Rahn Emas (Gold Pawning)',                      DATE '2002-03-28', ARRAY['QARDH','IJARAH_RAHN']),
    ('DSN_111_2017', 'ID', 'DSN-MUI', '111/DSN-MUI/IX/2017', 'Akad Jual Beli Murabahah (Updated Qabdh)',      DATE '2017-09-19', ARRAY['MURABAHA']),
    ('DSN_123_2018', 'ID', 'DSN-MUI', '123/DSN-MUI/XI/2018', 'Penggunaan Dana Tidak Boleh Diakui Sebagai Pendapatan', DATE '2018-11-06', ARRAY['CHARITY_TAZIR','CHARITY_TBDSP']),
    ('DSN_166_2026', 'ID', 'DSN-MUI', '166/DSN-MUI/II/2026', 'Kegiatan Usaha Bulion & Zakat Emas Digital',    DATE '2026-02-13', ARRAY['BULLION_GOLD','BULLION_CUSTODY']),
    ('POJK_17_2023', 'ID', 'OJK',     'POJK 17/2023',        'Penerapan Tata Kelola Bagi Bank Umum',          DATE '2023-09-14', ARRAY['GOVERNANCE']),
    ('POJK_02_2024', 'ID', 'OJK',     'POJK 2/2024',         'Penerapan Tata Kelola Syariah BUS & UUS',       DATE '2024-02-16', ARRAY['GOVERNANCE','DPS']),
    ('POJK_12_2024', 'ID', 'OJK',     'POJK 12/2024',        'Penerapan Strategi Anti-Fraud (Cuti Wajib)',    DATE '2024-07-26', ARRAY['ANTI_FRAUD']),
    ('POJK_17_2024', 'ID', 'OJK',     'POJK 17/2024',        'Penyelenggaraan Kegiatan Usaha Bulion',         DATE '2024-11-14', ARRAY['BULLION_GOLD','BULLION_CUSTODY']),
    ('BNM_SGF_2020', 'MY', 'BNM',     'BNM/RH/PD 028-100',   'Shariah Governance Policy Document',            DATE '2020-04-01', ARRAY['GOVERNANCE','DPS']),
    ('SAMA_SGF',     'SA', 'SAMA',    'SAMA SGF',            'Shariah Governance Framework for Local Banks',  DATE '2020-02-01', ARRAY['GOVERNANCE','DPS'])
ON CONFLICT (fatwa_code) DO NOTHING;

-- ============================================================================
-- 2. SLICE 002 JOINT AUDIT PATCHES (`accounting` + `reporting`)
-- ============================================================================

-- 2.1 Carbon-audited STRICT SETTLEMENT WHITELIST for Fatwa 123/2018
--     Blocks Waqf/Baitul Maal -> Equity (431100), Vendor Payable (299100), Tax (251100),
--     or Commercial Financing/CKPN (121900)!
CREATE OR REPLACE FUNCTION accounting.fn_assert_gl_batch_balanced()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, extensions, pg_catalog
AS $$
DECLARE
    v_line_count  INT;
    v_imbalanced  RECORD;
    v_has_social  BOOLEAN;
    v_bad_social  RECORD;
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
        RAISE EXCEPTION 'DOUBLE_ENTRY_VIOLATION: batch_id % unbalanced for office % currency % (net_orig=%, net_lcy=%).',
            NEW.batch_id, v_imbalanced.office_code, v_imbalanced.currency_code,
            v_imbalanced.net_orig, v_imbalanced.net_lcy;
    END IF;

    -- 2. Fatwa DSN-MUI 123/2018 STRICT SETTLEMENT WHITELIST:
    --    When ANY leg is SOCIAL_BAITUL_MAAL, every non-SOCIAL_BAITUL_MAAL leg MUST be in the
    --    explicit liquid/clearing/RAK/Wadiah-settlement whitelist (or Corporate Zakat 252100 DR > 0).
    SELECT BOOL_OR(a.fund_class = 'SOCIAL_BAITUL_MAAL')
    INTO v_has_social
    FROM accounting.gl_journal_lines l
    JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
    WHERE l.batch_id = NEW.batch_id;

    IF COALESCE(v_has_social, FALSE) THEN
        SELECT a.gl_code, a.account_class, a.fund_class, l.amount_minor
        INTO v_bad_social
        FROM accounting.gl_journal_lines l
        JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
        WHERE l.batch_id = NEW.batch_id
          AND a.fund_class <> 'SOCIAL_BAITUL_MAAL'
          AND NOT (
              a.gl_code IN (
                  '101100', '101200', '102100', '103100', '157100', '294100',
                  '211100', '211200', '211300', '211400', '213100'
              )
              OR a.gl_code LIKE '8%'
              OR (a.gl_code = '252100' AND l.amount_minor > 0) -- Corp Zakat remittance DR only
          )
        LIMIT 1;

        IF FOUND THEN
            RAISE EXCEPTION 'SHARIA_FUND_COMMINGLING_VIOLATION: batch_id % mixes SOCIAL_BAITUL_MAAL with non-whitelisted account % (class=%, fund_class=%, amt=%). Violates Fatwa DSN-MUI 123/2018.',
                NEW.batch_id, v_bad_social.gl_code, v_bad_social.account_class, v_bad_social.fund_class, v_bad_social.amount_minor;
        END IF;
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
        RAISE EXCEPTION 'OBS_MEMO_ISOLATION_VIOLATION: batch_id % OFF_BS_ADMIN legs do not self-balance for office % currency % (net_orig=%, net_lcy=%).',
            NEW.batch_id, v_obs_imbal.office_code, v_obs_imbal.currency_code,
            v_obs_imbal.net_orig, v_obs_imbal.net_lcy;
    END IF;

    RETURN NULL;
END;
$$;

-- 2.2 Mirror Fatwa 123/2018 whitelist & OFF_BS check in accounting rules + rule tags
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
        IF (v_dr.fund_class = 'OFF_BS_ADMIN') <> (v_cr.fund_class = 'OFF_BS_ADMIN') THEN
            RAISE EXCEPTION 'OBS_MEMO_ISOLATION_VIOLATION: accounting rule % cannot mix OFF_BS_ADMIN (%) with on-BS (%).',
                NEW.rule_code, v_dr.gl_code, v_cr.gl_code;
        END IF;

        IF (v_dr.fund_class = 'SOCIAL_BAITUL_MAAL' AND v_cr.fund_class <> 'SOCIAL_BAITUL_MAAL'
            AND NOT (v_cr.gl_code IN ('101100','101200','102100','103100','157100','294100','211100','211200','211300','211400','213100') OR v_cr.gl_code LIKE '8%'))
        OR (v_cr.fund_class = 'SOCIAL_BAITUL_MAAL' AND v_dr.fund_class <> 'SOCIAL_BAITUL_MAAL'
            AND NOT (v_dr.gl_code IN ('101100','101200','102100','103100','157100','294100','211100','211200','211300','211400','213100','252100') OR v_dr.gl_code LIKE '8%')) THEN
            RAISE EXCEPTION 'SHARIA_FUND_COMMINGLING_VIOLATION: accounting rule % violates Fatwa 123/2018 whitelist (% <-> %).',
                NEW.rule_code, v_dr.gl_code, v_cr.gl_code;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION accounting.fn_validate_accounting_rule_tag()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, extensions, pg_catalog
AS $$
DECLARE
    v_acc  RECORD;
    v_rule RECORD;
    v_peer RECORD;
BEGIN
    SELECT gl_code, account_usage, disabled, fund_class INTO v_acc
    FROM accounting.gl_accounts WHERE id = NEW.gl_account_id;
    IF NOT FOUND OR v_acc.account_usage <> 'DETAIL' OR v_acc.disabled THEN
        RAISE EXCEPTION 'INVALID_RULE_TAG_ACCOUNT: account % must be active DETAIL.', NEW.gl_account_id;
    END IF;

    SELECT debit_account_id, credit_account_id, rule_code INTO v_rule
    FROM accounting.gl_accounting_rules WHERE rule_id = NEW.rule_id;

    -- Check against opposite default account on the rule (if set)
    IF NEW.side = 'DR' AND v_rule.credit_account_id IS NOT NULL THEN
        SELECT gl_code, fund_class INTO v_peer FROM accounting.gl_accounts WHERE id = v_rule.credit_account_id;
    ELSIF NEW.side = 'CR' AND v_rule.debit_account_id IS NOT NULL THEN
        SELECT gl_code, fund_class INTO v_peer FROM accounting.gl_accounts WHERE id = v_rule.debit_account_id;
    END IF;

    IF v_peer.gl_code IS NOT NULL THEN
        IF (v_acc.fund_class = 'OFF_BS_ADMIN') <> (v_peer.fund_class = 'OFF_BS_ADMIN') THEN
            RAISE EXCEPTION 'OBS_MEMO_ISOLATION_VIOLATION: rule tag % on % mixes OFF_BS_ADMIN with on-BS.', v_acc.gl_code, v_rule.rule_code;
        END IF;
        IF (v_acc.fund_class = 'SOCIAL_BAITUL_MAAL' AND v_peer.fund_class <> 'SOCIAL_BAITUL_MAAL'
            AND NOT (v_peer.gl_code IN ('101100','101200','102100','103100','157100','294100','211100','211200','211300','211400','213100','252100') OR v_peer.gl_code LIKE '8%'))
        OR (v_peer.fund_class = 'SOCIAL_BAITUL_MAAL' AND v_acc.fund_class <> 'SOCIAL_BAITUL_MAAL'
            AND NOT (v_acc.gl_code IN ('101100','101200','102100','103100','157100','294100','211100','211200','211300','211400','213100','252100') OR v_acc.gl_code LIKE '8%')) THEN
            RAISE EXCEPTION 'SHARIA_FUND_COMMINGLING_VIOLATION: rule tag % on % violates Fatwa 123/2018 whitelist.', v_acc.gl_code, v_rule.rule_code;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

-- 2.3 Re-check gl_closures & disabled accounts on INAU -> POSTED transition!
CREATE OR REPLACE FUNCTION accounting.fn_guard_gl_batch_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, extensions, pg_catalog
AS $$
DECLARE
    v_closed_office RECORD;
    v_disabled_acc  TEXT;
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

    -- Re-verify closure gate & account active status at exact moment of INAU -> POSTED!
    IF OLD.status = 'INAU' AND NEW.status = 'POSTED' THEN
        SELECT l.office_code, MAX(c.closing_date) AS closed_through
        INTO v_closed_office
        FROM accounting.gl_journal_lines l
        JOIN accounting.gl_closures c ON c.office_code = l.office_code
        WHERE l.batch_id = NEW.batch_id
        GROUP BY l.office_code
        HAVING MAX(c.closing_date) >= NEW.posting_date
        LIMIT 1;

        IF FOUND THEN
            RAISE EXCEPTION 'ACCOUNTING_CLOSED: cannot post INAU batch_id=% on % for office % (closed through %).',
                NEW.batch_id, NEW.posting_date, v_closed_office.office_code, v_closed_office.closed_through;
        END IF;

        SELECT a.gl_code INTO v_disabled_acc
        FROM accounting.gl_journal_lines l
        JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
        WHERE l.batch_id = NEW.batch_id AND a.disabled = TRUE
        LIMIT 1;

        IF FOUND THEN
            RAISE EXCEPTION 'GL_ACCOUNT_DISABLED: cannot post INAU batch_id=% referencing disabled account %.',
                NEW.batch_id, v_disabled_acc;
        END IF;

        IF NEW.posted_at IS NULL THEN
            NEW.posted_at := clock_timestamp();
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

-- 2.4 Sync `reporting.dim_office` with reconciled `ref_data.offices` (BSI KC-MLG-SUPRAPTO)
--     & Fix holiday/skipped-date carry-forward bug in `fn_refresh_fact_gl_daily_balances`!
ALTER TABLE reporting.dim_office
    DROP CONSTRAINT IF EXISTS dim_office_office_type_check;
ALTER TABLE reporting.dim_office
    ADD CONSTRAINT dim_office_office_type_check
    CHECK (office_type IN ('HO', 'REGIONAL', 'AREA', 'BRANCH', 'SUB_BRANCH', 'OUTLET', 'SPECIAL_UNIT'));

CREATE OR REPLACE FUNCTION reporting.fn_sync_dim_office()
RETURNS INT
LANGUAGE plpgsql
SET search_path = reporting, ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_cnt INT := 0;
BEGIN
    -- Only remove superseded prototype rows when no fact rows reference them
    IF NOT EXISTS (SELECT 1 FROM reporting.fact_gl_daily_balances LIMIT 1) THEN
        DELETE FROM reporting.dim_office d
        WHERE d.is_current = TRUE
          AND NOT EXISTS (
              SELECT 1 FROM ref_data.offices o WHERE o.office_code = d.office_id
          );
    END IF;

    UPDATE reporting.dim_office d
    SET
        office_name  = o.office_name,
        office_type  = CASE o.office_tier
                           WHEN 'BRANCH_KC' THEN 'BRANCH'
                           WHEN 'SUB_BRANCH_KCP' THEN 'SUB_BRANCH'
                           ELSE o.office_tier
                       END,
        jurisdiction = o.jurisdiction_code,
        org_path     = o.org_path
    FROM ref_data.offices o
    WHERE d.office_id = o.office_code
      AND d.is_current = TRUE
      AND (
          d.office_name IS DISTINCT FROM o.office_name
          OR d.org_path IS DISTINCT FROM o.org_path
          OR d.jurisdiction IS DISTINCT FROM o.jurisdiction_code
      );

    INSERT INTO reporting.dim_office (office_id, office_name, office_type, jurisdiction, org_path, valid_range, is_current)
    SELECT
        o.office_code,
        o.office_name,
        CASE o.office_tier
            WHEN 'BRANCH_KC' THEN 'BRANCH'
            WHEN 'SUB_BRANCH_KCP' THEN 'SUB_BRANCH'
            ELSE o.office_tier
        END,
        o.jurisdiction_code,
        o.org_path,
        '[2020-01-01,)'::DATERANGE,
        TRUE
    FROM ref_data.offices o
    WHERE NOT EXISTS (
        SELECT 1 FROM reporting.dim_office d WHERE d.office_id = o.office_code AND d.is_current = TRUE
    );

    SELECT COUNT(*) INTO v_cnt FROM reporting.dim_office WHERE is_current = TRUE;
    RETURN v_cnt;
END;
$$;

SELECT reporting.fn_sync_dim_office();

-- Fix skipped-date / weekend / holiday balance carry-forward using DISTINCT ON (< p_date)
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
        SELECT DISTINCT ON (f.ledger_code, f.office_sk, f.account_sk, f.currency_code, f.fund_pool_code)
            f.ledger_code, f.office_sk, f.account_sk, f.account_code,
            f.currency_code, f.fund_pool_code,
            f.closing_bal_minor, f.lcy_closing_minor
        FROM reporting.fact_gl_daily_balances f
        WHERE f.balance_date < p_date
        ORDER BY f.ledger_code, f.office_sk, f.account_sk, f.currency_code, f.fund_pool_code, f.balance_date DESC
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

-- 2.5 Legal DAG FKs: `accounting` (T1.1) -> `ref_data` (T0) — ON DELETE RESTRICT (no silent Reporting drops!)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_gl_lines_office_code') THEN
        ALTER TABLE accounting.gl_journal_lines
            ADD CONSTRAINT fk_gl_lines_office_code
            FOREIGN KEY (office_code) REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_gl_lines_cp_office_code') THEN
        ALTER TABLE accounting.gl_journal_lines
            ADD CONSTRAINT fk_gl_lines_cp_office_code
            FOREIGN KEY (counterparty_office_code) REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_gl_lines_currency_code') THEN
        ALTER TABLE accounting.gl_journal_lines
            ADD CONSTRAINT fk_gl_lines_currency_code
            FOREIGN KEY (currency_code) REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_gl_closures_office_code') THEN
        ALTER TABLE accounting.gl_closures
            ADD CONSTRAINT fk_gl_closures_office_code
            FOREIGN KEY (office_code) REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_gl_rules_office_code') THEN
        ALTER TABLE accounting.gl_accounting_rules
            ADD CONSTRAINT fk_gl_rules_office_code
            FOREIGN KEY (office_code) REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT;
    END IF;
END;
$$;

-- ============================================================================
-- 3. TIER T1.2: `security_iam` — 80 ROLES, 26 SoD, HR LIFECYCLE, PLT & PII VAULT
--    (FK -> ref_data ONLY! Zero FK up to platform_ops or doc_registry.)
-- ============================================================================

-- 3.1 Lean Operational Roles + 1:1 Educational Handbook + Normalized i18n
CREATE TABLE IF NOT EXISTS security_iam.roles (
    role_code          TEXT PRIMARY KEY CHECK (role_code ~ '^[A-Z0-9_]+$'),
    tier_code          CHAR(1) NOT NULL CHECK (tier_code IN ('A','B','C','D','E','F','G')),
    line_of_defense    TEXT NOT NULL CHECK (line_of_defense IN ('1ST','1_5TH','2ND','3RD','EXEC','OVERSIGHT','SHARIAH','EXTERNAL')),
    default_scope      TEXT NOT NULL CHECK (default_scope IN ('EXACT_OFFICE','SUBTREE','INSTITUTION_WIDE')),
    default_cap        TEXT NOT NULL CHECK (default_cap IN ('MAKER','CHECKER','APPROVER','READ_ONLY','DUAL_CONTROL','ADMIN_JIT','NON_VOTING')),
    is_non_concurrent  BOOLEAN NOT NULL DEFAULT FALSE, -- TRUE for BUL_UNIT (POJK 17/2024 Pasal 23)
    requires_smr       BOOLEAN NOT NULL DEFAULT FALSE, -- OJK SEOJK 28/2022 Risk Mgmt Cert
    max_deleg_days     INT NOT NULL DEFAULT 30 CHECK (max_deleg_days BETWEEN 0 AND 180),
    is_active          BOOLEAN NOT NULL DEFAULT TRUE,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

CREATE TABLE IF NOT EXISTS security_iam.role_handbook (
    role_code             TEXT PRIMARY KEY REFERENCES security_iam.roles(role_code) ON DELETE CASCADE,
    owning_department     TEXT NOT NULL,
    authority_summary     TEXT NOT NULL,
    prohibited_actions    TEXT NOT NULL,
    sod_rationale         TEXT NOT NULL,
    regulatory_citations  TEXT NOT NULL,
    updated_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

CREATE TABLE IF NOT EXISTS security_iam.role_translations (
    role_code          TEXT NOT NULL REFERENCES security_iam.roles(role_code) ON DELETE CASCADE,
    lang_code          TEXT NOT NULL CHECK (char_length(lang_code) BETWEEN 2 AND 10),
    display_title      TEXT NOT NULL,
    short_description  TEXT NOT NULL,
    PRIMARY KEY (role_code, lang_code)
);

CREATE OR REPLACE VIEW security_iam.v_roles_encyclopedia
WITH (security_invoker = true) AS
SELECT
    r.role_code,
    r.tier_code,
    r.line_of_defense,
    r.default_scope,
    r.default_cap,
    r.is_non_concurrent,
    r.requires_smr,
    r.max_deleg_days,
    te.display_title AS title_en,
    ti.display_title AS title_id,
    tm.display_title AS title_my,
    ta.display_title AS title_ar,
    h.owning_department,
    h.authority_summary,
    h.prohibited_actions,
    h.sod_rationale,
    h.regulatory_citations
FROM security_iam.roles r
LEFT JOIN security_iam.role_handbook h ON h.role_code = r.role_code
LEFT JOIN security_iam.role_translations te ON te.role_code = r.role_code AND te.lang_code = 'en'
LEFT JOIN security_iam.role_translations ti ON ti.role_code = r.role_code AND ti.lang_code = 'id'
LEFT JOIN security_iam.role_translations tm ON tm.role_code = r.role_code AND tm.lang_code = 'my'
LEFT JOIN security_iam.role_translations ta ON ta.role_code = r.role_code AND ta.lang_code = 'ar'
ORDER BY r.tier_code, r.role_code;

-- 3.2 Granular Permissions (BAN `ALL_FUNCTIONS` / `CHECKER_SUPER_USER` bypasses!)
CREATE TABLE IF NOT EXISTS security_iam.permissions (
    permission_code            TEXT PRIMARY KEY CHECK (permission_code ~ '^[A-Z0-9_]+$'),
    action_name                TEXT NOT NULL,
    entity_name                TEXT NOT NULL,
    domain_code                TEXT NOT NULL,
    capability_level           TEXT NOT NULL CHECK (capability_level IN ('READ','MAKER','CHECKER','APPROVER','DUAL_CONTROL','ADMIN_JIT','DPS_SIGNOFF')),
    approval_eyes              SMALLINT NOT NULL DEFAULT 2 CHECK (approval_eyes IN (2, 4, 6, 8)),
    requires_dps_signoff       BOOLEAN NOT NULL DEFAULT FALSE,
    requires_independent_risk  BOOLEAN NOT NULL DEFAULT FALSE,
    requires_dual_custody      BOOLEAN NOT NULL DEFAULT FALSE,
    requires_smr               BOOLEAN NOT NULL DEFAULT FALSE,
    description                TEXT NOT NULL,
    UNIQUE (action_name, entity_name),
    CONSTRAINT chk_ban_wildcard_bypass CHECK (
        permission_code NOT IN ('ALL_FUNCTIONS', 'ALL_FUNCTIONS_READ', 'CHECKER_SUPER_USER')
    )
);

CREATE TABLE IF NOT EXISTS security_iam.role_permissions (
    role_code        TEXT NOT NULL REFERENCES security_iam.roles(role_code) ON DELETE CASCADE,
    permission_code  TEXT NOT NULL REFERENCES security_iam.permissions(permission_code) ON DELETE CASCADE,
    PRIMARY KEY (role_code, permission_code)
);

-- 3.3 Two-Layer Hard SoD Matrix (26 Statutory Rules + Expanded Role Pairs + Cooling-Off)
CREATE TABLE IF NOT EXISTS security_iam.sod_conflict_rules (
    conflict_id                     TEXT PRIMARY KEY,
    risk_domain                     TEXT NOT NULL CHECK (risk_domain IN (
                                        'EXEC_GOVERNANCE', 'CREDIT_COLLATERAL',
                                        'TREASURY_FINANCE_PROC', 'IT_CYBER_IAM', 'SHARIAH_AUDIT'
                                    )),
    enforcement_layer               TEXT NOT NULL CHECK (enforcement_layer IN ('STATIC_IAM', 'DYNAMIC_TXN', 'STATIC_AND_DYNAMIC', 'DYNAMIC_RLS')),
    description                     TEXT NOT NULL,
    threat_vector                   TEXT NOT NULL,
    regulatory_citation             TEXT NOT NULL,
    cooling_off_days                INT NOT NULL DEFAULT 0 CHECK (cooling_off_days >= 0),
    requires_historical_deal_check  BOOLEAN NOT NULL DEFAULT FALSE
);

CREATE TABLE IF NOT EXISTS security_iam.sod_role_conflict_pairs (
    role_a       TEXT NOT NULL REFERENCES security_iam.roles(role_code) ON DELETE RESTRICT,
    role_b       TEXT NOT NULL REFERENCES security_iam.roles(role_code) ON DELETE RESTRICT,
    conflict_id  TEXT NOT NULL REFERENCES security_iam.sod_conflict_rules(conflict_id) ON DELETE RESTRICT,
    PRIMARY KEY (role_a, role_b, conflict_id),
    CHECK (role_a < role_b)
);

CREATE INDEX IF NOT EXISTS idx_sod_pairs_lookup ON security_iam.sod_role_conflict_pairs (role_a, role_b);

-- 3.4 Authoritative HR-Synced Staff Master (SoD anchor is `staff_id`, NOT `user_id`!)
CREATE TABLE IF NOT EXISTS security_iam.staff (
    staff_id                 UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    employee_nip             TEXT NOT NULL UNIQUE,
    full_name                TEXT NOT NULL,
    jurisdiction_code        TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    home_office_code         TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path            extensions.ltree NOT NULL,
    employment_status        TEXT NOT NULL DEFAULT 'PRE_ACTIVE'
        CHECK (employment_status IN ('PRE_ACTIVE','PROBATION_L1','PROBATION_L2','ACTIVE','ON_BLOCK_LEAVE','SUSPENDED','TERMINATED')),
    probation_end_date       DATE,
    block_leave_window       TSTZRANGE CHECK (block_leave_window IS NULL OR NOT isempty(block_leave_window)),
    smr_cert_valid_to        DATE,
    own_and_related_cif_ids  UUID[] NOT NULL DEFAULT '{}'::UUID[],
    has_open_cash_batch      BOOLEAN NOT NULL DEFAULT FALSE,
    joined_on                DATE NOT NULL DEFAULT DATE '2026-01-01',
    terminated_on            DATE,
    created_at               TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

CREATE INDEX IF NOT EXISTS idx_staff_home_path_gist ON security_iam.staff USING GIST (home_org_path);

CREATE OR REPLACE FUNCTION security_iam.fn_sync_staff_org_path()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = security_iam, ref_data, extensions, pg_catalog
AS $$
BEGIN
    SELECT org_path, jurisdiction_code
    INTO NEW.home_org_path, NEW.jurisdiction_code
    FROM ref_data.offices
    WHERE office_code = NEW.home_office_code;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: home_office_code % does not exist.', NEW.home_office_code;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_staff_sync_org_path ON security_iam.staff;
CREATE TRIGGER trg_staff_sync_org_path
    BEFORE INSERT OR UPDATE OF home_office_code ON security_iam.staff
    FOR EACH ROW EXECUTE FUNCTION security_iam.fn_sync_staff_org_path();

-- Immutable HR lifecycle history (probation promotions, Cuti Wajib, transfers, terminations)
CREATE TABLE IF NOT EXISTS security_iam.staff_hr_lifecycle (
    event_id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    staff_id          UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    event_type        TEXT NOT NULL CHECK (event_type IN ('HIRE','PROBATION_L1','PROBATION_L2','CONFIRM_ACTIVE','TRANSFER_OFFICE','BLOCK_LEAVE_START','BLOCK_LEAVE_END','SUSPEND','REINSTATE','TERMINATE','SMR_RENEW')),
    previous_status   TEXT,
    new_status        TEXT NOT NULL,
    effective_window  TSTZRANGE CHECK (effective_window IS NULL OR NOT isempty(effective_window)),
    office_code       TEXT REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    reason_note       TEXT NOT NULL,
    recorded_by_nip   TEXT NOT NULL,
    recorded_at       TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

CREATE OR REPLACE FUNCTION security_iam.fn_block_append_only_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = security_iam, pg_catalog
AS $$
BEGIN
    RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: % cannot be updated or deleted.', TG_TABLE_NAME;
END;
$$;

DROP TRIGGER IF EXISTS trg_staff_hr_lifecycle_immutable ON security_iam.staff_hr_lifecycle;
CREATE TRIGGER trg_staff_hr_lifecycle_immutable
    BEFORE UPDATE OR DELETE ON security_iam.staff_hr_lifecycle
    FOR EACH ROW EXECUTE FUNCTION security_iam.fn_block_append_only_mutation();

-- 3.5 Locked Staff PII Vault + Audit + Verification-Only RPC (extensions.crypt!)
CREATE TABLE IF NOT EXISTS security_iam.staff_pii_vault (
    staff_id              UUID PRIMARY KEY REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    national_id_plain     TEXT NOT NULL, -- Encrypted/tokenized in prod KMS; never granted to runtime/DBA
    mother_maiden_salted  TEXT NOT NULL, -- Salted bcrypt hash via extensions.crypt()
    recorded_at           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);
REVOKE ALL ON security_iam.staff_pii_vault FROM PUBLIC, anon, authenticated, app_core_runtime, dba_maint_group;

CREATE TABLE IF NOT EXISTS security_iam.pii_access_audit (
    audit_id      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    event_ts      TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    actor_uid     UUID,
    active_role   TEXT,
    target_staff  UUID NOT NULL,
    action_type   TEXT NOT NULL,
    match_result  BOOLEAN
);

DROP TRIGGER IF EXISTS trg_pii_access_audit_immutable ON security_iam.pii_access_audit;
CREATE TRIGGER trg_pii_access_audit_immutable
    BEFORE UPDATE OR DELETE ON security_iam.pii_access_audit
    FOR EACH ROW EXECUTE FUNCTION security_iam.fn_block_append_only_mutation();

-- 3.6 Application Users (linked to Supabase Auth / OIDC; ZERO plaintext passwords!)
CREATE TABLE IF NOT EXISTS security_iam.app_users (
    user_id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    auth_provider_uid  UUID UNIQUE, -- Supabase `auth.users.id` (nullable for system/bot actors)
    staff_id           UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    username           TEXT NOT NULL UNIQUE CHECK (char_length(username) BETWEEN 3 AND 64),
    account_purpose    TEXT NOT NULL DEFAULT 'PRIMARY_BUSINESS'
        CHECK (account_purpose IN ('PRIMARY_BUSINESS','SECONDARY_ADMIN_ID','SYSTEM_SERVICE')),
    is_active          BOOLEAN NOT NULL DEFAULT TRUE,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

-- InitPlan-safe session context getters
CREATE OR REPLACE FUNCTION security_iam.current_actor_id()
RETURNS UUID
LANGUAGE sql
STABLE
SET search_path = security_iam, pg_catalog
AS $$
    SELECT NULLIF(current_setting('app.user_id', true), '')::UUID;
$$;

CREATE OR REPLACE FUNCTION security_iam.current_active_role()
RETURNS TEXT
LANGUAGE sql
STABLE
SET search_path = security_iam, pg_catalog
AS $$
    SELECT NULLIF(current_setting('app.active_role', true), '');
$$;

CREATE OR REPLACE FUNCTION security_iam.current_action_code()
RETURNS TEXT
LANGUAGE sql
STABLE
SET search_path = security_iam, pg_catalog
AS $$
    SELECT NULLIF(current_setting('app.action_code', true), '');
$$;

-- Close Fineract self-user update vulnerability (PUT /v1/users/{ownId} tampering!)
CREATE OR REPLACE FUNCTION security_iam.fn_guard_app_user_self_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = security_iam, pg_catalog
AS $$
DECLARE
    v_actor UUID := security_iam.current_actor_id();
BEGIN
    IF v_actor IS NOT NULL AND v_actor = OLD.user_id THEN
        IF NEW.staff_id IS DISTINCT FROM OLD.staff_id
        OR NEW.username IS DISTINCT FROM OLD.username
        OR NEW.auth_provider_uid IS DISTINCT FROM OLD.auth_provider_uid
        OR NEW.account_purpose IS DISTINCT FROM OLD.account_purpose THEN
            RAISE EXCEPTION 'SELF_USER_TAMPER_BLOCKED: user % cannot alter own staff_id, username, auth_provider_uid, or account_purpose.', OLD.user_id;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_app_users_block_self_tamper ON security_iam.app_users;
CREATE TRIGGER trg_app_users_block_self_tamper
    BEFORE UPDATE ON security_iam.app_users
    FOR EACH ROW EXECUTE FUNCTION security_iam.fn_guard_app_user_self_mutation();

-- 3.7 Permanent & Temporary (`Plt`/`Pjs`/`JIT_PAM`) Role Assignments
CREATE TABLE IF NOT EXISTS security_iam.user_role_assignments (
    assignment_id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id                UUID NOT NULL REFERENCES security_iam.app_users(user_id) ON DELETE RESTRICT,
    staff_id               UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    role_code              TEXT NOT NULL REFERENCES security_iam.roles(role_code) ON DELETE RESTRICT,
    scoped_office_code     TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    assignment_type        TEXT NOT NULL CHECK (assignment_type IN ('PERMANENT','PLT_ACTING','PJS_TEMP','JIT_PAM')),
    valid_period           TSTZRANGE NOT NULL CHECK (NOT isempty(valid_period)),
    delegated_from_uid     UUID REFERENCES security_iam.app_users(user_id) ON DELETE RESTRICT,
    approval_ticket_uuid   UUID, -- Audited logical ref to platform_ops (NO physical FK up to T1.3!)
    maker_user_id          UUID NOT NULL REFERENCES security_iam.app_users(user_id) ON DELETE RESTRICT,
    checker_user_id        UUID NOT NULL REFERENCES security_iam.app_users(user_id) ON DELETE RESTRICT,
    status                 TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE','SUSPENDED_FOR_ACTING','REVOKED','EXPIRED')),
    created_at             TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_ura_maker_checker CHECK (maker_user_id <> checker_user_id),
    CONSTRAINT chk_ura_temp_bounded CHECK (
        assignment_type = 'PERMANENT' OR (NOT lower_inf(valid_period) AND NOT upper_inf(valid_period))
    ),
    EXCLUDE USING GIST (
        staff_id WITH =,
        role_code WITH =,
        scoped_office_code WITH =,
        valid_period WITH &&
    ) WHERE (status = 'ACTIVE')
);

CREATE INDEX IF NOT EXISTS idx_ura_staff_active ON security_iam.user_role_assignments (staff_id, status);
CREATE INDEX IF NOT EXISTS idx_ura_user_role ON security_iam.user_role_assignments (user_id, role_code) WHERE status = 'ACTIVE';

-- 3.8 Per-User Overrides (`DENY` ALWAYS wins; gated bounded `ALLOW` <= 30 days)
CREATE TABLE IF NOT EXISTS security_iam.user_permission_overrides (
    override_id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id               UUID NOT NULL REFERENCES security_iam.app_users(user_id) ON DELETE RESTRICT,
    staff_id              UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    effect                TEXT NOT NULL CHECK (effect IN ('DENY', 'ALLOW')),
    override_type         TEXT NOT NULL CHECK (override_type IN ('PERMISSION','OFFICE','ACCOUNT','FORCE_LOCKOUT')),
    target_key            TEXT NOT NULL,
    valid_period          TSTZRANGE NOT NULL CHECK (NOT isempty(valid_period)),
    reason_code           TEXT NOT NULL,
    approval_ticket_uuid  UUID, -- Logical ref only (preserves T1.2 <- T1.3 DAG)
    maker_user_id         UUID NOT NULL REFERENCES security_iam.app_users(user_id) ON DELETE RESTRICT,
    checker_user_id       UUID REFERENCES security_iam.app_users(user_id) ON DELETE RESTRICT,
    is_active             BOOLEAN NOT NULL DEFAULT TRUE,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_allow_only_permission CHECK (effect = 'DENY' OR override_type = 'PERMISSION'),
    CONSTRAINT chk_allow_requires_dual_and_bounds CHECK (
        effect = 'DENY' OR (
            checker_user_id IS NOT NULL
            AND maker_user_id <> checker_user_id
            AND NOT lower_inf(valid_period)
            AND NOT upper_inf(valid_period)
        )
    )
);

CREATE INDEX IF NOT EXISTS idx_upo_staff_active ON security_iam.user_permission_overrides (staff_id, effect, override_type) WHERE is_active = TRUE;

-- 3.9 Restricted Account Registry (Staff Salary, Exec Board, VIP/PEP, Whistleblower)
CREATE TABLE IF NOT EXISTS security_iam.restricted_accounts (
    account_id          UUID PRIMARY KEY,
    restriction_class   TEXT NOT NULL CHECK (restriction_class IN ('STAFF_SALARY','EXECUTIVE_BOARD','VIP_PEP','LEGAL_HOLD','WHISTLEBLOWER')),
    allowed_user_ids    UUID[] NOT NULL DEFAULT '{}'::UUID[],
    allowed_role_codes  TEXT[] NOT NULL DEFAULT ARRAY['AML_OFF','FRD_MGR','INT_AUD']::TEXT[],
    created_at          TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

-- 3.10 JOINT NEON-CARBON SoD, COOLING-OFF, PROBATION & TWO-WAY ALLOW TRIGGERS
CREATE OR REPLACE FUNCTION security_iam.fn_enforce_sod_and_delegation()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = security_iam, ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_user_staff    UUID;
    v_maker_staff   UUID;
    v_checker_staff UUID;
    v_staff         security_iam.staff%ROWTYPE;
    v_role          security_iam.roles%ROWTYPE;
    v_biz_date      DATE;
    v_conflict      TEXT;
    v_is_acting     BOOLEAN;
    v_ov            RECORD;
    v_has_clean_role BOOLEAN;
BEGIN
    -- Always verify staff_id matches app_users.staff_id
    SELECT staff_id INTO v_user_staff FROM security_iam.app_users WHERE user_id = NEW.user_id;
    IF NOT FOUND OR v_user_staff <> NEW.staff_id THEN
        RAISE EXCEPTION 'STAFF_USER_MISMATCH: user_id % does not belong to staff_id %.', NEW.user_id, NEW.staff_id;
    END IF;

    IF NEW.status <> 'ACTIVE' THEN
        RETURN NEW;
    END IF;

    -- Serialize ALL role/override mutations per human employee (`staff_id`)!
    SELECT * INTO v_staff FROM security_iam.staff WHERE staff_id = NEW.staff_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'STAFF_NOT_FOUND: staff_id % not found.', NEW.staff_id;
    END IF;

    SELECT staff_id INTO v_maker_staff   FROM security_iam.app_users WHERE user_id = NEW.maker_user_id;
    SELECT staff_id INTO v_checker_staff FROM security_iam.app_users WHERE user_id = NEW.checker_user_id;
    IF v_maker_staff = v_checker_staff THEN
        RAISE EXCEPTION 'SOD_22_VIOLATION: maker and checker belong to the same human employee (staff_id=%).', v_maker_staff;
    END IF;
    IF NEW.staff_id IN (v_maker_staff, v_checker_staff) THEN
        RAISE EXCEPTION 'SELF_GRANT_BLOCKED: employee % cannot make or approve their own role grant.', NEW.staff_id;
    END IF;

    SELECT * INTO v_role FROM security_iam.roles WHERE role_code = NEW.role_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'ROLE_NOT_FOUND: role % does not exist.', NEW.role_code;
    END IF;

    IF v_staff.employment_status IN ('SUSPENDED', 'TERMINATED') THEN
        RAISE EXCEPTION 'SOD_BLOCK: cannot activate role % for % staff %.', NEW.role_code, v_staff.employment_status, NEW.staff_id;
    END IF;

    IF v_staff.employment_status IN ('PRE_ACTIVE', 'PROBATION_L1', 'PROBATION_L2')
       AND v_role.default_cap IN ('CHECKER', 'APPROVER', 'DUAL_CONTROL', 'ADMIN_JIT') THEN
        RAISE EXCEPTION 'PROBATION_BLOCK: % staff % cannot hold % role %.',
            v_staff.employment_status, NEW.staff_id, v_role.default_cap, NEW.role_code;
    END IF;

    v_biz_date := COALESCE(ref_data.fn_current_business_date(v_staff.jurisdiction_code), CURRENT_DATE);
    IF v_role.requires_smr AND (v_staff.smr_cert_valid_to IS NULL OR v_staff.smr_cert_valid_to < v_biz_date) THEN
        RAISE EXCEPTION 'CERT_BLOCK: role % requires valid SMR certification on business_date %.', NEW.role_code, v_biz_date;
    END IF;

    IF NEW.assignment_type IN ('PLT_ACTING', 'PJS_TEMP') THEN
        IF (upper(NEW.valid_period) - lower(NEW.valid_period)) > make_interval(days => v_role.max_deleg_days) THEN
            RAISE EXCEPTION 'DELEG_BLOCK: delegation exceeds max_deleg_days (%) for role %.', v_role.max_deleg_days, NEW.role_code;
        END IF;
        IF v_staff.has_open_cash_batch AND NEW.scoped_office_code <> v_staff.home_office_code THEN
            RAISE EXCEPTION 'BATCH_LOCK: cannot depute staff % across branches while cash batch is open.', NEW.staff_id;
        END IF;
        IF NEW.delegated_from_uid IS NOT NULL THEN
            SELECT EXISTS (
                SELECT 1 FROM security_iam.user_role_assignments
                WHERE user_id = NEW.delegated_from_uid
                  AND role_code = NEW.role_code
                  AND assignment_type IN ('PLT_ACTING', 'PJS_TEMP')
                  AND status = 'ACTIVE'
                  AND valid_period && NEW.valid_period
            ) INTO v_is_acting;
            IF v_is_acting THEN
                RAISE EXCEPTION 'DELEG_BLOCK: transitive Plt/Pjs sub-delegation prohibited for role %.', NEW.role_code;
            END IF;
        END IF;
    END IF;

    -- Non-concurrent statutory ring-fence (e.g., BUL_UNIT under POJK 17/2024 Pasal 23)
    IF v_role.is_non_concurrent THEN
        SELECT ura.role_code INTO v_conflict
        FROM security_iam.user_role_assignments ura
        WHERE ura.staff_id = NEW.staff_id
          AND ura.assignment_id <> NEW.assignment_id
          AND ura.status = 'ACTIVE'
          AND ura.valid_period && NEW.valid_period
        LIMIT 1;
        IF v_conflict IS NOT NULL THEN
            RAISE EXCEPTION 'NON_CONCURRENT_ROLE_VIOLATION: statutory exclusive role % cannot overlap with %.', NEW.role_code, v_conflict;
        END IF;
    ELSE
        SELECT ura.role_code INTO v_conflict
        FROM security_iam.user_role_assignments ura
        JOIN security_iam.roles r ON r.role_code = ura.role_code
        WHERE ura.staff_id = NEW.staff_id
          AND ura.assignment_id <> NEW.assignment_id
          AND ura.status = 'ACTIVE'
          AND r.is_non_concurrent = TRUE
          AND ura.valid_period && NEW.valid_period
        LIMIT 1;
        IF v_conflict IS NOT NULL THEN
            RAISE EXCEPTION 'NON_CONCURRENT_ROLE_VIOLATION: cannot assign % while staff holds statutory exclusive role %.', NEW.role_code, v_conflict;
        END IF;
    END IF;

    -- Static + Temporal Union SoD + Cooling-Off (SOD-08: 1095 days) across ALL accounts of `staff_id`!
    SELECT p.conflict_id || ' (' || LEAST(NEW.role_code, ura.role_code) || ' x ' || GREATEST(NEW.role_code, ura.role_code) || ')'
      INTO v_conflict
    FROM security_iam.user_role_assignments ura
    JOIN security_iam.sod_role_conflict_pairs p
      ON p.role_a = LEAST(NEW.role_code, ura.role_code)
     AND p.role_b = GREATEST(NEW.role_code, ura.role_code)
    JOIN security_iam.sod_conflict_rules cr ON cr.conflict_id = p.conflict_id
    WHERE ura.staff_id = NEW.staff_id
      AND ura.assignment_id <> NEW.assignment_id
      AND (
          (ura.status = 'ACTIVE' AND ura.valid_period && NEW.valid_period)
          OR (
              cr.cooling_off_days > 0
              AND NOT lower_inf(NEW.valid_period)
              AND ura.valid_period && tstzrange(
                  lower(NEW.valid_period) - make_interval(days => cr.cooling_off_days),
                  CASE WHEN upper_inf(NEW.valid_period) THEN NULL ELSE upper(NEW.valid_period) + make_interval(days => cr.cooling_off_days) END,
                  '[)'
              )
          )
      )
    LIMIT 1;

    IF v_conflict IS NOT NULL THEN
        RAISE EXCEPTION 'HARD_SOD_VIOLATION: toxic/cooling-off conflict on staff_id %: %', NEW.staff_id, v_conflict;
    END IF;

    -- Two-Way Symmetry: verify NEW.role_code does not conflict with existing active ALLOW overrides!
    FOR v_ov IN
        SELECT target_key, valid_period
        FROM security_iam.user_permission_overrides
        WHERE staff_id = NEW.staff_id
          AND effect = 'ALLOW'
          AND override_type = 'PERMISSION'
          AND is_active = TRUE
          AND valid_period && NEW.valid_period
    LOOP
        SELECT EXISTS (
            SELECT 1
            FROM security_iam.role_permissions rp
            JOIN security_iam.roles rr ON rr.role_code = rp.role_code
            WHERE rp.permission_code = v_ov.target_key
              AND NOT (rr.is_non_concurrent AND rp.role_code <> NEW.role_code)
              AND NOT (v_role.is_non_concurrent AND rp.role_code <> NEW.role_code)
              AND NOT EXISTS (
                  SELECT 1 FROM security_iam.sod_role_conflict_pairs p
                  WHERE p.role_a = LEAST(NEW.role_code, rp.role_code)
                    AND p.role_b = GREATEST(NEW.role_code, rp.role_code)
              )
        ) INTO v_has_clean_role;

        IF NOT v_has_clean_role THEN
            RAISE EXCEPTION 'HARD_SOD_VIOLATION: role % conflicts with active temporary ALLOW override % on staff_id %.',
                NEW.role_code, v_ov.target_key, NEW.staff_id;
        END IF;
    END LOOP;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_user_role_assignments_sod ON security_iam.user_role_assignments;
CREATE TRIGGER trg_user_role_assignments_sod
    BEFORE INSERT OR UPDATE ON security_iam.user_role_assignments
    FOR EACH ROW EXECUTE FUNCTION security_iam.fn_enforce_sod_and_delegation();

-- Carbon-hardened trigger for temporary ALLOW overrides
CREATE OR REPLACE FUNCTION security_iam.fn_guard_permission_override()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = security_iam, ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_user_staff    UUID;
    v_maker_staff   UUID;
    v_checker_staff UUID;
    v_staff         security_iam.staff%ROWTYPE;
    v_perm          security_iam.permissions%ROWTYPE;
    v_max_days      INT := 30;
    v_biz_date      DATE;
    v_clean_exists  BOOLEAN;
BEGIN
    SELECT staff_id INTO v_user_staff FROM security_iam.app_users WHERE user_id = NEW.user_id;
    IF NOT FOUND OR v_user_staff <> NEW.staff_id THEN
        RAISE EXCEPTION 'STAFF_USER_MISMATCH: user_id % does not belong to staff_id %.', NEW.user_id, NEW.staff_id;
    END IF;

    IF NEW.effect = 'DENY' OR NEW.is_active = FALSE THEN
        RETURN NEW;
    END IF;

    -- Serialize on human employee
    SELECT * INTO v_staff FROM security_iam.staff WHERE staff_id = NEW.staff_id FOR UPDATE;
    SELECT staff_id INTO v_maker_staff   FROM security_iam.app_users WHERE user_id = NEW.maker_user_id;
    SELECT staff_id INTO v_checker_staff FROM security_iam.app_users WHERE user_id = NEW.checker_user_id;

    IF v_maker_staff = v_checker_staff THEN
        RAISE EXCEPTION 'SOD_22_VIOLATION: ALLOW override maker and checker share staff_id %.', v_maker_staff;
    END IF;
    IF NEW.staff_id IN (v_maker_staff, v_checker_staff) THEN
        RAISE EXCEPTION 'SELF_GRANT_BLOCKED: staff % cannot grant or approve their own ALLOW override.', NEW.staff_id;
    END IF;

    SELECT COALESCE(value_int::INT, 30) INTO v_max_days
    FROM ref_data.system_configurations
    WHERE config_key = 'allow-override-max-days' AND jurisdiction_code = 'GLOBAL';

    IF (upper(NEW.valid_period) - lower(NEW.valid_period)) > make_interval(days => v_max_days) THEN
        RAISE EXCEPTION 'OVERRIDE_BOUNDS_VIOLATION: temporary ALLOW override cannot exceed % days.', v_max_days;
    END IF;

    IF v_staff.employment_status IN ('SUSPENDED','TERMINATED','PRE_ACTIVE','PROBATION_L1') THEN
        RAISE EXCEPTION 'PROBATION_OR_STATUS_BLOCK: cannot grant ALLOW override to % staff %.', v_staff.employment_status, NEW.staff_id;
    END IF;

    SELECT * INTO v_perm FROM security_iam.permissions WHERE permission_code = NEW.target_key;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'PERMISSION_NOT_FOUND: % does not exist.', NEW.target_key;
    END IF;

    IF v_staff.employment_status = 'PROBATION_L2'
       AND v_perm.capability_level IN ('CHECKER','APPROVER','DUAL_CONTROL','ADMIN_JIT','DPS_SIGNOFF') THEN
        RAISE EXCEPTION 'PROBATION_BLOCK: PROBATION_L2 staff % cannot receive elevated ALLOW override %.', NEW.staff_id, NEW.target_key;
    END IF;

    v_biz_date := COALESCE(ref_data.fn_current_business_date(v_staff.jurisdiction_code), CURRENT_DATE);
    IF v_perm.requires_smr AND (v_staff.smr_cert_valid_to IS NULL OR v_staff.smr_cert_valid_to < v_biz_date) THEN
        RAISE EXCEPTION 'CERT_BLOCK: permission % requires valid SMR certification on %.', NEW.target_key, v_biz_date;
    END IF;

    -- Exact role-pair resolution: target permission MUST have at least ONE owning role that has
    -- ZERO SoD or non-concurrency conflicts against ALL active roles & other active ALLOW overrides!
    SELECT EXISTS (
        SELECT 1
        FROM security_iam.role_permissions rp
        JOIN security_iam.roles cand ON cand.role_code = rp.role_code
        WHERE rp.permission_code = NEW.target_key
          AND NOT EXISTS (
              SELECT 1
              FROM security_iam.user_role_assignments ura
              JOIN security_iam.roles held ON held.role_code = ura.role_code
              WHERE ura.staff_id = NEW.staff_id
                AND ura.status = 'ACTIVE'
                AND ura.valid_period && NEW.valid_period
                AND (
                    (cand.is_non_concurrent AND held.role_code <> cand.role_code)
                    OR (held.is_non_concurrent AND held.role_code <> cand.role_code)
                    OR EXISTS (
                        SELECT 1 FROM security_iam.sod_role_conflict_pairs p
                        WHERE p.role_a = LEAST(cand.role_code, held.role_code)
                          AND p.role_b = GREATEST(cand.role_code, held.role_code)
                    )
                )
          )
          AND NOT EXISTS (
              SELECT 1
              FROM security_iam.user_permission_overrides ov
              WHERE ov.staff_id = NEW.staff_id
                AND ov.override_id <> NEW.override_id
                AND ov.effect = 'ALLOW'
                AND ov.override_type = 'PERMISSION'
                AND ov.is_active = TRUE
                AND ov.valid_period && NEW.valid_period
                AND NOT EXISTS (
                    SELECT 1
                    FROM security_iam.role_permissions orp
                    JOIN security_iam.roles orole ON orole.role_code = orp.role_code
                    WHERE orp.permission_code = ov.target_key
                      AND NOT (cand.is_non_concurrent AND orole.role_code <> cand.role_code)
                      AND NOT (orole.is_non_concurrent AND orole.role_code <> cand.role_code)
                      AND NOT EXISTS (
                          SELECT 1 FROM security_iam.sod_role_conflict_pairs p2
                          WHERE p2.role_a = LEAST(cand.role_code, orole.role_code)
                            AND p2.role_b = GREATEST(cand.role_code, orole.role_code)
                      )
                )
          )
    ) INTO v_clean_exists;

    IF NOT v_clean_exists THEN
        RAISE EXCEPTION 'HARD_SOD_VIOLATION: temporary ALLOW for % has no conflict-free owning role for staff_id %.',
            NEW.target_key, NEW.staff_id;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_user_permission_overrides_guard ON security_iam.user_permission_overrides;
CREATE TRIGGER trg_user_permission_overrides_guard
    BEFORE INSERT OR UPDATE ON security_iam.user_permission_overrides
    FOR EACH ROW EXECUTE FUNCTION security_iam.fn_guard_permission_override();

-- 3.11 Effective Permission Evaluator (`DENY` strictly overrides `ALLOW`, `Cuti Wajib` locks out!)
CREATE OR REPLACE FUNCTION security_iam.fn_has_permission(
    p_user_id          UUID,
    p_permission_code  TEXT,
    p_at               TIMESTAMPTZ DEFAULT now()
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SET search_path = security_iam, pg_catalog
AS $$
    WITH actor AS (
        SELECT u.user_id, u.staff_id, u.is_active, s.employment_status, s.block_leave_window
        FROM security_iam.app_users u
        JOIN security_iam.staff s ON s.staff_id = u.staff_id
        WHERE u.user_id = p_user_id
    )
    SELECT COALESCE((
        SELECT
            -- Must be active user & active/probation staff & NOT on Cuti Wajib block leave
            a.is_active
            AND a.employment_status IN ('PROBATION_L1','PROBATION_L2','ACTIVE')
            AND (a.block_leave_window IS NULL OR NOT (p_at <@ a.block_leave_window))
            -- Hard DENY lockout or permission DENY ALWAYS beats ALLOW and roles!
            AND NOT EXISTS (
                SELECT 1 FROM security_iam.user_permission_overrides d
                WHERE d.staff_id = a.staff_id
                  AND d.is_active = TRUE
                  AND d.effect = 'DENY'
                  AND p_at <@ d.valid_period
                  AND (
                      d.override_type = 'FORCE_LOCKOUT'
                      OR (d.override_type = 'PERMISSION' AND d.target_key = p_permission_code)
                  )
            )
            -- Granted by active role assignment OR active bounded ALLOW override
            AND (
                EXISTS (
                    SELECT 1
                    FROM security_iam.user_role_assignments ura
                    JOIN security_iam.role_permissions rp ON rp.role_code = ura.role_code
                    WHERE ura.user_id = a.user_id
                      AND ura.status = 'ACTIVE'
                      AND p_at <@ ura.valid_period
                      AND rp.permission_code = p_permission_code
                )
                OR EXISTS (
                    SELECT 1
                    FROM security_iam.user_permission_overrides ov
                    WHERE ov.user_id = a.user_id
                      AND ov.is_active = TRUE
                      AND ov.effect = 'ALLOW'
                      AND ov.override_type = 'PERMISSION'
                      AND ov.target_key = p_permission_code
                      AND p_at <@ ov.valid_period
                )
            )
        FROM actor a
    ), FALSE);
$$;

-- 3.12 Verification-Only RPC for Mother's Maiden Name (uses `extensions.crypt()` + RLS check!)
CREATE OR REPLACE FUNCTION security_iam.verify_staff_mother_maiden_name(
    p_staff_id   UUID,
    p_candidate  TEXT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = security_iam, extensions, pg_catalog
AS $$
DECLARE
    v_hash  TEXT;
    v_match BOOLEAN := FALSE;
BEGIN
    -- Prevent enumeration: caller must pass RLS visibility on security_iam.staff
    IF NOT EXISTS (SELECT 1 FROM security_iam.staff WHERE staff_id = p_staff_id) THEN
        RETURN FALSE;
    END IF;

    SELECT mother_maiden_salted INTO v_hash
    FROM security_iam.staff_pii_vault
    WHERE staff_id = p_staff_id;

    IF v_hash IS NOT NULL THEN
        v_match := (extensions.crypt(upper(trim(p_candidate)), v_hash) = v_hash);
    END IF;

    INSERT INTO security_iam.pii_access_audit (actor_uid, active_role, target_staff, action_type, match_result)
    VALUES (security_iam.current_actor_id(), security_iam.current_active_role(), p_staff_id, 'VERIFY_MOTHER_MAIDEN_NAME', v_match);

    RETURN v_match;
END;
$$;

REVOKE ALL ON FUNCTION security_iam.verify_staff_mother_maiden_name(UUID, TEXT) FROM PUBLIC, anon, dba_maint_group;
GRANT EXECUTE ON FUNCTION security_iam.verify_staff_mother_maiden_name(UUID, TEXT) TO app_core_runtime, service_role, postgres;

-- ============================================================================
-- 4. TIER T1.3: `platform_ops` — IDEMPOTENCY, $NAU MULTI-GATE, $HIS SHA-256 & OUTBOX
--    (FK -> ref_data, security_iam ONLY. ZERO FKs to business sub-ledgers!)
-- ============================================================================

-- 4.1 Idempotency Claims (<=255 chars, SHA-256 payload check, `attempt_no` retries)
CREATE TABLE IF NOT EXISTS platform_ops.idempotency_claims (
    command_scope    TEXT NOT NULL,
    idempotency_key  TEXT NOT NULL CHECK (char_length(idempotency_key) BETWEEN 1 AND 255),
    request_sha256   CHAR(64) NOT NULL,
    target_ref       TEXT,
    claim_status     TEXT NOT NULL DEFAULT 'IN_FLIGHT'
        CHECK (claim_status IN ('IN_FLIGHT','SUCCEEDED','FAILED_RETRYABLE','FAILED_TERMINAL')),
    attempt_no       INT NOT NULL DEFAULT 1 CHECK (attempt_no >= 1),
    lease_expires_at TIMESTAMPTZ,
    response_status  SMALLINT,
    response_json    JSONB,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at       TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (command_scope, idempotency_key)
);

-- 4.2 Approval Tickets (`$NAU` Staging Queue — NO speculative execution, NO DELETE, CAS version!)
CREATE TABLE IF NOT EXISTS platform_ops.approval_tickets (
    ticket_id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    permission_code            TEXT NOT NULL REFERENCES security_iam.permissions(permission_code) ON DELETE RESTRICT,
    office_code                TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    target_schema              TEXT NOT NULL,
    target_table               TEXT NOT NULL,
    target_id                  TEXT,
    expected_aggregate_version BIGINT,
    payload_json               JSONB NOT NULL,
    payload_sha256             CHAR(64) NOT NULL,
    captured_business_date     DATE NOT NULL,
    captured_epoch_no          BIGINT NOT NULL CHECK (captured_epoch_no >= 1),
    required_eyes              SMALLINT NOT NULL DEFAULT 4 CHECK (required_eyes IN (2, 4, 6, 8)),
    requires_dps_signoff       BOOLEAN NOT NULL DEFAULT FALSE,
    requires_independent_risk  BOOLEAN NOT NULL DEFAULT FALSE,
    requires_dual_custody      BOOLEAN NOT NULL DEFAULT FALSE,
    maker_user_id              UUID NOT NULL REFERENCES security_iam.app_users(user_id) ON DELETE RESTRICT,
    maker_staff_id             UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    status                     TEXT NOT NULL DEFAULT 'AWAITING_APPROVAL'
        CHECK (status IN ('AWAITING_APPROVAL','EXECUTING','APPROVED_EXECUTED','REJECTED','CANCELLED_BY_MAKER')),
    version                    BIGINT NOT NULL DEFAULT 1 CHECK (version >= 1),
    created_at                 TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                 TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

-- Defeat Fineract's JSON key-reordering duplicate pending submission flood!
CREATE UNIQUE INDEX IF NOT EXISTS uq_approval_pending_dedup
    ON platform_ops.approval_tickets (permission_code, target_schema, target_table, COALESCE(target_id, ''), payload_sha256)
    WHERE status = 'AWAITING_APPROVAL';

CREATE OR REPLACE FUNCTION platform_ops.fn_block_ticket_delete()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = platform_ops, pg_catalog
AS $$
BEGIN
    RAISE EXCEPTION 'NO_AUDIT_ERASURE: deleting from platform_ops.% is strictly forbidden.', TG_TABLE_NAME;
END;
$$;

DROP TRIGGER IF EXISTS trg_approval_tickets_no_delete ON platform_ops.approval_tickets;
CREATE TRIGGER trg_approval_tickets_no_delete
    BEFORE DELETE ON platform_ops.approval_tickets
    FOR EACH ROW EXECUTE FUNCTION platform_ops.fn_block_ticket_delete();

-- Multi-Gate Independent Votes (4/6/8-Eyes + Risk + DPS + Dual Custody)
CREATE TABLE IF NOT EXISTS platform_ops.approval_ticket_votes (
    vote_id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ticket_id       UUID NOT NULL REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    gate_type       TEXT NOT NULL CHECK (gate_type IN ('CHECKER','APPROVER','INDEPENDENT_RISK','DPS_SIGNOFF','DUAL_CUSTODY')),
    decision        TEXT NOT NULL CHECK (decision IN ('APPROVE','REJECT')),
    voter_user_id   UUID NOT NULL REFERENCES security_iam.app_users(user_id) ON DELETE RESTRICT,
    voter_staff_id  UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    voter_role_code TEXT NOT NULL REFERENCES security_iam.roles(role_code) ON DELETE RESTRICT,
    rationale       TEXT,
    voted_at        TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (ticket_id, voter_staff_id) -- One human employee may satisfy AT MOST ONE gate per ticket!
);

CREATE OR REPLACE FUNCTION platform_ops.fn_guard_approval_ticket_vote()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = platform_ops, security_iam, pg_catalog
AS $$
DECLARE
    v_ticket       platform_ops.approval_tickets%ROWTYPE;
    v_voter_staff  UUID;
BEGIN
    -- Lock parent ticket row to serialize concurrent multi-gate voting!
    SELECT * INTO v_ticket
    FROM platform_ops.approval_tickets
    WHERE ticket_id = NEW.ticket_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'TICKET_NOT_FOUND: ticket % does not exist.', NEW.ticket_id;
    END IF;
    IF v_ticket.status <> 'AWAITING_APPROVAL' THEN
        RAISE EXCEPTION 'TICKET_NOT_OPEN: cannot vote on ticket % in status %.', NEW.ticket_id, v_ticket.status;
    END IF;

    SELECT staff_id INTO v_voter_staff FROM security_iam.app_users WHERE user_id = NEW.voter_user_id;
    IF NOT FOUND OR v_voter_staff <> NEW.voter_staff_id THEN
        RAISE EXCEPTION 'STAFF_USER_MISMATCH: voter_user_id % does not match voter_staff_id %.', NEW.voter_user_id, NEW.voter_staff_id;
    END IF;

    IF NEW.voter_staff_id = v_ticket.maker_staff_id THEN
        RAISE EXCEPTION 'MAKER_CANNOT_VOTE: human employee % created ticket % and cannot vote on it.', NEW.voter_staff_id, NEW.ticket_id;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_approval_ticket_votes_guard ON platform_ops.approval_ticket_votes;
CREATE TRIGGER trg_approval_ticket_votes_guard
    BEFORE INSERT ON platform_ops.approval_ticket_votes
    FOR EACH ROW EXECUTE FUNCTION platform_ops.fn_guard_approval_ticket_vote();

DROP TRIGGER IF EXISTS trg_approval_ticket_votes_immutable ON platform_ops.approval_ticket_votes;
CREATE TRIGGER trg_approval_ticket_votes_immutable
    BEFORE UPDATE OR DELETE ON platform_ops.approval_ticket_votes
    FOR EACH ROW EXECUTE FUNCTION platform_ops.fn_block_ticket_delete();

-- Atomic CAS Claim Function (fixes Fineract double-checker execution race!)
CREATE OR REPLACE FUNCTION platform_ops.fn_claim_ticket_for_execution(
    p_ticket_id        UUID,
    p_expected_version BIGINT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SET search_path = platform_ops, pg_catalog
AS $$
DECLARE
    v_ticket       platform_ops.approval_tickets%ROWTYPE;
    v_approve_cnt  INT;
    v_has_risk     BOOLEAN;
    v_has_dps      BOOLEAN;
    v_has_custody  BOOLEAN;
    v_needed_votes INT;
    v_rows         INT;
BEGIN
    SELECT * INTO v_ticket
    FROM platform_ops.approval_tickets
    WHERE ticket_id = p_ticket_id
    FOR UPDATE;

    IF NOT FOUND OR v_ticket.status <> 'AWAITING_APPROVAL' OR v_ticket.version <> p_expected_version THEN
        RETURN FALSE;
    END IF;

    SELECT
        COUNT(*) FILTER (WHERE decision = 'APPROVE'),
        COALESCE(BOOL_OR(gate_type = 'INDEPENDENT_RISK' AND decision = 'APPROVE'), FALSE),
        COALESCE(BOOL_OR(gate_type = 'DPS_SIGNOFF'      AND decision = 'APPROVE'), FALSE),
        COALESCE(BOOL_OR(gate_type = 'DUAL_CUSTODY'     AND decision = 'APPROVE'), FALSE)
    INTO v_approve_cnt, v_has_risk, v_has_dps, v_has_custody
    FROM platform_ops.approval_ticket_votes
    WHERE ticket_id = p_ticket_id;

    -- 2-Eyes = maker only (0 votes), 4-Eyes = maker + 1 voter, 6-Eyes = maker + 2 voters, 8-Eyes = maker + 3 voters
    v_needed_votes := GREATEST((v_ticket.required_eyes / 2) - 1, 0);

    IF v_approve_cnt < v_needed_votes THEN
        RAISE EXCEPTION 'QUORUM_NOT_MET: ticket % requires % approvals, has %.', p_ticket_id, v_needed_votes, v_approve_cnt;
    END IF;
    IF v_ticket.requires_independent_risk AND NOT v_has_risk THEN
        RAISE EXCEPTION 'MISSING_RISK_GATE: ticket % requires INDEPENDENT_RISK approval.', p_ticket_id;
    END IF;
    IF v_ticket.requires_dps_signoff AND NOT v_has_dps THEN
        RAISE EXCEPTION 'MISSING_DPS_GATE: ticket % requires DPS_SIGNOFF approval (POJK 2/2024).', p_ticket_id;
    END IF;
    IF v_ticket.requires_dual_custody AND NOT v_has_custody THEN
        RAISE EXCEPTION 'MISSING_DUAL_CUSTODY_GATE: ticket % requires DUAL_CUSTODY approval.', p_ticket_id;
    END IF;

    UPDATE platform_ops.approval_tickets
    SET status = 'EXECUTING', version = version + 1, updated_at = clock_timestamp()
    WHERE ticket_id = p_ticket_id
      AND status = 'AWAITING_APPROVAL'
      AND version = p_expected_version;
    GET DIAGNOSTICS v_rows = ROW_COUNT;

    RETURN (v_rows = 1);
END;
$$;

-- 4.3 Per-Stream Hash-Chained Command Audit Log (`$HIS` — zero chain forks, parallel across branches!)
CREATE TABLE IF NOT EXISTS platform_ops.audit_chain_heads (
    stream_key   TEXT PRIMARY KEY,
    last_seq     BIGINT NOT NULL DEFAULT 0 CHECK (last_seq >= 0),
    last_hash    CHAR(64) NOT NULL DEFAULT repeat('0', 64),
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

CREATE TABLE IF NOT EXISTS platform_ops.command_audit_log (
    audit_id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    stream_key       TEXT NOT NULL REFERENCES platform_ops.audit_chain_heads(stream_key) ON DELETE RESTRICT,
    stream_seq       BIGINT NOT NULL CHECK (stream_seq >= 1),
    prev_hash        CHAR(64) NOT NULL,
    row_hash         CHAR(64) NOT NULL,
    ticket_id        UUID REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    actor_user_id    UUID REFERENCES security_iam.app_users(user_id) ON DELETE RESTRICT,
    actor_staff_id   UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    action_code      TEXT NOT NULL,
    target_schema    TEXT NOT NULL,
    target_table     TEXT NOT NULL,
    target_id        TEXT,
    business_date    DATE NOT NULL,
    before_json      JSONB,
    after_json       JSONB,
    recorded_at      TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (stream_key, stream_seq)
);

DROP TRIGGER IF EXISTS trg_command_audit_log_immutable ON platform_ops.command_audit_log;
CREATE TRIGGER trg_command_audit_log_immutable
    BEFORE UPDATE OR DELETE ON platform_ops.command_audit_log
    FOR EACH ROW EXECUTE FUNCTION platform_ops.fn_block_ticket_delete();

CREATE OR REPLACE FUNCTION platform_ops.fn_append_command_audit(
    p_stream_key      TEXT,
    p_ticket_id       UUID,
    p_actor_user_id   UUID,
    p_actor_staff_id  UUID,
    p_action_code     TEXT,
    p_target_schema   TEXT,
    p_target_table    TEXT,
    p_target_id       TEXT,
    p_business_date   DATE,
    p_before_json     JSONB,
    p_after_json      JSONB
)
RETURNS TABLE(audit_id BIGINT, stream_seq BIGINT, row_hash CHAR(64))
LANGUAGE plpgsql
SET search_path = platform_ops, extensions, pg_catalog
AS $$
DECLARE
    v_prev_hash CHAR(64);
    v_new_seq   BIGINT;
    v_new_hash  CHAR(64);
    v_audit_id  BIGINT;
BEGIN
    INSERT INTO platform_ops.audit_chain_heads (stream_key)
    VALUES (p_stream_key)
    ON CONFLICT (stream_key) DO NOTHING;

    -- Lock ONLY this stream's head row (parallel across branches, zero chain forks!)
    UPDATE platform_ops.audit_chain_heads
    SET last_seq = last_seq + 1, updated_at = clock_timestamp()
    WHERE stream_key = p_stream_key
    RETURNING last_seq, last_hash INTO v_new_seq, v_prev_hash;

    v_new_hash := encode(
        extensions.digest(
            convert_to(
                p_stream_key || '|' || v_new_seq::TEXT || '|' || v_prev_hash || '|' ||
                COALESCE(p_action_code, '') || '|' || COALESCE(p_target_schema, '') || '|' ||
                COALESCE(p_target_table, '') || '|' || COALESCE(p_target_id, '') || '|' ||
                COALESCE(p_business_date::TEXT, '') || '|' ||
                COALESCE(p_after_json::TEXT, ''),
                'UTF8'
            ),
            'sha256'
        ),
        'hex'
    );

    UPDATE platform_ops.audit_chain_heads
    SET last_hash = v_new_hash
    WHERE stream_key = p_stream_key;

    INSERT INTO platform_ops.command_audit_log (
        stream_key, stream_seq, prev_hash, row_hash, ticket_id,
        actor_user_id, actor_staff_id, action_code, target_schema,
        target_table, target_id, business_date, before_json, after_json
    ) VALUES (
        p_stream_key, v_new_seq, v_prev_hash, v_new_hash, p_ticket_id,
        p_actor_user_id, p_actor_staff_id, p_action_code, p_target_schema,
        p_target_table, p_target_id, p_business_date, p_before_json, p_after_json
    )
    RETURNING command_audit_log.audit_id INTO v_audit_id;

    RETURN QUERY SELECT v_audit_id, v_new_seq, v_new_hash;
END;
$$;

-- 4.4 Transactional Outbox (fixes Fineract missing UNIQUE idempotency_key!)
CREATE TABLE IF NOT EXISTS platform_ops.outbox_event_config (
    event_type   TEXT PRIMARY KEY,
    is_enabled   BOOLEAN NOT NULL DEFAULT TRUE,
    topic_name   TEXT NOT NULL,
    description  TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS platform_ops.outbox_events (
    event_id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    idempotency_key  TEXT NOT NULL UNIQUE,
    event_type       TEXT NOT NULL,
    aggregate_schema TEXT NOT NULL,
    aggregate_id     TEXT NOT NULL,
    payload_json     JSONB NOT NULL,
    delivery_status  TEXT NOT NULL DEFAULT 'PENDING' CHECK (delivery_status IN ('PENDING','PUBLISHED','FAILED_RETRY','DEAD_LETTER')),
    attempts         INT NOT NULL DEFAULT 0,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    published_at     TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_outbox_pending ON platform_ops.outbox_events (delivery_status, created_at) WHERE delivery_status IN ('PENDING','FAILED_RETRY');

-- ============================================================================
-- 5. TIER T1.4: `doc_registry` — WORM METADATA CATALOG (ZERO BYTEA / BLOBS!)
--    Replaces Fineract `m_image` (2E.1) + enforces PII vs 10-yr WORM separation
-- ============================================================================

CREATE TABLE IF NOT EXISTS doc_registry.retention_policies (
    policy_code         TEXT PRIMARY KEY,
    jurisdiction_code   TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    retention_class     TEXT NOT NULL CHECK (retention_class IN ('CLASS_KYC_PII','CLASS_CONTRACT_AKAD','CLASS_FINANCIAL_ARCHIVE','CLASS_SHARIAH_FATWA','CLASS_AUDIT_LOG')),
    retention_years     SMALLINT NOT NULL CHECK (retention_years BETWEEN 1 AND 50),
    worm_mode           TEXT NOT NULL CHECK (worm_mode IN ('COMPLIANCE','GOVERNANCE','ERASABLE_AFTER_EXPIRY')),
    statutory_citation  TEXT NOT NULL,
    -- Privacy vs WORM Collision Firewall (Research #4 §3.3!)
    CONSTRAINT chk_kyc_pii_not_compliance_worm CHECK (
        NOT (retention_class = 'CLASS_KYC_PII' AND worm_mode = 'COMPLIANCE')
    )
);

INSERT INTO doc_registry.retention_policies (policy_code, jurisdiction_code, retention_class, retention_years, worm_mode, statutory_citation)
VALUES
    ('ID_KYC_5Y',     'ID', 'CLASS_KYC_PII',           5,  'ERASABLE_AFTER_EXPIRY', 'POJK 8/2023 (APUPPT 5y post-relationship) + UU PDP 27/2022'),
    ('ID_AKAD_10Y',   'ID', 'CLASS_CONTRACT_AKAD',     10, 'COMPLIANCE',            'UU 8/1997 & UU KUP Pasal 28(11) — 10-year archive'),
    ('ID_FIN_10Y',    'ID', 'CLASS_FINANCIAL_ARCHIVE', 10, 'COMPLIANCE',            'UU 8/1997 — Financial ledgers & vouchers'),
    ('ID_FATWA_25Y',  'ID', 'CLASS_SHARIAH_FATWA',     25, 'COMPLIANCE',            'POJK 2/2024 — DPS Opini Syariah permanent evidence'),
    ('MY_FIN_7Y',     'MY', 'CLASS_FINANCIAL_ARCHIVE', 7,  'COMPLIANCE',            'Companies Act 2016 s.245 & LHDN PR 4/2000'),
    ('SA_AML_10Y',    'SA', 'CLASS_CONTRACT_AKAD',     10, 'COMPLIANCE',            'SAMA AML Law Royal Decree M/20 Art. 12')
ON CONFLICT (policy_code) DO NOTHING;

CREATE TABLE IF NOT EXISTS doc_registry.documents (
    document_id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    jurisdiction_code      TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    office_code            TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    policy_code            TEXT NOT NULL REFERENCES doc_registry.retention_policies(policy_code) ON DELETE RESTRICT,
    entity_schema          TEXT NOT NULL,
    entity_ref_id          TEXT NOT NULL,
    doc_type               TEXT NOT NULL, -- e.g., 'AKAD_MURABAHAH', 'SHM_CERT', 'LPA_APPRAISAL', 'DPS_OPINI', 'SK_PLT'
    storage_bucket         TEXT NOT NULL,
    storage_uri            TEXT NOT NULL,
    s3_object_version_id   TEXT NOT NULL,
    mime_type              TEXT NOT NULL,
    byte_size              BIGINT NOT NULL CHECK (byte_size > 0),
    sha256_hex             CHAR(64) NOT NULL CHECK (sha256_hex ~ '^[0-9a-f]{64}$'),
    rfc3161_timestamp_token TEXT,
    pii_tokenized          BOOLEAN NOT NULL DEFAULT FALSE,
    retention_until        DATE NOT NULL,
    legal_hold             BOOLEAN NOT NULL DEFAULT FALSE,
    uploaded_by_uid        UUID NOT NULL REFERENCES security_iam.app_users(user_id) ON DELETE RESTRICT,
    verified_by_uid        UUID REFERENCES security_iam.app_users(user_id) ON DELETE RESTRICT,
    approval_ticket_id     UUID REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    created_at             TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_doc_verifier_distinct CHECK (verified_by_uid IS NULL OR verified_by_uid <> uploaded_by_uid)
);

CREATE OR REPLACE FUNCTION doc_registry.fn_guard_document_delete()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = doc_registry, ref_data, pg_catalog
AS $$
DECLARE
    v_biz_date DATE := COALESCE(ref_data.fn_current_business_date(OLD.jurisdiction_code), CURRENT_DATE);
BEGIN
    IF OLD.legal_hold THEN
        RAISE EXCEPTION 'WORM_LEGAL_HOLD: document % is under active legal hold and cannot be deleted.', OLD.document_id;
    END IF;
    IF OLD.retention_until > v_biz_date THEN
        RAISE EXCEPTION 'WORM_RETENTION_ACTIVE: document % retained until % (business_date=%).',
            OLD.document_id, OLD.retention_until, v_biz_date;
    END IF;
    RETURN OLD;
END;
$$;

DROP TRIGGER IF EXISTS trg_documents_guard_delete ON doc_registry.documents;
CREATE TRIGGER trg_documents_guard_delete
    BEFORE DELETE ON doc_registry.documents
    FOR EACH ROW EXECUTE FUNCTION doc_registry.fn_guard_document_delete();

CREATE TABLE IF NOT EXISTS doc_registry.document_access_log (
    access_id      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    document_id    UUID NOT NULL REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    actor_uid      UUID REFERENCES security_iam.app_users(user_id) ON DELETE RESTRICT,
    action_type    TEXT NOT NULL CHECK (action_type IN ('VIEW_METADATA','DOWNLOAD_PRESIGNED','VERIFY_HASH','LEGAL_HOLD_SET','LEGAL_HOLD_RELEASE')),
    accessed_at    TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

DROP TRIGGER IF EXISTS trg_doc_access_log_immutable ON doc_registry.document_access_log;
CREATE TRIGGER trg_doc_access_log_immutable
    BEFORE UPDATE OR DELETE ON doc_registry.document_access_log
    FOR EACH ROW EXECUTE FUNCTION security_iam.fn_block_append_only_mutation();

-- ============================================================================
-- 6. ENABLE + FORCE RLS ON ALL NEW TABLES + REAL `app_core_runtime` POLICIES
--    (InitPlan `(SELECT ...)` wrapping mandatory for PG 17 performance!)
-- ============================================================================
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT schemaname, tablename
        FROM pg_tables
        WHERE schemaname IN ('ref_data', 'security_iam', 'platform_ops', 'doc_registry')
    LOOP
        EXECUTE format('ALTER TABLE %I.%I ENABLE ROW LEVEL SECURITY;', r.schemaname, r.tablename);
        EXECUTE format('ALTER TABLE %I.%I FORCE ROW LEVEL SECURITY;', r.schemaname, r.tablename);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON %I.%I;', r.schemaname, r.tablename);
        EXECUTE format(
            'CREATE POLICY backend_full_access ON %I.%I FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);',
            r.schemaname, r.tablename
        );
    END LOOP;
END;
$$;

-- Runtime SELECT grants on reference catalogs & helper tables needed by RLS
GRANT SELECT ON ALL TABLES IN SCHEMA ref_data TO app_core_runtime;
GRANT SELECT ON
    security_iam.roles,
    security_iam.role_handbook,
    security_iam.role_translations,
    security_iam.v_roles_encyclopedia,
    security_iam.permissions,
    security_iam.role_permissions,
    security_iam.sod_conflict_rules,
    security_iam.sod_role_conflict_pairs,
    security_iam.staff,
    security_iam.app_users,
    security_iam.user_role_assignments,
    security_iam.user_permission_overrides,
    security_iam.restricted_accounts
TO app_core_runtime;

-- Ensure locked vault stays 100% revoked!
REVOKE ALL ON security_iam.staff_pii_vault FROM PUBLIC, anon, authenticated, app_core_runtime, dba_maint_group;

-- Runtime read policies on ref_data (read-only catalogs)
DO $$
DECLARE
    t TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY[
        'jurisdictions','currencies','legal_entities','offices','business_dates',
        'system_configurations','working_days','holidays','holiday_offices',
        'calendars_hijri_gregorian','code_sets','code_values','funding_sources',
        'payment_methods','account_number_formats','tax_components',
        'tax_component_rates','tax_groups','tax_group_mappings',
        'benchmark_rates','benchmark_rate_periods','credit_bureau_registry',
        'shariah_fatwa_registry'
    ] LOOP
        EXECUTE format('DROP POLICY IF EXISTS runtime_read_ref ON ref_data.%I;', t);
        EXECUTE format(
            'CREATE POLICY runtime_read_ref ON ref_data.%I FOR SELECT TO app_core_runtime USING (true);',
            t
        );
    END LOOP;
END;
$$;

-- Runtime read policies on IAM metadata tables (required for RLS subqueries to evaluate)
DO $$
DECLARE
    t TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY[
        'roles','role_handbook','role_translations','permissions','role_permissions',
        'sod_conflict_rules','sod_role_conflict_pairs','app_users',
        'user_role_assignments','user_permission_overrides','restricted_accounts'
    ] LOOP
        EXECUTE format('DROP POLICY IF EXISTS runtime_read_iam_meta ON security_iam.%I;', t);
        EXECUTE format(
            'CREATE POLICY runtime_read_iam_meta ON security_iam.%I FOR SELECT TO app_core_runtime USING (true);',
            t
        );
    END LOOP;
END;
$$;

-- Non-recursive SECURITY DEFINER helper so RLS on `security_iam.staff` never self-recurses!
CREATE OR REPLACE FUNCTION security_iam.fn_current_actor_is_active()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = security_iam, pg_catalog
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM security_iam.app_users au
        JOIN security_iam.staff me ON me.staff_id = au.staff_id
        WHERE au.user_id = security_iam.current_actor_id()
          AND au.is_active = TRUE
          AND me.employment_status IN ('PROBATION_L1', 'PROBATION_L2', 'ACTIVE')
          AND (me.block_leave_window IS NULL OR NOT (now() <@ me.block_leave_window))
          AND NOT EXISTS (
              SELECT 1 FROM security_iam.user_permission_overrides d
              WHERE d.staff_id = me.staff_id
                AND d.is_active = TRUE
                AND d.effect = 'DENY'
                AND d.override_type = 'FORCE_LOCKOUT'
                AND now() <@ d.valid_period
          )
    );
$$;
REVOKE ALL ON FUNCTION security_iam.fn_current_actor_is_active() FROM PUBLIC, anon, dba_maint_group;
GRANT EXECUTE ON FUNCTION security_iam.fn_current_actor_is_active() TO app_core_runtime, service_role, postgres;

-- REAL RESTRICTIVE + PERMISSIVE InitPlan FORCE RLS ON `security_iam.staff`!
-- R1: Block unset actor, suspended/terminated, active Cuti Wajib, or FORCE_LOCKOUT
DROP POLICY IF EXISTS r_staff_active_not_on_leave ON security_iam.staff;
CREATE POLICY r_staff_active_not_on_leave ON security_iam.staff
AS RESTRICTIVE FOR ALL TO app_core_runtime
USING (
    (SELECT security_iam.fn_current_actor_is_active())
);

-- R2: Explicit per-user DENY OFFICE override
DROP POLICY IF EXISTS r_staff_explicit_deny_office ON security_iam.staff;
CREATE POLICY r_staff_explicit_deny_office ON security_iam.staff
AS RESTRICTIVE FOR ALL TO app_core_runtime
USING (
    NOT EXISTS (
        SELECT 1
        FROM security_iam.user_permission_overrides d
        WHERE d.user_id = (SELECT security_iam.current_actor_id())
          AND d.is_active = TRUE
          AND d.effect = 'DENY'
          AND d.override_type = 'OFFICE'
          AND d.target_key = security_iam.staff.home_office_code
          AND now() <@ d.valid_period
    )
);

-- P1: Hierarchical Office Scoping (EXACT_OFFICE / SUBTREE / INSTITUTION_WIDE via ltree + Plt tstzrange)
DROP POLICY IF EXISTS p_staff_hierarchical_scope ON security_iam.staff;
CREATE POLICY p_staff_hierarchical_scope ON security_iam.staff
AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (
    EXISTS (
        SELECT 1
        FROM security_iam.user_role_assignments ura
        JOIN security_iam.roles r     ON r.role_code = ura.role_code
        JOIN ref_data.offices ou      ON ou.office_code = ura.scoped_office_code
        WHERE ura.user_id = (SELECT security_iam.current_actor_id())
          AND ura.role_code = (SELECT security_iam.current_active_role())
          AND ura.status = 'ACTIVE'
          AND now() <@ ura.valid_period
          AND (
              r.default_scope = 'INSTITUTION_WIDE'
              OR (r.default_scope = 'SUBTREE'      AND security_iam.staff.home_org_path <@ ou.org_path)
              OR (r.default_scope = 'EXACT_OFFICE' AND security_iam.staff.home_org_path =  ou.org_path)
          )
    )
);

-- Grant SELECT on `v_roles_encyclopedia` & runtime safe views
GRANT SELECT ON security_iam.v_roles_encyclopedia TO app_core_runtime, postgres, service_role;

COMMIT;
