-- ============================================================================
-- VERIFICATION SUITE 010: `product_factory` (+15 = 23) + `collateral` (4)
--                         + `origination` (7) + `trade_asset` (4) + `008/009` Patches
--   Proves ALL 10 adversarial & positive invariants live on PostgreSQL 17.12!
-- Safe to run repeatedly: rolls back ALL synthetic rows via CLEAN_ROLLBACK_OK!
-- ============================================================================

DO $$
DECLARE
    v_bad_fks      INT;
    v_sch_cnt      INT;
    v_pf_rls       INT;
    v_col_rls      INT;
    v_ori_rls      INT;
    v_ta_rls       INT;
    v_s_maker      UUID;
    v_s_checker    UUID;
    v_s_dps        UUID;
    v_s_mgr        UUID;
    v_s_dinoyo     UUID;
    v_s_soetta     UUID;
    v_u_maker      UUID;
    v_u_checker    UUID;
    v_u_dps        UUID;
    v_u_mgr        UUID;
    v_u_dinoyo     UUID;
    v_doc_dps      UUID;
    v_doc_inv      UUID;
    v_doc_qabdh    UUID;
    v_doc_lpa      UUID;
    v_p_cust       UUID;
    v_p_sup_ok     UUID;
    v_p_sup_unv    UUID;
    v_p_kjpp       UUID;
    v_tpl_id       UUID;
    v_prod_mrb     UUID;
    v_prod_slm     UUID;
    v_bkt_ret      UUID;
    v_bkt_mic      UUID;
    v_rng_1        UUID;
    v_rng_2        UUID;
    v_rng_m1       UUID;
    v_chan_area    UUID;
    v_app_din      UUID;
    v_app_soe      UUID;
    v_app_sup      UUID;
    v_app_slm      UUID;
    v_wad_id       UUID;
    v_po_id        UUID;
    v_lot_id       UUID;
    v_wak_id       UUID;
    v_col_id       UUID;
    v_prod_wad     UUID;
    v_acct_hamish  UUID;
    v_cnt          INT;
    v_blocked      BOOLEAN;
BEGIN
    -- ------------------------------------------------------------------------
    -- CHECK 1: Strict 17-Schema DAG + FORCE RLS Parity (pf=23, col=4, ori=7, ta=4)
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_sch_cnt
    FROM pg_namespace
    WHERE nspname IN (
        'ref_data','party','accounting','doc_registry','security_iam','platform_ops',
        'product_factory','collateral','trade_asset','origination',
        'funding','financing','bullion','social_finance','cash_payment','treasury','reporting'
    );
    IF v_sch_cnt <> 17 THEN
        RAISE EXCEPTION 'CHECK_1_FAIL: expected 17 schemas, got %', v_sch_cnt;
    END IF;

    SELECT COUNT(*) INTO v_bad_fks
    FROM pg_constraint c
    JOIN pg_class src    ON src.oid = c.conrelid
    JOIN pg_namespace sn ON sn.oid = src.relnamespace
    JOIN pg_class tgt    ON tgt.oid = c.confrelid
    JOIN pg_namespace tn ON tn.oid = tgt.relnamespace
    WHERE c.contype = 'f'
      AND (
          (sn.nspname = 'product_factory' AND tn.nspname NOT IN ('product_factory','ref_data','security_iam','platform_ops','doc_registry'))
          OR (sn.nspname = 'collateral'   AND tn.nspname NOT IN ('collateral','ref_data','security_iam','platform_ops','doc_registry','party','product_factory'))
          OR (sn.nspname = 'origination'  AND tn.nspname NOT IN ('origination','ref_data','security_iam','platform_ops','doc_registry','party','product_factory','collateral'))
          OR (sn.nspname = 'trade_asset'  AND tn.nspname NOT IN ('trade_asset','ref_data','accounting','security_iam','platform_ops','doc_registry','party','product_factory','collateral','origination'))
          OR (sn.nspname = 'funding'      AND tn.nspname NOT IN ('funding','ref_data','security_iam','platform_ops','doc_registry','party','product_factory','collateral','origination'))
      );
    IF v_bad_fks <> 0 THEN
        RAISE EXCEPTION 'CHECK_1_FAIL: found % DAG-violating FK(s)!', v_bad_fks;
    END IF;

    SELECT COUNT(*) INTO v_pf_rls  FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='product_factory' AND c.relkind='r' AND c.relrowsecurity AND c.relforcerowsecurity;
    SELECT COUNT(*) INTO v_col_rls FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='collateral'      AND c.relkind='r' AND c.relrowsecurity AND c.relforcerowsecurity;
    SELECT COUNT(*) INTO v_ori_rls FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='origination'     AND c.relkind='r' AND c.relrowsecurity AND c.relforcerowsecurity;
    SELECT COUNT(*) INTO v_ta_rls  FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='trade_asset'     AND c.relkind='r' AND c.relrowsecurity AND c.relforcerowsecurity;
    IF v_pf_rls < 23 OR v_col_rls <> 4 OR v_ori_rls < 7 OR v_ta_rls < 4 THEN
        RAISE EXCEPTION 'CHECK_1_FAIL: FORCE RLS mismatch pf=% col=% ori=% ta=%', v_pf_rls, v_col_rls, v_ori_rls, v_ta_rls;
    END IF;
    RAISE NOTICE 'PASS CHECK 1 (17-Schema DAG: 0 illegal FKs; FORCE RLS pf>=23/23 (%), col=4/4, ori>=7/7 (%), ta>=4/4 (%))', v_pf_rls, v_ori_rls, v_ta_rls;

    -- Seed synthetic actors, docs & parties
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-F10-MKR', 'Maker 10', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_maker;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-F10-CHK', 'Checker 10', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_checker;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-F10-DPS', 'DPS Member 10', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_dps;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-F10-MGR', 'KC Manager 10', 'ID', 'KC-MLG-SUPRAPTO', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_mgr;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-F10-DIN', 'Dinoyo RM 10', 'ID', 'KCP-MLG-DINOYO', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_dinoyo;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status)
    VALUES ('NIP-F10-SOE', 'Soetta RM 10', 'ID', 'KCP-MLG-SOETTA', 'ACTIVE') RETURNING staff_id INTO v_s_soetta;

    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_maker,   'u_f10_mkr') RETURNING user_id INTO v_u_maker;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_checker, 'u_f10_chk') RETURNING user_id INTO v_u_checker;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_dps,     'u_f10_dps') RETURNING user_id INTO v_u_dps;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_mgr,     'u_f10_mgr') RETURNING user_id INTO v_u_mgr;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_dinoyo,  'u_f10_din') RETURNING user_id INTO v_u_dinoyo;

    INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
    VALUES
        (v_u_dps,    v_s_dps,    'DPS_SC_MEM', 'HO-00',           'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker),
        (v_u_mgr,    v_s_mgr,    'BR_MGR',     'KC-MLG-SUPRAPTO', 'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker),
        (v_u_dinoyo, v_s_dinoyo, 'BR_RET_RM',  'KCP-MLG-DINOYO',  'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker);

    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES
        ('ID', 'HO-00', 'ID_FATWA_25Y', 'product_factory', 'mrb-01', 'DPS_OPINI', 'bss-worm', 's3://bss/dps10.pdf', 'v1', 'application/pdf', 1024, repeat('a', 64), DATE '2051-12-27', v_u_maker) RETURNING document_id INTO v_doc_dps;
    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES
        ('ID', 'KCP-MLG-DINOYO', 'ID_AKAD_10Y', 'trade_asset', 'inv-10', 'INVOICE', 'bss-worm', 's3://bss/inv10.pdf', 'v1', 'application/pdf', 2048, repeat('b', 64), DATE '2036-12-27', v_u_maker) RETURNING document_id INTO v_doc_inv;
    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES
        ('ID', 'KCP-MLG-DINOYO', 'ID_AKAD_10Y', 'trade_asset', 'qbd-10', 'QABDH_BAST', 'bss-worm', 's3://bss/qbd10.pdf', 'v1', 'application/pdf', 2048, repeat('c', 64), DATE '2036-12-27', v_u_maker) RETURNING document_id INTO v_doc_qabdh;
    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES
        ('ID', 'KCP-MLG-DINOYO', 'ID_AKAD_10Y', 'collateral', 'lpa-10', 'LPA_APPRAISAL', 'bss-worm', 's3://bss/lpa10.pdf', 'v1', 'application/pdf', 4096, repeat('d', 64), DATE '2036-12-27', v_u_maker) RETURNING document_id INTO v_doc_lpa;

    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, party_roles, legal_name, display_name, kyc_status, solvency_status, activated_on)
    VALUES
        ('CIF-F10-CUST', 'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', ARRAY['CUSTOMER'], 'Ahmad Test 10', 'Ahmad', 'ACTIVE', 'SOLVENT', DATE '2026-12-01') RETURNING party_id INTO v_p_cust;
    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, party_roles, legal_name, display_name, kyc_status, solvency_status, activated_on)
    VALUES
        ('CIF-F10-SUP1', 'ID', 'KC-MLG-SUPRAPTO', 'CORPORATE', ARRAY['SUPPLIER','CHANNEL_PARTNER'], 'PT Dealer Verified 10', 'Dealer OK', 'ACTIVE', 'SOLVENT', DATE '2026-12-01') RETURNING party_id INTO v_p_sup_ok;
    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, party_roles, legal_name, display_name, kyc_status, solvency_status, activated_on)
    VALUES
        ('CIF-F10-SUP2', 'ID', 'KC-MLG-SUPRAPTO', 'CORPORATE', ARRAY['SUPPLIER'], 'PT Dealer Unverified 10', 'Dealer NO', 'ACTIVE', 'SOLVENT', DATE '2026-12-01') RETURNING party_id INTO v_p_sup_unv;
    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, party_roles, legal_name, display_name, kyc_status, solvency_status, activated_on)
    VALUES
        ('CIF-F10-KJPP', 'ID', 'HO-00', 'CORPORATE', ARRAY['APPRAISER_KJPP','VENDOR'], 'KJPP Independent 10', 'KJPP', 'ACTIVE', 'SOLVENT', DATE '2026-12-01') RETURNING party_id INTO v_p_kjpp;

    INSERT INTO party.party_corporate_profiles (party_id, legal_form, incorporation_no, supplier_verification_status, supplier_verified_by_uid, supplier_verified_at)
    VALUES
        (v_p_sup_ok,  'PT', 'NIB-OK-10',  'VERIFIED',   v_u_checker, now()),
        (v_p_sup_unv, 'PT', 'NIB-UNV-10', 'UNVERIFIED', NULL,        NULL);

    -- ------------------------------------------------------------------------
    -- CHECK 3: UU 24/2009 Pasal 31 Indonesian Language Law Template Guard
    -- ------------------------------------------------------------------------
    v_blocked := FALSE;
    BEGIN
        INSERT INTO product_factory.contract_templates (template_code, template_version, jurisdiction_code, template_category, governing_language, prevailing_language_clause_present)
        VALUES ('TPL-ID-BAD', 1, 'ID', 'AKAD_CONTRACT', 'en', FALSE);
    EXCEPTION WHEN check_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_3_FAIL: non-Indonesian ID template was allowed!'; END IF;

    INSERT INTO product_factory.contract_templates (template_code, template_version, jurisdiction_code, template_category, sharia_contract_type, subject_matter_class, governing_language, prevailing_language_clause_present, dps_approval_doc_id, dps_approved_by_staff_id, is_active)
    VALUES ('TPL-ID-MRB', 1, 'ID', 'AKAD_CONTRACT', 'MURABAHA', 'AYN_ASSET', 'id', TRUE, v_doc_dps, v_s_dps, TRUE)
    RETURNING template_id INTO v_tpl_id;
    RAISE NOTICE 'PASS CHECK 3 (UU 24/2009 Pasal 31 blocked non-ID template; active DPS template succeeded)';

    -- ------------------------------------------------------------------------
    -- CHECK 2: Real DPS_SC_MEM Role Gate + Floating Murabaha / Salam / Qardh / GOLD_G Blocks
    -- ------------------------------------------------------------------------
    v_blocked := FALSE;
    BEGIN
        INSERT INTO product_factory.financing_products (product_code, short_name, display_name, jurisdiction_code, currency_code, sharia_contract_type, subject_matter_class, precondition_mode, accounting_basis, pricing_method, early_settlement_policy, min_principal_minor, default_principal_minor, max_principal_minor, min_tenor_months, max_tenor_months, control_gl_code, dps_approval_doc_id, dps_approved_by_staff_id, status)
        VALUES ('MRB-FAKE-DPS', 'MRBFK', 'Fake DPS', 'ID', 'IDR', 'MURABAHA', 'AYN_ASSET', 'DIRECT_PO_QABDH_FIRST', 'ACCRUAL_PERIODIC', 'FIXED_SALE_MARGIN', 'IBRA_DISCRETIONARY', 100000, 1000000, 10000000, 1, 60, '121100', v_doc_dps, v_s_mgr, 'ACTIVE');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%DPS_ROLE_REQUIRED%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_2_FAIL: BR_MGR was allowed to approve ACTIVE product!'; END IF;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO product_factory.financing_products (product_code, short_name, display_name, jurisdiction_code, currency_code, sharia_contract_type, subject_matter_class, precondition_mode, accounting_basis, pricing_method, early_settlement_policy, allow_floating_benchmark, min_principal_minor, default_principal_minor, max_principal_minor, min_tenor_months, max_tenor_months, control_gl_code)
        VALUES ('MRB-FLT', 'MRBFLT', 'Floating MRB', 'ID', 'IDR', 'MURABAHA', 'AYN_ASSET', 'DIRECT_PO_QABDH_FIRST', 'ACCRUAL_PERIODIC', 'FIXED_SALE_MARGIN', 'IBRA_DISCRETIONARY', TRUE, 100000, 1000000, 10000000, 1, 60, '121100');
    EXCEPTION WHEN check_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_2_FAIL: floating MURABAHA was allowed!'; END IF;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO product_factory.financing_products (product_code, short_name, display_name, jurisdiction_code, currency_code, sharia_contract_type, subject_matter_class, precondition_mode, accounting_basis, pricing_method, early_settlement_policy, min_principal_minor, default_principal_minor, max_principal_minor, min_tenor_months, max_tenor_months, control_gl_code)
        VALUES ('SLM-BAD', 'SLMBAD', 'Salam Qabdh', 'ID', 'IDR', 'SALAM', 'AYN_ASSET', 'DIRECT_PO_QABDH_FIRST', 'ACCRUAL_PERIODIC', 'FIXED_SALE_MARGIN', 'PAR_SETTLEMENT', 100000, 1000000, 10000000, 1, 12, '127100');
    EXCEPTION WHEN check_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_2_FAIL: SALAM with DIRECT_PO_QABDH_FIRST was allowed!'; END IF;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO product_factory.financing_products (product_code, short_name, display_name, jurisdiction_code, currency_code, sharia_contract_type, subject_matter_class, precondition_mode, accounting_basis, pricing_method, early_settlement_policy, min_principal_minor, default_principal_minor, max_principal_minor, min_tenor_months, max_tenor_months, default_margin_or_ujrah_bps, control_gl_code)
        VALUES ('QRD-RIBA', 'QRDRIB', 'Riba Qardh', 'ID', 'IDR', 'QARDH', 'DHIMMAH_OBLIGATION', 'PRINCIPAL_ONLY_ZERO_MARKUP', 'CASH_BASED', 'ZERO_RETURN_QARDH', 'PAR_SETTLEMENT', 100000, 1000000, 10000000, 1, 12, 500, '124100');
    EXCEPTION WHEN check_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_2_FAIL: QARDH with non-zero margin was allowed!'; END IF;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO product_factory.financing_products (product_code, short_name, display_name, jurisdiction_code, currency_code, sharia_contract_type, subject_matter_class, precondition_mode, accounting_basis, pricing_method, early_settlement_policy, min_principal_minor, default_principal_minor, max_principal_minor, min_tenor_months, max_tenor_months, control_gl_code)
        VALUES ('MRB-GOLD', 'MRBGOLD', 'Gold Murabaha', 'ID', 'GOLD_G', 'MURABAHA', 'AYN_ASSET', 'DIRECT_PO_QABDH_FIRST', 'ACCRUAL_PERIODIC', 'FIXED_SALE_MARGIN', 'IBRA_DISCRETIONARY', 100, 1000, 10000, 1, 12, '142200');
    EXCEPTION WHEN check_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_2_FAIL: GOLD_G MURABAHA was allowed!'; END IF;

    INSERT INTO product_factory.financing_products (product_code, short_name, display_name, jurisdiction_code, currency_code, sharia_contract_type, subject_matter_class, precondition_mode, accounting_basis, pricing_method, early_settlement_policy, wakalah_max_days, min_principal_minor, default_principal_minor, max_principal_minor, min_tenor_months, max_tenor_months, default_margin_or_ujrah_bps, default_template_id, control_gl_code, dps_approval_doc_id, dps_approved_by_staff_id, status)
    VALUES ('MRB-TEST-10', 'MRBT10', 'Murabaha Test 10', 'ID', 'IDR', 'MURABAHA', 'AYN_ASSET', 'DIRECT_PO_QABDH_FIRST', 'ACCRUAL_PERIODIC', 'FIXED_SALE_MARGIN', 'IBRA_DISCRETIONARY', 15, 10000000, 10000000000, 500000000000, 1, 120, 800, v_tpl_id, '121100', v_doc_dps, v_s_dps, 'ACTIVE')
    RETURNING product_id INTO v_prod_mrb;

    INSERT INTO product_factory.financing_products (product_code, short_name, display_name, jurisdiction_code, currency_code, sharia_contract_type, subject_matter_class, precondition_mode, accounting_basis, pricing_method, early_settlement_policy, min_principal_minor, default_principal_minor, max_principal_minor, min_tenor_months, max_tenor_months, default_margin_or_ujrah_bps, control_gl_code, dps_approval_doc_id, dps_approved_by_staff_id, status)
    VALUES ('SLM-TEST-10', 'SLMT10', 'Salam Test 10', 'ID', 'IDR', 'SALAM', 'AYN_ASSET', 'UPFRONT_RASUL_MAL_NO_PRIOR_ASSET', 'ACCRUAL_PERIODIC', 'FIXED_SALE_MARGIN', 'PAR_SETTLEMENT', 10000000, 1000000000, 100000000000, 1, 12, 0, '127100', v_doc_dps, v_s_dps, 'ACTIVE')
    RETURNING product_id INTO v_prod_slm;
    RAISE NOTICE 'PASS CHECK 2 (Fake DPS, floating MRB, Salam Qabdh, riba Qardh, and GOLD_G MRB all blocked!)';

    -- ------------------------------------------------------------------------
    -- CHECK 4: Per-Bucket INT4RANGE + GiST Exclusion vs Multi-Bucket Coexistence
    -- ------------------------------------------------------------------------
    INSERT INTO product_factory.delinquency_buckets (jurisdiction_code, bucket_code, bucket_name, grace_days)
    VALUES ('ID', 'BKT_RET_10', 'Retail Monthly', 3) RETURNING bucket_id INTO v_bkt_ret;
    INSERT INTO product_factory.delinquency_buckets (jurisdiction_code, bucket_code, bucket_name, grace_days)
    VALUES ('ID', 'BKT_MIC_10', 'Micro Weekly', 0) RETURNING bucket_id INTO v_bkt_mic;
    INSERT INTO product_factory.delinquency_ranges (jurisdiction_code, range_code, classification_name, kol_code, min_age_days, max_age_days)
    VALUES ('ID', 'RNG_1_30', 'DPK Early', 'KOL_2', 1, 30) RETURNING range_id INTO v_rng_1;
    INSERT INTO product_factory.delinquency_ranges (jurisdiction_code, range_code, classification_name, kol_code, min_age_days, max_age_days)
    VALUES ('ID', 'RNG_30_60', 'DPK Mid', 'KOL_2', 30, 60) RETURNING range_id INTO v_rng_2;
    INSERT INTO product_factory.delinquency_ranges (jurisdiction_code, range_code, classification_name, kol_code, min_age_days, max_age_days)
    VALUES ('ID', 'RNG_1_7', 'Micro Early', 'KOL_2', 1, 7) RETURNING range_id INTO v_rng_m1;

    INSERT INTO product_factory.delinquency_bucket_ranges (bucket_id, range_id, dpd_range)
    VALUES (v_bkt_ret, v_rng_1, int4range(1, 30, '[]'));
    INSERT INTO product_factory.delinquency_bucket_ranges (bucket_id, range_id, dpd_range)
    VALUES (v_bkt_mic, v_rng_m1, int4range(1, 7, '[]')); -- Coexists in same ID jurisdiction!

    v_blocked := FALSE;
    BEGIN
        INSERT INTO product_factory.delinquency_bucket_ranges (bucket_id, range_id, dpd_range)
        VALUES (v_bkt_ret, v_rng_2, int4range(30, 60, '[]'));
    EXCEPTION WHEN exclusion_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_4_FAIL: overlapping DPD range in same bucket was allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 4 (GiST blocked overlap on day 30 in same bucket; allowed Retail & Micro coexistence in ID!)';

    -- Seed multi-branch channel & applications
    INSERT INTO origination.origination_channels (channel_code, party_id, jurisdiction_code, coverage_office_code, channel_type)
    VALUES ('CH-MLG-10', v_p_sup_ok, 'ID', 'AREA-MLG', 'AUTO_DEALER') RETURNING channel_id INTO v_chan_area;

    INSERT INTO origination.financing_applications (application_no, jurisdiction_code, office_code, applicant_party_id, product_id, sharia_contract_type, currency_code, requested_amount_minor, proposed_tenor_months, rm_staff_id)
    VALUES ('APP-DIN-10', 'ID', 'KCP-MLG-DINOYO', v_p_cust, v_prod_mrb, 'MURABAHA', 'IDR', 10000000000, 36, v_s_dinoyo) RETURNING application_id INTO v_app_din;
    INSERT INTO origination.financing_applications (application_no, jurisdiction_code, office_code, applicant_party_id, product_id, sharia_contract_type, currency_code, requested_amount_minor, proposed_tenor_months, rm_staff_id)
    VALUES ('APP-SOE-10', 'ID', 'KCP-MLG-SOETTA', v_p_cust, v_prod_mrb, 'MURABAHA', 'IDR', 10000000000, 36, v_s_soetta) RETURNING application_id INTO v_app_soe;
    INSERT INTO origination.financing_applications (application_no, jurisdiction_code, office_code, applicant_party_id, product_id, sharia_contract_type, currency_code, requested_amount_minor, proposed_tenor_months, rm_staff_id)
    VALUES ('APP-SUP-10', 'ID', 'KC-MLG-SUPRAPTO', v_p_cust, v_prod_mrb, 'MURABAHA', 'IDR', 10000000000, 36, v_s_mgr) RETURNING application_id INTO v_app_sup;
    INSERT INTO origination.financing_applications (application_no, jurisdiction_code, office_code, applicant_party_id, product_id, sharia_contract_type, currency_code, requested_amount_minor, proposed_tenor_months, rm_staff_id)
    VALUES ('APP-SLM-10', 'ID', 'KCP-MLG-DINOYO', v_p_cust, v_prod_slm, 'SALAM', 'IDR', 5000000000, 6, v_s_dinoyo) RETURNING application_id INTO v_app_slm;

    -- ------------------------------------------------------------------------
    -- CHECK 5 & CHECK 6: Counter-Values Nafi al-Jahalah, Freeze, Wa'd Ban & Hamish Hold
    -- ------------------------------------------------------------------------
    v_blocked := FALSE;
    BEGIN
        INSERT INTO origination.application_counter_values (application_id, subject_matter_class, madhhab_rule_set, required_precondition_mode, currency_code, disclosed_cost_minor, margin_or_ujrah_minor, total_price_minor, object_description)
        VALUES (v_app_din, 'AYN_ASSET', 'ID_DSN_MUI_SHAFII', 'DIRECT_PO_QABDH_FIRST', 'IDR', 10000000000, 2000000000, 15000000000, 'Toyota Avanza 1.5 G');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%MURABAHA_COST_DISCLOSURE_VIOLATION%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_5_FAIL: mismatched Murabaha cost+margin was allowed!'; END IF;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO origination.application_counter_values (application_id, subject_matter_class, madhhab_rule_set, required_precondition_mode, currency_code, object_description)
        VALUES (v_app_slm, 'AYN_ASSET', 'ID_DSN_MUI_SHAFII', 'UPFRONT_RASUL_MAL_NO_PRIOR_ASSET', 'IDR', 'Beras Premium Malang');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SALAM_JAHALAH_VIOLATION%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_5_FAIL: incomplete Salam counter-value was allowed!'; END IF;

    INSERT INTO origination.application_counter_values (application_id, subject_matter_class, madhhab_rule_set, required_precondition_mode, currency_code, disclosed_cost_minor, margin_or_ujrah_minor, total_price_minor, object_description)
    VALUES (v_app_din, 'AYN_ASSET', 'ID_DSN_MUI_SHAFII', 'DIRECT_PO_QABDH_FIRST', 'IDR', 10000000000, 2000000000, 12000000000, 'Toyota Avanza 1.5 G AT');

    -- Bilateral binding Muwa'adah MUST FAIL
    v_blocked := FALSE;
    BEGIN
        INSERT INTO origination.contract_promises_wad (application_id, promise_structure, promise_kind, bindingness_mode, madhhab_basis, promisor_party_id, promisee_party_id, currency_code, promised_price_minor, valid_until_date)
        VALUES (v_app_din, 'BILATERAL_MUWAADAH', 'WAD_PURCHASE_MPO', 'BINDING_BOTH_PARTIES', 'ID_DSN_MUI_SHAFII', v_p_cust, v_p_sup_ok, 'IDR', 12000000000, DATE '2027-01-31');
    EXCEPTION WHEN check_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_6_FAIL: bilateral binding Muwaadah was allowed!'; END IF;

    -- On-balance Wa'd MUST FAIL
    v_blocked := FALSE;
    BEGIN
        INSERT INTO origination.contract_promises_wad (application_id, promise_structure, promise_kind, bindingness_mode, madhhab_basis, promisor_party_id, promisee_party_id, currency_code, promised_price_minor, accounting_effect, valid_until_date)
        VALUES (v_app_din, 'UNILATERAL_WAD', 'WAD_PURCHASE_MPO', 'MULZIM_UNILATERAL', 'ID_DSN_MUI_SHAFII', v_p_cust, v_p_sup_ok, 'IDR', 12000000000, 'ON_BALANCE', DATE '2027-01-31');
    EXCEPTION WHEN check_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_6_FAIL: ON_BALANCE Wa''d was allowed!'; END IF;

    INSERT INTO origination.contract_promises_wad (application_id, promise_structure, promise_kind, bindingness_mode, madhhab_basis, promisor_party_id, promisee_party_id, currency_code, promised_price_minor, hamish_jiddiyyah_minor, valid_until_date, status)
    VALUES (v_app_din, 'UNILATERAL_WAD', 'WAD_PURCHASE_MPO', 'MULZIM_UNILATERAL', 'ID_DSN_MUI_SHAFII', v_p_cust, v_p_sup_ok, 'IDR', 12000000000, 500000000, DATE '2027-01-31', 'ISSUED')
    RETURNING wad_id INTO v_wad_id;

    -- Mutating counter-values after ISSUED Wa'd MUST FAIL
    v_blocked := FALSE;
    BEGIN
        UPDATE origination.application_counter_values SET total_price_minor = 13000000000 WHERE application_id = v_app_din;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%COUNTER_VALUES_FROZEN%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_5_FAIL: counter-values mutated after ISSUED Wa''d!'; END IF;

    -- Mutating issued Wa'd price MUST FAIL
    v_blocked := FALSE;
    BEGIN
        UPDATE origination.contract_promises_wad SET promised_price_minor = 13000000000 WHERE wad_id = v_wad_id;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%WAD_TERMS_IMMUTABLE%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_6_FAIL: issued Wa''d price mutated!'; END IF;

    -- Downward T4->T3 Hamish Jiddiyyah hold link works cleanly!
    INSERT INTO product_factory.deposit_products (product_code, short_name, display_name, jurisdiction_code, currency_code, deposit_category, akad_type, control_gl_code, dps_approval_doc_id, dps_approved_by_staff_id, status)
    VALUES ('WAD-F10', 'WADF10', 'Wadiah F10', 'ID', 'IDR', 'DEMAND_SAVINGS', 'WADIAH_YAD_DHAMANAH', '211100', v_doc_dps, v_s_dps, 'ACTIVE')
    RETURNING product_id INTO v_prod_wad;
    INSERT INTO funding.deposit_accounts (account_no, party_id, product_id, office_code, currency_code, status, activated_on, ledger_balance_minor)
    VALUES ('7001000001', v_p_cust, v_prod_wad, 'KCP-MLG-SOETTA', 'IDR', 'ACTIVE', DATE '2026-12-20', 1000000000)
    RETURNING account_id INTO v_acct_hamish;
    INSERT INTO funding.account_holds (account_id, hold_reason, original_amount_minor, placed_by_staff_id, linked_wad_id)
    VALUES (v_acct_hamish, 'HAMISH_JIDDIYYAH', 500000000, v_s_dinoyo, v_wad_id);
    RAISE NOTICE 'PASS CHECK 5 & 6 (Counter-values Nafi al-Jahalah, freeze, Wa''d ban, & T4->T3 HAMISH_JIDDIYYAH hold!)';

    -- ------------------------------------------------------------------------
    -- CHECK 7 & CHECK 8: Bai' al-'Inah Firewall, Supplier Gate & OJK 15-Day Wakalah SLA
    -- ------------------------------------------------------------------------
    v_blocked := FALSE;
    BEGIN
        INSERT INTO trade_asset.purchase_orders (po_no, jurisdiction_code, office_code, supplier_party_id, application_id, item_sku, item_description, ordered_qty_minor, unit_cost_minor, total_cost_minor, currency_code, created_by_staff_id)
        VALUES ('PO-INAH-10', 'ID', 'KCP-MLG-DINOYO', v_p_cust, v_app_din, 'CAR-1', 'Avanza', 1000, 10000000000, 10000000000, 'IDR', v_s_dinoyo);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%INVALID_SUPPLIER%' OR SQLERRM LIKE '%SHARIA_BAI_AL_INAH_FORBIDDEN%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_7_FAIL: applicant-as-supplier PO was allowed!'; END IF;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO trade_asset.purchase_orders (po_no, jurisdiction_code, office_code, supplier_party_id, application_id, item_sku, item_description, ordered_qty_minor, unit_cost_minor, total_cost_minor, currency_code, created_by_staff_id)
        VALUES ('PO-UNV-10', 'ID', 'KCP-MLG-DINOYO', v_p_sup_unv, v_app_din, 'CAR-1', 'Avanza', 1000, 10000000000, 10000000000, 'IDR', v_s_dinoyo);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%UNVERIFIED_SUPPLIER%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_7_FAIL: unverified corporate supplier PO was allowed!'; END IF;

    INSERT INTO trade_asset.purchase_orders (po_no, jurisdiction_code, office_code, supplier_party_id, application_id, channel_id, item_sku, item_description, ordered_qty_minor, unit_cost_minor, total_cost_minor, currency_code, status, created_by_staff_id)
    VALUES ('PO-OK-10', 'ID', 'KCP-MLG-DINOYO', v_p_sup_ok, v_app_din, v_chan_area, 'CAR-AVZ', 'Avanza 1.5 G', 1000, 10000000000, 10000000000, 'IDR', 'APPROVED', v_s_dinoyo)
    RETURNING po_id INTO v_po_id;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO trade_asset.wakalah_purchase_mandates (mandate_no, jurisdiction_code, office_code, application_id, agent_party_id, supplier_party_id, mandate_date, sla_days, funds_disbursed_minor, currency_code)
        VALUES ('WK-20D', 'ID', 'KCP-MLG-DINOYO', v_app_din, v_p_cust, v_p_sup_ok, DATE '2026-12-25', 20, 10000000000, 'IDR');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%OJK_WAKALAH_SLA_EXCEEDED%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_8_FAIL: 20-day Wakalah in ID was allowed!'; END IF;

    INSERT INTO trade_asset.wakalah_purchase_mandates (mandate_no, jurisdiction_code, office_code, application_id, agent_party_id, supplier_party_id, mandate_date, sla_days, funds_disbursed_minor, currency_code)
    VALUES ('WK-15D', 'ID', 'KCP-MLG-DINOYO', v_app_din, v_p_cust, v_p_sup_ok, DATE '2026-12-25', 15, 10000000000, 'IDR')
    RETURNING mandate_id INTO v_wak_id;

    v_blocked := FALSE;
    BEGIN
        UPDATE trade_asset.wakalah_purchase_mandates SET status = 'RECEIPT_VERIFIED_QABDH' WHERE mandate_id = v_wak_id;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%WAKALAH_QABDH_EVIDENCE_REQUIRED%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_8_FAIL: Wakalah Qabdh verified without invoice/evidence!'; END IF;

    UPDATE trade_asset.wakalah_purchase_mandates
    SET invoice_doc_id = v_doc_inv, qabdh_evidence_doc_id = v_doc_qabdh, verified_by_staff_id = v_s_dinoyo, receipt_verified_on = DATE '2026-12-26', status = 'RECEIPT_VERIFIED_QABDH'
    WHERE mandate_id = v_wak_id;
    RAISE NOTICE 'PASS CHECK 7 & 8 (Bai'' al-''Inah & unverified supplier blocked; OJK 15-day Wakalah SLA enforced!)';

    -- ------------------------------------------------------------------------
    -- CHECK 9: Qabdh Over-Receipt, Cross-App Lot Theft, KJPP >Rp 5B & Double Rank-1 Lien
    -- ------------------------------------------------------------------------
    v_blocked := FALSE;
    BEGIN
        INSERT INTO trade_asset.goods_receipts_qabdh (po_id, qabdh_type, accepted_qty_minor, receipt_cost_minor, qabdh_date, inspection_doc_id, verified_by_staff_id)
        VALUES (v_po_id, 'HAQIQI_PHYSICAL_WAREHOUSE', 1500, 15000000000, DATE '2026-12-26', v_doc_qabdh, v_s_dinoyo);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%QABDH_OVER_RECEIPT_FORBIDDEN%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_9_FAIL: Qabdh over-receipt was allowed!'; END IF;

    INSERT INTO trade_asset.goods_receipts_qabdh (po_id, qabdh_type, accepted_qty_minor, receipt_cost_minor, qabdh_date, inspection_doc_id, verified_by_staff_id)
    VALUES (v_po_id, 'HAQIQI_PHYSICAL_WAREHOUSE', 1000, 10000000000, DATE '2026-12-26', v_doc_qabdh, v_s_dinoyo);

    INSERT INTO trade_asset.asset_inventory_lots (lot_no, jurisdiction_code, office_code, source_type, source_po_id, bound_application_id, sku, item_name, initial_qty_minor, owned_qty_minor, total_cost_minor, currency_code)
    VALUES ('LOT-AVZ-10', 'ID', 'KCP-MLG-DINOYO', 'MURABAHA_PROCUREMENT', v_po_id, v_app_din, 'CAR-AVZ', 'Avanza 1.5 G', 1000, 1000, 10000000000, 'IDR')
    RETURNING lot_id INTO v_lot_id;

    v_blocked := FALSE;
    BEGIN
        UPDATE trade_asset.asset_inventory_lots SET bound_application_id = v_app_soe WHERE lot_id = v_lot_id;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%CROSS_APPLICATION_LOT_THEFT_FORBIDDEN%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_9_FAIL: cross-application lot reassignment allowed!'; END IF;

    INSERT INTO collateral.collateral_assets (collateral_no, jurisdiction_code, office_code, owner_party_id, collateral_kind, legal_title_no, currency_code, status)
    VALUES ('COL-SHM-10', 'ID', 'KCP-MLG-DINOYO', v_p_cust, 'LAND_BUILDING_SHM', 'SHM-4829', 'IDR', 'ACTIVE')
    RETURNING collateral_id INTO v_col_id;

    -- Rp 6B = 600,000,000,000 minor units => INTERNAL_AO MUST FAIL!
    v_blocked := FALSE;
    BEGIN
        INSERT INTO collateral.collateral_appraisals (collateral_id, appraisal_kind, appraiser_staff_id, appraisal_date, valid_until_date, currency_code, market_value_minor, liquidation_value_minor, haircut_bps, report_doc_id)
        VALUES (v_col_id, 'INTERNAL_AO', v_s_dinoyo, DATE '2026-12-20', DATE '2027-12-20', 'IDR', 600000000000, 480000000000, 2000, v_doc_lpa);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%KJPP_EXTERNAL_APPRAISAL_REQUIRED%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_9_FAIL: INTERNAL_AO allowed for Rp 6B ID collateral!'; END IF;

    INSERT INTO collateral.collateral_appraisals (collateral_id, appraisal_kind, external_kjpp_party_id, appraisal_date, valid_until_date, currency_code, market_value_minor, liquidation_value_minor, haircut_bps, report_doc_id)
    VALUES (v_col_id, 'EXTERNAL_KJPP', v_p_kjpp, DATE '2026-12-20', DATE '2027-12-20', 'IDR', 600000000000, 480000000000, 2000, v_doc_lpa);

    INSERT INTO collateral.collateral_liens (collateral_id, lien_type, lien_rank, pledged_amount_minor, status)
    VALUES (v_col_id, 'HT_EL', 1, 200000000000, 'PERFECTED_ACTIVE');

    v_blocked := FALSE;
    BEGIN
        INSERT INTO collateral.collateral_liens (collateral_id, lien_type, lien_rank, pledged_amount_minor, status)
        VALUES (v_col_id, 'HT_EL', 1, 100000000000, 'PENDING_PERFECTION');
    EXCEPTION WHEN unique_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_9_FAIL: duplicate active lien_rank=1 allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 9 (Over-receipt, lot theft, internal Rp 6B appraisal, and duplicate rank-1 lien all blocked!)';

    -- ------------------------------------------------------------------------
    -- CHECK 10: Live RLS `app_core_runtime` (Multi-Branch + Channel Coverage + DENY OFFICE)
    -- ------------------------------------------------------------------------
    -- Grant DENY OFFICE on KCP-MLG-SOETTA to KC-MLG-SUPRAPTO BR_MGR
    INSERT INTO security_iam.user_permission_overrides (user_id, staff_id, effect, override_type, target_key, valid_period, reason_code, maker_user_id, checker_user_id)
    VALUES (v_u_mgr, v_s_mgr, 'DENY', 'OFFICE', 'KCP-MLG-SOETTA', tstzrange(now() - interval '1 hour', now() + interval '1 day', '[)'), 'TEST_DENY_SOETTA', v_u_maker, v_u_checker);

    SET LOCAL ROLE app_core_runtime;
    -- 10a: Unset actor sees 0
    PERFORM set_config('app.user_id', '', true);
    PERFORM set_config('app.active_role', '', true);
    SELECT COUNT(*) INTO v_cnt FROM origination.financing_applications;
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_10a_FAIL: unset actor saw % apps!', v_cnt; END IF;

    -- 10b: Dinoyo RM sees Dinoyo app AND AREA-MLG dealer channel, 0 Soetta/Suprapto apps!
    PERFORM set_config('app.user_id', v_u_dinoyo::TEXT, true);
    PERFORM set_config('app.active_role', 'BR_RET_RM', true);
    SELECT COUNT(*) INTO v_cnt FROM origination.financing_applications WHERE application_id IN (v_app_din, v_app_slm);
    IF v_cnt <> 2 THEN RAISE EXCEPTION 'CHECK_10b_FAIL: Dinoyo RM saw %/2 own apps!', v_cnt; END IF;
    SELECT COUNT(*) INTO v_cnt FROM origination.financing_applications WHERE application_id IN (v_app_soe, v_app_sup);
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_10b_FAIL: Dinoyo RM leaked % other-branch apps!', v_cnt; END IF;
    SELECT COUNT(*) INTO v_cnt FROM origination.origination_channels WHERE channel_id = v_chan_area;
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'CHECK_10b_FAIL: Dinoyo RM could not see AREA-MLG dealer channel!'; END IF;

    -- 10c: KC Manager (SUBTREE) with DENY OFFICE on Soetta sees Dinoyo + Suprapto, 0 Soetta apps AND 0 Soetta deposits!
    PERFORM set_config('app.user_id', v_u_mgr::TEXT, true);
    PERFORM set_config('app.active_role', 'BR_MGR', true);
    SELECT COUNT(*) INTO v_cnt FROM origination.financing_applications WHERE application_id IN (v_app_din, v_app_slm, v_app_sup);
    IF v_cnt <> 3 THEN RAISE EXCEPTION 'CHECK_10c_FAIL: KC Manager saw %/3 permitted subtree apps!', v_cnt; END IF;
    SELECT COUNT(*) INTO v_cnt FROM origination.financing_applications WHERE application_id = v_app_soe;
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_10c_FAIL: KC Manager bypassed DENY OFFICE on Soetta app!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM funding.deposit_accounts WHERE account_id = v_acct_hamish;
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_10c_FAIL: KC Manager bypassed patched DENY OFFICE on Soetta deposit!'; END IF;

    RESET ROLE;
    RAISE NOTICE 'PASS CHECK 10 (Live RLS: unset=0, Dinoyo RM sees own + AREA-MLG channel, KC Manager DENY OFFICE blocked Soetta app & deposit!)';

    RAISE EXCEPTION 'CLEAN_ROLLBACK_OK';
END;
$$;
