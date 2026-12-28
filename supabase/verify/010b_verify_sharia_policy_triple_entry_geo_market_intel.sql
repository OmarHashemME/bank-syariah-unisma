-- ============================================================================
-- VERIFICATION SUITE 010b: TWO-ROUND RED-TEAM ADVERSARIAL SUITE
--   Tests ALL 10 invariants for:
--     - Schema #18 `market_intel` (T0.5) + anti-DEMO_SYNTHETIC RLS
--     - Multi-Madhhab Policy Engine + strict PG17 jsonpath firewall
--     - 5-Layer Ribawi/Crypto/Alloy Exchange Evaluator
--     - Omar's exact solar Zakat CEIL math (365.25/354 = 2.579449% ~ 258 bps)
--     - Bidirectional Sharia Triple-Entry + Reversal Sign Swap + IFRS-16 Delta
--     - 4-Lens Status Model (`FUDHULI`, `BATIL` absorbing, `qimah` Fatwa 153/2022)
--     - Wakalah NULL supplier, self-purchase, BO >= 33.33% Inah, KJPP role check
--     - 4-Country Geo ltree crosswalk (Jakarta 3171/0391, Malang 1293, BH-16, SA SPL)
-- Safe to run repeatedly: ends with `RAISE EXCEPTION 'CLEAN_ROLLBACK_OK';`.
-- ============================================================================

DO $$
DECLARE
    v_cnt        INT;
    v_bad_fks    INT;
    v_blocked    BOOLEAN;
    v_pol        RECORD;
    v_ex         RECORD;
    v_zkt        BIGINT;
    v_s_maker    UUID;
    v_s_checker  UUID;
    v_s_dps      UUID;
    v_s_mgr      UUID;
    v_s_dinoyo   UUID;
    v_u_maker    UUID;
    v_u_checker  UUID;
    v_u_dps      UUID;
    v_u_mgr      UUID;
    v_u_dinoyo   UUID;
    v_doc_dps    UUID;
    v_doc_qabdh  UUID;
    v_doc_lpa    UUID;
    v_p_cust     UUID;
    v_p_sup_bo   UUID;
    v_p_sup_ok   UUID;
    v_prod_mrb   UUID;
    v_app_din    UUID;
    v_app_soe    UUID;
    v_unit_id    UUID;
    v_unit_mud   UUID;
    v_batch_fwd  BIGINT;
    v_batch_rev  BIGINT;
    v_batch_dlt  BIGINT;
    v_ev_fwd     BIGINT;
    v_ev_hash    CHAR(64);
    v_acc_141100 BIGINT;
    v_acc_101100 BIGINT;
    v_acc_214100 BIGINT;
    v_acc_132100 BIGINT;
    v_acc_131300 BIGINT;
    v_geo_din    BIGINT;
    v_geo_ji     BIGINT;
    v_geo_bh16   BIGINT;
    v_geo_sa     BIGINT;
    v_geo_mlg    BIGINT;
    v_geo_lowo   BIGINT;
    v_slik       TEXT;
    v_kem_jp     TEXT;
    v_bps_js     TEXT;
    v_slik_jp    TEXT;
    v_col_id     UUID;
    v_q          RECORD;
BEGIN
    -- ========================================================================
    -- CHECK 1: 18-Schema Strict DAG + FORCE RLS on ALL ref_data, market_intel, trade_asset
    -- ========================================================================
    SELECT COUNT(*) INTO v_cnt
    FROM pg_namespace
    WHERE nspname IN (
        'ref_data','market_intel','party','accounting','doc_registry','security_iam','platform_ops',
        'product_factory','collateral','trade_asset','origination',
        'funding','financing','bullion','social_finance','cash_payment','treasury','reporting'
    );
    IF v_cnt <> 18 THEN RAISE EXCEPTION 'CHECK_1_FAIL: expected 18 schemas, got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_bad_fks
    FROM pg_constraint c
    JOIN pg_class src ON src.oid = c.conrelid
    JOIN pg_namespace sn ON sn.oid = src.relnamespace
    JOIN pg_class tgt ON tgt.oid = c.confrelid
    JOIN pg_namespace tn ON tn.oid = tgt.relnamespace
    WHERE c.contype = 'f'
      AND (
          (sn.nspname = 'ref_data'     AND tn.nspname <> 'ref_data')
          OR (sn.nspname = 'market_intel' AND tn.nspname NOT IN ('market_intel','ref_data'))
          OR (sn.nspname = 'accounting'   AND tn.nspname NOT IN ('accounting','ref_data'))
          OR (sn.nspname = 'trade_asset'  AND tn.nspname NOT IN ('trade_asset','ref_data','accounting','security_iam','platform_ops','doc_registry','party','product_factory','collateral','origination'))
      );
    IF v_bad_fks <> 0 THEN RAISE EXCEPTION 'CHECK_1_FAIL: found % illegal DAG FK(s)!', v_bad_fks; END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM pg_tables t
    JOIN pg_class c ON c.relname = t.tablename
    JOIN pg_namespace n ON n.oid = c.relnamespace AND n.nspname = t.schemaname
    WHERE t.schemaname IN ('ref_data','market_intel','trade_asset')
      AND NOT (c.relrowsecurity AND c.relforcerowsecurity);
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_1_FAIL: % table(s) missing ENABLE+FORCE RLS!', v_cnt; END IF;
    RAISE NOTICE 'PASS CHECK 1 (18-Schema Strict DAG: 0 illegal FKs; 100%% FORCE RLS on ref_data, market_intel & trade_asset)';

    -- ========================================================================
    -- CHECK 2: [CRITICAL-01] Strict JSONPath Firewall + Temporal Ibra' + Kafalah
    -- ========================================================================
    v_blocked := FALSE;
    BEGIN
        INSERT INTO ref_data.sharia_policy_verdicts (profile_code, rule_code, verdict, effective_period, primary_citation, condition_spec)
        VALUES ('CLASSICAL_HANAFI', 'HAMISH_JIDDIYYAH', 'PERMITTED_WITH_CONDITIONS', '[2020-01-01,infinity)', 'Bad lax',
                '{"guards":[{"code":"BAD_LAX","assert_jsonpath":"$ ? (@.a != @.b)","message":"lax must fail"}]}'::jsonb);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%LAX_JSONPATH_FORBIDDEN%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_2_FAIL: lax jsonpath accepted!'; END IF;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO ref_data.sharia_policy_verdicts (profile_code, rule_code, verdict, effective_period, primary_citation, condition_spec)
        VALUES ('CLASSICAL_HANAFI', 'HAMISH_JIDDIYYAH', 'PERMITTED_WITH_CONDITIONS', '[2020-01-01,infinity)', 'Bad null guard',
                '{"guards": null}'::jsonb);
    EXCEPTION WHEN check_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_2_FAIL: guards=null accepted!'; END IF;

    -- Null inequality spoof on NO_INAH_LOOP MUST return is_compliant = FALSE!
    SELECT * INTO v_pol FROM ref_data.evaluate_sharia_policy(
        'SA_SAMA_HANBALI', 'TAWARRUQ_MONETIZATION', DATE '2026-12-25',
        '{"leg1_seller_id":"A","leg2_buyer_id":null,"ssb_product_approval_ref":"SSB-1"}'::jsonb
    );
    IF v_pol.is_compliant THEN RAISE EXCEPTION 'CHECK_2_FAIL: null != "A" spoof passed NO_INAH_LOOP!'; END IF;

    -- Array auto-unwrap spoof MUST return is_compliant = FALSE!
    SELECT * INTO v_pol FROM ref_data.evaluate_sharia_policy(
        'SA_SAMA_HANBALI', 'TAWARRUQ_MONETIZATION', DATE '2026-12-25',
        '{"leg1_seller_id":"A","leg2_buyer_id":["A","DECOY"],"ssb_product_approval_ref":"SSB-1"}'::jsonb
    );
    IF v_pol.is_compliant THEN RAISE EXCEPTION 'CHECK_2_FAIL: lax array unwrap spoof passed NO_INAH_LOOP!'; END IF;

    -- Root array payload MUST throw!
    v_blocked := FALSE;
    BEGIN
        PERFORM * FROM ref_data.evaluate_sharia_policy('SA_SAMA_HANBALI', 'TAWARRUQ_MONETIZATION', DATE '2026-12-25', '[{"leg1_seller_id":"A","leg2_buyer_id":"B"}]'::jsonb);
    EXCEPTION WHEN invalid_parameter_value THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_2_FAIL: root array payload accepted!'; END IF;

    -- ID_DSN_MUI Ibra' temporal split: Fatwa 23/2002 vs Fatwa 153/2022!
    SELECT * INTO v_pol FROM ref_data.evaluate_sharia_policy('ID_DSN_MUI', 'IBRA_EARLY_SETTLEMENT', DATE '2020-01-01', '{"stipulated_in_contract":false,"ibra_mode":"DISCRETIONARY"}'::jsonb);
    IF NOT v_pol.is_compliant OR v_pol.primary_citation NOT LIKE '%23/DSN-MUI%' THEN RAISE EXCEPTION 'CHECK_2_FAIL: pre-2022 Fatwa 23/2002 failed!'; END IF;
    SELECT * INTO v_pol FROM ref_data.evaluate_sharia_policy('ID_DSN_MUI', 'IBRA_EARLY_SETTLEMENT', DATE '2026-12-25', '{"stipulated_in_contract":false,"ibra_mode":"DISCRETIONARY"}'::jsonb);
    IF v_pol.is_compliant THEN RAISE EXCEPTION 'CHECK_2_FAIL: post-2022 Fatwa 153/2022 allowed DISCRETIONARY!'; END IF;
    SELECT * INTO v_pol FROM ref_data.evaluate_sharia_policy('ID_DSN_MUI', 'IBRA_EARLY_SETTLEMENT', DATE '2026-12-25', '{"ibra_mode":"MANDATORY","qimah_haliyyah_minor":100000,"qimah_ismiyyah_minor":120000}'::jsonb);
    IF NOT v_pol.is_compliant THEN RAISE EXCEPTION 'CHECK_2_FAIL: valid Fatwa 153/2022 rejected!'; END IF;

    -- Kafalah bil Ujrah: BH_AAOIFI FORBIDDEN vs ID_DSN_MUI PERMITTED_WITH_CONDITIONS
    SELECT * INTO v_pol FROM ref_data.evaluate_sharia_policy('BH_AAOIFI', 'KAFALAH_BIL_UJRAH', DATE '2026-12-25', '{"ujrah_disclosed_upfront":true,"dps_approved":true}'::jsonb);
    IF v_pol.is_compliant OR v_pol.verdict <> 'FORBIDDEN' THEN RAISE EXCEPTION 'CHECK_2_FAIL: BH_AAOIFI allowed Kafalah bil Ujrah!'; END IF;
    SELECT * INTO v_pol FROM ref_data.evaluate_sharia_policy('ID_DSN_MUI', 'KAFALAH_BIL_UJRAH', DATE '2026-12-25', '{"ujrah_disclosed_upfront":true,"dps_approved":true}'::jsonb);
    IF NOT v_pol.is_compliant THEN RAISE EXCEPTION 'CHECK_2_FAIL: ID_DSN_MUI rejected valid Fatwa 11/2000 Kafalah!'; END IF;
    RAISE NOTICE 'PASS CHECK 2 (Strict jsonpath blocked lax/null/array spoofs; Fatwa 23/2002->153/2022 & Kafalah verified!)';

    -- ========================================================================
    -- CHECK 3: [CRITICAL-08] 5-Layer Ribawi, Crypto, Gold-for-Gold & Alloy Evaluator
    -- ========================================================================
    -- Crypto blocked in ID_DSN_MUI
    SELECT * INTO v_ex FROM ref_data.evaluate_asset_exchange_rules('ID_DSN_MUI', 'CRYPTO_DIGITAL_ASSET', 'FIAT_IDR');
    IF v_ex.exchange_permitted OR v_ex.credit_sale_allowed THEN RAISE EXCEPTION 'CHECK_3_FAIL: crypto permitted in ID_DSN_MUI!'; END IF;
    -- Gold<->Gold STILL Spot+Equal even in ID_DSN_MUI!
    SELECT * INTO v_ex FROM ref_data.evaluate_asset_exchange_rules('ID_DSN_MUI', 'GOLD_BULLION_24K', 'GOLD_BULLION_24K');
    IF NOT v_ex.must_be_spot_taqabudh OR NOT v_ex.must_be_equal_qty OR v_ex.credit_sale_allowed THEN RAISE EXCEPTION 'CHECK_3_FAIL: Gold<->Gold Riba hole in ID_DSN_MUI!'; END IF;
    -- Gold<->Silver STILL Spot even in ID_DSN_MUI!
    SELECT * INTO v_ex FROM ref_data.evaluate_asset_exchange_rules('ID_DSN_MUI', 'GOLD_BULLION_24K', 'SILVER_BULLION');
    IF NOT v_ex.must_be_spot_taqabudh OR v_ex.credit_sale_allowed THEN RAISE EXCEPTION 'CHECK_3_FAIL: Gold<->Silver Riba hole in ID_DSN_MUI!'; END IF;
    -- Gold<->IDR in ID_DSN_MUI allowed WITH DEFERRED_GOLD_SALE policy hook!
    SELECT * INTO v_ex FROM ref_data.evaluate_asset_exchange_rules('ID_DSN_MUI', 'GOLD_BULLION_24K', 'FIAT_IDR');
    IF NOT v_ex.credit_sale_allowed OR v_ex.requires_policy_rule <> 'DEFERRED_GOLD_SALE' OR v_ex.alert_code <> 'SHARIA_RIBAWI_ALERT' THEN RAISE EXCEPTION 'CHECK_3_FAIL: ID Fatwa 77/2010 Cicil Emas hook failed!'; END IF;
    -- MY_BNM_SAC Jewelry<->Bullion STILL Spot+Equal!
    SELECT * INTO v_ex FROM ref_data.evaluate_asset_exchange_rules('MY_BNM_SAC', 'GOLD_JEWELRY_CRAFTED', 'GOLD_BULLION_24K');
    IF NOT v_ex.must_be_spot_taqabudh OR NOT v_ex.must_be_equal_qty THEN RAISE EXCEPTION 'CHECK_3_FAIL: MY Jewelry<->Bullion Riba hole!'; END IF;
    -- BH_AAOIFI Sub-50% Alloy vs Gold (Mudda Ajwah) & vs FIAT_BHD (Spot SS 57)!
    SELECT * INTO v_ex FROM ref_data.evaluate_asset_exchange_rules('BH_AAOIFI', 'GOLD_BULLION_24K', 'GOLD_ALLOY_40PCT');
    IF NOT v_ex.mudda_ajwah_weight_guard OR NOT v_ex.must_be_spot_taqabudh THEN RAISE EXCEPTION 'CHECK_3_FAIL: Mudda Ajwah guard missed!'; END IF;
    SELECT * INTO v_ex FROM ref_data.evaluate_asset_exchange_rules('BH_AAOIFI', 'GOLD_ALLOY_40PCT', 'FIAT_BHD');
    IF NOT v_ex.must_be_spot_taqabudh OR v_ex.credit_sale_allowed THEN RAISE EXCEPTION 'CHECK_3_FAIL: AAOIFI SS 57 sub-50%% alloy vs BHD missed!'; END IF;
    -- Fresh Apples: Ribawi in Shafi'i vs Non-Ribawi in Maliki!
    SELECT * INTO v_ex FROM ref_data.evaluate_asset_exchange_rules('CLASSICAL_SHAFII', 'FRESH_APPLES', 'FRESH_APPLES');
    IF NOT v_ex.must_be_spot_taqabudh THEN RAISE EXCEPTION 'CHECK_3_FAIL: Shafi''i apples should be Ribawi!'; END IF;
    SELECT * INTO v_ex FROM ref_data.evaluate_asset_exchange_rules('CLASSICAL_MALIKI', 'FRESH_APPLES', 'FRESH_APPLES');
    IF v_ex.must_be_spot_taqabudh OR NOT v_ex.credit_sale_allowed THEN RAISE EXCEPTION 'CHECK_3_FAIL: Maliki apples should be Non-Ribawi!'; END IF;
    -- Unmapped asset fails closed!
    v_blocked := FALSE;
    BEGIN
        PERFORM * FROM ref_data.evaluate_asset_exchange_rules('ID_DSN_MUI', 'NONEXISTENT_ASSET', 'FIAT_IDR');
    EXCEPTION WHEN restrict_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_3_FAIL: unmapped asset failed open!'; END IF;
    RAISE NOTICE 'PASS CHECK 3 (Crypto blocked; Gold<->Gold/Silver/Jewelry locked; SS 57 alloy, Fatwa 77/2010 & Shafi''i vs Maliki verified!)';

    -- ========================================================================
    -- CHECK 4: [HIGH-01] Omar's Exact Solar Zakat CEIL Math (257.9449% ~ 258 bps)
    -- ========================================================================
    v_zkt := ref_data.fn_compute_zakat_due_minor(100000000, 250, TRUE, TRUE, 365.25, 354, 'CEIL_AHABBU_LIL_FUQARA', 0);
    IF v_zkt <> 2579450 THEN RAISE EXCEPTION 'CHECK_4_FAIL: expected 2579450 (CEIL), got %', v_zkt; END IF;
    v_zkt := ref_data.fn_compute_zakat_due_minor(100000000, 250, TRUE, TRUE, 365.25, 354, 'AAOIFI_25775_CONVENTION', 0);
    IF v_zkt <> 2577500 THEN RAISE EXCEPTION 'CHECK_4_FAIL: expected 2577500 (AAOIFI), got %', v_zkt; END IF;
    -- Harvest (hawl=FALSE) skips solar proration!
    v_zkt := ref_data.fn_compute_zakat_due_minor(100000000, 1000, TRUE, FALSE, 365.25, 354, 'CEIL_AHABBU_LIL_FUQARA', 0);
    IF v_zkt <> 10000000 THEN RAISE EXCEPTION 'CHECK_4_FAIL: harvest wrongly prorated to %', v_zkt; END IF;
    -- Negative corporate base & below-Nisab return 0
    IF ref_data.fn_compute_zakat_due_minor(-5000000, 250, TRUE, TRUE) <> 0 THEN RAISE EXCEPTION 'CHECK_4_FAIL: negative base non-zero!'; END IF;
    IF ref_data.fn_compute_zakat_due_minor(100000, 250, TRUE, TRUE, 365.25, 354, 'CEIL_AHABBU_LIL_FUQARA', 500000) <> 0 THEN RAISE EXCEPTION 'CHECK_4_FAIL: below-Nisab non-zero!'; END IF;
    -- Reject AAOIFI_25775 on 1000 bps & unknown rounding mode
    v_blocked := FALSE;
    BEGIN
        PERFORM ref_data.fn_compute_zakat_due_minor(100000000, 1000, TRUE, TRUE, 365.25, 354, 'AAOIFI_25775_CONVENTION', 0);
    EXCEPTION WHEN invalid_parameter_value THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_4_FAIL: AAOIFI_25775 accepted on 1000 bps!'; END IF;
    RAISE NOTICE 'PASS CHECK 4 (Zakat CEIL 365.25/354=2579450 vs AAOIFI=2577500; non-hawl, negative & Nisab guards verified!)';

    -- Seed synthetic actors, docs & parties for Checks 5-10
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-10B-MKR', 'Maker 10b', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_maker;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-10B-CHK', 'Checker 10b', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_checker;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-10B-DPS', 'DPS 10b', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_dps;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-10B-MGR', 'KC Mgr 10b', 'ID', 'KC-MLG-SUPRAPTO', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_mgr;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-10B-DIN', 'Dinoyo RM 10b', 'ID', 'KCP-MLG-DINOYO', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_dinoyo;

    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_maker,   'u_10b_mkr') RETURNING user_id INTO v_u_maker;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_checker, 'u_10b_chk') RETURNING user_id INTO v_u_checker;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_dps,     'u_10b_dps') RETURNING user_id INTO v_u_dps;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_mgr,     'u_10b_mgr') RETURNING user_id INTO v_u_mgr;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_dinoyo,  'u_10b_din') RETURNING user_id INTO v_u_dinoyo;

    INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
    VALUES
        (v_u_dps,    v_s_dps,    'DPS_SC_MEM', 'HO-00',           'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker),
        (v_u_mgr,    v_s_mgr,    'BR_MGR',     'KC-MLG-SUPRAPTO', 'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker),
        (v_u_dinoyo, v_s_dinoyo, 'BR_RET_RM',  'KCP-MLG-DINOYO',  'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker);

    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES
        ('ID', 'HO-00',          'ID_FATWA_25Y', 'product_factory', 'dps-10b', 'DPS_OPINI', 'bss-worm', 's3://bss/dps10b.pdf', 'v1', 'application/pdf', 1024, repeat('1',64), DATE '2051-12-27', v_u_maker) RETURNING document_id INTO v_doc_dps;
    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES
        ('ID', 'KCP-MLG-DINOYO', 'ID_AKAD_10Y',  'trade_asset',     'qbd-10b', 'QABDH_BAST','bss-worm', 's3://bss/qbd10b.pdf', 'v1', 'application/pdf', 2048, repeat('2',64), DATE '2036-12-27', v_u_maker) RETURNING document_id INTO v_doc_qabdh;
    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES
        ('ID', 'KCP-MLG-DINOYO', 'ID_AKAD_10Y',  'collateral',      'lpa-10b', 'LPA_APPRAISAL','bss-worm','s3://bss/lpa10b.pdf','v1','application/pdf', 2048, repeat('3',64), DATE '2036-12-27', v_u_maker) RETURNING document_id INTO v_doc_lpa;

    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, party_roles, legal_name, display_name, kyc_status, solvency_status, activated_on)
    VALUES ('CIF-10B-CUST', 'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', ARRAY['CUSTOMER'], 'Omar Test 10b', 'Omar10b', 'ACTIVE', 'SOLVENT', DATE '2026-12-01') RETURNING party_id INTO v_p_cust;
    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, party_roles, legal_name, display_name, kyc_status, solvency_status, activated_on)
    VALUES ('CIF-10B-SUPBO', 'ID', 'KC-MLG-SUPRAPTO', 'CORPORATE', ARRAY['COMMERCIAL_SUPPLIER'], 'PT Hidden Shell 10b', 'ShellBO', 'ACTIVE', 'SOLVENT', DATE '2026-12-01') RETURNING party_id INTO v_p_sup_bo;
    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, party_roles, legal_name, display_name, kyc_status, solvency_status, activated_on)
    VALUES ('CIF-10B-SUPOK', 'ID', 'KC-MLG-SUPRAPTO', 'CORPORATE', ARRAY['COMMERCIAL_SUPPLIER'], 'PT Clean Vendor 10b', 'CleanSup', 'ACTIVE', 'SOLVENT', DATE '2026-12-01') RETURNING party_id INTO v_p_sup_ok;

    INSERT INTO party.party_corporate_profiles (party_id, legal_form, incorporation_no, supplier_verification_status, supplier_verified_by_uid, supplier_verified_at, beneficial_owners_json)
    VALUES
        (v_p_sup_bo, 'PT', 'NIB-BO-10B', 'VERIFIED', v_u_checker, now(), jsonb_build_array(jsonb_build_object('party_id', v_p_cust::TEXT, 'ownership_bps', 4000))),
        (v_p_sup_ok, 'PT', 'NIB-OK-10B', 'VERIFIED', v_u_checker, now(), '[]'::jsonb);

    SELECT id INTO v_acc_141100 FROM accounting.gl_accounts WHERE gl_code = '141100';
    SELECT id INTO v_acc_101100 FROM accounting.gl_accounts WHERE gl_code = '101100';
    SELECT id INTO v_acc_214100 FROM accounting.gl_accounts WHERE gl_code = '214100';
    SELECT id INTO v_acc_132100 FROM accounting.gl_accounts WHERE gl_code = '132100';
    SELECT id INTO v_acc_131300 FROM accounting.gl_accounts WHERE gl_code = '131300';

    -- ========================================================================
    -- CHECK 5: [CRITICAL-02,03,04,05] Sharia Triple-Entry Positive + Adversarial
    -- ========================================================================
    -- 5a: Genesis state teleportation blocked!
    v_blocked := FALSE;
    BEGIN
        INSERT INTO trade_asset.tracked_economic_units (jurisdiction_code, office_code, substance_kind, asset_class_code, currency_code, nominal_amount_minor, current_state_code)
        VALUES ('ID', 'KCP-MLG-DINOYO', 'PHYSICAL_ASSET_UNIT', 'NON_RIBAWI_TANGIBLE', 'IDR', 10000000, 'BANK_QABDH_INVENTORY');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%GENESIS_STATE_TELEPORT_FORBIDDEN%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_5a_FAIL: genesis teleportation allowed!'; END IF;

    -- Create valid genesis units (Dinoyo physical + Mudharabah origin)
    INSERT INTO trade_asset.tracked_economic_units (jurisdiction_code, office_code, substance_kind, asset_class_code, currency_code, nominal_amount_minor, physical_identifier, current_state_code)
    VALUES ('ID', 'KCP-MLG-DINOYO', 'PHYSICAL_ASSET_UNIT', 'NON_RIBAWI_TANGIBLE', 'IDR', 10000000, 'VIN-10B-001', 'SUPPLIER_INVENTORY')
    RETURNING unit_id INTO v_unit_id;

    INSERT INTO trade_asset.tracked_economic_units (jurisdiction_code, office_code, substance_kind, asset_class_code, currency_code, nominal_amount_minor, current_state_code)
    VALUES ('ID', 'KCP-MLG-DINOYO', 'MONETARY_UNIT', 'FIAT_IDR', 'IDR', 50000000, 'BANK_CAPITAL_ORIGIN')
    RETURNING unit_id INTO v_unit_mud;

    -- 5b: Direct UPDATE of current_state_code blocked!
    v_blocked := FALSE;
    BEGIN
        UPDATE trade_asset.tracked_economic_units SET current_state_code = 'BANK_QABDH_INVENTORY' WHERE unit_id = v_unit_id;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%DIRECT_JURISTIC_STATE_MUTATION_FORBIDDEN%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_5b_FAIL: direct UPDATE bypassed FSM!'; END IF;

    -- 5c: Un-gated GL posting to 141100 fails at deferred constraint check!
    v_blocked := FALSE;
    BEGIN
        INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, description)
        VALUES ('BASE_0L', DATE '2026-12-25', DATE '2026-12-25', DATE '2026-12-25', 'TEST-10B-UNGATED', 'TRADE_ASSET', 'POSTED', 'u_mkr', 'Ungated 141100')
        RETURNING batch_id INTO v_batch_fwd;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
        VALUES
            (v_batch_fwd, 1, 'KCP-MLG-DINOYO', v_acc_141100, 'IDR',  10000000,  10000000),
            (v_batch_fwd, 2, 'KCP-MLG-DINOYO', v_acc_101100, 'IDR', -10000000, -10000000);
        SET CONSTRAINTS ALL IMMEDIATE;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_TRIPLE_ENTRY_VIOLATION%' THEN v_blocked := TRUE; END IF;
    END;
    SET CONSTRAINTS ALL DEFERRED;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_5c_FAIL: ungated 141100 batch passed!'; END IF;

    -- 5d: Valid atomic Triple-Entry Qabdh (DR 141100 / CR 101100 + SHA-256 event!)
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, description, gl_posting_template_code)
    VALUES ('BASE_0L', DATE '2026-12-25', DATE '2026-12-25', DATE '2026-12-25', 'TEST-10B-QABDH-OK', 'TRADE_ASSET', 'POSTED', 'u_mkr', 'Qabdh 141100', 'FAS28_RECOGNIZE_INVENTORY')
    RETURNING batch_id INTO v_batch_fwd;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES
        (v_batch_fwd, 1, 'KCP-MLG-DINOYO', v_acc_141100, 'IDR',  10000000,  10000000),
        (v_batch_fwd, 2, 'KCP-MLG-DINOYO', v_acc_101100, 'IDR', -10000000, -10000000);
    INSERT INTO trade_asset.juristic_lifecycle_events (unit_id, from_state_code, to_state_code, transition_event_code, legal_instrument_doc_id, currency_code, posting_amount_minor, gl_journal_batch_id, evidence_payload, created_by_staff_id)
    VALUES (v_unit_id, 'SUPPLIER_INVENTORY', 'BANK_QABDH_INVENTORY', 'EXECUTE_BANK_QABDH', v_doc_qabdh, 'IDR', 10000000, v_batch_fwd, '{"qabdh_type":"HAQIQI"}'::jsonb, v_s_dinoyo)
    RETURNING event_id, event_hash INTO v_ev_fwd, v_ev_hash;
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    -- 5e: Orphan status = 'REVERSED' blocked!
    v_blocked := FALSE;
    BEGIN
        UPDATE accounting.gl_journal_batches SET status = 'REVERSED', checker_id = 'u_chk' WHERE batch_id = v_batch_fwd;
        SET CONSTRAINTS ALL IMMEDIATE;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%ORPHAN_BATCH_REVERSAL_FORBIDDEN%' THEN v_blocked := TRUE; END IF;
    END;
    SET CONSTRAINTS ALL DEFERRED;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_5e_FAIL: orphan REVERSED batch allowed!'; END IF;

    -- 5f: Paired Reversal (sign-swapped GL batch + compensating REVERSE_BANK_QABDH event!) SUCCEEDS!
    UPDATE accounting.gl_journal_batches SET status = 'REVERSED', checker_id = 'u_chk' WHERE batch_id = v_batch_fwd;
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, reverses_batch_id, description, gl_posting_template_code)
    VALUES ('BASE_0L', DATE '2026-12-25', DATE '2026-12-25', DATE '2026-12-25', 'TEST-10B-QABDH-REV', 'TRADE_ASSET', 'POSTED', 'u_mkr', v_batch_fwd, 'Rev Qabdh 141100', 'FAS28_RECOGNIZE_INVENTORY')
    RETURNING batch_id INTO v_batch_rev;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES
        (v_batch_rev, 1, 'KCP-MLG-DINOYO', v_acc_141100, 'IDR', -10000000, -10000000),
        (v_batch_rev, 2, 'KCP-MLG-DINOYO', v_acc_101100, 'IDR',  10000000,  10000000);
    INSERT INTO trade_asset.juristic_lifecycle_events (unit_id, from_state_code, to_state_code, transition_event_code, legal_instrument_doc_id, currency_code, posting_amount_minor, gl_journal_batch_id, reverses_event_id, evidence_payload, created_by_staff_id)
    VALUES (v_unit_id, 'BANK_QABDH_INVENTORY', 'SUPPLIER_INVENTORY', 'REVERSE_BANK_QABDH', v_doc_qabdh, 'IDR', 10000000, v_batch_rev, v_ev_fwd, '{"reversal_reason":"Supplier invoice defect"}'::jsonb, v_s_dinoyo);
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    -- 5g: EXT_MY_BNM_MFRS IFRS-16 IMBT Delta (DR 131300 / CR 132100) succeeds while non-delta 141100 is blocked!
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, description)
    VALUES ('EXT_MY_BNM_MFRS', DATE '2026-12-25', DATE '2026-12-25', DATE '2026-12-25', 'TEST-10B-DELTA-OK', 'FINANCING', 'POSTED', 'u_mkr', 'MFRS 16 IMBT delta')
    RETURNING batch_id INTO v_batch_dlt;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES
        (v_batch_dlt, 1, 'HO-MY-00', v_acc_131300, 'MYR',  5000000,  5000000),
        (v_batch_dlt, 2, 'HO-MY-00', v_acc_132100, 'MYR', -5000000, -5000000);
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, description)
        VALUES ('EXT_MY_BNM_MFRS', DATE '2026-12-25', DATE '2026-12-25', DATE '2026-12-25', 'TEST-10B-DELTA-BAD', 'FINANCING', 'POSTED', 'u_mkr', 'Illegal 141100 delta')
        RETURNING batch_id INTO v_batch_dlt;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
        VALUES
            (v_batch_dlt, 1, 'HO-MY-00', v_acc_141100, 'MYR',  5000000,  5000000),
            (v_batch_dlt, 2, 'HO-MY-00', v_acc_101100, 'MYR', -5000000, -5000000);
        SET CONSTRAINTS ALL IMMEDIATE;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%DELTA_LEDGER_TRIPLE_ENTRY_FORBIDDEN%' THEN v_blocked := TRUE; END IF;
    END;
    SET CONSTRAINTS ALL DEFERRED;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_5g_FAIL: non-delta 141100 allowed on EXTENSION_DELTA!'; END IF;

    -- 5h: Mudharabah Trust Capital CANNOT become debt on normal market loss!
    INSERT INTO trade_asset.juristic_lifecycle_events (unit_id, from_state_code, to_state_code, transition_event_code, legal_instrument_doc_id, currency_code, posting_amount_minor, evidence_payload, created_by_staff_id)
    VALUES (v_unit_mud, 'BANK_CAPITAL_ORIGIN', 'MUDHARABAH_AMANAH_CAPITAL', 'DISBURSE_MUDHARABAH_CAPITAL', v_doc_qabdh, 'IDR', 50000000, '{"nisbah_agreed":true,"capital_guaranteed_clause":false}'::jsonb, v_s_dinoyo);

    v_blocked := FALSE;
    BEGIN
        INSERT INTO trade_asset.juristic_lifecycle_events (unit_id, from_state_code, to_state_code, transition_event_code, legal_instrument_doc_id, currency_code, posting_amount_minor, evidence_payload, created_by_staff_id)
        VALUES (v_unit_mud, 'MUDHARABAH_AMANAH_CAPITAL', 'MUDHARABAH_BREACH_DHAMAN_DEBT', 'INQILAB_YAD_PROVEN_BREACH', v_doc_qabdh, 'IDR', 50000000, '{"breach_kind":"TAQSIR","normal_market_loss":true,"breach_proof_doc_id":"doc-1"}'::jsonb, v_s_dinoyo);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_EVIDENCE_GATE_FAILED%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_5h_FAIL: Mudharabah turned into debt on normal market loss!'; END IF;
    RAISE NOTICE 'PASS CHECK 5 (Sharia Triple-Entry: genesis/direct-update/ungated/orphan-rev/delta-bad/Mudharabah-guarantee blocked; atomic Qabdh + paired Reversal + IFRS-16 delta PASSED!)';

    -- ========================================================================
    -- CHECK 6: [CRITICAL-06] 4-Lens Validity FSM + Absorbing BATIL + Fatwa 153 Qimah
    -- ========================================================================
    INSERT INTO product_factory.financing_products (product_code, short_name, display_name, jurisdiction_code, currency_code, sharia_contract_type, subject_matter_class, precondition_mode, accounting_basis, pricing_method, early_settlement_policy, min_principal_minor, default_principal_minor, max_principal_minor, min_tenor_months, max_tenor_months, default_margin_or_ujrah_bps, control_gl_code, dps_approval_doc_id, dps_approved_by_staff_id, status)
    VALUES ('MRB-10B', 'MRB10B', 'Murabaha 10b', 'ID', 'IDR', 'MURABAHA', 'AYN_ASSET', 'DIRECT_PO_QABDH_FIRST', 'ACCRUAL_PERIODIC', 'FIXED_SALE_MARGIN', 'IBRA_MANDATORY_153', 1000000, 10000000, 50000000000, 1, 60, 800, '121100', v_doc_dps, v_s_dps, 'ACTIVE')
    RETURNING product_id INTO v_prod_mrb;

    INSERT INTO origination.financing_applications (application_no, jurisdiction_code, office_code, applicant_party_id, product_id, sharia_contract_type, currency_code, requested_amount_minor, proposed_tenor_months, rm_staff_id)
    VALUES ('APP-10B-DIN', 'ID', 'KCP-MLG-DINOYO', v_p_cust, v_prod_mrb, 'MURABAHA', 'IDR', 100000000, 24, v_s_dinoyo) RETURNING application_id INTO v_app_din;
    INSERT INTO origination.financing_applications (application_no, jurisdiction_code, office_code, applicant_party_id, product_id, sharia_contract_type, currency_code, requested_amount_minor, proposed_tenor_months, rm_staff_id)
    VALUES ('APP-10B-SOE', 'ID', 'KCP-MLG-SOETTA', v_p_cust, v_prod_mrb, 'MURABAHA', 'IDR', 100000000, 24, v_s_dinoyo) RETURNING application_id INTO v_app_soe;

    -- Fatwa 153/2022 Qimah required at READY_FOR_AKAD
    v_blocked := FALSE;
    BEGIN
        UPDATE origination.financing_applications SET lifecycle_stage = 'READY_FOR_AKAD' WHERE application_id = v_app_din;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%FATWA_153_2022_QIMAH_REQUIRED%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_6_FAIL: ID Murabaha reached READY_FOR_AKAD without Qimah!'; END IF;

    -- Shafi'i Fudhuli -> BATIL, then BATIL is strictly absorbing & blocks Wa'd/PO!
    UPDATE origination.financing_applications SET sharia_validity_status = 'BATIL', validity_transition_cause_code = 'FUDHULI_UNMANDATED' WHERE application_id = v_app_soe;
    v_blocked := FALSE;
    BEGIN
        UPDATE origination.financing_applications SET sharia_validity_status = 'SAHIH', validity_transition_cause_code = 'STANDARD_EXECUTION' WHERE application_id = v_app_soe;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_BATIL_ABSORBING%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_6_FAIL: BATIL application became SAHIH!'; END IF;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO origination.contract_promises_wad (application_id, promise_structure, promise_kind, bindingness_mode, madhhab_basis, promisor_party_id, promisee_party_id, currency_code, promised_price_minor, valid_until_date)
        VALUES (v_app_soe, 'UNILATERAL_WAD', 'WAD_PURCHASE_MPO', 'MULZIM_UNILATERAL', 'ID_DSN_MUI', v_p_cust, v_p_sup_ok, 'IDR', 100000000, DATE '2027-01-31');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_APP_NON_OPERABLE%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_6_FAIL: BATIL app issued Wa''d!'; END IF;
    RAISE NOTICE 'PASS CHECK 6 (4-Lens FSM: Fatwa 153 Qimah enforced, Fudhuli->BATIL absorbing, BATIL blocks Wa''d!)';

    -- ========================================================================
    -- CHECK 7: [CRITICAL-07 & HIGH-03] Wakalah NULL/Self + BO >= 33.33% Inah + KJPP Role
    -- ========================================================================
    v_blocked := FALSE;
    BEGIN
        INSERT INTO trade_asset.wakalah_purchase_mandates (mandate_no, jurisdiction_code, office_code, application_id, agent_party_id, supplier_party_id, mandate_date, sla_days, funds_disbursed_minor, currency_code, status)
        VALUES ('WK-10B-NULL', 'ID', 'KCP-MLG-DINOYO', v_app_din, v_p_cust, NULL, DATE '2026-12-25', 15, 10000000, 'IDR', 'FUNDS_RELEASED_TO_AGENT');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%WAKALAH_SUPPLIER_REQUIRED%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_7_FAIL: Wakalah released funds with NULL supplier!'; END IF;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO trade_asset.wakalah_purchase_mandates (mandate_no, jurisdiction_code, office_code, application_id, agent_party_id, supplier_party_id, mandate_date, sla_days, funds_disbursed_minor, currency_code)
        VALUES ('WK-10B-SELF', 'ID', 'KCP-MLG-DINOYO', v_app_din, v_p_sup_ok, v_p_sup_ok, DATE '2026-12-25', 15, 10000000, 'IDR');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_WAKIL_SELF_PURCHASE_FORBIDDEN%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_7_FAIL: Wakil self-purchase allowed!'; END IF;

    -- Corporate-veil BO 40% >= 33.33% Inah PO blocked!
    v_blocked := FALSE;
    BEGIN
        INSERT INTO trade_asset.purchase_orders (po_no, jurisdiction_code, office_code, supplier_party_id, application_id, item_sku, item_description, ordered_qty_minor, unit_cost_minor, total_cost_minor, currency_code, created_by_staff_id)
        VALUES ('PO-10B-BO', 'ID', 'KCP-MLG-DINOYO', v_p_sup_bo, v_app_din, 'CAR', 'Avanza', 1000, 10000000, 10000000, 'IDR', v_s_dinoyo);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_BAI_AL_INAH_FORBIDDEN%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_7_FAIL: 40%% BO corporate-veil Inah PO allowed!'; END IF;

    -- Non-appraiser blocked as EXTERNAL_KJPP
    INSERT INTO collateral.collateral_assets (collateral_no, jurisdiction_code, office_code, owner_party_id, collateral_kind, legal_title_no, currency_code, status)
    VALUES ('COL-10B', 'ID', 'KCP-MLG-DINOYO', v_p_cust, 'LAND_BUILDING_SHM', 'SHM-10B', 'IDR', 'ACTIVE') RETURNING collateral_id INTO v_col_id;
    v_blocked := FALSE;
    BEGIN
        INSERT INTO collateral.collateral_appraisals (collateral_id, appraisal_kind, external_kjpp_party_id, appraisal_date, valid_until_date, currency_code, market_value_minor, liquidation_value_minor, haircut_bps, report_doc_id)
        VALUES (v_col_id, 'EXTERNAL_KJPP', v_p_sup_ok, DATE '2026-12-20', DATE '2027-12-20', 'IDR', 600000000000, 480000000000, 2000, v_doc_lpa);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%INVALID_EXTERNAL_APPRAISER%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_7_FAIL: supplier accepted as EXTERNAL_KJPP!'; END IF;
    RAISE NOTICE 'PASS CHECK 7 (Wakalah NULL/self blocked, 40%% BO Inah veil pierced, non-KJPP appraiser blocked!)';

    -- ========================================================================
    -- CHECK 8: [CRITICAL-10] 4-Country Geo Crosswalk, ltree Cycle & SA/BH/ID Guards
    -- ========================================================================
    SELECT external_code INTO v_kem_jp FROM ref_data.geo_external_code_mappings m JOIN ref_data.geo_locations g ON g.geo_location_id=m.geo_location_id WHERE g.geo_code='ID_JK_PUSAT' AND m.code_system='ID_KEMENDAGRI';
    SELECT external_code INTO v_bps_js FROM ref_data.geo_external_code_mappings m JOIN ref_data.geo_locations g ON g.geo_location_id=m.geo_location_id WHERE g.geo_code='ID_JK_SELATAN' AND m.code_system='ID_BPS_WILKERSTAT';
    SELECT external_code INTO v_slik_jp FROM ref_data.geo_external_code_mappings m JOIN ref_data.geo_locations g ON g.geo_location_id=m.geo_location_id WHERE g.geo_code='ID_JK_PUSAT' AND m.code_system='ID_OJK_SLIK_DATI2';
    IF v_kem_jp <> '3171' OR v_bps_js <> '3171' OR v_slik_jp <> '0391' THEN RAISE EXCEPTION 'CHECK_8_FAIL: Jakarta crosswalk corrupted (%/%/%)', v_kem_jp, v_bps_js, v_slik_jp; END IF;

    SELECT geo_location_id INTO v_geo_din  FROM ref_data.geo_locations WHERE geo_code = 'ID_JI_MLG_DINOYO';
    SELECT geo_location_id INTO v_geo_ji   FROM ref_data.geo_locations WHERE geo_code = 'ID_JI';
    SELECT geo_location_id INTO v_geo_bh16 FROM ref_data.geo_locations WHERE geo_code = 'BH_16';
    SELECT geo_location_id INTO v_geo_sa   FROM ref_data.geo_locations WHERE geo_code = 'SA_01_RIYADH';
    SELECT geo_location_id INTO v_geo_mlg  FROM ref_data.geo_locations WHERE geo_code = 'ID_JI_MLG';
    SELECT geo_location_id INTO v_geo_lowo FROM ref_data.geo_locations WHERE geo_code = 'ID_JI_MLG_LOWOKWARU';

    -- ltree cycle reparenting blocked!
    v_blocked := FALSE;
    BEGIN
        UPDATE ref_data.geo_locations SET parent_geo_id = v_geo_lowo WHERE geo_location_id = v_geo_mlg;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%GEO_CYCLE_DETECTED%' OR SQLERRM LIKE '%GEO_LEVEL_INVERSION%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_8_FAIL: geo cycle allowed!'; END IF;

    -- Abolished BH-16 blocked, non-leaf ID province blocked, missing SA SPL blocked!
    v_blocked := FALSE;
    BEGIN
        INSERT INTO party.party_addresses (party_id, address_type, jurisdiction_code, street_line_1, city_kabupaten, province_state, leaf_geo_location_id, country_address_fields)
        VALUES (v_p_cust, 'CORRESPONDENCE', 'BH', '', 'Central', 'Central', v_geo_bh16, '{"block_no":"317","road_no":"1702","building_no":"45"}'::jsonb);
    EXCEPTION WHEN check_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_8_FAIL: abolished BH-16 accepted!'; END IF;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO party.party_addresses (party_id, address_type, jurisdiction_code, street_line_1, city_kabupaten, province_state, leaf_geo_location_id, postal_code)
        VALUES (v_p_cust, 'CORRESPONDENCE', 'ID', 'Jl. MT Haryono', 'Kota Malang', 'Jawa Timur', v_geo_ji, '65144');
    EXCEPTION WHEN check_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_8_FAIL: province-level ID geo accepted!'; END IF;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO party.party_addresses (party_id, address_type, jurisdiction_code, street_line_1, city_kabupaten, province_state, leaf_geo_location_id, postal_code, country_address_fields)
        VALUES (v_p_cust, 'CORRESPONDENCE', 'SA', 'King Fahd Rd', 'Riyadh', 'Riyadh', v_geo_sa, '12345', '{"building_no":"1234"}'::jsonb);
    EXCEPTION WHEN check_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_8_FAIL: missing SA SPL short address bypassed CHECK!'; END IF;

    -- Valid Malang Dinoyo address resolves to OJK SLIK 1293 via security_invoker view!
    INSERT INTO party.party_addresses (party_id, address_type, jurisdiction_code, street_line_1, city_kabupaten, province_state, leaf_geo_location_id, postal_code, is_primary)
    VALUES (v_p_cust, 'RESIDENTIAL_DOMISILI', 'ID', 'Jl. MT Haryono 193', 'Kota Malang', 'Jawa Timur', v_geo_din, '65144', TRUE);

    SET LOCAL ROLE app_core_runtime;
    PERFORM set_config('app.user_id', v_u_dinoyo::TEXT, true);
    PERFORM set_config('app.active_role', 'BR_RET_RM', true);
    SELECT ojk_slik_dati2_code INTO v_slik FROM reporting.v_id_customer_slik_geography WHERE party_id = v_p_cust;
    RESET ROLE;
    IF v_slik <> '1293' THEN RAISE EXCEPTION 'CHECK_8_FAIL: Malang Dinoyo SLIK expected 1293, got %', v_slik; END IF;
    RAISE NOTICE 'PASS CHECK 8 (Jakarta 3171/3171/0391 & Malang SLIK 1293 verified; cycle, BH-16, non-leaf & missing SA SPL blocked!)';

    -- ========================================================================
    -- CHECK 9: [CRITICAL-09 & HIGH-04] `market_intel` Secret, SS-62 & Anti-DEMO RLS
    -- ========================================================================
    v_blocked := FALSE;
    BEGIN
        INSERT INTO market_intel.data_sources (source_code, provider_kind, source_trust_tier, display_name, non_secret_config)
        VALUES ('BAD_SRC', 'CENTRAL_BANK', 'LICENSED_VENDOR', 'Bad', '{"headers":{"API_KEY":"leak"}}'::jsonb);
    EXCEPTION WHEN check_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_9_FAIL: nested API_KEY accepted!'; END IF;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO market_intel.security_sharia_screenings (source_code, profile_code, asset_class_code, security_ticker, as_of_date, interest_debt_bps, interest_cash_bps, non_halal_rev_bps, has_face_value_purchase_undertaking, true_sale_risk_transfer, is_compliant_pre_ss62, is_compliant_ss62)
        VALUES ('IDX_ISSI_OJK_ID', 'BH_AAOIFI', 'SUKUK_CERTIFICATE', 'SUK-BAD', DATE '2026-12-25', 1000, 1000, 100, TRUE, FALSE, TRUE, TRUE);
    EXCEPTION WHEN check_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_9_FAIL: contradictory SS-62 Sukuk flag allowed!'; END IF;

    -- Insert DEMO_SYNTHETIC quote & prove RESTRICTIVE RLS hides it from app_core_runtime!
    INSERT INTO market_intel.price_quotes (source_code, asset_class_code, quote_currency_code, priced_unit_code, quote_side, price_minor, effective_ts, quote_date)
    VALUES ('RANDA_DEMO_SYNTHETIC', 'GOLD_BULLION_24K', 'IDR', 'GRAM', 'OFFICIAL_FIXING', 999999999, TIMESTAMPTZ '2026-12-25 03:00:00+00', DATE '2026-12-25');

    SET LOCAL ROLE app_core_runtime;
    SELECT COUNT(*) INTO v_cnt FROM market_intel.price_quotes WHERE source_code = 'RANDA_DEMO_SYNTHETIC';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_9_FAIL: app_core_runtime saw DEMO_SYNTHETIC quote!'; END IF;
    SELECT * INTO v_q FROM market_intel.fn_get_authoritative_price_quote('GOLD_BULLION_24K', 'IDR', 'GRAM', TIMESTAMPTZ '2026-12-25 06:00:00+00', 48);
    RESET ROLE;
    IF v_q.source_code <> 'ANTAM_GOLD_ID' OR v_q.price_minor <> 155000000 THEN RAISE EXCEPTION 'CHECK_9_FAIL: wrong authoritative quote %', v_q.source_code; END IF;

    -- Stale/look-ahead check raises no_data_found
    v_blocked := FALSE;
    BEGIN
        PERFORM * FROM market_intel.fn_get_authoritative_price_quote('GOLD_BULLION_24K', 'IDR', 'GRAM', TIMESTAMPTZ '2026-12-20 00:00:00+00', 48);
    EXCEPTION WHEN no_data_found THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_9_FAIL: look-ahead/missing quote did not fail closed!'; END IF;
    RAISE NOTICE 'PASS CHECK 9 (Nested API_KEY & SS-62 contradiction blocked; DEMO_SYNTHETIC hidden by RESTRICTIVE RLS; authoritative quote verified!)';

    -- ========================================================================
    -- CHECK 10: [HIGH-02 & MEDIUM-02] Live RLS, Trigger-Only Guard & Cross-Jur Office
    -- ========================================================================
    v_blocked := FALSE;
    BEGIN
        PERFORM trade_asset.fn_verify_juristic_event_for_gl_batch(v_batch_fwd);
    EXCEPTION WHEN insufficient_privilege THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_10_FAIL: direct call to trigger-only verifier succeeded!'; END IF;

    v_blocked := FALSE;
    BEGIN
        UPDATE ref_data.offices SET sharia_policy_profile_code = 'MY_BNM_SAC' WHERE office_code = 'KCP-MLG-DINOYO';
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%OFFICE_PROFILE_JURISDICTION_MISMATCH%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_10_FAIL: ID office bound MY_BNM_SAC without sandbox override!'; END IF;

    SET LOCAL ROLE app_core_runtime;
    PERFORM set_config('app.user_id', v_u_dinoyo::TEXT, true);
    PERFORM set_config('app.active_role', 'BR_RET_RM', true);
    SELECT COUNT(*) INTO v_cnt FROM trade_asset.tracked_economic_units WHERE unit_id IN (v_unit_id, v_unit_mud);
    IF v_cnt <> 2 THEN RAISE EXCEPTION 'CHECK_10_FAIL: Dinoyo RM saw %/2 own units!', v_cnt; END IF;
    SELECT COUNT(*) INTO v_cnt FROM trade_asset.juristic_lifecycle_events WHERE unit_id = v_unit_id;
    IF v_cnt <> 2 THEN RAISE EXCEPTION 'CHECK_10_FAIL: Dinoyo RM saw %/2 own unit events!', v_cnt; END IF;
    RESET ROLE;
    RAISE NOTICE 'PASS CHECK 10 (Trigger-only guard, office jurisdiction mismatch block, & live tracked_units RLS verified!)';

    RAISE EXCEPTION 'CLEAN_ROLLBACK_OK';
END;
$$;
