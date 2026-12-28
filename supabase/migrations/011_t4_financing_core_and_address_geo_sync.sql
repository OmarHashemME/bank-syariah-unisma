-- ============================================================================
-- SLICE 011: `origination.credit_bureau_checks` (9A.2)
--            + `financing` CORE (`T4`, 30 TABLES — 11 FIQH-PURE CONTRACTS)
--            + `party.party_addresses` 4-COUNTRY GEO AUTO-SYNC
--            + PRE-FLIGHT MULTI-MADHHAB POLICY SEEDS
--            (PostgreSQL 17.12 | 6-Eyes Neon + Carbon Red-Team Audited)
--
-- Strict Acyclic DAG (ZERO circular FKs, ZERO T3->T4 FKs, ZERO financing->accounting FKs):
--   T0  `ref_data` / `T0.5 market_intel`
--   T1  `party`, `security_iam`, `platform_ops`, `doc_registry`, `accounting`
--   T2  `product_factory`
--   T3.1 `collateral` -> T3.2 `origination` (8 tables) -> T3.3 `trade_asset` (6 tables)
--   T4  `funding` (16 tables) <- `financing` (30 tables, unidirectional ONLY!)
--
-- Non-Negotiable Laws:
--   - ZERO FLOAT for money or ratios (strict BIGINT minor units & integer bps).
--   - ZERO un-namespaced ENUMs (strict TEXT + CHECK).
--   - `SET search_path` on EVERY function; `ENABLE + FORCE RLS` on ALL 31 new tables.
--   - `262100` is ALWAYS `صندوق الأموال الخيرية (Dana Kebajikan)` — NEVER non-revenue into P&L.
--   - `NO_AUDIT_ERASURE` on all Append-Only & financial tables.
-- ============================================================================

BEGIN;

-- ============================================================================
-- SECTION 0: PRE-FLIGHT POLICY SEEDS & `party.party_addresses` GEO AUTO-SYNC
-- ============================================================================

-- 0.1 Seed missing regulator/classical verdicts so `evaluate_sharia_policy()` never throws NOT_FOUND
INSERT INTO ref_data.sharia_policy_verdicts (
    profile_code, rule_code, verdict, effective_period, primary_citation, condition_spec
) VALUES
    -- SALAM_CAPITAL_AND_PARALLEL (MY, SA, Classical)
    ('MY_BNM_SAC',        'SALAM_CAPITAL_AND_PARALLEL', 'PERMITTED_WITH_CONDITIONS', '[2015-01-01,infinity)',
        'BNM SAC Resolutions (Full upfront capital; non-debt; independent parallel Salam)',
        '{"guards":[{"code":"UPFRONT_CAPITAL_NON_DEBT","assert_jsonpath":"strict $ ? (@.capital_paid_upfront.type() == \"boolean\" && @.capital_paid_upfront == true && @.debt_offset_as_capital.type() == \"boolean\" && @.debt_offset_as_capital == false && @.parallel_interconditional.type() == \"boolean\" && @.parallel_interconditional == false)","message":"MY BNM: Full upfront non-debt capital and independent parallel Salam required"}]}'::jsonb),
    ('SA_SAMA_HANBALI',   'SALAM_CAPITAL_AND_PARALLEL', 'PERMITTED_WITH_CONDITIONS', '[1990-01-01,infinity)',
        'Hanbali fiqh / IIFA Res. 9 (2/9) (Full upfront Ra''s al-Mal at session)',
        '{"guards":[{"code":"UPFRONT_CAPITAL_NON_DEBT","assert_jsonpath":"strict $ ? (@.capital_paid_upfront.type() == \"boolean\" && @.capital_paid_upfront == true && @.debt_offset_as_capital.type() == \"boolean\" && @.debt_offset_as_capital == false && @.parallel_interconditional.type() == \"boolean\" && @.parallel_interconditional == false)","message":"SA SAMA/Hanbali: Full upfront non-debt capital and independent parallel Salam required"}]}'::jsonb),
    ('CLASSICAL_HANAFI',  'SALAM_CAPITAL_AND_PARALLEL', 'PERMITTED_WITH_CONDITIONS', '[1900-01-01,infinity)',
        'Hanafi fiqh (al-Kasani, Bada''i al-Sana''i: Ra''s al-Mal paid at session)',
        '{"guards":[{"code":"UPFRONT_CAPITAL_NON_DEBT","assert_jsonpath":"strict $ ? (@.capital_paid_upfront.type() == \"boolean\" && @.capital_paid_upfront == true && @.debt_offset_as_capital.type() == \"boolean\" && @.debt_offset_as_capital == false && @.parallel_interconditional.type() == \"boolean\" && @.parallel_interconditional == false)","message":"Hanafi fiqh: Full upfront non-debt capital required"}]}'::jsonb),
    ('CLASSICAL_SHAFII',  'SALAM_CAPITAL_AND_PARALLEL', 'PERMITTED_WITH_CONDITIONS', '[1900-01-01,infinity)',
        'Shafi''i fiqh (al-Nawawi, Minhaj: session delivery of Ra''s al-Mal)',
        '{"guards":[{"code":"UPFRONT_CAPITAL_NON_DEBT","assert_jsonpath":"strict $ ? (@.capital_paid_upfront.type() == \"boolean\" && @.capital_paid_upfront == true && @.debt_offset_as_capital.type() == \"boolean\" && @.debt_offset_as_capital == false && @.parallel_interconditional.type() == \"boolean\" && @.parallel_interconditional == false)","message":"Shafi''i fiqh: Full upfront non-debt capital required"}]}'::jsonb),
    ('CLASSICAL_HANBALI', 'SALAM_CAPITAL_AND_PARALLEL', 'PERMITTED_WITH_CONDITIONS', '[1900-01-01,infinity)',
        'Hanbali fiqh (Ibn Qudamah, al-Mughni: session delivery of Ra''s al-Mal)',
        '{"guards":[{"code":"UPFRONT_CAPITAL_NON_DEBT","assert_jsonpath":"strict $ ? (@.capital_paid_upfront.type() == \"boolean\" && @.capital_paid_upfront == true && @.debt_offset_as_capital.type() == \"boolean\" && @.debt_offset_as_capital == false && @.parallel_interconditional.type() == \"boolean\" && @.parallel_interconditional == false)","message":"Hanbali fiqh: Full upfront non-debt capital required"}]}'::jsonb),
    ('CLASSICAL_MALIKI',  'SALAM_CAPITAL_AND_PARALLEL', 'PERMITTED_WITH_CONDITIONS', '[1900-01-01,infinity)',
        'Maliki fiqh (up to 3 days customary delay permitted for Ra''s al-Mal)',
        '{"guards":[{"code":"MALIKI_3D_SALAM","assert_jsonpath":"strict $ ? (@.payment_delay_days.type() == \"number\" && @.payment_delay_days <= 3 && @.debt_offset_as_capital.type() == \"boolean\" && @.debt_offset_as_capital == false && @.parallel_interconditional.type() == \"boolean\" && @.parallel_interconditional == false)","message":"Maliki fiqh: Capital delay <= 3 days, non-debt, independent parallel Salam"}]}'::jsonb),

    -- ISTISHNA_PAYMENT_AND_PARALLEL (MY, SA, BH, Classical)
    ('MY_BNM_SAC',        'ISTISHNA_PAYMENT_AND_PARALLEL', 'PERMITTED_WITH_CONDITIONS', '[2015-12-23,infinity)',
        'BNM Istisna'' Policy Document BNM/RH/STD 028-11',
        '{"guards":[{"code":"NON_LINKED_PARALLEL","assert_jsonpath":"strict $ ? (@.parallel_interconditional.type() == \"boolean\" && @.parallel_interconditional == false && @.resold_before_qabdh.type() == \"boolean\" && @.resold_before_qabdh == false)","message":"BNM Istisna'': Parallel contracts must be legally independent"}]}'::jsonb),
    ('SA_SAMA_HANBALI',   'ISTISHNA_PAYMENT_AND_PARALLEL', 'PERMITTED_WITH_CONDITIONS', '[1992-05-14,infinity)',
        'OIC Fiqh Academy Res. 65 (3/7) & SAMA SGF 2020',
        '{"guards":[{"code":"NON_LINKED_PARALLEL","assert_jsonpath":"strict $ ? (@.parallel_interconditional.type() == \"boolean\" && @.parallel_interconditional == false && @.resold_before_qabdh.type() == \"boolean\" && @.resold_before_qabdh == false)","message":"OIC Res. 65: Independent parallel Istisna'' required"}]}'::jsonb),
    ('BH_AAOIFI',         'ISTISHNA_PAYMENT_AND_PARALLEL', 'PERMITTED_WITH_CONDITIONS', '[2002-05-01,infinity)',
        'AAOIFI SS No. 11 (Istisna''a and Parallel Istisna''a Cl. 7)',
        '{"guards":[{"code":"NON_LINKED_PARALLEL","assert_jsonpath":"strict $ ? (@.parallel_interconditional.type() == \"boolean\" && @.parallel_interconditional == false && @.resold_before_qabdh.type() == \"boolean\" && @.resold_before_qabdh == false)","message":"AAOIFI SS 11: Parallel Istisna''a must remain separate and non-interconditional"}]}'::jsonb),
    ('CLASSICAL_HANAFI',  'ISTISHNA_PAYMENT_AND_PARALLEL', 'PERMITTED_WITH_CONDITIONS', '[1900-01-01,infinity)',
        'Classical Hanafi Istihsan validating Istisna'' manufacturing contract',
        '{"guards":[{"code":"NON_LINKED_PARALLEL","assert_jsonpath":"strict $ ? (@.parallel_interconditional.type() == \"boolean\" && @.parallel_interconditional == false && @.resold_before_qabdh.type() == \"boolean\" && @.resold_before_qabdh == false)","message":"Hanafi fiqh: Independent manufacture contracts required"}]}'::jsonb),
    ('CLASSICAL_MALIKI',  'ISTISHNA_PAYMENT_AND_PARALLEL', 'PERMITTED_WITH_CONDITIONS', '[1900-01-01,infinity)',
        'Contemporary Maliki adoption via Salam/OIC Res. 65 (non-linked parallel)',
        '{"guards":[{"code":"NON_LINKED_PARALLEL","assert_jsonpath":"strict $ ? (@.parallel_interconditional.type() == \"boolean\" && @.parallel_interconditional == false && @.resold_before_qabdh.type() == \"boolean\" && @.resold_before_qabdh == false)","message":"Independent parallel contract required"}]}'::jsonb),
    ('CLASSICAL_SHAFII',  'ISTISHNA_PAYMENT_AND_PARALLEL', 'PERMITTED_WITH_CONDITIONS', '[1900-01-01,infinity)',
        'Contemporary Shafi''i adoption via OIC Res. 65 (distinguished from Salam)',
        '{"guards":[{"code":"NON_LINKED_PARALLEL","assert_jsonpath":"strict $ ? (@.parallel_interconditional.type() == \"boolean\" && @.parallel_interconditional == false && @.resold_before_qabdh.type() == \"boolean\" && @.resold_before_qabdh == false)","message":"Independent parallel contract required"}]}'::jsonb),
    ('CLASSICAL_HANBALI', 'ISTISHNA_PAYMENT_AND_PARALLEL', 'PERMITTED_WITH_CONDITIONS', '[1900-01-01,infinity)',
        'Contemporary Hanbali adoption via OIC Res. 65',
        '{"guards":[{"code":"NON_LINKED_PARALLEL","assert_jsonpath":"strict $ ? (@.parallel_interconditional.type() == \"boolean\" && @.parallel_interconditional == false && @.resold_before_qabdh.type() == \"boolean\" && @.resold_before_qabdh == false)","message":"Independent parallel contract required"}]}'::jsonb),

    -- TAWIDH_ACTUAL_LOSS (MY, BH, Classical)
    ('MY_BNM_SAC',        'TAWIDH_ACTUAL_LOSS', 'PERMITTED_WITH_CONDITIONS', '[2012-01-01,infinity)',
        'BNM/RH/GL 008-14 Late Payment Charges (Ta''widh capped at verified actual loss)',
        '{"guards":[{"code":"VERIFIED_REAL_LOSS_ONLY","assert_jsonpath":"strict $ ? (@.opportunity_cost_included.type() == \"boolean\" && @.opportunity_cost_included == false && @.loss_proof_doc_present.type() == \"boolean\" && @.loss_proof_doc_present == true)","message":"BNM GL 008-14: Ta''widh strictly capped at documented actual loss"}]}'::jsonb),
    ('BH_AAOIFI',         'TAWIDH_ACTUAL_LOSS', 'FORBIDDEN', '[2000-05-01,infinity)',
        'AAOIFI SS No. 3 Cl. 2/1/2 (No bank-assessed financial compensation for late debt; judicial costs only)', '{}'::jsonb),
    ('CLASSICAL_HANAFI',  'TAWIDH_ACTUAL_LOSS', 'FORBIDDEN', '[1900-01-01,infinity)', 'Classical Hanafi prohibition on monetary penalty for delayed debt', '{}'::jsonb),
    ('CLASSICAL_MALIKI',  'TAWIDH_ACTUAL_LOSS', 'FORBIDDEN', '[1900-01-01,infinity)', 'Classical Maliki prohibition on monetary penalty for delayed debt', '{}'::jsonb),
    ('CLASSICAL_SHAFII',  'TAWIDH_ACTUAL_LOSS', 'FORBIDDEN', '[1900-01-01,infinity)', 'Classical Shafi''i prohibition on monetary penalty for delayed debt', '{}'::jsonb),
    ('CLASSICAL_HANBALI', 'TAWIDH_ACTUAL_LOSS', 'FORBIDDEN', '[1900-01-01,infinity)', 'Classical Hanbali prohibition on monetary penalty for delayed debt', '{}'::jsonb),

    -- TAZIR_LATE_PENALTY (Classical 4 schools)
    ('CLASSICAL_HANAFI',  'TAZIR_LATE_PENALTY', 'FORBIDDEN', '[1900-01-01,infinity)', 'Classical Hanafi (no contractual monetary fine on debt delay)', '{}'::jsonb),
    ('CLASSICAL_MALIKI',  'TAZIR_LATE_PENALTY', 'FORBIDDEN', '[1900-01-01,infinity)', 'Classical Maliki (no contractual monetary fine; judicial ta''zir)', '{}'::jsonb),
    ('CLASSICAL_SHAFII',  'TAZIR_LATE_PENALTY', 'FORBIDDEN', '[1900-01-01,infinity)', 'Classical Shafi''i (no contractual monetary fine on debt delay)', '{}'::jsonb),
    ('CLASSICAL_HANBALI', 'TAZIR_LATE_PENALTY', 'FORBIDDEN', '[1900-01-01,infinity)', 'Classical Hanbali (no contractual monetary fine; imprisonment/asset seizure)', '{}'::jsonb),

    -- IBRA_EARLY_SETTLEMENT (Classical 4 schools — discretionary un-stipulated)
    ('CLASSICAL_HANAFI',  'IBRA_EARLY_SETTLEMENT', 'PERMITTED_WITH_CONDITIONS', '[1900-01-01,infinity)', 'Classical Hanafi (discretionary un-stipulated Da'' wa Ta''ajjal discouraged if stipulated)',
        '{"guards":[{"code":"STRICTLY_UNSTIPULATED","assert_jsonpath":"strict $ ? (@.stipulated_in_contract == false && @.ibra_mode.type() == \"string\" && @.ibra_mode == \"DISCRETIONARY\")","message":"Classical: Ibra'' must be un-stipulated and discretionary"}]}'::jsonb),
    ('CLASSICAL_MALIKI',  'IBRA_EARLY_SETTLEMENT', 'PERMITTED_WITH_CONDITIONS', '[1900-01-01,infinity)', 'Classical Maliki (discretionary un-stipulated)',
        '{"guards":[{"code":"STRICTLY_UNSTIPULATED","assert_jsonpath":"strict $ ? (@.stipulated_in_contract == false && @.ibra_mode.type() == \"string\" && @.ibra_mode == \"DISCRETIONARY\")","message":"Classical: Ibra'' must be un-stipulated and discretionary"}]}'::jsonb),
    ('CLASSICAL_SHAFII',  'IBRA_EARLY_SETTLEMENT', 'PERMITTED_WITH_CONDITIONS', '[1900-01-01,infinity)', 'Classical Shafi''i (discretionary un-stipulated)',
        '{"guards":[{"code":"STRICTLY_UNSTIPULATED","assert_jsonpath":"strict $ ? (@.stipulated_in_contract == false && @.ibra_mode.type() == \"string\" && @.ibra_mode == \"DISCRETIONARY\")","message":"Classical: Ibra'' must be un-stipulated and discretionary"}]}'::jsonb),
    ('CLASSICAL_HANBALI', 'IBRA_EARLY_SETTLEMENT', 'PERMITTED_WITH_CONDITIONS', '[1900-01-01,infinity)', 'Classical Hanbali (Ibn Taymiyyah/Ibn Qayyim: discretionary un-stipulated)',
        '{"guards":[{"code":"STRICTLY_UNSTIPULATED","assert_jsonpath":"strict $ ? (@.stipulated_in_contract == false && @.ibra_mode.type() == \"string\" && @.ibra_mode == \"DISCRETIONARY\")","message":"Classical: Ibra'' must be un-stipulated and discretionary"}]}'::jsonb),

    -- TAWARRUQ_MONETIZATION (Classical 4 schools)
    ('CLASSICAL_HANAFI',  'TAWARRUQ_MONETIZATION', 'PERMITTED_WITH_CONDITIONS', '[1900-01-01,infinity)', 'Classical Hanafi (individual non-organized Tawarruq)',
        '{"guards":[{"code":"NO_INAH_LOOP","assert_jsonpath":"strict $ ? (@.leg1_seller_id.type() == \"string\" && @.leg2_buyer_id.type() == \"string\" && @.leg1_seller_id != \"\" && @.leg1_seller_id != @.leg2_buyer_id)","message":"Leg 2 buyer must differ from Leg 1 seller"}]}'::jsonb),
    ('CLASSICAL_MALIKI',  'TAWARRUQ_MONETIZATION', 'PERMITTED_WITH_CONDITIONS', '[1900-01-01,infinity)', 'Classical Maliki (non-organized Tawarruq only)',
        '{"guards":[{"code":"NO_INAH_LOOP","assert_jsonpath":"strict $ ? (@.leg1_seller_id.type() == \"string\" && @.leg2_buyer_id.type() == \"string\" && @.leg1_seller_id != \"\" && @.leg1_seller_id != @.leg2_buyer_id)","message":"Leg 2 buyer must differ from Leg 1 seller"}]}'::jsonb),
    ('CLASSICAL_SHAFII',  'TAWARRUQ_MONETIZATION', 'PERMITTED_WITH_CONDITIONS', '[1900-01-01,infinity)', 'Classical Shafi''i (independent distinct third party)',
        '{"guards":[{"code":"NO_INAH_LOOP","assert_jsonpath":"strict $ ? (@.leg1_seller_id.type() == \"string\" && @.leg2_buyer_id.type() == \"string\" && @.leg1_seller_id != \"\" && @.leg1_seller_id != @.leg2_buyer_id)","message":"Leg 2 buyer must differ from Leg 1 seller"}]}'::jsonb),
    ('CLASSICAL_HANBALI', 'TAWARRUQ_MONETIZATION', 'PERMITTED_WITH_CONDITIONS', '[1900-01-01,infinity)', 'Classical Hanbali (al-Mardawi al-Insaf: genuine un-arranged Tawarruq)',
        '{"guards":[{"code":"NO_INAH_LOOP","assert_jsonpath":"strict $ ? (@.leg1_seller_id.type() == \"string\" && @.leg2_buyer_id.type() == \"string\" && @.leg1_seller_id != \"\" && @.leg1_seller_id != @.leg2_buyer_id)","message":"Leg 2 buyer must differ from Leg 1 seller"}]}'::jsonb)
ON CONFLICT DO NOTHING;

-- 0.2 Seed missing Malaysia Federal Territory ADMIN_LEVEL_2 nodes (Labuan & Putrajaya)
INSERT INTO ref_data.geo_locations (geo_code, parent_geo_id, country_iso2, admin_level, canonical_name_en, canonical_name_local)
SELECT s.gc, p.geo_location_id, 'MY', 'ADMIN_LEVEL_2', s.en, s.loc
FROM ref_data.geo_locations p
JOIN (VALUES
    ('MY_15', 'MY_15_LABUAN',    'Labuan Federal Territory',    'Bandar Wilayah Persekutuan Labuan'),
    ('MY_16', 'MY_16_PUTRAJAYA', 'Putrajaya Federal Territory', 'Bandar Wilayah Persekutuan Putrajaya')
) AS s(pgc, gc, en, loc) ON p.geo_code = s.pgc
ON CONFLICT (geo_code) DO NOTHING;

-- 0.3 Upgrade `party.party_addresses` with strict 4-country geo auto-sync & anti-drift guard
ALTER TABLE party.party_addresses
    DROP CONSTRAINT IF EXISTS chk_party_address_nonblank_labels,
    ADD CONSTRAINT chk_party_address_nonblank_labels CHECK (
        btrim(city_kabupaten) <> '' AND btrim(province_state) <> ''
    );

CREATE OR REPLACE FUNCTION party.fn_guard_party_address_geo()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = party, ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_leaf       ref_data.geo_locations%ROWTYPE;
    v_lvl1       ref_data.geo_locations%ROWTYPE;
    v_lvl2       ref_data.geo_locations%ROWTYPE;
    v_lvl3       ref_data.geo_locations%ROWTYPE;
    v_lvl4       ref_data.geo_locations%ROWTYPE;
    v_has_lvl1   BOOLEAN := FALSE;
    v_has_lvl2   BOOLEAN := FALSE;
    v_has_lvl3   BOOLEAN := FALSE;
    v_has_lvl4   BOOLEAN := FALSE;
    v_exp_prov   ref_data.geo_locations%ROWTYPE;
    v_exp_city   ref_data.geo_locations%ROWTYPE;
    v_in_prov    TEXT;
    v_in_city    TEXT;
    v_prov_ok    BOOLEAN := FALSE;
    v_city_ok    BOOLEAN := FALSE;
    v_biz_date   DATE := ref_data.fn_current_business_date(NEW.jurisdiction_code);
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

    IF NEW.leaf_geo_location_id IS NULL THEN
        RETURN NEW; -- Legacy ID/MY non-geo mode (chk_party_address_nonblank_labels still enforces non-blank text)
    END IF;

    SELECT * INTO v_leaf
    FROM ref_data.geo_locations
    WHERE geo_location_id = NEW.leaf_geo_location_id;

    IF NOT FOUND OR v_leaf.country_iso2 <> NEW.jurisdiction_code THEN
        RAISE EXCEPTION 'ADDRESS_GEO_COUNTRY_MISMATCH: geo % (%) <> address jurisdiction %.',
            NEW.leaf_geo_location_id, COALESCE(v_leaf.country_iso2, 'MISSING'), NEW.jurisdiction_code
            USING ERRCODE = 'check_violation';
    END IF;

    IF NOT (v_leaf.effective_period @> v_biz_date) OR v_leaf.superseded_by_geo_id IS NOT NULL THEN
        RAISE EXCEPTION 'ADDRESS_GEO_EXPIRED_OR_SUPERSEDED: geo_location_id % is inactive/abolished on %.',
            NEW.leaf_geo_location_id, v_biz_date
            USING ERRCODE = 'check_violation';
    END IF;

    IF (NEW.jurisdiction_code = 'ID' AND v_leaf.admin_level NOT IN ('ADMIN_LEVEL_2', 'ADMIN_LEVEL_3', 'ADMIN_LEVEL_4'))
       OR (NEW.jurisdiction_code = 'BH' AND v_leaf.admin_level <> 'ADMIN_LEVEL_3')
       OR (NEW.jurisdiction_code IN ('MY', 'SA') AND v_leaf.admin_level NOT IN ('ADMIN_LEVEL_2', 'ADMIN_LEVEL_3', 'ADMIN_LEVEL_4')) THEN
        RAISE EXCEPTION 'ADDRESS_GEO_NOT_LEAF_ENOUGH: % address requires granular admin_level (got %).',
            NEW.jurisdiction_code, v_leaf.admin_level
            USING ERRCODE = 'check_violation';
    END IF;

    -- Resolve ancestor chain along ltree geo_path
    SELECT * INTO v_lvl1 FROM ref_data.geo_locations WHERE geo_path @> v_leaf.geo_path AND admin_level = 'ADMIN_LEVEL_1' LIMIT 1;
    v_has_lvl1 := FOUND;
    SELECT * INTO v_lvl2 FROM ref_data.geo_locations WHERE geo_path @> v_leaf.geo_path AND admin_level = 'ADMIN_LEVEL_2' LIMIT 1;
    v_has_lvl2 := FOUND;
    SELECT * INTO v_lvl3 FROM ref_data.geo_locations WHERE geo_path @> v_leaf.geo_path AND admin_level = 'ADMIN_LEVEL_3' LIMIT 1;
    v_has_lvl3 := FOUND;
    SELECT * INTO v_lvl4 FROM ref_data.geo_locations WHERE geo_path @> v_leaf.geo_path AND admin_level = 'ADMIN_LEVEL_4' LIMIT 1;
    v_has_lvl4 := FOUND;

    v_exp_prov := CASE WHEN v_has_lvl1 THEN v_lvl1 ELSE v_leaf END;
    -- Handles Bahrain ADMIN_LEVEL_1 (Governorate) -> ADMIN_LEVEL_3 (Block) with no ADMIN_LEVEL_2
    v_exp_city := CASE WHEN v_has_lvl2 THEN v_lvl2 WHEN v_has_lvl1 THEN v_lvl1 ELSE v_leaf END;

    -- Auto-fill ID sub-district labels when NULL/blank
    IF NEW.jurisdiction_code = 'ID' THEN
        IF v_has_lvl3 AND (NEW.kecamatan IS NULL OR btrim(NEW.kecamatan) = '') THEN
            NEW.kecamatan := v_lvl3.canonical_name_local;
        END IF;
        IF v_has_lvl4 AND (NEW.kelurahan_desa IS NULL OR btrim(NEW.kelurahan_desa) = '') THEN
            NEW.kelurahan_desa := v_lvl4.canonical_name_local;
        END IF;
    END IF;

    -- 1. Province / State Auto-Fill or Strict Match + Canonical Sync
    IF NEW.province_state IS NULL OR btrim(NEW.province_state) = '' THEN
        NEW.province_state := v_exp_prov.canonical_name_local;
    ELSE
        v_in_prov := lower(pg_catalog.regexp_replace(btrim(NEW.province_state), '\s+', ' ', 'g'));
        v_prov_ok := v_in_prov IN (
            lower(pg_catalog.regexp_replace(btrim(v_exp_prov.canonical_name_local), '\s+', ' ', 'g')),
            lower(pg_catalog.regexp_replace(btrim(v_exp_prov.canonical_name_en),    '\s+', ' ', 'g'))
        );
        IF NOT v_prov_ok THEN
            RAISE EXCEPTION 'ADDRESS_GEO_LABEL_MISMATCH: province_state "%" does not match geo node % ("%" / "%").',
                NEW.province_state, v_exp_prov.geo_code, v_exp_prov.canonical_name_local, v_exp_prov.canonical_name_en
                USING ERRCODE = 'check_violation';
        END IF;
        NEW.province_state := CASE
            WHEN v_in_prov = lower(pg_catalog.regexp_replace(btrim(v_exp_prov.canonical_name_en), '\s+', ' ', 'g'))
                 THEN v_exp_prov.canonical_name_en
            ELSE v_exp_prov.canonical_name_local
        END;
    END IF;

    -- 2. City / Kabupaten Auto-Fill or Strict Match + Canonical Sync (NEVER strips Kota/Kabupaten in ID!)
    IF NEW.city_kabupaten IS NULL OR btrim(NEW.city_kabupaten) = '' THEN
        NEW.city_kabupaten := v_exp_city.canonical_name_local;
    ELSE
        v_in_city := lower(pg_catalog.regexp_replace(btrim(NEW.city_kabupaten), '\s+', ' ', 'g'));
        v_city_ok := v_in_city IN (
            lower(pg_catalog.regexp_replace(btrim(v_exp_city.canonical_name_local), '\s+', ' ', 'g')),
            lower(pg_catalog.regexp_replace(btrim(v_exp_city.canonical_name_en),    '\s+', ' ', 'g'))
        ) OR (
            (NOT v_has_lvl2 OR (NEW.jurisdiction_code = 'MY' AND v_has_lvl1 AND v_lvl1.geo_code IN ('MY_14', 'MY_15', 'MY_16')))
            AND v_has_lvl1
            AND v_in_city IN (
                lower(pg_catalog.regexp_replace(btrim(v_lvl1.canonical_name_local), '\s+', ' ', 'g')),
                lower(pg_catalog.regexp_replace(btrim(v_lvl1.canonical_name_en),    '\s+', ' ', 'g'))
            )
        );
        IF NOT v_city_ok THEN
            RAISE EXCEPTION 'ADDRESS_GEO_LABEL_MISMATCH: city_kabupaten "%" does not match geo node % ("%" / "%").',
                NEW.city_kabupaten, v_exp_city.geo_code, v_exp_city.canonical_name_local, v_exp_city.canonical_name_en
                USING ERRCODE = 'check_violation';
        END IF;
        NEW.city_kabupaten := CASE
            WHEN v_in_city = lower(pg_catalog.regexp_replace(btrim(v_exp_city.canonical_name_en), '\s+', ' ', 'g'))
                 THEN v_exp_city.canonical_name_en
            ELSE v_exp_city.canonical_name_local
        END;
    END IF;

    RETURN NEW;
END;
$$;

-- ============================================================================
-- SECTION 1: SCHEMA GRANTS & TRIGGER-ONLY `SECURITY DEFINER` HELPERS
-- ============================================================================

GRANT USAGE ON SCHEMA financing TO app_core_runtime, postgres, service_role;

CREATE OR REPLACE FUNCTION party.fn_trg_get_party_compliance(p_party_id UUID)
RETURNS TABLE (
    exists_ok       BOOLEAN,
    kyc_status      TEXT,
    solvency_status TEXT,
    party_kind      TEXT,
    party_roles     TEXT[]
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = party, pg_catalog
AS $$
BEGIN
    IF pg_catalog.pg_trigger_depth() = 0 THEN
        RAISE EXCEPTION 'DIRECT_CALL_FORBIDDEN: party.fn_trg_get_party_compliance is trigger-only.'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    RETURN QUERY
    SELECT TRUE, p.kyc_status, p.solvency_status, p.party_kind, p.party_roles
    FROM party.parties p
    WHERE p.party_id = p_party_id;

    IF NOT FOUND THEN
        RETURN QUERY SELECT FALSE, NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT[];
    END IF;
END;
$$;

CREATE OR REPLACE FUNCTION funding.fn_trg_verify_settlement_txn(
    p_txn_id       UUID,
    p_currency     TEXT,
    p_amount_minor BIGINT,
    p_direction    TEXT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = funding, pg_catalog
AS $$
BEGIN
    IF pg_catalog.pg_trigger_depth() = 0 THEN
        RAISE EXCEPTION 'DIRECT_CALL_FORBIDDEN: funding.fn_trg_verify_settlement_txn is trigger-only.'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    RETURN EXISTS (
        SELECT 1
        FROM funding.deposit_transactions dt
        WHERE dt.txn_id = p_txn_id
          AND dt.currency_code = p_currency
          AND dt.amount_minor = p_amount_minor
          AND dt.direction = p_direction
    );
END;
$$;

CREATE OR REPLACE FUNCTION funding.fn_trg_verify_guarantor_hold(
    p_hold_id             UUID,
    p_guarantor_party_id  UUID,
    p_currency            TEXT,
    p_min_remaining_minor BIGINT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = funding, pg_catalog
AS $$
BEGIN
    IF pg_catalog.pg_trigger_depth() = 0 THEN
        RAISE EXCEPTION 'DIRECT_CALL_FORBIDDEN: funding.fn_trg_verify_guarantor_hold is trigger-only.'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    RETURN EXISTS (
        SELECT 1
        FROM funding.account_holds h
        JOIN funding.deposit_accounts da ON da.account_id = h.account_id
        WHERE h.hold_id = p_hold_id
          AND h.hold_reason = 'FINANCING_GUARANTOR'
          AND h.status IN ('ACTIVE', 'PARTIALLY_RELEASED')
          AND h.remaining_amount_minor >= p_min_remaining_minor
          AND da.currency_code = p_currency
          AND da.party_id = p_guarantor_party_id
    );
END;
$$;

CREATE OR REPLACE FUNCTION collateral.fn_trg_verify_contract_collateral(
    p_collateral_id   UUID,
    p_lien_id         UUID,
    p_currency        TEXT,
    p_allocated_minor BIGINT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = collateral, pg_catalog
AS $$
BEGIN
    IF pg_catalog.pg_trigger_depth() = 0 THEN
        RAISE EXCEPTION 'DIRECT_CALL_FORBIDDEN: collateral.fn_trg_verify_contract_collateral is trigger-only.'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    RETURN EXISTS (
        SELECT 1
        FROM collateral.collateral_assets ca
        JOIN collateral.collateral_liens cl ON cl.collateral_id = ca.collateral_id
        WHERE ca.collateral_id = p_collateral_id
          AND cl.lien_id = p_lien_id
          AND ca.status = 'ACTIVE'
          AND ca.currency_code = p_currency
          AND cl.status IN ('PENDING_PERFECTION', 'PERFECTED_ACTIVE')
          AND cl.pledged_amount_minor >= p_allocated_minor
    );
END;
$$;

CREATE OR REPLACE FUNCTION financing.fn_block_audit_erasure()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, pg_catalog
AS $$
BEGIN
    RAISE EXCEPTION 'NO_AUDIT_ERASURE: % on financing.% is strictly forbidden.', TG_OP, TG_TABLE_NAME;
END;
$$;

CREATE OR REPLACE FUNCTION financing.fn_sync_office_path()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_jur TEXT;
BEGIN
    SELECT org_path, jurisdiction_code INTO NEW.home_org_path, v_jur
    FROM ref_data.offices WHERE office_code = NEW.office_code;
    IF NOT FOUND OR v_jur <> NEW.jurisdiction_code THEN
        RAISE EXCEPTION 'FINANCING_OFFICE_JURISDICTION_MISMATCH: office % (%) <> row (%).',
            NEW.office_code, COALESCE(v_jur, 'MISSING'), NEW.jurisdiction_code;
    END IF;
    RETURN NEW;
END;
$$;

-- ============================================================================
-- SECTION 2: `T3.2 origination` (+1 TABLE — ZERO FKs OUTSIDE ALLOWED 8 SCHEMAS)
-- ============================================================================

CREATE TABLE IF NOT EXISTS origination.credit_bureau_checks (
    check_id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    jurisdiction_code       TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    office_code             TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path           extensions.ltree NOT NULL,
    subject_party_id        UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    application_id          UUID REFERENCES origination.financing_applications(application_id) ON DELETE RESTRICT,
    bureau_code             TEXT NOT NULL REFERENCES ref_data.credit_bureau_registry(bureau_code) ON DELETE RESTRICT,
    subject_id_sha256       CHAR(64) NOT NULL CHECK (subject_id_sha256 ~ '^[0-9a-f]{64}$'),
    checked_on              DATE NOT NULL,
    result_status           TEXT NOT NULL CHECK (result_status IN ('CLEAR', 'WATCH', 'ADVERSE', 'FAILED_UNAVAILABLE')),
    worst_kol_code          TEXT,
    active_facilities_count INT NOT NULL DEFAULT 0 CHECK (active_facilities_count >= 0),
    total_exposure_minor    BIGINT NOT NULL DEFAULT 0 CHECK (total_exposure_minor >= 0),
    currency_code           TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    structured_summary_json JSONB NOT NULL DEFAULT '{}'::jsonb,
    report_doc_id           UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    checked_by_staff_id     UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_cb_no_pii_or_secrets CHECK (
        pg_catalog.jsonb_typeof(structured_summary_json) = 'object'
        AND NOT pg_catalog.jsonb_path_exists(
            structured_summary_json,
            'strict $.** ? (@.type() == "object").keyvalue() ? (@.key like_regex "(nik|npwp|national[_-]?id|mother[_-]?maiden|password|passwd|token|api[_-]?key|secret|authorization)" flag "i")'
        )
    )
);

COMMENT ON TABLE origination.credit_bureau_checks IS
    'سجل استعلامات مكاتب الائتمان (SLIK OJK / CCRIS / SIMAH / BENEFIT — بديل m_creditreport): إلحاق فقط (Append-Only)، يخزّن بصمة SHA-256 للهوية وملخصاً هيكلياً خالياً من NIK/NPWP/الأسرار مع مؤشر doc_registry بلا BLOB.';

CREATE INDEX IF NOT EXISTS idx_cb_checks_party_date ON origination.credit_bureau_checks (subject_party_id, bureau_code, checked_on DESC);
CREATE INDEX IF NOT EXISTS idx_cb_checks_home_path ON origination.credit_bureau_checks USING GIST (home_org_path);

DROP TRIGGER IF EXISTS trg_cb_checks_office ON origination.credit_bureau_checks;
CREATE TRIGGER trg_cb_checks_office
    BEFORE INSERT OR UPDATE OF office_code, jurisdiction_code ON origination.credit_bureau_checks
    FOR EACH ROW EXECUTE FUNCTION origination.fn_sync_office_path();

DROP TRIGGER IF EXISTS trg_cb_checks_ao ON origination.credit_bureau_checks;
CREATE TRIGGER trg_cb_checks_ao
    BEFORE UPDATE OR DELETE ON origination.credit_bureau_checks
    FOR EACH ROW EXECUTE FUNCTION origination.fn_block_audit_erasure();

-- ============================================================================
-- SECTION 3: `T4 financing` (30 TABLES — 11 FIQH-PURE CONTRACTS CORE)
-- ============================================================================

-- 3.1 `financing.contracts` (6A.10 Live Contract Header — Genesis-Locked & 4-Lens!)
CREATE TABLE IF NOT EXISTS financing.contracts (
    contract_id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_no                    TEXT NOT NULL UNIQUE CHECK (char_length(contract_no) >= 4),
    jurisdiction_code              TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    office_code                    TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path                  extensions.ltree NOT NULL,
    sharia_policy_profile_code     TEXT NOT NULL REFERENCES ref_data.sharia_policy_profiles(profile_code) ON DELETE RESTRICT,
    application_id                 UUID NOT NULL UNIQUE REFERENCES origination.financing_applications(application_id) ON DELETE RESTRICT,
    product_id                     UUID NOT NULL,
    accounting_basis               TEXT NOT NULL CHECK (accounting_basis IN ('ACCRUAL_PERIODIC', 'ACCRUAL_UPFRONT', 'CASH_BASED')),
    sharia_contract_type           TEXT NOT NULL CHECK (sharia_contract_type IN (
                                       'MURABAHA', 'MUTAJARA', 'TAWARRUQ', 'ISTISHNA', 'SALAM',
                                       'IJARAH', 'IMBT', 'IJARAH_MULTIJASA',
                                       'MUSYARAKAH_MMQ', 'MUDHARABAH_FINANCING', 'QARDH'
                                   )),
    subject_matter_class           TEXT NOT NULL CHECK (subject_matter_class IN (
                                       'AYN_ASSET', 'MANFAAH_SERVICE', 'DHIMMAH_OBLIGATION', 'SHIRKAH_PARTICIPATORY'
                                   )),
    early_settlement_policy        TEXT NOT NULL CHECK (early_settlement_policy IN (
                                       'IBRA_DISCRETIONARY', 'IBRA_MANDATORY_153', 'PRO_RATA_RENT', 'PAR_SETTLEMENT'
                                   )),
    customer_party_id              UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    linked_deposit_account_id      UUID REFERENCES funding.deposit_accounts(account_id) ON DELETE RESTRICT,
    contract_template_id           UUID REFERENCES product_factory.contract_templates(template_id) ON DELETE RESTRICT,
    signed_akad_doc_id             UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    approval_ticket_id             UUID REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    rm_staff_id                    UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    currency_code                  TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    principal_minor                BIGINT NOT NULL CHECK (principal_minor > 0),
    total_margin_or_ujrah_minor    BIGINT NOT NULL DEFAULT 0 CHECK (total_margin_or_ujrah_minor >= 0),
    total_contract_price_minor     BIGINT GENERATED ALWAYS AS (principal_minor + total_margin_or_ujrah_minor) STORED,
    qimah_haliyyah_minor           BIGINT,
    qimah_ismiyyah_minor           BIGINT,
    shadow_effective_yield_bps     INT NOT NULL DEFAULT 0 CHECK (shadow_effective_yield_bps >= 0),
    tenor_months                   INT NOT NULL CHECK (tenor_months >= 1),
    akad_date                      DATE NOT NULL,
    first_due_date                 DATE NOT NULL,
    maturity_date                  DATE NOT NULL,
    last_closed_business_date      DATE,
    -- Sub-ledger running counters (strictly non-negative, mutated by triggers only)
    disbursed_principal_minor      BIGINT NOT NULL DEFAULT 0 CHECK (disbursed_principal_minor >= 0),
    outstanding_principal_minor    BIGINT NOT NULL DEFAULT 0 CHECK (outstanding_principal_minor >= 0),
    outstanding_margin_or_ujrah_minor BIGINT NOT NULL DEFAULT 0 CHECK (outstanding_margin_or_ujrah_minor >= 0),
    unearned_deferred_margin_minor BIGINT NOT NULL DEFAULT 0 CHECK (unearned_deferred_margin_minor >= 0),
    outstanding_fees_minor         BIGINT NOT NULL DEFAULT 0 CHECK (outstanding_fees_minor >= 0),
    outstanding_tawidh_minor       BIGINT NOT NULL DEFAULT 0 CHECK (outstanding_tawidh_minor >= 0),
    outstanding_tazir_charity_minor BIGINT NOT NULL DEFAULT 0 CHECK (outstanding_tazir_charity_minor >= 0),
    total_ibra_rebate_minor        BIGINT NOT NULL DEFAULT 0 CHECK (total_ibra_rebate_minor >= 0),
    -- 4-Lens Status Model
    lifecycle_status               TEXT NOT NULL DEFAULT 'DRAFT_AKAD' CHECK (lifecycle_status IN (
                                       'DRAFT_AKAD', 'SIGNED_PENDING_DISBURSEMENT', 'ACTIVE',
                                       'RESTRUCTURED_ACTIVE', 'CLOSED_SETTLED', 'CLOSED_EARLY_IBRA',
                                       'CLOSED_WRITTEN_OFF', 'CLOSED_CANCELLED_IQALAH'
                                   )),
    sharia_validity_status         TEXT NOT NULL DEFAULT 'PRE_AKAD' CHECK (sharia_validity_status IN (
                                       'PRE_AKAD', 'SAHIH', 'MAWQUF', 'FASID', 'BATIL'
                                   )),
    legal_status                   TEXT NOT NULL DEFAULT 'DRAFT' CHECK (legal_status IN (
                                       'DRAFT', 'REVIEW', 'SIGNED_BINDING', 'EXECUTED', 'VOIDED', 'TERMINATED'
                                   )),
    financial_status               TEXT NOT NULL DEFAULT 'OFF_BALANCE' CHECK (financial_status IN (
                                       'OFF_BALANCE', 'COMMITTED', 'ON_BALANCE_LIVE', 'SETTLED', 'WRITTEN_OFF'
                                   )),
    admin_status                   TEXT NOT NULL DEFAULT 'OPEN' CHECK (admin_status IN (
                                       'OPEN', 'PENDING_APPROVAL', 'ON_HOLD', 'CLOSED', 'ARCHIVED'
                                   )),
    version                        INT NOT NULL DEFAULT 1 CHECK (version >= 1),
    created_at                     TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                     TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    FOREIGN KEY (product_id, accounting_basis)
        REFERENCES product_factory.financing_products(product_id, accounting_basis) ON DELETE RESTRICT,
    CONSTRAINT chk_contract_dates CHECK (first_due_date >= akad_date AND maturity_date >= first_due_date),
    CONSTRAINT chk_contract_qimah_bounds CHECK (
        (qimah_haliyyah_minor IS NULL AND qimah_ismiyyah_minor IS NULL)
        OR (qimah_haliyyah_minor > 0 AND qimah_ismiyyah_minor >= qimah_haliyyah_minor)
    ),
    CONSTRAINT chk_contract_zero_margin_types CHECK (
        sharia_contract_type NOT IN ('QARDH', 'MUDHARABAH_FINANCING', 'MUSYARAKAH_MMQ')
        OR total_margin_or_ujrah_minor = 0
    ),
    CONSTRAINT chk_contract_disbursed_le_principal CHECK (disbursed_principal_minor <= principal_minor)
);

COMMENT ON TABLE financing.contracts IS
    'رأس عقود التمويل الحية (بديل m_loan بعد تفكيكه إلى 4 طبقات — 11 عقداً نقياً فقهياً): يفرض البدء بـ DRAFT_AKAD، بوابة مستند Akad الموقّع وفحص SLIK/CCRIS قبل التفعيل، تجميد الثمن الشرعي (صفر تركيب دين)، ونموذج العدسات الأربع مع قيم Qimah لفتوى 153/2022.';

CREATE INDEX IF NOT EXISTS idx_contracts_office_gist ON financing.contracts USING GIST (home_org_path);
CREATE INDEX IF NOT EXISTS idx_contracts_customer ON financing.contracts (customer_party_id, lifecycle_status);
CREATE INDEX IF NOT EXISTS idx_contracts_product ON financing.contracts (product_id, sharia_contract_type);

DROP TRIGGER IF EXISTS trg_contracts_no_del ON financing.contracts;
CREATE TRIGGER trg_contracts_no_del
    BEFORE DELETE ON financing.contracts
    FOR EACH ROW EXECUTE FUNCTION financing.fn_block_audit_erasure();

-- 3.2 `financing.murabaha_sale_terms` (1:1 for MURABAHA / MUTAJARA / TAWARRUQ)
CREATE TABLE IF NOT EXISTS financing.murabaha_sale_terms (
    contract_id                UUID PRIMARY KEY REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    acquisition_cost_minor     BIGINT NOT NULL CHECK (acquisition_cost_minor > 0),
    disclosed_margin_minor     BIGINT NOT NULL CHECK (disclosed_margin_minor >= 0),
    down_payment_minor         BIGINT NOT NULL DEFAULT 0 CHECK (down_payment_minor >= 0),
    gross_selling_price_minor  BIGINT NOT NULL CHECK (gross_selling_price_minor > 0),
    po_id                      UUID REFERENCES trade_asset.purchase_orders(po_id) ON DELETE RESTRICT,
    grn_id                     UUID REFERENCES trade_asset.goods_receipts_qabdh(grn_id) ON DELETE RESTRICT,
    lot_id                     UUID REFERENCES trade_asset.asset_inventory_lots(lot_id) ON DELETE RESTRICT,
    wakalah_mandate_id         UUID REFERENCES trade_asset.wakalah_purchase_mandates(mandate_id) ON DELETE RESTRICT,
    tracked_unit_id            UUID REFERENCES trade_asset.tracked_economic_units(unit_id) ON DELETE RESTRICT,
    hamish_hold_id             UUID REFERENCES funding.account_holds(hold_id) ON DELETE RESTRICT,
    supplier_party_id          UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    qabdh_verified_at          TIMESTAMPTZ NOT NULL,
    akad_signed_at             TIMESTAMPTZ NOT NULL,
    tawarruq_leg2_buyer_party_id UUID REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    tawarruq_exchange_code     TEXT,
    tawarruq_product_scope     TEXT,
    tawarruq_evidence_json     JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at                 TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                 TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_mrb_price_disclosure CHECK (gross_selling_price_minor = acquisition_cost_minor + disclosed_margin_minor),
    CONSTRAINT chk_mrb_dp_lt_price CHECK (down_payment_minor < gross_selling_price_minor),
    CONSTRAINT chk_mrb_qabdh_before_akad CHECK (qabdh_verified_at < akad_signed_at)
);

COMMENT ON TABLE financing.murabaha_sale_terms IS
    'تفاصيل بيع المرابحة والمتاجرة والتورّق (1:1): تمنع بيع ما ليس عند البنك (qabdh < akad)، وتمنع تكرار بيع نفس الوحدة/الوكالة/سند القبض، وتكسر حلقات العينة عبر المستفيد الحقيقي >=33.33% في التورق.';

CREATE UNIQUE INDEX IF NOT EXISTS uq_mrb_tracked_unit ON financing.murabaha_sale_terms (tracked_unit_id) WHERE tracked_unit_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS uq_mrb_wakalah_mandate ON financing.murabaha_sale_terms (wakalah_mandate_id) WHERE wakalah_mandate_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS uq_mrb_grn ON financing.murabaha_sale_terms (grn_id) WHERE grn_id IS NOT NULL;

DROP TRIGGER IF EXISTS trg_mrb_no_del ON financing.murabaha_sale_terms;
CREATE TRIGGER trg_mrb_no_del
    BEFORE DELETE ON financing.murabaha_sale_terms
    FOR EACH ROW EXECUTE FUNCTION financing.fn_block_audit_erasure();

-- 3.3 `financing.salam_istishna_terms` (1:1 for SALAM / ISTISHNA)
CREATE TABLE IF NOT EXISTS financing.salam_istishna_terms (
    contract_id                  UUID PRIMARY KEY REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    contract_mode                TEXT NOT NULL CHECK (contract_mode IN ('SALAM', 'ISTISHNA')),
    commodity_or_project_spec    TEXT NOT NULL CHECK (char_length(btrim(commodity_or_project_spec)) >= 5),
    quality_grade_spec           TEXT NOT NULL CHECK (char_length(btrim(quality_grade_spec)) >= 2),
    commodity_qty_minor          BIGINT NOT NULL CHECK (commodity_qty_minor > 0),
    unit_code                    TEXT NOT NULL,
    delivery_location            TEXT NOT NULL,
    delivery_date                DATE NOT NULL,
    salam_capital_due_date       DATE,
    debt_offset_as_capital       BOOLEAN NOT NULL DEFAULT FALSE CHECK (debt_offset_as_capital = FALSE),
    is_parallel_interconditional BOOLEAN NOT NULL DEFAULT FALSE CHECK (is_parallel_interconditional = FALSE),
    resold_before_qabdh          BOOLEAN NOT NULL DEFAULT FALSE CHECK (resold_before_qabdh = FALSE),
    parallel_contract_id         UUID REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    parallel_counterparty_id     UUID REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    tracked_unit_id              UUID REFERENCES trade_asset.tracked_economic_units(unit_id) ON DELETE RESTRICT,
    delivered_qty_minor          BIGINT NOT NULL DEFAULT 0 CHECK (delivered_qty_minor >= 0),
    handover_doc_id              UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    created_at                   TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                   TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_si_no_self_parallel CHECK (parallel_contract_id IS NULL OR parallel_contract_id <> contract_id),
    CONSTRAINT chk_si_delivered_le_qty CHECK (delivered_qty_minor <= commodity_qty_minor)
);

COMMENT ON TABLE financing.salam_istishna_terms IS
    'تفاصيل السلم والاستصناع (1:1): تمنع بيع الكالئ بالكالئ (debt_offset_as_capital = FALSE) والربط الشرطي في العقود المتوازية، وتتحقق من مهلة دفع رأس مال السلم حسب المرجعية (فوري 0 يوم في إندونيسيا والجمهور، <=3 أيام في AAOIFI/المالكية).';

DROP TRIGGER IF EXISTS trg_si_no_del ON financing.salam_istishna_terms;
CREATE TRIGGER trg_si_no_del
    BEFORE DELETE ON financing.salam_istishna_terms
    FOR EACH ROW EXECUTE FUNCTION financing.fn_block_audit_erasure();

-- 3.4 `financing.ijarah_imbt_terms` (1:1 for IJARAH / IMBT / IJARAH_MULTIJASA)
CREATE TABLE IF NOT EXISTS financing.ijarah_imbt_terms (
    contract_id                UUID PRIMARY KEY REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    lease_mode                 TEXT NOT NULL CHECK (lease_mode IN ('OPERATING_IJARAH', 'IMBT', 'IJARAH_MULTIJASA')),
    leased_lot_id              UUID REFERENCES trade_asset.asset_inventory_lots(lot_id) ON DELETE RESTRICT,
    tracked_unit_id            UUID REFERENCES trade_asset.tracked_economic_units(unit_id) ON DELETE RESTRICT,
    lessor_ownership_doc_id    UUID NOT NULL REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    major_maintenance_bearer   TEXT NOT NULL DEFAULT 'BANK_LESSOR' CHECK (major_maintenance_bearer = 'BANK_LESSOR'),
    takaful_asset_bearer       TEXT NOT NULL DEFAULT 'BANK_LESSOR' CHECK (takaful_asset_bearer = 'BANK_LESSOR'),
    rent_review_period_months  INT CHECK (rent_review_period_months IS NULL OR rent_review_period_months >= 1),
    rent_floor_bps             INT CHECK (rent_floor_bps IS NULL OR rent_floor_bps >= 0),
    rent_cap_bps               INT CHECK (rent_cap_bps IS NULL OR rent_cap_bps >= 0),
    imbt_transfer_wad_id       UUID REFERENCES origination.contract_promises_wad(wad_id) ON DELETE RESTRICT,
    imbt_transfer_mechanism    TEXT CHECK (imbt_transfer_mechanism IS NULL OR imbt_transfer_mechanism IN (
                                   'SEPARATE_HIBAH_DEED', 'SEPARATE_NOMINAL_BAY_DEED',
                                   'SEPARATE_GRADUAL_BAY', 'CONDITIONAL_HIBAH_SEPARATE_EXECUTION'
                               )),
    imbt_title_transfer_doc_id UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    title_transferred_on       DATE,
    created_at                 TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                 TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_ijarah_floor_cap CHECK (rent_floor_bps IS NULL OR rent_cap_bps IS NULL OR rent_cap_bps >= rent_floor_bps)
);

COMMENT ON TABLE financing.ijarah_imbt_terms IS
    'تفاصيل الإجارة والإجارة المنتهية بالتمليك والخدمات (1:1): تُبقي الصيانة الأساسية والتأمين التكافلي على المؤجّر (البنك)، وتمنع نقل الملكية التلقائي وتشترط وعداً مستقلاً وسند هبة/بيع منفصلاً عن عقد الإجارة.';

CREATE UNIQUE INDEX IF NOT EXISTS uq_ijarah_tracked_unit ON financing.ijarah_imbt_terms (tracked_unit_id) WHERE tracked_unit_id IS NOT NULL;

DROP TRIGGER IF EXISTS trg_ijarah_no_del ON financing.ijarah_imbt_terms;
CREATE TRIGGER trg_ijarah_no_del
    BEFORE DELETE ON financing.ijarah_imbt_terms
    FOR EACH ROW EXECUTE FUNCTION financing.fn_block_audit_erasure();

-- 3.5 `financing.partnership_terms` (1:1 for MUDHARABAH_FINANCING / MUSYARAKAH_MMQ)
CREATE TABLE IF NOT EXISTS financing.partnership_terms (
    contract_id                    UUID PRIMARY KEY REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    partnership_mode               TEXT NOT NULL CHECK (partnership_mode IN ('MUDHARABAH', 'MUSYARAKAH_PERMANENT', 'MUSYARAKAH_MMQ')),
    initial_bank_capital_minor     BIGINT NOT NULL CHECK (initial_bank_capital_minor > 0),
    initial_customer_capital_minor BIGINT NOT NULL DEFAULT 0 CHECK (initial_customer_capital_minor >= 0),
    current_bank_capital_minor     BIGINT NOT NULL CHECK (current_bank_capital_minor >= 0),
    current_customer_capital_minor BIGINT NOT NULL DEFAULT 0 CHECK (current_customer_capital_minor >= 0),
    bank_profit_nisbah_bps         INT NOT NULL CHECK (bank_profit_nisbah_bps BETWEEN 1 AND 9999),
    customer_profit_nisbah_bps     INT NOT NULL CHECK (customer_profit_nisbah_bps BETWEEN 1 AND 9999),
    bank_loss_share_bps            INT NOT NULL CHECK (bank_loss_share_bps BETWEEN 0 AND 10000),
    customer_loss_share_bps        INT NOT NULL CHECK (customer_loss_share_bps BETWEEN 0 AND 10000),
    capital_guaranteed_by_customer BOOLEAN NOT NULL DEFAULT FALSE CHECK (capital_guaranteed_by_customer = FALSE),
    profit_sharing_basis           TEXT NOT NULL CHECK (profit_sharing_basis IN ('REVENUE_SHARING', 'PROFIT_AND_LOSS_SHARING')),
    mmq_total_units                INT CHECK (mmq_total_units IS NULL OR mmq_total_units >= 1),
    mmq_bank_remaining_units       INT CHECK (mmq_bank_remaining_units IS NULL OR mmq_bank_remaining_units >= 0),
    mmq_unit_pricing_basis         TEXT CHECK (mmq_unit_pricing_basis IS NULL OR mmq_unit_pricing_basis IN ('MARKET_VALUE_AT_BUYOUT', 'HISTORICAL_PAR_ID_MY_ONLY')),
    mmq_buyout_wad_id              UUID REFERENCES origination.contract_promises_wad(wad_id) ON DELETE RESTRICT,
    tracked_unit_id                UUID REFERENCES trade_asset.tracked_economic_units(unit_id) ON DELETE RESTRICT,
    created_at                     TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                     TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_part_profit_sum CHECK ((bank_profit_nisbah_bps + customer_profit_nisbah_bps) = 10000),
    CONSTRAINT chk_part_loss_sum CHECK ((bank_loss_share_bps + customer_loss_share_bps) = 10000),
    CONSTRAINT chk_part_mmq_units CHECK (mmq_total_units IS NULL OR mmq_bank_remaining_units <= mmq_total_units),
    CONSTRAINT chk_partnership_exact_loss_ratio CHECK (
        (current_customer_capital_minor = 0 AND bank_loss_share_bps = 10000 AND customer_loss_share_bps = 0)
        OR (
            current_bank_capital_minor > 0 AND current_customer_capital_minor > 0
            AND ABS(
                (bank_loss_share_bps::NUMERIC * (current_bank_capital_minor + current_customer_capital_minor)::NUMERIC)
                - (current_bank_capital_minor::NUMERIC * 10000::NUMERIC)
            ) <= ((current_bank_capital_minor + current_customer_capital_minor)::NUMERIC / 2::NUMERIC)
        )
    )
);

COMMENT ON TABLE financing.partnership_terms IS
    'تفاصيل المضاربة والمشاركة المتناقصة MMQ (1:1): تحظر ضمان رأس المال، وتفرض تطابق نسبة تحمل الخسارة مع حصة رأس المال رياضياً بدقة 0.5 نقطة أساس (صفر FLOAT)، وتحظر تسعير شراء وحدات MMQ بالقيمة التاريخية تحت AAOIFI/SAMA.';

DROP TRIGGER IF EXISTS trg_part_no_del ON financing.partnership_terms;
CREATE TRIGGER trg_part_no_del
    BEFORE DELETE ON financing.partnership_terms
    FOR EACH ROW EXECUTE FUNCTION financing.fn_block_audit_erasure();

-- 3.6 `financing.working_capital_terms` (6D Unified Replacement of 15 `m_wc_loan*` Tables!)
CREATE TABLE IF NOT EXISTS financing.working_capital_terms (
    contract_id                         UUID PRIMARY KEY REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    facility_mode                       TEXT NOT NULL CHECK (facility_mode IN ('PRKS_MUSYARAKAH_LINE', 'MURABAHA_TRADE_REVOLVING', 'WAKALAH_TRADE_LINE')),
    revolving_limit_minor               BIGINT NOT NULL CHECK (revolving_limit_minor > 0),
    utilized_minor                      BIGINT NOT NULL DEFAULT 0 CHECK (utilized_minor >= 0),
    min_drawdown_minor                  BIGINT NOT NULL CHECK (min_drawdown_minor > 0),
    expiry_date                         DATE NOT NULL,
    requires_trade_invoice_per_drawdown BOOLEAN NOT NULL DEFAULT TRUE,
    zakat_hawl_anchor_date              DATE,
    zakat_rounding_mode                 TEXT NOT NULL DEFAULT 'CEIL_AHABBU_LIL_FUQARA' CHECK (zakat_rounding_mode IN ('CEIL_AHABBU_LIL_FUQARA', 'AAOIFI_25775_CONVENTION', 'HALF_UP_STANDARD')),
    created_at                          TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                          TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_wc_utilized_le_limit CHECK (utilized_minor <= revolving_limit_minor),
    CONSTRAINT chk_wc_min_le_limit CHECK (min_drawdown_minor <= revolving_limit_minor)
);

COMMENT ON TABLE financing.working_capital_terms IS
    'تفاصيل تسهيلات رأس المال العامل الشرعي (Modal Kerja Syariah — بديل 15 جدولاً منسوخاً m_wc_loan* في Fineract): تخلو تماماً من خصم الفوائد الربوي وتدعم خطاف حول الزكاة وتقريب CEIL.';

DROP TRIGGER IF EXISTS trg_wc_no_del ON financing.working_capital_terms;
CREATE TRIGGER trg_wc_no_del
    BEFORE DELETE ON financing.working_capital_terms
    FOR EACH ROW EXECUTE FUNCTION financing.fn_block_audit_erasure();

-- 3.7 `financing.contract_disbursement_tranches` (6A.12 — Blocks SALAM multi-tranche!)
CREATE TABLE IF NOT EXISTS financing.contract_disbursement_tranches (
    tranche_id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id           UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    tranche_no            INT NOT NULL CHECK (tranche_no >= 1),
    expected_date         DATE NOT NULL,
    planned_amount_minor  BIGINT NOT NULL CHECK (planned_amount_minor > 0),
    disbursed_amount_minor BIGINT NOT NULL DEFAULT 0 CHECK (disbursed_amount_minor >= 0),
    disbursed_on          DATE,
    progress_pct_bps      INT CHECK (progress_pct_bps IS NULL OR progress_pct_bps BETWEEN 0 AND 10000),
    progress_cert_doc_id  UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    status                TEXT NOT NULL DEFAULT 'PLANNED' CHECK (status IN ('PLANNED', 'APPROVED_FOR_RELEASE', 'DISBURSED', 'CANCELLED')),
    created_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (contract_id, tranche_no),
    CONSTRAINT chk_tranche_disb_le_plan CHECK (disbursed_amount_minor <= planned_amount_minor)
);

COMMENT ON TABLE financing.contract_disbursement_tranches IS
    'دفعات الصرف المرحلي للعقد (بديل m_loan_disbursement_detail): تحظر الصرف المتعدد في السلم، وتشترط شهادة إنجاز موثّقة في الاستصناع والمشاركة المتناقصة قبل الصرف.';

-- 3.8 `financing.contract_status_history` (6A.13 — Append-Only)
CREATE TABLE IF NOT EXISTS financing.contract_status_history (
    history_id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id         UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    lens_kind           TEXT NOT NULL CHECK (lens_kind IN ('LIFECYCLE', 'SHARIA_VALIDITY', 'LEGAL', 'FINANCIAL', 'ADMIN')),
    from_status         TEXT NOT NULL,
    to_status           TEXT NOT NULL,
    business_date       DATE NOT NULL,
    reason_note         TEXT,
    changed_by_staff_id UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    recorded_at         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE financing.contract_status_history IS
    'سجل تاريخي إلحاقي غير قابل للتعديل لكل تحول في حالات العقد عبر العدسات الأربع (بديل m_loan_status_change_history).';

DROP TRIGGER IF EXISTS trg_contract_stat_hist_ao ON financing.contract_status_history;
CREATE TRIGGER trg_contract_stat_hist_ao
    BEFORE UPDATE OR DELETE ON financing.contract_status_history
    FOR EACH ROW EXECUTE FUNCTION financing.fn_block_audit_erasure();

-- 3.9 `financing.contract_officer_history` (2D.3 — Non-overlapping DATERANGE)
CREATE TABLE IF NOT EXISTS financing.contract_officer_history (
    history_id       UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id      UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    officer_staff_id UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    assigned_range   DATERANGE NOT NULL CHECK (NOT isempty(assigned_range)),
    created_at       TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    EXCLUDE USING GIST (contract_id WITH =, assigned_range WITH &&)
);

COMMENT ON TABLE financing.contract_officer_history IS
    'سجل إسناد مسؤول الحساب للعقد (DATERANGE + GiST يمنع تداخل مسؤولَين لنفس العقد في وقت واحد).';

-- 3.10 `financing.contract_allocation_rules` (6B.4 + 6B.6 — HORIZONTAL/VERTICAL + DPS gate)
CREATE TABLE IF NOT EXISTS financing.contract_allocation_rules (
    rule_id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id              UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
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
    UNIQUE (contract_id, direction, transaction_type)
);

COMMENT ON TABLE financing.contract_allocation_rules IS
    'شلال توزيع السداد والاسترداد على مستوى العقد (HORIZONTAL / VERTICAL — بديل m_loan_payment_allocation_rule وm_loan_credit_allocation_rule) مع بوابة اعتماد DPS_SC_MEM.';

-- 3.11 `financing.contract_benchmarks` (2D.2 — Bans Floating on Fixed Contracts)
CREATE TABLE IF NOT EXISTS financing.contract_benchmarks (
    contract_id    UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    benchmark_code TEXT NOT NULL REFERENCES ref_data.benchmark_rates(benchmark_code) ON DELETE RESTRICT,
    usage_mode     TEXT NOT NULL CHECK (usage_mode IN ('PRE_CONTRACT_PRICING_ONLY', 'PERIODIC_IJARAH_RENT_REVIEW', 'SHADOW_YIELD_ANALYTICS')),
    spread_bps     INT NOT NULL DEFAULT 0 CHECK (spread_bps BETWEEN -2000 AND 5000),
    PRIMARY KEY (contract_id, benchmark_code)
);

COMMENT ON TABLE financing.contract_benchmarks IS
    'ربط العقد بمؤشر مرجعي (بديل m_loan_rate): يُحظر الربط العائم على المرابحة والسلم والاستصناع والقرض، ويُقصر على مراجعة أجرة الإجارة أو التحليل المحاسبي.';

-- 3.12 `financing.schedule_versions` (6A.15 — Immutable Snapshot Versions, avoids O(M^2)!)
CREATE TABLE IF NOT EXISTS financing.schedule_versions (
    version_id        UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id       UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    version_no        INT NOT NULL CHECK (version_no >= 1),
    change_reason     TEXT NOT NULL CHECK (change_reason IN ('INITIAL_AKAD', 'RESTRUCTURING_RESCHEDULE', 'BACKDATED_REPLAY', 'IBRA_EARLY_SETTLEMENT', 'IJARAH_RENT_REVIEW')),
    is_current        BOOLEAN NOT NULL DEFAULT TRUE,
    created_by_staff_id UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (contract_id, version_no)
);

COMMENT ON TABLE financing.schedule_versions IS
    'نسخ جداول الأقساط المجمّدة (تمنع تضخم O(M^2) لأن النسخة الجديدة لا تُنشأ إلا عند إعادة الجدولة أو إعادة التشغيل أو مراجعة الإجارة، لا مع كل سداد عادي).';

CREATE UNIQUE INDEX IF NOT EXISTS uq_current_schedule_version
    ON financing.schedule_versions (contract_id)
    WHERE is_current = TRUE;

-- 3.13 `financing.repayment_schedules` (6A.14 — Composite UNIQUE(contract_id, schedule_id)!)
CREATE TABLE IF NOT EXISTS financing.repayment_schedules (
    schedule_id                 UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id                 UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    version_id                  UUID NOT NULL REFERENCES financing.schedule_versions(version_id) ON DELETE RESTRICT,
    installment_no              INT NOT NULL CHECK (installment_no >= 1),
    from_date                   DATE NOT NULL,
    due_date                    DATE NOT NULL,
    principal_due_minor         BIGINT NOT NULL DEFAULT 0 CHECK (principal_due_minor >= 0),
    margin_or_ujrah_due_minor   BIGINT NOT NULL DEFAULT 0 CHECK (margin_or_ujrah_due_minor >= 0),
    fee_due_minor               BIGINT NOT NULL DEFAULT 0 CHECK (fee_due_minor >= 0),
    principal_paid_minor        BIGINT NOT NULL DEFAULT 0 CHECK (principal_paid_minor >= 0),
    margin_or_ujrah_paid_minor  BIGINT NOT NULL DEFAULT 0 CHECK (margin_or_ujrah_paid_minor >= 0),
    fee_paid_minor              BIGINT NOT NULL DEFAULT 0 CHECK (fee_paid_minor >= 0),
    ibra_waived_margin_minor    BIGINT NOT NULL DEFAULT 0 CHECK (ibra_waived_margin_minor >= 0),
    is_fully_paid               BOOLEAN GENERATED ALWAYS AS (
                                    principal_paid_minor = principal_due_minor
                                    AND (margin_or_ujrah_paid_minor + ibra_waived_margin_minor) = margin_or_ujrah_due_minor
                                    AND fee_paid_minor = fee_due_minor
                                ) STORED,
    obligations_met_on          DATE,
    UNIQUE (version_id, installment_no),
    UNIQUE (contract_id, schedule_id),
    CONSTRAINT chk_sched_dates CHECK (due_date >= from_date),
    CONSTRAINT chk_sched_prin_paid CHECK (principal_paid_minor <= principal_due_minor),
    CONSTRAINT chk_sched_mrg_paid CHECK ((margin_or_ujrah_paid_minor + ibra_waived_margin_minor) <= margin_or_ujrah_due_minor),
    CONSTRAINT chk_sched_fee_paid CHECK (fee_paid_minor <= fee_due_minor)
);

COMMENT ON TABLE financing.repayment_schedules IS
    'جدول الأقساط التعاقدية بمبالغ BIGINT دقيقة (بديل m_loan_repayment_schedule): يفرض حفظ مجموع الأصل والهامش مقارنةً برأس العقد ويحمي من الدفع الزائد أو التخصيص بين عقدَين مختلفين.';

CREATE INDEX IF NOT EXISTS idx_repay_sched_due ON financing.repayment_schedules (contract_id, due_date) WHERE NOT is_fully_paid;

-- 3.14 `financing.contract_transactions` (6A.16 — STRICTLY APPEND-ONLY!)
CREATE TABLE IF NOT EXISTS financing.contract_transactions (
    tx_id                       UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id                 UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    jurisdiction_code           TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    office_code                 TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path               extensions.ltree NOT NULL,
    tx_type                     TEXT NOT NULL CHECK (tx_type IN (
                                    'DISBURSEMENT', 'REPAYMENT', 'EARLY_SETTLEMENT', 'IBRA_REBATE',
                                    'MARGIN_ACCRUAL', 'FEE_PAYMENT', 'TAWIDH_ASSESSMENT', 'TAWIDH_PAYMENT',
                                    'TAZIR_CHARITY_ASSESSMENT', 'TAZIR_CHARITY_PAYMENT',
                                    'WRITE_OFF', 'RECOVERY_AFTER_WRITEOFF', 'REVERSAL'
                                )),
    currency_code               TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    amount_minor                BIGINT NOT NULL CHECK (amount_minor > 0),
    principal_portion_minor     BIGINT NOT NULL DEFAULT 0 CHECK (principal_portion_minor >= 0),
    margin_or_ujrah_portion_minor BIGINT NOT NULL DEFAULT 0 CHECK (margin_or_ujrah_portion_minor >= 0),
    fee_portion_minor           BIGINT NOT NULL DEFAULT 0 CHECK (fee_portion_minor >= 0),
    tawidh_portion_minor        BIGINT NOT NULL DEFAULT 0 CHECK (tawidh_portion_minor >= 0),
    tazir_portion_minor         BIGINT NOT NULL DEFAULT 0 CHECK (tazir_portion_minor >= 0),
    ibra_rebate_minor           BIGINT NOT NULL DEFAULT 0 CHECK (ibra_rebate_minor >= 0),
    business_date               DATE NOT NULL,
    value_date                  DATE NOT NULL,
    idempotency_key             TEXT NOT NULL UNIQUE CHECK (char_length(idempotency_key) BETWEEN 1 AND 255),
    reverses_tx_id              UUID UNIQUE REFERENCES financing.contract_transactions(tx_id) ON DELETE RESTRICT,
    settlement_deposit_txn_id   UUID REFERENCES funding.deposit_transactions(txn_id) ON DELETE RESTRICT,
    gl_batch_ref                BIGINT, -- Logical pointer ONLY (zero FK to accounting!)
    evidence_doc_id             UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    recorded_by_staff_id        UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    note                        TEXT,
    created_at                  TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (contract_id, tx_id),
    CONSTRAINT chk_fin_tx_reversal_pair CHECK ((tx_type = 'REVERSAL') = (reverses_tx_id IS NOT NULL))
);

COMMENT ON TABLE financing.contract_transactions IS
    'حركات التمويل الإلحاقية غير القابلة للتعديل أو الحذف (بديل m_loan_transaction): تمنع العكس المزدوج وعكس العكس، وتفرض فتوى DSN-MUI 153/2022 للإبراء الإلزامي وحظر التعزير على المُعسر وتوجيهه إلى صندوق الأموال الخيرية (Dana Kebajikan — 262100).';

CREATE UNIQUE INDEX IF NOT EXISTS uq_contract_tx_settlement_dep_txn
    ON financing.contract_transactions (settlement_deposit_txn_id)
    WHERE settlement_deposit_txn_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_contract_tx_office_gist ON financing.contract_transactions USING GIST (home_org_path);
CREATE INDEX IF NOT EXISTS idx_contract_tx_contract_date ON financing.contract_transactions (contract_id, business_date, created_at);

DROP TRIGGER IF EXISTS trg_contract_tx_ao ON financing.contract_transactions;
CREATE TRIGGER trg_contract_tx_ao
    BEFORE UPDATE OR DELETE ON financing.contract_transactions
    FOR EACH ROW EXECUTE FUNCTION financing.fn_block_audit_erasure();

-- 3.15 `financing.transaction_relations` (6A.17 — Composite Same-Contract FKs!)
CREATE TABLE IF NOT EXISTS financing.transaction_relations (
    relation_id   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id   UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    from_tx_id    UUID NOT NULL,
    to_tx_id      UUID NOT NULL,
    relation_type TEXT NOT NULL CHECK (relation_type IN ('REVERSAL', 'CHARGEBACK', 'IBRA_REBATE', 'RECOVERY_AFTER_WRITEOFF', 'FEE_ADJUSTMENT')),
    created_at    TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    FOREIGN KEY (contract_id, from_tx_id) REFERENCES financing.contract_transactions(contract_id, tx_id) ON DELETE RESTRICT,
    FOREIGN KEY (contract_id, to_tx_id)   REFERENCES financing.contract_transactions(contract_id, tx_id) ON DELETE RESTRICT,
    CONSTRAINT chk_tx_rel_distinct CHECK (from_tx_id <> to_tx_id),
    UNIQUE (contract_id, from_tx_id, to_tx_id, relation_type)
);

COMMENT ON TABLE financing.transaction_relations IS
    'الروابط السببية الإلحاقية بين حركات نفس العقد فقط (بديل m_loan_transaction_relation) بمفاتيح أجنبية مركّبة تمنع الربط عبر عقدَين مختلفين.';

DROP TRIGGER IF EXISTS trg_tx_rel_ao ON financing.transaction_relations;
CREATE TRIGGER trg_tx_rel_ao
    BEFORE UPDATE OR DELETE ON financing.transaction_relations
    FOR EACH ROW EXECUTE FUNCTION financing.fn_block_audit_erasure();

-- 3.16 `financing.transaction_installment_allocations` (6A.18 — Composite Same-Contract FKs!)
CREATE TABLE IF NOT EXISTS financing.transaction_installment_allocations (
    allocation_id                 UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id                   UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    tx_id                         UUID NOT NULL,
    schedule_id                   UUID NOT NULL,
    principal_minor               BIGINT NOT NULL DEFAULT 0 CHECK (principal_minor >= 0),
    margin_or_ujrah_minor         BIGINT NOT NULL DEFAULT 0 CHECK (margin_or_ujrah_minor >= 0),
    fee_minor                     BIGINT NOT NULL DEFAULT 0 CHECK (fee_minor >= 0),
    tawidh_minor                  BIGINT NOT NULL DEFAULT 0 CHECK (tawidh_minor >= 0),
    tazir_minor                   BIGINT NOT NULL DEFAULT 0 CHECK (tazir_minor >= 0),
    ibra_rebate_minor             BIGINT NOT NULL DEFAULT 0 CHECK (ibra_rebate_minor >= 0),
    created_at                    TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    FOREIGN KEY (contract_id, tx_id)       REFERENCES financing.contract_transactions(contract_id, tx_id) ON DELETE RESTRICT,
    FOREIGN KEY (contract_id, schedule_id) REFERENCES financing.repayment_schedules(contract_id, schedule_id) ON DELETE RESTRICT,
    CONSTRAINT chk_alloc_nonzero CHECK ((principal_minor + margin_or_ujrah_minor + fee_minor + tawidh_minor + tazir_minor + ibra_rebate_minor) > 0)
);

COMMENT ON TABLE financing.transaction_installment_allocations IS
    'توزيع كل حركة سداد على الأقساط (بديل m_loan_transaction_repayment_schedule_mapping): إلحاق فقط بمبالغ >= 0 ومفاتيح مركّبة تمنع التخصيص عبر عقدَين مختلفين.';

DROP TRIGGER IF EXISTS trg_tx_alloc_ao ON financing.transaction_installment_allocations;
CREATE TRIGGER trg_tx_alloc_ao
    BEFORE UPDATE OR DELETE ON financing.transaction_installment_allocations
    FOR EACH ROW EXECUTE FUNCTION financing.fn_block_audit_erasure();

-- 3.17 `financing.deferred_items` (6B.9 + 6B.10 + 2D.3 — Blocks CASH_BASED & separates clawback!)
CREATE TABLE IF NOT EXISTS financing.deferred_items (
    item_id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id                UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    item_kind                  TEXT NOT NULL CHECK (item_kind IN ('DEFERRED_ORIGINATION_COST', 'DEFERRED_UJRAH_FEE', 'DEFERRED_MARGIN_ADJUSTMENT')),
    currency_code              TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    original_amount_minor      BIGINT NOT NULL CHECK (original_amount_minor > 0),
    amortized_amount_minor     BIGINT NOT NULL DEFAULT 0 CHECK (amortized_amount_minor >= 0),
    clawback_amount_minor      BIGINT NOT NULL DEFAULT 0 CHECK (clawback_amount_minor >= 0),
    remaining_amount_minor     BIGINT GENERATED ALWAYS AS (
                                   original_amount_minor - amortized_amount_minor - clawback_amount_minor
                               ) STORED,
    start_date                 DATE NOT NULL,
    end_date                   DATE NOT NULL CHECK (end_date >= start_date),
    status                     TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'FULLY_AMORTIZED', 'CLAWED_BACK')),
    created_at                 TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_deferred_bounds CHECK ((amortized_amount_minor + clawback_amount_minor) <= original_amount_minor)
);

COMMENT ON TABLE financing.deferred_items IS
    'البنود المؤجَّلة للاعتراف المحاسبي فقط (PSAK 402/413 — توحيد buy_down/capitalized_income/deferred_charge دون رسملة فوائد): ممنوعة على العقود النقدية CASH_BASED وتفصل الاسترداد (clawback) لحماية قيود >= 0.';

-- 3.18 `financing.deferred_item_amortizations` (6B.8 — Append-Only)
CREATE TABLE IF NOT EXISTS financing.deferred_item_amortizations (
    amortization_id  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id      UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    item_id          UUID NOT NULL REFERENCES financing.deferred_items(item_id) ON DELETE RESTRICT,
    entry_kind       TEXT NOT NULL CHECK (entry_kind IN ('AMORTIZATION', 'CLAWBACK')),
    amount_minor     BIGINT NOT NULL CHECK (amount_minor > 0),
    business_date    DATE NOT NULL,
    gl_batch_ref     BIGINT,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE financing.deferred_item_amortizations IS
    'سجل الإطفاء والاسترداد الإلحاقي للبنود المؤجَّلة (بديل m_loan_amortization_allocation_mapping).';

DROP TRIGGER IF EXISTS trg_def_amort_ao ON financing.deferred_item_amortizations;
CREATE TRIGGER trg_def_amort_ao
    BEFORE UPDATE OR DELETE ON financing.deferred_item_amortizations
    FOR EACH ROW EXECUTE FUNCTION financing.fn_block_audit_erasure();

-- 3.19 `financing.contract_charges` (6B.11 + 2D.3 — Ta'zir 262100 + Solvency + Ta'widh Proof!)
CREATE TABLE IF NOT EXISTS financing.contract_charges (
    charge_id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id              UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    charge_code              TEXT NOT NULL REFERENCES product_factory.charge_definitions(charge_code) ON DELETE RESTRICT,
    charge_sharia_kind       TEXT NOT NULL CHECK (charge_sharia_kind IN ('UJRAH_SERVICE', 'TAZIR_CHARITY', 'TAWIDH_ACTUAL_LOSS')),
    target_gl_code           TEXT NOT NULL,
    target_installment_no    INT CHECK (target_installment_no IS NULL OR target_installment_no >= 1),
    currency_code            TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    assessed_amount_minor    BIGINT NOT NULL CHECK (assessed_amount_minor > 0),
    paid_amount_minor        BIGINT NOT NULL DEFAULT 0 CHECK (paid_amount_minor >= 0),
    waived_amount_minor      BIGINT NOT NULL DEFAULT 0 CHECK (waived_amount_minor >= 0),
    solvency_verified        BOOLEAN NOT NULL DEFAULT FALSE,
    force_majeure_excluded   BOOLEAN NOT NULL DEFAULT TRUE,
    actual_loss_proof_doc_id UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    due_date                 DATE NOT NULL,
    status                   TEXT NOT NULL DEFAULT 'UNPAID' CHECK (status IN ('UNPAID', 'PARTIALLY_PAID', 'PAID', 'WAIVED')),
    maker_staff_id           UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    waived_by_staff_id       UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    created_at               TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at               TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (contract_id, charge_id),
    CONSTRAINT chk_cc_tazir_262100 CHECK (charge_sharia_kind <> 'TAZIR_CHARITY' OR target_gl_code = '262100'),
    CONSTRAINT chk_cc_tawidh_doc CHECK (charge_sharia_kind <> 'TAWIDH_ACTUAL_LOSS' OR actual_loss_proof_doc_id IS NOT NULL),
    CONSTRAINT chk_cc_bounds CHECK ((paid_amount_minor + waived_amount_minor) <= assessed_amount_minor),
    CONSTRAINT chk_cc_waiver_4eyes CHECK (waived_by_staff_id IS NULL OR waived_by_staff_id <> maker_staff_id)
);

COMMENT ON TABLE financing.contract_charges IS
    'رسوم وغرامات العقد (بديل m_loan_charge): توجّه Ta''zir حصراً إلى صندوق الأموال الخيرية (Dana Kebajikan — 262100)، وتحظره على المُعسر وتحت SAMA، وتشترط مستند التكلفة الفعلية لـ Ta''widh، وتفرض 4-Eyes عند الإعفاء.';

-- 3.20 `financing.contract_charge_settlements` (6B.12 — Append-Only, Composite Same-Contract FKs!)
CREATE TABLE IF NOT EXISTS financing.contract_charge_settlements (
    settlement_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id   UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    tx_id         UUID NOT NULL,
    charge_id     UUID NOT NULL,
    amount_minor  BIGINT NOT NULL CHECK (amount_minor > 0),
    created_at    TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    FOREIGN KEY (contract_id, tx_id)     REFERENCES financing.contract_transactions(contract_id, tx_id) ON DELETE RESTRICT,
    FOREIGN KEY (contract_id, charge_id) REFERENCES financing.contract_charges(contract_id, charge_id) ON DELETE RESTRICT
);

COMMENT ON TABLE financing.contract_charge_settlements IS
    'سداد رسوم وغرامات العقد (إلحاق فقط — بديل m_loan_charge_paid_by) بمفاتيح مركّبة تمنع السداد بين عقدَين مختلفين.';

DROP TRIGGER IF EXISTS trg_cc_settle_ao ON financing.contract_charge_settlements;
CREATE TRIGGER trg_cc_settle_ao
    BEFORE UPDATE OR DELETE ON financing.contract_charge_settlements
    FOR EACH ROW EXECUTE FUNCTION financing.fn_block_audit_erasure();

-- 3.21 `financing.contract_charge_taxes` (6B.13 — Append-Only)
CREATE TABLE IF NOT EXISTS financing.contract_charge_taxes (
    tax_row_id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id        UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    charge_id          UUID NOT NULL,
    tax_component_code TEXT NOT NULL REFERENCES ref_data.tax_components(tax_component_code) ON DELETE RESTRICT,
    tax_amount_minor   BIGINT NOT NULL CHECK (tax_amount_minor > 0),
    created_at         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    FOREIGN KEY (contract_id, charge_id) REFERENCES financing.contract_charges(contract_id, charge_id) ON DELETE RESTRICT
);

COMMENT ON TABLE financing.contract_charge_taxes IS
    'ضرائب رسوم العقد متعددة الدول (PPN / VAT / SST — بديل m_loan_charge_tax_details).';

DROP TRIGGER IF EXISTS trg_cc_tax_ao ON financing.contract_charge_taxes;
CREATE TRIGGER trg_cc_tax_ao
    BEFORE UPDATE OR DELETE ON financing.contract_charge_taxes
    FOR EACH ROW EXECUTE FUNCTION financing.fn_block_audit_erasure();

-- 3.22 `financing.post_dated_instruments` (6A.19 — RESTRICT, BIGINT, 3-col UNIQUE!)
CREATE TABLE IF NOT EXISTS financing.post_dated_instruments (
    pdc_id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id        UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    schedule_id        UUID NOT NULL,
    issuing_bank_code  TEXT NOT NULL,
    drawer_account_no  TEXT NOT NULL,
    instrument_no      TEXT NOT NULL,
    instrument_kind    TEXT NOT NULL CHECK (instrument_kind IN ('PDC_CHECK', 'BILYET_GIRO_MUNDUR')),
    currency_code      TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    amount_minor       BIGINT NOT NULL CHECK (amount_minor > 0),
    maturity_date      DATE NOT NULL,
    status             TEXT NOT NULL DEFAULT 'HELD_IN_CUSTODY' CHECK (status IN ('HELD_IN_CUSTODY', 'PRESENTED', 'CLEARED', 'BOUNCED', 'RETURNED_CANCELLED')),
    settlement_tx_id   UUID,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (issuing_bank_code, drawer_account_no, instrument_no),
    FOREIGN KEY (contract_id, schedule_id)      REFERENCES financing.repayment_schedules(contract_id, schedule_id) ON DELETE RESTRICT,
    FOREIGN KEY (contract_id, settlement_tx_id) REFERENCES financing.contract_transactions(contract_id, tx_id) ON DELETE RESTRICT
);

COMMENT ON TABLE financing.post_dated_instruments IS
    'الشيكات المؤجّلة وBilyet Giro Mundur (بديل m_repayment_with_post_dated_checks): يزيل ON DELETE CASCADE الخطير، يوحّد المبلغ إلى BIGINT، ويصحّح الفرادة إلى (البنك + الحساب + رقم الورقة).';

CREATE UNIQUE INDEX IF NOT EXISTS uq_pdc_settlement_tx
    ON financing.post_dated_instruments (settlement_tx_id)
    WHERE settlement_tx_id IS NOT NULL;

-- 3.23 `financing.restructuring_requests` (6B.17 — POJK 40/2019 & DSN-MUI 47/48/49!)
CREATE TABLE IF NOT EXISTS financing.restructuring_requests (
    request_id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id          UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    request_kind         TEXT NOT NULL CHECK (request_kind IN ('RESCHEDULING_48_2005', 'RECONDITIONING_47_2005', 'REAGING_RELIEF', 'PARTIAL_IBRA_SETTLEMENT')),
    requested_date       DATE NOT NULL,
    justification_note   TEXT NOT NULL,
    supporting_doc_id    UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    approval_ticket_id   UUID REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    requested_by_staff_id UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    approved_by_staff_id UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    status               TEXT NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING', 'APPROVED', 'APPLIED', 'REJECTED', 'WITHDRAWN')),
    created_at           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (contract_id, request_id),
    CONSTRAINT chk_restruct_4eyes CHECK (approved_by_staff_id IS NULL OR approved_by_staff_id <> requested_by_staff_id)
);

COMMENT ON TABLE financing.restructuring_requests IS
    'طلبات إعادة الهيكلة (Restrukturisasi — POJK 40/2019 وفتاوى DSN-MUI 47/48/49): تشترط تذكرة موافقة 4/6-Eyes قبل الاعتماد والتطبيق وتمنع زيادة هامش المرابحة.';

-- 3.24 `financing.contract_term_modifications` (6B.14 — Append-Only, Anti-Margin Inflation!)
CREATE TABLE IF NOT EXISTS financing.contract_term_modifications (
    modification_id        UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id            UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    modification_kind      TEXT NOT NULL CHECK (modification_kind IN ('TENOR_EXTENSION', 'INSTALLMENT_HOLIDAY', 'MATURITY_SHIFT', 'MARGIN_REDUCTION_IBRA', 'PRICE_CHANGE_PROPOSED')),
    old_maturity_date      DATE,
    new_maturity_date      DATE,
    old_total_margin_minor BIGINT NOT NULL CHECK (old_total_margin_minor >= 0),
    new_total_margin_minor BIGINT NOT NULL CHECK (new_total_margin_minor >= 0),
    approval_ticket_id     UUID REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    recorded_by_staff_id   UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    recorded_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (contract_id, modification_id)
);

COMMENT ON TABLE financing.contract_term_modifications IS
    'تعديلات شروط العقد الإلحاقية (بديل m_loan_term_variations): تمنع أي زيادة في ثمن أو هامش العقود الثابتة (المرابحة/السلم/الاستصناع/القرض) منعاً لربا النسيئة.';

DROP TRIGGER IF EXISTS trg_term_mod_ao ON financing.contract_term_modifications;
CREATE TRIGGER trg_term_mod_ao
    BEFORE UPDATE OR DELETE ON financing.contract_term_modifications
    FOR EACH ROW EXECUTE FUNCTION financing.fn_block_audit_erasure();

-- 3.25 `financing.restructuring_request_modifications` (6B.18)
CREATE TABLE IF NOT EXISTS financing.restructuring_request_modifications (
    contract_id     UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    request_id      UUID NOT NULL,
    modification_id UUID NOT NULL,
    PRIMARY KEY (request_id, modification_id),
    FOREIGN KEY (contract_id, request_id)      REFERENCES financing.restructuring_requests(contract_id, request_id) ON DELETE RESTRICT,
    FOREIGN KEY (contract_id, modification_id) REFERENCES financing.contract_term_modifications(contract_id, modification_id) ON DELETE RESTRICT
);

COMMENT ON TABLE financing.restructuring_request_modifications IS
    'ربط طلب إعادة الهيكلة بالتعديلات الفردية الناتجة عنه (بديل m_loan_reschedule_request_term_variations_mapping).';

-- 3.26 `financing.restructuring_parameters` (6B.15 + 6B.16 — Adds missing `tx_id` FK!)
CREATE TABLE IF NOT EXISTS financing.restructuring_parameters (
    param_id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id        UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    request_id         UUID NOT NULL,
    tx_id              UUID,
    restructuring_kind TEXT NOT NULL CHECK (restructuring_kind IN ('REAGE', 'REAMORTIZE')),
    new_tenor_months   INT CHECK (new_tenor_months IS NULL OR new_tenor_months >= 1),
    grace_months       INT NOT NULL DEFAULT 0 CHECK (grace_months >= 0),
    reschedule_method  TEXT NOT NULL,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    FOREIGN KEY (contract_id, request_id) REFERENCES financing.restructuring_requests(contract_id, request_id) ON DELETE RESTRICT,
    FOREIGN KEY (contract_id, tx_id)      REFERENCES financing.contract_transactions(contract_id, tx_id) ON DELETE RESTRICT
);

COMMENT ON TABLE financing.restructuring_parameters IS
    'معاملات إعادة الجدولة وإعادة التأريخ (بديل m_loan_reage_parameter + m_loan_reamortization_parameter مع إصلاح غياب FK على tx_id).';

-- 3.27 `financing.contract_refinancing_links` (6B.19 — STRICT Anti-Qalb al-Dayn!)
CREATE TABLE IF NOT EXISTS financing.contract_refinancing_links (
    link_id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    old_contract_id          UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    new_contract_id          UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    link_type                TEXT NOT NULL CHECK (link_type IN (
                                 'EXTERNAL_TAKEOVER_HAWALA_31_2002',
                                 'FASAKH_CONVERSION_TO_SYIRKAH_OR_IJARAH_49_2005',
                                 'QARDH_BENEVOLENT_RELIEF'
                             )),
    old_debt_settled_minor   BIGINT NOT NULL CHECK (old_debt_settled_minor > 0),
    currency_code            TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    dps_approved_by_staff_id UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    approval_ticket_id       UUID NOT NULL REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    created_at               TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (old_contract_id, new_contract_id),
    CONSTRAINT chk_refi_distinct CHECK (old_contract_id <> new_contract_id)
);

COMMENT ON TABLE financing.contract_refinancing_links IS
    'روابط التحويل والاستحواذ وإعادة التمويل (بديل m_loan_topup): تحظر قلب الدين (Qalb al-Dayn) وتمنع دحرجة دين مرابحة إلى مرابحة جديدة، وتشترط اعتماد DPS_SC_MEM وتذكرة موافقة.';

-- 3.28 `financing.contract_guarantors` (8A.9 — Policy-Driven `KAFALAH_BIL_UJRAH`!)
CREATE TABLE IF NOT EXISTS financing.contract_guarantors (
    guarantor_id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id                    UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    guarantor_party_id             UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    guarantor_role_kind            TEXT NOT NULL CHECK (guarantor_role_kind IN ('PERSONAL_KAFIL', 'CORPORATE_KAFIL', 'BANK_GUARANTEE_LC')),
    guaranteed_amount_minor        BIGINT NOT NULL CHECK (guaranteed_amount_minor > 0),
    currency_code                  TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    actual_direct_admin_cost_minor BIGINT NOT NULL DEFAULT 0 CHECK (actual_direct_admin_cost_minor >= 0),
    ujrah_fee_minor                BIGINT NOT NULL DEFAULT 0 CHECK (ujrah_fee_minor >= 0),
    ujrah_disclosed_upfront        BOOLEAN NOT NULL DEFAULT FALSE,
    dps_approved_by_staff_id       UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    deed_doc_id                    UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    status                         TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'CALLED', 'RELEASED')),
    created_by_staff_id            UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    created_at                     TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (contract_id, guarantor_party_id)
);

COMMENT ON TABLE financing.contract_guarantors IS
    'الكفلاء وضمانات الطرف الثالث (Kafalah — بديل m_guarantor): تطبّق محرك السياسات متعدد المذاهب (تحظر الكفالة بأجر تحت AAOIFI/SAMA والمذاهب الأربعة وتُجيزها بشروط في DSN-MUI 11/2000 وBNM).';

-- 3.29 `financing.guarantor_fund_allocations` (8A.10 + 8A.11 — Append-Only Hold Ledger!)
CREATE TABLE IF NOT EXISTS financing.guarantor_fund_allocations (
    allocation_id   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id     UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    guarantor_id    UUID NOT NULL REFERENCES financing.contract_guarantors(guarantor_id) ON DELETE RESTRICT,
    account_hold_id UUID NOT NULL REFERENCES funding.account_holds(hold_id) ON DELETE RESTRICT,
    allocation_kind TEXT NOT NULL CHECK (allocation_kind IN ('BIND_HOLD', 'PARTIAL_RELEASE', 'FULL_RELEASE', 'SEIZURE_CALL')),
    amount_minor    BIGINT NOT NULL CHECK (amount_minor > 0),
    currency_code   TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE financing.guarantor_fund_allocations IS
    'ربط الكفالة النقدية بسجل الحجز الموحّد funding.account_holds (إلحاق فقط — بديل m_guarantor_funding_details/transaction): يمنع ربط نفس الحجز بعقدَين مختلفين.';

CREATE UNIQUE INDEX IF NOT EXISTS uq_guarantor_hold_once
    ON financing.guarantor_fund_allocations (account_hold_id)
    WHERE allocation_kind = 'BIND_HOLD';

DROP TRIGGER IF EXISTS trg_guar_alloc_ao ON financing.guarantor_fund_allocations;
CREATE TRIGGER trg_guar_alloc_ao
    BEFORE UPDATE OR DELETE ON financing.guarantor_fund_allocations
    FOR EACH ROW EXECUTE FUNCTION financing.fn_block_audit_erasure();

-- 3.30 `financing.contract_collateral_links` (8A.12 + 8A.13 — Unidirectional T4->T3!)
CREATE TABLE IF NOT EXISTS financing.contract_collateral_links (
    link_id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id              UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    collateral_id            UUID NOT NULL REFERENCES collateral.collateral_assets(collateral_id) ON DELETE RESTRICT,
    lien_id                  UUID NOT NULL REFERENCES collateral.collateral_liens(lien_id) ON DELETE RESTRICT,
    allocated_coverage_minor BIGINT NOT NULL CHECK (allocated_coverage_minor > 0),
    currency_code            TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    status                   TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'RELEASED', 'EXECUTED')),
    linked_at                TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (contract_id, lien_id)
);

COMMENT ON TABLE financing.contract_collateral_links IS
    'ربط العقد الحي بالضمانات والقيود القانونية في collateral.* (بديل m_loan_collateral) باتجاه DAG هابط فقط (T4 -> T3).';

-- ============================================================================
-- SECTION 4: `Slice 011` CORE DOMAIN TRIGGERS & DEFERRED CONSTRAINTS
-- ============================================================================

-- 4.1 `financing.contracts` lifecycle, genesis, SLIK, specialization & price-freeze trigger
CREATE OR REPLACE FUNCTION financing.fn_guard_contract_lifecycle()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, ref_data, origination, product_factory, security_iam, doc_registry, extensions, pg_catalog
AS $$
DECLARE
    v_jur        TEXT;
    v_app        origination.financing_applications%ROWTYPE;
    v_prod       product_factory.financing_products%ROWTYPE;
    v_rule       RECORD;
    v_has_spec   BOOLEAN := FALSE;
    v_has_sched  BOOLEAN := FALSE;
    v_cb_ok      BOOLEAN := FALSE;
BEGIN
    SELECT org_path, jurisdiction_code INTO NEW.home_org_path, v_jur
    FROM ref_data.offices WHERE office_code = NEW.office_code;
    IF NOT FOUND OR v_jur <> NEW.jurisdiction_code THEN
        RAISE EXCEPTION 'CONTRACT_OFFICE_JURISDICTION_MISMATCH: office % (%) <> contract (%).',
            NEW.office_code, COALESCE(v_jur, 'MISSING'), NEW.jurisdiction_code;
    END IF;

    SELECT * INTO v_prod FROM product_factory.financing_products WHERE product_id = NEW.product_id;
    IF NOT FOUND
       OR v_prod.jurisdiction_code <> NEW.jurisdiction_code
       OR v_prod.currency_code <> NEW.currency_code
       OR v_prod.sharia_contract_type <> NEW.sharia_contract_type
       OR v_prod.subject_matter_class <> NEW.subject_matter_class
       OR v_prod.early_settlement_policy <> NEW.early_settlement_policy THEN
        RAISE EXCEPTION 'CONTRACT_PRODUCT_MISMATCH: contract terms must match product % Fiqh specification.', COALESCE(v_prod.product_code, NEW.product_id::TEXT);
    END IF;

    IF security_iam.fn_staff_is_self_dealing_party(NEW.rm_staff_id, NEW.customer_party_id) THEN
        RAISE EXCEPTION 'SELF_DEALING_CIF_BLOCKED: RM % cannot manage contract for own/related CIF %.', NEW.rm_staff_id, NEW.customer_party_id;
    END IF;

    SELECT * INTO v_app FROM origination.financing_applications WHERE application_id = NEW.application_id;
    IF NOT FOUND
       OR v_app.applicant_party_id <> NEW.customer_party_id
       OR v_app.product_id <> NEW.product_id
       OR v_app.sharia_contract_type <> NEW.sharia_contract_type
       OR v_app.currency_code <> NEW.currency_code
       OR v_app.office_code <> NEW.office_code THEN
        RAISE EXCEPTION 'CONTRACT_APPLICATION_MISMATCH: contract must match linked application %.', NEW.application_id;
    END IF;

    IF TG_OP = 'INSERT' THEN
        IF NEW.lifecycle_status <> 'DRAFT_AKAD'
           OR NEW.sharia_validity_status <> 'PRE_AKAD'
           OR NEW.financial_status <> 'OFF_BALANCE'
           OR NEW.disbursed_principal_minor <> 0
           OR NEW.outstanding_principal_minor <> 0
           OR NEW.outstanding_margin_or_ujrah_minor <> 0
           OR NEW.unearned_deferred_margin_minor <> 0
           OR NEW.outstanding_fees_minor <> 0
           OR NEW.outstanding_tawidh_minor <> 0
           OR NEW.outstanding_tazir_charity_minor <> 0
           OR NEW.total_ibra_rebate_minor <> 0 THEN
            RAISE EXCEPTION 'CONTRACT_GENESIS_TELEPORT_FORBIDDEN: new contract must start in DRAFT_AKAD / PRE_AKAD / OFF_BALANCE with zero balances.';
        END IF;
        RETURN NEW;
    END IF;

    -- UPDATE checks
    IF OLD.sharia_validity_status = 'BATIL' AND NEW.sharia_validity_status <> 'BATIL' THEN
        RAISE EXCEPTION 'SHARIA_BATIL_ABSORBING: BATIL contract % cannot become %.', OLD.contract_no, NEW.sharia_validity_status;
    END IF;

    -- Freeze core fixed price / principal once past DRAFT_AKAD (ZERO legal debt compounding!)
    IF OLD.lifecycle_status <> 'DRAFT_AKAD' THEN
        IF NEW.principal_minor <> OLD.principal_minor
           OR NEW.total_margin_or_ujrah_minor <> OLD.total_margin_or_ujrah_minor
           OR NEW.currency_code <> OLD.currency_code
           OR NEW.sharia_contract_type <> OLD.sharia_contract_type
           OR NEW.qimah_haliyyah_minor IS DISTINCT FROM OLD.qimah_haliyyah_minor
           OR NEW.qimah_ismiyyah_minor IS DISTINCT FROM OLD.qimah_ismiyyah_minor THEN
            RAISE EXCEPTION 'SHARIA_FIXED_PRICE_IMMUTABLE: post-Akad price/principal/qimah on contract % cannot be altered.', OLD.contract_no;
        END IF;
    END IF;

    -- Activation Gate (DRAFT_AKAD -> SIGNED_PENDING_DISBURSEMENT or ACTIVE)
    IF OLD.lifecycle_status = 'DRAFT_AKAD'
       AND NEW.lifecycle_status IN ('SIGNED_PENDING_DISBURSEMENT', 'ACTIVE') THEN

        IF v_app.sharia_validity_status IN ('BATIL', 'FASID') THEN
            RAISE EXCEPTION 'SHARIA_APP_NON_OPERABLE: cannot activate contract from % application %.',
                v_app.sharia_validity_status, v_app.application_no;
        END IF;

        IF NEW.signed_akad_doc_id IS NULL OR NOT doc_registry.fn_document_exists(NEW.signed_akad_doc_id) THEN
            RAISE EXCEPTION 'SIGNED_AKAD_DOC_REQUIRED: activating contract % requires a valid signed_akad_doc_id.', NEW.contract_no;
        END IF;

        -- Fatwa 153/2022 qimah gate for ID Murabaha/Mutajara/Tawarruq
        IF NEW.sharia_policy_profile_code = 'ID_DSN_MUI'
           AND NEW.sharia_contract_type IN ('MURABAHA', 'MUTAJARA', 'TAWARRUQ')
           AND (NEW.qimah_haliyyah_minor IS NULL OR NEW.qimah_ismiyyah_minor IS NULL) THEN
            RAISE EXCEPTION 'FATWA_153_2022_QIMAH_REQUIRED: ID_DSN_MUI % contract % requires qimah_haliyyah_minor and qimah_ismiyyah_minor.',
                NEW.sharia_contract_type, NEW.contract_no;
        END IF;

        -- Mandatory Credit Bureau Check (SLIK / CCRIS / SIMAH / BENEFIT)
        FOR v_rule IN
            SELECT bureau_code, stale_period_days, allow_failure_override_4eyes
            FROM product_factory.product_credit_bureau_rules
            WHERE product_id = NEW.product_id AND is_mandatory = TRUE
        LOOP
            SELECT EXISTS (
                SELECT 1 FROM origination.credit_bureau_checks cb
                WHERE cb.subject_party_id = NEW.customer_party_id
                  AND cb.bureau_code = v_rule.bureau_code
                  AND cb.checked_on >= (NEW.akad_date - v_rule.stale_period_days)
                  AND cb.checked_on <= NEW.akad_date
                  AND (
                      cb.result_status IN ('CLEAR', 'WATCH')
                      OR (
                          cb.result_status = 'FAILED_UNAVAILABLE'
                          AND v_rule.allow_failure_override_4eyes = TRUE
                          AND NEW.approval_ticket_id IS NOT NULL
                          AND platform_ops.fn_approval_ticket_is_approved(NEW.approval_ticket_id)
                      )
                  )
            ) INTO v_cb_ok;

            IF NOT v_cb_ok THEN
                RAISE EXCEPTION 'CREDIT_BUREAU_CHECK_REQUIRED: mandatory % check missing, stale (>%d), or adverse for contract %.',
                    v_rule.bureau_code, v_rule.stale_period_days, NEW.contract_no;
            END IF;
        END LOOP;

        -- Verify exact 1:1 Fiqh specialization row exists (except pure QARDH)
        IF NEW.sharia_contract_type IN ('MURABAHA', 'MUTAJARA', 'TAWARRUQ') THEN
            SELECT EXISTS (SELECT 1 FROM financing.murabaha_sale_terms WHERE contract_id = NEW.contract_id) INTO v_has_spec;
        ELSIF NEW.sharia_contract_type IN ('SALAM', 'ISTISHNA') THEN
            SELECT EXISTS (SELECT 1 FROM financing.salam_istishna_terms WHERE contract_id = NEW.contract_id) INTO v_has_spec;
        ELSIF NEW.sharia_contract_type IN ('IJARAH', 'IMBT', 'IJARAH_MULTIJASA') THEN
            SELECT EXISTS (SELECT 1 FROM financing.ijarah_imbt_terms WHERE contract_id = NEW.contract_id) INTO v_has_spec;
        ELSIF NEW.sharia_contract_type IN ('MUSYARAKAH_MMQ', 'MUDHARABAH_FINANCING') THEN
            SELECT EXISTS (SELECT 1 FROM financing.partnership_terms WHERE contract_id = NEW.contract_id) INTO v_has_spec;
        ELSE
            v_has_spec := TRUE; -- Pure QARDH
        END IF;

        IF NOT v_has_spec THEN
            RAISE EXCEPTION 'CONTRACT_SPECIALIZATION_MISSING: % contract % cannot activate without its 1:1 Fiqh terms row.',
                NEW.sharia_contract_type, NEW.contract_no;
        END IF;

        -- Verify initial schedule version exists
        SELECT EXISTS (SELECT 1 FROM financing.schedule_versions WHERE contract_id = NEW.contract_id AND is_current = TRUE)
        INTO v_has_sched;
        IF NOT v_has_sched THEN
            RAISE EXCEPTION 'INITIAL_SCHEDULE_REQUIRED: contract % requires a current schedule_versions row before activation.', NEW.contract_no;
        END IF;

        IF NEW.last_closed_business_date IS NULL THEN
            NEW.last_closed_business_date := NEW.akad_date - 1;
        END IF;
        IF NEW.sharia_validity_status = 'PRE_AKAD' THEN
            NEW.sharia_validity_status := 'SAHIH';
        END IF;
    END IF;

    NEW.version := OLD.version + 1;
    NEW.updated_at := clock_timestamp();
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_contracts_guard ON financing.contracts;
CREATE TRIGGER trg_contracts_guard
    BEFORE INSERT OR UPDATE ON financing.contracts
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_contract_lifecycle();

-- 4.2 Deferred Salam Upfront Ra's al-Mal Settlement Guard ([CRITICAL-04])
CREATE OR REPLACE FUNCTION financing.fn_assert_salam_capital_settled()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, ref_data, pg_catalog
AS $$
DECLARE
    v_c     financing.contracts%ROWTYPE;
    v_terms financing.salam_istishna_terms%ROWTYPE;
    v_delay INT;
    v_pol   RECORD;
BEGIN
    SELECT * INTO v_c FROM financing.contracts WHERE contract_id = NEW.contract_id;
    IF NOT FOUND OR v_c.sharia_contract_type <> 'SALAM' OR v_c.lifecycle_status <> 'ACTIVE' THEN
        RETURN NULL;
    END IF;

    SELECT * INTO v_terms FROM financing.salam_istishna_terms WHERE contract_id = v_c.contract_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'SALAM_TERMS_MISSING: %', v_c.contract_no;
    END IF;

    v_delay := GREATEST(COALESCE(v_terms.salam_capital_due_date, v_c.akad_date) - v_c.akad_date, 0);

    SELECT * INTO v_pol
    FROM ref_data.evaluate_sharia_policy(
        v_c.sharia_policy_profile_code,
        'SALAM_CAPITAL_AND_PARALLEL',
        v_c.akad_date,
        jsonb_build_object(
            'capital_paid_upfront', (v_delay = 0 AND v_c.disbursed_principal_minor = v_c.principal_minor),
            'payment_delay_days', v_delay,
            'debt_offset_as_capital', v_terms.debt_offset_as_capital,
            'parallel_interconditional', v_terms.is_parallel_interconditional
        )
    );

    IF NOT v_pol.is_compliant THEN
        RAISE EXCEPTION 'SHARIA_SALAM_CAPITAL_VIOLATION: % (%): %',
            v_c.sharia_policy_profile_code, v_pol.primary_citation, v_pol.failed_guards;
    END IF;
    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_assert_salam_capital_settled ON financing.contracts;
CREATE CONSTRAINT TRIGGER trg_assert_salam_capital_settled
    AFTER UPDATE OF lifecycle_status, disbursed_principal_minor ON financing.contracts
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION financing.fn_assert_salam_capital_settled();

-- 4.3 `murabaha_sale_terms` guard ([CRITICAL-03])
CREATE OR REPLACE FUNCTION financing.fn_guard_murabaha_sale_terms()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, ref_data, trade_asset, party, pg_catalog
AS $$
DECLARE
    v_c     financing.contracts%ROWTYPE;
    v_wak   trade_asset.wakalah_purchase_mandates%ROWTYPE;
    v_unit  trade_asset.tracked_economic_units%ROWTYPE;
    v_pol   RECORD;
    v_ev    JSONB;
BEGIN
    SELECT * INTO v_c FROM financing.contracts WHERE contract_id = NEW.contract_id;
    IF v_c.sharia_contract_type NOT IN ('MURABAHA', 'MUTAJARA', 'TAWARRUQ') THEN
        RAISE EXCEPTION 'CONTRACT_TYPE_MISMATCH: murabaha_sale_terms invalid for %.', v_c.sharia_contract_type;
    END IF;
    IF TG_OP = 'UPDATE' AND v_c.lifecycle_status <> 'DRAFT_AKAD' THEN
        RAISE EXCEPTION 'CONTRACT_TERMS_FROZEN: murabaha_sale_terms cannot be mutated after DRAFT_AKAD on %.', v_c.contract_no;
    END IF;

    IF NEW.qabdh_verified_at::DATE > v_c.akad_date THEN
        RAISE EXCEPTION 'SHARIA_QABDH_AFTER_AKAD_DATE: qabdh date % > akad date %.', NEW.qabdh_verified_at::DATE, v_c.akad_date;
    END IF;

    IF NEW.supplier_party_id = v_c.customer_party_id
       OR party.fn_is_related_beneficial_owner(v_c.customer_party_id, NEW.supplier_party_id, 3333) THEN
        IF v_c.sharia_contract_type IN ('MURABAHA', 'MUTAJARA') THEN
            RAISE EXCEPTION 'SHARIA_BAI_AL_INAH_FORBIDDEN: supplier % equals or is >=33.33%% owned by customer %.',
                NEW.supplier_party_id, v_c.customer_party_id;
        END IF;
    END IF;

    IF NEW.tracked_unit_id IS NOT NULL THEN
        IF EXISTS (SELECT 1 FROM financing.ijarah_imbt_terms i WHERE i.tracked_unit_id = NEW.tracked_unit_id) THEN
            RAISE EXCEPTION 'ASSET_DOUBLE_COMMIT_FORBIDDEN: tracked_unit % already committed to an Ijarah contract.', NEW.tracked_unit_id;
        END IF;
        SELECT * INTO v_unit FROM trade_asset.tracked_economic_units WHERE unit_id = NEW.tracked_unit_id;
        IF v_unit.current_state_code NOT IN ('BANK_QABDH_INVENTORY', 'MURABAHA_SOLD_ASSET') THEN
            RAISE EXCEPTION 'SHARIA_PRE_QABDH_SALE_FORBIDDEN: tracked_unit % is in state % (BANK_QABDH_INVENTORY required).',
                NEW.tracked_unit_id, v_unit.current_state_code;
        END IF;
    END IF;

    IF NEW.wakalah_mandate_id IS NOT NULL THEN
        SELECT * INTO v_wak FROM trade_asset.wakalah_purchase_mandates WHERE mandate_id = NEW.wakalah_mandate_id;
        IF v_wak.status <> 'RECEIPT_VERIFIED_QABDH'
           OR v_wak.application_id <> v_c.application_id
           OR v_wak.receipt_verified_on IS NULL
           OR v_wak.receipt_verified_on > LEAST(v_c.akad_date, v_wak.sla_due_date) THEN
            RAISE EXCEPTION 'WAKALAH_QABDH_INVALID: mandate % must be RECEIPT_VERIFIED_QABDH on same application within SLA & <= akad_date.',
                NEW.wakalah_mandate_id;
        END IF;
    END IF;

    IF v_c.sharia_contract_type = 'TAWARRUQ' THEN
        IF NEW.tawarruq_leg2_buyer_party_id IS NULL THEN
            RAISE EXCEPTION 'TAWARRUQ_LEG2_BUYER_REQUIRED: Tawarruq requires tawarruq_leg2_buyer_party_id.';
        END IF;
        IF NEW.tawarruq_leg2_buyer_party_id = NEW.supplier_party_id
           OR party.fn_is_related_beneficial_owner(NEW.supplier_party_id, NEW.tawarruq_leg2_buyer_party_id, 3333)
           OR party.fn_is_related_beneficial_owner(NEW.tawarruq_leg2_buyer_party_id, NEW.supplier_party_id, 3333) THEN
            RAISE EXCEPTION 'SHARIA_TAWARRUQ_INAH_LOOP_FORBIDDEN: Leg 2 buyer % equals or is >=33.33%% related to Leg 1 seller %.',
                NEW.tawarruq_leg2_buyer_party_id, NEW.supplier_party_id;
        END IF;

        v_ev := COALESCE(NEW.tawarruq_evidence_json, '{}'::jsonb) || jsonb_build_object(
            'leg1_seller_id',     NEW.supplier_party_id::TEXT,
            'leg2_buyer_id',      NEW.tawarruq_leg2_buyer_party_id::TEXT,
            'leg1_qabdh_epoch_ms', (extract(epoch from NEW.qabdh_verified_at) * 1000)::BIGINT,
            'leg2_exec_epoch_ms',  (extract(epoch from NEW.akad_signed_at) * 1000)::BIGINT,
            'product_scope',      COALESCE(NEW.tawarruq_product_scope, 'RETAIL_CUSTOMER'),
            'exchange_id',        COALESCE(NEW.tawarruq_exchange_code, '')
        );

        SELECT * INTO v_pol
        FROM ref_data.evaluate_sharia_policy(v_c.sharia_policy_profile_code, 'TAWARRUQ_MONETIZATION', v_c.akad_date, v_ev);
        IF NOT v_pol.is_compliant THEN
            RAISE EXCEPTION 'SHARIA_TAWARRUQ_POLICY_REJECTED: % (%): %',
                v_c.sharia_policy_profile_code, v_pol.primary_citation, v_pol.failed_guards;
        END IF;
    END IF;

    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_mrb_guard ON financing.murabaha_sale_terms;
CREATE TRIGGER trg_mrb_guard
    BEFORE INSERT OR UPDATE ON financing.murabaha_sale_terms
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_murabaha_sale_terms();

-- 4.4 `salam_istishna_terms` guard ([CRITICAL-04])
CREATE OR REPLACE FUNCTION financing.fn_guard_salam_istishna_terms()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, ref_data, pg_catalog
AS $$
DECLARE
    v_c   financing.contracts%ROWTYPE;
    v_pol RECORD;
BEGIN
    SELECT * INTO v_c FROM financing.contracts WHERE contract_id = NEW.contract_id;
    IF v_c.sharia_contract_type <> NEW.contract_mode THEN
        RAISE EXCEPTION 'CONTRACT_TYPE_MISMATCH: salam_istishna_terms mode % <> contract %.', NEW.contract_mode, v_c.sharia_contract_type;
    END IF;
    IF NEW.delivery_date <= v_c.akad_date THEN
        RAISE EXCEPTION 'SALAM_ISTISHNA_DELIVERY_DATE_INVALID: delivery_date % must be after akad_date %.', NEW.delivery_date, v_c.akad_date;
    END IF;
    IF NEW.contract_mode = 'ISTISHNA' THEN
        SELECT * INTO v_pol
        FROM ref_data.evaluate_sharia_policy(
            v_c.sharia_policy_profile_code,
            'ISTISHNA_PAYMENT_AND_PARALLEL',
            v_c.akad_date,
            jsonb_build_object(
                'parallel_interconditional', NEW.is_parallel_interconditional,
                'resold_before_qabdh', NEW.resold_before_qabdh
            )
        );
        IF NOT v_pol.is_compliant THEN
            RAISE EXCEPTION 'SHARIA_ISTISHNA_POLICY_REJECTED: %', v_pol.failed_guards;
        END IF;
    END IF;
    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_si_guard ON financing.salam_istishna_terms;
CREATE TRIGGER trg_si_guard
    BEFORE INSERT OR UPDATE ON financing.salam_istishna_terms
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_salam_istishna_terms();

-- 4.5 `ijarah_imbt_terms` guard ([CRITICAL-05])
CREATE OR REPLACE FUNCTION financing.fn_guard_ijarah_imbt_terms()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, origination, doc_registry, pg_catalog
AS $$
DECLARE
    v_c   financing.contracts%ROWTYPE;
    v_wad origination.contract_promises_wad%ROWTYPE;
BEGIN
    SELECT * INTO v_c FROM financing.contracts WHERE contract_id = NEW.contract_id;
    IF v_c.sharia_contract_type NOT IN ('IJARAH', 'IMBT', 'IJARAH_MULTIJASA') THEN
        RAISE EXCEPTION 'CONTRACT_TYPE_MISMATCH: ijarah_imbt_terms invalid for %.', v_c.sharia_contract_type;
    END IF;
    IF (v_c.sharia_contract_type = 'IMBT' AND NEW.lease_mode <> 'IMBT')
       OR (v_c.sharia_contract_type = 'IJARAH' AND NEW.lease_mode <> 'OPERATING_IJARAH')
       OR (v_c.sharia_contract_type = 'IJARAH_MULTIJASA' AND NEW.lease_mode <> 'IJARAH_MULTIJASA') THEN
        RAISE EXCEPTION 'IJARAH_MODE_MISMATCH: lease_mode % <> contract %.', NEW.lease_mode, v_c.sharia_contract_type;
    END IF;

    IF NEW.tracked_unit_id IS NOT NULL
       AND EXISTS (SELECT 1 FROM financing.murabaha_sale_terms m WHERE m.tracked_unit_id = NEW.tracked_unit_id) THEN
        RAISE EXCEPTION 'ASSET_DOUBLE_COMMIT_FORBIDDEN: tracked_unit % already committed to a Murabaha contract.', NEW.tracked_unit_id;
    END IF;

    IF NEW.lease_mode = 'IMBT' THEN
        IF NEW.imbt_transfer_wad_id IS NULL OR NEW.imbt_transfer_mechanism IS NULL THEN
            RAISE EXCEPTION 'IMBT_WAD_REQUIRED: IMBT contract % requires imbt_transfer_wad_id and separate imbt_transfer_mechanism.', v_c.contract_no;
        END IF;
        SELECT * INTO v_wad FROM origination.contract_promises_wad WHERE wad_id = NEW.imbt_transfer_wad_id;
        IF NOT FOUND
           OR v_wad.application_id <> v_c.application_id
           OR v_wad.promise_kind <> 'WAD_IMBT_TITLE_TRANSFER'
           OR v_wad.promise_structure <> 'UNILATERAL_WAD' THEN
            RAISE EXCEPTION 'IMBT_WAD_INVALID: Wa''d % must be UNILATERAL_WAD WAD_IMBT_TITLE_TRANSFER on same application.', NEW.imbt_transfer_wad_id;
        END IF;
        IF NEW.imbt_title_transfer_doc_id IS NOT NULL THEN
            IF v_c.signed_akad_doc_id IS NOT NULL AND NEW.imbt_title_transfer_doc_id = v_c.signed_akad_doc_id THEN
                RAISE EXCEPTION 'IMBT_SINGLE_DOC_TRANSFER_FORBIDDEN: title transfer deed must be a separate document from signed_akad_doc_id.';
            END IF;
            IF NEW.title_transferred_on IS NULL OR NEW.title_transferred_on < v_c.akad_date THEN
                RAISE EXCEPTION 'IMBT_TRANSFER_DATE_INVALID: title_transferred_on must be >= akad_date %. ', v_c.akad_date;
            END IF;
        END IF;
    END IF;

    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_ijarah_guard ON financing.ijarah_imbt_terms;
CREATE TRIGGER trg_ijarah_guard
    BEFORE INSERT OR UPDATE ON financing.ijarah_imbt_terms
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_ijarah_imbt_terms();

-- 4.6 `partnership_terms` guard ([CRITICAL-06])
CREATE OR REPLACE FUNCTION financing.fn_guard_partnership_terms()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, pg_catalog
AS $$
DECLARE
    v_c financing.contracts%ROWTYPE;
BEGIN
    SELECT * INTO v_c FROM financing.contracts WHERE contract_id = NEW.contract_id;
    IF v_c.sharia_contract_type NOT IN ('MUDHARABAH_FINANCING', 'MUSYARAKAH_MMQ') THEN
        RAISE EXCEPTION 'CONTRACT_TYPE_MISMATCH: partnership_terms invalid for %.', v_c.sharia_contract_type;
    END IF;
    IF v_c.sharia_contract_type = 'MUDHARABAH_FINANCING' THEN
        IF NEW.partnership_mode <> 'MUDHARABAH' OR NEW.current_customer_capital_minor <> 0 OR NEW.bank_loss_share_bps <> 10000 THEN
            RAISE EXCEPTION 'MUDHARABAH_CAPITAL_RULE_VIOLATION: Mudharabah requires 100%% bank capital and 10000 bps bank loss share.';
        END IF;
    ELSIF v_c.sharia_contract_type = 'MUSYARAKAH_MMQ' THEN
        IF NEW.partnership_mode = 'MUDHARABAH' OR NEW.current_customer_capital_minor <= 0 THEN
            RAISE EXCEPTION 'MUSYARAKAH_CAPITAL_REQUIRED: Musharakah/MMQ requires positive customer capital contribution.';
        END IF;
        IF NEW.mmq_unit_pricing_basis = 'HISTORICAL_PAR_ID_MY_ONLY'
           AND v_c.sharia_policy_profile_code IN ('BH_AAOIFI', 'SA_SAMA_HANBALI') THEN
            RAISE EXCEPTION 'MMQ_PAR_BUYOUT_FORBIDDEN: % forbids HISTORICAL_PAR_ID_MY_ONLY buyout pricing (AAOIFI SS 12/62).',
                v_c.sharia_policy_profile_code;
        END IF;
    END IF;
    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_part_guard ON financing.partnership_terms;
CREATE TRIGGER trg_part_guard
    BEFORE INSERT OR UPDATE ON financing.partnership_terms
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_partnership_terms();

-- 4.7 Disbursement tranche, allocation rule & benchmark guards
CREATE OR REPLACE FUNCTION financing.fn_guard_disbursement_tranche()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, doc_registry, pg_catalog
AS $$
DECLARE
    v_c         financing.contracts%ROWTYPE;
    v_plan_sum  BIGINT;
BEGIN
    SELECT * INTO v_c FROM financing.contracts WHERE contract_id = NEW.contract_id FOR UPDATE;
    IF v_c.sharia_contract_type = 'SALAM' AND NEW.tranche_no > 1 THEN
        RAISE EXCEPTION 'SALAM_MULTI_TRANCHE_FORBIDDEN: Salam capital must be disbursed in a single upfront tranche.';
    END IF;
    IF v_c.sharia_contract_type = 'SALAM' AND NEW.planned_amount_minor <> v_c.principal_minor THEN
        RAISE EXCEPTION 'SALAM_PARTIAL_TRANCHE_FORBIDDEN: Salam single tranche must equal full principal_minor %. ', v_c.principal_minor;
    END IF;
    IF NEW.status = 'DISBURSED' AND v_c.sharia_contract_type IN ('ISTISHNA', 'MUSYARAKAH_MMQ') THEN
        IF NEW.progress_cert_doc_id IS NULL OR NOT doc_registry.fn_document_exists(NEW.progress_cert_doc_id) THEN
            RAISE EXCEPTION 'PROGRESS_CERT_REQUIRED: % tranche #% requires valid progress_cert_doc_id before disbursement.',
                v_c.sharia_contract_type, NEW.tranche_no;
        END IF;
    END IF;
    IF NEW.status <> 'CANCELLED' THEN
        SELECT COALESCE(SUM(planned_amount_minor), 0) INTO v_plan_sum
        FROM financing.contract_disbursement_tranches
        WHERE contract_id = NEW.contract_id AND status <> 'CANCELLED' AND tranche_id <> NEW.tranche_id;
        IF (v_plan_sum + NEW.planned_amount_minor) > v_c.principal_minor THEN
            RAISE EXCEPTION 'TRANCHE_SUM_EXCEEDS_PRINCIPAL: total planned % > principal %.',
                (v_plan_sum + NEW.planned_amount_minor), v_c.principal_minor;
        END IF;
    END IF;
    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_tranche_guard ON financing.contract_disbursement_tranches;
CREATE TRIGGER trg_tranche_guard
    BEFORE INSERT OR UPDATE ON financing.contract_disbursement_tranches
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_disbursement_tranche();

CREATE OR REPLACE FUNCTION financing.fn_guard_contract_allocation_rule()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, security_iam, pg_catalog
AS $$
DECLARE
    v_contract TEXT;
    v_distinct INT;
BEGIN
    SELECT COUNT(DISTINCT b) INTO v_distinct FROM unnest(NEW.bucket_order) AS b;
    IF v_distinct <> cardinality(NEW.bucket_order) THEN
        RAISE EXCEPTION 'ALLOCATION_DUPLICATE_BUCKET: duplicate entries in bucket_order.';
    END IF;
    SELECT sharia_contract_type INTO v_contract FROM financing.contracts WHERE contract_id = NEW.contract_id;
    IF NEW.future_installment_rule = 'PROPORTIONAL_REAMORTIZE'
       AND v_contract IN ('MURABAHA', 'MUTAJARA', 'TAWARRUQ', 'SALAM', 'ISTISHNA', 'QARDH') THEN
        RAISE EXCEPTION 'REAMORTIZE_FORBIDDEN_ON_FIXED_DEBT: % cannot use PROPORTIONAL_REAMORTIZE.', v_contract;
    END IF;
    IF NEW.is_active AND NOT security_iam.fn_staff_has_active_role(NEW.dps_approved_by_staff_id, 'DPS_SC_MEM') THEN
        RAISE EXCEPTION 'DPS_ROLE_REQUIRED: active allocation rule requires active DPS_SC_MEM sign-off.';
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_contract_alloc_guard ON financing.contract_allocation_rules;
CREATE TRIGGER trg_contract_alloc_guard
    BEFORE INSERT OR UPDATE ON financing.contract_allocation_rules
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_contract_allocation_rule();

CREATE OR REPLACE FUNCTION financing.fn_guard_contract_benchmark()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, pg_catalog
AS $$
DECLARE
    v_contract TEXT;
BEGIN
    SELECT sharia_contract_type INTO v_contract FROM financing.contracts WHERE contract_id = NEW.contract_id;
    IF NEW.usage_mode = 'PERIODIC_IJARAH_RENT_REVIEW' AND v_contract NOT IN ('IJARAH', 'IMBT') THEN
        RAISE EXCEPTION 'FLOATING_BENCHMARK_FORBIDDEN: contract % cannot bind periodic rent review.', v_contract;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_contract_bench_guard ON financing.contract_benchmarks;
CREATE TRIGGER trg_contract_bench_guard
    BEFORE INSERT OR UPDATE ON financing.contract_benchmarks
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_contract_benchmark();

-- 4.8 Deferred Schedule Conservation Trigger ([CRITICAL-07])
CREATE OR REPLACE FUNCTION financing.fn_assert_schedule_conservation()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, pg_catalog
AS $$
DECLARE
    v_cid        UUID;
    v_vid        UUID;
    v_is_cur     BOOLEAN;
    v_c          financing.contracts%ROWTYPE;
    v_sum_prin   BIGINT;
    v_sum_mrg    BIGINT;
    v_max_mrg    BIGINT;
BEGIN
    v_cid := COALESCE(NEW.contract_id, OLD.contract_id);
    IF TG_TABLE_NAME = 'schedule_versions' THEN
        v_vid := COALESCE(NEW.version_id, OLD.version_id);
    ELSE
        v_vid := COALESCE(NEW.version_id, OLD.version_id);
    END IF;

    SELECT is_current INTO v_is_cur FROM financing.schedule_versions WHERE version_id = v_vid;
    IF NOT COALESCE(v_is_cur, FALSE) THEN
        RETURN NULL;
    END IF;

    SELECT * INTO v_c FROM financing.contracts WHERE contract_id = v_cid;
    SELECT COALESCE(SUM(principal_due_minor), 0), COALESCE(SUM(margin_or_ujrah_due_minor), 0)
    INTO v_sum_prin, v_sum_mrg
    FROM financing.repayment_schedules
    WHERE version_id = v_vid;

    IF v_sum_prin <> v_c.principal_minor THEN
        RAISE EXCEPTION 'SCHEDULE_PRINCIPAL_CONSERVATION_FAIL: SUM(principal_due)=% <> contract principal=% on %.',
            v_sum_prin, v_c.principal_minor, v_c.contract_no;
    END IF;

    IF v_c.sharia_contract_type = 'QARDH' AND v_sum_mrg <> 0 THEN
        RAISE EXCEPTION 'QARDH_ZERO_MARGIN_SCHEDULE_FAIL: Qardh schedule margin sum must be 0 (got %).', v_sum_mrg;
    END IF;

    IF v_c.sharia_contract_type IN ('MURABAHA', 'MUTAJARA', 'TAWARRUQ', 'SALAM', 'ISTISHNA') THEN
        v_max_mrg := v_c.total_margin_or_ujrah_minor - v_c.total_ibra_rebate_minor;
        IF v_sum_mrg > v_max_mrg THEN
            RAISE EXCEPTION 'SHARIA_QALB_AL_DAYN_MARGIN_INFLATION: schedule margin sum % > allowed ceiling % on %.',
                v_sum_mrg, v_max_mrg, v_c.contract_no;
        END IF;
    END IF;
    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_sched_ver_conservation ON financing.schedule_versions;
CREATE CONSTRAINT TRIGGER trg_sched_ver_conservation
    AFTER INSERT OR UPDATE ON financing.schedule_versions
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION financing.fn_assert_schedule_conservation();

DROP TRIGGER IF EXISTS trg_repay_sched_conservation ON financing.repayment_schedules;
CREATE CONSTRAINT TRIGGER trg_repay_sched_conservation
    AFTER INSERT OR UPDATE ON financing.repayment_schedules
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION financing.fn_assert_schedule_conservation();

-- 4.9 `financing.contract_transactions` Atomic Apply, Reversal, Fatwa 153 Ibra' & Ta'zir Trigger ([CRITICAL-08] & [HIGH-01])
CREATE OR REPLACE FUNCTION financing.fn_apply_contract_transaction()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, ref_data, party, funding, security_iam, extensions, pg_catalog
AS $$
DECLARE
    v_c               financing.contracts%ROWTYPE;
    v_orig            financing.contract_transactions%ROWTYPE;
    v_p               RECORD;
    v_pol             RECORD;
    v_jur             TEXT;
    v_unearned_mrg    BIGINT := 0;
    v_ibra_mode       TEXT;
    v_q_hal           BIGINT;
    v_q_ism           BIGINT;
    v_sum_parts       BIGINT;
BEGIN
    SELECT org_path, jurisdiction_code INTO NEW.home_org_path, v_jur
    FROM ref_data.offices WHERE office_code = NEW.office_code;
    IF NOT FOUND OR v_jur <> NEW.jurisdiction_code THEN
        RAISE EXCEPTION 'TX_OFFICE_JURISDICTION_MISMATCH: % / %', NEW.office_code, NEW.jurisdiction_code;
    END IF;

    SELECT * INTO v_c FROM financing.contracts WHERE contract_id = NEW.contract_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'CONTRACT_NOT_FOUND: %', NEW.contract_id;
    END IF;
    IF v_c.currency_code <> NEW.currency_code THEN
        RAISE EXCEPTION 'TX_CURRENCY_MISMATCH: tx % <> contract %.', NEW.currency_code, v_c.currency_code;
    END IF;
    IF security_iam.fn_staff_is_self_dealing_party(NEW.recorded_by_staff_id, v_c.customer_party_id) THEN
        RAISE EXCEPTION 'SELF_DEALING_CIF_BLOCKED: staff % cannot post tx on own/related CIF contract %.',
            NEW.recorded_by_staff_id, v_c.contract_no;
    END IF;

    -- Verify linked deposit settlement txn via narrow trigger-only SECURITY DEFINER helper
    IF NEW.settlement_deposit_txn_id IS NOT NULL THEN
        IF NOT funding.fn_trg_verify_settlement_txn(
            NEW.settlement_deposit_txn_id,
            NEW.currency_code,
            NEW.amount_minor,
            CASE WHEN NEW.tx_type = 'DISBURSEMENT' THEN 'CREDIT' ELSE 'DEBIT' END
        ) THEN
            RAISE EXCEPTION 'INVALID_SETTLEMENT_DEPOSIT_TXN: deposit txn % mismatch on contract %.',
                NEW.settlement_deposit_txn_id, v_c.contract_no;
        END IF;
    END IF;

    -- REVERSAL handling (single reversal only; block reversal-of-reversal & post-repayment disbursement reversal)
    IF NEW.tx_type = 'REVERSAL' THEN
        SELECT * INTO v_orig FROM financing.contract_transactions WHERE tx_id = NEW.reverses_tx_id;
        IF NOT FOUND OR v_orig.contract_id <> NEW.contract_id THEN
            RAISE EXCEPTION 'REVERSAL_TARGET_INVALID: %', NEW.reverses_tx_id;
        END IF;
        IF v_orig.tx_type = 'REVERSAL' THEN
            RAISE EXCEPTION 'REVERSAL_OF_REVERSAL_FORBIDDEN: cannot reverse reversal tx %.', v_orig.tx_id;
        END IF;
        IF v_orig.tx_type = 'DISBURSEMENT' AND EXISTS (
            SELECT 1 FROM financing.contract_transactions t
            WHERE t.contract_id = NEW.contract_id
              AND t.tx_id <> v_orig.tx_id
              AND t.tx_type IN ('REPAYMENT', 'EARLY_SETTLEMENT', 'IBRA_REBATE', 'FEE_PAYMENT', 'TAWIDH_PAYMENT', 'TAZIR_CHARITY_PAYMENT')
              AND NOT EXISTS (SELECT 1 FROM financing.contract_transactions r WHERE r.reverses_tx_id = t.tx_id)
        ) THEN
            RAISE EXCEPTION 'DISBURSEMENT_REVERSAL_BLOCKED: repayments/settlements exist on contract %.', v_c.contract_no;
        END IF;

        IF v_orig.tx_type = 'DISBURSEMENT' THEN
            UPDATE financing.contracts
            SET disbursed_principal_minor   = GREATEST(disbursed_principal_minor - v_orig.principal_portion_minor, 0),
                outstanding_principal_minor = GREATEST(outstanding_principal_minor - v_orig.principal_portion_minor, 0),
                outstanding_margin_or_ujrah_minor = GREATEST(outstanding_margin_or_ujrah_minor - v_orig.margin_or_ujrah_portion_minor, 0)
            WHERE contract_id = v_c.contract_id;
        ELSIF v_orig.tx_type IN ('REPAYMENT', 'EARLY_SETTLEMENT', 'IBRA_REBATE', 'FEE_PAYMENT', 'TAWIDH_PAYMENT', 'TAZIR_CHARITY_PAYMENT') THEN
            UPDATE financing.contracts
            SET outstanding_principal_minor       = outstanding_principal_minor + v_orig.principal_portion_minor,
                outstanding_margin_or_ujrah_minor = outstanding_margin_or_ujrah_minor + v_orig.margin_or_ujrah_portion_minor + v_orig.ibra_rebate_minor,
                total_ibra_rebate_minor           = GREATEST(total_ibra_rebate_minor - v_orig.ibra_rebate_minor, 0),
                outstanding_fees_minor            = outstanding_fees_minor + v_orig.fee_portion_minor,
                outstanding_tawidh_minor          = outstanding_tawidh_minor + v_orig.tawidh_portion_minor,
                outstanding_tazir_charity_minor   = outstanding_tazir_charity_minor + v_orig.tazir_portion_minor
            WHERE contract_id = v_c.contract_id;
        END IF;
        RETURN NEW;
    END IF;

    -- Positive transaction rules
    IF NEW.tx_type = 'DISBURSEMENT' THEN
        IF v_c.lifecycle_status NOT IN ('SIGNED_PENDING_DISBURSEMENT', 'ACTIVE') THEN
            RAISE EXCEPTION 'CONTRACT_NOT_READY_FOR_DISBURSEMENT: status is %.', v_c.lifecycle_status;
        END IF;
        IF (v_c.disbursed_principal_minor + NEW.principal_portion_minor) > v_c.principal_minor THEN
            RAISE EXCEPTION 'OVER_DISBURSEMENT_FORBIDDEN: % + % > principal %.',
                v_c.disbursed_principal_minor, NEW.principal_portion_minor, v_c.principal_minor;
        END IF;
        UPDATE financing.contracts
        SET disbursed_principal_minor         = disbursed_principal_minor + NEW.principal_portion_minor,
            outstanding_principal_minor       = outstanding_principal_minor + NEW.principal_portion_minor,
            outstanding_margin_or_ujrah_minor = CASE
                WHEN disbursed_principal_minor = 0 THEN total_margin_or_ujrah_minor
                ELSE outstanding_margin_or_ujrah_minor
            END,
            lifecycle_status                  = 'ACTIVE',
            financial_status                  = 'ON_BALANCE_LIVE'
        WHERE contract_id = v_c.contract_id;

    ELSIF NEW.tx_type IN ('REPAYMENT', 'EARLY_SETTLEMENT') THEN
        v_sum_parts := NEW.principal_portion_minor + NEW.margin_or_ujrah_portion_minor
                     + NEW.fee_portion_minor + NEW.tawidh_portion_minor + NEW.tazir_portion_minor;
        IF v_sum_parts > NEW.amount_minor THEN
            RAISE EXCEPTION 'TX_PORTIONS_EXCEED_AMOUNT: % > %.', v_sum_parts, NEW.amount_minor;
        END IF;

        IF NEW.principal_portion_minor > v_c.outstanding_principal_minor THEN
            RAISE EXCEPTION 'OVERPAYMENT_PRINCIPAL_FORBIDDEN: % > outstanding %.',
                NEW.principal_portion_minor, v_c.outstanding_principal_minor;
        END IF;
        IF (NEW.margin_or_ujrah_portion_minor + NEW.ibra_rebate_minor) > v_c.outstanding_margin_or_ujrah_minor THEN
            RAISE EXCEPTION 'OVERPAYMENT_MARGIN_FORBIDDEN: % > outstanding %.',
                (NEW.margin_or_ujrah_portion_minor + NEW.ibra_rebate_minor), v_c.outstanding_margin_or_ujrah_minor;
        END IF;

        -- [HIGH-01] Fatwa 153/2022 Mandatory Ibra' Arithmetic Floor & Regulator Policy Gate
        IF NEW.tx_type = 'EARLY_SETTLEMENT' AND v_c.sharia_contract_type IN ('MURABAHA', 'MUTAJARA', 'TAWARRUQ') THEN
            SELECT COALESCE(SUM(rs.margin_or_ujrah_due_minor - rs.margin_or_ujrah_paid_minor - rs.ibra_waived_margin_minor), 0)
            INTO v_unearned_mrg
            FROM financing.repayment_schedules rs
            JOIN financing.schedule_versions sv ON sv.version_id = rs.version_id
            WHERE rs.contract_id = v_c.contract_id
              AND sv.is_current = TRUE
              AND rs.due_date > NEW.business_date;

            v_ibra_mode := CASE
                WHEN v_c.sharia_policy_profile_code = 'SA_SAMA_HANBALI' THEN 'MANDATORY_3M_CAP'
                WHEN v_c.early_settlement_policy = 'IBRA_MANDATORY_153' OR v_c.sharia_policy_profile_code = 'MY_BNM_SAC' THEN 'MANDATORY'
                ELSE 'DISCRETIONARY'
            END;
            v_q_hal := COALESCE(v_c.qimah_haliyyah_minor, v_c.principal_minor);
            v_q_ism := COALESCE(v_c.qimah_ismiyyah_minor, v_c.principal_minor + v_c.total_margin_or_ujrah_minor);

            SELECT * INTO v_pol
            FROM ref_data.evaluate_sharia_policy(
                v_c.sharia_policy_profile_code,
                'IBRA_EARLY_SETTLEMENT',
                NEW.business_date,
                jsonb_build_object(
                    'ibra_mode', v_ibra_mode,
                    'stipulated_in_contract', FALSE,
                    'qimah_haliyyah_minor', v_q_hal,
                    'qimah_ismiyyah_minor', v_q_ism,
                    'unearned_profit_deducted', (NEW.ibra_rebate_minor >= v_unearned_mrg),
                    'reinvestment_months_charged', 0
                )
            );
            IF NOT v_pol.is_compliant THEN
                RAISE EXCEPTION 'SHARIA_IBRA_POLICY_REJECTED: %', v_pol.failed_guards;
            END IF;

            IF (v_c.sharia_policy_profile_code = 'ID_DSN_MUI' AND NEW.business_date >= DATE '2022-06-24')
               OR v_c.sharia_policy_profile_code = 'MY_BNM_SAC' THEN
                IF NEW.ibra_rebate_minor < v_unearned_mrg THEN
                    RAISE EXCEPTION 'FATWA_153_2022_MANDATORY_IBRA_SHORTFALL: rebate % < unearned future margin %.',
                        NEW.ibra_rebate_minor, v_unearned_mrg;
                END IF;
                IF (NEW.principal_portion_minor + NEW.margin_or_ujrah_portion_minor + NEW.ibra_rebate_minor)
                   <> (v_c.outstanding_principal_minor + v_c.outstanding_margin_or_ujrah_minor) THEN
                    RAISE EXCEPTION 'EARLY_SETTLEMENT_BALANCE_MISMATCH: settlement must clear exact outstanding principal+margin.';
                END IF;
            END IF;
        END IF;

        UPDATE financing.contracts
        SET outstanding_principal_minor       = outstanding_principal_minor - NEW.principal_portion_minor,
            outstanding_margin_or_ujrah_minor = outstanding_margin_or_ujrah_minor - NEW.margin_or_ujrah_portion_minor - NEW.ibra_rebate_minor,
            total_ibra_rebate_minor           = total_ibra_rebate_minor + NEW.ibra_rebate_minor,
            outstanding_fees_minor            = GREATEST(outstanding_fees_minor - NEW.fee_portion_minor, 0),
            outstanding_tawidh_minor          = GREATEST(outstanding_tawidh_minor - NEW.tawidh_portion_minor, 0),
            outstanding_tazir_charity_minor   = GREATEST(outstanding_tazir_charity_minor - NEW.tazir_portion_minor, 0),
            lifecycle_status = CASE
                WHEN NEW.tx_type = 'EARLY_SETTLEMENT' THEN 'CLOSED_EARLY_IBRA'
                WHEN (outstanding_principal_minor - NEW.principal_portion_minor) = 0
                     AND (outstanding_margin_or_ujrah_minor - NEW.margin_or_ujrah_portion_minor - NEW.ibra_rebate_minor) = 0
                     THEN 'CLOSED_SETTLED'
                ELSE lifecycle_status
            END,
            financial_status = CASE
                WHEN NEW.tx_type = 'EARLY_SETTLEMENT' THEN 'SETTLED'
                WHEN (outstanding_principal_minor - NEW.principal_portion_minor) = 0
                     AND (outstanding_margin_or_ujrah_minor - NEW.margin_or_ujrah_portion_minor - NEW.ibra_rebate_minor) = 0
                     THEN 'SETTLED'
                ELSE financial_status
            END
        WHERE contract_id = v_c.contract_id;

    ELSIF NEW.tx_type = 'TAZIR_CHARITY_ASSESSMENT' THEN
        SELECT * INTO v_p FROM party.fn_trg_get_party_compliance(v_c.customer_party_id);
        SELECT * INTO v_pol
        FROM ref_data.evaluate_sharia_policy(
            v_c.sharia_policy_profile_code,
            'TAZIR_LATE_PENALTY',
            NEW.business_date,
            jsonb_build_object(
                'debtor_solvency_status', COALESCE(v_p.solvency_status, 'UNKNOWN'),
                'force_majeure', FALSE,
                'gl_dest_code', '262100',
                'bank_revenue_share_bps', 0,
                'is_compounding', FALSE
            )
        );
        IF NOT v_pol.is_compliant THEN
            RAISE EXCEPTION 'SHARIA_TAZIR_FORBIDDEN: % (%): %',
                v_c.sharia_policy_profile_code, v_pol.primary_citation, v_pol.failed_guards;
        END IF;
        UPDATE financing.contracts
        SET outstanding_tazir_charity_minor = outstanding_tazir_charity_minor + NEW.amount_minor
        WHERE contract_id = v_c.contract_id;

    ELSIF NEW.tx_type = 'TAWIDH_ASSESSMENT' THEN
        SELECT * INTO v_pol
        FROM ref_data.evaluate_sharia_policy(
            v_c.sharia_policy_profile_code,
            'TAWIDH_ACTUAL_LOSS',
            NEW.business_date,
            jsonb_build_object(
                'opportunity_cost_included', FALSE,
                'loss_proof_doc_present', (NEW.evidence_doc_id IS NOT NULL)
            )
        );
        IF NOT v_pol.is_compliant THEN
            RAISE EXCEPTION 'SHARIA_TAWIDH_FORBIDDEN: %', v_pol.failed_guards;
        END IF;
        UPDATE financing.contracts
        SET outstanding_tawidh_minor = outstanding_tawidh_minor + NEW.amount_minor
        WHERE contract_id = v_c.contract_id;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_contract_tx_apply ON financing.contract_transactions;
CREATE TRIGGER trg_contract_tx_apply
    BEFORE INSERT ON financing.contract_transactions
    FOR EACH ROW EXECUTE FUNCTION financing.fn_apply_contract_transaction();

-- 4.10 `deferred_items` CASH_BASED block + `deferred_item_amortizations` sync
CREATE OR REPLACE FUNCTION financing.fn_guard_deferred_item()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, pg_catalog
AS $$
DECLARE v_basis TEXT;
BEGIN
    SELECT accounting_basis INTO v_basis FROM financing.contracts WHERE contract_id = NEW.contract_id;
    IF v_basis = 'CASH_BASED' THEN
        RAISE EXCEPTION 'DEFERRED_ITEM_FORBIDDEN_ON_CASH_BASIS: contract % uses CASH_BASED accounting.', NEW.contract_id;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_deferred_item_guard ON financing.deferred_items;
CREATE TRIGGER trg_deferred_item_guard
    BEFORE INSERT ON financing.deferred_items
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_deferred_item();

CREATE OR REPLACE FUNCTION financing.fn_apply_deferred_amortization()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, pg_catalog
AS $$
DECLARE v_item financing.deferred_items%ROWTYPE;
BEGIN
    SELECT * INTO v_item FROM financing.deferred_items WHERE item_id = NEW.item_id FOR UPDATE;
    IF v_item.contract_id <> NEW.contract_id THEN
        RAISE EXCEPTION 'DEFERRED_CONTRACT_MISMATCH: item % does not belong to contract %.', NEW.item_id, NEW.contract_id;
    END IF;
    IF NEW.amount_minor > v_item.remaining_amount_minor THEN
        RAISE EXCEPTION 'DEFERRED_OVER_AMORTIZE: % > remaining %.', NEW.amount_minor, v_item.remaining_amount_minor;
    END IF;
    UPDATE financing.deferred_items
    SET amortized_amount_minor = amortized_amount_minor + CASE WHEN NEW.entry_kind = 'AMORTIZATION' THEN NEW.amount_minor ELSE 0 END,
        clawback_amount_minor  = clawback_amount_minor  + CASE WHEN NEW.entry_kind = 'CLAWBACK'     THEN NEW.amount_minor ELSE 0 END,
        status = CASE
            WHEN (original_amount_minor - (amortized_amount_minor + CASE WHEN NEW.entry_kind = 'AMORTIZATION' THEN NEW.amount_minor ELSE 0 END)
                  - (clawback_amount_minor + CASE WHEN NEW.entry_kind = 'CLAWBACK' THEN NEW.amount_minor ELSE 0 END)) = 0
                 THEN CASE WHEN NEW.entry_kind = 'CLAWBACK' THEN 'CLAWED_BACK' ELSE 'FULLY_AMORTIZED' END
            ELSE status
        END
    WHERE item_id = NEW.item_id;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_def_amort_apply ON financing.deferred_item_amortizations;
CREATE TRIGGER trg_def_amort_apply
    BEFORE INSERT ON financing.deferred_item_amortizations
    FOR EACH ROW EXECUTE FUNCTION financing.fn_apply_deferred_amortization();

-- 4.11 `contract_charges` & `contract_charge_settlements` guards
CREATE OR REPLACE FUNCTION financing.fn_guard_contract_charge()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, ref_data, party, security_iam, doc_registry, pg_catalog
AS $$
DECLARE
    v_c   financing.contracts%ROWTYPE;
    v_p   RECORD;
    v_pol RECORD;
BEGIN
    SELECT * INTO v_c FROM financing.contracts WHERE contract_id = NEW.contract_id;
    IF security_iam.fn_staff_is_self_dealing_party(NEW.maker_staff_id, v_c.customer_party_id) THEN
        RAISE EXCEPTION 'SELF_DEALING_CIF_BLOCKED: staff % cannot assess charge on own/related CIF.', NEW.maker_staff_id;
    END IF;

    IF NEW.charge_sharia_kind = 'TAZIR_CHARITY' THEN
        SELECT * INTO v_p FROM party.fn_trg_get_party_compliance(v_c.customer_party_id);
        IF NOT NEW.solvency_verified OR COALESCE(v_p.solvency_status, 'UNKNOWN') <> 'SOLVENT' THEN
            RAISE EXCEPTION 'SHARIA_TAZIR_ON_INSOLVENT_FORBIDDEN: Ta''zir requires verified SOLVENT Mumatil (party status=%).',
                COALESCE(v_p.solvency_status, 'UNKNOWN');
        END IF;
        SELECT * INTO v_pol
        FROM ref_data.evaluate_sharia_policy(
            v_c.sharia_policy_profile_code,
            'TAZIR_LATE_PENALTY',
            NEW.due_date,
            jsonb_build_object(
                'debtor_solvency_status', v_p.solvency_status,
                'force_majeure', (NOT NEW.force_majeure_excluded),
                'gl_dest_code', NEW.target_gl_code,
                'bank_revenue_share_bps', 0,
                'is_compounding', FALSE
            )
        );
        IF NOT v_pol.is_compliant THEN
            RAISE EXCEPTION 'SHARIA_TAZIR_POLICY_REJECTED: %', v_pol.failed_guards;
        END IF;
    ELSIF NEW.charge_sharia_kind = 'TAWIDH_ACTUAL_LOSS' THEN
        SELECT * INTO v_pol
        FROM ref_data.evaluate_sharia_policy(
            v_c.sharia_policy_profile_code,
            'TAWIDH_ACTUAL_LOSS',
            NEW.due_date,
            jsonb_build_object(
                'opportunity_cost_included', FALSE,
                'loss_proof_doc_present', (NEW.actual_loss_proof_doc_id IS NOT NULL AND doc_registry.fn_document_exists(NEW.actual_loss_proof_doc_id))
            )
        );
        IF NOT v_pol.is_compliant THEN
            RAISE EXCEPTION 'SHARIA_TAWIDH_POLICY_REJECTED: %', v_pol.failed_guards;
        END IF;
    END IF;
    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_cc_guard ON financing.contract_charges;
CREATE TRIGGER trg_cc_guard
    BEFORE INSERT OR UPDATE ON financing.contract_charges
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_contract_charge();

CREATE OR REPLACE FUNCTION financing.fn_apply_charge_settlement()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, pg_catalog
AS $$
DECLARE v_ch financing.contract_charges%ROWTYPE;
BEGIN
    SELECT * INTO v_ch FROM financing.contract_charges WHERE charge_id = NEW.charge_id FOR UPDATE;
    IF (v_ch.paid_amount_minor + v_ch.waived_amount_minor + NEW.amount_minor) > v_ch.assessed_amount_minor THEN
        RAISE EXCEPTION 'CHARGE_OVERPAYMENT_FORBIDDEN: settlement exceeds assessed - waived balance on charge %.', NEW.charge_id;
    END IF;
    UPDATE financing.contract_charges
    SET paid_amount_minor = paid_amount_minor + NEW.amount_minor,
        status = CASE
            WHEN (paid_amount_minor + NEW.amount_minor + waived_amount_minor) = assessed_amount_minor THEN 'PAID'
            ELSE 'PARTIALLY_PAID'
        END
    WHERE charge_id = NEW.charge_id;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_cc_settle_apply ON financing.contract_charge_settlements;
CREATE TRIGGER trg_cc_settle_apply
    BEFORE INSERT ON financing.contract_charge_settlements
    FOR EACH ROW EXECUTE FUNCTION financing.fn_apply_charge_settlement();

-- 4.12 Restructuring, Modifications, Anti-`Qalb al-Dayn` Refinancing, Kafalah & Collateral Triggers
CREATE OR REPLACE FUNCTION financing.fn_guard_restructuring_request()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, security_iam, platform_ops, pg_catalog
AS $$
DECLARE v_cust UUID;
BEGIN
    SELECT customer_party_id INTO v_cust FROM financing.contracts WHERE contract_id = NEW.contract_id;
    IF security_iam.fn_staff_is_self_dealing_party(NEW.requested_by_staff_id, v_cust) THEN
        RAISE EXCEPTION 'SELF_DEALING_CIF_BLOCKED: staff % cannot request restructuring for own/related CIF.', NEW.requested_by_staff_id;
    END IF;
    IF NEW.status IN ('APPROVED', 'APPLIED') THEN
        IF NEW.approval_ticket_id IS NULL OR NOT platform_ops.fn_approval_ticket_is_approved(NEW.approval_ticket_id) THEN
            RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: restructuring % requires an approved approval_ticket_id.', NEW.request_id;
        END IF;
        IF NEW.approved_by_staff_id IS NULL THEN
            RAISE EXCEPTION 'RESTRUCTURING_APPROVER_REQUIRED: approved_by_staff_id required.';
        END IF;
    END IF;
    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_restruct_guard ON financing.restructuring_requests;
CREATE TRIGGER trg_restruct_guard
    BEFORE INSERT OR UPDATE ON financing.restructuring_requests
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_restructuring_request();

CREATE OR REPLACE FUNCTION financing.fn_guard_term_modification()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, pg_catalog
AS $$
DECLARE v_contract TEXT;
BEGIN
    SELECT sharia_contract_type INTO v_contract FROM financing.contracts WHERE contract_id = NEW.contract_id;
    IF v_contract IN ('MURABAHA', 'MUTAJARA', 'TAWARRUQ', 'SALAM', 'ISTISHNA', 'QARDH')
       AND NEW.new_total_margin_minor > NEW.old_total_margin_minor THEN
        RAISE EXCEPTION 'SHARIA_QALB_AL_DAYN_MARGIN_INFLATION: % margin cannot increase (% -> %).',
            v_contract, NEW.old_total_margin_minor, NEW.new_total_margin_minor;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_term_mod_guard ON financing.contract_term_modifications;
CREATE TRIGGER trg_term_mod_guard
    BEFORE INSERT ON financing.contract_term_modifications
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_term_modification();

CREATE OR REPLACE FUNCTION financing.fn_guard_refinancing_link()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, party, security_iam, platform_ops, pg_catalog
AS $$
DECLARE
    v_old financing.contracts%ROWTYPE;
    v_new financing.contracts%ROWTYPE;
    v_p   RECORD;
BEGIN
    SELECT * INTO v_old FROM financing.contracts WHERE contract_id = NEW.old_contract_id;
    SELECT * INTO v_new FROM financing.contracts WHERE contract_id = NEW.new_contract_id;

    IF NOT security_iam.fn_staff_has_active_role(NEW.dps_approved_by_staff_id, 'DPS_SC_MEM') THEN
        RAISE EXCEPTION 'DPS_ROLE_REQUIRED: refinancing link requires active DPS_SC_MEM approval.';
    END IF;
    IF NOT platform_ops.fn_approval_ticket_is_approved(NEW.approval_ticket_id) THEN
        RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: refinancing link requires an approved approval_ticket_id.';
    END IF;

    -- Hard-block internal debt -> debt markup rollover (Qalb al-Dayn!)
    IF NEW.link_type <> 'EXTERNAL_TAKEOVER_HAWALA_31_2002'
       AND v_old.sharia_contract_type IN ('MURABAHA', 'MUTAJARA', 'TAWARRUQ', 'SALAM', 'ISTISHNA', 'QARDH')
       AND v_new.sharia_contract_type IN ('MURABAHA', 'MUTAJARA', 'TAWARRUQ', 'SALAM', 'ISTISHNA') THEN
        RAISE EXCEPTION 'SHARIA_QALB_AL_DAYN_ROLLOVER_FORBIDDEN: cannot roll % (%) into markup-bearing % (%).',
            v_old.sharia_contract_type, v_old.contract_no, v_new.sharia_contract_type, v_new.contract_no;
    END IF;

    IF NEW.link_type = 'FASAKH_CONVERSION_TO_SYIRKAH_OR_IJARAH_49_2005' THEN
        IF v_old.sharia_policy_profile_code IN ('BH_AAOIFI', 'SA_SAMA_HANBALI') THEN
            RAISE EXCEPTION 'SHARIA_FASAKH_CONVERSION_FORBIDDEN: % forbids DSN-MUI 49/2005 debt conversion.',
                v_old.sharia_policy_profile_code;
        END IF;
        SELECT * INTO v_p FROM party.fn_trg_get_party_compliance(v_old.customer_party_id);
        IF COALESCE(v_p.solvency_status, 'UNKNOWN') = 'SOLVENT' THEN
            RAISE EXCEPTION 'SHARIA_FASAKH_SOLVENT_FORBIDDEN: DSN-MUI 49/2005 conversion applies to distressed debtors only.';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_refi_link_guard ON financing.contract_refinancing_links;
CREATE TRIGGER trg_refi_link_guard
    BEFORE INSERT ON financing.contract_refinancing_links
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_refinancing_link();

CREATE OR REPLACE FUNCTION financing.fn_guard_contract_guarantor()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, ref_data, security_iam, pg_catalog
AS $$
DECLARE
    v_c   financing.contracts%ROWTYPE;
    v_pol RECORD;
BEGIN
    SELECT * INTO v_c FROM financing.contracts WHERE contract_id = NEW.contract_id;
    IF NEW.guarantor_party_id = v_c.customer_party_id THEN
        RAISE EXCEPTION 'INVALID_KAFALAH_GUARANTOR: guarantor cannot equal customer %. ', v_c.customer_party_id;
    END IF;
    IF security_iam.fn_staff_is_self_dealing_party(NEW.created_by_staff_id, v_c.customer_party_id) THEN
        RAISE EXCEPTION 'SELF_DEALING_CIF_BLOCKED: staff % cannot register guarantor on own/related CIF.', NEW.created_by_staff_id;
    END IF;

    -- Policy check ONLY when fee exceeds actual direct admin cost (pure Tabarru' / cost-only is universally Sahih)
    IF NEW.ujrah_fee_minor > NEW.actual_direct_admin_cost_minor THEN
        SELECT * INTO v_pol
        FROM ref_data.evaluate_sharia_policy(
            v_c.sharia_policy_profile_code,
            'KAFALAH_BIL_UJRAH',
            v_c.akad_date,
            jsonb_build_object(
                'ujrah_disclosed_upfront', NEW.ujrah_disclosed_upfront,
                'dps_approved', security_iam.fn_staff_has_active_role(NEW.dps_approved_by_staff_id, 'DPS_SC_MEM')
            )
        );
        IF NOT v_pol.is_compliant THEN
            RAISE EXCEPTION 'SHARIA_KAFALAH_BIL_UJRAH_FORBIDDEN: % (%): %',
                v_c.sharia_policy_profile_code, v_pol.primary_citation, v_pol.failed_guards;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_contract_guarantor_guard ON financing.contract_guarantors;
CREATE TRIGGER trg_contract_guarantor_guard
    BEFORE INSERT OR UPDATE ON financing.contract_guarantors
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_contract_guarantor();

CREATE OR REPLACE FUNCTION financing.fn_guard_guarantor_fund_alloc()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, funding, pg_catalog
AS $$
DECLARE v_g financing.contract_guarantors%ROWTYPE;
BEGIN
    SELECT * INTO v_g FROM financing.contract_guarantors WHERE guarantor_id = NEW.guarantor_id;
    IF v_g.contract_id <> NEW.contract_id THEN
        RAISE EXCEPTION 'GUARANTOR_CONTRACT_MISMATCH: guarantor % does not belong to contract %.', NEW.guarantor_id, NEW.contract_id;
    END IF;
    IF NEW.allocation_kind = 'BIND_HOLD' THEN
        IF NOT funding.fn_trg_verify_guarantor_hold(NEW.account_hold_id, v_g.guarantor_party_id, NEW.currency_code, NEW.amount_minor) THEN
            RAISE EXCEPTION 'INVALID_GUARANTOR_HOLD: hold % does not belong to guarantor % or insufficient remaining balance.',
                NEW.account_hold_id, v_g.guarantor_party_id;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_guar_alloc_guard ON financing.guarantor_fund_allocations;
CREATE TRIGGER trg_guar_alloc_guard
    BEFORE INSERT ON financing.guarantor_fund_allocations
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_guarantor_fund_alloc();

CREATE OR REPLACE FUNCTION financing.fn_guard_contract_collateral_link()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, collateral, pg_catalog
AS $$
BEGIN
    IF NOT collateral.fn_trg_verify_contract_collateral(NEW.collateral_id, NEW.lien_id, NEW.currency_code, NEW.allocated_coverage_minor) THEN
        RAISE EXCEPTION 'INVALID_CONTRACT_COLLATERAL_LINK: collateral % / lien % mismatch or insufficient pledged amount.',
            NEW.collateral_id, NEW.lien_id;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_contract_col_link_guard ON financing.contract_collateral_links;
CREATE TRIGGER trg_contract_col_link_guard
    BEFORE INSERT OR UPDATE ON financing.contract_collateral_links
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_contract_collateral_link();

-- ============================================================================
-- SECTION 5: UNIVERSAL `ENABLE + FORCE RLS` & STRICT PRIVILEGE HARDENING
-- ============================================================================

-- Root office RLS on `origination.credit_bureau_checks`
ALTER TABLE origination.credit_bureau_checks ENABLE ROW LEVEL SECURITY;
ALTER TABLE origination.credit_bureau_checks FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS backend_full_access ON origination.credit_bureau_checks;
CREATE POLICY backend_full_access ON origination.credit_bureau_checks
FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS r_actor_active ON origination.credit_bureau_checks;
CREATE POLICY r_actor_active ON origination.credit_bureau_checks
AS RESTRICTIVE FOR ALL TO app_core_runtime
USING ((SELECT security_iam.fn_current_actor_is_active()));

DROP POLICY IF EXISTS r_deny_office ON origination.credit_bureau_checks;
CREATE POLICY r_deny_office ON origination.credit_bureau_checks
AS RESTRICTIVE FOR ALL TO app_core_runtime
USING (NOT (SELECT security_iam.fn_actor_denied_office(origination.credit_bureau_checks.office_code)));

DROP POLICY IF EXISTS p_office_scope ON origination.credit_bureau_checks;
CREATE POLICY p_office_scope ON origination.credit_bureau_checks
AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (
    SELECT 1 FROM security_iam.user_role_assignments ura
    JOIN security_iam.roles rl ON rl.role_code = ura.role_code
    JOIN ref_data.offices ou   ON ou.office_code = ura.scoped_office_code
    WHERE ura.user_id = (SELECT security_iam.current_actor_id())
      AND ura.role_code = (SELECT security_iam.current_active_role())
      AND ura.status = 'ACTIVE' AND now() <@ ura.valid_period
      AND (
          rl.default_scope = 'INSTITUTION_WIDE'
          OR (rl.default_scope = 'SUBTREE'      AND origination.credit_bureau_checks.home_org_path <@ ou.org_path)
          OR (rl.default_scope = 'EXACT_OFFICE' AND origination.credit_bureau_checks.home_org_path =  ou.org_path)
      )
));

-- Dynamic ENABLE + FORCE RLS + backend_full_access + r_actor_active on ALL 30 `financing` tables
DO $$
DECLARE t TEXT;
BEGIN
    FOR t IN SELECT tablename FROM pg_tables WHERE schemaname = 'financing' LOOP
        EXECUTE format('ALTER TABLE financing.%I ENABLE ROW LEVEL SECURITY;', t);
        EXECUTE format('ALTER TABLE financing.%I FORCE ROW LEVEL SECURITY;', t);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON financing.%I;', t);
        EXECUTE format('CREATE POLICY backend_full_access ON financing.%I FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);', t);
        EXECUTE format('DROP POLICY IF EXISTS r_actor_active ON financing.%I;', t);
        EXECUTE format('CREATE POLICY r_actor_active ON financing.%I AS RESTRICTIVE FOR ALL TO app_core_runtime USING ((SELECT security_iam.fn_current_actor_is_active()));', t);
    END LOOP;
END;
$$;

-- Root office RLS on `financing.contracts` & `financing.contract_transactions`
DO $$
DECLARE t TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY['contracts', 'contract_transactions'] LOOP
        EXECUTE format('DROP POLICY IF EXISTS r_deny_office ON financing.%I;', t);
        EXECUTE format('CREATE POLICY r_deny_office ON financing.%I AS RESTRICTIVE FOR ALL TO app_core_runtime USING (NOT (SELECT security_iam.fn_actor_denied_office(financing.%I.office_code)));', t, t);
        EXECUTE format('DROP POLICY IF EXISTS p_office_scope ON financing.%I;', t);
        EXECUTE format(
            'CREATE POLICY p_office_scope ON financing.%I AS PERMISSIVE FOR SELECT TO app_core_runtime USING (EXISTS (' ||
            'SELECT 1 FROM security_iam.user_role_assignments ura ' ||
            'JOIN security_iam.roles rl ON rl.role_code = ura.role_code ' ||
            'JOIN ref_data.offices ou ON ou.office_code = ura.scoped_office_code ' ||
            'WHERE ura.user_id = (SELECT security_iam.current_actor_id()) ' ||
            'AND ura.role_code = (SELECT security_iam.current_active_role()) ' ||
            'AND ura.status = ''ACTIVE'' AND now() <@ ura.valid_period ' ||
            'AND (rl.default_scope = ''INSTITUTION_WIDE'' ' ||
            'OR (rl.default_scope = ''SUBTREE'' AND financing.%I.home_org_path <@ ou.org_path) ' ||
            'OR (rl.default_scope = ''EXACT_OFFICE'' AND financing.%I.home_org_path = ou.org_path))));',
            t, t, t
        );
    END LOOP;
END;
$$;

-- Fast 1-hop inherited `p_child_scope` on ALL remaining 28 `financing` child tables
DO $$
DECLARE t TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY[
        'murabaha_sale_terms', 'salam_istishna_terms', 'ijarah_imbt_terms',
        'partnership_terms', 'working_capital_terms',
        'contract_disbursement_tranches', 'contract_status_history',
        'contract_officer_history', 'contract_allocation_rules', 'contract_benchmarks',
        'schedule_versions', 'repayment_schedules',
        'transaction_relations', 'transaction_installment_allocations',
        'deferred_items', 'deferred_item_amortizations',
        'contract_charges', 'contract_charge_settlements', 'contract_charge_taxes',
        'post_dated_instruments',
        'restructuring_requests', 'contract_term_modifications',
        'restructuring_request_modifications', 'restructuring_parameters',
        'contract_guarantors', 'guarantor_fund_allocations', 'contract_collateral_links'
    ] LOOP
        EXECUTE format('DROP POLICY IF EXISTS p_child_scope ON financing.%I;', t);
        EXECUTE format(
            'CREATE POLICY p_child_scope ON financing.%I AS PERMISSIVE FOR SELECT TO app_core_runtime USING (EXISTS (SELECT 1 FROM financing.contracts c WHERE c.contract_id = financing.%I.contract_id));',
            t, t
        );
    END LOOP;
END;
$$;

DROP POLICY IF EXISTS p_child_scope ON financing.contract_refinancing_links;
CREATE POLICY p_child_scope ON financing.contract_refinancing_links
AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (
    EXISTS (SELECT 1 FROM financing.contracts c WHERE c.contract_id = financing.contract_refinancing_links.old_contract_id)
    OR EXISTS (SELECT 1 FROM financing.contracts c WHERE c.contract_id = financing.contract_refinancing_links.new_contract_id)
);

-- Strict grants & function lock-downs
GRANT SELECT ON origination.credit_bureau_checks TO app_core_runtime;
GRANT ALL ON origination.credit_bureau_checks TO postgres, service_role;
GRANT SELECT ON ALL TABLES IN SCHEMA financing TO app_core_runtime;
GRANT ALL ON ALL TABLES IN SCHEMA financing TO postgres, service_role;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA financing TO postgres, service_role;

REVOKE ALL ON FUNCTION party.fn_trg_get_party_compliance(UUID) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION party.fn_trg_get_party_compliance(UUID) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION funding.fn_trg_verify_settlement_txn(UUID, TEXT, BIGINT, TEXT) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION funding.fn_trg_verify_settlement_txn(UUID, TEXT, BIGINT, TEXT) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION funding.fn_trg_verify_guarantor_hold(UUID, UUID, TEXT, BIGINT) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION funding.fn_trg_verify_guarantor_hold(UUID, UUID, TEXT, BIGINT) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION collateral.fn_trg_verify_contract_collateral(UUID, UUID, TEXT, BIGINT) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION collateral.fn_trg_verify_contract_collateral(UUID, UUID, TEXT, BIGINT) TO app_core_runtime, service_role, postgres;

COMMIT;
