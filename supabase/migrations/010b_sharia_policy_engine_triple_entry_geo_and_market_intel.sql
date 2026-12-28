-- ============================================================================
-- SLICE 010b: MULTI-MADHHAB SHARIA POLICY ENGINE + TWO-TIER RIBAWI/ZAKAT
--             TAXONOMY + SHARIA TRIPLE-ENTRY JURISTIC STATE MACHINE
--             + 4-COUNTRY GEO CROSSWALK & FUNCTIONAL ROLES
--             + SCHEMA #18 `market_intel` (T0.5 MARKET DATA HUB)
--             (PostgreSQL 17.12 | Two-Round Neon + Carbon Red-Team Hardened!)
--
-- Source Decisions:
--   - docs/FINERACT_TO_SUPABASE_DECISIONS.md (Post-Research Upgrade Queue 1-7)
--   - Researches/temp_Multi-Madhhab Sharia Policy Engine.txt (Parts 1-4)
--   - Round 1 Architect Audit + Round 2 Adversarial Red-Team (18/18 Fixes!)
--
-- Strict 18-Schema Acyclic DAG (ZERO upward FKs; ZERO accounting->T3 FKs):
--   T0   `ref_data`     -> `ref_data` ONLY (+14 new tables)
--   T0.5 `market_intel` -> `market_intel`, `ref_data` ONLY (4 new tables)
--   T1   `accounting`   -> `accounting`, `ref_data` ONLY (FK to juristic_posting_templates)
--   T1   `party`        -> `party`, `ref_data`, `security_iam`, `platform_ops`, `doc_registry`
--   T3.3 `trade_asset`  -> downward FKs including `accounting.gl_journal_batches` (+2 tables)
--   T5   `reporting`    -> `v_id_customer_slik_geography WITH (security_invoker = true)`
--
-- Non-Negotiable Engineering Laws:
--   - ZERO `CREATE TYPE ... AS ENUM` in `public` (100% pure TEXT + CHECK).
--   - ZERO FLOAT for money or rates (strict BIGINT minor units & integer bps).
--   - Every DATERANGE enforces `CHECK (NOT isempty(effective_period))`.
--   - Every policy/transition jsonpath MUST begin with `strict ` (blocks PG17
--     `lax` array-unwrapping & `null != "X"` bypasses!).
--   - Bidirectional deferred Sharia Triple-Entry across ALL 11 verified 003 COA
--     accounts (`141100-141400, 131100, 132100, 127200, 214100-214200, 916100,
--     926100`), with reversal sign-swap parity & EXT_MY/EXT_SA IFRS-16 delta guard.
--   - Omar's exact solar Zakat math: `CEIL(base * lunar_bps * fiscal_days / (10000 * lunar_days))`
--     (default 365.25/354 = 2.579449% ~ 258 bps, الاحتياط لحق الفقراء!).
--   - `ENABLE + FORCE RLS` + Arabic COMMENTs on EVERY new table.
--   - Charitable penalty account 262100 = صندوق الأموال الخيرية (Dana Kebajikan).
-- ============================================================================

BEGIN;

-- ============================================================================
-- SECTION 0: SCHEMA #18 `market_intel` (Tier T0.5 — Market Data Hub)
-- ============================================================================
CREATE SCHEMA IF NOT EXISTS market_intel;
COMMENT ON SCHEMA market_intel IS
    'الطبقة T0.5 (Schema #18 — مركز البيانات السوقية والاستخبارات الخارجية MDH): مصدر وحيد معزول لأسعار الذهب والعملات، فحص الأسهم والصكوك الشرعية (POJK 8/2025 وAAOIFI SS 21/62)، ومؤشرات الأراضي بمالانغ وBPS الكلية؛ مفاتيحها الأجنبية هابطة نحو T0 ref_data فقط مع حظر تسرب البيانات التجريبية DEMO_SYNTHETIC إلى التقييمات الحية عبر RESTRICTIVE RLS.';

REVOKE ALL ON SCHEMA market_intel FROM PUBLIC, anon, dba_maint_group;
GRANT USAGE ON SCHEMA market_intel TO app_core_runtime, postgres, service_role;

-- ============================================================================
-- SECTION 1 (PART A): T0 `ref_data` — MULTI-MADHHAB SHARIA POLICY ENGINE
--                     & 4-LENS SHARIA VALIDITY STATE MACHINE
-- ============================================================================

-- 1.1 `ref_data.sharia_policy_profiles` (4 Classical Madhhabs + 4 Regulators)
CREATE TABLE IF NOT EXISTS ref_data.sharia_policy_profiles (
    profile_code         TEXT PRIMARY KEY CHECK (profile_code ~ '^[A-Z0-9_]+$'),
    authority_kind       TEXT NOT NULL CHECK (authority_kind IN (
                             'CLASSICAL_MADHHAB', 'NATIONAL_REGULATOR',
                             'INTERNATIONAL_STANDARD', 'INSTITUTIONAL_SSB'
                         )),
    country_iso2         TEXT REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    base_madhhab_code    TEXT REFERENCES ref_data.sharia_policy_profiles(profile_code) ON DELETE RESTRICT,
    display_name         TEXT NOT NULL,
    governance_framework TEXT NOT NULL,
    is_active            BOOLEAN NOT NULL DEFAULT TRUE,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_profile_no_self_base CHECK (base_madhhab_code IS NULL OR base_madhhab_code <> profile_code)
);

COMMENT ON TABLE ref_data.sharia_policy_profiles IS
    'ملفات المرجعيات الفقهية والتنظيمية (المذاهب الأربعة + DSN-MUI/OJK وBNM SAC وSAMA وAAOIFI): تفصل الحكم المذهبي والتنظيمي عن كود SQL الجامد لتمكين التعدد الدولي والمذهبي.';

INSERT INTO ref_data.sharia_policy_profiles (
    profile_code, authority_kind, country_iso2, base_madhhab_code, display_name, governance_framework
) VALUES
    ('CLASSICAL_HANAFI',  'CLASSICAL_MADHHAB',      NULL, NULL,               'Classical Hanafi School (المذهب الحنفي)',          'Classical Hanafi Usul & Muamalat'),
    ('CLASSICAL_MALIKI',  'CLASSICAL_MADHHAB',      NULL, NULL,               'Classical Maliki School (المذهب المالكي)',         'Classical Maliki Usul & Muamalat'),
    ('CLASSICAL_SHAFII',  'CLASSICAL_MADHHAB',      NULL, NULL,               'Classical Shafi''i School (المذهب الشافعي)',       'Classical Shafi''i Al-Jadid Usul & Muamalat'),
    ('CLASSICAL_HANBALI', 'CLASSICAL_MADHHAB',      NULL, NULL,               'Classical Hanbali School (المذهب الحنبلي)',        'Classical Hanbali Usul & Muamalat'),
    ('ID_DSN_MUI',        'NATIONAL_REGULATOR',     'ID', 'CLASSICAL_SHAFII', 'Indonesia DSN-MUI / OJK Regulatory Profile',       'POJK 2/2024 & DSN-MUI Fatwas'),
    ('MY_BNM_SAC',        'NATIONAL_REGULATOR',     'MY', 'CLASSICAL_SHAFII', 'Malaysia BNM SAC / SC Regulatory Profile',         'IFSA 2013 & BNM SGPD 2019'),
    ('SA_SAMA_HANBALI',   'NATIONAL_REGULATOR',     'SA', 'CLASSICAL_HANBALI','Saudi Arabia SAMA / CSS / Hanbali Profile',        'SAMA SGF 2020 & CSS Resolutions'),
    ('BH_AAOIFI',         'INTERNATIONAL_STANDARD', 'BH', NULL,               'Bahrain CBB / AAOIFI Shariah Standards Profile',   'CBB Rulebook Vol. 2 (SG-5.2.3) & AAOIFI SS')
ON CONFLICT (profile_code) DO UPDATE SET
    display_name = EXCLUDED.display_name,
    governance_framework = EXCLUDED.governance_framework;

-- Legacy alias normalizer (keeps Slice 010 verify & callers 100% compatible!)
CREATE OR REPLACE FUNCTION ref_data.fn_normalize_policy_profile_code(p_code TEXT)
RETURNS TEXT
LANGUAGE sql
IMMUTABLE
SET search_path = pg_catalog
AS $$
    SELECT CASE p_code
        WHEN 'ID_DSN_MUI_SHAFII' THEN 'ID_DSN_MUI'
        WHEN 'AAOIFI_STANDARD'   THEN 'BH_AAOIFI'
        WHEN 'HANAFI_CLASSICAL'  THEN 'CLASSICAL_HANAFI'
        WHEN 'MALIKI_CLASSICAL'  THEN 'CLASSICAL_MALIKI'
        WHEN 'SHAFII_CLASSICAL'  THEN 'CLASSICAL_SHAFII'
        WHEN 'HANBALI_CLASSICAL' THEN 'CLASSICAL_HANBALI'
        ELSE p_code
    END;
$$;

-- 1.2 `ref_data.sharia_transaction_rules` (14 Atomic Canonical Rules — Zero Bundling!)
CREATE TABLE IF NOT EXISTS ref_data.sharia_transaction_rules (
    rule_code   TEXT PRIMARY KEY CHECK (rule_code ~ '^[A-Z0-9_]+$'),
    rule_domain TEXT NOT NULL CHECK (rule_domain IN (
                    'LIQUIDITY', 'DEBT_TRADING', 'PRECIOUS_METALS', 'PROMISES',
                    'DEPOSITS', 'DEFAULT_AND_PENALTY', 'REBATES', 'FORWARD_SALES',
                    'GUARANTEES', 'AGENCY_AND_VALIDITY'
                )),
    arabic_term TEXT NOT NULL,
    description TEXT NOT NULL
);

COMMENT ON TABLE ref_data.sharia_transaction_rules IS
    'كتالوج القواعد الفقهية الـ 14 الذرّية للمسائل الخلافية والتنظيمية (فصل التغريم والتعويض والإبراء وهامش الجدية والعربون والكفالة بالأجر وبيع الفضولي لمنع تضارب الأحكام).';

INSERT INTO ref_data.sharia_transaction_rules (rule_code, rule_domain, arabic_term, description) VALUES
    ('BAI_AL_INAH',                  'LIQUIDITY',           'بيع العِينة',            'Bilateral sale and buyback between identical counterparties at different prices.'),
    ('TAWARRUQ_MONETIZATION',        'LIQUIDITY',           'التورّق الفقهي والمنظّم', 'Tripartite deferred purchase and spot cash resale to an independent third party.'),
    ('BAI_AL_DAYN',                  'DEBT_TRADING',        'بيع الدَّين والحوالة',   'Sale of established monetary debt at discount vs par Hawalah or spot commodity swap.'),
    ('DEFERRED_GOLD_SALE',           'PRECIOUS_METALS',     'بيع الذهب بالتقسيط',     'Deferred fiat-priced sale of gold bullion or crafted jewelry (e.g. DSN-MUI 77/2010 Cicil Emas vs AAOIFI SS 57).'),
    ('WAD_MUWAADAH',                 'PROMISES',            'الوعد والمواعدة',        'Unilateral Wa''d bindingness and bilateral Muwa''adah rules (sales vs FX hedging).'),
    ('HAMISH_JIDDIYYAH',             'DEPOSITS',            'هامش الجدية',            'Pre-contract trust security deposit securing binding Wa''d, capped at verified actual direct loss.'),
    ('URBUN_EARNEST_MONEY',          'DEPOSITS',            'بيع العُربون',           'Post-contract earnest money deposit with fixed option expiry window.'),
    ('TAZIR_LATE_PENALTY',           'DEFAULT_AND_PENALTY', 'التعزير / الغرامة الخيرية','Late-payment penalty on solvent procrastinator (Mumatil) routed 100% to Dana Kebajikan (262100).'),
    ('TAWIDH_ACTUAL_LOSS',           'DEFAULT_AND_PENALTY', 'التعويض عن الضرر الفعلي','Direct verified actual recovery loss compensation (zero opportunity cost, never on Mu''sir).'),
    ('IBRA_EARLY_SETTLEMENT',        'REBATES',             'الإبراء عند السداد المبكر','Early settlement rebate rules (DSN-MUI 23/2002 discretionary -> 153/2022 mandatory vs AAOIFI SS 8 vs SAMA Art 84).'),
    ('SALAM_CAPITAL_AND_PARALLEL',   'FORWARD_SALES',       'السَّلَم والسلم الموازي', 'Upfront Ra''s al-Mal timing (0d vs Maliki/AAOIFI <=3d) and strict parallel non-linkage.'),
    ('ISTISHNA_PAYMENT_AND_PARALLEL','FORWARD_SALES',       'الاستصناع والموازي',     'Flexible payment/bindingness rules and strict parallel Istishna'' non-interconditionality.'),
    ('KAFALAH_BIL_UJRAH',            'GUARANTEES',          'الكفالة بأجر',           'Charging a fee beyond direct actual cost for financial guarantees (barred by 4-Madhhab/OIC/AAOIFI SS 5 vs allowed by DSN-MUI 11/2000 & BNM).'),
    ('FUDHULI_AGENCY_VALIDITY',      'AGENCY_AND_VALIDITY', 'تصرف الفضولي',           'Unmandated contracting validity (Hanafi/Maliki MAWQUF pending ratification vs Shafi''i Al-Jadid BATIL).')
ON CONFLICT (rule_code) DO UPDATE SET
    arabic_term = EXCLUDED.arabic_term,
    description = EXCLUDED.description;

-- 1.3 `ref_data.sharia_policy_verdicts` (Temporally Versioned + Strict JSONPath Compiler!)
CREATE TABLE IF NOT EXISTS ref_data.sharia_policy_verdicts (
    verdict_id            BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    profile_code          TEXT NOT NULL REFERENCES ref_data.sharia_policy_profiles(profile_code) ON DELETE RESTRICT,
    rule_code             TEXT NOT NULL REFERENCES ref_data.sharia_transaction_rules(rule_code) ON DELETE RESTRICT,
    verdict               TEXT NOT NULL CHECK (verdict IN ('PERMITTED', 'PERMITTED_WITH_CONDITIONS', 'FORBIDDEN')),
    effective_period      DATERANGE NOT NULL CHECK (NOT isempty(effective_period)),
    primary_citation      TEXT NOT NULL,
    supersedes_verdict_id BIGINT REFERENCES ref_data.sharia_policy_verdicts(verdict_id) ON DELETE RESTRICT,
    condition_spec        JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_verdict_spec_object CHECK (
        pg_catalog.jsonb_typeof(condition_spec) = 'object'
        AND (
            verdict <> 'PERMITTED_WITH_CONDITIONS'
            OR (
                pg_catalog.jsonb_typeof(condition_spec -> 'guards') = 'array'
                AND pg_catalog.jsonb_array_length(condition_spec -> 'guards') >= 1
            )
        )
    ),
    CONSTRAINT excl_policy_temporal_overlap EXCLUDE USING GIST (
        profile_code WITH =,
        rule_code WITH =,
        effective_period WITH &&
    )
);

COMMENT ON TABLE ref_data.sharia_policy_verdicts IS
    'مصفوفة الأحكام والفتاوى المؤرّخة زمنياً (DATERANGE + GiST): تحفظ التغير الزمني للفتاوى (مثل تحوّل الإبراء من فتوى 23/2002 إلى 153/2022 الإلزامية)، وتفرض صيغة strict jsonpath لمنع ثغرات lax وnull.';

CREATE INDEX IF NOT EXISTS idx_policy_verdicts_lookup
    ON ref_data.sharia_policy_verdicts (profile_code, rule_code)
    INCLUDE (verdict, effective_period);

CREATE INDEX IF NOT EXISTS idx_policy_verdicts_spec_gin
    ON ref_data.sharia_policy_verdicts USING GIN (condition_spec jsonb_path_ops);

-- Compile-time strict JSONPath validator (Round 2 [CRITICAL-01])
CREATE OR REPLACE FUNCTION ref_data.fn_validate_verdict_jsonpaths()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ref_data, pg_catalog
AS $$
DECLARE
    v_g        RECORD;
    v_compiled jsonpath;
    v_cnt      INT := 0;
BEGIN
    IF NEW.verdict = 'PERMITTED_WITH_CONDITIONS' THEN
        IF jsonb_typeof(NEW.condition_spec) IS DISTINCT FROM 'object'
           OR jsonb_typeof(NEW.condition_spec -> 'guards') IS DISTINCT FROM 'array'
           OR jsonb_array_length(NEW.condition_spec -> 'guards') < 1 THEN
            RAISE EXCEPTION 'INVALID_POLICY_GUARD_SPEC: condition_spec.guards must be a non-empty JSON array.'
                USING ERRCODE = 'check_violation';
        END IF;
        FOR v_g IN
            SELECT jt.ord, jt.guard_code, jt.jsonpath_expr, jt.error_msg
            FROM JSON_TABLE(
                NEW.condition_spec,
                'strict $.guards[*]'
                COLUMNS (
                    ord           FOR ORDINALITY,
                    guard_code    TEXT PATH 'strict $.code',
                    jsonpath_expr TEXT PATH 'strict $.assert_jsonpath',
                    error_msg     TEXT PATH 'strict $.message'
                )
                ERROR ON ERROR
            ) AS jt
        LOOP
            v_cnt := v_cnt + 1;
            IF v_g.guard_code IS NULL OR btrim(v_g.guard_code) = ''
               OR v_g.jsonpath_expr IS NULL OR btrim(v_g.jsonpath_expr) = ''
               OR v_g.error_msg IS NULL OR btrim(v_g.error_msg) = '' THEN
                RAISE EXCEPTION 'INVALID_POLICY_GUARD_SPEC: guard #% has null or blank code, assert_jsonpath, or message.', v_g.ord;
            END IF;
            IF v_g.jsonpath_expr !~ '^\s*strict\s+' THEN
                RAISE EXCEPTION 'LAX_JSONPATH_FORBIDDEN: guard % must begin with "strict " to prevent PG17 lax array-unwrapping bypasses.', v_g.guard_code;
            END IF;
            v_compiled := v_g.jsonpath_expr::jsonpath;
            PERFORM pg_catalog.jsonb_path_exists('{}'::jsonb, v_compiled);
        END LOOP;

        IF v_cnt < 1 THEN
            RAISE EXCEPTION 'INVALID_POLICY_GUARD_SPEC: PERMITTED_WITH_CONDITIONS requires at least 1 valid guard.';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_policy_verdicts_validate ON ref_data.sharia_policy_verdicts;
CREATE TRIGGER trg_policy_verdicts_validate
    BEFORE INSERT OR UPDATE ON ref_data.sharia_policy_verdicts
    FOR EACH ROW EXECUTE FUNCTION ref_data.fn_validate_verdict_jsonpaths();

-- Seed multi-Madhhab & multi-regulator policy verdicts (ALL jsonpaths strictly typed with `strict ` + `.type()`)
INSERT INTO ref_data.sharia_policy_verdicts (
    profile_code, rule_code, verdict, effective_period, primary_citation, condition_spec
) VALUES
    -- 1. BAI_AL_INAH
    ('CLASSICAL_HANAFI',  'BAI_AL_INAH', 'FORBIDDEN', '[1900-01-01,infinity)', 'Majority Hanafi fiqh (prohibiting bilateral hilah for riba)', '{}'::jsonb),
    ('CLASSICAL_MALIKI',  'BAI_AL_INAH', 'FORBIDDEN', '[1900-01-01,infinity)', 'Classical Maliki Sadd al-Dhara''i (Batil & Haram)', '{}'::jsonb),
    ('CLASSICAL_HANBALI', 'BAI_AL_INAH', 'FORBIDDEN', '[1900-01-01,infinity)', 'Ibn Qudamah al-Mughni Vol. 15; Ibn Taymiyyah', '{}'::jsonb),
    ('ID_DSN_MUI',        'BAI_AL_INAH', 'FORBIDDEN', '[2000-04-04,infinity)', 'DSN-MUI Fatwa 04/2000 & 82/2011 (forbidding same-party buyback)', '{}'::jsonb),
    ('SA_SAMA_HANBALI',   'BAI_AL_INAH', 'FORBIDDEN', '[1977-09-30,infinity)', 'Saudi CSS Resolution No. 3/11 (30 Sep 1977) & SAMA SGF 2020', '{}'::jsonb),
    ('BH_AAOIFI',         'BAI_AL_INAH', 'FORBIDDEN', '[2006-05-01,infinity)', 'AAOIFI SS No. 30 Cl. 2 & 4/5; SS No. 8; SS No. 11 Cl. 2/2/4', '{}'::jsonb),
    ('CLASSICAL_SHAFII',  'BAI_AL_INAH', 'PERMITTED_WITH_CONDITIONS', '[1900-01-01,infinity)',
        'Imam al-Shafi''i, al-Umm (formal textual validity without repurchase stipulation)',
        '{"guards":[
            {"code":"DISTINCT_CONTRACTS","assert_jsonpath":"strict $ ? (@.doc_set_1_id.type() == \"string\" && @.doc_set_2_id.type() == \"string\" && @.doc_set_1_id != \"\" && @.doc_set_1_id != @.doc_set_2_id)","message":"Separate contract documents required"},
            {"code":"NO_REPURCHASE_STIPULATION","assert_jsonpath":"strict $ ? (@.repurchase_clause_exists == false && @.repurchase_wad_exists == false)","message":"Repurchase clause or wa''d invalidates sale"},
            {"code":"QABDH_BEFORE_LEG2","assert_jsonpath":"strict $ ? (@.qabdh_verified == true && @.leg1_qabdh_epoch_ms.type() == \"number\" && @.leg2_exec_epoch_ms.type() == \"number\" && @.leg1_qabdh_epoch_ms < @.leg2_exec_epoch_ms)","message":"Ownership & Qabdh must precede Leg 2"}
        ]}'::jsonb),
    ('MY_BNM_SAC',        'BAI_AL_INAH', 'PERMITTED_WITH_CONDITIONS', '[2013-11-01,infinity)',
        'BNM Circular BNM/RH/CIR 008_21 (1 Nov 2013, paras 6.1.1 & 6.1.5)',
        '{"guards":[
            {"code":"SEPARATE_DOC_SETS","assert_jsonpath":"strict $ ? (@.doc_set_1_id.type() == \"string\" && @.doc_set_2_id.type() == \"string\" && @.doc_set_1_id != \"\" && @.doc_set_1_id != @.doc_set_2_id)","message":"BNM 6.1.1: Two separate contract sets required"},
            {"code":"NO_PRE_SIGNING","assert_jsonpath":"strict $ ? (@.pre_signing_detected == false)","message":"BNM 6.1.1(iii): Pre-signing strictly prohibited"},
            {"code":"NO_REPURCHASE_CLAUSE_OR_WAD","assert_jsonpath":"strict $ ? (@.repurchase_clause_exists == false && @.repurchase_wad_exists == false)","message":"BNM 6.1.1(iv): No verbal or written repurchase clause/wa''d"},
            {"code":"NON_SIMULTANEOUS_EXEC","assert_jsonpath":"strict $ ? (@.leg1_exec_epoch_ms.type() == \"number\" && @.leg2_exec_epoch_ms.type() == \"number\" && @.leg1_exec_epoch_ms < @.leg2_exec_epoch_ms)","message":"BNM 6.1.1: Leg 1 must complete before Leg 2"},
            {"code":"SELLER_SIGNS_BEFORE_BUYER","assert_jsonpath":"strict $ ? (@.leg1_seller_signed_epoch_ms.type() == \"number\" && @.leg1_buyer_signed_epoch_ms.type() == \"number\" && @.leg1_seller_signed_epoch_ms < @.leg1_buyer_signed_epoch_ms)","message":"BNM 6.1.1: Seller must execute offer before buyer acceptance"},
            {"code":"QABDH_AND_OWNERSHIP","assert_jsonpath":"strict $ ? (@.qabdh_verified == true && @.ownership_transferred == true)","message":"BNM 6.1.5: Valid Qabdh and ownership transfer required"}
        ]}'::jsonb),

    -- 2. TAWARRUQ_MONETIZATION
    ('ID_DSN_MUI',        'TAWARRUQ_MONETIZATION', 'PERMITTED_WITH_CONDITIONS', '[2011-08-05,infinity)',
        'DSN-MUI Fatwa No. 82/DSN-MUI/VIII/2011 (Commodity Exchange Liquidity BBJ/ICDX ONLY)',
        '{"guards":[
            {"code":"EXCHANGE_LIQUIDITY_ONLY","assert_jsonpath":"strict $ ? (@.product_scope.type() == \"string\" && (@.product_scope == \"INTERBANK_LIQUIDITY\" || @.product_scope == \"SUBROGATION_EXCHANGE\"))","message":"Fatwa 82/2011 restricts commodity tawarruq to interbank liquidity / subrogation"},
            {"code":"APPROVED_ID_EXCHANGE","assert_jsonpath":"strict $ ? (@.exchange_id.type() == \"string\" && (@.exchange_id == \"BBJ_JFX\" || @.exchange_id == \"ICDX_BKDI\"))","message":"Must execute on BBJ/JFX or ICDX/BKDI"},
            {"code":"NO_INAH_LOOP","assert_jsonpath":"strict $ ? (@.leg1_seller_id.type() == \"string\" && @.leg2_buyer_id.type() == \"string\" && @.leg1_seller_id != \"\" && @.leg1_seller_id != @.leg2_buyer_id)","message":"Leg 2 buyer must differ from Leg 1 seller"},
            {"code":"STRICT_QABDH_SEQUENCE","assert_jsonpath":"strict $ ? (@.leg1_qabdh_epoch_ms.type() == \"number\" && @.leg2_exec_epoch_ms.type() == \"number\" && @.leg1_qabdh_epoch_ms < @.leg2_exec_epoch_ms)","message":"Qabdh must precede resale"}
        ]}'::jsonb),
    ('MY_BNM_SAC',        'TAWARRUQ_MONETIZATION', 'PERMITTED_WITH_CONDITIONS', '[2018-12-28,infinity)',
        'BNM Tawarruq Policy Document BNM/RH/PD 028-8 (Dec 2018) & SAC 199th Mtg',
        '{"guards":[
            {"code":"STRICT_SEQUENCE","assert_jsonpath":"strict $ ? (@.leg1_qabdh_epoch_ms.type() == \"number\" && @.leg2_exec_epoch_ms.type() == \"number\" && @.leg1_qabdh_epoch_ms < @.leg2_exec_epoch_ms)","message":"BNM 2018 PD 15.3: Strict leg sequencing mandatory"},
            {"code":"NO_INAH_LOOP","assert_jsonpath":"strict $ ? (@.leg1_seller_id.type() == \"string\" && @.leg2_buyer_id.type() == \"string\" && @.leg1_seller_id != \"\" && @.leg1_seller_id != @.leg2_buyer_id)","message":"BNM PD: Resale buyer must differ from original seller"},
            {"code":"DELIVERY_UNRESTRICTED","assert_jsonpath":"strict $ ? (@.delivery_option_disclosed == true && @.delivery_restricted == false)","message":"BNM 2018 PD 17.2-17.3: Physical delivery option must be disclosed and unrestricted"}
        ]}'::jsonb),
    ('BH_AAOIFI',         'TAWARRUQ_MONETIZATION', 'PERMITTED_WITH_CONDITIONS', '[2006-05-01,infinity)',
        'AAOIFI SS No. 30 Clauses 4/1, 4/2, 4/5, 4/7, 4/8 (Classical ONLY; Organized Bank-Agent Barred)',
        '{"guards":[
            {"code":"NON_MONETARY_ASSET","assert_jsonpath":"strict $ ? (@.asset_class.type() == \"string\" && !(@.asset_class like_regex \"^(GOLD|SILVER|FIAT_)\" flag \"i\"))","message":"SS 30 Cl. 4/1: Commodity cannot be gold, silver, or currency"},
            {"code":"NO_INAH_LOOP","assert_jsonpath":"strict $ ? (@.leg1_seller_id.type() == \"string\" && @.leg2_buyer_id.type() == \"string\" && @.leg1_seller_id != \"\" && @.leg1_seller_id != @.leg2_buyer_id)","message":"SS 30 Cl. 4/5: Resale buyer must differ from initial seller"},
            {"code":"NO_BANK_RESALE_AGENCY","assert_jsonpath":"strict $ ? ((@.resale_agent_id.type() == \"string\" && @.financier_id.type() == \"string\" && @.resale_agent_id != @.financier_id && @.bank_arranged_proxy == false) || (@.statutory_monopoly == true && @.client_qabdh_epoch_ms.type() == \"number\" && @.agency_epoch_ms.type() == \"number\" && @.client_qabdh_epoch_ms < @.agency_epoch_ms))","message":"SS 30 Cl. 4/7-4/8: Bank cannot act as or arrange resale agent"},
            {"code":"STRICT_SEQUENCE","assert_jsonpath":"strict $ ? (@.leg1_qabdh_epoch_ms.type() == \"number\" && @.leg2_exec_epoch_ms.type() == \"number\" && @.leg1_qabdh_epoch_ms < @.leg2_exec_epoch_ms)","message":"SS 30 Cl. 4/1: Possession must precede onward resale"}
        ]}'::jsonb),
    ('SA_SAMA_HANBALI',   'TAWARRUQ_MONETIZATION', 'PERMITTED_WITH_CONDITIONS', '[2020-01-01,infinity)',
        'Saudi Permanent Committee Fatwa (Pt 13 p. 162) & Bank SSB Approvals under SAMA SGF 2020',
        '{"guards":[
            {"code":"NO_INAH_LOOP","assert_jsonpath":"strict $ ? (@.leg1_seller_id.type() == \"string\" && @.leg2_buyer_id.type() == \"string\" && @.leg1_seller_id != \"\" && @.leg1_seller_id != @.leg2_buyer_id)","message":"Resale buyer must differ from original seller"},
            {"code":"SSB_APPROVAL_PRESENT","assert_jsonpath":"strict $ ? (@.ssb_product_approval_ref.type() == \"string\" && @.ssb_product_approval_ref != \"\")","message":"Valid SAMA SGF 2020 SSB product approval required"}
        ]}'::jsonb),

    -- 3. DEFERRED_GOLD_SALE (DSN-MUI 77/2010 Cicil Emas vs AAOIFI SS 57 / BNM / SAMA / 4 Madhhabs)
    ('CLASSICAL_HANAFI',  'DEFERRED_GOLD_SALE', 'FORBIDDEN', '[1900-01-01,infinity)', 'Hanafi fiqh (Wazn + Jins: gold-for-currency requires spot taqabudh)', '{}'::jsonb),
    ('CLASSICAL_MALIKI',  'DEFERRED_GOLD_SALE', 'FORBIDDEN', '[1900-01-01,infinity)', 'Maliki fiqh (intrinsic Thamaniyyah: gold never loses spot sarf rule)', '{}'::jsonb),
    ('CLASSICAL_SHAFII',  'DEFERRED_GOLD_SALE', 'FORBIDDEN', '[1900-01-01,infinity)', 'Al-Nawawi Rawdat al-Talibin Vol. 4 p. 11 (Jawhar al-Thamaniyyah)', '{}'::jsonb),
    ('CLASSICAL_HANBALI', 'DEFERRED_GOLD_SALE', 'FORBIDDEN', '[1900-01-01,infinity)', 'Majority Hanbali consensus forbidding deferred bullion/coin gold', '{}'::jsonb),
    ('SA_SAMA_HANBALI',   'DEFERRED_GOLD_SALE', 'FORBIDDEN', '[1970-01-01,infinity)', 'Saudi Permanent Committee (Al-Lajnah al-Da''imah) spot gold rule', '{}'::jsonb),
    ('BH_AAOIFI',         'DEFERRED_GOLD_SALE', 'FORBIDDEN', '[2018-11-01,infinity)', 'AAOIFI SS No. 57 Cl. 3/2/1 & SS No. 8 Cl. 2/2/6 (strictly spot for >50% gold)', '{}'::jsonb),
    ('ID_DSN_MUI',        'DEFERRED_GOLD_SALE', 'PERMITTED_WITH_CONDITIONS', '[2010-05-29,infinity)',
        'DSN-MUI Fatwa No. 77/DSN-MUI/V/2010 (Jual Beli Emas Secara Tidak Tunai / Cicil Emas)',
        '{"guards":[
            {"code":"GOLD_NOT_LEGAL_TENDER","assert_jsonpath":"strict $ ? (@.jurisdiction_gold_is_legal_tender == false)","message":"Fatwa 77/2010: Gold must not be official legal tender"},
            {"code":"PRICE_LOCKED_IMMUTABLE","assert_jsonpath":"strict $ ? (@.price_locked_immutable == true)","message":"Fatwa 77/2010: Nominal Murabaha sale price must remain immutable"},
            {"code":"PLEDGED_GOLD_NON_TRANSFERABLE","assert_jsonpath":"strict $ ? (@.pledged_gold_transfer_allowed == false)","message":"Fatwa 77/2010: Gold pledged as Rahn cannot be re-pledged or transferred"}
        ]}'::jsonb),
    ('MY_BNM_SAC',        'DEFERRED_GOLD_SALE', 'PERMITTED_WITH_CONDITIONS', '[2022-01-24,infinity)',
        'BNM SAC 220th/228th/231st Mtgs (Crafted Jewelry ONLY; Bullion/Bars strictly spot <= T+2)',
        '{"guards":[
            {"code":"JEWELRY_ONLY_NOT_BULLION","assert_jsonpath":"strict $ ? (@.gold_form.type() == \"string\" && @.gold_form == \"CRAFTED_JEWELRY\")","message":"BNM SAC 231st: Deferred gold permitted ONLY for crafted jewelry, never bullion/bars/coins"}
        ]}'::jsonb),

    -- 4. IBRA_EARLY_SETTLEMENT (Temporal Split: Indonesia Fatwa 23/2002 -> Fatwa 153/2022 Mandatory!)
    ('ID_DSN_MUI',        'IBRA_EARLY_SETTLEMENT', 'PERMITTED_WITH_CONDITIONS', '[2002-03-28,2022-06-24)',
        'DSN-MUI Fatwa No. 23/DSN-MUI/III/2002 (Historical Discretionary Non-Stipulated Ibra'')',
        '{"guards":[
            {"code":"NON_STIPULATED_DISCRETIONARY","assert_jsonpath":"strict $ ? (@.stipulated_in_contract == false && @.ibra_mode.type() == \"string\" && @.ibra_mode == \"DISCRETIONARY\")","message":"Fatwa 23/2002: Historical ID Ibra'' was strictly discretionary and un-stipulated"}
        ]}'::jsonb),
    ('ID_DSN_MUI',        'IBRA_EARLY_SETTLEMENT', 'PERMITTED_WITH_CONDITIONS', '[2022-06-24,infinity)',
        'DSN-MUI Fatwa No. 153/DSN-MUI/VI/2022 (Mandatory Early Settlement Rebate for Existing & New Contracts)',
        '{"guards":[
            {"code":"MANDATORY_QIMAH_FORMULA","assert_jsonpath":"strict $ ? (@.ibra_mode.type() == \"string\" && @.ibra_mode == \"MANDATORY\" && @.qimah_haliyyah_minor.type() == \"number\" && @.qimah_ismiyyah_minor.type() == \"number\" && @.qimah_ismiyyah_minor >= @.qimah_haliyyah_minor)","message":"Fatwa 153/2022: Mandatory Ibra'' requires recorded qimah_haliyyah_minor & qimah_ismiyyah_minor"}
        ]}'::jsonb),
    ('MY_BNM_SAC',        'IBRA_EARLY_SETTLEMENT', 'PERMITTED_WITH_CONDITIONS', '[2013-02-04,infinity)',
        'BNM Guidelines on Ibra'' BNM/RH/GL 012-5 (Mandatory under IFSA 2013)',
        '{"guards":[
            {"code":"MANDATORY_IBRA_CLAUSE","assert_jsonpath":"strict $ ? (@.ibra_mode.type() == \"string\" && @.ibra_mode == \"MANDATORY\" && @.unearned_profit_deducted == true)","message":"BNM GL 012-5: Mandatory Ibra'' must deduct unearned profit"}
        ]}'::jsonb),
    ('SA_SAMA_HANBALI',   'IBRA_EARLY_SETTLEMENT', 'PERMITTED_WITH_CONDITIONS', '[2013-02-24,infinity)',
        'Saudi Finance Companies Control Law Regs Art. 84 & SAMA Consumer Protection Rules 2022 (3-Month Profit Cap)',
        '{"guards":[
            {"code":"THREE_MONTH_PROFIT_CAP","assert_jsonpath":"strict $ ? (@.ibra_mode.type() == \"string\" && @.ibra_mode == \"MANDATORY_3M_CAP\" && @.reinvestment_months_charged.type() == \"number\" && @.reinvestment_months_charged <= 3)","message":"SAMA Art. 84: Early settlement compensation capped at 3 months declining profit"}
        ]}'::jsonb),
    ('BH_AAOIFI',         'IBRA_EARLY_SETTLEMENT', 'PERMITTED_WITH_CONDITIONS', '[2002-05-01,infinity)',
        'AAOIFI SS No. 8 & OIC Fiqh Academy Res. 64 (2/7) (Strictly Un-Stipulated Discretionary)',
        '{"guards":[
            {"code":"STRICTLY_UNSTIPULATED","assert_jsonpath":"strict $ ? (@.stipulated_in_contract == false && @.ibra_mode.type() == \"string\" && @.ibra_mode == \"DISCRETIONARY\")","message":"AAOIFI SS 8: Ibra'' cannot be contractually stipulated in original Akad"}
        ]}'::jsonb),

    -- 5. WAD_MUWAADAH
    ('ID_DSN_MUI',        'WAD_MUWAADAH', 'PERMITTED_WITH_CONDITIONS', '[2012-12-21,infinity)',
        'DSN-MUI Fatwa No. 85/2012 (Unilateral Binding Wa''d) & Fatwa No. 96/2015 (FX Hedging Muwa''adah ONLY)',
        '{"guards":[
            {"code":"NO_BILATERAL_BINDING_IN_SALES","assert_jsonpath":"strict $ ? (@.bindingness_mode.type() == \"string\" && @.promise_structure.type() == \"string\" && @.promise_kind.type() == \"string\" && (!(@.promise_structure == \"BILATERAL_MUWAADAH\" && @.bindingness_mode == \"BINDING_BOTH_PARTIES\") || @.promise_kind == \"WAD_FX_HEDGING_TAHAWWUTH\"))","message":"DSN-MUI 85/2012 & 96/2015: Bilateral binding Muwa''adah barred outside underlying FX hedging"}
        ]}'::jsonb),
    ('MY_BNM_SAC',        'WAD_MUWAADAH', 'PERMITTED_WITH_CONDITIONS', '[2017-02-02,infinity)',
        'BNM Policy Document on Wa''d (2 Feb 2017) & SAC 2nd Ed. (Non-FX Muwa''adah; Zero Fee)',
        '{"guards":[
            {"code":"NO_BINDING_FX_MUWAADAH","assert_jsonpath":"strict $ ? (@.promise_kind.type() == \"string\" && !(@.promise_structure == \"BILATERAL_MUWAADAH\" && @.bindingness_mode == \"BINDING_BOTH_PARTIES\" && @.promise_kind == \"WAD_FX_HEDGING_TAHAWWUTH\"))","message":"BNM SAC: Binding FX Muwa''adah prohibited"}
        ]}'::jsonb),
    ('SA_SAMA_HANBALI',   'WAD_MUWAADAH', 'PERMITTED_WITH_CONDITIONS', '[1988-12-15,infinity)',
        'OIC Fiqh Academy Res. 40-41 (2/5 & 3/5) (Unilateral Wa''d ONLY)',
        '{"guards":[
            {"code":"UNILATERAL_BINDING_MAX_ONE","assert_jsonpath":"strict $ ? (@.bindingness_mode.type() == \"string\" && @.bindingness_mode != \"BINDING_BOTH_PARTIES\")","message":"OIC Res. 40-41: At most one counterparty may be legally bound"}
        ]}'::jsonb),
    ('BH_AAOIFI',         'WAD_MUWAADAH', 'PERMITTED_WITH_CONDITIONS', '[2014-01-01,infinity)',
        'AAOIFI SS No. 49 Cl. 2/1-3/4 (Unilateral Binding Wa''d ONLY; Bilateral Binding Forbidden)',
        '{"guards":[
            {"code":"UNILATERAL_BINDING_MAX_ONE","assert_jsonpath":"strict $ ? (@.bindingness_mode.type() == \"string\" && @.bindingness_mode != \"BINDING_BOTH_PARTIES\")","message":"AAOIFI SS 49: Bilateral binding Muwa''adah rejected as forward contract"}
        ]}'::jsonb),

    -- 6. KAFALAH_BIL_UJRAH (Classical 4-Madhhab / OIC / AAOIFI Prohibition vs DSN-MUI 11/2000 & BNM!)
    ('CLASSICAL_HANAFI',  'KAFALAH_BIL_UJRAH', 'FORBIDDEN', '[1900-01-01,infinity)', 'Jumhur Hanafi prohibition on fee for financial guarantee (actual cost only)', '{}'::jsonb),
    ('CLASSICAL_MALIKI',  'KAFALAH_BIL_UJRAH', 'FORBIDDEN', '[1900-01-01,infinity)', 'Jumhur Maliki prohibition on fee for financial guarantee (actual cost only)', '{}'::jsonb),
    ('CLASSICAL_SHAFII',  'KAFALAH_BIL_UJRAH', 'FORBIDDEN', '[1900-01-01,infinity)', 'Jumhur Shafi''i prohibition on fee for financial guarantee (actual cost only)', '{}'::jsonb),
    ('CLASSICAL_HANBALI', 'KAFALAH_BIL_UJRAH', 'FORBIDDEN', '[1900-01-01,infinity)', 'Jumhur Hanbali prohibition on fee for financial guarantee (actual cost only)', '{}'::jsonb),
    ('SA_SAMA_HANBALI',   'KAFALAH_BIL_UJRAH', 'FORBIDDEN', '[1985-12-28,infinity)', 'OIC Fiqh Academy Res. 12 (12/2) & Hanbali consensus (direct admin cost only)', '{}'::jsonb),
    ('BH_AAOIFI',         'KAFALAH_BIL_UJRAH', 'FORBIDDEN', '[2001-05-01,infinity)', 'AAOIFI SS No. 5 (Guarantees) Cl. 4/1/1 (strictly direct actual admin cost only)', '{}'::jsonb),
    ('ID_DSN_MUI',        'KAFALAH_BIL_UJRAH', 'PERMITTED_WITH_CONDITIONS', '[2000-04-13,infinity)',
        'DSN-MUI Fatwa No. 11/DSN-MUI/IV/2000 (Kafalah bil Ujrah)',
        '{"guards":[
            {"code":"UJRAH_DISCLOSED_UPFRONT","assert_jsonpath":"strict $ ? (@.ujrah_disclosed_upfront == true && @.dps_approved == true)","message":"Fatwa 11/2000: Kafalah ujrah must be fixed/disclosed upfront and DPS-approved"}
        ]}'::jsonb),
    ('MY_BNM_SAC',        'KAFALAH_BIL_UJRAH', 'PERMITTED_WITH_CONDITIONS', '[2016-02-02,infinity)',
        'BNM Kafalah Policy Document BNM/RH/PD 028-4 (Kafalah bil Ujrah permitted)',
        '{"guards":[
            {"code":"UJRAH_DISCLOSED_UPFRONT","assert_jsonpath":"strict $ ? (@.ujrah_disclosed_upfront == true)","message":"BNM Kafalah PD: Fee must be explicitly agreed upfront"}
        ]}'::jsonb),

    -- 7. TAZIR_LATE_PENALTY & TAWIDH_ACTUAL_LOSS (Atomic split — fixes SA SAMA vs ID/MY/BH!)
    ('SA_SAMA_HANBALI',   'TAZIR_LATE_PENALTY', 'FORBIDDEN', '[1990-03-20,infinity)', 'OIC Fiqh Academy Res. 51 (2/6) & 109 (3/12) (zero contractual debt delay fine; SIMAH reporting)', '{}'::jsonb),
    ('ID_DSN_MUI',        'TAZIR_LATE_PENALTY', 'PERMITTED_WITH_CONDITIONS', '[2000-09-16,infinity)',
        'DSN-MUI Fatwa No. 17/DSN-MUI/IX/2000 & 123/2018 (Mumatil ONLY -> 100% Dana Kebajikan 262100)',
        '{"guards":[
            {"code":"MUMATIL_ONLY_AND_CHARITY_262100","assert_jsonpath":"strict $ ? (@.debtor_solvency_status.type() == \"string\" && @.debtor_solvency_status == \"SOLVENT\" && @.force_majeure == false && @.gl_dest_code == \"262100\")","message":"Fatwa 17/2000 & 123/2018: Ta''zir allowed ONLY on solvent Mumatil and 100% routed to 262100"}
        ]}'::jsonb),
    ('BH_AAOIFI',         'TAZIR_LATE_PENALTY', 'PERMITTED_WITH_CONDITIONS', '[2000-05-01,infinity)',
        'AAOIFI SS No. 3 (Procrastinating Debtor — 100% charity under SSB supervision, zero on Mu''sir)',
        '{"guards":[
            {"code":"MUMATIL_ONLY_ZERO_BANK_REV","assert_jsonpath":"strict $ ? (@.debtor_solvency_status.type() == \"string\" && @.debtor_solvency_status == \"SOLVENT\" && @.bank_revenue_share_bps == 0)","message":"AAOIFI SS 3: Zero penalty on Mu''sir; 100% charity"}
        ]}'::jsonb),
    ('MY_BNM_SAC',        'TAZIR_LATE_PENALTY', 'PERMITTED_WITH_CONDITIONS', '[2012-01-01,infinity)',
        'BNM/RH/GL 008-14 Late Payment Charges (Gharamah 100% charity, non-compounding)',
        '{"guards":[
            {"code":"NON_COMPOUNDING_CHARITY","assert_jsonpath":"strict $ ? (@.is_compounding == false && @.gl_dest_code == \"262100\")","message":"BNM GL 008-14: Gharamah must be non-compounding and 100% charity"}
        ]}'::jsonb),
    ('SA_SAMA_HANBALI',   'TAWIDH_ACTUAL_LOSS', 'FORBIDDEN', '[1990-03-20,infinity)', 'OIC Res. 51 & 109 barring percentage delay compensation', '{}'::jsonb),
    ('ID_DSN_MUI',        'TAWIDH_ACTUAL_LOSS', 'PERMITTED_WITH_CONDITIONS', '[2004-08-11,infinity)',
        'DSN-MUI Fatwa No. 43/DSN-MUI/VIII/2004 (Verified Direct Real Loss Only; Zero Opportunity Cost)',
        '{"guards":[
            {"code":"VERIFIED_REAL_LOSS_ONLY","assert_jsonpath":"strict $ ? (@.opportunity_cost_included == false && @.loss_proof_doc_present == true)","message":"Fatwa 43/2004: Ta''widh strictly capped at documented real loss"}
        ]}'::jsonb),

    -- 8. HAMISH_JIDDIYYAH vs URBUN_EARNEST_MONEY (Atomic split!)
    ('ID_DSN_MUI',        'HAMISH_JIDDIYYAH', 'PERMITTED_WITH_CONDITIONS', '[2000-09-16,infinity)',
        'DSN-MUI Fatwa 13/2000 & 111/2017 (Amanah escrow; excess over verified direct loss refunded)',
        '{"guards":[{"code":"REFUND_EXCESS_OVER_ACTUAL_LOSS","assert_jsonpath":"strict $ ? (@.refund_excess_mandatory == true && @.opportunity_cost_included == false)","message":"Fatwa 13/2000: Excess Hamish Jiddiyyah must be refunded"}]}'::jsonb),
    ('ID_DSN_MUI',        'URBUN_EARNEST_MONEY', 'FORBIDDEN', '[2000-09-16,infinity)', 'DSN-MUI Fatwa 13/2000 (forfeiture Urbun without actual loss barred in ID Murabaha)', '{}'::jsonb),
    ('CLASSICAL_SHAFII',  'URBUN_EARNEST_MONEY', 'FORBIDDEN', '[1900-01-01,infinity)', 'Classical Shafi''i school invalidates bay'' al-''urbun', '{}'::jsonb),
    ('CLASSICAL_HANBALI', 'URBUN_EARNEST_MONEY', 'PERMITTED_WITH_CONDITIONS', '[1900-01-01,infinity)',
        'Classical Hanbali school validating ''Urbun with fixed option expiry window',
        '{"guards":[{"code":"POST_AKAD_FIXED_OPTION","assert_jsonpath":"strict $ ? (@.post_contract_only == true && @.option_expiry_defined == true)","message":"Hanbali fiqh: ''Urbun requires concluded contract and fixed option period"}]}'::jsonb),
    ('BH_AAOIFI',         'URBUN_EARNEST_MONEY', 'PERMITTED_WITH_CONDITIONS', '[2018-10-01,infinity)',
        'AAOIFI SS No. 53 (''Arboun Cl. 2/2, 3/2, 4, 9/4)',
        '{"guards":[{"code":"SS53_ARBOUN_GUARDS","assert_jsonpath":"strict $ ? (@.post_contract_only == true && @.option_expiry_defined == true && @.is_tradable == false)","message":"AAOIFI SS 53: Post-contract only, fixed option window, non-tradable"}]}'::jsonb),

    -- 9. BAI_AL_DAYN
    ('ID_DSN_MUI',        'BAI_AL_DAYN', 'FORBIDDEN', '[2000-04-13,infinity)', 'DSN-MUI 12/2000 & 67/2008 (Discounted cash debt sale barred; par Hawalah only)', '{}'::jsonb),
    ('SA_SAMA_HANBALI',   'BAI_AL_DAYN', 'FORBIDDEN', '[1990-01-01,infinity)', 'Hanbali/IIFA/AAOIFI consensus barring discounted monetary debt trading', '{}'::jsonb),
    ('BH_AAOIFI',         'BAI_AL_DAYN', 'FORBIDDEN', '[2018-12-01,infinity)', 'AAOIFI SS No. 59 Cl. 5/1 & 9/6-9/7 (Monetary debt for cash/debt forbidden)', '{}'::jsonb),
    ('MY_BNM_SAC',        'BAI_AL_DAYN', 'PERMITTED_WITH_CONDITIONS', '[1996-08-21,infinity)',
        'SC Malaysia SAC 2nd Mtg & BNM SAC 173rd Mtg (Regulated ICM Spot Trade Only)',
        '{"guards":[{"code":"REGULATED_SPOT_MUSTAQIRR","assert_jsonpath":"strict $ ? (@.debt_status == \"MUSTAQIRR_CONFIRMED\" && @.regulated_icm_market == true && @.settlement_type == \"SPOT\")","message":"MY SC/BNM: Confirmed debt on regulated market, spot settlement"}]}'::jsonb),

    -- 10. SALAM & ISTISHNA PARALLEL NON-LINKAGE
    ('ID_DSN_MUI',        'SALAM_CAPITAL_AND_PARALLEL', 'PERMITTED_WITH_CONDITIONS', '[2000-04-04,infinity)',
        'DSN-MUI Fatwa No. 05/DSN-MUI/IV/2000 (Upfront full capital; zero parallel interconditionality)',
        '{"guards":[{"code":"UPFRONT_CAPITAL_NON_DEBT","assert_jsonpath":"strict $ ? (@.capital_paid_upfront == true && @.debt_offset_as_capital == false && @.parallel_interconditional == false)","message":"Fatwa 05/2000: Full upfront non-debt capital and independent parallel contract required"}]}'::jsonb),
    ('BH_AAOIFI',         'SALAM_CAPITAL_AND_PARALLEL', 'PERMITTED_WITH_CONDITIONS', '[2002-05-01,infinity)',
        'AAOIFI SS No. 10 Cl. 3/1/3-4 (<=3 days capital delay max; non-debt; non-linked parallel)',
        '{"guards":[{"code":"SS10_SALAM_GUARDS","assert_jsonpath":"strict $ ? (@.payment_delay_days.type() == \"number\" && @.payment_delay_days <= 3 && @.debt_offset_as_capital == false && @.parallel_interconditional == false)","message":"AAOIFI SS 10: Capital delay <= 3 days, non-debt, independent parallel Salam"}]}'::jsonb),
    ('ID_DSN_MUI',        'ISTISHNA_PAYMENT_AND_PARALLEL', 'PERMITTED_WITH_CONDITIONS', '[2000-04-04,infinity)',
        'DSN-MUI Fatwa 06/2000 & 22/2002 (Flexible payment; strict non-linkage in Parallel Istishna'')',
        '{"guards":[{"code":"NON_LINKED_PARALLEL","assert_jsonpath":"strict $ ? (@.parallel_interconditional == false && @.resold_before_qabdh == false)","message":"Fatwa 22/2002: Parallel Istishna'' contracts must remain legally independent"}]}'::jsonb),

    -- 11. FUDHULI_AGENCY_VALIDITY
    ('CLASSICAL_HANAFI',  'FUDHULI_AGENCY_VALIDITY', 'PERMITTED_WITH_CONDITIONS', '[1900-01-01,infinity)',
        'Hanafi school: Fudhuli sale is MAWQUF pending owner ratification (Ijazah)',
        '{"guards":[{"code":"OWNER_RATIFICATION","assert_jsonpath":"strict $ ? (@.owner_ratified == true)","message":"Hanafi fiqh: MAWQUF contract requires owner ratification"}]}'::jsonb),
    ('CLASSICAL_MALIKI',  'FUDHULI_AGENCY_VALIDITY', 'PERMITTED_WITH_CONDITIONS', '[1900-01-01,infinity)',
        'Maliki school: Fudhuli sale is MAWQUF pending owner ratification',
        '{"guards":[{"code":"OWNER_RATIFICATION","assert_jsonpath":"strict $ ? (@.owner_ratified == true)","message":"Maliki fiqh: MAWQUF contract requires owner ratification"}]}'::jsonb),
    ('CLASSICAL_SHAFII',  'FUDHULI_AGENCY_VALIDITY', 'FORBIDDEN', '[1900-01-01,infinity)', 'Shafi''i Al-Jadid: Fudhuli sale is BATIL ab initio (cannot be ratified)', '{}'::jsonb),
    ('ID_DSN_MUI',        'FUDHULI_AGENCY_VALIDITY', 'FORBIDDEN', '[2000-04-04,infinity)', 'ID DSN-MUI / Shafi''i baseline: unauthorized Fudhuli sale is BATIL; execute fresh contract', '{}'::jsonb)
ON CONFLICT DO NOTHING;

-- 1.4 `ref_data.evaluate_sharia_policy()` (PG17 JSON_TABLE + Strict Fail-Closed Object Guard!)
CREATE OR REPLACE FUNCTION ref_data.evaluate_sharia_policy(
    p_profile_code TEXT,
    p_rule_code    TEXT,
    p_eval_date    DATE,
    p_tx_payload   JSONB
)
RETURNS TABLE (
    verdict          TEXT,
    primary_citation TEXT,
    is_compliant     BOOLEAN,
    failed_guards    JSONB
)
LANGUAGE plpgsql
STABLE
SET search_path = ref_data, pg_catalog
AS $$
DECLARE
    v_norm_profile TEXT := ref_data.fn_normalize_policy_profile_code(p_profile_code);
    v_prof_active  BOOLEAN;
    v_row          ref_data.sharia_policy_verdicts%ROWTYPE;
    v_failed       JSONB := '[]'::jsonb;
    v_guard        RECORD;
    v_passed       BOOLEAN;
BEGIN
    IF p_tx_payload IS NULL OR pg_catalog.jsonb_typeof(p_tx_payload) <> 'object' THEN
        RAISE EXCEPTION 'INVALID_SHARIA_PAYLOAD: tx_payload must be a non-null JSON object.'
            USING ERRCODE = 'invalid_parameter_value';
    END IF;

    SELECT is_active INTO v_prof_active
    FROM ref_data.sharia_policy_profiles
    WHERE profile_code = v_norm_profile;

    IF NOT COALESCE(v_prof_active, FALSE) THEN
        RAISE EXCEPTION 'SHARIA_PROFILE_INACTIVE_OR_MISSING: profile % is missing or inactive.', v_norm_profile;
    END IF;

    SELECT * INTO v_row
    FROM ref_data.sharia_policy_verdicts spv
    WHERE spv.profile_code = v_norm_profile
      AND spv.rule_code = p_rule_code
      AND spv.effective_period @> p_eval_date;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'SHARIA_POLICY_VERDICT_NOT_FOUND: no active verdict for profile=%, rule=%, date=%',
            v_norm_profile, p_rule_code, p_eval_date;
    END IF;

    IF v_row.verdict = 'FORBIDDEN' THEN
        RETURN QUERY SELECT v_row.verdict, v_row.primary_citation, FALSE,
            jsonb_build_array(jsonb_build_object('code', 'RULE_FORBIDDEN', 'citation', v_row.primary_citation));
        RETURN;
    END IF;

    IF v_row.verdict = 'PERMITTED' THEN
        RETURN QUERY SELECT v_row.verdict, v_row.primary_citation, TRUE, '[]'::jsonb;
        RETURN;
    END IF;

    FOR v_guard IN
        SELECT jt.guard_code, jt.jsonpath_expr, jt.error_msg
        FROM JSON_TABLE(
            v_row.condition_spec,
            'strict $.guards[*]'
            COLUMNS (
                guard_code    TEXT PATH 'strict $.code',
                jsonpath_expr TEXT PATH 'strict $.assert_jsonpath',
                error_msg     TEXT PATH 'strict $.message'
            )
            ERROR ON ERROR
        ) AS jt
    LOOP
        v_passed := pg_catalog.jsonb_path_exists(p_tx_payload, v_guard.jsonpath_expr::jsonpath);
        IF NOT COALESCE(v_passed, FALSE) THEN
            v_failed := v_failed || jsonb_build_object(
                'code', v_guard.guard_code,
                'message', v_guard.error_msg
            );
        END IF;
    END LOOP;

    RETURN QUERY SELECT
        v_row.verdict,
        v_row.primary_citation,
        (pg_catalog.jsonb_array_length(v_failed) = 0),
        v_failed;
END;
$$;

-- 1.5 `ref_data.sharia_validity_transitions` (4-Lens Status Model — BATIL strictly absorbing!)
CREATE TABLE IF NOT EXISTS ref_data.sharia_validity_transitions (
    profile_code TEXT NOT NULL REFERENCES ref_data.sharia_policy_profiles(profile_code) ON DELETE RESTRICT,
    from_status  TEXT NOT NULL CHECK (from_status IN ('PRE_AKAD', 'SAHIH', 'MAWQUF', 'FASID')),
    to_status    TEXT NOT NULL CHECK (to_status IN ('SAHIH', 'MAWQUF', 'FASID', 'BATIL')),
    cause_code   TEXT NOT NULL CHECK (cause_code ~ '^[A-Z0-9_]+$'),
    is_allowed   BOOLEAN NOT NULL DEFAULT TRUE,
    citation     TEXT NOT NULL,
    PRIMARY KEY (profile_code, from_status, to_status, cause_code),
    CONSTRAINT chk_validity_no_noop CHECK (from_status <> to_status)
);

COMMENT ON TABLE ref_data.sharia_validity_transitions IS
    'جدول انتقالات الحكم الشرعي حسب المذهب (نموذج العدسات الأربع): الباطل BATIL حالة نهائية لا تنقلب صحيحاً أبداً، والمذهب الشافعي الجديد يمنع تصحيح بيع الفضولي (MAWQUF -> SAHIH) ويوجّهه مباشرةً إلى BATIL بخلاف الحنفي والمالكي.';

INSERT INTO ref_data.sharia_validity_transitions (profile_code, from_status, to_status, cause_code, is_allowed, citation) VALUES
    ('ID_DSN_MUI',        'PRE_AKAD', 'SAHIH',  'STANDARD_EXECUTION', TRUE,  'All pillars & preconditions satisfied'),
    ('ID_DSN_MUI',        'PRE_AKAD', 'BATIL',  'PILLAR_MISSING',     TRUE,  'Missing rukn/shart renders contract BATIL'),
    ('ID_DSN_MUI',        'PRE_AKAD', 'BATIL',  'FUDHULI_UNMANDATED', TRUE,  'Shafi''i/ID baseline: Fudhuli routes directly to BATIL'),
    ('ID_DSN_MUI',        'MAWQUF',   'SAHIH',  'FUDHULI_RATIFY',     FALSE, 'Shafi''i Al-Jadid blocks ratifying Fudhuli'),
    ('ID_DSN_MUI',        'SAHIH',    'BATIL',  'SHARIA_AUDIT_VOID',  TRUE,  'Post-audit discovery of fundamental Riba/Gharar defect'),
    ('MY_BNM_SAC',        'PRE_AKAD', 'SAHIH',  'STANDARD_EXECUTION', TRUE,  'All pillars & BNM PD preconditions satisfied'),
    ('MY_BNM_SAC',        'PRE_AKAD', 'BATIL',  'PILLAR_MISSING',     TRUE,  'Missing pillar renders contract BATIL'),
    ('MY_BNM_SAC',        'PRE_AKAD', 'BATIL',  'FUDHULI_UNMANDATED', TRUE,  'Shafi''i baseline: Fudhuli routes to BATIL'),
    ('SA_SAMA_HANBALI',   'PRE_AKAD', 'SAHIH',  'STANDARD_EXECUTION', TRUE,  'All Hanbali pillars & preconditions satisfied'),
    ('SA_SAMA_HANBALI',   'PRE_AKAD', 'BATIL',  'PILLAR_MISSING',     TRUE,  'Missing pillar renders contract BATIL'),
    ('BH_AAOIFI',         'PRE_AKAD', 'SAHIH',  'STANDARD_EXECUTION', TRUE,  'All AAOIFI SS pillars satisfied'),
    ('BH_AAOIFI',         'PRE_AKAD', 'BATIL',  'PILLAR_MISSING',     TRUE,  'Missing pillar renders contract BATIL'),
    ('CLASSICAL_SHAFII',  'PRE_AKAD', 'SAHIH',  'STANDARD_EXECUTION', TRUE,  'Shafi''i pillars fulfilled'),
    ('CLASSICAL_SHAFII',  'PRE_AKAD', 'BATIL',  'FUDHULI_UNMANDATED', TRUE,  'Shafi''i Al-Jadid: Fudhuli is BATIL ab initio'),
    ('CLASSICAL_SHAFII',  'MAWQUF',   'SAHIH',  'FUDHULI_RATIFY',     FALSE, 'Shafi''i Al-Jadid strictly blocks MAWQUF -> SAHIH on Fudhuli'),
    ('CLASSICAL_SHAFII',  'PRE_AKAD', 'BATIL',  'PILLAR_MISSING',     TRUE,  'Shafi''i: Fasid = Batil in sales'),
    ('CLASSICAL_HANAFI',  'PRE_AKAD', 'SAHIH',  'STANDARD_EXECUTION', TRUE,  'Hanafi pillars & descriptions fulfilled'),
    ('CLASSICAL_HANAFI',  'PRE_AKAD', 'MAWQUF', 'FUDHULI_UNMANDATED', TRUE,  'Hanafi: Fudhuli sale suspended (MAWQUF) pending owner ratification'),
    ('CLASSICAL_HANAFI',  'MAWQUF',   'SAHIH',  'FUDHULI_RATIFY',     TRUE,  'Hanafi: Owner ratification (Ijazah) validates MAWQUF contract'),
    ('CLASSICAL_HANAFI',  'MAWQUF',   'BATIL',  'FUDHULI_REJECT',     TRUE,  'Hanafi: Owner rejection voids MAWQUF contract'),
    ('CLASSICAL_HANAFI',  'PRE_AKAD', 'FASID',  'ACCESSORY_DEFECT',   TRUE,  'Hanafi: Defect in accessory description (Wasf) yields FASID'),
    ('CLASSICAL_HANAFI',  'FASID',    'SAHIH',  'DEFECT_REMOVED',     TRUE,  'Hanafi: Removing Fasid clause cures contract to SAHIH'),
    ('CLASSICAL_HANAFI',  'FASID',    'BATIL',  'FASID_RESCINDED',    TRUE,  'Hanafi: Mandatory rescission (Faskh) of uncured Fasid contract'),
    ('CLASSICAL_HANAFI',  'PRE_AKAD', 'BATIL',  'PILLAR_MISSING',     TRUE,  'Hanafi: Defect in essence (Asl) yields BATIL'),
    ('CLASSICAL_MALIKI',  'PRE_AKAD', 'SAHIH',  'STANDARD_EXECUTION', TRUE,  'Maliki pillars fulfilled'),
    ('CLASSICAL_MALIKI',  'PRE_AKAD', 'MAWQUF', 'FUDHULI_UNMANDATED', TRUE,  'Maliki: Fudhuli sale suspended (MAWQUF)'),
    ('CLASSICAL_MALIKI',  'MAWQUF',   'SAHIH',  'FUDHULI_RATIFY',     TRUE,  'Maliki: Owner ratification validates MAWQUF'),
    ('CLASSICAL_MALIKI',  'PRE_AKAD', 'BATIL',  'PILLAR_MISSING',     TRUE,  'Maliki: Missing pillar yields BATIL'),
    ('CLASSICAL_HANBALI', 'PRE_AKAD', 'SAHIH',  'STANDARD_EXECUTION', TRUE,  'Hanbali pillars fulfilled'),
    ('CLASSICAL_HANBALI', 'PRE_AKAD', 'BATIL',  'PILLAR_MISSING',     TRUE,  'Hanbali: Missing pillar yields BATIL')
ON CONFLICT DO NOTHING;

-- ============================================================================
-- SECTION 2 (PART B): T0 `ref_data` — TWO-TIER RIBAWI/ZAKAT ASSET TAXONOMY
--                     & MULTI-REGULATOR SECURITY SCREENING
-- ============================================================================

-- 2.1 `ref_data.sharia_asset_classifications` (Textual Nass vs Analogical `معلولة` + Mithli/Qimi)
CREATE TABLE IF NOT EXISTS ref_data.sharia_asset_classifications (
    asset_class_code        TEXT PRIMARY KEY CHECK (asset_class_code ~ '^[A-Z0-9_]+$'),
    ontology                TEXT NOT NULL CHECK (ontology IN (
                                'RIBAWI_CURRENCY_GOLD_SILVER', 'RIBAWI_CURRENCY_FIAT',
                                'DIGITAL_CRYPTO_ASSET', 'RIBAWI_STAPLE_STORABLE_FOOD',
                                'RIBAWI_PERISHABLE_FOOD', 'RIBAWI_WEIGHED_NON_FOOD_METAL',
                                'NON_RIBAWI_TANGIBLE_ASSET', 'USUFRUCT_MANFAAH', 'SERVICE_KHIDMAH',
                                'EQUITY_SHARE', 'SUKUK_CERTIFICATE', 'DEBT_RECEIVABLE_DAYN',
                                'AGRICULTURAL_HARVEST', 'EXTRACTED_MINERAL', 'BURIED_TREASURE_RIKAZ'
                            )),
    is_textual_nass         BOOLEAN NOT NULL DEFAULT FALSE,
    ribawi_genus_code       TEXT,
    fungibility_kind        TEXT NOT NULL DEFAULT 'MITHLI' CHECK (fungibility_kind IN ('MITHLI', 'QIMI', 'RIGHT_OR_BENEFIT')),
    linked_currency_code    TEXT REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    is_edible               BOOLEAN NOT NULL DEFAULT FALSE,
    is_storable_staple      BOOLEAN NOT NULL DEFAULT FALSE,
    is_weighed_or_measured  BOOLEAN NOT NULL DEFAULT FALSE,
    gold_purity_bps         INT CHECK (gold_purity_bps IS NULL OR gold_purity_bps BETWEEN 0 AND 10000),
    eligible_for_salam      BOOLEAN NOT NULL DEFAULT FALSE,
    eligible_for_istisna    BOOLEAN NOT NULL DEFAULT FALSE,
    eligible_for_tawarruq   BOOLEAN NOT NULL DEFAULT FALSE,
    instrument_metadata     JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_no_currency_salam CHECK (
        NOT (ontology IN ('RIBAWI_CURRENCY_GOLD_SILVER', 'RIBAWI_CURRENCY_FIAT') AND eligible_for_salam)
    )
);

COMMENT ON TABLE ref_data.sharia_asset_classifications IS
    'تصنيف الأصول الشرعية ثنائي الطبقة (الأجناس الربوية المنصوصة الـ 6 مقابل المعلولة بالعلة، والمثلي مقابل القيمي، وربط جدول العملات): يغذّي محرك تنبيه الربا الآلي (SHARIA_RIBAWI_ALERT) وقواعد الزكاة والتمويل.';

INSERT INTO ref_data.sharia_asset_classifications (
    asset_class_code, ontology, is_textual_nass, ribawi_genus_code, fungibility_kind,
    linked_currency_code, is_edible, is_storable_staple, is_weighed_or_measured,
    gold_purity_bps, eligible_for_salam, eligible_for_istisna, eligible_for_tawarruq
) VALUES
    ('GOLD_BULLION_24K',     'RIBAWI_CURRENCY_GOLD_SILVER',   TRUE,  'GOLD',      'MITHLI', 'GOLD_G', FALSE, FALSE, TRUE,  9990, FALSE, FALSE, FALSE),
    ('GOLD_JEWELRY_CRAFTED', 'RIBAWI_CURRENCY_GOLD_SILVER',   TRUE,  'GOLD',      'QIMI',   NULL,     FALSE, FALSE, TRUE,  7500, FALSE, FALSE, FALSE),
    ('GOLD_ALLOY_40PCT',     'RIBAWI_CURRENCY_GOLD_SILVER',   FALSE, 'GOLD',      'MITHLI', NULL,     FALSE, FALSE, TRUE,  4000, FALSE, FALSE, FALSE),
    ('SILVER_BULLION',       'RIBAWI_CURRENCY_GOLD_SILVER',   TRUE,  'SILVER',    'MITHLI', NULL,     FALSE, FALSE, TRUE,  NULL, FALSE, FALSE, FALSE),
    ('FIAT_IDR',             'RIBAWI_CURRENCY_FIAT',          FALSE, 'FIAT_IDR',  'MITHLI', 'IDR',    FALSE, FALSE, FALSE, NULL, FALSE, FALSE, FALSE),
    ('FIAT_MYR',             'RIBAWI_CURRENCY_FIAT',          FALSE, 'FIAT_MYR',  'MITHLI', 'MYR',    FALSE, FALSE, FALSE, NULL, FALSE, FALSE, FALSE),
    ('FIAT_SAR',             'RIBAWI_CURRENCY_FIAT',          FALSE, 'FIAT_SAR',  'MITHLI', 'SAR',    FALSE, FALSE, FALSE, NULL, FALSE, FALSE, FALSE),
    ('FIAT_BHD',             'RIBAWI_CURRENCY_FIAT',          FALSE, 'FIAT_BHD',  'MITHLI', 'BHD',    FALSE, FALSE, FALSE, NULL, FALSE, FALSE, FALSE),
    ('FIAT_USD',             'RIBAWI_CURRENCY_FIAT',          FALSE, 'FIAT_USD',  'MITHLI', 'USD',    FALSE, FALSE, FALSE, NULL, FALSE, FALSE, FALSE),
    ('FIAT_SGD',             'RIBAWI_CURRENCY_FIAT',          FALSE, 'FIAT_SGD',  'MITHLI', 'SGD',    FALSE, FALSE, FALSE, NULL, FALSE, FALSE, FALSE),
    ('CRYPTO_DIGITAL_ASSET', 'DIGITAL_CRYPTO_ASSET',          FALSE, 'CRYPTO',    'MITHLI', NULL,     FALSE, FALSE, FALSE, NULL, FALSE, FALSE, FALSE),
    ('WHEAT',                'RIBAWI_STAPLE_STORABLE_FOOD',   TRUE,  'WHEAT',     'MITHLI', NULL,     TRUE,  TRUE,  TRUE,  NULL, TRUE,  FALSE, TRUE),
    ('BARLEY',               'RIBAWI_STAPLE_STORABLE_FOOD',   TRUE,  'BARLEY',    'MITHLI', NULL,     TRUE,  TRUE,  TRUE,  NULL, TRUE,  FALSE, TRUE),
    ('DATES',                'RIBAWI_STAPLE_STORABLE_FOOD',   TRUE,  'DATES',     'MITHLI', NULL,     TRUE,  TRUE,  TRUE,  NULL, TRUE,  FALSE, TRUE),
    ('SALT',                 'RIBAWI_STAPLE_STORABLE_FOOD',   TRUE,  'SALT',      'MITHLI', NULL,     TRUE,  TRUE,  TRUE,  NULL, TRUE,  FALSE, TRUE),
    ('RICE_STAPLE',          'RIBAWI_STAPLE_STORABLE_FOOD',   FALSE, 'RICE',      'MITHLI', NULL,     TRUE,  TRUE,  TRUE,  NULL, TRUE,  FALSE, TRUE),
    ('FRESH_APPLES',         'RIBAWI_PERISHABLE_FOOD',        FALSE, 'APPLES',    'MITHLI', NULL,     TRUE,  FALSE, TRUE,  NULL, TRUE,  FALSE, FALSE),
    ('COPPER_LME',           'RIBAWI_WEIGHED_NON_FOOD_METAL', FALSE, 'COPPER',    'MITHLI', NULL,     FALSE, FALSE, TRUE,  NULL, TRUE,  FALSE, TRUE),
    ('NON_RIBAWI_TANGIBLE',  'NON_RIBAWI_TANGIBLE_ASSET',     FALSE, NULL,        'QIMI',   NULL,     FALSE, FALSE, FALSE, NULL, TRUE,  TRUE,  TRUE),
    ('USUFRUCT_MANFAAH',     'USUFRUCT_MANFAAH',              FALSE, NULL,        'RIGHT_OR_BENEFIT', NULL, FALSE, FALSE, FALSE, NULL, FALSE, FALSE, FALSE),
    ('SERVICE_KHIDMAH',      'SERVICE_KHIDMAH',               FALSE, NULL,        'RIGHT_OR_BENEFIT', NULL, FALSE, FALSE, FALSE, NULL, FALSE, FALSE, FALSE),
    ('EQUITY_SHARE_HALAL',   'EQUITY_SHARE',                  FALSE, NULL,        'MITHLI', NULL,     FALSE, FALSE, FALSE, NULL, FALSE, FALSE, FALSE),
    ('EQUITY_SHARE_QUNYAH',  'EQUITY_SHARE',                  FALSE, NULL,        'MITHLI', NULL,     FALSE, FALSE, FALSE, NULL, FALSE, FALSE, FALSE),
    ('SUKUK_CERTIFICATE',    'SUKUK_CERTIFICATE',             FALSE, NULL,        'MITHLI', NULL,     FALSE, FALSE, FALSE, NULL, FALSE, FALSE, FALSE),
    ('DEBT_RECEIVABLE_DAYN', 'DEBT_RECEIVABLE_DAYN',          FALSE, NULL,        'RIGHT_OR_BENEFIT', NULL, FALSE, FALSE, FALSE, NULL, FALSE, FALSE, FALSE),
    ('AGRICULTURAL_HARVEST', 'AGRICULTURAL_HARVEST',          FALSE, 'GRAIN',     'MITHLI', NULL,     TRUE,  TRUE,  TRUE,  NULL, TRUE,  FALSE, FALSE),
    ('EXTRACTED_MINERAL',    'EXTRACTED_MINERAL',             FALSE, NULL,        'MITHLI', NULL,     FALSE, FALSE, TRUE,  NULL, TRUE,  FALSE, TRUE),
    ('BURIED_TREASURE_RIKAZ','BURIED_TREASURE_RIKAZ',         FALSE, NULL,        'QIMI',   NULL,     FALSE, FALSE, FALSE, NULL, FALSE, FALSE, FALSE)
ON CONFLICT (asset_class_code) DO NOTHING;

-- 2.2 `ref_data.profile_asset_ribawi_map` (Profile-Aware 'Illah + `is_halal_tradable` Gate!)
CREATE TABLE IF NOT EXISTS ref_data.profile_asset_ribawi_map (
    profile_code             TEXT NOT NULL REFERENCES ref_data.sharia_policy_profiles(profile_code) ON DELETE RESTRICT,
    asset_class_code         TEXT NOT NULL REFERENCES ref_data.sharia_asset_classifications(asset_class_code) ON DELETE RESTRICT,
    is_halal_tradable        BOOLEAN NOT NULL DEFAULT TRUE,
    is_ribawi_in_profile     BOOLEAN NOT NULL,
    illah_group              TEXT NOT NULL CHECK (illah_group IN (
                                 'BOX1_CURRENCY', 'BOX1_DEMONETIZED_PRECIOUS_METAL',
                                 'BOX2_FOOD_MEASURE', 'BOX3_WEIGHED_METAL', 'NONE'
                             )),
    spot_settlement_max_days SMALLINT NOT NULL DEFAULT 0 CHECK (spot_settlement_max_days >= 0),
    alert_severity           TEXT NOT NULL DEFAULT 'NONE' CHECK (alert_severity IN ('HARD_BLOCK', 'WARNING', 'INFO_CONDITIONAL', 'NONE')),
    override_citation        TEXT,
    PRIMARY KEY (profile_code, asset_class_code),
    CONSTRAINT chk_ribawi_illah_coherence CHECK (
        (is_ribawi_in_profile = FALSE AND illah_group = 'NONE')
        OR (is_ribawi_in_profile = TRUE AND illah_group <> 'NONE')
    )
);

COMMENT ON TABLE ref_data.profile_asset_ribawi_map IS
    'خريطة العِلل الربوية وحكم التداول الحلال (is_halal_tradable) لكل مذهب ومرجعية: تفصل الذهب في فتوى 77/2010 (BOX1_DEMONETIZED_PRECIOUS_METAL) دون فتح باب ربا الذهب بالذهب أو الفضة، وتسمح بتبديل حكم العملات الرقمية حسب المرجعية.';

INSERT INTO ref_data.profile_asset_ribawi_map (
    profile_code, asset_class_code, is_halal_tradable, is_ribawi_in_profile, illah_group, spot_settlement_max_days, alert_severity, override_citation
)
SELECT
    p.profile_code,
    c.asset_class_code,
    TRUE,
    CASE
        WHEN c.ontology IN ('RIBAWI_CURRENCY_GOLD_SILVER', 'RIBAWI_CURRENCY_FIAT') THEN TRUE
        WHEN c.ontology = 'RIBAWI_STAPLE_STORABLE_FOOD' THEN TRUE
        WHEN c.ontology = 'RIBAWI_PERISHABLE_FOOD' AND p.profile_code IN ('CLASSICAL_SHAFII', 'ID_DSN_MUI', 'MY_BNM_SAC', 'CLASSICAL_HANAFI', 'CLASSICAL_HANBALI', 'SA_SAMA_HANBALI', 'BH_AAOIFI') THEN TRUE
        WHEN c.ontology = 'RIBAWI_WEIGHED_NON_FOOD_METAL' AND p.profile_code IN ('CLASSICAL_HANAFI', 'CLASSICAL_HANBALI') THEN TRUE
        ELSE FALSE
    END,
    CASE
        WHEN c.ontology IN ('RIBAWI_CURRENCY_GOLD_SILVER', 'RIBAWI_CURRENCY_FIAT') THEN 'BOX1_CURRENCY'
        WHEN c.ontology = 'RIBAWI_STAPLE_STORABLE_FOOD' THEN 'BOX2_FOOD_MEASURE'
        WHEN c.ontology = 'RIBAWI_PERISHABLE_FOOD' AND p.profile_code IN ('CLASSICAL_SHAFII', 'ID_DSN_MUI', 'MY_BNM_SAC', 'CLASSICAL_HANAFI', 'CLASSICAL_HANBALI', 'SA_SAMA_HANBALI', 'BH_AAOIFI') THEN 'BOX2_FOOD_MEASURE'
        WHEN c.ontology = 'RIBAWI_WEIGHED_NON_FOOD_METAL' AND p.profile_code IN ('CLASSICAL_HANAFI', 'CLASSICAL_HANBALI') THEN 'BOX3_WEIGHED_METAL'
        ELSE 'NONE'
    END,
    CASE
        WHEN p.profile_code = 'MY_BNM_SAC' AND c.ontology IN ('RIBAWI_CURRENCY_FIAT', 'RIBAWI_CURRENCY_GOLD_SILVER') THEN 2
        ELSE 0
    END,
    CASE
        WHEN c.ontology IN ('RIBAWI_CURRENCY_GOLD_SILVER', 'RIBAWI_CURRENCY_FIAT', 'RIBAWI_STAPLE_STORABLE_FOOD') THEN 'WARNING'
        ELSE 'NONE'
    END,
    'Baseline Madhhab/Regulator Ribawi Matrix'
FROM ref_data.sharia_policy_profiles p
CROSS JOIN ref_data.sharia_asset_classifications c
ON CONFLICT (profile_code, asset_class_code) DO NOTHING;

-- Profile-specific overrides:
UPDATE ref_data.profile_asset_ribawi_map
SET illah_group = 'BOX1_DEMONETIZED_PRECIOUS_METAL',
    alert_severity = 'INFO_CONDITIONAL',
    override_citation = 'DSN-MUI Fatwa No. 77/DSN-MUI/V/2010 (Cicil Emas fixed-price Murabaha vs IDR; Gold-for-Gold/Silver still strictly spot)'
WHERE profile_code = 'ID_DSN_MUI'
  AND asset_class_code IN ('GOLD_BULLION_24K', 'GOLD_JEWELRY_CRAFTED');

UPDATE ref_data.profile_asset_ribawi_map
SET is_halal_tradable = FALSE,
    is_ribawi_in_profile = FALSE,
    illah_group = 'NONE',
    alert_severity = 'HARD_BLOCK',
    override_citation = 'MUI Ijtima Ulama 2021 (unbacked crypto non-tradable under ID_DSN_MUI)'
WHERE profile_code = 'ID_DSN_MUI'
  AND asset_class_code = 'CRYPTO_DIGITAL_ASSET';

UPDATE ref_data.profile_asset_ribawi_map
SET illah_group = 'BOX1_DEMONETIZED_PRECIOUS_METAL',
    alert_severity = 'INFO_CONDITIONAL',
    override_citation = 'BNM SAC 220th/228th/231st Mtgs (Crafted jewelry deferred BNPL vs MYR; bullion strictly spot <= T+2)'
WHERE profile_code = 'MY_BNM_SAC'
  AND asset_class_code = 'GOLD_JEWELRY_CRAFTED';

UPDATE ref_data.profile_asset_ribawi_map
SET is_ribawi_in_profile = FALSE,
    illah_group = 'NONE',
    alert_severity = 'WARNING',
    override_citation = 'AAOIFI SS No. 57 Alloy Rule (<=50% gold: non-ribawi vs goods; spot mandatory vs Gold/Silver/Currency)'
WHERE profile_code = 'BH_AAOIFI'
  AND asset_class_code = 'GOLD_ALLOY_40PCT';

-- 2.3 `ref_data.evaluate_asset_exchange_rules()` (Round 2 [CRITICAL-08] 5-Layer Fail-Closed Evaluator!)
CREATE OR REPLACE FUNCTION ref_data.evaluate_asset_exchange_rules(
    p_profile_code TEXT,
    p_asset_a_code TEXT,
    p_asset_b_code TEXT
)
RETURNS TABLE (
    exchange_permitted       BOOLEAN,
    must_be_spot_taqabudh    BOOLEAN,
    max_settlement_days      SMALLINT,
    must_be_equal_qty        BOOLEAN,
    mudda_ajwah_weight_guard BOOLEAN,
    credit_sale_allowed      BOOLEAN,
    alert_code               TEXT,
    requires_policy_rule     TEXT,
    ruling_reason            TEXT
)
LANGUAGE plpgsql
STABLE
SET search_path = ref_data, pg_catalog
AS $$
DECLARE
    v_norm_prof   TEXT := ref_data.fn_normalize_policy_profile_code(p_profile_code);
    v_prof_active BOOLEAN;
    a             RECORD;
    b             RECORD;
    v_a_has_gold  BOOLEAN;
    v_b_has_gold  BOOLEAN;
    v_a_is_thaman BOOLEAN;
    v_b_is_thaman BOOLEAN;
BEGIN
    IF p_profile_code IS NULL OR p_asset_a_code IS NULL OR p_asset_b_code IS NULL THEN
        RAISE EXCEPTION 'SHARIA_EXCHANGE_NULL_INPUT: profile and both asset codes are required.'
            USING ERRCODE = 'invalid_parameter_value';
    END IF;

    SELECT is_active INTO v_prof_active
    FROM ref_data.sharia_policy_profiles WHERE profile_code = v_norm_prof;
    IF NOT COALESCE(v_prof_active, FALSE) THEN
        RAISE EXCEPTION 'SHARIA_PROFILE_INACTIVE_OR_MISSING: %', v_norm_prof
            USING ERRCODE = 'restrict_violation';
    END IF;

    SELECT c.*, m.is_halal_tradable, m.is_ribawi_in_profile, m.illah_group, m.spot_settlement_max_days
    INTO a
    FROM ref_data.sharia_asset_classifications c
    JOIN ref_data.profile_asset_ribawi_map m ON m.asset_class_code = c.asset_class_code
    WHERE m.profile_code = v_norm_prof AND c.asset_class_code = p_asset_a_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'SHARIA_ASSET_UNMAPPED: (%, %)', v_norm_prof, p_asset_a_code
            USING ERRCODE = 'restrict_violation';
    END IF;

    SELECT c.*, m.is_halal_tradable, m.is_ribawi_in_profile, m.illah_group, m.spot_settlement_max_days
    INTO b
    FROM ref_data.sharia_asset_classifications c
    JOIN ref_data.profile_asset_ribawi_map m ON m.asset_class_code = c.asset_class_code
    WHERE m.profile_code = v_norm_prof AND c.asset_class_code = p_asset_b_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'SHARIA_ASSET_UNMAPPED: (%, %)', v_norm_prof, p_asset_b_code
            USING ERRCODE = 'restrict_violation';
    END IF;

    -- Layer 0: Mal Mutaqawwim / Halal Tradability Gate (blocks forbidden crypto in ID_DSN_MUI!)
    IF NOT a.is_halal_tradable OR NOT b.is_halal_tradable THEN
        RETURN QUERY SELECT FALSE, FALSE, NULL::SMALLINT, FALSE, FALSE, FALSE,
            'SHARIA_NON_TRADABLE_ASSET'::TEXT, NULL::TEXT,
            'ASSET_NOT_HALAL_TRADABLE_IN_PROFILE: exchange forbidden by jurisdiction/madhhab profile';
        RETURN;
    END IF;

    v_a_has_gold  := (COALESCE(a.gold_purity_bps, 0) > 0 OR a.ribawi_genus_code = 'GOLD');
    v_b_has_gold  := (COALESCE(b.gold_purity_bps, 0) > 0 OR b.ribawi_genus_code = 'GOLD');
    v_a_is_thaman := (v_a_has_gold OR a.ribawi_genus_code = 'SILVER' OR a.linked_currency_code IS NOT NULL OR a.illah_group = 'BOX1_CURRENCY');
    v_b_is_thaman := (v_b_has_gold OR b.ribawi_genus_code = 'SILVER' OR b.linked_currency_code IS NOT NULL OR b.illah_group = 'BOX1_CURRENCY');

    -- Layer 1: Both contain Gold (Bullion<->Bullion, Jewelry<->Bullion, AND Pure Gold<->Sub-50% Alloy Mudda 'Ajwah!)
    IF v_a_has_gold AND v_b_has_gold THEN
        IF COALESCE(a.gold_purity_bps, 10000) <= 5000 OR COALESCE(b.gold_purity_bps, 10000) <= 5000 THEN
            RETURN QUERY SELECT TRUE, TRUE, 0::SMALLINT, FALSE, TRUE, FALSE,
                'SHARIA_RIBAWI_ALERT'::TEXT, 'MUDDA_AJWAH_ALLOY_EXCHANGE'::TEXT,
                'GOLD_VS_SUB50_ALLOY: Spot mandatory + Mudda Ajwah fine-gold excess weight guard required';
            RETURN;
        END IF;
        RETURN QUERY SELECT TRUE, TRUE, 0::SMALLINT, TRUE, FALSE, FALSE,
            'SHARIA_RIBAWI_ALERT'::TEXT, NULL::TEXT,
            'SAME_GENUS_GOLD (incl. Bullion/Jewelry): Spot Taqabudh + Equal Fine Weight mandatory across all profiles';
        RETURN;
    END IF;

    -- Layer 1b: Identical Textual Nass Genus or Identical Ribawi Genus (USD<->USD, SILVER<->SILVER, WHEAT<->WHEAT)
    IF a.ribawi_genus_code IS NOT NULL AND a.ribawi_genus_code = b.ribawi_genus_code
       AND (a.is_textual_nass OR b.is_textual_nass OR (a.is_ribawi_in_profile AND b.is_ribawi_in_profile)) THEN
        RETURN QUERY SELECT TRUE, TRUE, 0::SMALLINT, TRUE, FALSE, FALSE,
            'SHARIA_RIBAWI_ALERT'::TEXT, NULL::TEXT,
            'SAME_RIBAWI_GENUS: Riba al-Fadl & Riba al-Nasiah prohibited (spot + equal qty)';
        RETURN;
    END IF;

    -- Layer 2: Gold (incl. Jewelry & <=50% Alloy) <-> Silver (universal Spot Sarf across ALL profiles!)
    IF (v_a_has_gold AND b.ribawi_genus_code = 'SILVER') OR (v_b_has_gold AND a.ribawi_genus_code = 'SILVER') THEN
        RETURN QUERY SELECT TRUE, TRUE, 0::SMALLINT, FALSE, FALSE, FALSE,
            'SHARIA_RIBAWI_ALERT'::TEXT, NULL::TEXT,
            'GOLD_VS_SILVER_SARF: Spot Taqabudh mandatory across all profiles';
        RETURN;
    END IF;

    -- Layer 2b: AAOIFI SS 57 Sub-50% Gold Alloy exchanged against Fiat Currency -> Spot mandatory!
    IF v_norm_prof = 'BH_AAOIFI'
       AND ((v_a_has_gold AND COALESCE(a.gold_purity_bps, 10000) <= 5000 AND v_b_is_thaman)
         OR (v_b_has_gold AND COALESCE(b.gold_purity_bps, 10000) <= 5000 AND v_a_is_thaman)) THEN
        RETURN QUERY SELECT TRUE, TRUE, 0::SMALLINT, FALSE, FALSE, FALSE,
            'SHARIA_RIBAWI_ALERT'::TEXT, NULL::TEXT,
            'AAOIFI_SS57_SUB50_ALLOY_VS_CURRENCY: Spot Taqabudh mandatory when <=50% gold alloy faces currency';
        RETURN;
    END IF;

    -- Layer 3: Profile 'Illah Box Comparison
    IF a.is_ribawi_in_profile AND b.is_ribawi_in_profile AND a.illah_group = b.illah_group THEN
        RETURN QUERY SELECT TRUE, TRUE,
            LEAST(a.spot_settlement_max_days, b.spot_settlement_max_days),
            FALSE, FALSE, FALSE,
            'SHARIA_RIBAWI_ALERT'::TEXT, NULL::TEXT,
            'SAME_RIBAWI_ILLAH_DIFF_GENUS: Sarf/Riba al-Nasiah prohibited (spot required, unequal qty ok)';
        RETURN;
    END IF;

    -- Layer 4: Permitted Credit Sale — attach mandatory DEFERRED_GOLD_SALE policy hook whenever Gold faces Fiat!
    RETURN QUERY SELECT TRUE, FALSE, NULL::SMALLINT, FALSE, FALSE, TRUE,
        CASE WHEN (v_a_has_gold AND v_b_is_thaman) OR (v_b_has_gold AND v_a_is_thaman) OR a.is_ribawi_in_profile OR b.is_ribawi_in_profile
             THEN 'SHARIA_RIBAWI_ALERT' ELSE 'NONE' END,
        CASE WHEN (v_a_has_gold AND v_b_is_thaman) OR (v_b_has_gold AND v_a_is_thaman)
             THEN 'DEFERRED_GOLD_SALE' ELSE NULL END,
        'DIFFERENT_ILLAH_OR_DEMONETIZED: Deferred/credit sale permitted subject to contract eligibility & policy guards';
END;
$$;

-- 2.4 `ref_data.sharia_security_screening_profiles` (Temporally Versioned — POJK 8/2025 & AAOIFI SS 21/62!)
CREATE TABLE IF NOT EXISTS ref_data.sharia_security_screening_profiles (
    screen_id                  BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    profile_code               TEXT NOT NULL REFERENCES ref_data.sharia_policy_profiles(profile_code) ON DELETE RESTRICT,
    security_scope             TEXT NOT NULL CHECK (security_scope IN ('LISTED_EQUITY', 'UNLISTED_MSME_EQUITY', 'SUKUK')),
    effective_period           DATERANGE NOT NULL CHECK (NOT isempty(effective_period)),
    debt_ceiling_bps           INT CHECK (debt_ceiling_bps IS NULL OR debt_ceiling_bps BETWEEN 0 AND 10000),
    debt_denominator           TEXT CHECK (debt_denominator IN ('MARKET_CAP', 'TOTAL_ASSETS', 'ENTERPRISE_VALUE', 'AVG_24M_MKTCAP')),
    interest_cash_ceiling_bps  INT CHECK (interest_cash_ceiling_bps IS NULL OR interest_cash_ceiling_bps BETWEEN 0 AND 10000),
    non_halal_rev_ceiling_bps  INT CHECK (non_halal_rev_ceiling_bps IS NULL OR non_halal_rev_ceiling_bps BETWEEN 0 AND 10000),
    mixed_activity_ceiling_bps INT CHECK (mixed_activity_ceiling_bps IS NULL OR mixed_activity_ceiling_bps BETWEEN 0 AND 10000),
    min_tangible_asset_bps     INT CHECK (min_tangible_asset_bps IS NULL OR min_tangible_asset_bps BETWEEN 0 AND 10000),
    ss62_true_sale_required    BOOLEAN NOT NULL DEFAULT FALSE,
    purification_mandatory     BOOLEAN NOT NULL DEFAULT TRUE,
    citation                   TEXT NOT NULL,
    CONSTRAINT excl_screen_overlap EXCLUDE USING GIST (
        profile_code WITH =,
        security_scope WITH =,
        effective_period WITH &&
    )
);

COMMENT ON TABLE ref_data.sharia_security_screening_profiles IS
    'معايير فحص الأسهم والصكوك الشرعية المؤرّخة زمنياً بنقاط الأساس الصحيحة (bps): تطبّق تشديد OJK POJK 8/2025 (خفض الدخل غير الحلال من 10% إلى 5% في أبريل 2026) وتتبّع ثنائي لـ AAOIFI SS 21 وSS 62.';

INSERT INTO ref_data.sharia_security_screening_profiles (
    profile_code, security_scope, effective_period, debt_ceiling_bps, debt_denominator,
    interest_cash_ceiling_bps, non_halal_rev_ceiling_bps, mixed_activity_ceiling_bps,
    min_tangible_asset_bps, ss62_true_sale_required, purification_mandatory, citation
) VALUES
    ('ID_DSN_MUI',      'LISTED_EQUITY',        '[2017-07-07,2026-04-01)', 4500, 'TOTAL_ASSETS',     NULL, 1000, NULL, NULL, FALSE, FALSE, 'POJK No. 35/POJK.04/2017 (Revoked by POJK 8/2025)'),
    ('ID_DSN_MUI',      'LISTED_EQUITY',        '[2026-04-01,infinity)',   4500, 'TOTAL_ASSETS',     NULL,  500, NULL, NULL, FALSE, TRUE,  'POJK No. 8 Tahun 2025 (Non-halal <= 5% eff. Apr 2026; Debt phasing 45% -> 33% over 10 yrs)'),
    ('MY_BNM_SAC',      'LISTED_EQUITY',        '[2013-11-01,infinity)',   3300, 'TOTAL_ASSETS',     3300,  500, 2000, NULL, FALSE, FALSE, 'SC Malaysia SAC Revised Screening Methodology'),
    ('MY_BNM_SAC',      'UNLISTED_MSME_EQUITY', '[2022-01-01,infinity)',   4900, 'TOTAL_ASSETS',     3300,  500, 2000, NULL, FALSE, FALSE, 'SC Malaysia Unlisted MSME Shariah Screening'),
    ('SA_SAMA_HANBALI', 'LISTED_EQUITY',        '[2020-01-01,infinity)',   3300, 'ENTERPRISE_VALUE', 3000,  500, NULL, NULL, FALSE, TRUE,  'Al Rajhi Shariah Board Res. 485 & Saudi Capital Market Practice'),
    ('BH_AAOIFI',       'LISTED_EQUITY',        '[2004-05-01,infinity)',   3000, 'MARKET_CAP',       3000,  500, NULL, 3000, FALSE, TRUE,  'AAOIFI SS No. 21 (Financial Papers / Shares)'),
    ('BH_AAOIFI',       'SUKUK',                '[2003-05-01,infinity)',   NULL, NULL,               NULL,  500, NULL, 3300, FALSE, TRUE,  'AAOIFI SS No. 17 & SS No. 62 Exposure Draft (On Hold Nov 2025 — Dual Pre/Post SS 62 Tracking)')
ON CONFLICT DO NOTHING;

-- 2.5 `ref_data.zakat_asset_rules` + Omar's Exact Solar `CEIL` Function!
CREATE TABLE IF NOT EXISTS ref_data.zakat_asset_rules (
    zakat_rule_id                BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    profile_code                 TEXT NOT NULL REFERENCES ref_data.sharia_policy_profiles(profile_code) ON DELETE RESTRICT,
    asset_class_code             TEXT NOT NULL REFERENCES ref_data.sharia_asset_classifications(asset_class_code) ON DELETE RESTRICT,
    effective_period             DATERANGE NOT NULL DEFAULT '[2023-01-01,infinity)' CHECK (NOT isempty(effective_period)),
    is_zakatable                 BOOLEAN NOT NULL,
    nisab_reference              TEXT NOT NULL CHECK (nisab_reference IN (
                                     'GOLD_85G_24K', 'GOLD_87_48G_HANAFI', 'GOLD_85G_14K_BAZNAS_2026',
                                     'SILVER_595G', 'SILVER_612_36G_HANAFI', 'GRAIN_653KG_GABAH', 'RICE_524KG_BERAS', 'NONE'
                                 )),
    nisab_weight_micrograms      BIGINT CHECK (nisab_weight_micrograms IS NULL OR nisab_weight_micrograms >= 0),
    nisab_purity_bps             SMALLINT NOT NULL DEFAULT 10000 CHECK (nisab_purity_bps BETWEEN 1 AND 10000),
    hawl_required                BOOLEAN NOT NULL,
    zakat_rate_lunar_bps         SMALLINT NOT NULL CHECK (zakat_rate_lunar_bps IN (0, 250, 500, 750, 1000, 2000)),
    aaoifi_solar_convention_rate NUMERIC(7,6),
    valuation_basis              TEXT NOT NULL CHECK (valuation_basis IN (
                                     'MARKET_NRV', 'FACE_VALUE_NET_ECL', 'HARVEST_GROSS',
                                     'UNDERLYING_ZAKATABLE_NET_ASSETS', 'EXEMPT_PRINCIPAL'
                                 )),
    corporate_method_default     TEXT CHECK (corporate_method_default IN (
                                     'NET_ASSETS', 'NET_INVESTED_FUNDS', 'ZATCA_SAUDI_GCC_SHARE', 'NOT_APPLICABLE'
                                 )),
    citation                     TEXT NOT NULL,
    CONSTRAINT chk_zakat_nisab_weight CHECK (
        (nisab_reference = 'NONE' AND COALESCE(nisab_weight_micrograms, 0) = 0)
        OR (nisab_reference <> 'NONE' AND nisab_weight_micrograms > 0)
    ),
    CONSTRAINT excl_zakat_rule_overlap EXCLUDE USING GIST (
        profile_code WITH =,
        asset_class_code WITH =,
        effective_period WITH &&
    )
);

COMMENT ON TABLE ref_data.zakat_asset_rules IS
    'قواعد الزكاة حسب الصنف والمرجعية (AAOIFI FAS 39/SS 35 وBAZNAS/PMA 31/2019 وDecree 15/2026 وZATCA 1007): تخزّن النصاب بالميكروغرام الصحيح BIGINT متطابقاً مع GOLD_G، وتفصل أسهم المتاجرة عن أسهم القنية، وتعتمد معادلة الأيام الدقيقة بتقريب CEIL لصالح الفقراء.';

INSERT INTO ref_data.zakat_asset_rules (
    profile_code, asset_class_code, effective_period, is_zakatable, nisab_reference,
    nisab_weight_micrograms, nisab_purity_bps, hawl_required, zakat_rate_lunar_bps,
    aaoifi_solar_convention_rate, valuation_basis, corporate_method_default, citation
) VALUES
    ('BH_AAOIFI',        'FIAT_BHD',             '[2023-01-01,infinity)', TRUE,  'GOLD_85G_24K',             85000000,    10000, TRUE,  250,  0.025775, 'FACE_VALUE_NET_ECL',              'NET_ASSETS',            'AAOIFI FAS 39 & SS 35 Cl. 3/2/2'),
    ('ID_DSN_MUI',       'FIAT_IDR',             '[2023-01-01,infinity)', TRUE,  'GOLD_85G_24K',             85000000,    10000, TRUE,  250,  0.025775, 'FACE_VALUE_NET_ECL',              'NET_ASSETS',            'PMA 52/2014 & 31/2019 (85g 24K Gold Nisab)'),
    ('ID_DSN_MUI',       'SERVICE_KHIDMAH',      '[2026-01-01,infinity)', TRUE,  'GOLD_85G_14K_BAZNAS_2026', 85000000,     5833, FALSE, 250,  NULL,     'FACE_VALUE_NET_ECL',              'NOT_APPLICABLE',        'BAZNAS Chair Decree No. 15/2026 (85g 14K Income Zakat)'),
    ('CLASSICAL_HANAFI', 'GOLD_BULLION_24K',     '[1900-01-01,infinity)', TRUE,  'GOLD_87_48G_HANAFI',       87480000,    10000, TRUE,  250,  NULL,     'MARKET_NRV',                      'NOT_APPLICABLE',        'Classical Hanafi Metrology (20 mithqal x 4.374g = 87.48g)'),
    ('SA_SAMA_HANBALI',  'FIAT_SAR',             '[2024-02-29,infinity)', TRUE,  'GOLD_85G_24K',             85000000,    10000, TRUE,  250,  0.025775, 'FACE_VALUE_NET_ECL',              'ZATCA_SAUDI_GCC_SHARE', 'ZATCA Ministerial Decision No. 1007 (1445H / 2024)'),
    ('BH_AAOIFI',        'EQUITY_SHARE_HALAL',   '[2023-01-01,infinity)', TRUE,  'GOLD_85G_24K',             85000000,    10000, TRUE,  250,  0.025775, 'MARKET_NRV',                      'NET_ASSETS',            'AAOIFI SS 35: Trading equities valued at full market NRV'),
    ('BH_AAOIFI',        'EQUITY_SHARE_QUNYAH',  '[2023-01-01,infinity)', TRUE,  'GOLD_85G_24K',             85000000,    10000, TRUE,  250,  0.025775, 'UNDERLYING_ZAKATABLE_NET_ASSETS', 'NET_ASSETS',            'AAOIFI SS 35: Long-term Qunyah shares assessed on underlying zakatable net current assets'),
    ('BH_AAOIFI',        'USUFRUCT_MANFAAH',     '[2023-01-01,infinity)', FALSE, 'NONE',                              0,    10000, FALSE,   0,  NULL,     'EXEMPT_PRINCIPAL',                'NOT_APPLICABLE',        'AAOIFI SS 35 / FAS 39: Fixed/leased principal exempt; net cash yield joins liquid pool'),
    ('ID_DSN_MUI',       'AGRICULTURAL_HARVEST', '[2014-01-01,infinity)', TRUE,  'GRAIN_653KG_GABAH',      653000000000,  10000, FALSE, 500,  NULL,     'HARVEST_GROSS',                   'NOT_APPLICABLE',        'PMA 52/2014 Pasal 14 (5 Awsuq = 653kg gabah; irrigated 500 bps / rain-fed 1000 bps; due at harvest)'),
    ('ID_DSN_MUI',       'BURIED_TREASURE_RIKAZ','[2014-01-01,infinity)', TRUE,  'NONE',                              0,    10000, FALSE,2000,  NULL,     'MARKET_NRV',                      'NOT_APPLICABLE',        'PMA 52/2014 Pasal 28 & AAOIFI SS 35 (2000 bps / 20%, zero nisab, zero hawl)')
ON CONFLICT DO NOTHING;

-- Omar's Exact Solar Day-Count CEIL Zakat Calculator + Round 2 [HIGH-01] Edge-Case Guards
CREATE OR REPLACE FUNCTION ref_data.fn_compute_zakat_due_minor(
    p_base_minor            BIGINT,
    p_lunar_bps             INT,
    p_is_solar_year         BOOLEAN DEFAULT FALSE,
    p_hawl_required         BOOLEAN DEFAULT TRUE,
    p_fiscal_days           NUMERIC DEFAULT 365.25,
    p_lunar_days            NUMERIC DEFAULT 354,
    p_rounding_mode         TEXT DEFAULT 'CEIL_AHABBU_LIL_FUQARA',
    p_nisab_threshold_minor BIGINT DEFAULT 0
)
RETURNS BIGINT
LANGUAGE plpgsql
IMMUTABLE
SET search_path = pg_catalog
AS $$
DECLARE
    v_exact_due NUMERIC(38, 12);
BEGIN
    IF p_base_minor IS NULL OR p_lunar_bps IS NULL OR p_is_solar_year IS NULL
       OR p_hawl_required IS NULL OR p_fiscal_days IS NULL OR p_lunar_days IS NULL
       OR p_rounding_mode IS NULL OR p_nisab_threshold_minor IS NULL THEN
        RAISE EXCEPTION 'ZAKAT_NULL_PARAMETER: all parameters to fn_compute_zakat_due_minor must be non-null.'
            USING ERRCODE = 'null_value_not_allowed';
    END IF;

    IF p_lunar_bps NOT IN (0, 250, 500, 750, 1000, 2000) THEN
        RAISE EXCEPTION 'INVALID_ZAKAT_RATE_BPS: % is not a canonical Sharia Zakat rate.', p_lunar_bps
            USING ERRCODE = 'invalid_parameter_value';
    END IF;

    IF p_fiscal_days <= 0 OR p_lunar_days <= 0 THEN
        RAISE EXCEPTION 'INVALID_ZAKAT_YEAR_DAYS: fiscal_days (%) and lunar_days (%) must be > 0.', p_fiscal_days, p_lunar_days
            USING ERRCODE = 'invalid_parameter_value';
    END IF;

    IF p_nisab_threshold_minor < 0 THEN
        RAISE EXCEPTION 'INVALID_NISAB_THRESHOLD: % cannot be negative.', p_nisab_threshold_minor
            USING ERRCODE = 'invalid_parameter_value';
    END IF;

    IF p_rounding_mode NOT IN ('CEIL_AHABBU_LIL_FUQARA', 'AAOIFI_25775_CONVENTION', 'HALF_UP_STANDARD') THEN
        RAISE EXCEPTION 'INVALID_ZAKAT_ROUNDING_MODE: %', p_rounding_mode
            USING ERRCODE = 'invalid_parameter_value';
    END IF;

    IF p_lunar_bps = 0 OR p_base_minor <= 0 OR p_base_minor < p_nisab_threshold_minor THEN
        RETURN 0;
    END IF;

    IF p_is_solar_year AND p_hawl_required THEN
        IF p_rounding_mode = 'AAOIFI_25775_CONVENTION' THEN
            IF p_lunar_bps <> 250 THEN
                RAISE EXCEPTION 'AAOIFI_25775_RATE_MISMATCH: AAOIFI_25775_CONVENTION applies strictly to 250 bps hawl Zakat (got % bps).',
                    p_lunar_bps USING ERRCODE = 'invalid_parameter_value';
            END IF;
            v_exact_due := (p_base_minor::NUMERIC(38,12)) * 0.025775::NUMERIC(38,12);
        ELSE
            v_exact_due := (p_base_minor::NUMERIC(38,12))
                         * (p_lunar_bps::NUMERIC(38,12) / 10000::NUMERIC(38,12))
                         * (p_fiscal_days::NUMERIC(38,12) / p_lunar_days::NUMERIC(38,12));
        END IF;
    ELSE
        v_exact_due := (p_base_minor::NUMERIC(38,12)) * (p_lunar_bps::NUMERIC(38,12) / 10000::NUMERIC(38,12));
    END IF;

    IF p_rounding_mode = 'CEIL_AHABBU_LIL_FUQARA' THEN
        RETURN pg_catalog.ceil(v_exact_due)::BIGINT;
    ELSE
        RETURN pg_catalog.round(v_exact_due, 0)::BIGINT;
    END IF;
END;
$$;

-- ============================================================================
-- SECTION 3 (PART C): SHARIA TRIPLE-ENTRY JURISTIC STATE MACHINE
--                     (`ref_data` T0 + `accounting` T1 + `trade_asset` T3.3)
-- ============================================================================

-- 3.1 `ref_data.juristic_posting_templates` (T0 — Zero T1->T3 FK!)
CREATE TABLE IF NOT EXISTS ref_data.juristic_posting_templates (
    template_code        TEXT PRIMARY KEY CHECK (template_code ~ '^[A-Z0-9_]+$'),
    required_dr_gl_codes TEXT[] NOT NULL CHECK (cardinality(required_dr_gl_codes) >= 1),
    required_cr_gl_codes TEXT[] NOT NULL CHECK (cardinality(required_cr_gl_codes) >= 1),
    description          TEXT NOT NULL
);

COMMENT ON TABLE ref_data.juristic_posting_templates IS
    'قوالب الربط المحاسبي للقيد الشرعي الثلاثي (T0 ref_data): تحدّد أطراف المدين والدائن المطلوبة لكل حدث حكمي، مما يربط accounting بـ trade_asset دون أي مفتاح أجنبي صاعد يكسر الـ DAG.';

INSERT INTO ref_data.juristic_posting_templates (template_code, required_dr_gl_codes, required_cr_gl_codes, description) VALUES
    ('FAS28_RECOGNIZE_INVENTORY',             ARRAY['141100']::TEXT[], ARRAY['101100']::TEXT[], 'Bank acquires Murabaha inventory via verified Qabdh (DR 141100 / CR Cash or Payable)'),
    ('FAS28_DERECOGNIZE_INV_BOOK_RECEIVABLE', ARRAY['121100']::TEXT[], ARRAY['141100']::TEXT[], 'Murabaha Akad concluded post-Qabdh: derecognize inventory 141100 and book receivable 121100'),
    ('FAS28_COLLECT_HAMISH_JIDDIYYAH',        ARRAY['101100']::TEXT[], ARRAY['214100']::TEXT[], 'Collect Hamish Jiddiyyah Amanah escrow deposit (CR 214100)'),
    ('FAS28_APPLY_HAMISH_TO_PRICE',           ARRAY['214100']::TEXT[], ARRAY['121100']::TEXT[], 'Apply Hamish Jiddiyyah to Murabaha price post-Akad (DR 214100)'),
    ('FAS32_RECOGNIZE_IMBT_CORPUS',           ARRAY['132100']::TEXT[], ARRAY['101100']::TEXT[], 'Bank acquires IMBT asset corpus (DR 132100)'),
    ('FAS32_IMBT_DERECOGNIZE_CORPUS',         ARRAY['132200']::TEXT[], ARRAY['132100']::TEXT[], 'IMBT title transferred via separate Hibah/Bay deed (CR 132100)'),
    ('FAS7_RECOGNIZE_SALAM_INVENTORY',        ARRAY['127200']::TEXT[], ARRAY['127100']::TEXT[], 'Salam commodity delivered and received into inventory (DR 127200 / CR 127100)'),
    ('OBS_WADIAH_AMANAH_CUSTODY',             ARRAY['916100']::TEXT[], ARRAY['926100']::TEXT[], 'Pure Wadiah Yad Amanah custody off-balance memo (DR 916100 / CR 926100)')
ON CONFLICT (template_code) DO UPDATE SET
    required_dr_gl_codes = EXCLUDED.required_dr_gl_codes,
    required_cr_gl_codes = EXCLUDED.required_cr_gl_codes,
    description = EXCLUDED.description;

-- 3.2 `ref_data.juristic_state_definitions` (Al-Wad' al-Hukmi Catalog — Tracks A, B & C!)
CREATE TABLE IF NOT EXISTS ref_data.juristic_state_definitions (
    state_code               TEXT PRIMARY KEY CHECK (state_code ~ '^[A-Z0-9_]+$'),
    substance_kind           TEXT NOT NULL CHECK (substance_kind IN ('MONETARY_UNIT', 'PHYSICAL_ASSET_UNIT')),
    legal_owner_role         TEXT NOT NULL CHECK (legal_owner_role IN ('CUSTOMER', 'SUPPLIER', 'BANK', 'CHARITY_TRUST', 'SPLIT_LESSOR_CORPUS_LESSEE_USE')),
    dhaman_risk_bearer       TEXT NOT NULL CHECK (dhaman_risk_bearer IN ('CUSTOMER', 'SUPPLIER', 'BANK', 'CHARITY_TRUST', 'SPLIT_LESSOR_CORPUS_LESSEE_USE')),
    bank_custodial_hand      TEXT NOT NULL CHECK (bank_custodial_hand IN ('NONE', 'YAD_MILKIYYAH', 'YAD_AMANAH', 'YAD_DHAMAN')),
    customer_custodial_hand  TEXT NOT NULL CHECK (customer_custodial_hand IN ('NONE', 'YAD_MILKIYYAH', 'YAD_AMANAH', 'YAD_DHAMAN')),
    aaoifi_bs_classification TEXT NOT NULL,
    requires_qabdh_proof     BOOLEAN NOT NULL DEFAULT FALSE,
    is_initial_entry_state   BOOLEAN NOT NULL DEFAULT FALSE,
    is_terminal_state        BOOLEAN NOT NULL DEFAULT FALSE
);

COMMENT ON TABLE ref_data.juristic_state_definitions IS
    'دليل الأطوار الحكمية للوضع الماهي والحكمي (Al-Wad'' al-Hukmi): يحدّد المالك والضامن وصفة اليد (أمانة/ضمان/ملكية) عبر المسارات الثلاثة (النقد، الأعيان، والشراكات/السلم)، مع تمييز حالات البداية لمنع القفز فوق القبض.';

INSERT INTO ref_data.juristic_state_definitions (
    state_code, substance_kind, legal_owner_role, dhaman_risk_bearer,
    bank_custodial_hand, customer_custodial_hand, aaoifi_bs_classification,
    requires_qabdh_proof, is_initial_entry_state, is_terminal_state
) VALUES
    ('CASH_CUSTOMER_OWNED',           'MONETARY_UNIT',       'CUSTOMER',                       'CUSTOMER',                       'NONE',          'YAD_MILKIYYAH', 'OFF_BANK_BOOKS',             FALSE, TRUE,  FALSE),
    ('WADIAH_YAD_AMANAH',             'MONETARY_UNIT',       'CUSTOMER',                       'CUSTOMER',                       'YAD_AMANAH',    'NONE',          'OBS_CUSTODY_916100',         FALSE, FALSE, FALSE),
    ('WADIAH_DHAMANAH_QARD',          'MONETARY_UNIT',       'BANK',                           'BANK',                           'YAD_DHAMAN',    'NONE',          'LIABILITY_QARD_211100',      FALSE, FALSE, FALSE),
    ('HAMISH_JIDDIYYAH_AMANAH',       'MONETARY_UNIT',       'CUSTOMER',                       'CUSTOMER',                       'YAD_AMANAH',    'NONE',          'LIABILITY_AMANAH_214100',    FALSE, FALSE, FALSE),
    ('DOWN_PAYMENT_THAMAN',           'MONETARY_UNIT',       'BANK',                           'BANK',                           'YAD_MILKIYYAH', 'NONE',          'APPLIED_TO_PRICE',           FALSE, FALSE, TRUE),
    ('ACTUAL_LOSS_TAWIDH',            'MONETARY_UNIT',       'BANK',                           'BANK',                           'YAD_MILKIYYAH', 'NONE',          'LOSS_OFFSET_VERIFIED',       FALSE, FALSE, TRUE),
    ('REFUND_TO_CUSTOMER',            'MONETARY_UNIT',       'CUSTOMER',                       'BANK',                           'YAD_DHAMAN',    'NONE',          'REFUND_PAYABLE',             FALSE, FALSE, TRUE),
    ('CHARITY_FUND_TAZIR',            'MONETARY_UNIT',       'CHARITY_TRUST',                  'BANK',                           'YAD_AMANAH',    'NONE',          'DANA_KEBAJIKAN_262100',      FALSE, FALSE, FALSE),
    ('SUPPLIER_INVENTORY',            'PHYSICAL_ASSET_UNIT', 'SUPPLIER',                       'SUPPLIER',                       'NONE',          'NONE',          'OFF_BANK_BOOKS',             FALSE, TRUE,  FALSE),
    ('BANK_QABDH_INVENTORY',          'PHYSICAL_ASSET_UNIT', 'BANK',                           'BANK',                           'YAD_DHAMAN',    'NONE',          'ASSET_INVENTORY_141100',     TRUE,  FALSE, FALSE),
    ('MURABAHA_SOLD_ASSET',           'PHYSICAL_ASSET_UNIT', 'CUSTOMER',                       'CUSTOMER',                       'NONE',          'YAD_DHAMAN',    'RECEIVABLE_DAYN_121100',     FALSE, FALSE, FALSE),
    ('IJARAH_LEASED_ASSET',           'PHYSICAL_ASSET_UNIT', 'SPLIT_LESSOR_CORPUS_LESSEE_USE', 'SPLIT_LESSOR_CORPUS_LESSEE_USE', 'YAD_MILKIYYAH', 'YAD_AMANAH',    'ASSET_IJARAH_CORPUS_132100', TRUE,  FALSE, FALSE),
    ('IMBT_TRANSFERRED_TITLE',        'PHYSICAL_ASSET_UNIT', 'CUSTOMER',                       'CUSTOMER',                       'NONE',          'YAD_MILKIYYAH', 'DERECOGNIZED_IMBT',          FALSE, FALSE, TRUE),
    ('THIRD_PARTY_DISPOSAL',          'PHYSICAL_ASSET_UNIT', 'SUPPLIER',                       'SUPPLIER',                       'NONE',          'NONE',          'DISPOSED_LOSS_OR_GAIN',      FALSE, FALSE, TRUE),
    ('BANK_CAPITAL_ORIGIN',           'MONETARY_UNIT',       'BANK',                           'BANK',                           'YAD_MILKIYYAH', 'NONE',          'CASH_ORIGIN_101100',         FALSE, TRUE,  FALSE),
    ('MUDHARABAH_AMANAH_CAPITAL',     'MONETARY_UNIT',       'BANK',                           'BANK',                           'YAD_MILKIYYAH', 'YAD_AMANAH',    'ASSET_MUDHARABAH_AMANAH',    FALSE, FALSE, FALSE),
    ('MUDHARABAH_BREACH_DHAMAN_DEBT', 'MONETARY_UNIT',       'BANK',                           'CUSTOMER',                       'NONE',          'YAD_DHAMAN',    'RECEIVABLE_PROVEN_BREACH',   FALSE, FALSE, FALSE),
    ('SALAM_COMMODITY_DHIMMAH',       'PHYSICAL_ASSET_UNIT', 'BANK',                           'SUPPLIER',                       'NONE',          'YAD_DHAMAN',    'RECEIVABLE_SALAM_127100',    FALSE, FALSE, FALSE)
ON CONFLICT (state_code) DO NOTHING;

-- 3.3 `ref_data.juristic_state_transitions` (Strict FSM + Compensating Reversal Edges!)
CREATE TABLE IF NOT EXISTS ref_data.juristic_state_transitions (
    from_state_code               TEXT NOT NULL REFERENCES ref_data.juristic_state_definitions(state_code) ON DELETE RESTRICT,
    to_state_code                 TEXT NOT NULL REFERENCES ref_data.juristic_state_definitions(state_code) ON DELETE RESTRICT,
    transition_event_code         TEXT NOT NULL CHECK (transition_event_code ~ '^[A-Z0-9_]+$'),
    required_evidence_jsonpath    TEXT NOT NULL,
    gl_posting_template_code      TEXT REFERENCES ref_data.juristic_posting_templates(template_code) ON DELETE RESTRICT,
    requires_gl_triple_entry_gate BOOLEAN NOT NULL DEFAULT FALSE,
    is_compensating_reversal      BOOLEAN NOT NULL DEFAULT FALSE,
    PRIMARY KEY (from_state_code, to_state_code, transition_event_code),
    CONSTRAINT chk_transition_no_noop CHECK (from_state_code <> to_state_code),
    CONSTRAINT chk_triple_entry_needs_tpl CHECK (
        requires_gl_triple_entry_gate = FALSE OR gl_posting_template_code IS NOT NULL
    )
);

COMMENT ON TABLE ref_data.juristic_state_transitions IS
    'جدول الانتقالات الحتمية المسموح بها بين الأطوار الحكمية: يفرض strict jsonpath للأدلة المطلوبة، ويربط الانتقالات الجوهرية بقوالب القيد الشرعي الثلاثي وحركات العكس المتكافئة (is_compensating_reversal).';

CREATE OR REPLACE FUNCTION ref_data.fn_validate_transition_jsonpath()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ref_data, pg_catalog
AS $$
DECLARE
    v_compiled jsonpath;
BEGIN
    IF NEW.required_evidence_jsonpath !~ '^\s*strict\s+' THEN
        RAISE EXCEPTION 'LAX_JSONPATH_FORBIDDEN: transition % must begin with "strict ".', NEW.transition_event_code;
    END IF;
    v_compiled := NEW.required_evidence_jsonpath::jsonpath;
    PERFORM pg_catalog.jsonb_path_exists('{}'::jsonb, v_compiled);
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_juristic_trans_validate ON ref_data.juristic_state_transitions;
CREATE TRIGGER trg_juristic_trans_validate
    BEFORE INSERT OR UPDATE ON ref_data.juristic_state_transitions
    FOR EACH ROW EXECUTE FUNCTION ref_data.fn_validate_transition_jsonpath();

INSERT INTO ref_data.juristic_state_transitions (
    from_state_code, to_state_code, transition_event_code, required_evidence_jsonpath,
    gl_posting_template_code, requires_gl_triple_entry_gate, is_compensating_reversal
) VALUES
    ('SUPPLIER_INVENTORY',   'BANK_QABDH_INVENTORY',  'EXECUTE_BANK_QABDH',
        'strict $ ? (@.qabdh_type.type() == "string" && (@.qabdh_type == "HAQIQI" || (@.takhliyyah == true && @.tamkin == true && @.dhaman_transferred == true)))',
        'FAS28_RECOGNIZE_INVENTORY', TRUE, FALSE),
    ('BANK_QABDH_INVENTORY', 'SUPPLIER_INVENTORY',    'REVERSE_BANK_QABDH',
        'strict $ ? (@.reversal_reason.type() == "string" && @.reversal_reason != "")',
        'FAS28_RECOGNIZE_INVENTORY', TRUE, TRUE),
    ('BANK_QABDH_INVENTORY', 'MURABAHA_SOLD_ASSET',   'CONCLUDE_MURABAHA_AQAD',
        'strict $ ? (@.bank_qabdh_epoch_ms.type() == "number" && @.murabaha_signed_epoch_ms.type() == "number" && @.bank_qabdh_epoch_ms < @.murabaha_signed_epoch_ms && @.cost_and_margin_disclosed == true)',
        'FAS28_DERECOGNIZE_INV_BOOK_RECEIVABLE', TRUE, FALSE),
    ('SUPPLIER_INVENTORY',   'IJARAH_LEASED_ASSET',   'ACQUIRE_AND_LEASE_IMBT',
        'strict $ ? (@.ownership_title_verified == true && @.dhaman_retained_by_bank == true)',
        'FAS32_RECOGNIZE_IMBT_CORPUS', TRUE, FALSE),
    ('IJARAH_LEASED_ASSET',  'IMBT_TRANSFERRED_TITLE','EXECUTE_SEPARATE_IMBT_TRANSFER',
        'strict $ ? (@.transfer_mode.type() == "string" && (@.transfer_mode == "HIBAH" || @.transfer_mode == "SEPARATE_BAY") && @.transfer_doc_id.type() == "string" && @.ijarah_contract_id.type() == "string" && @.transfer_doc_id != "" && @.transfer_doc_id != @.ijarah_contract_id)',
        'FAS32_IMBT_DERECOGNIZE_CORPUS', TRUE, FALSE),
    ('CASH_CUSTOMER_OWNED',     'HAMISH_JIDDIYYAH_AMANAH', 'COLLECT_HAMISH_JIDDIYYAH',
        'strict $ ? (@.wad_signed == true && @.is_pre_contract == true)',
        'FAS28_COLLECT_HAMISH_JIDDIYYAH', TRUE, FALSE),
    ('HAMISH_JIDDIYYAH_AMANAH', 'DOWN_PAYMENT_THAMAN',     'APPLY_HAMISH_TO_THAMAN',
        'strict $ ? (@.akad_concluded == true && @.customer_consented == true)',
        'FAS28_APPLY_HAMISH_TO_PRICE', TRUE, FALSE),
    ('CASH_CUSTOMER_OWNED',     'WADIAH_YAD_AMANAH',       'ACCEPT_PURE_WADIAH_CUSTODY',
        'strict $ ? (@.utilization_authorized == false)',
        'OBS_WADIAH_AMANAH_CUSTODY', TRUE, FALSE),
    ('BANK_CAPITAL_ORIGIN',       'MUDHARABAH_AMANAH_CAPITAL',     'DISBURSE_MUDHARABAH_CAPITAL',
        'strict $ ? (@.nisbah_agreed == true && @.capital_guaranteed_clause == false)',
        NULL, FALSE, FALSE),
    ('MUDHARABAH_AMANAH_CAPITAL', 'MUDHARABAH_BREACH_DHAMAN_DEBT', 'INQILAB_YAD_PROVEN_BREACH',
        'strict $ ? (@.breach_kind.type() == "string" && (@.breach_kind == "TAADDI" || @.breach_kind == "TAQSIR" || @.breach_kind == "MANDATE_BREACH") && @.normal_market_loss == false && @.breach_proof_doc_id.type() == "string" && @.breach_proof_doc_id != "")',
        NULL, FALSE, FALSE),
    ('SALAM_COMMODITY_DHIMMAH',   'BANK_QABDH_INVENTORY',          'RECEIVE_SALAM_DELIVERY_QABDH',
        'strict $ ? (@.delivery_spec_verified == true && @.qabdh_type == "HAQIQI")',
        'FAS7_RECOGNIZE_SALAM_INVENTORY', TRUE, FALSE)
ON CONFLICT DO NOTHING;

-- 3.4 Patch `accounting` (T1 — ZERO upward FKs! Flag ALL 11 verified 003 COA accounts!)
ALTER TABLE accounting.gl_accounts
    ADD COLUMN IF NOT EXISTS requires_juristic_triple_entry BOOLEAN NOT NULL DEFAULT FALSE;

UPDATE accounting.gl_accounts
SET requires_juristic_triple_entry = TRUE
WHERE gl_code IN (
    '141100', '141200', '141300', '141400',
    '131100', '132100', '127200',
    '214100', '214200',
    '916100', '926100'
);

ALTER TABLE accounting.gl_journal_batches
    ADD COLUMN IF NOT EXISTS gl_posting_template_code TEXT REFERENCES ref_data.juristic_posting_templates(template_code) ON DELETE RESTRICT;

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
    OR NEW.created_at        <> OLD.created_at
    OR NEW.gl_posting_template_code IS DISTINCT FROM OLD.gl_posting_template_code THEN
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

-- Extension Delta IFRS-16 IMBT safeguard (Round 2 [CRITICAL-04])
CREATE OR REPLACE FUNCTION accounting.fn_assert_valid_extension_delta_triple_entry(p_batch_id BIGINT)
RETURNS VOID
LANGUAGE plpgsql
SET search_path = accounting, pg_catalog
AS $$
DECLARE
    v_bad_code TEXT;
BEGIN
    SELECT a.gl_code INTO v_bad_code
    FROM accounting.gl_journal_lines l
    JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
    WHERE l.batch_id = p_batch_id
      AND a.requires_juristic_triple_entry = TRUE
      AND a.delta_capable = FALSE
    LIMIT 1;

    IF FOUND THEN
        RAISE EXCEPTION 'DELTA_LEDGER_TRIPLE_ENTRY_FORBIDDEN: non-delta juristic account % cannot post on EXTENSION_DELTA batch %.',
            v_bad_code, p_batch_id;
    END IF;

    SELECT a.gl_code INTO v_bad_code
    FROM accounting.gl_journal_lines l
    JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
    WHERE l.batch_id = p_batch_id
      AND a.gl_code NOT IN ('132100', '131300', '132200', '513200', '613200')
    LIMIT 1;

    IF FOUND THEN
        RAISE EXCEPTION 'INVALID_IMBT_IFRS16_DELTA_PAIR: EXTENSION_DELTA batch % mixes 132100 with unauthorized account %.',
            p_batch_id, v_bad_code;
    END IF;
END;
$$;

-- Prevent orphan `status = 'REVERSED'` without a paired POSTED reversing batch (Round 2 [CRITICAL-03])
CREATE OR REPLACE FUNCTION accounting.fn_assert_reversed_batch_has_reversal()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, pg_catalog
AS $$
BEGIN
    IF NEW.status = 'REVERSED' THEN
        IF NOT EXISTS (
            SELECT 1
            FROM accounting.gl_journal_batches rb
            WHERE rb.reverses_batch_id = NEW.batch_id
              AND rb.status IN ('POSTED', 'REVERSED')
        ) THEN
            RAISE EXCEPTION 'ORPHAN_BATCH_REVERSAL_FORBIDDEN: batch_id=% transitioned to REVERSED without a POSTED reversing batch.',
                NEW.batch_id;
        END IF;
    END IF;
    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_assert_reversed_batch_paired ON accounting.gl_journal_batches;
CREATE CONSTRAINT TRIGGER trg_assert_reversed_batch_paired
    AFTER UPDATE OF status ON accounting.gl_journal_batches
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW WHEN (OLD.status = 'POSTED' AND NEW.status = 'REVERSED')
    EXECUTE FUNCTION accounting.fn_assert_reversed_batch_has_reversal();

-- 3.5 `trade_asset.tracked_economic_units` (Al-Wad' al-Mahi — Strict BIGINT, Office RLS & Nonce Lock!)
CREATE TABLE IF NOT EXISTS trade_asset.tracked_economic_units (
    unit_id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    jurisdiction_code    TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    office_code          TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path        extensions.ltree NOT NULL,
    substance_kind       TEXT NOT NULL CHECK (substance_kind IN ('MONETARY_UNIT', 'PHYSICAL_ASSET_UNIT')),
    asset_class_code     TEXT NOT NULL REFERENCES ref_data.sharia_asset_classifications(asset_class_code) ON DELETE RESTRICT,
    currency_code        TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    nominal_amount_minor BIGINT NOT NULL CHECK (nominal_amount_minor > 0),
    physical_identifier  TEXT,
    current_state_code   TEXT NOT NULL REFERENCES ref_data.juristic_state_definitions(state_code) ON DELETE RESTRICT,
    application_id       UUID REFERENCES origination.financing_applications(application_id) ON DELETE RESTRICT,
    lot_id               UUID REFERENCES trade_asset.asset_inventory_lots(lot_id) ON DELETE RESTRICT,
    last_event_seq       BIGINT NOT NULL DEFAULT 0 CHECK (last_event_seq >= 0),
    last_event_hash      CHAR(64),
    created_at           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE trade_asset.tracked_economic_units IS
    'الوحدات الاقتصادية المتتبَّعة (الوضع الماهي الثابت BIGINT): تمنع بدء الكيان في حالة قبض جاهزة (Genesis Teleportation) وتمنع تعديل حالتها الحكمية مباشرةً إلا عبر سجل الأحداث الإلحاقي juristic_lifecycle_events.';

CREATE INDEX IF NOT EXISTS idx_tracked_units_office_gist ON trade_asset.tracked_economic_units USING GIST (home_org_path);
CREATE INDEX IF NOT EXISTS idx_tracked_units_state ON trade_asset.tracked_economic_units (office_code, current_state_code);

CREATE OR REPLACE FUNCTION trade_asset.fn_guard_tracked_economic_unit()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = trade_asset, ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_jur      TEXT;
    v_is_init  BOOLEAN;
    v_sub_kind TEXT;
BEGIN
    SELECT org_path, jurisdiction_code INTO NEW.home_org_path, v_jur
    FROM ref_data.offices WHERE office_code = NEW.office_code;
    IF NOT FOUND OR v_jur <> NEW.jurisdiction_code THEN
        RAISE EXCEPTION 'UNIT_OFFICE_JURISDICTION_MISMATCH: % / %', NEW.office_code, NEW.jurisdiction_code;
    END IF;

    SELECT is_initial_entry_state, substance_kind INTO v_is_init, v_sub_kind
    FROM ref_data.juristic_state_definitions
    WHERE state_code = NEW.current_state_code;

    IF v_sub_kind <> NEW.substance_kind THEN
        RAISE EXCEPTION 'UNIT_SUBSTANCE_STATE_MISMATCH: unit substance % <> state % substance %.',
            NEW.substance_kind, NEW.current_state_code, v_sub_kind;
    END IF;

    IF TG_OP = 'INSERT' THEN
        IF NOT v_is_init OR NEW.last_event_seq <> 0 OR NEW.last_event_hash IS NOT NULL THEN
            RAISE EXCEPTION 'GENESIS_STATE_TELEPORT_FORBIDDEN: new unit must start in an initial entry state with seq=0 and null hash (got state=%, seq=%).',
                NEW.current_state_code, NEW.last_event_seq;
        END IF;
    ELSIF TG_OP = 'UPDATE' THEN
        IF NEW.substance_kind <> OLD.substance_kind
           OR NEW.asset_class_code <> OLD.asset_class_code
           OR NEW.currency_code <> OLD.currency_code
           OR NEW.nominal_amount_minor <> OLD.nominal_amount_minor THEN
            RAISE EXCEPTION 'UNIT_SUBSTANCE_IMMUTABLE: substantive identity (al-wad al-mahi) of unit % cannot be altered.', OLD.unit_id;
        END IF;

        IF (NEW.current_state_code <> OLD.current_state_code
            OR NEW.last_event_seq <> OLD.last_event_seq
            OR NEW.last_event_hash IS DISTINCT FROM OLD.last_event_hash)
           AND COALESCE(pg_catalog.current_setting('bss.juristic_fsm_hop', true), '') <> OLD.unit_id::TEXT THEN
            RAISE EXCEPTION 'DIRECT_JURISTIC_STATE_MUTATION_FORBIDDEN: state/seq/hash on unit % can only advance via trade_asset.juristic_lifecycle_events.', OLD.unit_id;
        END IF;
        NEW.updated_at := clock_timestamp();
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_tracked_units_guard ON trade_asset.tracked_economic_units;
CREATE TRIGGER trg_tracked_units_guard
    BEFORE INSERT OR UPDATE ON trade_asset.tracked_economic_units
    FOR EACH ROW EXECUTE FUNCTION trade_asset.fn_guard_tracked_economic_unit();

DROP TRIGGER IF EXISTS trg_tracked_units_no_del ON trade_asset.tracked_economic_units;
CREATE TRIGGER trg_tracked_units_no_del
    BEFORE DELETE ON trade_asset.tracked_economic_units
    FOR EACH ROW EXECUTE FUNCTION trade_asset.fn_block_audit_erasure();

-- 3.6 `trade_asset.juristic_lifecycle_events` (Strictly Append-Only SHA-256 Chain + Triple-Entry Gate!)
CREATE TABLE IF NOT EXISTS trade_asset.juristic_lifecycle_events (
    event_id                BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    unit_id                 UUID NOT NULL REFERENCES trade_asset.tracked_economic_units(unit_id) ON DELETE RESTRICT,
    event_seq               BIGINT NOT NULL CHECK (event_seq >= 1),
    from_state_code         TEXT NOT NULL REFERENCES ref_data.juristic_state_definitions(state_code) ON DELETE RESTRICT,
    to_state_code           TEXT NOT NULL REFERENCES ref_data.juristic_state_definitions(state_code) ON DELETE RESTRICT,
    transition_event_code   TEXT NOT NULL,
    legal_instrument_doc_id UUID NOT NULL REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    currency_code           TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    posting_amount_minor    BIGINT NOT NULL CHECK (posting_amount_minor > 0),
    gl_journal_batch_id     BIGINT REFERENCES accounting.gl_journal_batches(batch_id) ON DELETE RESTRICT,
    reverses_event_id       BIGINT UNIQUE REFERENCES trade_asset.juristic_lifecycle_events(event_id) ON DELETE RESTRICT,
    prev_event_hash         CHAR(64) NOT NULL,
    event_hash              CHAR(64) NOT NULL,
    evidence_payload        JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_by_staff_id     UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    event_timestamp         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (unit_id, event_seq),
    CONSTRAINT fk_juristic_valid_transition FOREIGN KEY (from_state_code, to_state_code, transition_event_code)
        REFERENCES ref_data.juristic_state_transitions (from_state_code, to_state_code, transition_event_code) ON DELETE RESTRICT,
    CONSTRAINT chk_juristic_evidence_obj CHECK (pg_catalog.jsonb_typeof(evidence_payload) = 'object')
);

COMMENT ON TABLE trade_asset.juristic_lifecycle_events IS
    'سجل القيد الشرعي الثلاثي الإلحاقي غير القابل للتعديل (Sharia Triple-Entry Ledger): يربط كل تحوّل في الملكية واليد الشرعية بمستند رسمي وبقيد دفتر الأستاذ المحاسبي وبسلسلة تجزئة SHA-256 مترابطة.';

CREATE UNIQUE INDEX IF NOT EXISTS uq_juristic_event_batch_unit
    ON trade_asset.juristic_lifecycle_events (gl_journal_batch_id, unit_id)
    WHERE gl_journal_batch_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_juristic_events_batch
    ON trade_asset.juristic_lifecycle_events (gl_journal_batch_id)
    WHERE gl_journal_batch_id IS NOT NULL;

DROP TRIGGER IF EXISTS trg_juristic_events_ao ON trade_asset.juristic_lifecycle_events;
CREATE TRIGGER trg_juristic_events_ao
    BEFORE UPDATE OR DELETE ON trade_asset.juristic_lifecycle_events
    FOR EACH ROW EXECUTE FUNCTION trade_asset.fn_block_audit_erasure();

CREATE OR REPLACE FUNCTION trade_asset.fn_enforce_juristic_state_gate()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = trade_asset, ref_data, pg_catalog
AS $$
DECLARE
    v_unit  trade_asset.tracked_economic_units%ROWTYPE;
    v_trans ref_data.juristic_state_transitions%ROWTYPE;
    v_prev  CHAR(64);
    v_seq   BIGINT;
    v_hash  CHAR(64);
BEGIN
    SELECT * INTO v_unit
    FROM trade_asset.tracked_economic_units
    WHERE unit_id = NEW.unit_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'TRACKED_UNIT_NOT_FOUND: %', NEW.unit_id;
    END IF;

    IF v_unit.current_state_code <> NEW.from_state_code THEN
        RAISE EXCEPTION 'SHARIA_STATE_MACHINE_VIOLATION: unit % is in %, cannot transition from %.',
            NEW.unit_id, v_unit.current_state_code, NEW.from_state_code;
    END IF;

    IF NEW.currency_code <> v_unit.currency_code THEN
        RAISE EXCEPTION 'JURISTIC_EVENT_CURRENCY_MISMATCH: event % <> unit %.', NEW.currency_code, v_unit.currency_code;
    END IF;

    SELECT * INTO v_trans
    FROM ref_data.juristic_state_transitions
    WHERE from_state_code = NEW.from_state_code
      AND to_state_code = NEW.to_state_code
      AND transition_event_code = NEW.transition_event_code;

    IF NOT pg_catalog.jsonb_path_exists(NEW.evidence_payload, v_trans.required_evidence_jsonpath::jsonpath) THEN
        RAISE EXCEPTION 'SHARIA_EVIDENCE_GATE_FAILED: transition % -> % (%) failed required strict jsonpath.',
            NEW.from_state_code, NEW.to_state_code, NEW.transition_event_code;
    END IF;

    IF v_trans.requires_gl_triple_entry_gate AND NEW.gl_journal_batch_id IS NULL THEN
        RAISE EXCEPTION 'SHARIA_TRIPLE_ENTRY_BATCH_REQUIRED: transition % requires a linked gl_journal_batch_id.',
            NEW.transition_event_code;
    END IF;

    IF v_trans.is_compensating_reversal AND NEW.reverses_event_id IS NULL THEN
        RAISE EXCEPTION 'JURISTIC_REVERSAL_EVENT_REF_REQUIRED: compensating reversal % must reference reverses_event_id.',
            NEW.transition_event_code;
    END IF;

    v_seq  := v_unit.last_event_seq + 1;
    v_prev := COALESCE(v_unit.last_event_hash, repeat('0', 64));
    v_hash := pg_catalog.encode(
        pg_catalog.sha256(
            pg_catalog.convert_to(
                v_prev || '|' || NEW.unit_id::TEXT || '|' || v_seq::TEXT || '|' ||
                NEW.from_state_code || '|' || NEW.to_state_code || '|' || NEW.transition_event_code || '|' ||
                NEW.legal_instrument_doc_id::TEXT || '|' || NEW.currency_code || '|' ||
                NEW.posting_amount_minor::TEXT || '|' || COALESCE(NEW.gl_journal_batch_id::TEXT, 'NONE'),
                'UTF8'
            )
        ),
        'hex'
    );

    NEW.event_seq       := v_seq;
    NEW.prev_event_hash := v_prev;
    NEW.event_hash      := v_hash;

    PERFORM pg_catalog.set_config('bss.juristic_fsm_hop', NEW.unit_id::TEXT, true);
    UPDATE trade_asset.tracked_economic_units
    SET current_state_code = NEW.to_state_code,
        last_event_seq     = v_seq,
        last_event_hash    = v_hash,
        updated_at         = NEW.event_timestamp
    WHERE unit_id = NEW.unit_id;
    PERFORM pg_catalog.set_config('bss.juristic_fsm_hop', '', true);

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_enforce_juristic_state_gate ON trade_asset.juristic_lifecycle_events;
CREATE TRIGGER trg_enforce_juristic_state_gate
    BEFORE INSERT ON trade_asset.juristic_lifecycle_events
    FOR EACH ROW EXECUTE FUNCTION trade_asset.fn_enforce_juristic_state_gate();

-- 3.7 Bidirectional Deferred Sharia Triple-Entry Verifiers (Round 2 [CRITICAL-02,03,04]!)
CREATE OR REPLACE FUNCTION trade_asset.fn_verify_juristic_event_for_gl_batch(p_batch_id BIGINT)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = trade_asset, accounting, ref_data, pg_catalog
AS $$
DECLARE
    v_batch      RECORD;
    v_tpl        ref_data.juristic_posting_templates%ROWTYPE;
    v_exp_dr     TEXT[];
    v_exp_cr     TEXT[];
    v_actual_dr  TEXT[];
    v_actual_cr  TEXT[];
    v_event_cnt  INT;
    v_bad_events INT;
BEGIN
    IF pg_catalog.pg_trigger_depth() = 0 THEN
        RAISE EXCEPTION 'DIRECT_CALL_FORBIDDEN: fn_verify_juristic_event_for_gl_batch is trigger-only.'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    SELECT b.batch_id, b.status, b.ledger_code, b.gl_posting_template_code,
           b.reverses_batch_id, ldg.ledger_type
    INTO v_batch
    FROM accounting.gl_journal_batches b
    JOIN accounting.gl_ledgers ldg ON ldg.ledger_code = b.ledger_code
    WHERE b.batch_id = p_batch_id;

    IF NOT FOUND OR v_batch.ledger_type <> 'LEADING_BASE'
       OR v_batch.status NOT IN ('POSTED', 'REVERSED')
       OR v_batch.gl_posting_template_code IS NULL THEN
        RETURN FALSE;
    END IF;

    SELECT * INTO v_tpl
    FROM ref_data.juristic_posting_templates
    WHERE template_code = v_batch.gl_posting_template_code;
    IF NOT FOUND THEN RETURN FALSE; END IF;

    IF v_batch.reverses_batch_id IS NULL THEN
        v_exp_dr := v_tpl.required_dr_gl_codes;
        v_exp_cr := v_tpl.required_cr_gl_codes;
    ELSE
        v_exp_dr := v_tpl.required_cr_gl_codes;
        v_exp_cr := v_tpl.required_dr_gl_codes;
    END IF;

    SELECT COALESCE(array_agg(DISTINCT a.gl_code) FILTER (WHERE l.amount_minor > 0), '{}'::TEXT[]),
           COALESCE(array_agg(DISTINCT a.gl_code) FILTER (WHERE l.amount_minor < 0), '{}'::TEXT[])
    INTO v_actual_dr, v_actual_cr
    FROM accounting.gl_journal_lines l
    JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
    WHERE l.batch_id = p_batch_id;

    IF NOT (v_actual_dr @> v_exp_dr AND v_actual_cr @> v_exp_cr) THEN
        RETURN FALSE;
    END IF;

    -- Anti-piggybacking: ZERO lines on gated accounts outside exact expected template side!
    IF EXISTS (
        SELECT 1
        FROM accounting.gl_journal_lines l
        JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
        WHERE l.batch_id = p_batch_id
          AND a.requires_juristic_triple_entry = TRUE
          AND NOT (
              (l.amount_minor > 0 AND a.gl_code = ANY(v_exp_dr))
              OR (l.amount_minor < 0 AND a.gl_code = ANY(v_exp_cr))
          )
    ) THEN
        RETURN FALSE;
    END IF;

    SELECT COUNT(*),
           COUNT(*) FILTER (
               WHERE jst.requires_gl_triple_entry_gate IS DISTINCT FROM TRUE
                  OR jst.gl_posting_template_code IS DISTINCT FROM v_batch.gl_posting_template_code
                  OR jst.is_compensating_reversal IS DISTINCT FROM (v_batch.reverses_batch_id IS NOT NULL)
                  OR (v_batch.reverses_batch_id IS NOT NULL AND (
                      e.reverses_event_id IS NULL
                      OR NOT EXISTS (
                          SELECT 1
                          FROM trade_asset.juristic_lifecycle_events orig_e
                          JOIN accounting.gl_journal_batches orig_b ON orig_b.batch_id = orig_e.gl_journal_batch_id
                          WHERE orig_e.event_id = e.reverses_event_id
                            AND orig_e.gl_journal_batch_id = v_batch.reverses_batch_id
                            AND orig_b.status = 'REVERSED'
                            AND orig_e.unit_id = e.unit_id
                            AND orig_e.to_state_code = e.from_state_code
                            AND orig_e.from_state_code = e.to_state_code
                            AND orig_e.posting_amount_minor = e.posting_amount_minor
                      )
                  ))
           )
    INTO v_event_cnt, v_bad_events
    FROM trade_asset.juristic_lifecycle_events e
    JOIN ref_data.juristic_state_transitions jst
      ON jst.from_state_code = e.from_state_code
     AND jst.to_state_code = e.to_state_code
     AND jst.transition_event_code = e.transition_event_code
    WHERE e.gl_journal_batch_id = p_batch_id;

    IF v_event_cnt < 1 OR v_bad_events > 0 THEN
        RETURN FALSE;
    END IF;

    -- Exact per-(office_code, currency_code) amount conservation across every gated account in batch!
    IF EXISTS (
        WITH ev_by_scope AS (
            SELECT u.office_code, e.currency_code, SUM(e.posting_amount_minor)::BIGINT AS ev_minor
            FROM trade_asset.juristic_lifecycle_events e
            JOIN trade_asset.tracked_economic_units u ON u.unit_id = e.unit_id
            WHERE e.gl_journal_batch_id = p_batch_id
            GROUP BY u.office_code, e.currency_code
        ),
        gl_by_acc_scope AS (
            SELECT a.gl_code, l.office_code, l.currency_code, SUM(ABS(l.amount_minor))::BIGINT AS gl_minor
            FROM accounting.gl_journal_lines l
            JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
            WHERE l.batch_id = p_batch_id
              AND a.requires_juristic_triple_entry = TRUE
            GROUP BY a.gl_code, l.office_code, l.currency_code
        ),
        gated_accounts AS (
            SELECT DISTINCT gl_code FROM gl_by_acc_scope
        )
        SELECT 1
        FROM gated_accounts ga
        CROSS JOIN ev_by_scope ev
        FULL OUTER JOIN gl_by_acc_scope gl
          ON gl.gl_code = ga.gl_code
         AND gl.office_code = ev.office_code
         AND gl.currency_code = ev.currency_code
        WHERE COALESCE(gl.gl_minor, -1) <> COALESCE(ev.ev_minor, -2)
    ) THEN
        RETURN FALSE;
    END IF;

    RETURN TRUE;
END;
$$;

CREATE OR REPLACE FUNCTION accounting.fn_verify_gl_batch_for_juristic_event(p_batch_id BIGINT)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = accounting, trade_asset, ref_data, pg_catalog
AS $$
BEGIN
    IF pg_catalog.pg_trigger_depth() = 0 THEN
        RAISE EXCEPTION 'DIRECT_CALL_FORBIDDEN: fn_verify_gl_batch_for_juristic_event is trigger-only.'
            USING ERRCODE = 'insufficient_privilege';
    END IF;
    RETURN trade_asset.fn_verify_juristic_event_for_gl_batch(p_batch_id);
END;
$$;

CREATE OR REPLACE FUNCTION accounting.fn_trg_enforce_triple_entry_on_gl()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, trade_asset, pg_catalog
AS $$
DECLARE
    v_batch_id   BIGINT := NEW.batch_id;
    v_batch      RECORD;
    v_needs_gate BOOLEAN;
BEGIN
    SELECT b.batch_id, b.status, b.ledger_code, b.gl_posting_template_code,
           b.source_module, b.reverses_batch_id, ldg.ledger_type
    INTO v_batch
    FROM accounting.gl_journal_batches b
    JOIN accounting.gl_ledgers ldg ON ldg.ledger_code = b.ledger_code
    WHERE b.batch_id = v_batch_id;

    SELECT COALESCE(BOOL_OR(a.requires_juristic_triple_entry), FALSE)
    INTO v_needs_gate
    FROM accounting.gl_journal_lines l
    JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
    WHERE l.batch_id = v_batch_id;

    IF NOT v_needs_gate
       AND v_batch.gl_posting_template_code IS NULL
       AND v_batch.source_module NOT IN ('TRADE_ASSET', 'FINANCING_AKAD', 'IMBT_TRANSFER') THEN
        RETURN NULL;
    END IF;

    IF v_batch.ledger_type = 'EXTENSION_DELTA' THEN
        PERFORM accounting.fn_assert_valid_extension_delta_triple_entry(v_batch_id);
        RETURN NULL;
    END IF;

    IF v_batch.status = 'INAU' THEN
        IF v_batch.gl_posting_template_code IS NULL THEN
            RAISE EXCEPTION 'TRIPLE_ENTRY_TEMPLATE_REQUIRED: INAU batch % touching juristic-gated GL accounts must declare gl_posting_template_code.', v_batch_id;
        END IF;
        RETURN NULL;
    END IF;

    IF v_batch.status IN ('POSTED', 'REVERSED') THEN
        IF NOT trade_asset.fn_verify_juristic_event_for_gl_batch(v_batch_id) THEN
            RAISE EXCEPTION 'SHARIA_TRIPLE_ENTRY_VIOLATION: GL batch % (status=%) touches juristic-gated accounts without a matching, amount-conserved trade_asset.juristic_lifecycle_events record.',
                v_batch_id, v_batch.status;
        END IF;
    END IF;

    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_triple_entry_gl_batch ON accounting.gl_journal_batches;
CREATE CONSTRAINT TRIGGER trg_triple_entry_gl_batch
    AFTER INSERT OR UPDATE OF status ON accounting.gl_journal_batches
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_trg_enforce_triple_entry_on_gl();

DROP TRIGGER IF EXISTS trg_triple_entry_gl_line ON accounting.gl_journal_lines;
CREATE CONSTRAINT TRIGGER trg_triple_entry_gl_line
    AFTER INSERT ON accounting.gl_journal_lines
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_trg_enforce_triple_entry_on_gl();

CREATE OR REPLACE FUNCTION trade_asset.fn_trg_verify_gl_for_juristic_event()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = trade_asset, accounting, ref_data, pg_catalog
AS $$
DECLARE
    v_req BOOLEAN;
BEGIN
    SELECT requires_gl_triple_entry_gate INTO v_req
    FROM ref_data.juristic_state_transitions
    WHERE from_state_code = NEW.from_state_code
      AND to_state_code = NEW.to_state_code
      AND transition_event_code = NEW.transition_event_code;

    IF v_req THEN
        IF NEW.gl_journal_batch_id IS NULL
           OR NOT accounting.fn_verify_gl_batch_for_juristic_event(NEW.gl_journal_batch_id) THEN
            RAISE EXCEPTION 'SHARIA_TRIPLE_ENTRY_GL_MISMATCH: juristic event % (%) failed BASE_0L GL batch % parity/conservation verification.',
                NEW.event_id, NEW.transition_event_code, NEW.gl_journal_batch_id;
        END IF;
    END IF;
    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_triple_entry_event_verify_gl ON trade_asset.juristic_lifecycle_events;
CREATE CONSTRAINT TRIGGER trg_triple_entry_event_verify_gl
    AFTER INSERT ON trade_asset.juristic_lifecycle_events
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION trade_asset.fn_trg_verify_gl_for_juristic_event();

-- ============================================================================
-- SECTION 4 (PART D): FUNCTIONAL ROLES, 4-COUNTRY GEO CROSSWALK,
--                     SLICE 010 REFACTORING & SCHEMA #18 `market_intel`
-- ============================================================================

-- 4.1 Universal Functional Party Roles (`14` canonical roles + ID/MY/SA/BH mappings)
CREATE TABLE IF NOT EXISTS ref_data.functional_party_roles (
    role_code     TEXT PRIMARY KEY CHECK (role_code ~ '^[A-Z0-9_]+$'),
    role_category TEXT NOT NULL CHECK (role_category IN (
                      'REGULATORY_OVERSIGHT', 'SHARIA_GOVERNANCE', 'LEGAL_AND_NOTARIAL',
                      'VALUATION_AND_COLLATERAL', 'MARKET_INFRASTRUCTURE', 'DISTRIBUTION_CHANNEL', 'DISPUTE_AND_SOCIAL'
                  )),
    description   TEXT NOT NULL
);

COMMENT ON TABLE ref_data.functional_party_roles IS
    'الصفات الوظيفية العالمية للأطراف الخارجية (محايدة دولياً): تفصل الصفة الوظيفية (مثل LEGAL_NOTARY وINDEPENDENT_APPRAISER) عن المسمى القانوني المحلي في كل دولة (Notaris/PPAT وKJPP وMuwathiq وTaqeem).';

INSERT INTO ref_data.functional_party_roles (role_code, role_category, description) VALUES
    ('GOVERNMENT_REGULATOR',          'REGULATORY_OVERSIGHT',     'Prudential & central bank / capital market supervisory authority'),
    ('CENTRAL_SHARIA_AUTHORITY',      'SHARIA_GOVERNANCE',        'National/apex Sharia fatwa and standard-setting authority'),
    ('INSTITUTIONAL_SHARIA_BOARD',    'SHARIA_GOVERNANCE',        'Bank-level Sharia Supervisory Board (DPS / SC / SSB)'),
    ('SHARIA_AUDITOR',                'SHARIA_GOVERNANCE',        'Independent external or internal Sharia compliance auditor'),
    ('LEGAL_NOTARY',                  'LEGAL_AND_NOTARIAL',       'Licensed public notary and land-deed officer'),
    ('INDEPENDENT_APPRAISER',         'VALUATION_AND_COLLATERAL', 'Licensed independent real-estate and asset valuer'),
    ('COLLATERAL_REGISTRY',           'VALUATION_AND_COLLATERAL', 'Official land mortgage and movable-collateral registry'),
    ('COMMODITY_EXCHANGE_OPERATOR',   'MARKET_INFRASTRUCTURE',    'Sharia commodity exchange venue operator (BBJ/ICDX/BSAS)'),
    ('TAKAFUL_REGULATOR_AND_OPERATOR','MARKET_INFRASTRUCTURE',    'Licensed Takaful / cooperative Islamic insurance operator or regulator'),
    ('CREDIT_BUREAU',                 'MARKET_INFRASTRUCTURE',    'Official credit reference bureau (SLIK/CCRIS/SIMAH/BCRB)'),
    ('DISPUTE_RESOLUTION_BODY',       'DISPUTE_AND_SOCIAL',       'Sharia arbitration or financial ombudsman dispute body'),
    ('ZAKAT_AUTHORITY',               'DISPUTE_AND_SOCIAL',       'Statutory Zakat collection and distribution body'),
    ('CHANNEL_PARTNER',               'DISTRIBUTION_CHANNEL',     'Auto dealer, property developer, broker, or Sharia P2P channel partner'),
    ('COMMERCIAL_SUPPLIER',           'DISTRIBUTION_CHANNEL',     'Verified commercial vendor supplying Murabaha/Ijarah/Istishna assets')
ON CONFLICT (role_code) DO NOTHING;

CREATE TABLE IF NOT EXISTS ref_data.jurisdiction_party_role_mappings (
    role_code           TEXT NOT NULL REFERENCES ref_data.functional_party_roles(role_code) ON DELETE RESTRICT,
    country_iso2        TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    local_title         TEXT NOT NULL,
    licensing_authority TEXT NOT NULL,
    statutory_basis     TEXT NOT NULL,
    license_id_regex    TEXT,
    PRIMARY KEY (role_code, country_iso2, local_title)
);

COMMENT ON TABLE ref_data.jurisdiction_party_role_mappings IS
    'جدول ترجمة الصفات الوظيفية العالمية إلى المسميات والقوانين المحلية في إندونيسيا وماليزيا والسعودية والبحرين.';

INSERT INTO ref_data.jurisdiction_party_role_mappings (role_code, country_iso2, local_title, licensing_authority, statutory_basis) VALUES
    ('GOVERNMENT_REGULATOR',           'ID', 'OJK & Bank Indonesia (BI)',       'Republic of Indonesia', 'UU 21/2011 & UU 4/2023 (P2SK)'),
    ('GOVERNMENT_REGULATOR',           'MY', 'Bank Negara Malaysia (BNM) & SC', 'Ministry of Finance MY','IFSA 2013 & CBA 2009'),
    ('GOVERNMENT_REGULATOR',           'SA', 'Saudi Central Bank (SAMA) & CMA', 'Kingdom of Saudi Arabia','SAMA Law 2020'),
    ('GOVERNMENT_REGULATOR',           'BH', 'Central Bank of Bahrain (CBB)',   'Kingdom of Bahrain',    'CBB Law 2006 & Rulebook Vol. 2'),
    ('CENTRAL_SHARIA_AUTHORITY',       'ID', 'DSN-MUI',                         'MUI / UU 21/2008',      'UU 21/2008 & UU 4/2023'),
    ('CENTRAL_SHARIA_AUTHORITY',       'MY', 'SAC of BNM & SAC of SC',          'BNM / SC Malaysia',     'CBA 2009 s. 52'),
    ('CENTRAL_SHARIA_AUTHORITY',       'SA', 'Council of Senior Scholars & SAMA SC','Saudi Arabia',      'SAMA SGF 2020'),
    ('CENTRAL_SHARIA_AUTHORITY',       'BH', 'CSSB & AAOIFI',                   'CBB Bahrain',           'CBB Vol. 2 SG-10'),
    ('INSTITUTIONAL_SHARIA_BOARD',     'ID', 'DPS (Dewan Pengawas Syariah)',    'OJK',                   'POJK No. 2 Tahun 2024'),
    ('INSTITUTIONAL_SHARIA_BOARD',     'MY', 'Shariah Committee (SC)',          'BNM',                   'BNM SGPD 2019'),
    ('INSTITUTIONAL_SHARIA_BOARD',     'SA', 'Shariah Committee / SSB',         'SAMA',                  'SAMA SGF 2020'),
    ('INSTITUTIONAL_SHARIA_BOARD',     'BH', 'Shari''a Supervisory Board (SSB)','CBB',                   'CBB Vol. 2 SG-2'),
    ('SHARIA_AUDITOR',                 'ID', 'Audit Syariah Internal & KAP',    'OJK / Kemenkeu',        'POJK 2/2024 & POJK 5/2025 Pasal 2'),
    ('SHARIA_AUDITOR',                 'BH', 'IESCA (Independent External Sharia Audit)','CBB',          'CBB Vol. 2 SG-5'),
    ('LEGAL_NOTARY',                   'ID', 'Notaris & PPAT',                  'Kemenkumham / ATR-BPN', 'UU 2/2014 & PP 24/2016'),
    ('LEGAL_NOTARY',                   'MY', 'Conveyancing Solicitor & Notary', 'Malaysian Bar',         'National Land Code Act 828'),
    ('LEGAL_NOTARY',                   'SA', 'Muwathiq (MOJ Licensed Notary)',  'Ministry of Justice SA','Royal Decree M/164 of 1441H'),
    ('LEGAL_NOTARY',                   'BH', 'Katib ''Adl Khass (Private Notary)','MOJ Bahrain',         'Decree-Law 37/2017'),
    ('INDEPENDENT_APPRAISER',          'ID', 'KJPP (Penilai Publik)',           'Kemenkeu / OJK',        'PMK 101/2014 & POJK 5/2025'),
    ('INDEPENDENT_APPRAISER',          'MY', 'BOVAEP Registered Valuer',        'BOVAEP',                'Act 242 (1981)'),
    ('INDEPENDENT_APPRAISER',          'SA', 'Taqeem Accredited Valuer',        'Taqeem',                'Royal Decree M/43 of 1433H'),
    ('INDEPENDENT_APPRAISER',          'BH', 'RERA Licensed Valuer',            'RERA Bahrain',          'Law No. 27 of 2017'),
    ('COLLATERAL_REGISTRY',            'ID', 'ATR/BPN HT-el & AHU Fidusia',     'ATR-BPN / Kemenkumham', 'Permen ATR/BPN 5/2020'),
    ('COMMODITY_EXCHANGE_OPERATOR',    'ID', 'BBJ / JFX & ICDX / BKDI',         'Bappebti',              'DSN-MUI Fatwa 82/2011'),
    ('COMMODITY_EXCHANGE_OPERATOR',    'MY', 'Bursa Suq Al-Sila'' (BSAS)',      'BMIS / BNM',            'BNM Tawarruq PD 2018'),
    ('CREDIT_BUREAU',                  'ID', 'OJK SLIK',                        'OJK',                   'POJK 11/2024 & SEOJK 11/2024'),
    ('CREDIT_BUREAU',                  'MY', 'BNM CCRIS',                       'BNM',                   'CBA 2009'),
    ('CREDIT_BUREAU',                  'SA', 'SIMAH',                           'SAMA',                  'Credit Information Law'),
    ('CREDIT_BUREAU',                  'BH', 'BCRB / BENEFIT',                  'CBB',                   'CBB Credit Reference Regs'),
    ('ZAKAT_AUTHORITY',                'ID', 'BAZNAS & Official LAZ',           'Kemenag RI',            'UU 23/2011 & PMA 31/2019'),
    ('ZAKAT_AUTHORITY',                'SA', 'ZATCA',                           'Ministry of Finance SA','Ministerial Decision 1007 (1445H)'),
    ('DISPUTE_RESOLUTION_BODY',        'ID', 'LAPS SJK & BASYARNAS',            'OJK / MUI',             'POJK 61/2020'),
    ('DISPUTE_RESOLUTION_BODY',        'MY', 'FMOS (Financial Markets Ombudsman)','BNM / SC',            'IFSA 2013 s. 133 (launched Jan 2025)')
ON CONFLICT DO NOTHING;

DO $$
DECLARE v_con TEXT;
BEGIN
    FOR v_con IN
        SELECT conname FROM pg_constraint
        WHERE conrelid = 'party.parties'::regclass AND contype = 'c' AND pg_get_constraintdef(oid) LIKE '%party_roles%'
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
            'CHANNEL_PARTNER', 'APPRAISER_KJPP', 'NOTARIS_PPAT',
            'GOVERNMENT_REGULATOR', 'CENTRAL_SHARIA_AUTHORITY', 'INSTITUTIONAL_SHARIA_BOARD',
            'SHARIA_AUDITOR', 'LEGAL_NOTARY', 'INDEPENDENT_APPRAISER', 'COLLATERAL_REGISTRY',
            'COMMODITY_EXCHANGE_OPERATOR', 'TAKAFUL_REGULATOR_AND_OPERATOR', 'CREDIT_BUREAU',
            'DISPUTE_RESOLUTION_BODY', 'ZAKAT_AUTHORITY', 'COMMERCIAL_SUPPLIER'
        ]::TEXT[]
    );

CREATE OR REPLACE FUNCTION party.fn_validate_party_roles_catalog()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = party, ref_data, pg_catalog
AS $$
DECLARE v_role TEXT;
BEGIN
    FOREACH v_role IN ARRAY NEW.party_roles LOOP
        IF v_role NOT IN (
            'CUSTOMER', 'SUPPLIER', 'INVESTOR', 'GUARANTOR',
            'STAFF', 'VENDOR', 'CORRESPONDENT_BANK',
            'CHANNEL_PARTNER', 'APPRAISER_KJPP', 'NOTARIS_PPAT'
        ) AND NOT EXISTS (
            SELECT 1 FROM ref_data.functional_party_roles fpr WHERE fpr.role_code = v_role
        ) THEN
            RAISE EXCEPTION 'UNKNOWN_PARTY_ROLE: % is not registered in ref_data.functional_party_roles.', v_role
                USING ERRCODE = 'check_violation';
        END IF;
    END LOOP;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_parties_validate_roles ON party.parties;
CREATE TRIGGER trg_parties_validate_roles
    BEFORE INSERT OR UPDATE OF party_roles ON party.parties
    FOR EACH ROW EXECUTE FUNCTION party.fn_validate_party_roles_catalog();

-- Corporate-Veil Beneficial-Owner Anti-'Inah Helper (AAOIFI SS 11 Cl. 2/2/4 >= 33.33% = 3333 bps!)
CREATE OR REPLACE FUNCTION party.fn_is_related_beneficial_owner(
    p_applicant_party_id UUID,
    p_supplier_party_id  UUID,
    p_min_ownership_bps  INT DEFAULT 3333
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = party, pg_catalog
AS $$
    SELECT CASE
        WHEN p_applicant_party_id IS NULL OR p_supplier_party_id IS NULL THEN FALSE
        WHEN p_applicant_party_id = p_supplier_party_id THEN TRUE
        ELSE EXISTS (
            SELECT 1
            FROM party.party_corporate_profiles cp,
                 JSON_TABLE(
                     cp.beneficial_owners_json,
                     'lax $[*]'
                     COLUMNS (
                         bo_party_id   TEXT PATH '$.party_id',
                         ownership_bps INT  PATH '$.ownership_bps'
                     )
                 ) jt
            WHERE cp.party_id = p_supplier_party_id
              AND jt.bo_party_id = p_applicant_party_id::TEXT
              AND COALESCE(jt.ownership_bps, 10000) >= p_min_ownership_bps
        )
    END;
$$;

-- 4.2 4-Country Canonical Geographic Hierarchy (`ltree`) + Diverging Code Crosswalk!
CREATE TABLE IF NOT EXISTS ref_data.geo_locations (
    geo_location_id      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    geo_code             TEXT NOT NULL UNIQUE CHECK (geo_code ~ '^[A-Z0-9_-]+$'),
    parent_geo_id        BIGINT REFERENCES ref_data.geo_locations(geo_location_id) ON DELETE RESTRICT,
    country_iso2         TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    admin_level          TEXT NOT NULL CHECK (admin_level IN (
                             'COUNTRY', 'MACRO_REGION', 'ADMIN_LEVEL_1',
                             'ADMIN_LEVEL_2', 'ADMIN_LEVEL_3', 'ADMIN_LEVEL_4'
                         )),
    geo_path             extensions.ltree NOT NULL UNIQUE,
    canonical_name_en    TEXT NOT NULL,
    canonical_name_local TEXT NOT NULL,
    effective_period     DATERANGE NOT NULL DEFAULT '[1900-01-01,infinity)' CHECK (NOT isempty(effective_period)),
    superseded_by_geo_id BIGINT REFERENCES ref_data.geo_locations(geo_location_id) ON DELETE RESTRICT,
    CONSTRAINT chk_geo_no_self_parent CHECK (parent_geo_id IS NULL OR parent_geo_id <> geo_location_id)
);

COMMENT ON TABLE ref_data.geo_locations IS
    'الشجرة الجغرافية الإدارية العالمية (ltree — مفصولة تماماً عن شجرة فروع البنك): تضم 38 مقاطعة إندونيسية (بما فيها مالانغ رايا وجاكرتا)، و16 ولاية ماليزية، و13 منطقة سعودية، و4 محافظات بحرينية + BH-16 الملغاة تاريخياً.';

CREATE INDEX IF NOT EXISTS idx_geo_locations_path_gist ON ref_data.geo_locations USING GIST (geo_path);
CREATE INDEX IF NOT EXISTS idx_geo_locations_parent ON ref_data.geo_locations (parent_geo_id);
CREATE INDEX IF NOT EXISTS idx_geo_locations_country_level ON ref_data.geo_locations (country_iso2, admin_level);

CREATE OR REPLACE FUNCTION ref_data.fn_compute_and_guard_geo_path()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_label  TEXT;
    v_parent RECORD;
    v_rank   SMALLINT;
    v_prank  SMALLINT;
BEGIN
    v_label := pg_catalog.regexp_replace(upper(NEW.geo_code), '[^A-Z0-9_]', '_', 'g');

    v_rank := CASE NEW.admin_level
        WHEN 'COUNTRY'       THEN 0
        WHEN 'MACRO_REGION'  THEN 1
        WHEN 'ADMIN_LEVEL_1' THEN 2
        WHEN 'ADMIN_LEVEL_2' THEN 3
        WHEN 'ADMIN_LEVEL_3' THEN 4
        WHEN 'ADMIN_LEVEL_4' THEN 5
    END;

    IF NEW.parent_geo_id IS NULL THEN
        IF NEW.admin_level <> 'COUNTRY' THEN
            RAISE EXCEPTION 'GEO_ROOT_MUST_BE_COUNTRY: non-COUNTRY node % requires parent_geo_id.', NEW.geo_code;
        END IF;
        NEW.geo_path := v_label::extensions.ltree;
    ELSE
        SELECT geo_location_id, country_iso2, admin_level, geo_path
        INTO v_parent
        FROM ref_data.geo_locations
        WHERE geo_location_id = NEW.parent_geo_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'GEO_PARENT_NOT_FOUND: %', NEW.parent_geo_id;
        END IF;
        IF v_parent.country_iso2 <> NEW.country_iso2 THEN
            RAISE EXCEPTION 'GEO_CROSS_COUNTRY_PARENT: child % (%) <> parent (%)', NEW.geo_code, NEW.country_iso2, v_parent.country_iso2;
        END IF;

        v_prank := CASE v_parent.admin_level
            WHEN 'COUNTRY' THEN 0 WHEN 'MACRO_REGION' THEN 1 WHEN 'ADMIN_LEVEL_1' THEN 2
            WHEN 'ADMIN_LEVEL_2' THEN 3 WHEN 'ADMIN_LEVEL_3' THEN 4 WHEN 'ADMIN_LEVEL_4' THEN 5
        END;
        IF v_rank <= v_prank THEN
            RAISE EXCEPTION 'GEO_LEVEL_INVERSION: child % (rank %) must be strictly deeper than parent % (rank %).',
                NEW.admin_level, v_rank, v_parent.admin_level, v_prank;
        END IF;

        IF TG_OP = 'UPDATE' AND v_parent.geo_path <@ OLD.geo_path THEN
            RAISE EXCEPTION 'GEO_CYCLE_DETECTED: cannot reparent % under its own descendant %.', OLD.geo_code, v_parent.geo_path;
        END IF;

        NEW.geo_path := v_parent.geo_path || v_label::extensions.ltree;
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION ref_data.fn_cascade_geo_child_paths()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ref_data, extensions, pg_catalog
AS $$
BEGIN
    IF NEW.geo_path IS DISTINCT FROM OLD.geo_path THEN
        UPDATE ref_data.geo_locations
        SET geo_path = NEW.geo_path || extensions.subpath(geo_path, extensions.nlevel(OLD.geo_path))
        WHERE geo_path <@ OLD.geo_path
          AND geo_location_id <> NEW.geo_location_id;
    END IF;
    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_geo_compute_path ON ref_data.geo_locations;
CREATE TRIGGER trg_geo_compute_path
    BEFORE INSERT OR UPDATE OF geo_code, parent_geo_id, country_iso2, admin_level ON ref_data.geo_locations
    FOR EACH ROW EXECUTE FUNCTION ref_data.fn_compute_and_guard_geo_path();

DROP TRIGGER IF EXISTS trg_geo_cascade_children ON ref_data.geo_locations;
CREATE TRIGGER trg_geo_cascade_children
    AFTER UPDATE OF geo_path ON ref_data.geo_locations
    FOR EACH ROW EXECUTE FUNCTION ref_data.fn_cascade_geo_child_paths();

CREATE TABLE IF NOT EXISTS ref_data.geo_external_code_mappings (
    mapping_id        BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    geo_location_id   BIGINT NOT NULL REFERENCES ref_data.geo_locations(geo_location_id) ON DELETE RESTRICT,
    code_system       TEXT NOT NULL CHECK (code_system IN (
                          'ISO_3166_1_ALPHA2', 'ISO_3166_2', 'ID_KEMENDAGRI',
                          'ID_BPS_WILKERSTAT', 'ID_OJK_SLIK_DATI2',
                          'MY_UPI', 'SA_GASTAT', 'BH_IGA_BLOCK'
                      )),
    external_code     TEXT NOT NULL,
    effective_period  DATERANGE NOT NULL DEFAULT '[1900-01-01,infinity)' CHECK (NOT isempty(effective_period)),
    source_decree_ref TEXT,
    CONSTRAINT excl_unique_code_per_system EXCLUDE USING GIST (
        code_system WITH =,
        external_code WITH =,
        effective_period WITH &&
    ),
    CONSTRAINT chk_geo_ext_code_format CHECK (
        CASE code_system
            WHEN 'ID_OJK_SLIK_DATI2' THEN external_code ~ '^\d{4}$'
            WHEN 'ISO_3166_2'        THEN external_code ~ '^[A-Z]{2}-[A-Z0-9]{2,3}$'
            WHEN 'BH_IGA_BLOCK'      THEN external_code ~ '^\d{3,4}$'
            WHEN 'MY_UPI'            THEN external_code ~ '^\d{2}(\d{2}(\d{2})?)?$'
            ELSE TRUE
        END
    )
);

COMMENT ON TABLE ref_data.geo_external_code_mappings IS
    'جدول الربط المتقاطع للأكواد الجغرافية كنصوص TEXT: يعزل تعارض أكواد Kemendagri (3171=جاكرتا الوسطى) عن BPS (3171=جاكرتا الجنوبية) عن OJK SLIK (0391 جاكرتا، 1293 مالانغ) ويحفظ الأصفار البادئة.';

CREATE INDEX IF NOT EXISTS idx_geo_ext_lookup ON ref_data.geo_external_code_mappings (geo_location_id, code_system);

INSERT INTO ref_data.geo_locations (geo_code, parent_geo_id, country_iso2, admin_level, canonical_name_en, canonical_name_local)
VALUES
    ('ID', NULL, 'ID', 'COUNTRY', 'Indonesia',    'Indonesia'),
    ('MY', NULL, 'MY', 'COUNTRY', 'Malaysia',     'Malaysia'),
    ('SA', NULL, 'SA', 'COUNTRY', 'Saudi Arabia', 'المملكة العربية السعودية'),
    ('BH', NULL, 'BH', 'COUNTRY', 'Bahrain',      'مملكة البحرين')
ON CONFLICT (geo_code) DO NOTHING;

INSERT INTO ref_data.geo_locations (geo_code, parent_geo_id, country_iso2, admin_level, canonical_name_en, canonical_name_local, effective_period)
SELECT s.gc, p.geo_location_id, 'ID', 'ADMIN_LEVEL_1', s.en, s.loc, s.ep
FROM ref_data.geo_locations p
CROSS JOIN (VALUES
    ('ID_AC','Aceh','Aceh','[1900-01-01,infinity)'::daterange),
    ('ID_SU','North Sumatra','Sumatera Utara','[1900-01-01,infinity)'::daterange),
    ('ID_SB','West Sumatra','Sumatera Barat','[1900-01-01,infinity)'::daterange),
    ('ID_RI','Riau','Riau','[1900-01-01,infinity)'::daterange),
    ('ID_JA','Jambi','Jambi','[1900-01-01,infinity)'::daterange),
    ('ID_SS','South Sumatra','Sumatera Selatan','[1900-01-01,infinity)'::daterange),
    ('ID_BE','Bengkulu','Bengkulu','[1900-01-01,infinity)'::daterange),
    ('ID_LA','Lampung','Lampung','[1900-01-01,infinity)'::daterange),
    ('ID_BB','Bangka Belitung','Kepulauan Bangka Belitung','[1900-01-01,infinity)'::daterange),
    ('ID_KR','Riau Islands','Kepulauan Riau','[1900-01-01,infinity)'::daterange),
    ('ID_JK','DKI Jakarta','DKI Jakarta','[1900-01-01,infinity)'::daterange),
    ('ID_JB','West Java','Jawa Barat','[1900-01-01,infinity)'::daterange),
    ('ID_JT','Central Java','Jawa Tengah','[1900-01-01,infinity)'::daterange),
    ('ID_YO','DI Yogyakarta','DI Yogyakarta','[1900-01-01,infinity)'::daterange),
    ('ID_JI','East Java','Jawa Timur','[1900-01-01,infinity)'::daterange),
    ('ID_BT','Banten','Banten','[1900-01-01,infinity)'::daterange),
    ('ID_BA','Bali','Bali','[1900-01-01,infinity)'::daterange),
    ('ID_NB','West Nusa Tenggara','Nusa Tenggara Barat','[1900-01-01,infinity)'::daterange),
    ('ID_NT','East Nusa Tenggara','Nusa Tenggara Timur','[1900-01-01,infinity)'::daterange),
    ('ID_KB','West Kalimantan','Kalimantan Barat','[1900-01-01,infinity)'::daterange),
    ('ID_KT','Central Kalimantan','Kalimantan Tengah','[1900-01-01,infinity)'::daterange),
    ('ID_KS','South Kalimantan','Kalimantan Selatan','[1900-01-01,infinity)'::daterange),
    ('ID_KI','East Kalimantan','Kalimantan Timur','[1900-01-01,infinity)'::daterange),
    ('ID_KU','North Kalimantan','Kalimantan Utara','[2012-10-25,infinity)'::daterange),
    ('ID_SA','North Sulawesi','Sulawesi Utara','[1900-01-01,infinity)'::daterange),
    ('ID_ST','Central Sulawesi','Sulawesi Tengah','[1900-01-01,infinity)'::daterange),
    ('ID_SN','South Sulawesi','Sulawesi Selatan','[1900-01-01,infinity)'::daterange),
    ('ID_SG','Southeast Sulawesi','Sulawesi Tenggara','[1900-01-01,infinity)'::daterange),
    ('ID_GO','Gorontalo','Gorontalo','[2000-12-22,infinity)'::daterange),
    ('ID_SR','West Sulawesi','Sulawesi Barat','[2004-10-05,infinity)'::daterange),
    ('ID_MA','Maluku','Maluku','[1900-01-01,infinity)'::daterange),
    ('ID_MU','North Maluku','Maluku Utara','[1999-10-04,infinity)'::daterange),
    ('ID_PA','Papua','Papua','[1900-01-01,infinity)'::daterange),
    ('ID_PB','West Papua','Papua Barat','[2003-01-01,infinity)'::daterange),
    ('ID_PS','South Papua','Papua Selatan','[2022-07-25,infinity)'::daterange),
    ('ID_PT','Central Papua','Papua Tengah','[2022-07-25,infinity)'::daterange),
    ('ID_PE','Highland Papua','Papua Pegunungan','[2022-07-25,infinity)'::daterange),
    ('ID_PD','Southwest Papua','Papua Barat Daya','[2022-12-08,infinity)'::daterange)
) AS s(gc, en, loc, ep)
WHERE p.geo_code = 'ID'
ON CONFLICT (geo_code) DO NOTHING;

INSERT INTO ref_data.geo_locations (geo_code, parent_geo_id, country_iso2, admin_level, canonical_name_en, canonical_name_local)
SELECT s.gc, p.geo_location_id, 'ID', 'ADMIN_LEVEL_2', s.en, s.loc
FROM ref_data.geo_locations p
JOIN (VALUES
    ('ID_JK','ID_JK_PUSAT',  'Central Jakarta','Kota Administrasi Jakarta Pusat'),
    ('ID_JK','ID_JK_SELATAN','South Jakarta',  'Kota Administrasi Jakarta Selatan'),
    ('ID_JI','ID_JI_SBY',    'Surabaya City',  'Kota Surabaya'),
    ('ID_JI','ID_JI_MLG',    'Malang City',    'Kota Malang'),
    ('ID_JI','ID_JI_KAB_MLG','Malang Regency', 'Kabupaten Malang'),
    ('ID_JI','ID_JI_BATU',   'Batu City',      'Kota Batu')
) AS s(pgc, gc, en, loc) ON p.geo_code = s.pgc
ON CONFLICT (geo_code) DO NOTHING;

INSERT INTO ref_data.geo_locations (geo_code, parent_geo_id, country_iso2, admin_level, canonical_name_en, canonical_name_local)
SELECT s.gc, p.geo_location_id, 'ID', 'ADMIN_LEVEL_3', s.en, s.loc
FROM ref_data.geo_locations p
JOIN (VALUES
    ('ID_JI_MLG',     'ID_JI_MLG_LOWOKWARU', 'Lowokwaru District', 'Kecamatan Lowokwaru'),
    ('ID_JI_MLG',     'ID_JI_MLG_KLOJEN',    'Klojen District',    'Kecamatan Klojen'),
    ('ID_JI_KAB_MLG', 'ID_JI_MLG_KEPANJEN',  'Kepanjen District',  'Kecamatan Kepanjen'),
    ('ID_JI_BATU',    'ID_JI_BATU_BATU',     'Batu District',      'Kecamatan Batu')
) AS s(pgc, gc, en, loc) ON p.geo_code = s.pgc
ON CONFLICT (geo_code) DO NOTHING;

INSERT INTO ref_data.geo_locations (geo_code, parent_geo_id, country_iso2, admin_level, canonical_name_en, canonical_name_local)
SELECT s.gc, p.geo_location_id, 'ID', 'ADMIN_LEVEL_4', s.en, s.loc
FROM ref_data.geo_locations p
JOIN (VALUES
    ('ID_JI_MLG_LOWOKWARU', 'ID_JI_MLG_DINOYO', 'Dinoyo Sub-District (UNISMA)', 'Kelurahan Dinoyo'),
    ('ID_JI_MLG_KLOJEN',    'ID_JI_MLG_KLOJEN_K','Klojen Sub-District',         'Kelurahan Klojen')
) AS s(pgc, gc, en, loc) ON p.geo_code = s.pgc
ON CONFLICT (geo_code) DO NOTHING;

INSERT INTO ref_data.geo_locations (geo_code, parent_geo_id, country_iso2, admin_level, canonical_name_en, canonical_name_local, effective_period)
SELECT s.gc, p.geo_location_id, s.c2, 'ADMIN_LEVEL_1', s.en, s.loc, s.ep
FROM ref_data.geo_locations p
JOIN (VALUES
    ('MY','MY_01','Johor','Johor','[1900-01-01,infinity)'::daterange),
    ('MY','MY_02','Kedah','Kedah','[1900-01-01,infinity)'::daterange),
    ('MY','MY_03','Kelantan','Kelantan','[1900-01-01,infinity)'::daterange),
    ('MY','MY_04','Melaka','Melaka','[1900-01-01,infinity)'::daterange),
    ('MY','MY_05','Negeri Sembilan','Negeri Sembilan','[1900-01-01,infinity)'::daterange),
    ('MY','MY_06','Pahang','Pahang','[1900-01-01,infinity)'::daterange),
    ('MY','MY_07','Penang','Pulau Pinang','[1900-01-01,infinity)'::daterange),
    ('MY','MY_08','Perak','Perak','[1900-01-01,infinity)'::daterange),
    ('MY','MY_09','Perlis','Perlis','[1900-01-01,infinity)'::daterange),
    ('MY','MY_10','Selangor','Selangor','[1900-01-01,infinity)'::daterange),
    ('MY','MY_11','Terengganu','Terengganu','[1900-01-01,infinity)'::daterange),
    ('MY','MY_12','Sabah','Sabah','[1900-01-01,infinity)'::daterange),
    ('MY','MY_13','Sarawak','Sarawak','[1900-01-01,infinity)'::daterange),
    ('MY','MY_14','WP Kuala Lumpur','Wilayah Persekutuan Kuala Lumpur','[1974-02-01,infinity)'::daterange),
    ('MY','MY_15','WP Labuan','Wilayah Persekutuan Labuan','[1984-04-16,infinity)'::daterange),
    ('MY','MY_16','WP Putrajaya','Wilayah Persekutuan Putrajaya','[2001-02-01,infinity)'::daterange),
    ('SA','SA_01','Riyadh Region','منطقة الرياض','[1900-01-01,infinity)'::daterange),
    ('SA','SA_02','Makkah Region','منطقة مكة المكرمة','[1900-01-01,infinity)'::daterange),
    ('SA','SA_03','Madinah Region','منطقة المدينة المنورة','[1900-01-01,infinity)'::daterange),
    ('SA','SA_04','Eastern Province','المنطقة الشرقية','[1900-01-01,infinity)'::daterange),
    ('SA','SA_05','Al-Qassim','منطقة القصيم','[1900-01-01,infinity)'::daterange),
    ('SA','SA_06','Ha''il','منطقة حائل','[1900-01-01,infinity)'::daterange),
    ('SA','SA_07','Tabuk','منطقة تبوك','[1900-01-01,infinity)'::daterange),
    ('SA','SA_08','Northern Borders','منطقة الحدود الشمالية','[1900-01-01,infinity)'::daterange),
    ('SA','SA_09','Jazan','منطقة جازان','[1900-01-01,infinity)'::daterange),
    ('SA','SA_10','Najran','منطقة نجران','[1900-01-01,infinity)'::daterange),
    ('SA','SA_11','Al-Bahah','منطقة الباحة','[1900-01-01,infinity)'::daterange),
    ('SA','SA_12','Al-Jawf','منطقة الجوف','[1900-01-01,infinity)'::daterange),
    ('SA','SA_14','Asir','منطقة عسير','[1900-01-01,infinity)'::daterange),
    ('BH','BH_13','Capital Governorate','محافظة العاصمة','[1900-01-01,infinity)'::daterange),
    ('BH','BH_14','Southern Governorate','المحافظة الجنوبية','[1900-01-01,infinity)'::daterange),
    ('BH','BH_15','Muharraq Governorate','محافظة المحرق','[1900-01-01,infinity)'::daterange),
    ('BH','BH_17','Northern Governorate','المحافظة الشمالية','[1900-01-01,infinity)'::daterange),
    ('BH','BH_16','Central Governorate (Abolished 2014)','المحافظة الوسطى (ملغاة)','[1900-01-01,2014-09-25)'::daterange)
) AS s(c2, gc, en, loc, ep) ON p.geo_code = s.c2
ON CONFLICT (geo_code) DO NOTHING;

UPDATE ref_data.geo_locations
SET superseded_by_geo_id = (SELECT geo_location_id FROM ref_data.geo_locations WHERE geo_code = 'BH_13')
WHERE geo_code = 'BH_16' AND superseded_by_geo_id IS NULL;

INSERT INTO ref_data.geo_locations (geo_code, parent_geo_id, country_iso2, admin_level, canonical_name_en, canonical_name_local)
SELECT s.gc, p.geo_location_id, s.c2, s.lvl, s.en, s.loc
FROM ref_data.geo_locations p
JOIN (VALUES
    ('MY_14','MY','ADMIN_LEVEL_2','MY_14_KL',     'Kuala Lumpur District','Bandar Kuala Lumpur'),
    ('SA_01','SA','ADMIN_LEVEL_2','SA_01_RIYADH', 'Riyadh Governorate',   'محافظة الرياض'),
    ('BH_13','BH','ADMIN_LEVEL_2','BH_13_MANAMA', 'Manama City',          'المنامة')
) AS s(pgc, c2, lvl, gc, en, loc) ON p.geo_code = s.pgc
ON CONFLICT (geo_code) DO NOTHING;

INSERT INTO ref_data.geo_locations (geo_code, parent_geo_id, country_iso2, admin_level, canonical_name_en, canonical_name_local)
SELECT 'BH_13_BLK_317', p.geo_location_id, 'BH', 'ADMIN_LEVEL_3', 'Diplomatic Area Block 317', 'مجمع 317 المنامة'
FROM ref_data.geo_locations p WHERE p.geo_code = 'BH_13_MANAMA'
ON CONFLICT (geo_code) DO NOTHING;

INSERT INTO ref_data.geo_external_code_mappings (geo_location_id, code_system, external_code, source_decree_ref)
SELECT g.geo_location_id, s.cs, s.ec, s.ref
FROM ref_data.geo_locations g
JOIN (VALUES
    ('ID_JK',         'ISO_3166_2',        'ID-JK', 'ISO 3166-2:ID'),
    ('ID_JI',         'ISO_3166_2',        'ID-JI', 'ISO 3166-2:ID'),
    ('ID_PS',         'ISO_3166_2',        'ID-PS', 'ISO 3166-2:ID (2022 Papua)'),
    ('MY_14',         'ISO_3166_2',        'MY-14', 'ISO 3166-2:MY'),
    ('SA_01',         'ISO_3166_2',        'SA-01', 'ISO 3166-2:SA'),
    ('BH_13',         'ISO_3166_2',        'BH-13', 'ISO 3166-2:BH'),
    ('ID_JK_PUSAT',   'ID_KEMENDAGRI',     '3171',  'Kepmendagri 300.2.2-2430/2025 (Jakarta Pusat)'),
    ('ID_JK_PUSAT',   'ID_BPS_WILKERSTAT', '3173',  'BPS Wilkerstat Relation Table (Jakarta Pusat)'),
    ('ID_JK_PUSAT',   'ID_OJK_SLIK_DATI2', '0391',  'SEOJK 11/SEOJK.01/2024 Lampiran VI (Jakarta Pusat)'),
    ('ID_JK_SELATAN', 'ID_KEMENDAGRI',     '3174',  'Kepmendagri 300.2.2-2430/2025 (Jakarta Selatan)'),
    ('ID_JK_SELATAN', 'ID_BPS_WILKERSTAT', '3171',  'BPS Wilkerstat Relation Table (Jakarta Selatan — SWAPPED!)'),
    ('ID_JK_SELATAN', 'ID_OJK_SLIK_DATI2', '0394',  'SEOJK 11/SEOJK.01/2024 Lampiran VI (Jakarta Selatan)'),
    ('ID_JI_SBY',     'ID_KEMENDAGRI',     '3578',  'Kepmendagri 2025 (Kota Surabaya)'),
    ('ID_JI_SBY',     'ID_OJK_SLIK_DATI2', '1291',  'SEOJK 11/2024 (Kota Surabaya)'),
    ('ID_JI_MLG',     'ID_KEMENDAGRI',     '3573',  'Kepmendagri 2025 (Kota Malang)'),
    ('ID_JI_MLG',     'ID_BPS_WILKERSTAT', '3573',  'BPS Wilkerstat (Kota Malang)'),
    ('ID_JI_MLG',     'ID_OJK_SLIK_DATI2', '1293',  'SEOJK 11/SEOJK.01/2024 Lampiran VI (Kota Malang)'),
    ('ID_JI_KAB_MLG', 'ID_KEMENDAGRI',     '3507',  'Kepmendagri 2025 (Kab. Malang)'),
    ('ID_JI_KAB_MLG', 'ID_OJK_SLIK_DATI2', '1207',  'SEOJK 11/2024 (Kab. Malang)'),
    ('ID_JI_BATU',    'ID_KEMENDAGRI',     '3579',  'Kepmendagri 2025 (Kota Batu)'),
    ('ID_JI_BATU',    'ID_OJK_SLIK_DATI2', '1299',  'SEOJK 11/2024 (Kota Batu)'),
    ('MY_14_KL',      'MY_UPI',            '1400',  'MyGeoPortal UPI WPKL'),
    ('BH_13_BLK_317', 'BH_IGA_BLOCK',      '317',   'Bahrain iGA Block 317')
) AS s(gc, cs, ec, ref) ON g.geo_code = s.gc
ON CONFLICT DO NOTHING;

-- 4.3 Extend `ref_data.offices` in 3 safe steps (preserves exact 15 rows for `004_verify`!) + Service Territories Bridge
ALTER TABLE ref_data.offices
    ADD COLUMN IF NOT EXISTS sharia_policy_profile_code TEXT REFERENCES ref_data.sharia_policy_profiles(profile_code) ON DELETE RESTRICT,
    ADD COLUMN IF NOT EXISTS domicile_geo_id            BIGINT REFERENCES ref_data.geo_locations(geo_location_id) ON DELETE RESTRICT,
    ADD COLUMN IF NOT EXISTS is_sandbox_override        BOOLEAN NOT NULL DEFAULT FALSE;

UPDATE ref_data.offices
SET sharia_policy_profile_code = CASE jurisdiction_code
    WHEN 'ID' THEN 'ID_DSN_MUI'
    WHEN 'MY' THEN 'MY_BNM_SAC'
    WHEN 'SA' THEN 'SA_SAMA_HANBALI'
    WHEN 'BH' THEN 'BH_AAOIFI'
END
WHERE sharia_policy_profile_code IS NULL;

UPDATE ref_data.offices o
SET domicile_geo_id = g.geo_location_id
FROM ref_data.geo_locations g
WHERE o.domicile_geo_id IS NULL
  AND (
      (o.office_code IN ('HO-00', 'HO-BULLION-01') AND g.geo_code = 'ID_JK_SELATAN')
      OR (o.office_code = 'RO-VIII-SBY' AND g.geo_code = 'ID_JI_SBY')
      OR (o.office_code IN ('AREA-MLG', 'KC-MLG-SUPRAPTO', 'KCP-MLG-SOETTA', 'KCP-MLG-SUTOYO', 'KCP-MLG-PASAR-BESAR', 'KCP-MLG-KAWI') AND g.geo_code = 'ID_JI_MLG')
      OR (o.office_code = 'KCP-MLG-DINOYO' AND g.geo_code = 'ID_JI_MLG_DINOYO')
      OR (o.office_code = 'KCP-BATU-DIPO' AND g.geo_code = 'ID_JI_BATU')
      OR (o.office_code = 'KCP-MLG-KEPANJEN-1' AND g.geo_code = 'ID_JI_MLG_KEPANJEN')
      OR (o.office_code = 'HO-MY-00' AND g.geo_code = 'MY_14_KL')
      OR (o.office_code = 'HO-SA-00' AND g.geo_code = 'SA_01_RIYADH')
      OR (o.office_code = 'HO-BH-00' AND g.geo_code = 'BH_13_BLK_317')
  );

ALTER TABLE ref_data.offices
    ALTER COLUMN sharia_policy_profile_code SET NOT NULL;

CREATE OR REPLACE FUNCTION ref_data.fn_guard_office_policy_profile()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ref_data, pg_catalog
AS $$
DECLARE v_prof_country TEXT;
BEGIN
    IF NEW.sharia_policy_profile_code IS NULL THEN
        NEW.sharia_policy_profile_code := CASE NEW.jurisdiction_code
            WHEN 'ID' THEN 'ID_DSN_MUI'
            WHEN 'MY' THEN 'MY_BNM_SAC'
            WHEN 'SA' THEN 'SA_SAMA_HANBALI'
            WHEN 'BH' THEN 'BH_AAOIFI'
        END;
    END IF;

    SELECT country_iso2 INTO v_prof_country
    FROM ref_data.sharia_policy_profiles
    WHERE profile_code = NEW.sharia_policy_profile_code AND is_active = TRUE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'INVALID_OFFICE_POLICY_PROFILE: profile % does not exist or is inactive.', NEW.sharia_policy_profile_code;
    END IF;

    IF v_prof_country IS NOT NULL AND v_prof_country <> NEW.jurisdiction_code AND NOT NEW.is_sandbox_override THEN
        RAISE EXCEPTION 'OFFICE_PROFILE_JURISDICTION_MISMATCH: office % (%) cannot bind national profile % (%) without is_sandbox_override = TRUE.',
            NEW.office_code, NEW.jurisdiction_code, NEW.sharia_policy_profile_code, v_prof_country;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_offices_guard_policy_profile ON ref_data.offices;
CREATE TRIGGER trg_offices_guard_policy_profile
    BEFORE INSERT OR UPDATE OF jurisdiction_code, sharia_policy_profile_code, is_sandbox_override ON ref_data.offices
    FOR EACH ROW EXECUTE FUNCTION ref_data.fn_guard_office_policy_profile();

CREATE TABLE IF NOT EXISTS ref_data.office_service_territories (
    territory_id     BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    office_code      TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    geo_location_id  BIGINT NOT NULL REFERENCES ref_data.geo_locations(geo_location_id) ON DELETE RESTRICT,
    coverage_role    TEXT NOT NULL CHECK (coverage_role IN ('PRIMARY_SUPERVISION', 'SALES_COVERAGE', 'COLLATERAL_CUSTODY')),
    effective_period DATERANGE NOT NULL DEFAULT '[2020-01-01,infinity)' CHECK (NOT isempty(effective_period)),
    CONSTRAINT excl_office_territory_overlap EXCLUDE USING GIST (
        office_code WITH =,
        geo_location_id WITH =,
        coverage_role WITH =,
        effective_period WITH &&
    )
);

COMMENT ON TABLE ref_data.office_service_territories IS
    'جسر تغطية الفروع للمناطق الجغرافية (Many-to-Many): يفصل حدود الفروع عن الحدود السيادية (فقد يشرف مكتب إقليمي واحد على عدة مقاطعات).';

-- 4.4 Extend `party.party_addresses` (PG17 COALESCE JSON_VALUE + Active Leaf Guard + SLIK View!)
ALTER TABLE party.party_addresses
    ADD COLUMN IF NOT EXISTS leaf_geo_location_id   BIGINT REFERENCES ref_data.geo_locations(geo_location_id) ON DELETE RESTRICT,
    ADD COLUMN IF NOT EXISTS country_address_fields JSONB NOT NULL DEFAULT '{}'::jsonb;

ALTER TABLE party.party_addresses
    DROP CONSTRAINT IF EXISTS chk_country_address_compliance,
    ADD CONSTRAINT chk_country_address_compliance CHECK (
        pg_catalog.jsonb_typeof(country_address_fields) = 'object'
        AND (
            CASE jurisdiction_code
                WHEN 'SA' THEN
                    COALESCE(JSON_VALUE(country_address_fields, 'strict $.spl_short_address' RETURNING TEXT) ~ '^[A-Z]{4}\d{4}$', FALSE)
                    AND COALESCE(postal_code ~ '^\d{5}$', FALSE)
                    AND JSON_EXISTS(country_address_fields, 'strict $.building_no')
                WHEN 'BH' THEN
                    COALESCE(JSON_VALUE(country_address_fields, 'strict $.block_no' RETURNING TEXT) ~ '^\d{3,4}$', FALSE)
                    AND JSON_EXISTS(country_address_fields, 'strict $.road_no')
                    AND JSON_EXISTS(country_address_fields, 'strict $.building_no')
                WHEN 'MY' THEN
                    (leaf_geo_location_id IS NULL AND country_address_fields = '{}'::jsonb)
                    OR COALESCE(postal_code ~ '^\d{5}$', FALSE)
                WHEN 'ID' THEN
                    (leaf_geo_location_id IS NULL AND country_address_fields = '{}'::jsonb)
                    OR COALESCE(postal_code ~ '^\d{5}$', FALSE)
                ELSE TRUE
            END
        )
    );

CREATE OR REPLACE FUNCTION party.fn_guard_party_address_geo()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = party, ref_data, pg_catalog
AS $$
DECLARE
    v_geo      RECORD;
    v_biz_date DATE := ref_data.fn_current_business_date(NEW.jurisdiction_code);
BEGIN
    IF NEW.jurisdiction_code = 'BH' AND (NEW.street_line_1 IS NULL OR btrim(NEW.street_line_1) = '') THEN
        NEW.street_line_1 := format(
            'Block %s, Road %s, Bldg %s',
            COALESCE(JSON_VALUE(NEW.country_address_fields, 'strict $.block_no' RETURNING TEXT), '?'),
            COALESCE(JSON_VALUE(NEW.country_address_fields, 'strict $.road_no' RETURNING TEXT), '?'),
            COALESCE(JSON_VALUE(NEW.country_address_fields, 'strict $.building_no' RETURNING TEXT), '?')
        );
    END IF;

    IF NEW.jurisdiction_code IN ('SA', 'BH') AND NEW.leaf_geo_location_id IS NULL THEN
        RAISE EXCEPTION 'STRUCTURED_GEO_REQUIRED: % addresses must specify leaf_geo_location_id.', NEW.jurisdiction_code
            USING ERRCODE = 'check_violation';
    END IF;

    IF NEW.leaf_geo_location_id IS NOT NULL THEN
        SELECT country_iso2, admin_level, effective_period, superseded_by_geo_id
        INTO v_geo
        FROM ref_data.geo_locations
        WHERE geo_location_id = NEW.leaf_geo_location_id;

        IF NOT FOUND OR v_geo.country_iso2 <> NEW.jurisdiction_code THEN
            RAISE EXCEPTION 'ADDRESS_GEO_COUNTRY_MISMATCH: geo % (%) <> address jurisdiction %.',
                NEW.leaf_geo_location_id, COALESCE(v_geo.country_iso2, 'MISSING'), NEW.jurisdiction_code
                USING ERRCODE = 'check_violation';
        END IF;

        IF NOT (v_geo.effective_period @> v_biz_date) OR v_geo.superseded_by_geo_id IS NOT NULL THEN
            RAISE EXCEPTION 'ADDRESS_GEO_EXPIRED_OR_SUPERSEDED: geo_location_id % is inactive/abolished on %.',
                NEW.leaf_geo_location_id, v_biz_date
                USING ERRCODE = 'check_violation';
        END IF;

        IF (NEW.jurisdiction_code = 'ID' AND v_geo.admin_level NOT IN ('ADMIN_LEVEL_2', 'ADMIN_LEVEL_3', 'ADMIN_LEVEL_4'))
           OR (NEW.jurisdiction_code = 'BH' AND v_geo.admin_level <> 'ADMIN_LEVEL_3')
           OR (NEW.jurisdiction_code IN ('MY', 'SA') AND v_geo.admin_level NOT IN ('ADMIN_LEVEL_2', 'ADMIN_LEVEL_3', 'ADMIN_LEVEL_4')) THEN
            RAISE EXCEPTION 'ADDRESS_GEO_NOT_LEAF_ENOUGH: % address requires granular admin_level (got %).',
                NEW.jurisdiction_code, v_geo.admin_level
                USING ERRCODE = 'check_violation';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_party_addresses_geo_guard ON party.party_addresses;
CREATE TRIGGER trg_party_addresses_geo_guard
    BEFORE INSERT OR UPDATE ON party.party_addresses
    FOR EACH ROW EXECUTE FUNCTION party.fn_guard_party_address_geo();

CREATE OR REPLACE VIEW reporting.v_id_customer_slik_geography
WITH (security_invoker = true) AS
SELECT
    pa.address_id,
    pa.party_id,
    pa.address_type,
    pa.is_primary,
    gl_kab.canonical_name_local AS kab_kota_name,
    kem.external_code           AS kemendagri_kab_code,
    bps.external_code           AS bps_kab_code,
    slik.external_code          AS ojk_slik_dati2_code
FROM party.party_addresses pa
JOIN ref_data.geo_locations gl_leaf
  ON gl_leaf.geo_location_id = pa.leaf_geo_location_id
JOIN ref_data.geo_locations gl_kab
  ON gl_kab.geo_path @> gl_leaf.geo_path
 AND gl_kab.admin_level = 'ADMIN_LEVEL_2'
LEFT JOIN ref_data.geo_external_code_mappings kem
  ON kem.geo_location_id = gl_kab.geo_location_id
 AND kem.code_system = 'ID_KEMENDAGRI'
 AND kem.effective_period @> ref_data.fn_current_business_date('ID')
LEFT JOIN ref_data.geo_external_code_mappings bps
  ON bps.geo_location_id = gl_kab.geo_location_id
 AND bps.code_system = 'ID_BPS_WILKERSTAT'
 AND bps.effective_period @> ref_data.fn_current_business_date('ID')
LEFT JOIN ref_data.geo_external_code_mappings slik
  ON slik.geo_location_id = gl_kab.geo_location_id
 AND slik.code_system = 'ID_OJK_SLIK_DATI2'
 AND slik.effective_period @> ref_data.fn_current_business_date('ID')
WHERE pa.jurisdiction_code = 'ID'
  AND pa.is_active = TRUE;

GRANT SELECT ON reporting.v_id_customer_slik_geography TO app_core_runtime, service_role, postgres;

-- 4.5 Refactor Slice 010 Triggers (4-Lens Status, Fatwa 153/2022 Qimah, Policy-Driven Wa'd/PO/Wakalah/Appraisal!)
ALTER TABLE origination.financing_applications
    ADD COLUMN IF NOT EXISTS sharia_validity_status         TEXT NOT NULL DEFAULT 'PRE_AKAD' CHECK (sharia_validity_status IN ('PRE_AKAD', 'SAHIH', 'MAWQUF', 'FASID', 'BATIL')),
    ADD COLUMN IF NOT EXISTS validity_transition_cause_code TEXT,
    ADD COLUMN IF NOT EXISTS legal_status                   TEXT NOT NULL DEFAULT 'DRAFT' CHECK (legal_status IN ('DRAFT', 'REVIEW', 'SIGNED_BINDING', 'EXECUTED', 'VOIDED', 'TERMINATED')),
    ADD COLUMN IF NOT EXISTS financial_status               TEXT NOT NULL DEFAULT 'OFF_BALANCE' CHECK (financial_status IN ('OFF_BALANCE', 'COMMITTED', 'ON_BALANCE_LIVE', 'SETTLED', 'WRITTEN_OFF')),
    ADD COLUMN IF NOT EXISTS admin_status                   TEXT NOT NULL DEFAULT 'OPEN' CHECK (admin_status IN ('OPEN', 'PENDING_APPROVAL', 'ON_HOLD', 'CLOSED', 'ARCHIVED')),
    ADD COLUMN IF NOT EXISTS qimah_haliyyah_minor           BIGINT,
    ADD COLUMN IF NOT EXISTS qimah_ismiyyah_minor           BIGINT;

ALTER TABLE origination.financing_applications
    DROP CONSTRAINT IF EXISTS chk_app_qimah_bounds,
    ADD CONSTRAINT chk_app_qimah_bounds CHECK (
        (qimah_haliyyah_minor IS NULL AND qimah_ismiyyah_minor IS NULL)
        OR (qimah_haliyyah_minor > 0 AND qimah_ismiyyah_minor >= qimah_haliyyah_minor)
    );

CREATE OR REPLACE FUNCTION origination.fn_assert_application_sharia_operable(p_application_id UUID)
RETURNS origination.financing_applications
LANGUAGE plpgsql
STABLE
SET search_path = origination, pg_catalog
AS $$
DECLARE v_app origination.financing_applications%ROWTYPE;
BEGIN
    SELECT * INTO v_app FROM origination.financing_applications WHERE application_id = p_application_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'APPLICATION_NOT_FOUND: %', p_application_id;
    END IF;
    IF v_app.sharia_validity_status IN ('BATIL', 'FASID')
       OR v_app.lifecycle_stage IN ('REJECTED', 'WITHDRAWN', 'EXPIRED') THEN
        RAISE EXCEPTION 'SHARIA_APP_NON_OPERABLE: application % (validity=%, stage=%) cannot issue or advance Wa''d, PO, Wakalah, or Lot.',
            v_app.application_no, v_app.sharia_validity_status, v_app.lifecycle_stage;
    END IF;
    RETURN v_app;
END;
$$;

CREATE OR REPLACE FUNCTION origination.fn_guard_application()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = origination, ref_data, product_factory, security_iam, extensions, pg_catalog
AS $$
DECLARE
    v_prod    product_factory.financing_products%ROWTYPE;
    v_jur     TEXT;
    v_profile TEXT;
BEGIN
    SELECT org_path, jurisdiction_code, sharia_policy_profile_code
    INTO NEW.home_org_path, v_jur, v_profile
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

    IF TG_OP = 'INSERT' AND NEW.sharia_validity_status <> 'PRE_AKAD' THEN
        RAISE EXCEPTION 'INVALID_INITIAL_SHARIA_STATUS: new application must start in PRE_AKAD (got %).', NEW.sharia_validity_status;
    END IF;

    IF TG_OP = 'UPDATE' AND NEW.sharia_validity_status <> OLD.sharia_validity_status THEN
        IF OLD.sharia_validity_status = 'BATIL' THEN
            RAISE EXCEPTION 'SHARIA_BATIL_ABSORBING: BATIL application % can never transition to %.', OLD.application_no, NEW.sharia_validity_status;
        END IF;
        IF NOT EXISTS (
            SELECT 1 FROM ref_data.sharia_validity_transitions svt
            WHERE svt.profile_code = v_profile
              AND svt.from_status = OLD.sharia_validity_status
              AND svt.to_status = NEW.sharia_validity_status
              AND svt.cause_code = COALESCE(NEW.validity_transition_cause_code, 'STANDARD_EXECUTION')
              AND svt.is_allowed = TRUE
        ) THEN
            RAISE EXCEPTION 'SHARIA_VALIDITY_TRANSITION_FORBIDDEN: % -> % (cause=%) blocked under profile %.',
                OLD.sharia_validity_status, NEW.sharia_validity_status, COALESCE(NEW.validity_transition_cause_code, 'STANDARD_EXECUTION'), v_profile;
        END IF;
    END IF;

    IF NEW.sharia_validity_status IN ('BATIL', 'FASID')
       AND NEW.lifecycle_stage IN ('PROMISE_WAD_ISSUED', 'PRECONDITION_FULFILLMENT', 'READY_FOR_AKAD', 'CONVERTED_TO_CONTRACT') THEN
        RAISE EXCEPTION 'SHARIA_INVALID_APP_STAGE_BLOCKED: application in % status cannot enter stage %.',
            NEW.sharia_validity_status, NEW.lifecycle_stage;
    END IF;

    IF NEW.lifecycle_stage = 'CONVERTED_TO_CONTRACT' AND NEW.sharia_validity_status <> 'SAHIH' THEN
        RAISE EXCEPTION 'AKAD_REQUIRES_SAHIH_STATUS: CONVERTED_TO_CONTRACT requires sharia_validity_status = SAHIH (currently %).',
            NEW.sharia_validity_status;
    END IF;

    IF NEW.jurisdiction_code = 'ID' AND NEW.sharia_contract_type = 'MURABAHA'
       AND NEW.lifecycle_stage IN ('READY_FOR_AKAD', 'CONVERTED_TO_CONTRACT')
       AND (NEW.qimah_haliyyah_minor IS NULL OR NEW.qimah_ismiyyah_minor IS NULL) THEN
        RAISE EXCEPTION 'FATWA_153_2022_QIMAH_REQUIRED: ID Murabaha at % requires qimah_haliyyah_minor and qimah_ismiyyah_minor.', NEW.lifecycle_stage;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        NEW.version := OLD.version + 1;
        NEW.updated_at := clock_timestamp();
    END IF;
    RETURN NEW;
END;
$$;

ALTER TABLE origination.application_counter_values
    ADD COLUMN IF NOT EXISTS asset_class_code TEXT REFERENCES ref_data.sharia_asset_classifications(asset_class_code) ON DELETE RESTRICT;

DO $$
DECLARE v_con TEXT;
BEGIN
    FOR v_con IN
        SELECT conname FROM pg_constraint
        WHERE conrelid = 'origination.application_counter_values'::regclass
          AND contype = 'c' AND pg_get_constraintdef(oid) LIKE '%madhhab_rule_set%'
    LOOP
        EXECUTE format('ALTER TABLE origination.application_counter_values DROP CONSTRAINT %I;', v_con);
    END LOOP;
END;
$$;

ALTER TABLE origination.application_counter_values
    ADD CONSTRAINT chk_counter_val_madhhab_rule_set CHECK (
        madhhab_rule_set IN (
            'ID_DSN_MUI', 'MY_BNM_SAC', 'SA_SAMA_HANBALI', 'BH_AAOIFI',
            'CLASSICAL_HANAFI', 'CLASSICAL_MALIKI', 'CLASSICAL_SHAFII', 'CLASSICAL_HANBALI',
            'ID_DSN_MUI_SHAFII', 'AAOIFI_STANDARD', 'HANAFI_CLASSICAL', 'MALIKI_CLASSICAL'
        )
    );

CREATE OR REPLACE FUNCTION origination.fn_guard_counter_values()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = origination, product_factory, ref_data, pg_catalog
AS $$
DECLARE
    v_app      origination.financing_applications%ROWTYPE;
    v_prod     product_factory.financing_products%ROWTYPE;
    v_asset    ref_data.sharia_asset_classifications%ROWTYPE;
    v_fiat_cls TEXT;
    v_ex       RECORD;
    v_pol      RECORD;
    v_biz_date DATE;
BEGIN
    SELECT * INTO v_app FROM origination.financing_applications WHERE application_id = COALESCE(NEW.application_id, OLD.application_id);
    IF TG_OP IN ('UPDATE', 'DELETE') THEN
        IF v_app.lifecycle_stage <> 'PRE_CONTRACT_NEGOTIATION'
           OR EXISTS (SELECT 1 FROM origination.contract_promises_wad w WHERE w.application_id = v_app.application_id AND w.status IN ('ISSUED', 'FULFILLED_BY_AKAD')) THEN
            RAISE EXCEPTION 'COUNTER_VALUES_FROZEN: cannot % counter-values after Stage 1 / ISSUED Wa''d for application %.', TG_OP, v_app.application_no;
        END IF;
        IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
    END IF;

    NEW.madhhab_rule_set := ref_data.fn_normalize_policy_profile_code(NEW.madhhab_rule_set);
    NEW.asset_class_code := COALESCE(NEW.asset_class_code, CASE NEW.subject_matter_class
        WHEN 'AYN_ASSET'             THEN 'NON_RIBAWI_TANGIBLE'
        WHEN 'MANFAAH_SERVICE'       THEN 'USUFRUCT_MANFAAH'
        WHEN 'DHIMMAH_OBLIGATION'    THEN 'DEBT_RECEIVABLE_DAYN'
        WHEN 'SHIRKAH_PARTICIPATORY' THEN 'EQUITY_SHARE_HALAL'
    END);

    SELECT * INTO v_prod FROM product_factory.financing_products WHERE product_id = v_app.product_id;
    IF NEW.subject_matter_class <> v_prod.subject_matter_class
       OR NEW.required_precondition_mode <> v_prod.precondition_mode
       OR NEW.currency_code <> v_prod.currency_code THEN
        RAISE EXCEPTION 'COUNTER_VALUES_PRODUCT_MISMATCH: counter-values must match product % Fiqh specs.', v_prod.product_code;
    END IF;

    SELECT * INTO v_asset FROM ref_data.sharia_asset_classifications WHERE asset_class_code = NEW.asset_class_code;
    IF v_prod.sharia_contract_type = 'SALAM' AND NOT v_asset.eligible_for_salam THEN
        RAISE EXCEPTION 'SHARIA_ASSET_INELIGIBLE_SALAM: asset % is not eligible for Salam.', NEW.asset_class_code;
    ELSIF v_prod.sharia_contract_type = 'ISTISHNA' AND NOT v_asset.eligible_for_istisna THEN
        RAISE EXCEPTION 'SHARIA_ASSET_INELIGIBLE_ISTISHNA: asset % is not eligible for Istishna.', NEW.asset_class_code;
    ELSIF v_prod.sharia_contract_type = 'TAWARRUQ' AND NOT v_asset.eligible_for_tawarruq THEN
        RAISE EXCEPTION 'SHARIA_ASSET_INELIGIBLE_TAWARRUQ: asset % is not eligible for Tawarruq.', NEW.asset_class_code;
    END IF;

    SELECT asset_class_code INTO v_fiat_cls
    FROM ref_data.sharia_asset_classifications
    WHERE linked_currency_code = NEW.currency_code
    LIMIT 1;

    IF v_fiat_cls IS NOT NULL AND v_prod.sharia_contract_type IN ('MURABAHA', 'MUTAJARA', 'TAWARRUQ', 'SALAM', 'ISTISHNA') THEN
        SELECT * INTO v_ex FROM ref_data.evaluate_asset_exchange_rules(NEW.madhhab_rule_set, NEW.asset_class_code, v_fiat_cls);
        IF NOT v_ex.exchange_permitted OR NOT v_ex.credit_sale_allowed THEN
            RAISE EXCEPTION 'SHARIA_RIBAWI_CREDIT_BLOCKED: % vs % disallowed for deferred % under % (%).',
                NEW.asset_class_code, v_fiat_cls, v_prod.sharia_contract_type, NEW.madhhab_rule_set, v_ex.ruling_reason;
        END IF;
        IF v_ex.requires_policy_rule = 'DEFERRED_GOLD_SALE' THEN
            v_biz_date := ref_data.fn_current_business_date(v_app.jurisdiction_code);
            SELECT * INTO v_pol FROM ref_data.evaluate_sharia_policy(
                NEW.madhhab_rule_set, 'DEFERRED_GOLD_SALE', v_biz_date,
                COALESCE(v_app.five_c_assessment_json, '{}'::jsonb)
            );
            IF NOT COALESCE(v_pol.is_compliant, FALSE) THEN
                RAISE EXCEPTION 'SHARIA_DEFERRED_GOLD_POLICY_FAILED: % rejected deferred gold sale (guards=%).',
                    NEW.madhhab_rule_set, v_pol.failed_guards;
            END IF;
        END IF;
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

CREATE OR REPLACE FUNCTION origination.fn_sync_qimah_from_counter_values()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = origination, pg_catalog
AS $$
BEGIN
    IF NEW.disclosed_cost_minor IS NOT NULL AND NEW.total_price_minor IS NOT NULL THEN
        UPDATE origination.financing_applications
        SET qimah_haliyyah_minor = NEW.disclosed_cost_minor,
            qimah_ismiyyah_minor = NEW.total_price_minor
        WHERE application_id = NEW.application_id;
    END IF;
    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_counter_values_sync_qimah ON origination.application_counter_values;
CREATE TRIGGER trg_counter_values_sync_qimah
    AFTER INSERT OR UPDATE OF disclosed_cost_minor, total_price_minor ON origination.application_counter_values
    FOR EACH ROW EXECUTE FUNCTION origination.fn_sync_qimah_from_counter_values();

DO $$
DECLARE v_con TEXT;
BEGIN
    FOR v_con IN
        SELECT conname FROM pg_constraint
        WHERE conrelid = 'origination.contract_promises_wad'::regclass
          AND contype = 'c'
          AND (pg_get_constraintdef(oid) LIKE '%promise_kind%' OR conname = 'chk_wad_no_bilateral_binding')
    LOOP
        EXECUTE format('ALTER TABLE origination.contract_promises_wad DROP CONSTRAINT %I;', v_con);
    END LOOP;
END;
$$;

ALTER TABLE origination.contract_promises_wad
    ADD CONSTRAINT chk_wad_promise_kind CHECK (
        promise_kind IN ('WAD_PURCHASE_MPO', 'WAD_IMBT_TITLE_TRANSFER', 'WAD_MMQ_UNIT_BUYOUT', 'WAD_LEASE_ORDER', 'WAD_FX_HEDGING_TAHAWWUTH')
    );

CREATE OR REPLACE FUNCTION origination.fn_guard_wad_immutability()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = origination, ref_data, pg_catalog
AS $$
DECLARE
    v_app     origination.financing_applications%ROWTYPE;
    v_profile TEXT;
    v_pol     RECORD;
BEGIN
    v_app := origination.fn_assert_application_sharia_operable(NEW.application_id);
    NEW.madhhab_basis := ref_data.fn_normalize_policy_profile_code(NEW.madhhab_basis);

    SELECT sharia_policy_profile_code INTO v_profile
    FROM ref_data.offices WHERE office_code = v_app.office_code;

    SELECT * INTO v_pol FROM ref_data.evaluate_sharia_policy(
        COALESCE(NEW.madhhab_basis, v_profile),
        'WAD_MUWAADAH',
        ref_data.fn_current_business_date(v_app.jurisdiction_code),
        jsonb_build_object(
            'promise_structure', NEW.promise_structure,
            'promise_kind',      NEW.promise_kind,
            'bindingness_mode',  NEW.bindingness_mode
        )
    );
    IF NOT COALESCE(v_pol.is_compliant, FALSE) THEN
        RAISE EXCEPTION 'SHARIA_WAD_POLICY_VIOLATION: % rejected promise (% / % / %) — %.',
            NEW.madhhab_basis, NEW.promise_structure, NEW.promise_kind, NEW.bindingness_mode, v_pol.failed_guards
            USING ERRCODE = 'check_violation';
    END IF;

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

ALTER TABLE trade_asset.purchase_orders
    ADD COLUMN IF NOT EXISTS sharia_condition_evidence JSONB NOT NULL DEFAULT '{}'::jsonb;

ALTER TABLE trade_asset.purchase_orders
    DROP CONSTRAINT IF EXISTS chk_po_evidence_obj,
    ADD CONSTRAINT chk_po_evidence_obj CHECK (pg_catalog.jsonb_typeof(sharia_condition_evidence) = 'object');

CREATE OR REPLACE FUNCTION trade_asset.fn_guard_purchase_order()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = trade_asset, ref_data, party, origination, security_iam, platform_ops, extensions, pg_catalog
AS $$
DECLARE
    v_jur     TEXT;
    v_profile TEXT;
    v_sup     party.parties%ROWTYPE;
    v_app     origination.financing_applications%ROWTYPE;
    v_ver     TEXT;
    v_pol     RECORD;
BEGIN
    SELECT org_path, jurisdiction_code, sharia_policy_profile_code
    INTO NEW.home_org_path, v_jur, v_profile
    FROM ref_data.offices WHERE office_code = NEW.office_code;

    IF NOT FOUND OR v_jur <> NEW.jurisdiction_code THEN
        RAISE EXCEPTION 'PO_OFFICE_JURISDICTION_MISMATCH: % / %', NEW.office_code, NEW.jurisdiction_code;
    END IF;

    SELECT * INTO v_sup FROM party.parties WHERE party_id = NEW.supplier_party_id;
    IF v_sup.kyc_status <> 'ACTIVE'
       OR NOT (v_sup.party_roles && ARRAY['SUPPLIER', 'VENDOR', 'COMMERCIAL_SUPPLIER', 'COMMODITY_EXCHANGE_OPERATOR']::TEXT[]) THEN
        RAISE EXCEPTION 'INVALID_SUPPLIER: supplier % must be ACTIVE with SUPPLIER/VENDOR/COMMERCIAL_SUPPLIER/COMMODITY_EXCHANGE_OPERATOR role.', NEW.supplier_party_id;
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
        v_app := origination.fn_assert_application_sharia_operable(NEW.application_id);
        IF NEW.supplier_party_id = v_app.applicant_party_id
           OR party.fn_is_related_beneficial_owner(v_app.applicant_party_id, NEW.supplier_party_id, 3333) THEN
            IF v_app.sharia_contract_type = 'MURABAHA' THEN
                RAISE EXCEPTION 'SHARIA_BAI_AL_INAH_FORBIDDEN: PO supplier % equals or is >=33.33%% owned by applicant %.',
                    NEW.supplier_party_id, v_app.applicant_party_id;
            END IF;
            SELECT * INTO v_pol FROM ref_data.evaluate_sharia_policy(
                v_profile, 'BAI_AL_INAH', ref_data.fn_current_business_date(NEW.jurisdiction_code),
                NEW.sharia_condition_evidence || jsonb_build_object(
                    'leg1_seller_id', NEW.supplier_party_id::TEXT,
                    'applicant_party_id', v_app.applicant_party_id::TEXT
                )
            );
            IF NOT COALESCE(v_pol.is_compliant, FALSE) OR NOT platform_ops.fn_approval_ticket_is_approved(NEW.approval_ticket_id) THEN
                RAISE EXCEPTION 'SHARIA_BAI_AL_INAH_FORBIDDEN: profile % rejected Inah PO (guards=%).', v_profile, v_pol.failed_guards;
            END IF;
        END IF;

        IF security_iam.fn_staff_is_self_dealing_party(NEW.created_by_staff_id, v_app.applicant_party_id) THEN
            RAISE EXCEPTION 'SELF_DEALING_APP_BLOCKED: staff % cannot issue PO for own/related applicant %.', NEW.created_by_staff_id, v_app.applicant_party_id;
        END IF;
    END IF;

    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION trade_asset.fn_guard_wakalah_mandate()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = trade_asset, ref_data, origination, product_factory, party, extensions, pg_catalog
AS $$
DECLARE
    v_jur TEXT;
    v_app origination.financing_applications%ROWTYPE;
    v_max INT;
BEGIN
    SELECT org_path, jurisdiction_code INTO NEW.home_org_path, v_jur
    FROM ref_data.offices WHERE office_code = NEW.office_code;
    IF NOT FOUND OR v_jur <> NEW.jurisdiction_code THEN
        RAISE EXCEPTION 'WAKALAH_OFFICE_MISMATCH: % / %', NEW.office_code, NEW.jurisdiction_code;
    END IF;

    v_app := origination.fn_assert_application_sharia_operable(NEW.application_id);
    SELECT wakalah_max_days INTO v_max FROM product_factory.financing_products WHERE product_id = v_app.product_id;

    IF NEW.jurisdiction_code = 'ID' AND NEW.sla_days > LEAST(COALESCE(v_max, 15), 15) THEN
        RAISE EXCEPTION 'OJK_WAKALAH_SLA_EXCEEDED: ID Wakalah SLA % days exceeds statutory 15-day maximum.', NEW.sla_days;
    ELSIF v_max IS NOT NULL AND NEW.sla_days > v_max THEN
        RAISE EXCEPTION 'PRODUCT_WAKALAH_SLA_EXCEEDED: SLA % days exceeds product max %.', NEW.sla_days, v_max;
    END IF;

    IF NEW.status IN ('FUNDS_RELEASED_TO_AGENT', 'RECEIPT_VERIFIED_QABDH') AND NEW.supplier_party_id IS NULL THEN
        RAISE EXCEPTION 'WAKALAH_SUPPLIER_REQUIRED: supplier_party_id cannot be NULL when status is %.', NEW.status;
    END IF;

    IF NEW.supplier_party_id IS NOT NULL THEN
        IF NEW.agent_party_id = NEW.supplier_party_id THEN
            RAISE EXCEPTION 'SHARIA_WAKIL_SELF_PURCHASE_FORBIDDEN: Wakalah agent % cannot purchase from himself.', NEW.agent_party_id;
        END IF;
        IF NEW.supplier_party_id = v_app.applicant_party_id
           OR party.fn_is_related_beneficial_owner(v_app.applicant_party_id, NEW.supplier_party_id, 3333) THEN
            RAISE EXCEPTION 'SHARIA_BAI_AL_INAH_FORBIDDEN: Wakalah supplier % cannot equal or be >=33.33%% owned by applicant %.',
                NEW.supplier_party_id, v_app.applicant_party_id;
        END IF;
    END IF;

    IF NEW.status = 'RECEIPT_VERIFIED_QABDH'
       AND (NEW.invoice_doc_id IS NULL OR NEW.qabdh_evidence_doc_id IS NULL OR NEW.verified_by_staff_id IS NULL) THEN
        RAISE EXCEPTION 'WAKALAH_QABDH_EVIDENCE_REQUIRED: RECEIPT_VERIFIED_QABDH requires invoice_doc_id, qabdh_evidence_doc_id, and verified_by_staff_id.';
    END IF;
    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION trade_asset.fn_guard_inventory_lot()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = trade_asset, origination, pg_catalog
AS $$
BEGIN
    IF NEW.bound_application_id IS NOT NULL THEN
        PERFORM origination.fn_assert_application_sharia_operable(NEW.bound_application_id);
    END IF;
    IF TG_OP = 'UPDATE' AND OLD.bound_application_id IS NOT NULL
       AND NEW.bound_application_id IS DISTINCT FROM OLD.bound_application_id THEN
        RAISE EXCEPTION 'CROSS_APPLICATION_LOT_THEFT_FORBIDDEN: lot % is bound to application % and cannot be reassigned to %.',
            OLD.lot_no, OLD.bound_application_id, NEW.bound_application_id;
    END IF;
    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_lots_guard ON trade_asset.asset_inventory_lots;
CREATE TRIGGER trg_lots_guard
    BEFORE INSERT OR UPDATE ON trade_asset.asset_inventory_lots
    FOR EACH ROW EXECUTE FUNCTION trade_asset.fn_guard_inventory_lot();

CREATE OR REPLACE FUNCTION origination.fn_guard_channel()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = origination, ref_data, party, extensions, pg_catalog
AS $$
DECLARE v_kyc TEXT; v_roles TEXT[]; v_jur TEXT;
BEGIN
    SELECT org_path, jurisdiction_code INTO NEW.coverage_org_path, v_jur
    FROM ref_data.offices WHERE office_code = NEW.coverage_office_code;
    IF NOT FOUND OR v_jur <> NEW.jurisdiction_code THEN
        RAISE EXCEPTION 'CHANNEL_OFFICE_JURISDICTION_MISMATCH: % / %', NEW.coverage_office_code, NEW.jurisdiction_code;
    END IF;
    SELECT kyc_status, party_roles INTO v_kyc, v_roles FROM party.parties WHERE party_id = NEW.party_id;
    IF v_kyc <> 'ACTIVE' OR NOT (v_roles && ARRAY['SUPPLIER', 'VENDOR', 'COMMERCIAL_SUPPLIER', 'CHANNEL_PARTNER']::TEXT[]) THEN
        RAISE EXCEPTION 'INVALID_CHANNEL_PARTY: party % must be ACTIVE with SUPPLIER/VENDOR/COMMERCIAL_SUPPLIER/CHANNEL_PARTNER role.', NEW.party_id;
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION collateral.fn_guard_and_sync_appraisal()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = collateral, party, pg_catalog
AS $$
DECLARE v_asset collateral.collateral_assets%ROWTYPE;
BEGIN
    SELECT * INTO v_asset FROM collateral.collateral_assets WHERE collateral_id = NEW.collateral_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'COLLATERAL_NOT_FOUND: %', NEW.collateral_id;
    END IF;
    IF v_asset.currency_code <> NEW.currency_code THEN
        RAISE EXCEPTION 'APPRAISAL_CURRENCY_MISMATCH: appraisal % <> asset %', NEW.currency_code, v_asset.currency_code;
    END IF;
    IF v_asset.jurisdiction_code = 'ID'
       AND NEW.currency_code = 'IDR'
       AND NEW.market_value_minor >= 500000000000
       AND NEW.appraisal_kind <> 'EXTERNAL_KJPP' THEN
        RAISE EXCEPTION 'KJPP_EXTERNAL_APPRAISAL_REQUIRED: ID collateral valued at % minor units (>= Rp 5B) requires EXTERNAL_KJPP appraisal.', NEW.market_value_minor;
    END IF;
    IF NEW.appraisal_kind = 'EXTERNAL_KJPP' THEN
        IF NOT EXISTS (
            SELECT 1 FROM party.parties p
            WHERE p.party_id = NEW.external_kjpp_party_id
              AND p.kyc_status = 'ACTIVE'
              AND p.party_roles && ARRAY['APPRAISER_KJPP', 'INDEPENDENT_APPRAISER']::TEXT[]
        ) THEN
            RAISE EXCEPTION 'INVALID_EXTERNAL_APPRAISER: party % must be ACTIVE with APPRAISER_KJPP or INDEPENDENT_APPRAISER role.',
                NEW.external_kjpp_party_id;
        END IF;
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

-- ============================================================================
-- SECTION 5: SCHEMA #18 `market_intel` (Tier T0.5 — 4 Lean Tables + Anti-Demo RLS!)
-- ============================================================================

CREATE TABLE IF NOT EXISTS market_intel.data_sources (
    source_code       TEXT PRIMARY KEY CHECK (source_code ~ '^[A-Z0-9_]+$'),
    jurisdiction_code TEXT REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    provider_kind     TEXT NOT NULL CHECK (provider_kind IN (
                          'CENTRAL_BANK', 'BULLION_BENCHMARK', 'STOCK_EXCHANGE',
                          'STATISTICS_BUREAU', 'PROPERTY_REGISTRY', 'RESEARCH_SANDBOX'
                      )),
    source_trust_tier TEXT NOT NULL CHECK (source_trust_tier IN (
                          'OFFICIAL_REGULATOR', 'EXCHANGE_PRIMARY', 'LICENSED_VENDOR',
                          'SCRAPED_VERIFIED', 'DEMO_SYNTHETIC'
                      )),
    display_name      TEXT NOT NULL,
    non_secret_config JSONB NOT NULL DEFAULT '{}'::jsonb,
    is_active         BOOLEAN NOT NULL DEFAULT TRUE,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_no_secret_keys CHECK (
        pg_catalog.jsonb_typeof(non_secret_config) = 'object'
        AND NOT pg_catalog.jsonb_path_exists(
            non_secret_config,
            'strict $.** ? (@.type() == "object").keyvalue() ? (@.key like_regex "(password|passwd|token|api[_-]?key|secret|authorization|bearer|private[_-]?key|credential)" flag "i")'
        )
    )
);

COMMENT ON TABLE market_intel.data_sources IS
    'سجل مصادر البيانات السوقية الخارجية (Schema #18 — T0.5): يصنّف الموثوقية (OFFICIAL_REGULATOR مقابل DEMO_SYNTHETIC لمؤسسة RANDA) ويحظر حفظ أي مفاتيح سرية أو كلمات مرور في أي مستوى متداخل داخل JSONB.';

INSERT INTO market_intel.data_sources (source_code, jurisdiction_code, provider_kind, source_trust_tier, display_name) VALUES
    ('ANTAM_GOLD_ID',        'ID', 'BULLION_BENCHMARK', 'EXCHANGE_PRIMARY',   'PT Antam Logam Mulia Official IDR/Gram Gold Reference'),
    ('BI_JISDOR_ID',         'ID', 'CENTRAL_BANK',      'OFFICIAL_REGULATOR', 'Bank Indonesia JISDOR Official FX Spot Fixing'),
    ('IDX_ISSI_OJK_ID',      'ID', 'STOCK_EXCHANGE',    'OFFICIAL_REGULATOR', 'IDX / OJK Daftar Efek Syariah (POJK 8/2025)'),
    ('BPS_STATISTICS_ID',    'ID', 'STATISTICS_BUREAU', 'OFFICIAL_REGULATOR', 'Badan Pusat Statistik (BPS) Regional Macro & PDRB'),
    ('MALANG_NJOP_REF',      'ID', 'PROPERTY_REGISTRY', 'SCRAPED_VERIFIED',   'Malang Raya Land Benchmark & NJOP Reference'),
    ('RANDA_DEMO_SYNTHETIC', 'ID', 'RESEARCH_SANDBOX',  'DEMO_SYNTHETIC',     'RANDA Foundation Empirical Demo Feed (Blocked in Production Valuation)')
ON CONFLICT (source_code) DO NOTHING;

CREATE TABLE IF NOT EXISTS market_intel.price_quotes (
    quote_id            BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_code         TEXT NOT NULL REFERENCES market_intel.data_sources(source_code) ON DELETE RESTRICT,
    asset_class_code    TEXT NOT NULL REFERENCES ref_data.sharia_asset_classifications(asset_class_code) ON DELETE RESTRICT,
    quote_currency_code TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    priced_unit_code    TEXT NOT NULL CHECK (priced_unit_code IN (
                            'GRAM', 'TROY_OZ', 'KG', 'METRIC_TON',
                            'BARREL', 'SHARE_UNIT', 'PAR_100', 'CURRENCY_UNIT'
                        )),
    quote_side          TEXT NOT NULL DEFAULT 'OFFICIAL_FIXING' CHECK (quote_side IN ('BID', 'ASK', 'MID', 'OFFICIAL_FIXING')),
    price_minor         BIGINT NOT NULL CHECK (price_minor > 0),
    unit_scale_exponent SMALLINT NOT NULL DEFAULT 0 CHECK (unit_scale_exponent BETWEEN -6 AND 6),
    effective_ts        TIMESTAMPTZ NOT NULL,
    quote_date          DATE NOT NULL,
    ingested_by_ref     TEXT,
    source_doc_sha256   CHAR(64),
    created_at          TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (source_code, asset_class_code, quote_currency_code, priced_unit_code, quote_side, effective_ts)
);

COMMENT ON TABLE market_intel.price_quotes IS
    'سجل أسعار السوق الفورية الإلحاقي (BIGINT بوحدات صريحة GRAM/TROY_OZ لمنع خطأ 31.1×): يغذّي حساب نصاب الزكاة 85g وتقييم الرهن والسبائك وأسعار الصرف.';

CREATE INDEX IF NOT EXISTS idx_price_quotes_lookup
    ON market_intel.price_quotes (asset_class_code, quote_currency_code, priced_unit_code, quote_side, effective_ts DESC);

CREATE OR REPLACE FUNCTION market_intel.fn_block_quote_mutation()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = market_intel, pg_catalog AS $$
BEGIN
    RAISE EXCEPTION 'NO_AUDIT_ERASURE: % on market_intel.% is strictly forbidden.', TG_OP, TG_TABLE_NAME;
END;
$$;

DROP TRIGGER IF EXISTS trg_price_quotes_ao ON market_intel.price_quotes;
CREATE TRIGGER trg_price_quotes_ao
    BEFORE UPDATE OR DELETE ON market_intel.price_quotes
    FOR EACH ROW EXECUTE FUNCTION market_intel.fn_block_quote_mutation();

CREATE TABLE IF NOT EXISTS market_intel.security_sharia_screenings (
    screening_id                        BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_code                         TEXT NOT NULL REFERENCES market_intel.data_sources(source_code) ON DELETE RESTRICT,
    profile_code                        TEXT NOT NULL REFERENCES ref_data.sharia_policy_profiles(profile_code) ON DELETE RESTRICT,
    asset_class_code                    TEXT NOT NULL REFERENCES ref_data.sharia_asset_classifications(asset_class_code) ON DELETE RESTRICT,
    security_ticker                     TEXT NOT NULL CHECK (char_length(trim(security_ticker)) >= 2),
    isin_code                           TEXT,
    as_of_date                          DATE NOT NULL,
    interest_debt_bps                   INT NOT NULL CHECK (interest_debt_bps BETWEEN 0 AND 100000),
    interest_cash_bps                   INT NOT NULL CHECK (interest_cash_bps BETWEEN 0 AND 100000),
    non_halal_rev_bps                   INT NOT NULL CHECK (non_halal_rev_bps BETWEEN 0 AND 100000),
    tangible_asset_bps                  INT CHECK (tangible_asset_bps IS NULL OR tangible_asset_bps BETWEEN 0 AND 100000),
    purification_bps                    INT NOT NULL DEFAULT 0 CHECK (purification_bps BETWEEN 0 AND 10000),
    has_face_value_purchase_undertaking BOOLEAN NOT NULL DEFAULT FALSE,
    true_sale_risk_transfer             BOOLEAN NOT NULL DEFAULT TRUE,
    is_compliant_pre_ss62               BOOLEAN NOT NULL,
    is_compliant_ss62                   BOOLEAN NOT NULL,
    created_at                          TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (source_code, profile_code, security_ticker, as_of_date),
    CONSTRAINT chk_ss62_sukuk_coherence CHECK (
        NOT (is_compliant_ss62 = TRUE AND (has_face_value_purchase_undertaking = TRUE OR true_sale_risk_transfer = FALSE))
    )
);

COMMENT ON TABLE market_intel.security_sharia_screenings IS
    'نتائج الفحص الشرعي للأسهم والصكوك بنقاط الأساس الصحيحة (bps): تمنع التناقض المنطقي في علمَي AAOIFI SS 62 (لا يُوسَم الصك متوافقاً مع SS 62 إذا كان فيه تعهد شراء بالقيمة الاسمية أو غاب نقل المخاطر الحقيقي).';

CREATE TABLE IF NOT EXISTS market_intel.geo_property_and_macro_indicators (
    indicator_id     BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_code      TEXT NOT NULL REFERENCES market_intel.data_sources(source_code) ON DELETE RESTRICT,
    geo_location_id  BIGINT NOT NULL REFERENCES ref_data.geo_locations(geo_location_id) ON DELETE RESTRICT,
    indicator_kind   TEXT NOT NULL CHECK (indicator_kind IN (
                         'LAND_PRICE_SQM_NJOP', 'LAND_PRICE_SQM_MARKET',
                         'BPS_PDRB_GROWTH_BPS', 'BPS_INFLATION_YOY_BPS', 'BPS_UNEMPLOYMENT_BPS'
                     )),
    segment_code     TEXT NOT NULL DEFAULT 'ALL' CHECK (segment_code ~ '^[A-Z0-9_]+$'),
    currency_code    TEXT REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    amount_minor     BIGINT CHECK (amount_minor IS NULL OR amount_minor > 0),
    rate_bps         INT CHECK (rate_bps IS NULL OR rate_bps BETWEEN -50000 AND 100000),
    effective_period DATERANGE NOT NULL CHECK (NOT isempty(effective_period)),
    created_at       TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_macro_payload_xor CHECK (
        (amount_minor IS NOT NULL AND currency_code IS NOT NULL AND rate_bps IS NULL)
        OR (rate_bps IS NOT NULL AND amount_minor IS NULL AND currency_code IS NULL)
    ),
    CONSTRAINT excl_geo_macro_period EXCLUDE USING GIST (
        source_code WITH =,
        geo_location_id WITH =,
        indicator_kind WITH =,
        segment_code WITH =,
        effective_period WITH &&
    )
);

COMMENT ON TABLE market_intel.geo_property_and_macro_indicators IS
    'مؤشرات أسعار الأراضي (NJOP/السوقي لكل متر مربع بمالانغ رايا) والبيانات الاقتصادية الكلية (BPS PDRB والتضخم) مربوطةً بالشجرة الجغرافية ref_data.geo_locations بلا تداخل زمني.';

INSERT INTO market_intel.price_quotes (
    source_code, asset_class_code, quote_currency_code, priced_unit_code, quote_side,
    price_minor, unit_scale_exponent, effective_ts, quote_date, ingested_by_ref
) VALUES (
    'ANTAM_GOLD_ID', 'GOLD_BULLION_24K', 'IDR', 'GRAM', 'OFFICIAL_FIXING',
    155000000, 0, TIMESTAMPTZ '2026-12-25 02:00:00+00', DATE '2026-12-25', 'SLICE_010B_SEED'
) ON CONFLICT DO NOTHING;

INSERT INTO market_intel.geo_property_and_macro_indicators (
    source_code, geo_location_id, indicator_kind, segment_code, currency_code, amount_minor, effective_period
)
SELECT 'MALANG_NJOP_REF', geo_location_id, 'LAND_PRICE_SQM_NJOP', 'RESIDENTIAL', 'IDR', 450000000, '[2026-01-01,2027-01-01)'::daterange
FROM ref_data.geo_locations WHERE geo_code = 'ID_JI_MLG_DINOYO'
ON CONFLICT DO NOTHING;

INSERT INTO ref_data.system_configurations (config_key, jurisdiction_code, is_enabled, description)
VALUES ('allow-synthetic-market-data', 'GLOBAL', FALSE, 'When FALSE, RESTRICTIVE RLS and valuation helpers hard-block DEMO_SYNTHETIC market_intel sources.')
ON CONFLICT (config_key, jurisdiction_code) DO NOTHING;

CREATE OR REPLACE FUNCTION market_intel.fn_source_allowed_for_runtime(p_source_code TEXT)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = market_intel, ref_data, pg_catalog
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM market_intel.data_sources ds
        WHERE ds.source_code = p_source_code
          AND ds.is_active = TRUE
          AND (
              ds.source_trust_tier <> 'DEMO_SYNTHETIC'
              OR EXISTS (
                  SELECT 1 FROM ref_data.system_configurations sc
                  WHERE sc.config_key = 'allow-synthetic-market-data'
                    AND sc.jurisdiction_code = 'GLOBAL'
                    AND sc.is_enabled = TRUE
              )
          )
    );
$$;

CREATE OR REPLACE FUNCTION market_intel.fn_get_authoritative_price_quote(
    p_asset_class_code    TEXT,
    p_quote_currency_code TEXT,
    p_priced_unit_code    TEXT,
    p_as_of_ts            TIMESTAMPTZ,
    p_max_staleness_hours INT DEFAULT 48,
    p_quote_side          TEXT DEFAULT 'OFFICIAL_FIXING',
    p_allow_synthetic     BOOLEAN DEFAULT FALSE
)
RETURNS TABLE (
    quote_id            BIGINT,
    source_code         TEXT,
    price_minor         BIGINT,
    unit_scale_exponent SMALLINT,
    effective_ts        TIMESTAMPTZ
)
LANGUAGE plpgsql
STABLE
SET search_path = market_intel, pg_catalog
AS $$
BEGIN
    IF p_max_staleness_hours IS NULL OR p_max_staleness_hours <= 0 THEN
        RAISE EXCEPTION 'INVALID_STALENESS_WINDOW: %', p_max_staleness_hours;
    END IF;

    RETURN QUERY
    SELECT q.quote_id, q.source_code, q.price_minor, q.unit_scale_exponent, q.effective_ts
    FROM market_intel.price_quotes q
    JOIN market_intel.data_sources ds ON ds.source_code = q.source_code
    WHERE q.asset_class_code = p_asset_class_code
      AND q.quote_currency_code = p_quote_currency_code
      AND q.priced_unit_code = p_priced_unit_code
      AND q.quote_side = p_quote_side
      AND q.effective_ts <= p_as_of_ts
      AND q.effective_ts >= (p_as_of_ts - pg_catalog.make_interval(hours => p_max_staleness_hours))
      AND ds.is_active = TRUE
      AND (p_allow_synthetic OR ds.source_trust_tier <> 'DEMO_SYNTHETIC')
    ORDER BY q.effective_ts DESC,
             CASE ds.source_trust_tier
                 WHEN 'OFFICIAL_REGULATOR' THEN 1
                 WHEN 'EXCHANGE_PRIMARY'   THEN 2
                 WHEN 'LICENSED_VENDOR'    THEN 3
                 ELSE 9
             END ASC
    LIMIT 1;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'STALE_OR_MISSING_MARKET_QUOTE: no valid % quote for % in %/% within %h of %.',
            p_quote_side, p_asset_class_code, p_quote_currency_code, p_priced_unit_code, p_max_staleness_hours, p_as_of_ts
            USING ERRCODE = 'no_data_found';
    END IF;
END;
$$;

-- Expand early_settlement_policy to support DSN-MUI Fatwa 153/2022 ('IBRA_MANDATORY_153')
ALTER TABLE product_factory.financing_products
    DROP CONSTRAINT IF EXISTS financing_products_early_settlement_policy_check;
ALTER TABLE product_factory.financing_products
    ADD CONSTRAINT financing_products_early_settlement_policy_check
    CHECK (early_settlement_policy IN ('IBRA_DISCRETIONARY', 'IBRA_MANDATORY_153', 'PRO_RATA_RENT', 'PAR_SETTLEMENT'));

-- ============================================================================
-- SECTION 6: UNIVERSAL `ENABLE + FORCE RLS` & FUNCTION PRIVILEGE HARDENING
-- ============================================================================

DO $$
DECLARE t TEXT;
BEGIN
    FOR t IN SELECT tablename FROM pg_tables WHERE schemaname = 'ref_data' LOOP
        EXECUTE format('ALTER TABLE ref_data.%I ENABLE ROW LEVEL SECURITY;', t);
        EXECUTE format('ALTER TABLE ref_data.%I FORCE ROW LEVEL SECURITY;', t);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON ref_data.%I;', t);
        EXECUTE format('CREATE POLICY backend_full_access ON ref_data.%I FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);', t);
        EXECUTE format('DROP POLICY IF EXISTS runtime_read_ref ON ref_data.%I;', t);
        EXECUTE format('CREATE POLICY runtime_read_ref ON ref_data.%I FOR SELECT TO app_core_runtime USING (true);', t);
    END LOOP;

    FOR t IN SELECT tablename FROM pg_tables WHERE schemaname = 'market_intel' LOOP
        EXECUTE format('ALTER TABLE market_intel.%I ENABLE ROW LEVEL SECURITY;', t);
        EXECUTE format('ALTER TABLE market_intel.%I FORCE ROW LEVEL SECURITY;', t);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON market_intel.%I;', t);
        EXECUTE format('CREATE POLICY backend_full_access ON market_intel.%I FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);', t);
        EXECUTE format('DROP POLICY IF EXISTS runtime_read_ref ON market_intel.%I;', t);
        EXECUTE format('CREATE POLICY runtime_read_ref ON market_intel.%I FOR SELECT TO app_core_runtime USING (true);', t);
    END LOOP;
END;
$$;

GRANT SELECT ON ALL TABLES IN SCHEMA ref_data, market_intel TO app_core_runtime;
GRANT ALL ON ALL TABLES IN SCHEMA market_intel TO postgres, service_role;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA ref_data, market_intel, trade_asset TO postgres, service_role;

DO $$
DECLARE t TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY['price_quotes', 'security_sharia_screenings', 'geo_property_and_macro_indicators'] LOOP
        EXECUTE format('DROP POLICY IF EXISTS r_block_synthetic_untrusted ON market_intel.%I;', t);
        EXECUTE format($p$
            CREATE POLICY r_block_synthetic_untrusted ON market_intel.%I
            AS RESTRICTIVE FOR SELECT TO app_core_runtime
            USING ((SELECT market_intel.fn_source_allowed_for_runtime(market_intel.%I.source_code)));
        $p$, t, t);
    END LOOP;
END;
$$;

ALTER TABLE trade_asset.tracked_economic_units ENABLE ROW LEVEL SECURITY;
ALTER TABLE trade_asset.tracked_economic_units FORCE ROW LEVEL SECURITY;
ALTER TABLE trade_asset.juristic_lifecycle_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE trade_asset.juristic_lifecycle_events FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS backend_full_access ON trade_asset.tracked_economic_units;
CREATE POLICY backend_full_access ON trade_asset.tracked_economic_units
FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS r_actor_active ON trade_asset.tracked_economic_units;
CREATE POLICY r_actor_active ON trade_asset.tracked_economic_units
AS RESTRICTIVE FOR ALL TO app_core_runtime
USING ((SELECT security_iam.fn_current_actor_is_active()));

DROP POLICY IF EXISTS r_deny_office ON trade_asset.tracked_economic_units;
CREATE POLICY r_deny_office ON trade_asset.tracked_economic_units
AS RESTRICTIVE FOR ALL TO app_core_runtime
USING (NOT (SELECT security_iam.fn_actor_denied_office(trade_asset.tracked_economic_units.office_code)));

DROP POLICY IF EXISTS p_office_scope ON trade_asset.tracked_economic_units;
CREATE POLICY p_office_scope ON trade_asset.tracked_economic_units
AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (
    EXISTS (
        SELECT 1
        FROM security_iam.user_role_assignments ura
        JOIN security_iam.roles rl ON rl.role_code = ura.role_code
        JOIN ref_data.offices ou   ON ou.office_code = ura.scoped_office_code
        WHERE ura.user_id = (SELECT security_iam.current_actor_id())
          AND ura.role_code = (SELECT security_iam.current_active_role())
          AND ura.status = 'ACTIVE' AND now() <@ ura.valid_period
          AND (
              rl.default_scope = 'INSTITUTION_WIDE'
              OR (rl.default_scope = 'SUBTREE'      AND trade_asset.tracked_economic_units.home_org_path <@ ou.org_path)
              OR (rl.default_scope = 'EXACT_OFFICE' AND trade_asset.tracked_economic_units.home_org_path =  ou.org_path)
          )
    )
);

DROP POLICY IF EXISTS backend_full_access ON trade_asset.juristic_lifecycle_events;
CREATE POLICY backend_full_access ON trade_asset.juristic_lifecycle_events
FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS r_actor_active ON trade_asset.juristic_lifecycle_events;
CREATE POLICY r_actor_active ON trade_asset.juristic_lifecycle_events
AS RESTRICTIVE FOR ALL TO app_core_runtime
USING ((SELECT security_iam.fn_current_actor_is_active()));

DROP POLICY IF EXISTS p_child_scope ON trade_asset.juristic_lifecycle_events;
CREATE POLICY p_child_scope ON trade_asset.juristic_lifecycle_events
AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (
    EXISTS (
        SELECT 1 FROM trade_asset.tracked_economic_units u
        WHERE u.unit_id = trade_asset.juristic_lifecycle_events.unit_id
    )
);

GRANT SELECT ON trade_asset.tracked_economic_units, trade_asset.juristic_lifecycle_events TO app_core_runtime;

REVOKE ALL ON FUNCTION ref_data.fn_normalize_policy_profile_code(TEXT) FROM PUBLIC, anon, dba_maint_group;
GRANT EXECUTE ON FUNCTION ref_data.fn_normalize_policy_profile_code(TEXT) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION ref_data.evaluate_sharia_policy(TEXT, TEXT, DATE, JSONB) FROM PUBLIC, anon, dba_maint_group;
GRANT EXECUTE ON FUNCTION ref_data.evaluate_sharia_policy(TEXT, TEXT, DATE, JSONB) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION ref_data.evaluate_asset_exchange_rules(TEXT, TEXT, TEXT) FROM PUBLIC, anon, dba_maint_group;
GRANT EXECUTE ON FUNCTION ref_data.evaluate_asset_exchange_rules(TEXT, TEXT, TEXT) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION ref_data.fn_compute_zakat_due_minor(BIGINT, INT, BOOLEAN, BOOLEAN, NUMERIC, NUMERIC, TEXT, BIGINT) FROM PUBLIC, anon, dba_maint_group;
GRANT EXECUTE ON FUNCTION ref_data.fn_compute_zakat_due_minor(BIGINT, INT, BOOLEAN, BOOLEAN, NUMERIC, NUMERIC, TEXT, BIGINT) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION trade_asset.fn_verify_juristic_event_for_gl_batch(BIGINT) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION trade_asset.fn_verify_juristic_event_for_gl_batch(BIGINT) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION accounting.fn_verify_gl_batch_for_juristic_event(BIGINT) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION accounting.fn_verify_gl_batch_for_juristic_event(BIGINT) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION party.fn_is_related_beneficial_owner(UUID, UUID, INT) FROM PUBLIC, anon, dba_maint_group;
GRANT EXECUTE ON FUNCTION party.fn_is_related_beneficial_owner(UUID, UUID, INT) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION origination.fn_assert_application_sharia_operable(UUID) FROM PUBLIC, anon, dba_maint_group;
GRANT EXECUTE ON FUNCTION origination.fn_assert_application_sharia_operable(UUID) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION market_intel.fn_source_allowed_for_runtime(TEXT) FROM PUBLIC, anon, dba_maint_group;
GRANT EXECUTE ON FUNCTION market_intel.fn_source_allowed_for_runtime(TEXT) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION market_intel.fn_get_authoritative_price_quote(TEXT, TEXT, TEXT, TIMESTAMPTZ, INT, TEXT, BOOLEAN) FROM PUBLIC, anon, dba_maint_group;
GRANT EXECUTE ON FUNCTION market_intel.fn_get_authoritative_price_quote(TEXT, TEXT, TEXT, TIMESTAMPTZ, INT, TEXT, BOOLEAN) TO app_core_runtime, service_role, postgres;

COMMIT;
