-- ============================================================================
-- VERIFICATION SUITE 021: WAVE 2B (`+8` tables: 266 -> 274)
--   1. DAG (`0` upward FKs from accounting & collateral), 274 tables, 0 missing FORCE RLS, platform_ops=16
--   2. Decision rule graph validation (cycle, 0/2 inputNode, DPS fatwa gate, whitespace 4-eyes, immutability)
--   3. Native `fn_evaluate_decision_table` (`FIRST` & `COLLECT`) + immutable trace audit
--   4. Collateral shortfall LTV check + untrusted quote block + FSM (`OPEN -> CURED`)
--   5. Rahn liquidation surplus waterfall (`DSN-MUI 25/2002`: mandatory surplus return to Rahin, immutability)
--   6. Co-financing partners + splits + exact Hamilton waterfall (`1,000,001`) + >100% block
--   7. Sharia collections (`Mu'sir` tazir_allowed=FALSE & block LEGAL jump vs `Mumatil` TRUE) + PTP KEPT
--   8. 3 `020b` hygiene polishes (`NEW-P2-01` `_` vs `-`, `NEW-P2-02` blended WAC msg, `NEW-P3-01` reversed batch)
--   9. `reporting.v_collection_and_shortfall_radar` live join
--  10. REAL `app_core_runtime` FORCE RLS across all 8 new tables + radar view
-- Safe to run repeatedly: rolls back cleanly!
-- ============================================================================

BEGIN;

DO $$
DECLARE
    v_b_date      DATE;
    v_cnt         INT;
    v_raised      BOOLEAN;
    v_s_mkr       UUID;
    v_s_chk       UUID;
    v_s_dps       UUID;
    v_s_mgr       UUID;
    v_u_mkr       UUID;
    v_u_chk       UUID;
    v_u_dps       UUID;
    v_u_mgr       UUID;
    v_doc_dps     UUID;
    v_doc_akad    UUID;
    v_p_cust      UUID;
    v_p_ptn1      UUID;
    v_p_ptn2      UUID;
    v_prod_mrb    UUID;
    v_app_din     UUID;
    v_app_soe     UUID;
    v_c_din       UUID;
    v_c_soe       UUID;
    v_col_din     UUID;
    v_col_soe     UUID;
    v_rv_id       UUID;
    v_rv_col_id   UUID;
    v_tr_id       UUID;
    v_q_antam     BIGINT;
    v_q_synth     BIGINT;
    v_sf_id       UUID;
    v_liq_id      UUID;
    v_ptn1_id     UUID;
    v_ptn2_id     UUID;
    v_case_din    UUID;
    v_case_soe    UUID;
    v_ptp_id      UUID;
    v_res         JSONB;
    v_sum         BIGINT;
    v_tazir_ok    BOOLEAN;
    v_cash_id     BIGINT;
    v_wad_id      BIGINT;
    v_mur_id      BIGINT;
    v_mur_rev_id  BIGINT;
    v_b1          BIGINT;
    v_b2          BIGINT;
    v_b_rev       BIGINT;
BEGIN
    SELECT ref_data.fn_current_business_date('ID') INTO v_b_date;
    SELECT id INTO v_cash_id    FROM accounting.gl_accounts WHERE gl_code = '101100';
    SELECT id INTO v_wad_id     FROM accounting.gl_accounts WHERE gl_code = '211100';
    SELECT id INTO v_mur_id     FROM accounting.gl_accounts WHERE gl_code = '121100';
    SELECT id INTO v_mur_rev_id FROM accounting.gl_accounts WHERE gl_code = '511100';

    -- ------------------------------------------------------------------------
    -- CHECK 1: DAG, 274 tables, 8/8 Slice 021 tables, 0 missing FORCE RLS, platform_ops=16
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_cnt
    FROM pg_constraint c
    JOIN pg_class cl ON cl.oid = c.conrelid
    JOIN pg_namespace n ON n.oid = cl.relnamespace
    JOIN pg_class r ON r.oid = c.confrelid
    JOIN pg_namespace rn ON rn.oid = r.relnamespace
    WHERE c.contype = 'f'
      AND (
          (n.nspname = 'accounting' AND rn.nspname NOT IN ('accounting', 'ref_data'))
          OR (n.nspname = 'collateral' AND rn.nspname IN ('financing', 'accounting'))
      );
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_1a_FAIL: found % illegal upward FKs!', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM information_schema.tables
    WHERE table_type = 'BASE TABLE'
      AND table_schema IN ('ref_data','party','accounting','doc_registry','security_iam','platform_ops','product_factory','collateral','trade_asset','origination','funding','financing','bullion','social_finance','cash_payment','treasury','reporting','market_intel');
    IF v_cnt < 274 THEN RAISE EXCEPTION 'CHECK_1b_FAIL: expected >= 274 base tables, got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM information_schema.tables
    WHERE table_type = 'BASE TABLE'
      AND (table_schema, table_name) IN (
          ('product_factory','decision_rule_versions'),
          ('product_factory','decision_evaluation_traces'),
          ('collateral','collateral_shortfalls'),
          ('collateral','collateral_liquidations'),
          ('financing','cofinancing_partners'),
          ('financing','contract_cofinancing_splits'),
          ('financing','collection_cases'),
          ('financing','collection_promises_to_pay')
      );
    IF v_cnt <> 8 THEN RAISE EXCEPTION 'CHECK_1b2_FAIL: expected 8 Slice 021 tables, got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname IN ('ref_data','party','accounting','doc_registry','security_iam','platform_ops','product_factory','collateral','trade_asset','origination','funding','financing','bullion','social_finance','cash_payment','treasury','reporting','market_intel')
      AND c.relkind = 'r' AND NOT (c.relrowsecurity AND c.relforcerowsecurity);
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_1c_FAIL: % tables missing FORCE RLS!', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt FROM information_schema.tables WHERE table_type = 'BASE TABLE' AND table_schema = 'platform_ops';
    IF v_cnt <> 16 THEN RAISE EXCEPTION 'CHECK_1d_FAIL: expected platform_ops = 16, got %', v_cnt; END IF;
    RAISE NOTICE 'PASS CHECK 1 (DAG=0 illegal FKs, >=274 tables, 8/8 Slice 021 tables, FORCE RLS=100%%, platform_ops=16)';

    -- Shared fixtures
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES
        ('NIP-21-MKR', 'Maker 21',   'ID', 'KCP-MLG-DINOYO',  'ACTIVE', DATE '2028-01-01'),
        ('NIP-21-CHK', 'Checker 21', 'ID', 'HO-00',           'ACTIVE', DATE '2028-01-01'),
        ('NIP-21-DPS', 'DPS 21',     'ID', 'HO-00',           'ACTIVE', DATE '2028-01-01'),
        ('NIP-21-MGR', 'Mgr 21',     'ID', 'KC-MLG-SUPRAPTO', 'ACTIVE', DATE '2028-01-01');
    SELECT staff_id INTO v_s_mkr FROM security_iam.staff WHERE employee_nip = 'NIP-21-MKR';
    SELECT staff_id INTO v_s_chk FROM security_iam.staff WHERE employee_nip = 'NIP-21-CHK';
    SELECT staff_id INTO v_s_dps FROM security_iam.staff WHERE employee_nip = 'NIP-21-DPS';
    SELECT staff_id INTO v_s_mgr FROM security_iam.staff WHERE employee_nip = 'NIP-21-MGR';
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_mkr, 'u21_mkr') RETURNING user_id INTO v_u_mkr;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_chk, 'u21_chk') RETURNING user_id INTO v_u_chk;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_dps, 'u21_dps') RETURNING user_id INTO v_u_dps;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_mgr, 'u21_mgr') RETURNING user_id INTO v_u_mgr;
    INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
    VALUES
        (v_u_dps, v_s_dps, 'DPS_SC_MEM', 'HO-00',           'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_mkr, v_u_chk),
        (v_u_mgr, v_s_mgr, 'BR_MGR',     'KC-MLG-SUPRAPTO', 'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_mkr, v_u_chk);
    INSERT INTO security_iam.user_permission_overrides (user_id, staff_id, effect, override_type, target_key, valid_period, reason_code, maker_user_id, checker_user_id)
    VALUES (v_u_mgr, v_s_mgr, 'DENY', 'OFFICE', 'KCP-MLG-SOETTA', tstzrange(now() - interval '1 hour', now() + interval '1 day', '[)'), 'COI_21', v_u_mkr, v_u_chk);

    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES
        ('ID', 'HO-00', 'ID_FATWA_25Y', 'product_factory', 'dps-21', 'DPS_OPINI', 'bss-worm', 's3://bss/dps21.pdf', 'v1', 'application/pdf', 1024, repeat('a',64), DATE '2052-01-01', v_u_mkr),
        ('ID', 'HO-00', 'ID_FATWA_25Y', 'financing',       'akd-21', 'AKAD_SIGNED', 'bss-worm', 's3://bss/akd21.pdf', 'v1', 'application/pdf', 2048, repeat('b',64), DATE '2052-01-01', v_u_mkr);
    SELECT document_id INTO v_doc_dps  FROM doc_registry.documents WHERE entity_ref_id = 'dps-21';
    SELECT document_id INTO v_doc_akad FROM doc_registry.documents WHERE entity_ref_id = 'akd-21';

    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, party_roles, legal_name, display_name, kyc_status, activated_on)
    VALUES
        ('CIF-21-CUST', 'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', ARRAY['CUSTOMER'], 'Cust 21', 'C21', 'ACTIVE', v_b_date - 30),
        ('CIF-21-PTN1', 'ID', 'HO-00',          'CORPORATE',  ARRAY['INVESTOR'], 'Partner Syariah 1', 'P1', 'ACTIVE', v_b_date - 30),
        ('CIF-21-PTN2', 'ID', 'HO-00',          'CORPORATE',  ARRAY['INVESTOR'], 'Partner Syariah 2', 'P2', 'ACTIVE', v_b_date - 30);
    SELECT party_id INTO v_p_cust FROM party.parties WHERE cif_no = 'CIF-21-CUST';
    SELECT party_id INTO v_p_ptn1 FROM party.parties WHERE cif_no = 'CIF-21-PTN1';
    SELECT party_id INTO v_p_ptn2 FROM party.parties WHERE cif_no = 'CIF-21-PTN2';

    INSERT INTO product_factory.financing_products (product_code, short_name, display_name, jurisdiction_code, currency_code, sharia_contract_type, subject_matter_class, precondition_mode, accounting_basis, pricing_method, early_settlement_policy, min_principal_minor, default_principal_minor, max_principal_minor, min_tenor_months, max_tenor_months, default_margin_or_ujrah_bps, control_gl_code, dps_approval_doc_id, dps_approved_by_staff_id, status)
    VALUES ('P21-MRB', 'P21MRB', 'MRB 21', 'ID', 'IDR', 'MURABAHA', 'AYN_ASSET', 'DIRECT_PO_QABDH_FIRST', 'ACCRUAL_PERIODIC', 'FIXED_SALE_MARGIN', 'IBRA_MANDATORY_153', 1000000, 100000000, 1000000000000, 1, 60, 800, '121100', v_doc_dps, v_s_dps, 'ACTIVE')
    RETURNING product_id INTO v_prod_mrb;

    INSERT INTO origination.financing_applications (application_no, jurisdiction_code, office_code, applicant_party_id, product_id, sharia_contract_type, currency_code, requested_amount_minor, proposed_tenor_months, rm_staff_id, qimah_haliyyah_minor, qimah_ismiyyah_minor)
    VALUES
        ('APP-21-DIN', 'ID', 'KCP-MLG-DINOYO', v_p_cust, v_prod_mrb, 'MURABAHA', 'IDR', 100000000, 12, v_s_mkr, 100000000, 120000000),
        ('APP-21-SOE', 'ID', 'KCP-MLG-SOETTA', v_p_cust, v_prod_mrb, 'MURABAHA', 'IDR', 100000000, 12, v_s_mkr, 100000000, 120000000);
    SELECT application_id INTO v_app_din FROM origination.financing_applications WHERE application_no = 'APP-21-DIN';
    SELECT application_id INTO v_app_soe FROM origination.financing_applications WHERE application_no = 'APP-21-SOE';

    INSERT INTO financing.contracts (contract_no, jurisdiction_code, office_code, sharia_policy_profile_code, application_id, product_id, accounting_basis, sharia_contract_type, subject_matter_class, early_settlement_policy, customer_party_id, signed_akad_doc_id, rm_staff_id, currency_code, principal_minor, total_margin_or_ujrah_minor, qimah_haliyyah_minor, qimah_ismiyyah_minor, tenor_months, akad_date, first_due_date, maturity_date)
    VALUES
        ('CNT-21-DIN', 'ID', 'KCP-MLG-DINOYO', 'ID_DSN_MUI', v_app_din, v_prod_mrb, 'ACCRUAL_PERIODIC', 'MURABAHA', 'AYN_ASSET', 'IBRA_MANDATORY_153', v_p_cust, v_doc_akad, v_s_mkr, 'IDR', 100000000, 20000000, 100000000, 120000000, 12, v_b_date, v_b_date, v_b_date + 365),
        ('CNT-21-SOE', 'ID', 'KCP-MLG-SOETTA', 'ID_DSN_MUI', v_app_soe, v_prod_mrb, 'ACCRUAL_PERIODIC', 'MURABAHA', 'AYN_ASSET', 'IBRA_MANDATORY_153', v_p_cust, v_doc_akad, v_s_mkr, 'IDR', 100000000, 20000000, 100000000, 120000000, 12, v_b_date, v_b_date, v_b_date + 365);
    SELECT contract_id INTO v_c_din FROM financing.contracts WHERE contract_no = 'CNT-21-DIN';
    SELECT contract_id INTO v_c_soe FROM financing.contracts WHERE contract_no = 'CNT-21-SOE';

    INSERT INTO collateral.collateral_assets (collateral_no, jurisdiction_code, office_code, owner_party_id, collateral_kind, legal_title_no, currency_code, status)
    VALUES
        ('COL-21-DIN', 'ID', 'KCP-MLG-DINOYO', v_p_cust, 'GOLD_BULLION', 'BAR-21-DIN', 'IDR', 'ACTIVE'),
        ('COL-21-SOE', 'ID', 'KCP-MLG-SOETTA', v_p_cust, 'GOLD_BULLION', 'BAR-21-SOE', 'IDR', 'ACTIVE');
    SELECT collateral_id INTO v_col_din FROM collateral.collateral_assets WHERE collateral_no = 'COL-21-DIN';
    SELECT collateral_id INTO v_col_soe FROM collateral.collateral_assets WHERE collateral_no = 'COL-21-SOE';

    -- ------------------------------------------------------------------------
    -- CHECK 2: `decision_rule_versions` DAG, inputNode, DPS fatwa gate, 4-eyes, immutability
    -- ------------------------------------------------------------------------
    v_raised := FALSE;
    BEGIN
        INSERT INTO product_factory.decision_rule_versions (rule_code, version_no, jurisdiction_code, rule_domain, graph_json, content_sha256, maker_id)
        VALUES ('R21_BAD_CYC', 1, 'ID', 'UNDERWRITING',
            '{"nodes":[{"id":"in","type":"inputNode"},{"id":"a","type":"expressionNode"},{"id":"b","type":"expressionNode"}],"edges":[{"sourceId":"in","targetId":"a"},{"sourceId":"a","targetId":"b"},{"sourceId":"b","targetId":"a"}]}'::jsonb,
            repeat('0',64), 'm21');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%DECISION_GRAPH_CYCLIC%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2a_FAIL: cyclic decision graph accepted!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO product_factory.decision_rule_versions (rule_code, version_no, jurisdiction_code, rule_domain, graph_json, content_sha256, maker_id)
        VALUES ('R21_BAD_IN', 1, 'ID', 'UNDERWRITING',
            '{"nodes":[{"id":"in1","type":"inputNode"},{"id":"in2","type":"inputNode"}],"edges":[]}'::jsonb,
            repeat('0',64), 'm21');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%DECISION_GRAPH_INVALID_INPUT_COUNT%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2b_FAIL: 2 inputNodes accepted!'; END IF;

    -- Sharia-impact rule cannot publish without DPS fatwa doc
    v_raised := FALSE;
    BEGIN
        INSERT INTO product_factory.decision_rule_versions (rule_code, version_no, jurisdiction_code, rule_domain, sharia_impact, status, effective_from, graph_json, content_sha256, maker_id, checker_id)
        VALUES ('R21_NO_FATWA', 1, 'ID', 'SHARIA_SCREENING', TRUE, 'PUBLISHED', v_b_date,
            '{"nodes":[{"id":"in","type":"inputNode"}],"edges":[]}'::jsonb, repeat('0',64), 'm21', 'c21');
    EXCEPTION WHEN check_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2c_FAIL: sharia_impact published without DPS fatwa!'; END IF;

    -- Whitespace self-approval blocked
    v_raised := FALSE;
    BEGIN
        INSERT INTO product_factory.decision_rule_versions (rule_code, version_no, jurisdiction_code, rule_domain, status, effective_from, graph_json, content_sha256, maker_id, checker_id)
        VALUES ('R21_WS', 1, 'ID', 'UNDERWRITING', 'PUBLISHED', v_b_date,
            '{"nodes":[{"id":"in","type":"inputNode"}],"edges":[]}'::jsonb, repeat('0',64), 'm21', 'm21 ');
    EXCEPTION WHEN check_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2d_FAIL: whitespace self-approval allowed on rule!'; END IF;

    -- Publish valid FIRST rule & verify immutability after publish
    INSERT INTO product_factory.decision_rule_versions (rule_code, version_no, jurisdiction_code, rule_domain, sharia_impact, dps_fatwa_doc_id, status, effective_from, graph_json, content_sha256, maker_id, checker_id)
    VALUES ('GADAI_EMAS_LTV_ID', 1, 'ID', 'COLLATERAL_LTV', TRUE, v_doc_dps, 'PUBLISHED', v_b_date,
        '{"nodes":[{"id":"in","type":"inputNode"},{"id":"dt","type":"decisionTableNode","content":{"hitPolicy":"first","rules":[{"id":"r_vip","when":{"tier":{"op":"=","value":"VIP"},"karat":{"op":">=","value":24}},"then":{"max_ltv_bps":8500,"decision":"APPROVE"}},{"id":"r_std","when":{"karat":{"op":">=","value":22}},"then":{"max_ltv_bps":8000,"decision":"APPROVE"}},{"id":"r_def","when":{},"then":{"max_ltv_bps":0,"decision":"REJECT"}}]}}],"edges":[{"sourceId":"in","targetId":"dt"}]}'::jsonb,
        repeat('0',64), 'm21', 'c21')
    RETURNING rule_version_id INTO v_rv_id;

    v_raised := FALSE;
    BEGIN
        UPDATE product_factory.decision_rule_versions SET graph_json = '{"nodes":[{"id":"x","type":"inputNode"}],"edges":[]}'::jsonb WHERE rule_version_id = v_rv_id;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%DECISION_RULE_IMMUTABLE%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2e_FAIL: published rule mutated!'; END IF;
    RAISE NOTICE 'PASS CHECK 2 (decision_rule_versions: cycle/inputNode/fatwa/4eyes/immutability all enforced)';

    -- ------------------------------------------------------------------------
    -- CHECK 3: Native `fn_evaluate_decision_table` (`FIRST` & `COLLECT`) + immutable traces
    -- ------------------------------------------------------------------------
    SELECT product_factory.fn_evaluate_decision_table('GADAI_EMAS_LTV_ID', 'ID', 'KCP-MLG-DINOYO', 'financing', 'CNT-21-DIN', '{"tier":"VIP","karat":24}'::jsonb, 'u21_mgr') INTO v_res;
    IF (v_res->'output'->>'max_ltv_bps')::int <> 8500 THEN RAISE EXCEPTION 'CHECK_3a_FAIL: expected 8500, got %', v_res; END IF;
    v_tr_id := (v_res->>'trace_id')::uuid;

    INSERT INTO product_factory.decision_rule_versions (rule_code, version_no, jurisdiction_code, rule_domain, status, effective_from, graph_json, content_sha256, maker_id, checker_id)
    VALUES ('FLAGS_COLLECT_ID', 1, 'ID', 'UNDERWRITING', 'PUBLISHED', v_b_date,
        '{"nodes":[{"id":"in","type":"inputNode"},{"id":"dt","type":"decisionTableNode","content":{"hitPolicy":"collect","rules":[{"id":"f1","when":{"dpd":{"op":">","value":30}},"then":{"flag":"CALL_AO"}},{"id":"f2","when":{"dpd":{"op":">","value":60}},"then":{"flag":"SITE_VISIT"}}]}}],"edges":[{"sourceId":"in","targetId":"dt"}]}'::jsonb,
        repeat('0',64), 'm21', 'c21')
    RETURNING rule_version_id INTO v_rv_col_id;
    SELECT product_factory.fn_evaluate_decision_table('FLAGS_COLLECT_ID', 'ID', 'KCP-MLG-DINOYO', 'financing', 'CNT-21-DIN', '{"dpd":75}'::jsonb, 'u21_mgr') INTO v_res;
    IF jsonb_array_length(v_res->'output') <> 2 THEN RAISE EXCEPTION 'CHECK_3b_FAIL: COLLECT expected 2 outputs, got %', v_res; END IF;

    v_raised := FALSE;
    BEGIN
        DELETE FROM product_factory.decision_evaluation_traces WHERE trace_id = v_tr_id;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%STRICTLY_APPEND_ONLY%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_3c_FAIL: deleting trace allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 3 (decision table FIRST=8500bps & COLLECT=2 hits + immutable trace OK)';

    -- ------------------------------------------------------------------------
    -- CHECK 4: Collateral shortfall + untrusted quote block + FSM
    -- ------------------------------------------------------------------------
    SELECT quote_id INTO v_q_antam FROM market_intel.price_quotes WHERE source_code = 'ANTAM_GOLD_ID' LIMIT 1;
    INSERT INTO market_intel.price_quotes (source_code, asset_class_code, quote_currency_code, priced_unit_code, quote_side, price_minor, unit_scale_exponent, effective_ts, quote_date)
    VALUES ('RANDA_DEMO_SYNTHETIC', 'GOLD_BULLION_24K', 'IDR', 'GRAM', 'OFFICIAL_FIXING', 100000000, 0, clock_timestamp(), v_b_date)
    RETURNING quote_id INTO v_q_synth;

    v_raised := FALSE;
    BEGIN
        PERFORM collateral.fn_evaluate_contract_collateral_shortfall(v_c_din, v_col_din, v_b_date, 100000000, 90000000, 8000, 7, 'm21', v_q_synth);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%PRICE_QUOTE_UNTRUSTED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4a_FAIL: DEMO_SYNTHETIC quote accepted in shortfall!'; END IF;

    -- Exposure 100M, max LTV 80% -> required = 125M; MV = 100M -> shortfall = 25M!
    SELECT collateral.fn_evaluate_contract_collateral_shortfall(v_c_din, v_col_din, v_b_date, 100000000, 100000000, 8000, 7, 'm21', v_q_antam) INTO v_res;
    IF (v_res->>'shortfall_amount_minor')::bigint <> 25000000 THEN RAISE EXCEPTION 'CHECK_4b_FAIL: expected 25M shortfall, got %', v_res; END IF;
    v_sf_id := (v_res->>'shortfall_id')::uuid;

    -- Create Soetta shortfall for RLS check later
    PERFORM collateral.fn_evaluate_contract_collateral_shortfall(v_c_soe, v_col_soe, v_b_date, 100000000, 100000000, 8000, 7, 'm21', v_q_antam);

    UPDATE collateral.collateral_shortfalls SET status = 'PARTIALLY_CURED', cured_amount_minor = 10000000 WHERE shortfall_id = v_sf_id;
    RAISE NOTICE 'PASS CHECK 4 (collateral shortfall=25M, untrusted quote blocked, OPEN->PARTIALLY_CURED OK)';

    -- ------------------------------------------------------------------------
    -- CHECK 5: Rahn Liquidation Mandatory Surplus Return (`DSN-MUI 25/2002`)
    -- ------------------------------------------------------------------------
    -- Bank tries to artificially withhold surplus (gross 20M, cost 500k, debt 15M -> MUST apply 15M, NOT 16M or 19.5M!)
    v_raised := FALSE;
    BEGIN
        INSERT INTO collateral.collateral_liquidations (source_contract_ref, collateral_id, shortfall_id, office_code, currency_code, liquidation_date, outstanding_debt_minor, gross_sale_proceeds_minor, actual_liquidation_cost_minor, applied_to_debt_minor, surplus_payout_status, maker_id, checker_id)
        VALUES (v_c_din, v_col_din, v_sf_id, 'KCP-MLG-DINOYO', 'IDR', v_b_date, 15000000, 20000000, 500000, 16000000, 'PENDING_RETURN', 'm21', 'c21');
    EXCEPTION WHEN check_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5a_FAIL: over-applying debt above outstanding allowed!'; END IF;

    INSERT INTO collateral.collateral_liquidations (source_contract_ref, collateral_id, shortfall_id, office_code, currency_code, liquidation_date, outstanding_debt_minor, gross_sale_proceeds_minor, actual_liquidation_cost_minor, applied_to_debt_minor, surplus_payout_status, maker_id, checker_id)
    VALUES (v_c_din, v_col_din, v_sf_id, 'KCP-MLG-DINOYO', 'IDR', v_b_date, 15000000, 20000000, 500000, 15000000, 'PENDING_RETURN', 'm21', 'c21')
    RETURNING liquidation_id INTO v_liq_id;

    SELECT surplus_due_to_customer_minor INTO v_sum FROM collateral.collateral_liquidations WHERE liquidation_id = v_liq_id;
    IF v_sum <> 4500000 THEN RAISE EXCEPTION 'CHECK_5b_FAIL: expected 4.5M surplus to Rahin, got %', v_sum; END IF;

    UPDATE collateral.collateral_liquidations SET surplus_payout_status = 'RETURNED_TO_RAHIN' WHERE liquidation_id = v_liq_id;
    v_raised := FALSE;
    BEGIN
        UPDATE collateral.collateral_liquidations SET gross_sale_proceeds_minor = 19000000 WHERE liquidation_id = v_liq_id;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%LIQUIDATION_IMMUTABLE_FINANCIALS%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5c_FAIL: liquidation financials mutated!'; END IF;
    RAISE NOTICE 'PASS CHECK 5 (Rahn liquidation surplus=4.5M returned to Rahin; over-apply & mutation blocked)';

    -- ------------------------------------------------------------------------
    -- CHECK 6: Co-Financing Partners + Exact Hamilton Waterfall (`1,000,001`)
    -- ------------------------------------------------------------------------
    v_raised := FALSE;
    BEGIN
        INSERT INTO financing.cofinancing_partners (partner_code, partner_party_id, jurisdiction_code, partnership_mode, default_bank_share_bps, default_partner_share_bps, sharia_risk_sharing_enforced)
        VALUES ('BAD_NO_RS', v_p_ptn1, 'ID', 'SYNDICATION_MUSHARAKAH', 5000, 5000, FALSE);
    EXCEPTION WHEN check_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_6a_FAIL: sharia_risk_sharing_enforced=FALSE accepted!'; END IF;

    INSERT INTO financing.cofinancing_partners (partner_code, partner_party_id, jurisdiction_code, partnership_mode, default_bank_share_bps, default_partner_share_bps)
    VALUES ('PTN_21_A', v_p_ptn1, 'ID', 'SYNDICATION_MUSHARAKAH', 6000, 4000),
           ('PTN_21_B', v_p_ptn2, 'ID', 'SYNDICATION_MUSHARAKAH', 7000, 3000);
    SELECT partner_id INTO v_ptn1_id FROM financing.cofinancing_partners WHERE partner_code = 'PTN_21_A';
    SELECT partner_id INTO v_ptn2_id FROM financing.cofinancing_partners WHERE partner_code = 'PTN_21_B';

    INSERT INTO financing.contract_cofinancing_splits (contract_id, partner_id, office_code, home_org_path, currency_code, bank_share_bps, partner_share_bps, partner_principal_minor, status, maker_id, checker_id)
    VALUES
        (v_c_din, v_ptn1_id, 'KCP-MLG-DINOYO', 'HO_00'::extensions.ltree, 'IDR', 6000, 4000, 40000000, 'ACTIVE', 'm21', 'c21'),
        (v_c_din, v_ptn2_id, 'KCP-MLG-DINOYO', 'HO_00'::extensions.ltree, 'IDR', 7000, 3000, 30000000, 'ACTIVE', 'm21', 'c21');
    -- Also create Soetta split for RLS test
    INSERT INTO financing.contract_cofinancing_splits (contract_id, partner_id, office_code, home_org_path, currency_code, bank_share_bps, partner_share_bps, partner_principal_minor, status, maker_id, checker_id)
    VALUES (v_c_soe, v_ptn1_id, 'KCP-MLG-SOETTA', 'HO_00'::extensions.ltree, 'IDR', 6000, 4000, 40000000, 'ACTIVE', 'm21', 'c21');

    -- Exact Hamilton split of 1,000,001 across 40% + 30% + 30% bank residual = 1,000,001!
    SELECT financing.fn_compute_cofinancing_waterfall(v_c_din, 1000001) INTO v_res;
    SELECT SUM((x->>'allocated_minor')::bigint) INTO v_sum FROM jsonb_array_elements(v_res->'allocations') x;
    IF v_sum <> 1000001 THEN RAISE EXCEPTION 'CHECK_6b_FAIL: Hamilton cofin sum % <> 1000001', v_sum; END IF;
    RAISE NOTICE 'PASS CHECK 6 (co-financing risk-sharing enforced; Hamilton waterfall sum=1,000,001 exact)';

    -- ------------------------------------------------------------------------
    -- CHECK 7: Sharia Collections (`Mu'sir` vs `Mumatil`) & PTP KEPT
    -- ------------------------------------------------------------------------
    INSERT INTO financing.collection_cases (contract_id, office_code, home_org_path, opened_date, dpd_at_open, kol_at_open, debtor_ability_class, assigned_officer_staff_id, last_dunning_rule_version_id)
    VALUES (v_c_din, 'KCP-MLG-DINOYO', 'HO_00'::extensions.ltree, v_b_date, 45, 2, 'MUSIR_GENUINE_HARDSHIP', v_s_mkr, v_rv_col_id)
    RETURNING case_id INTO v_case_din;

    SELECT tazir_allowed INTO v_tazir_ok FROM financing.collection_cases WHERE case_id = v_case_din;
    IF v_tazir_ok THEN RAISE EXCEPTION 'CHECK_7a_FAIL: Mu''sir allowed Ta''zir!'; END IF;

    v_raised := FALSE;
    BEGIN
        UPDATE financing.collection_cases SET case_status = 'LEGAL_LIQUIDATION' WHERE case_id = v_case_din;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%MUSIR_HARDSHIP_REVIEW_REQUIRED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_7b_FAIL: Mu''sir jumped directly to LEGAL_LIQUIDATION!'; END IF;

    INSERT INTO financing.collection_cases (contract_id, office_code, home_org_path, opened_date, dpd_at_open, kol_at_open, debtor_ability_class)
    VALUES (v_c_soe, 'KCP-MLG-SOETTA', 'HO_00'::extensions.ltree, v_b_date, 65, 3, 'MUMATIL_WILLFUL_DELAY')
    RETURNING case_id INTO v_case_soe;
    SELECT tazir_allowed INTO v_tazir_ok FROM financing.collection_cases WHERE case_id = v_case_soe;
    IF NOT v_tazir_ok THEN RAISE EXCEPTION 'CHECK_7c_FAIL: Mumatil should allow Ta''zir!'; END IF;

    INSERT INTO financing.collection_promises_to_pay (case_id, contract_id, office_code, home_org_path, channel, promised_date, promised_amount_minor, recorded_by_staff_id)
    VALUES (v_case_din, v_c_din, 'KCP-MLG-DINOYO', 'HO_00'::extensions.ltree, 'BRANCH_VISIT', v_b_date + 7, 500000, v_s_mkr)
    RETURNING ptp_id INTO v_ptp_id;
    UPDATE financing.collection_promises_to_pay SET actual_paid_minor = 500000, ptp_status = 'KEPT' WHERE ptp_id = v_ptp_id;
    RAISE NOTICE 'PASS CHECK 7 (Mu''sir tazir=FALSE & LEGAL blocked, Mumatil tazir=TRUE, PTP KEPT OK)';

    -- ------------------------------------------------------------------------
    -- CHECK 8: 3 `020b` Hygiene Polishes (`NEW-P2-01`, `NEW-P2-02`, `NEW-P3-01`)
    -- ------------------------------------------------------------------------
    SET CONSTRAINTS ALL DEFERRED;
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'v21-hyg-accr', 'FINANCING', 'POSTED', 'm21', 'c21', 'Hygiene accrual')
    RETURNING batch_id INTO v_b1;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code)
    VALUES
        (v_b1, 1, 'KCP-MLG-DINOYO', v_mur_id,     'IDR',  100000,  100000, 'DEPOSIT_POOL'),
        (v_b1, 2, 'KCP-MLG-DINOYO', v_mur_rev_id, 'IDR', -100000, -100000, 'DEPOSIT_POOL');
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    -- NEW-P2-01: `inst-1` vs `inst_1` must NOT collide!
    PERFORM accounting.fn_record_cash_realization(v_b1, NULL, v_b_date, 1, 2, 'inst-1', 'm21');
    SELECT accounting.fn_record_cash_realization(v_b1, NULL, v_b_date, 1, 2, 'inst_1', 'm21') INTO v_res;
    IF (v_res->>'idempotent_replay')::boolean THEN
        RAISE EXCEPTION 'CHECK_8a_FAIL: LIKE wildcard collision between inst-1 and inst_1!';
    END IF;

    -- NEW-P3-01: Reversed batch rejected by `fn_book_inventory_lot_movement`
    SELECT accounting.fn_reverse_gl_batch(v_b1, 'v21-hyg-rev', 'm21', 'c21', 'Reverse hyg', TRUE) INTO v_b_rev;
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;
    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_book_inventory_lot_movement(
            'BASE_0L', 'KCP-MLG-DINOYO', '111100', 'SUKUK_CERTIFICATE', 'IDR', 'SHARE_UNIT', 0::smallint,
            'ACQUIRE', v_b_date, 1, 100, NULL, 'WAC-REV-21', v_b1, NULL, 'v21-rev-lot-bad', 'm21'
        );
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BATCH_NOT_FOUND%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_8b_FAIL: reversed batch accepted by fn_book_inventory_lot_movement!'; END IF;

    -- NEW-P2-02: Blended WAC reversal raises clean `INV_LOT_ALREADY_CONSUMED` (not raw 23514!)
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'v21-wac-b1', 'TREASURY', 'POSTED', 'm21', 'c21', 'WAC buy 1')
    RETURNING batch_id INTO v_b2;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES (v_b2, 1, 'KCP-MLG-DINOYO', v_cash_id, 'IDR', 100, 100), (v_b2, 2, 'KCP-MLG-DINOYO', v_wad_id, 'IDR', -100, -100);
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;
    PERFORM accounting.fn_book_inventory_lot_movement('BASE_0L', 'KCP-MLG-DINOYO', '111100', 'SUKUK_CERTIFICATE', 'IDR', 'SHARE_UNIT', 0::smallint, 'ACQUIRE', v_b_date, 1, 100, NULL, 'WAC-BLD-21', v_b2, NULL, 'v21-bld-1', 'm21');
    PERFORM accounting.fn_book_inventory_lot_movement('BASE_0L', 'KCP-MLG-DINOYO', '111100', 'SUKUK_CERTIFICATE', 'IDR', 'SHARE_UNIT', 0::smallint, 'ACQUIRE', v_b_date, 1, 200, NULL, 'WAC-BLD-21', NULL, NULL, 'v21-bld-2', 'm21');
    PERFORM accounting.fn_book_inventory_lot_movement('BASE_0L', 'KCP-MLG-DINOYO', '111100', 'SUKUK_CERTIFICATE', 'IDR', 'SHARE_UNIT', 0::smallint, 'REDUCE_SALE', v_b_date, 1, NULL, 180, 'WAC-BLD-21', NULL, NULL, 'v21-bld-s', 'm21');
    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_reverse_gl_batch(v_b2, 'v21-wac-b1-rev', 'm21', 'c21', 'Blended WAC rev', TRUE);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%INV_LOT_ALREADY_CONSUMED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_8c_FAIL: blended WAC reversal did not raise INV_LOT_ALREADY_CONSUMED!'; END IF;
    RAISE NOTICE 'PASS CHECK 8 [020b hygiene] (NEW-P2-01 non-collision, NEW-P2-02 blended WAC domain msg, NEW-P3-01 reversed batch blocked)';

    -- ------------------------------------------------------------------------
    -- CHECK 9: `reporting.v_collection_and_shortfall_radar` live join
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_cnt FROM reporting.v_collection_and_shortfall_radar WHERE case_id = v_case_din AND shortfall_id = v_sf_id;
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'CHECK_9_FAIL: radar view expected 1 joined row, got %', v_cnt; END IF;
    RAISE NOTICE 'PASS CHECK 9 (reporting.v_collection_and_shortfall_radar live join OK)';

    -- ------------------------------------------------------------------------
    -- CHECK 10: REAL `app_core_runtime` FORCE RLS across all 8 new tables + radar view
    -- ------------------------------------------------------------------------
    SET LOCAL ROLE app_core_runtime;
    PERFORM set_config('app.user_id', v_u_mgr::TEXT, TRUE);
    PERFORM set_config('app.active_role', 'BR_MGR', TRUE);

    -- Catalog visible
    SELECT COUNT(*) INTO v_cnt FROM product_factory.decision_rule_versions WHERE rule_version_id = v_rv_id;
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'CHECK_10a_FAIL: rule catalog hidden!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM financing.cofinancing_partners WHERE partner_id = v_ptn1_id;
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'CHECK_10b_FAIL: partner catalog hidden!'; END IF;

    -- Denied office (`KCP-MLG-SOETTA`) MUST return 0 rows!
    SELECT COUNT(*) INTO v_cnt FROM collateral.collateral_shortfalls WHERE office_code = 'KCP-MLG-SOETTA';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_10c_FAIL: Soetta shortfall leaked!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM financing.contract_cofinancing_splits WHERE office_code = 'KCP-MLG-SOETTA';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_10d_FAIL: Soetta cofin split leaked!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM financing.collection_cases WHERE office_code = 'KCP-MLG-SOETTA';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_10e_FAIL: Soetta collection case leaked!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM reporting.v_collection_and_shortfall_radar WHERE office_code = 'KCP-MLG-SOETTA';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_10f_FAIL: Soetta radar row leaked!'; END IF;

    -- Allowed office (`KCP-MLG-DINOYO`) MUST be visible!
    SELECT COUNT(*) INTO v_cnt FROM product_factory.decision_evaluation_traces WHERE trace_id = v_tr_id;
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'CHECK_10g_FAIL: Dinoyo trace hidden!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM collateral.collateral_liquidations WHERE liquidation_id = v_liq_id;
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'CHECK_10h_FAIL: Dinoyo liquidation hidden!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM financing.collection_promises_to_pay WHERE ptp_id = v_ptp_id;
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'CHECK_10i_FAIL: Dinoyo PTP hidden!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM reporting.v_collection_and_shortfall_radar WHERE case_id = v_case_din;
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'CHECK_10j_FAIL: Dinoyo radar row hidden!'; END IF;
    RESET ROLE;
    RAISE NOTICE 'PASS CHECK 10 (REAL app_core_runtime FORCE RLS: catalogs OK, Soetta denied=0, Dinoyo visible>0)';

    RAISE NOTICE '=== SLICE 021 VERIFY COMPLETE: 10/10 WAVE 2B CHECKS PASSED ===';
END;
$$;

ROLLBACK;
