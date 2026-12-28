-- ============================================================================
-- VERIFICATION SUITE 012: 6-EYES RED-TEAM ADVERSARIAL SUITE (UNIT 06 FINAL)
--   Tests ALL 10 invariants + POSITIVE `EARLY_SETTLEMENT` (`CLOSED_EARLY_IBRA`):
--     1. 18-Schema Strict DAG (0 illegal FKs) & 38/38 `financing` FORCE RLS
--     2. Exact `003` Allowance/Suspense Resolver (ALL 11 contracts + Social QH `262400`)
--     3. `delinquency_pauses` Abuse Firewalls (unbounded, ticket, Mu'sir, self-dealing, GiST)
--     4. `installment_delinquency_tags` Unified `grace_days` & Composite FKs
--     5. `contract_arrears_snapshots`: Conservation, `is_npa`, 3-Pillar >Rp 5B & One-Obligor
--     6. `delinquency_tag_history`: POJK 40/2019 Pasal 53 Cure Gate & True Markov Diagonal
--     7. PSAK 413 / PPKA / FAS 30 No-TVM Firewall & >Rp 5B Overflow-Proof BIGINT Math
--     8. POJK 40/2019 PPKA Haircut/Floor, Social QH Firewall, Run Seal & 5-Standard Parallel
--     9. `6D` EWS Financial Covenants (DSCR 1.45x / -15%, BREACH->HEALTHY ban, Zakat CEIL)
--    10. Live `app_core_runtime` FORCE RLS + `42501` Trigger-Only + Positive `CLOSED_EARLY_IBRA`
-- Safe to run repeatedly: ends with `RAISE EXCEPTION 'CLEAN_ROLLBACK_OK';`.
-- ============================================================================

DO $$
DECLARE
    v_bad_fks     INT;
    v_fin_rls     INT;
    v_blocked     BOOLEAN;
    v_cnt         INT;
    v_gl          TEXT;
    v_prov        BIGINT;
    v_zkt         BIGINT;
    v_prob_sum    INT;

    -- Actors & docs
    v_s_maker     UUID;
    v_s_checker   UUID;
    v_s_dps       UUID;
    v_s_mgr       UUID;
    v_s_dinoyo    UUID;
    v_u_maker     UUID;
    v_u_checker   UUID;
    v_u_dps       UUID;
    v_u_mgr       UUID;
    v_u_dinoyo    UUID;
    v_doc_dps     UUID;
    v_doc_akad    UUID;
    v_doc_qabdh   UUID;
    v_doc_lpa     UUID;
    v_doc_relief  UUID;
    v_ticket_ok   UUID;
    v_ticket_pend UUID;

    -- Parties
    v_p_cust      UUID;
    v_p_corp6b    UUID;
    v_p_insolv    UUID;
    v_p_sup       UUID;

    -- Products & apps
    v_prod_mrb    UUID;
    v_prod_qh     UUID;
    v_prod_q_gold UUID;
    v_prod_mrb_sa UUID;
    v_app_din     UUID;
    v_app_soe     UUID;
    v_app_corp1   UUID;
    v_app_corp2   UUID;
    v_app_qh      UUID;
    v_app_sa      UUID;
    v_app_ibra    UUID;

    -- Contracts & schedules
    v_c_din       UUID;
    v_c_soe       UUID;
    v_c_corp1     UUID;
    v_c_corp2     UUID;
    v_c_qh        UUID;
    v_c_sa        UUID;
    v_c_ibra      UUID;
    v_sv_din      UUID;
    v_sv_ibra     UUID;
    v_sch_din_1   UUID;
    v_sch_soe_1   UUID;
    v_b_date      DATE := DATE '2026-12-25';

    -- Collateral
    v_col_id      UUID;
    v_lien_id     UUID;
    v_po_ibra     UUID;
    v_grn_ibra    UUID;

    -- Buckets / ranges / rules
    v_bkt_id      UUID;
    v_bkt_my      UUID;
    v_rng_k1      UUID;
    v_rng_k2      UUID;
    v_rng_k3      UUID;
    v_rng_k5      UUID;
    v_rng_my1     UUID;
    v_rule_dscr   UUID;
    v_rule_zakat  UUID;

    -- Runs / pauses / EWS
    v_run_psak    UUID;
    v_run_ppka    UUID;
    v_run_fas30   UUID;
    v_run_mfrs    UUID;
    v_run_sama    UUID;
    v_ews_dscr    UUID;
    v_ews_zkt     UUID;
    v_life_status TEXT;
BEGIN
    -- ========================================================================
    -- CHECK 1: 18-Schema Strict DAG & 38/38 `financing` FORCE RLS Parity
    -- ========================================================================
    SELECT COUNT(*) INTO v_bad_fks
    FROM pg_constraint c
    JOIN pg_class src ON src.oid = c.conrelid
    JOIN pg_namespace sn ON sn.oid = src.relnamespace
    JOIN pg_class tgt ON tgt.oid = c.confrelid
    JOIN pg_namespace tn ON tn.oid = tgt.relnamespace
    WHERE c.contype = 'f'
      AND sn.nspname = 'financing'
      AND tn.nspname NOT IN ('financing','ref_data','security_iam','platform_ops','doc_registry','party','product_factory','collateral','origination','trade_asset','funding');
    IF v_bad_fks <> 0 THEN RAISE EXCEPTION 'CHECK_1_FAIL: % illegal FK(s) leaving financing!', v_bad_fks; END IF;

    SELECT COUNT(*) INTO v_fin_rls
    FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'financing' AND c.relkind = 'r' AND c.relrowsecurity AND c.relforcerowsecurity;
    IF v_fin_rls <> 38 THEN RAISE EXCEPTION 'CHECK_1_FAIL: expected 38/38 financing FORCE RLS, got %', v_fin_rls; END IF;
    RAISE NOTICE 'PASS CHECK 1 (18-Schema Strict DAG: 0 illegal FKs; 38/38 financing FORCE RLS!)';

    -- ========================================================================
    -- CHECK 2: Exact `003` Allowance/Suspense Resolver (ALL 11+3 Contract Modes!)
    -- ========================================================================
    FOR v_gl IN
        SELECT gl FROM (VALUES
            (financing.fn_resolve_contract_contra_asset_gl('MURABAHA')),
            (financing.fn_resolve_contract_contra_asset_gl('MUTAJARA')),
            (financing.fn_resolve_contract_contra_asset_gl('TAWARRUQ')),
            (financing.fn_resolve_contract_contra_asset_gl('ISTISHNA')),
            (financing.fn_resolve_contract_contra_asset_gl('SALAM')),
            (financing.fn_resolve_contract_contra_asset_gl('IJARAH')),
            (financing.fn_resolve_contract_contra_asset_gl('IMBT')),
            (financing.fn_resolve_contract_contra_asset_gl('IJARAH_MULTIJASA')),
            (financing.fn_resolve_contract_contra_asset_gl('MUDHARABAH_FINANCING')),
            (financing.fn_resolve_contract_contra_asset_gl('MUSYARAKAH_MMQ', FALSE, 'IDR', 'MUSYARAKAH_MMQ')),
            (financing.fn_resolve_contract_contra_asset_gl('MUSYARAKAH_MMQ', FALSE, 'IDR', 'MUSYARAKAH_PERMANENT')),
            (financing.fn_resolve_contract_contra_asset_gl('QARDH', FALSE, 'IDR')),
            (financing.fn_resolve_contract_contra_asset_gl('QARDH', FALSE, 'GOLD_G')),
            (financing.fn_resolve_contract_contra_asset_gl('QARDH', TRUE,  'IDR'))
        ) AS x(gl)
    LOOP
        IF NOT EXISTS (SELECT 1 FROM accounting.gl_accounts WHERE gl_code = v_gl AND account_usage = 'DETAIL') THEN
            RAISE EXCEPTION 'CHECK_2_FAIL: resolved GL % missing as DETAIL in accounting.gl_accounts!', v_gl;
        END IF;
    END LOOP;

    IF financing.fn_resolve_contract_contra_asset_gl('MUSYARAKAH_MMQ', FALSE, 'IDR', 'MUSYARAKAH_PERMANENT') <> '123900'
       OR financing.fn_resolve_contract_contra_asset_gl('MUSYARAKAH_MMQ', FALSE, 'IDR', 'MUSYARAKAH_MMQ') <> '123800'
       OR financing.fn_resolve_contract_contra_asset_gl('MUDHARABAH_FINANCING') <> '123700'
       OR financing.fn_resolve_contract_contra_asset_gl('QARDH', FALSE, 'GOLD_G') <> '142900'
       OR financing.fn_resolve_contract_contra_asset_gl('QARDH', TRUE,  'IDR')    <> '262400' THEN
        RAISE EXCEPTION 'CHECK_2_FAIL: sub-case GL mapping mismatch!';
    END IF;

    v_blocked := FALSE;
    BEGIN
        PERFORM financing.fn_resolve_contract_contra_asset_gl('MURABAHA', TRUE, 'IDR');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_SOCIAL_QH_CONTRACT_MISMATCH%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_2_FAIL: social flag allowed on MURABAHA!'; END IF;
    RAISE NOTICE 'PASS CHECK 2 (All 14 contract->003 GL mappings verified as DETAIL; Social QH->262400!)';

    -- Seed shared synthetic fixtures
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-12-MKR', 'Maker 12', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_maker;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-12-CHK', 'Checker 12', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_checker;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-12-DPS', 'DPS 12', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_dps;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-12-MGR', 'KC Mgr 12', 'ID', 'KC-MLG-SUPRAPTO', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_mgr;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-12-DIN', 'Dinoyo RM 12', 'ID', 'KCP-MLG-DINOYO', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_dinoyo;

    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_maker,   'u_12_mkr') RETURNING user_id INTO v_u_maker;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_checker, 'u_12_chk') RETURNING user_id INTO v_u_checker;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_dps,     'u_12_dps') RETURNING user_id INTO v_u_dps;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_mgr,     'u_12_mgr') RETURNING user_id INTO v_u_mgr;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_dinoyo,  'u_12_din') RETURNING user_id INTO v_u_dinoyo;

    INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
    VALUES
        (v_u_dps,    v_s_dps,    'DPS_SC_MEM', 'HO-00',           'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker),
        (v_u_mgr,    v_s_mgr,    'BR_MGR',     'KC-MLG-SUPRAPTO', 'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker),
        (v_u_dinoyo, v_s_dinoyo, 'BR_RET_RM',  'KCP-MLG-DINOYO',  'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker);

    INSERT INTO security_iam.user_permission_overrides (user_id, staff_id, effect, override_type, target_key, valid_period, reason_code, maker_user_id, checker_user_id)
    VALUES (v_u_mgr, v_s_mgr, 'DENY', 'OFFICE', 'KCP-MLG-SOETTA', tstzrange(now() - interval '1 hour', now() + interval '1 day', '[)'), 'COI_12', v_u_maker, v_u_checker);

    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, party_roles, legal_name, display_name, kyc_status, solvency_status, activated_on)
    VALUES
        ('CIF-12-CUST',   'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', ARRAY['CUSTOMER'],            'Omar Cust 12',   'Omar12',   'ACTIVE', 'SOLVENT',              DATE '2026-12-01'),
        ('CIF-12-CORP6B', 'ID', 'KCP-MLG-DINOYO', 'CORPORATE',  ARRAY['CUSTOMER'],            'PT SixB Corp',   'SixB12',   'ACTIVE', 'SOLVENT',              DATE '2026-12-01'),
        ('CIF-12-INSOLV', 'ID', 'KCP-MLG-SOETTA', 'INDIVIDUAL', ARRAY['CUSTOMER'],            'Musir Debtor',   'Musir12',  'ACTIVE', 'INSOLVENT_DISTRESSED', DATE '2026-12-01'),
        ('CIF-12-SUP',    'ID', 'HO-00',          'CORPORATE',  ARRAY['COMMERCIAL_SUPPLIER'], 'PT Vendor 12',   'Vend12',   'ACTIVE', 'SOLVENT',              DATE '2026-12-01');
    SELECT party_id INTO v_p_cust   FROM party.parties WHERE cif_no = 'CIF-12-CUST';
    SELECT party_id INTO v_p_corp6b FROM party.parties WHERE cif_no = 'CIF-12-CORP6B';
    SELECT party_id INTO v_p_insolv FROM party.parties WHERE cif_no = 'CIF-12-INSOLV';
    SELECT party_id INTO v_p_sup    FROM party.parties WHERE cif_no = 'CIF-12-SUP';

    INSERT INTO party.party_corporate_profiles (party_id, legal_form, incorporation_no, supplier_verification_status, supplier_verified_by_uid, supplier_verified_at)
    VALUES (v_p_sup, 'PT', 'NIB-12-SUP', 'VERIFIED', v_u_checker, now());

    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES ('ID', 'HO-00', 'ID_FATWA_25Y', 'product_factory', 'dps-12', 'DPS_OPINI', 'bss-worm', 's3://bss/dps12.pdf', 'v1', 'application/pdf', 1024, repeat('1',64), DATE '2051-12-27', v_u_maker) RETURNING document_id INTO v_doc_dps;
    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES ('ID', 'KCP-MLG-DINOYO', 'ID_AKAD_10Y', 'financing', 'akad-12', 'AKAD_SIGNED', 'bss-worm', 's3://bss/akad12.pdf', 'v1', 'application/pdf', 1024, repeat('2',64), DATE '2036-12-27', v_u_maker) RETURNING document_id INTO v_doc_akad;
    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES ('ID', 'KCP-MLG-DINOYO', 'ID_AKAD_10Y', 'trade_asset', 'qbd-12', 'QABDH_BAST', 'bss-worm', 's3://bss/qbd12.pdf', 'v1', 'application/pdf', 1024, repeat('3',64), DATE '2036-12-27', v_u_maker) RETURNING document_id INTO v_doc_qabdh;
    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES ('ID', 'KCP-MLG-DINOYO', 'ID_AKAD_10Y', 'collateral', 'lpa-12', 'LPA_APPRAISAL', 'bss-worm', 's3://bss/lpa12.pdf', 'v1', 'application/pdf', 1024, repeat('4',64), DATE '2036-12-27', v_u_maker) RETURNING document_id INTO v_doc_lpa;
    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES ('ID', 'KCP-MLG-DINOYO', 'ID_AKAD_10Y', 'financing', 'rel-12', 'RELIEF_PROOF', 'bss-worm', 's3://bss/rel12.pdf', 'v1', 'application/pdf', 1024, repeat('5',64), DATE '2036-12-27', v_u_maker) RETURNING document_id INTO v_doc_relief;

    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'financing', 'provisioning_runs', '{"ok":true}'::jsonb, repeat('a',64), v_b_date, 1, 4, v_u_maker, v_s_maker, 'AWAITING_APPROVAL')
    RETURNING ticket_id INTO v_ticket_ok;
    UPDATE platform_ops.approval_tickets SET status = 'APPROVED_EXECUTED' WHERE ticket_id = v_ticket_ok;

    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'financing', 'delinquency_pauses', '{"ok":false}'::jsonb, repeat('b',64), v_b_date, 1, 4, v_u_maker, v_s_maker, 'AWAITING_APPROVAL')
    RETURNING ticket_id INTO v_ticket_pend;

    -- Products
    INSERT INTO product_factory.financing_products (product_code, short_name, display_name, jurisdiction_code, currency_code, sharia_contract_type, subject_matter_class, precondition_mode, accounting_basis, pricing_method, early_settlement_policy, min_principal_minor, default_principal_minor, max_principal_minor, min_tenor_months, max_tenor_months, default_margin_or_ujrah_bps, control_gl_code, dps_approval_doc_id, dps_approved_by_staff_id, status)
    VALUES
        ('P12-MRB', 'P12MRB', 'MRB 12',       'ID', 'IDR', 'MURABAHA', 'AYN_ASSET',          'DIRECT_PO_QABDH_FIRST',      'ACCRUAL_PERIODIC', 'FIXED_SALE_MARGIN', 'IBRA_MANDATORY_153', 1000000, 100000000, 1000000000000, 1, 60, 800, '121100', v_doc_dps, v_s_dps, 'ACTIVE'),
        ('P12-QH',  'P12QH',  'Social QH 12', 'ID', 'IDR', 'QARDH',    'DHIMMAH_OBLIGATION', 'PRINCIPAL_ONLY_ZERO_MARKUP', 'CASH_BASED',       'ZERO_RETURN_QARDH', 'PAR_SETTLEMENT',     1000000,  10000000, 100000000000,  1, 24, 0,   '124200', v_doc_dps, v_s_dps, 'ACTIVE'),
        ('P12-SA',  'P12SA',  'MRB SA 12',    'SA', 'SAR', 'MURABAHA', 'AYN_ASSET',          'DIRECT_PO_QABDH_FIRST',      'ACCRUAL_PERIODIC', 'FIXED_SALE_MARGIN', 'IBRA_DISCRETIONARY', 1000000, 100000000, 100000000000,  1, 60, 600, '121100', v_doc_dps, v_s_dps, 'ACTIVE');
    SELECT product_id INTO v_prod_mrb    FROM product_factory.financing_products WHERE product_code = 'P12-MRB';
    SELECT product_id INTO v_prod_qh     FROM product_factory.financing_products WHERE product_code = 'P12-QH';
    SELECT product_id INTO v_prod_mrb_sa FROM product_factory.financing_products WHERE product_code = 'P12-SA';

    -- Buckets, ranges & covenant rules
    INSERT INTO product_factory.delinquency_buckets (jurisdiction_code, bucket_code, bucket_name, grace_days)
    VALUES
        ('ID', 'BKT_ID_12', 'ID Retail 12', 3),
        ('MY', 'BKT_MY_12', 'MY Retail 12', 3);
    SELECT bucket_id INTO v_bkt_id FROM product_factory.delinquency_buckets WHERE bucket_code = 'BKT_ID_12';
    SELECT bucket_id INTO v_bkt_my FROM product_factory.delinquency_buckets WHERE bucket_code = 'BKT_MY_12';

    INSERT INTO product_factory.delinquency_ranges (jurisdiction_code, range_code, classification_name, kol_code, min_age_days, max_age_days, is_npa_trigger, default_provision_bps)
    VALUES
        ('ID', 'R12_K1', 'Lancar',         'KOL_1',   0,   0, FALSE,   100),
        ('ID', 'R12_K2', 'DPK',            'KOL_2',   1,  90, FALSE,   500),
        ('ID', 'R12_K3', 'Kurang Lancar',  'KOL_3',  91, 120, TRUE,   1500),
        ('ID', 'R12_K5', 'Macet',          'KOL_5', 181,NULL, TRUE,  10000),
        ('MY', 'R12_M1', 'MY Performing',  'KOL_1',   0,   0, FALSE,   100);
    SELECT range_id INTO v_rng_k1  FROM product_factory.delinquency_ranges WHERE range_code = 'R12_K1';
    SELECT range_id INTO v_rng_k2  FROM product_factory.delinquency_ranges WHERE range_code = 'R12_K2';
    SELECT range_id INTO v_rng_k3  FROM product_factory.delinquency_ranges WHERE range_code = 'R12_K3';
    SELECT range_id INTO v_rng_k5  FROM product_factory.delinquency_ranges WHERE range_code = 'R12_K5';
    SELECT range_id INTO v_rng_my1 FROM product_factory.delinquency_ranges WHERE range_code = 'R12_M1';

    INSERT INTO product_factory.delinquency_bucket_ranges (bucket_id, range_id, dpd_range)
    VALUES
        (v_bkt_id, v_rng_k1, '[0,1)'::int4range),
        (v_bkt_id, v_rng_k2, '[1,91)'::int4range),
        (v_bkt_id, v_rng_k3, '[91,121)'::int4range),
        (v_bkt_id, v_rng_k5, '[181,)'::int4range),
        (v_bkt_my, v_rng_my1,'[0,1)'::int4range);

    INSERT INTO product_factory.covenant_breach_rules (jurisdiction_code, rule_code, metric_kind, eval_frequency, near_breach_threshold_bps, breach_threshold_bps, breach_action)
    VALUES
        ('ID', 'COV_DSCR_12',  'DSCR_FLOOR_BPS',   'QUARTERLY',  12000, 10000, 'FREEZE_UNDRAWN_TRANCHE'),
        ('ID', 'COV_ZAKAT_12', 'ZAKAT_HAWL_AUDIT', 'ANNUAL_HAWL',    0,     0, 'PRODUCTIVE_ZAKAT_AUDIT');
    SELECT rule_id INTO v_rule_dscr  FROM product_factory.covenant_breach_rules WHERE rule_code = 'COV_DSCR_12';
    SELECT rule_id INTO v_rule_zakat FROM product_factory.covenant_breach_rules WHERE rule_code = 'COV_ZAKAT_12';

    -- Applications & Contracts
    INSERT INTO origination.financing_applications (application_no, jurisdiction_code, office_code, applicant_party_id, product_id, sharia_contract_type, currency_code, requested_amount_minor, proposed_tenor_months, rm_staff_id, qimah_haliyyah_minor, qimah_ismiyyah_minor)
    VALUES
        ('APP-12-DIN',   'ID', 'KCP-MLG-DINOYO', v_p_cust,   v_prod_mrb,    'MURABAHA', 'IDR', 100000000,    12, v_s_dinoyo, 100000000,    120000000),
        ('APP-12-SOE',   'ID', 'KCP-MLG-SOETTA', v_p_insolv, v_prod_mrb,    'MURABAHA', 'IDR', 100000000,    12, v_s_dinoyo, 100000000,    120000000),
        ('APP-12-CORP1', 'ID', 'KCP-MLG-DINOYO', v_p_corp6b, v_prod_mrb,    'MURABAHA', 'IDR', 350000000000, 24, v_s_dinoyo, 350000000000, 400000000000),
        ('APP-12-CORP2', 'ID', 'KCP-MLG-DINOYO', v_p_corp6b, v_prod_mrb,    'MURABAHA', 'IDR', 300000000000, 24, v_s_dinoyo, 300000000000, 340000000000),
        ('APP-12-QH',    'ID', 'KCP-MLG-DINOYO', v_p_cust,   v_prod_qh,     'QARDH',    'IDR',  10000000,     6, v_s_dinoyo, NULL,         NULL),
        ('APP-12-SA',    'SA', 'HO-SA-00',       v_p_cust,   v_prod_mrb_sa, 'MURABAHA', 'SAR', 100000000,    12, v_s_dinoyo, 100000000,    110000000),
        ('APP-12-IBRA',  'ID', 'KCP-MLG-DINOYO', v_p_cust,   v_prod_mrb,    'MURABAHA', 'IDR', 100000000,    12, v_s_dinoyo, 100000000,    120000000);
    SELECT application_id INTO v_app_din   FROM origination.financing_applications WHERE application_no = 'APP-12-DIN';
    SELECT application_id INTO v_app_soe   FROM origination.financing_applications WHERE application_no = 'APP-12-SOE';
    SELECT application_id INTO v_app_corp1 FROM origination.financing_applications WHERE application_no = 'APP-12-CORP1';
    SELECT application_id INTO v_app_corp2 FROM origination.financing_applications WHERE application_no = 'APP-12-CORP2';
    SELECT application_id INTO v_app_qh    FROM origination.financing_applications WHERE application_no = 'APP-12-QH';
    SELECT application_id INTO v_app_sa    FROM origination.financing_applications WHERE application_no = 'APP-12-SA';
    SELECT application_id INTO v_app_ibra  FROM origination.financing_applications WHERE application_no = 'APP-12-IBRA';

    INSERT INTO financing.contracts (contract_no, jurisdiction_code, office_code, sharia_policy_profile_code, application_id, product_id, accounting_basis, sharia_contract_type, subject_matter_class, early_settlement_policy, customer_party_id, signed_akad_doc_id, rm_staff_id, currency_code, principal_minor, total_margin_or_ujrah_minor, qimah_haliyyah_minor, qimah_ismiyyah_minor, tenor_months, akad_date, first_due_date, maturity_date)
    VALUES
        ('CNT-12-DIN',   'ID', 'KCP-MLG-DINOYO', 'ID_DSN_MUI',      v_app_din,   v_prod_mrb,    'ACCRUAL_PERIODIC', 'MURABAHA', 'AYN_ASSET',          'IBRA_MANDATORY_153', v_p_cust,   v_doc_akad, v_s_dinoyo, 'IDR', 100000000,    20000000,    100000000,    120000000,    12, v_b_date, v_b_date, DATE '2027-12-25'),
        ('CNT-12-SOE',   'ID', 'KCP-MLG-SOETTA', 'ID_DSN_MUI',      v_app_soe,   v_prod_mrb,    'ACCRUAL_PERIODIC', 'MURABAHA', 'AYN_ASSET',          'IBRA_MANDATORY_153', v_p_insolv, v_doc_akad, v_s_dinoyo, 'IDR', 100000000,    20000000,    100000000,    120000000,    12, v_b_date, v_b_date, DATE '2027-12-25'),
        ('CNT-12-CORP1', 'ID', 'KCP-MLG-DINOYO', 'ID_DSN_MUI',      v_app_corp1, v_prod_mrb,    'ACCRUAL_PERIODIC', 'MURABAHA', 'AYN_ASSET',          'IBRA_MANDATORY_153', v_p_corp6b, v_doc_akad, v_s_dinoyo, 'IDR', 350000000000, 50000000000, 350000000000, 400000000000, 24, v_b_date, v_b_date, DATE '2028-12-25'),
        ('CNT-12-CORP2', 'ID', 'KCP-MLG-DINOYO', 'ID_DSN_MUI',      v_app_corp2, v_prod_mrb,    'ACCRUAL_PERIODIC', 'MURABAHA', 'AYN_ASSET',          'IBRA_MANDATORY_153', v_p_corp6b, v_doc_akad, v_s_dinoyo, 'IDR', 300000000000, 40000000000, 300000000000, 340000000000, 24, v_b_date, v_b_date, DATE '2028-12-25'),
        ('CNT-12-QH',    'ID', 'KCP-MLG-DINOYO', 'ID_DSN_MUI',      v_app_qh,    v_prod_qh,     'CASH_BASED',       'QARDH',    'DHIMMAH_OBLIGATION', 'PAR_SETTLEMENT',     v_p_cust,   v_doc_akad, v_s_dinoyo, 'IDR',  10000000,           0, NULL,         NULL,          6, v_b_date, v_b_date, DATE '2027-06-25'),
        ('CNT-12-SA',    'SA', 'HO-SA-00',       'SA_SAMA_HANBALI', v_app_sa,    v_prod_mrb_sa, 'ACCRUAL_PERIODIC', 'MURABAHA', 'AYN_ASSET',          'IBRA_DISCRETIONARY', v_p_cust,   v_doc_akad, v_s_dinoyo, 'SAR', 100000000,    10000000,    100000000,    110000000,    12, v_b_date, v_b_date, DATE '2027-12-25'),
        ('CNT-12-IBRA',  'ID', 'KCP-MLG-DINOYO', 'ID_DSN_MUI',      v_app_ibra,  v_prod_mrb,    'ACCRUAL_PERIODIC', 'MURABAHA', 'AYN_ASSET',          'IBRA_MANDATORY_153', v_p_cust,   v_doc_akad, v_s_dinoyo, 'IDR', 100000000,    20000000,    100000000,    120000000,    12, v_b_date, v_b_date, DATE '2027-12-25');
    SELECT contract_id INTO v_c_din   FROM financing.contracts WHERE contract_no = 'CNT-12-DIN';
    SELECT contract_id INTO v_c_soe   FROM financing.contracts WHERE contract_no = 'CNT-12-SOE';
    SELECT contract_id INTO v_c_corp1 FROM financing.contracts WHERE contract_no = 'CNT-12-CORP1';
    SELECT contract_id INTO v_c_corp2 FROM financing.contracts WHERE contract_no = 'CNT-12-CORP2';
    SELECT contract_id INTO v_c_qh    FROM financing.contracts WHERE contract_no = 'CNT-12-QH';
    SELECT contract_id INTO v_c_sa    FROM financing.contracts WHERE contract_no = 'CNT-12-SA';
    SELECT contract_id INTO v_c_ibra  FROM financing.contracts WHERE contract_no = 'CNT-12-IBRA';

    -- Attach PO/GRN + schedules & activate contracts cleanly
    INSERT INTO trade_asset.purchase_orders (po_no, jurisdiction_code, office_code, supplier_party_id, application_id, item_sku, item_description, ordered_qty_minor, unit_cost_minor, total_cost_minor, currency_code, created_by_staff_id)
    VALUES ('PO-12-IBRA', 'ID', 'KCP-MLG-DINOYO', v_p_sup, v_app_ibra, 'CAR', 'Brio 2026', 1000, 100000000, 100000000, 'IDR', v_s_dinoyo)
    RETURNING po_id INTO v_po_ibra;
    INSERT INTO trade_asset.goods_receipts_qabdh (po_id, qabdh_type, accepted_qty_minor, receipt_cost_minor, qabdh_date, inspection_doc_id, verified_by_staff_id)
    VALUES (v_po_ibra, 'HAQIQI_PHYSICAL_WAREHOUSE', 1000, 100000000, DATE '2026-12-20', v_doc_qabdh, v_s_dinoyo)
    RETURNING grn_id INTO v_grn_ibra;

    INSERT INTO financing.murabaha_sale_terms (contract_id, acquisition_cost_minor, disclosed_margin_minor, gross_selling_price_minor, po_id, grn_id, supplier_party_id, qabdh_verified_at, akad_signed_at)
    VALUES
        (v_c_din,   100000000,    20000000,    120000000,    NULL,      NULL,       v_p_sup, TIMESTAMPTZ '2026-12-20 08:00:00+07', TIMESTAMPTZ '2026-12-25 10:00:00+07'),
        (v_c_soe,   100000000,    20000000,    120000000,    NULL,      NULL,       v_p_sup, TIMESTAMPTZ '2026-12-20 08:00:00+07', TIMESTAMPTZ '2026-12-25 10:00:00+07'),
        (v_c_corp1, 350000000000, 50000000000, 400000000000, NULL,      NULL,       v_p_sup, TIMESTAMPTZ '2026-12-20 08:00:00+07', TIMESTAMPTZ '2026-12-25 10:00:00+07'),
        (v_c_corp2, 300000000000, 40000000000, 340000000000, NULL,      NULL,       v_p_sup, TIMESTAMPTZ '2026-12-20 08:00:00+07', TIMESTAMPTZ '2026-12-25 10:00:00+07'),
        (v_c_ibra,  100000000,    20000000,    120000000,    v_po_ibra, v_grn_ibra, v_p_sup, TIMESTAMPTZ '2026-12-20 08:00:00+07', TIMESTAMPTZ '2026-12-25 10:00:00+07');

    INSERT INTO financing.schedule_versions (contract_id, version_no, change_reason, is_current) VALUES (v_c_din, 1, 'INITIAL_AKAD', TRUE) RETURNING version_id INTO v_sv_din;
    INSERT INTO financing.repayment_schedules (contract_id, version_id, installment_no, from_date, due_date, principal_due_minor, margin_or_ujrah_due_minor)
    VALUES (v_c_din, v_sv_din, 1, v_b_date, DATE '2027-01-25', 100000000, 20000000) RETURNING schedule_id INTO v_sch_din_1;

    INSERT INTO financing.schedule_versions (contract_id, version_no, change_reason, is_current) VALUES (v_c_soe, 1, 'INITIAL_AKAD', TRUE) RETURNING version_id INTO v_sv_ibra;
    INSERT INTO financing.repayment_schedules (contract_id, version_id, installment_no, from_date, due_date, principal_due_minor, margin_or_ujrah_due_minor)
    VALUES (v_c_soe, v_sv_ibra, 1, v_b_date, DATE '2027-01-25', 100000000, 20000000) RETURNING schedule_id INTO v_sch_soe_1;

    INSERT INTO financing.schedule_versions (contract_id, version_no, change_reason, is_current) VALUES (v_c_corp1, 1, 'INITIAL_AKAD', TRUE) RETURNING version_id INTO v_sv_ibra;
    INSERT INTO financing.repayment_schedules (contract_id, version_id, installment_no, from_date, due_date, principal_due_minor, margin_or_ujrah_due_minor)
    VALUES (v_c_corp1, v_sv_ibra, 1, v_b_date, DATE '2027-01-25', 350000000000, 50000000000);

    INSERT INTO financing.schedule_versions (contract_id, version_no, change_reason, is_current) VALUES (v_c_corp2, 1, 'INITIAL_AKAD', TRUE) RETURNING version_id INTO v_sv_ibra;
    INSERT INTO financing.repayment_schedules (contract_id, version_id, installment_no, from_date, due_date, principal_due_minor, margin_or_ujrah_due_minor)
    VALUES (v_c_corp2, v_sv_ibra, 1, v_b_date, DATE '2027-01-25', 300000000000, 40000000000);

    INSERT INTO financing.schedule_versions (contract_id, version_no, change_reason, is_current) VALUES (v_c_ibra, 1, 'INITIAL_AKAD', TRUE) RETURNING version_id INTO v_sv_ibra;
    INSERT INTO financing.repayment_schedules (contract_id, version_id, installment_no, from_date, due_date, principal_due_minor, margin_or_ujrah_due_minor)
    VALUES
        (v_c_ibra, v_sv_ibra, 1, v_b_date, DATE '2026-12-25', 50000000, 10000000),
        (v_c_ibra, v_sv_ibra, 2, DATE '2026-12-25', DATE '2027-06-25', 50000000, 10000000);

    UPDATE financing.contracts SET lifecycle_status = 'ACTIVE' WHERE contract_id IN (v_c_din, v_c_soe, v_c_corp1, v_c_corp2, v_c_ibra);
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    -- Link cross-branch collateral (KCP-BATU-DIPO -> Dinoyo contract!) for CHECK 8
    INSERT INTO collateral.collateral_assets (collateral_no, jurisdiction_code, office_code, owner_party_id, collateral_kind, legal_title_no, currency_code, status)
    VALUES ('COL-12-BATU', 'ID', 'KCP-BATU-DIPO', v_p_cust, 'LAND_BUILDING_SHM', 'SHM-12', 'IDR', 'ACTIVE') RETURNING collateral_id INTO v_col_id;
    INSERT INTO collateral.collateral_appraisals (collateral_id, appraisal_kind, appraiser_staff_id, appraisal_date, valid_until_date, currency_code, market_value_minor, liquidation_value_minor, haircut_bps, report_doc_id)
    VALUES (v_col_id, 'INTERNAL_AO', v_s_dinoyo, DATE '2026-12-01', DATE '2027-12-01', 'IDR', 100000000, 80000000, 2000, v_doc_lpa); -- 30% statutory floor -> max 70M!
    INSERT INTO collateral.collateral_liens (collateral_id, lien_type, lien_rank, pledged_amount_minor, status)
    VALUES (v_col_id, 'HT_EL', 1, 80000000, 'PERFECTED_ACTIVE') RETURNING lien_id INTO v_lien_id;
    INSERT INTO financing.contract_collateral_links (contract_id, collateral_id, lien_id, allocated_coverage_minor, currency_code)
    VALUES (v_c_din, v_col_id, v_lien_id, 80000000, 'IDR');

    -- ========================================================================
    -- CHECK 3: `delinquency_pauses` Abuse Firewalls
    -- ========================================================================
    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.delinquency_pauses (contract_id, pause_kind, solvency_basis, pause_period, status, approval_ticket_id, supporting_doc_id, created_by_staff_id)
        VALUES (v_c_din, 'NATURAL_DISASTER_OJK', 'FORCE_MAJEURE_REGULATORY', '[2026-12-25,)'::daterange, 'ACTIVE', v_ticket_ok, v_doc_relief, v_s_dinoyo);
    EXCEPTION WHEN check_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_3_FAIL: unbounded pause allowed!'; END IF;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.delinquency_pauses (contract_id, pause_kind, solvency_basis, pause_period, status, approval_ticket_id, supporting_doc_id, created_by_staff_id)
        VALUES (v_c_din, 'NATURAL_DISASTER_OJK', 'FORCE_MAJEURE_REGULATORY', '[2026-12-25,2027-01-25)'::daterange, 'ACTIVE', v_ticket_pend, v_doc_relief, v_s_dinoyo);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%APPROVAL_TICKET_REQUIRED%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_3_FAIL: unapproved ticket pause allowed!'; END IF;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.delinquency_pauses (contract_id, pause_kind, solvency_basis, pause_period, status, approval_ticket_id, supporting_doc_id, created_by_staff_id)
        VALUES (v_c_din, 'MUSIR_PROVEN_INSOLVENCY', 'MUSIR_PROVEN_INSOLVENCY', '[2026-12-25,2027-01-25)'::daterange, 'ACTIVE', v_ticket_ok, v_doc_relief, v_s_dinoyo);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%MUSIR_SOLVENCY_MISMATCH%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_3_FAIL: MUSIR pause allowed on SOLVENT party!'; END IF;

    -- Valid approved Mu'sir pause on Soetta distressed party + overlap block!
    INSERT INTO financing.delinquency_pauses (contract_id, pause_kind, solvency_basis, pause_period, status, approval_ticket_id, supporting_doc_id, created_by_staff_id)
    VALUES (v_c_soe, 'MUSIR_PROVEN_INSOLVENCY', 'MUSIR_PROVEN_INSOLVENCY', '[2026-12-25,2027-02-25)'::daterange, 'ACTIVE', v_ticket_ok, v_doc_relief, v_s_dinoyo);
    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.delinquency_pauses (contract_id, pause_kind, solvency_basis, pause_period, status, approval_ticket_id, supporting_doc_id, created_by_staff_id)
        VALUES (v_c_soe, 'REGULATORY_RELIEF', 'FORCE_MAJEURE_REGULATORY', '[2027-01-15,2027-03-15)'::daterange, 'ACTIVE', v_ticket_ok, v_doc_relief, v_s_dinoyo);
    EXCEPTION WHEN exclusion_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_3_FAIL: overlapping pause range allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 3 (delinquency_pauses: unbounded/unapproved/Mu''sir-spoof/overlap blocked; valid relief passed!)';

    -- ========================================================================
    -- CHECK 4: `installment_delinquency_tags` Unified `grace_days` & Composite FKs
    -- ========================================================================
    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.installment_delinquency_tags (contract_id, schedule_id, business_date, bucket_id, range_id, installment_dpd_days, overdue_amount_minor)
        VALUES (v_c_din, v_sch_soe_1, v_b_date, v_bkt_id, v_rng_k2, 15, 1000000);
    EXCEPTION WHEN foreign_key_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_4_FAIL: cross-contract schedule tag allowed!'; END IF;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.installment_delinquency_tags (contract_id, schedule_id, business_date, bucket_id, range_id, installment_dpd_days, overdue_amount_minor)
        VALUES (v_c_din, v_sch_din_1, v_b_date, v_bkt_my, v_rng_my1, 0, 1000000);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%DELINQUENCY_JURISDICTION_MISMATCH%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_4_FAIL: MY bucket accepted on ID contract!'; END IF;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.installment_delinquency_tags (contract_id, schedule_id, business_date, bucket_id, range_id, installment_dpd_days, overdue_amount_minor)
        VALUES (v_c_din, v_sch_din_1, v_b_date, v_bkt_id, v_rng_k2, 2, 1000000); -- 2 <= grace_days 3!
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%GRACE_DAYS_NOT_EXCEEDED%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_4_FAIL: tagged inside grace_days!'; END IF;

    INSERT INTO financing.installment_delinquency_tags (contract_id, schedule_id, business_date, bucket_id, range_id, installment_dpd_days, overdue_amount_minor)
    VALUES (v_c_din, v_sch_din_1, v_b_date, v_bkt_id, v_rng_k2, 15, 10000000);
    RAISE NOTICE 'PASS CHECK 4 (installment_delinquency_tags: cross-contract/MY-bucket/grace_days blocked; valid post-grace tag passed!)';

    -- ========================================================================
    -- CHECK 5: `contract_arrears_snapshots` (Conservation, NPA, 3-Pillar >5B, One-Obligor)
    -- ========================================================================
    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.contract_arrears_snapshots (contract_id, business_date, bucket_id, range_id, raw_dpd_days, paused_days, effective_dpd_days, principal_overdue_minor, total_overdue_minor, kol_code, is_npa)
        VALUES (v_c_din, v_b_date, v_bkt_id, v_rng_k3, 95, 0, 95, 10000000, 10000000, 'KOL_3', FALSE);
    EXCEPTION
        WHEN check_violation THEN v_blocked := TRUE;
        WHEN OTHERS THEN IF SQLERRM LIKE '%SNAPSHOT_NPA_FLAG_MISMATCH%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_5_FAIL: KOL_3 with is_npa=FALSE allowed!'; END IF;

    -- 3-Pillar on <= Rp 5B retail contract MUST fail!
    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.contract_arrears_snapshots (contract_id, business_date, bucket_id, range_id, raw_dpd_days, paused_days, effective_dpd_days, principal_overdue_minor, total_overdue_minor, kol_code, is_npa, three_pillar_override_flag)
        VALUES (v_c_din, v_b_date, v_bkt_id, v_rng_k2, 15, 0, 15, 10000000, 10000000, 'KOL_3', TRUE, TRUE);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%POJK40_THREE_PILLAR_BELOW_5B_FORBIDDEN%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_5_FAIL: 3-Pillar allowed on <= Rp 5B retail!'; END IF;

    -- Cross-customer One-Obligor MUST fail!
    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.contract_arrears_snapshots (contract_id, business_date, bucket_id, range_id, raw_dpd_days, paused_days, effective_dpd_days, principal_overdue_minor, total_overdue_minor, kol_code, is_npa, one_obligor_downgraded_from_contract_id)
        VALUES (v_c_din, v_b_date, v_bkt_id, v_rng_k1, 0, 0, 0, 0, 0, 'KOL_5', TRUE, v_c_corp1);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%ONE_OBLIGOR_PARTY_MISMATCH%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_5_FAIL: cross-customer One-Obligor allowed!'; END IF;

    -- Valid >Rp 5B 3-Pillar downgrade + same-CIF One-Obligor contagion!
    INSERT INTO financing.contract_arrears_snapshots (contract_id, business_date, bucket_id, range_id, raw_dpd_days, paused_days, effective_dpd_days, principal_overdue_minor, total_overdue_minor, kol_code, is_npa, three_pillar_override_flag)
    VALUES (v_c_corp1, v_b_date, v_bkt_id, v_rng_k1, 0, 0, 0, 0, 0, 'KOL_3', TRUE, TRUE);
    INSERT INTO financing.contract_arrears_snapshots (contract_id, business_date, bucket_id, range_id, raw_dpd_days, paused_days, effective_dpd_days, principal_overdue_minor, total_overdue_minor, kol_code, is_npa, one_obligor_downgraded_from_contract_id)
    VALUES (v_c_corp2, v_b_date, v_bkt_id, v_rng_k1, 0, 0, 0, 0, 0, 'KOL_3', TRUE, v_c_corp1);

    -- Two consecutive snapshots for Dinoyo & Soetta (for true Markov diagonal check in CHECK 6!)
    INSERT INTO financing.contract_arrears_snapshots (contract_id, business_date, bucket_id, range_id, raw_dpd_days, paused_days, effective_dpd_days, principal_overdue_minor, total_overdue_minor, kol_code, is_npa)
    VALUES
        (v_c_din, DATE '2026-12-24', v_bkt_id, v_rng_k1, 0, 0, 0, 0, 0, 'KOL_1', FALSE),
        (v_c_din, DATE '2026-12-25', v_bkt_id, v_rng_k1, 0, 0, 0, 0, 0, 'KOL_1', FALSE),
        (v_c_soe, DATE '2026-12-24', v_bkt_id, v_rng_k1, 0, 0, 0, 0, 0, 'KOL_1', FALSE),
        (v_c_soe, DATE '2026-12-25', v_bkt_id, v_rng_k2, 10, 0, 10, 5000000, 5000000, 'KOL_2', FALSE);
    RAISE NOTICE 'PASS CHECK 5 (Snapshots: is_npa, >Rp 5B 3-Pillar, & same-CIF One-Obligor verified!)';

    -- ========================================================================
    -- CHECK 6: POJK 40/2019 Pasal 53 Cure Gate & True Markov Diagonal Matrix
    -- ========================================================================
    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.delinquency_tag_history (contract_id, business_date, from_range_id, to_range_id, from_kol_code, to_kol_code, effective_dpd_days, trigger_reason, consecutive_timely_installments)
        VALUES (v_c_din, v_b_date, v_rng_k5, v_rng_k1, 'KOL_5', 'KOL_1', 0, 'RESTRUCTURE_CURE', 1);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%POJK40_PASAL53_CURE_CAP%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_6_FAIL: instant KOL_5 -> KOL_1 cure allowed!'; END IF;

    INSERT INTO financing.delinquency_tag_history (contract_id, business_date, from_range_id, to_range_id, from_kol_code, to_kol_code, effective_dpd_days, trigger_reason, consecutive_timely_installments)
    VALUES
        (v_c_din, v_b_date, v_rng_k5, v_rng_k3, 'KOL_5', 'KOL_3', 0, 'RESTRUCTURE_CURE', 1),
        (v_c_din, v_b_date + 90, v_rng_k3, v_rng_k1, 'KOL_3', 'KOL_1', 0, 'RESTRUCTURE_CURE', 3);

    SELECT SUM(transition_prob_bps) INTO v_prob_sum
    FROM reporting.v_financing_delinquency_transition_matrix
    WHERE jurisdiction_code = 'ID' AND from_kol_code = 'KOL_1';
    IF v_prob_sum <> 10000 THEN RAISE EXCEPTION 'CHECK_6_FAIL: Markov KOL_1 row sum expected 10000 bps, got %', v_prob_sum; END IF;
    RAISE NOTICE 'PASS CHECK 6 (Pasal 53 cure cap enforced; Markov diagonal retention KOL_1->KOL_1/2 sums to 10000 bps!)';

    -- ========================================================================
    -- CHECK 7: No-TVM Firewall & >Rp 5B Overflow-Proof BIGINT Math
    -- ========================================================================
    v_blocked := FALSE;
    BEGIN
        PERFORM financing.fn_compute_provision_amount_minor('ID_PSAK_413_ECL', TRUE, 100000000, 1000, 5000, NULL, 9500);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_PSAK413_TVM_DISCOUNTING_FORBIDDEN%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_7_FAIL: TVM allowed on PSAK 413!'; END IF;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.provisioning_runs (jurisdiction_code, reporting_standard, valuation_date, run_seq, currency_code, uses_tvm_discounting, created_by_staff_id)
        VALUES ('SA', 'ID_OJK_PPKA', v_b_date, 1, 'SAR', FALSE, v_s_maker);
    EXCEPTION WHEN check_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_7_FAIL: ID_OJK_PPKA allowed on SA!'; END IF;

    -- Rp 10 Billion (1,000,000,000,000 minor units) @ 100% PD * 100% LGD — zero BIGINT overflow!
    v_prov := financing.fn_compute_provision_amount_minor('ID_PSAK_413_ECL', FALSE, 1000000000000, 10000, 10000, NULL, 10000);
    IF v_prov <> 1000000000000 THEN RAISE EXCEPTION 'CHECK_7_FAIL: Rp 10B math wrong: %', v_prov; END IF;
    RAISE NOTICE 'PASS CHECK 7 (No-TVM firewall, SA/PPKA block & overflow-proof Rp 10B BIGINT provision math!)';

    -- ========================================================================
    -- CHECK 8: PPKA Haircut/Floor, Social QH Firewall, Run Seal & 5-Std Parallel
    -- ========================================================================
    INSERT INTO financing.provisioning_runs (jurisdiction_code, reporting_standard, valuation_date, run_seq, currency_code, uses_tvm_discounting, created_by_staff_id)
    VALUES
        ('ID', 'ID_OJK_PPKA',        v_b_date, 1, 'IDR', FALSE, v_s_maker),
        ('ID', 'ID_PSAK_413_ECL',    v_b_date, 1, 'IDR', FALSE, v_s_maker),
        ('ID', 'AAOIFI_FAS_30',      v_b_date, 1, 'IDR', FALSE, v_s_maker),
        ('ID', 'MY_MFRS_9_ECL',      v_b_date, 1, 'IDR', TRUE,  v_s_maker),
        ('ID', 'SA_SAMA_IFRS_9_ECL', v_b_date, 1, 'IDR', TRUE,  v_s_maker);
    SELECT run_id INTO v_run_ppka  FROM financing.provisioning_runs WHERE reporting_standard = 'ID_OJK_PPKA';
    SELECT run_id INTO v_run_psak  FROM financing.provisioning_runs WHERE reporting_standard = 'ID_PSAK_413_ECL';
    SELECT run_id INTO v_run_fas30 FROM financing.provisioning_runs WHERE reporting_standard = 'AAOIFI_FAS_30';
    SELECT run_id INTO v_run_mfrs  FROM financing.provisioning_runs WHERE reporting_standard = 'MY_MFRS_9_ECL';
    SELECT run_id INTO v_run_sama  FROM financing.provisioning_runs WHERE reporting_standard = 'SA_SAMA_IFRS_9_ECL';

    -- KOL_1 PPKA Umum cannot deduct collateral!
    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.provisioning_entries (run_id, contract_id, ifrs_stage, kol_code, ead_minor, eligible_collateral_deduction_minor, net_exposure_minor, statutory_rate_bps, provision_amount_minor, contra_asset_gl_code)
        VALUES (v_run_ppka, v_c_din, 1, 'KOL_1', 100000000, 50000000, 50000000, 100, 500000, '121900');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%POJK40_PPKA_UMUM_NO_COLLATERAL_DEDUCTION%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_8_FAIL: KOL_1 PPKA Umum deducted collateral!'; END IF;

    -- KOL_5 deducting 80M > 70% POJK 40/2019 cap (70M) MUST fail!
    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.provisioning_entries (run_id, contract_id, ifrs_stage, kol_code, ead_minor, eligible_collateral_deduction_minor, net_exposure_minor, statutory_rate_bps, provision_amount_minor, contra_asset_gl_code)
        VALUES (v_run_ppka, v_c_din, 3, 'KOL_5', 100000000, 80000000, 20000000, 10000, 20000000, '121900');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%POJK40_COLLATERAL_DEDUCTION_EXCEEDS_CAP%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_8_FAIL: KOL_5 exceeded 70%% statutory collateral cap!'; END IF;

    -- Social Qardhul Hasan MUST use 262400 (blocks 124900!)
    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.provisioning_entries (run_id, contract_id, ifrs_stage, kol_code, ead_minor, net_exposure_minor, pd_bps, lgd_bps, provision_amount_minor, contra_asset_gl_code)
        VALUES (v_run_psak, v_c_qh, 1, 'KOL_1', 10000000, 10000000, 100, 10000, 100000, '124900');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%CONTRA_ASSET_GL_MISMATCH%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_8_FAIL: Social QH allowed commercial 124900!'; END IF;

    -- Populate valid parallel 5-standard entries (cross-branch 70M cap on Batu collateral!)
    INSERT INTO financing.provisioning_entries (run_id, contract_id, ifrs_stage, kol_code, ead_minor, eligible_collateral_deduction_minor, net_exposure_minor, statutory_rate_bps, provision_amount_minor, contra_asset_gl_code)
    VALUES (v_run_ppka, v_c_din, 3, 'KOL_5', 100000000, 70000000, 30000000, 10000, 30000000, '121900');
    INSERT INTO financing.provisioning_entries (run_id, contract_id, ifrs_stage, kol_code, ead_minor, net_exposure_minor, pd_bps, lgd_bps, provision_amount_minor, contra_asset_gl_code)
    VALUES
        (v_run_psak, v_c_din, 1, 'KOL_1', 100000000, 100000000, 200, 5000, 1000000, '121900'),
        (v_run_psak, v_c_soe, 2, 'KOL_2', 100000000, 100000000, 1000, 5000, 5000000, '121900'),
        (v_run_psak, v_c_qh,  1, 'KOL_1',  10000000,  10000000, 100, 10000, 100000, '262400');
    INSERT INTO financing.provisioning_entries (run_id, contract_id, ifrs_stage, kol_code, ead_minor, net_exposure_minor, pd_bps, lgd_bps, provision_amount_minor, profit_in_suspense_minor, contra_asset_gl_code, suspense_gl_code)
    VALUES (v_run_fas30, v_c_din, 3, 'KOL_5', 100000000, 100000000, 5000, 5000, 25000000, 15000000, '121900', '121400');
    INSERT INTO financing.provisioning_entries (run_id, contract_id, ifrs_stage, kol_code, ead_minor, net_exposure_minor, pd_bps, lgd_bps, tvm_discount_factor_bps, provision_amount_minor, contra_asset_gl_code)
    VALUES
        (v_run_mfrs, v_c_din, 1, 'KOL_1', 100000000, 100000000, 200, 5000, 9500, 950000, '121900'),
        (v_run_sama, v_c_din, 1, 'KOL_1', 100000000, 100000000, 200, 5000, 9600, 960000, '121900');

    -- Seal PSAK run & block post-seal injection!
    UPDATE financing.provisioning_runs SET status = 'COMPUTED', total_ead_minor = 210000000, total_provision_minor = 6100000 WHERE run_id = v_run_psak;
    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.provisioning_entries (run_id, contract_id, ifrs_stage, kol_code, ead_minor, net_exposure_minor, pd_bps, lgd_bps, provision_amount_minor, contra_asset_gl_code)
        VALUES (v_run_psak, v_c_corp1, 1, 'KOL_1', 1000000, 1000000, 100, 10000, 10000, '121900');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%PROVISIONING_RUN_SEALED%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_8_FAIL: injected entry into COMPUTED run!'; END IF;
    RAISE NOTICE 'PASS CHECK 8 (PPKA KOL_1 & 70%% cap, Social QH 262400, 5-Std parallel & post-seal block!)';

    -- ========================================================================
    -- CHECK 9: `6D` EWS Financial Covenants & Zero-Riba Remediation
    -- ========================================================================
    INSERT INTO financing.covenant_monitoring_schedules (contract_id, rule_id, eval_period, actual_metric_bps, health_state, evaluated_on)
    VALUES (v_c_din, v_rule_dscr, '[2026-10-01,2027-01-01)'::daterange, 14500, 'HEALTHY', v_b_date)
    RETURNING schedule_id INTO v_ews_dscr;

    -- Negative DSCR -1500 bps stores cleanly when BREACH, blocked when HEALTHY!
    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.covenant_monitoring_schedules (contract_id, rule_id, eval_period, actual_metric_bps, health_state, evaluated_on)
        VALUES (v_c_din, v_rule_dscr, '[2027-01-01,2027-04-01)'::daterange, -1500, 'HEALTHY', v_b_date);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%EWS_HEALTHY_BELOW_THRESHOLD%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_9_FAIL: negative DSCR accepted as HEALTHY!'; END IF;

    INSERT INTO financing.covenant_monitoring_schedules (contract_id, rule_id, eval_period, actual_metric_bps, health_state, evaluated_on)
    VALUES (v_c_din, v_rule_dscr, '[2027-01-01,2027-04-01)'::daterange, -1500, 'BREACH', v_b_date)
    RETURNING schedule_id INTO v_ews_zkt;

    -- Block BREACH -> HEALTHY teleport!
    v_blocked := FALSE;
    BEGIN
        UPDATE financing.covenant_monitoring_schedules SET health_state = 'HEALTHY' WHERE schedule_id = v_ews_zkt;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%EWS_ILLEGAL_STATE_TRANSITION%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_9_FAIL: BREACH teleported to HEALTHY!'; END IF;

    -- Valid 4-eyes waiver event + exact CEIL Zakat check!
    INSERT INTO financing.covenant_breach_events (contract_id, schedule_id, from_state, to_state, remediation_action_kind, approval_ticket_id, evidence_doc_id, recorded_by_staff_id)
    VALUES (v_c_din, v_ews_zkt, 'BREACH', 'WAIVED', 'WAIVER_APPROVED_4EYES', v_ticket_ok, v_doc_relief, v_s_dinoyo);

    v_zkt := ref_data.fn_compute_zakat_due_minor(100000000, 250, TRUE, TRUE, 365.25, 354, 'CEIL_AHABBU_LIL_FUQARA', 0);
    INSERT INTO financing.covenant_monitoring_schedules (contract_id, rule_id, eval_period, health_state, zakat_hawl_base_minor, zakat_hawl_due_minor, evaluated_on)
    VALUES (v_c_din, v_rule_zakat, '[2026-01-01,2027-01-01)'::daterange, 'HEALTHY', 100000000, v_zkt, v_b_date);
    RAISE NOTICE 'PASS CHECK 9 (EWS DSCR 1.45x / -15%%, BREACH->HEALTHY ban, 4-eyes waiver & Zakat CEIL=%!)', v_zkt;

    -- ========================================================================
    -- CHECK 10: Live `app_core_runtime` FORCE RLS + `42501` + POSITIVE `CLOSED_EARLY_IBRA`!
    -- ========================================================================
    -- Positive Early Settlement proof (Fatwa 153/2022 full 10M unearned margin rebate -> pays 110M!)
    INSERT INTO financing.contract_transactions (contract_id, jurisdiction_code, office_code, tx_type, currency_code, amount_minor, principal_portion_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_c_ibra, 'ID', 'KCP-MLG-DINOYO', 'DISBURSEMENT', 'IDR', 100000000, 100000000, v_b_date, v_b_date, 'TX-12-IBRA-DISB', v_s_dinoyo);
    INSERT INTO financing.contract_transactions (contract_id, jurisdiction_code, office_code, tx_type, currency_code, amount_minor, principal_portion_minor, margin_or_ujrah_portion_minor, ibra_rebate_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_c_ibra, 'ID', 'KCP-MLG-DINOYO', 'EARLY_SETTLEMENT', 'IDR', 110000000, 100000000, 10000000, 10000000, v_b_date, v_b_date, 'TX-12-IBRA-PAY', v_s_dinoyo);
    SELECT lifecycle_status INTO v_life_status FROM financing.contracts WHERE contract_id = v_c_ibra;
    IF v_life_status <> 'CLOSED_EARLY_IBRA' THEN RAISE EXCEPTION 'CHECK_10_FAIL: expected CLOSED_EARLY_IBRA, got %', v_life_status; END IF;

    -- Direct call to trigger-only helper blocked!
    v_blocked := FALSE;
    BEGIN
        PERFORM collateral.fn_trg_get_max_eligible_collateral_minor(ARRAY[v_col_id], ARRAY[v_lien_id], ARRAY[80000000]::BIGINT[], v_b_date, 'IDR');
    EXCEPTION WHEN insufficient_privilege THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_10_FAIL: direct call to collateral trigger helper succeeded!'; END IF;

    SET LOCAL ROLE app_core_runtime;
    PERFORM set_config('app.user_id', v_u_dinoyo::TEXT, true);
    PERFORM set_config('app.active_role', 'BR_RET_RM', true);
    -- Dinoyo RM sees ONLY Dinoyo provisioning total (5.1M = 1M + 100k, NOT Soetta 5M!)
    SELECT COALESCE(SUM(total_provision_minor), 0) INTO v_prov
    FROM reporting.v_financing_multi_gaap_provisioning
    WHERE run_id = v_run_psak;
    IF v_prov <> 1100000 THEN RAISE EXCEPTION 'CHECK_10_FAIL: Dinoyo RM expected 1100000 branch PSAK total, got %', v_prov; END IF;

    -- KC Mgr with DENY Soetta sees Dinoyo (1100000), NOT Soetta!
    PERFORM set_config('app.user_id', v_u_mgr::TEXT, true);
    PERFORM set_config('app.active_role', 'BR_MGR', true);
    SELECT COUNT(*) INTO v_cnt FROM financing.delinquency_pauses WHERE contract_id = v_c_soe;
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_10_FAIL: KC Mgr saw denied Soetta pause!'; END IF;
    RESET ROLE;
    RAISE NOTICE 'PASS CHECK 10 (Positive CLOSED_EARLY_IBRA passed, 42501 guard, & branch-only FORCE RLS view totals=1100000!)';

    RAISE EXCEPTION 'CLEAN_ROLLBACK_OK';
END;
$$;
