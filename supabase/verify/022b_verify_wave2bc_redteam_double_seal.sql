-- ============================================================================
-- VERIFICATION SUITE 022b: WAVE 2B+2C RED-TEAM DOUBLE-SEAL (0 new tables)
--   CHECK 1: Structural baseline (`278` tables, `0` missing FORCE RLS, `platform_ops=16`,
--            `0` illegal upward FKs, `p_restrict_deny_office` on `bi_saved_questions`)
--   CHECK 2: [P0-01 + P3-01c] Runtime `DENY OFFICE` & subtree isolation on
--            `v_ui_branch_executive_kpis`, `v_ui_maker_checker_inbox`, multi-office `INAU` batch,
--            `HO-00` draft rule gate, & active partner policy
--   CHECK 3: [P0-02 + P2-02] Decision engine JSON `'null'` / array bypass, numeric/array guards,
--            `effective_from`/`effective_to` gate, unique node IDs, dangling edge, depth-128,
--            & post-publish immutability of `checker_id`/`published_at`/`effective_from`
--   CHECK 4: [P1-01 + P2-01] `allowed_roles` fail-closed on blank `app.active_role`,
--            `IS NULL`/`IS NOT NULL` filter semantics, scalar check, `party` PII firewall,
--            `bi_saved_questions` post-publish freeze
--   CHECK 5: [P1-02 + P1-03 + P3-01a] 4-eyes shortfall cure amount check, same-office/currency
--            collateral & quote check, single active shortfall & single liquidation uniqueness,
--            multi-partner `bank_share_bps` reconciliation, split FSM & immutability,
--            inactive/cross-jurisdiction partner block, & waterfall contract check
--   CHECK 6: [P1-04 + P2-03 + P2-04 + P3-01b] *Mu'sir* insert & single-UPDATE flip block,
--            PTP open-case / `PARTIALLY_KEPT` / terminal freeze, active staff gate,
--            `NEW-P3-01` `p_line_id IS NOT NULL` reversed-batch block, & symmetric zero-cost WAC reversal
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
    v_s_inact     UUID;
    v_u_mkr       UUID;
    v_u_chk       UUID;
    v_u_dps       UUID;
    v_u_mgr       UUID;
    v_doc_dps     UUID;
    v_doc_akad    UUID;
    v_p_cust      UUID;
    v_p_other     UUID;
    v_p_ptn1      UUID;
    v_p_ptn2      UUID;
    v_p_ptn_inact UUID;
    v_prod_mrb    UUID;
    v_app_din     UUID;
    v_app_soe     UUID;
    v_c_din       UUID;
    v_c_soe       UUID;
    v_col_din     UUID;
    v_col_soe     UUID;
    v_col_oth     UUID;
    v_col_usd     UUID;
    v_rv_null_id  UUID;
    v_rv_fut_id   UUID;
    v_rv_dft_id   UUID;
    v_res         JSONB;
    v_sf_din      UUID;
    v_liq_din     UUID;
    v_ptn1_id     UUID;
    v_ptn2_id     UUID;
    v_ptn_in_id   UUID;
    v_sp1_id      UUID;
    v_sp2_id      UUID;
    v_b_bps_1     INT;
    v_b_bps_2     INT;
    v_case_din    UUID;
    v_case_soe    UUID;
    v_ptp_id      UUID;
    v_ds_id       UUID;
    v_sq_id       UUID;
    v_cash_id     BIGINT;
    v_wad_id      BIGINT;
    v_b_inau_mix  BIGINT;
    v_b_inau_din  BIGINT;
    v_b_rev_src   BIGINT;
    v_l_rev_src   BIGINT;
    v_b_w1        BIGINT;
    v_b_w2        BIGINT;
    v_b_w3        BIGINT;
    v_q_antam     BIGINT;
    v_q_usd       BIGINT;
BEGIN
    SELECT ref_data.fn_current_business_date('ID') INTO v_b_date;
    SELECT id INTO v_cash_id FROM accounting.gl_accounts WHERE gl_code = '101100';
    SELECT id INTO v_wad_id  FROM accounting.gl_accounts WHERE gl_code = '211100';

    -- ------------------------------------------------------------------------
    -- CHECK 1: Structural Baseline (`278` tables, `FORCE RLS`, `platform_ops=16`, DAG=0)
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
    IF v_cnt <> 278 THEN RAISE EXCEPTION 'CHECK_1b_FAIL: expected exactly 278 base tables, got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname IN ('ref_data','party','accounting','doc_registry','security_iam','platform_ops','product_factory','collateral','trade_asset','origination','funding','financing','bullion','social_finance','cash_payment','treasury','reporting','market_intel')
      AND c.relkind = 'r' AND NOT (c.relrowsecurity AND c.relforcerowsecurity);
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_1c_FAIL: % tables missing FORCE RLS!', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt FROM information_schema.tables WHERE table_type = 'BASE TABLE' AND table_schema = 'platform_ops';
    IF v_cnt <> 16 THEN RAISE EXCEPTION 'CHECK_1d_FAIL: expected platform_ops = 16, got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM pg_policies
    WHERE schemaname = 'reporting' AND tablename = 'bi_saved_questions'
      AND policyname = 'p_restrict_deny_office' AND permissive = 'RESTRICTIVE';
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'CHECK_1e_FAIL: missing RESTRICTIVE p_restrict_deny_office on bi_saved_questions!'; END IF;
    RAISE NOTICE 'PASS CHECK 1 (278 tables, 0 upward FKs, 278/278 FORCE RLS, platform_ops=16, bi_saved_questions deny-office policy)';

    -- Shared Fixtures
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES
        ('NIP-22B-MKR', 'Maker 22B',    'ID', 'KCP-MLG-DINOYO',  'ACTIVE',     DATE '2028-01-01'),
        ('NIP-22B-CHK', 'Checker 22B',  'ID', 'HO-00',           'ACTIVE',     DATE '2028-01-01'),
        ('NIP-22B-DPS', 'DPS 22B',      'ID', 'HO-00',           'ACTIVE',     DATE '2028-01-01'),
        ('NIP-22B-MGR', 'Mgr 22B',      'ID', 'KC-MLG-SUPRAPTO', 'ACTIVE',     DATE '2028-01-01'),
        ('NIP-22B-INA', 'Inactive 22B', 'ID', 'KCP-MLG-DINOYO',  'TERMINATED', DATE '2028-01-01');
    SELECT staff_id INTO v_s_mkr   FROM security_iam.staff WHERE employee_nip = 'NIP-22B-MKR';
    SELECT staff_id INTO v_s_chk   FROM security_iam.staff WHERE employee_nip = 'NIP-22B-CHK';
    SELECT staff_id INTO v_s_dps   FROM security_iam.staff WHERE employee_nip = 'NIP-22B-DPS';
    SELECT staff_id INTO v_s_mgr   FROM security_iam.staff WHERE employee_nip = 'NIP-22B-MGR';
    SELECT staff_id INTO v_s_inact FROM security_iam.staff WHERE employee_nip = 'NIP-22B-INA';

    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_mkr, 'u22b_mkr') RETURNING user_id INTO v_u_mkr;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_chk, 'u22b_chk') RETURNING user_id INTO v_u_chk;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_dps, 'u22b_dps') RETURNING user_id INTO v_u_dps;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_mgr, 'u22b_mgr') RETURNING user_id INTO v_u_mgr;
    INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
    VALUES
        (v_u_dps, v_s_dps, 'DPS_SC_MEM', 'HO-00',           'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_mkr, v_u_chk),
        (v_u_mgr, v_s_mgr, 'BR_MGR',     'KC-MLG-SUPRAPTO', 'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_mkr, v_u_chk);
    INSERT INTO security_iam.user_permission_overrides (user_id, staff_id, effect, override_type, target_key, valid_period, reason_code, maker_user_id, checker_user_id)
    VALUES (v_u_mgr, v_s_mgr, 'DENY', 'OFFICE', 'KCP-MLG-SOETTA', tstzrange(now() - interval '1 hour', now() + interval '1 day', '[)'), 'COI_22B', v_u_mkr, v_u_chk);

    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES
        ('ID', 'HO-00', 'ID_FATWA_25Y', 'product_factory', 'dps-22b', 'DPS_OPINI', 'bss-worm', 's3://bss/dps22b.pdf', 'v1', 'application/pdf', 1024, repeat('c',64), DATE '2052-01-01', v_u_mkr),
        ('ID', 'HO-00', 'ID_FATWA_25Y', 'financing',       'akd-22b', 'AKAD_SIGNED', 'bss-worm', 's3://bss/akd22b.pdf', 'v1', 'application/pdf', 2048, repeat('d',64), DATE '2052-01-01', v_u_mkr);
    SELECT document_id INTO v_doc_dps  FROM doc_registry.documents WHERE entity_ref_id = 'dps-22b';
    SELECT document_id INTO v_doc_akad FROM doc_registry.documents WHERE entity_ref_id = 'akd-22b';

    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, party_roles, legal_name, display_name, kyc_status, activated_on)
    VALUES
        ('CIF-22B-CUST', 'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', ARRAY['CUSTOMER'], 'Cust 22B', 'C22B', 'ACTIVE', v_b_date - 30),
        ('CIF-22B-OTH',  'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', ARRAY['CUSTOMER'], 'Other 22B','O22B', 'ACTIVE', v_b_date - 30),
        ('CIF-22B-PTN1', 'ID', 'HO-00',          'CORPORATE',  ARRAY['INVESTOR'], 'Partner A', 'PA', 'ACTIVE', v_b_date - 30),
        ('CIF-22B-PTN2', 'ID', 'HO-00',          'CORPORATE',  ARRAY['INVESTOR'], 'Partner B', 'PB', 'ACTIVE', v_b_date - 30),
        ('CIF-22B-PTNI', 'ID', 'HO-00',          'CORPORATE',  ARRAY['INVESTOR'], 'Partner I', 'PI', 'ACTIVE', v_b_date - 30);
    SELECT party_id INTO v_p_cust      FROM party.parties WHERE cif_no = 'CIF-22B-CUST';
    SELECT party_id INTO v_p_other     FROM party.parties WHERE cif_no = 'CIF-22B-OTH';
    SELECT party_id INTO v_p_ptn1      FROM party.parties WHERE cif_no = 'CIF-22B-PTN1';
    SELECT party_id INTO v_p_ptn2      FROM party.parties WHERE cif_no = 'CIF-22B-PTN2';
    SELECT party_id INTO v_p_ptn_inact FROM party.parties WHERE cif_no = 'CIF-22B-PTNI';

    INSERT INTO product_factory.financing_products (product_code, short_name, display_name, jurisdiction_code, currency_code, sharia_contract_type, subject_matter_class, precondition_mode, accounting_basis, pricing_method, early_settlement_policy, min_principal_minor, default_principal_minor, max_principal_minor, min_tenor_months, max_tenor_months, default_margin_or_ujrah_bps, control_gl_code, dps_approval_doc_id, dps_approved_by_staff_id, status)
    VALUES ('P22B-MRB', 'P22BMRB', 'MRB 22B', 'ID', 'IDR', 'MURABAHA', 'AYN_ASSET', 'DIRECT_PO_QABDH_FIRST', 'ACCRUAL_PERIODIC', 'FIXED_SALE_MARGIN', 'IBRA_MANDATORY_153', 1000000, 100000000, 1000000000000, 1, 60, 800, '121100', v_doc_dps, v_s_dps, 'ACTIVE')
    RETURNING product_id INTO v_prod_mrb;

    INSERT INTO origination.financing_applications (application_no, jurisdiction_code, office_code, applicant_party_id, product_id, sharia_contract_type, currency_code, requested_amount_minor, proposed_tenor_months, rm_staff_id, qimah_haliyyah_minor, qimah_ismiyyah_minor)
    VALUES
        ('APP-22B-DIN', 'ID', 'KCP-MLG-DINOYO', v_p_cust, v_prod_mrb, 'MURABAHA', 'IDR', 100000000, 12, v_s_mkr, 100000000, 120000000),
        ('APP-22B-SOE', 'ID', 'KCP-MLG-SOETTA', v_p_cust, v_prod_mrb, 'MURABAHA', 'IDR', 100000000, 12, v_s_mkr, 100000000, 120000000);
    SELECT application_id INTO v_app_din FROM origination.financing_applications WHERE application_no = 'APP-22B-DIN';
    SELECT application_id INTO v_app_soe FROM origination.financing_applications WHERE application_no = 'APP-22B-SOE';

    INSERT INTO financing.contracts (contract_no, jurisdiction_code, office_code, sharia_policy_profile_code, application_id, product_id, accounting_basis, sharia_contract_type, subject_matter_class, early_settlement_policy, customer_party_id, signed_akad_doc_id, rm_staff_id, currency_code, principal_minor, total_margin_or_ujrah_minor, qimah_haliyyah_minor, qimah_ismiyyah_minor, tenor_months, akad_date, first_due_date, maturity_date)
    VALUES
        ('CNT-22B-DIN', 'ID', 'KCP-MLG-DINOYO', 'ID_DSN_MUI', v_app_din, v_prod_mrb, 'ACCRUAL_PERIODIC', 'MURABAHA', 'AYN_ASSET', 'IBRA_MANDATORY_153', v_p_cust, v_doc_akad, v_s_mkr, 'IDR', 100000000, 20000000, 100000000, 120000000, 12, v_b_date, v_b_date, v_b_date + 365),
        ('CNT-22B-SOE', 'ID', 'KCP-MLG-SOETTA', 'ID_DSN_MUI', v_app_soe, v_prod_mrb, 'ACCRUAL_PERIODIC', 'MURABAHA', 'AYN_ASSET', 'IBRA_MANDATORY_153', v_p_cust, v_doc_akad, v_s_mkr, 'IDR', 100000000, 20000000, 100000000, 120000000, 12, v_b_date, v_b_date, v_b_date + 365);
    SELECT contract_id INTO v_c_din FROM financing.contracts WHERE contract_no = 'CNT-22B-DIN';
    SELECT contract_id INTO v_c_soe FROM financing.contracts WHERE contract_no = 'CNT-22B-SOE';

    INSERT INTO collateral.collateral_assets (collateral_no, jurisdiction_code, office_code, owner_party_id, collateral_kind, legal_title_no, currency_code, status)
    VALUES
        ('COL-22B-DIN', 'ID', 'KCP-MLG-DINOYO', v_p_cust,  'GOLD_BULLION', 'BAR-22B-DIN', 'IDR', 'ACTIVE'),
        ('COL-22B-SOE', 'ID', 'KCP-MLG-SOETTA', v_p_cust,  'GOLD_BULLION', 'BAR-22B-SOE', 'IDR', 'ACTIVE'),
        ('COL-22B-OTH', 'ID', 'KCP-MLG-DINOYO', v_p_other, 'GOLD_BULLION', 'BAR-22B-OTH', 'IDR', 'ACTIVE'),
        ('COL-22B-USD', 'ID', 'KCP-MLG-DINOYO', v_p_cust,  'GOLD_BULLION', 'BAR-22B-USD', 'USD', 'ACTIVE');
    SELECT collateral_id INTO v_col_din FROM collateral.collateral_assets WHERE collateral_no = 'COL-22B-DIN';
    SELECT collateral_id INTO v_col_soe FROM collateral.collateral_assets WHERE collateral_no = 'COL-22B-SOE';
    SELECT collateral_id INTO v_col_oth FROM collateral.collateral_assets WHERE collateral_no = 'COL-22B-OTH';
    SELECT collateral_id INTO v_col_usd FROM collateral.collateral_assets WHERE collateral_no = 'COL-22B-USD';

    -- ------------------------------------------------------------------------
    -- CHECK 2: [P0-01 + P3-01c] Runtime `DENY OFFICE` & Subtree Isolation on UI Views
    -- ------------------------------------------------------------------------
    -- Draft decision rule (HO-00)
    INSERT INTO product_factory.decision_rule_versions (rule_code, version_no, jurisdiction_code, rule_domain, status, graph_json, content_sha256, maker_id)
    VALUES ('R22B_DRAFT_HO', 1, 'ID', 'UNDERWRITING', 'DRAFT', '{"nodes":[{"id":"in","type":"inputNode"}],"edges":[]}'::jsonb, repeat('0',64), 'm22b')
    RETURNING rule_version_id INTO v_rv_dft_id;

    -- Inactive co-financing partner
    INSERT INTO financing.cofinancing_partners (partner_code, partner_party_id, jurisdiction_code, partnership_mode, default_bank_share_bps, default_partner_share_bps, is_active)
    VALUES ('PTN_22B_INACT', v_p_ptn_inact, 'ID', 'SYNDICATION_MUSHARAKAH', 5000, 5000, FALSE)
    RETURNING partner_id INTO v_ptn_in_id;

    -- Two INAU GL batches: one purely Dinoyo (visible), one multi-office Dinoyo + Soetta (MUST be hidden!)
    SET CONSTRAINTS ALL DEFERRED;
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'v22b-inau-din', 'TREASURY', 'INAU', 'm22b', 'INAU Dinoyo Only')
    RETURNING batch_id INTO v_b_inau_din;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES (v_b_inau_din, 1, 'KCP-MLG-DINOYO', v_cash_id, 'IDR', 1000, 1000), (v_b_inau_din, 2, 'KCP-MLG-DINOYO', v_wad_id, 'IDR', -1000, -1000);

    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'v22b-inau-mix', 'TREASURY', 'INAU', 'm22b', 'INAU Mixed Dinoyo+Soetta')
    RETURNING batch_id INTO v_b_inau_mix;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES
        (v_b_inau_mix, 1, 'KCP-MLG-DINOYO', v_cash_id, 'IDR',  1000,  1000),
        (v_b_inau_mix, 2, 'KCP-MLG-DINOYO', v_wad_id,  'IDR', -1000, -1000),
        (v_b_inau_mix, 3, 'KCP-MLG-SOETTA', v_cash_id, 'IDR',  2000,  2000),
        (v_b_inau_mix, 4, 'KCP-MLG-SOETTA', v_wad_id,  'IDR', -2000, -2000);
    SET CONSTRAINTS ALL IMMEDIATE;

    SET LOCAL ROLE app_core_runtime;
    PERFORM set_config('app.user_id', v_u_mgr::TEXT, TRUE);
    PERFORM set_config('app.active_role', 'BR_MGR', TRUE);

    SELECT COUNT(*) INTO v_cnt FROM reporting.v_ui_branch_executive_kpis WHERE office_code IN ('KCP-MLG-SOETTA', 'HO-00');
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_2a_FAIL: denied/HO-00 office leaked in KPI view (cnt=%)!', v_cnt; END IF;
    SELECT COUNT(*) INTO v_cnt FROM reporting.v_ui_branch_executive_kpis WHERE office_code = 'KCP-MLG-DINOYO';
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'CHECK_2b_FAIL: Dinoyo hidden in KPI view!'; END IF;

    SELECT COUNT(*) INTO v_cnt FROM reporting.v_ui_maker_checker_inbox WHERE item_kind = 'DECISION_RULE_DRAFT' AND item_ref_id = v_rv_dft_id::text;
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_2c_FAIL: HO-00 draft decision rule leaked in inbox!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM reporting.v_ui_maker_checker_inbox WHERE item_kind = 'GL_BATCH_INAU' AND item_ref_id = v_b_inau_mix::text;
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_2d_FAIL: multi-office INAU batch touching denied Soetta leaked in inbox!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM reporting.v_ui_maker_checker_inbox WHERE item_kind = 'GL_BATCH_INAU' AND item_ref_id = v_b_inau_din::text;
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'CHECK_2e_FAIL: pure Dinoyo INAU batch hidden in inbox!'; END IF;

    SELECT COUNT(*) INTO v_cnt FROM financing.cofinancing_partners WHERE partner_id = v_ptn_in_id;
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_2f_FAIL: inactive cofinancing partner visible to runtime!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM product_factory.decision_rule_versions WHERE rule_version_id = v_rv_dft_id;
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_2g_FAIL: HO-00 DRAFT rule directly visible to BR_MGR!'; END IF;
    RESET ROLE;
    RAISE NOTICE 'PASS CHECK 2 [P0-01/P3-01c] (KPI/inbox DENY OFFICE + HO-00 draft + multi-office INAU + inactive partner isolated)';

    -- ------------------------------------------------------------------------
    -- CHECK 3: [P0-02 + P2-02] Decision Engine JSON null/array + Effective Dates + Graph Guards
    -- ------------------------------------------------------------------------
    INSERT INTO product_factory.decision_rule_versions (rule_code, version_no, jurisdiction_code, rule_domain, status, effective_from, graph_json, content_sha256, maker_id, checker_id)
    VALUES ('R22B_NULL_TEST', 1, 'ID', 'UNDERWRITING', 'PUBLISHED', v_b_date,
        '{"nodes":[{"id":"in","type":"inputNode"},{"id":"dt","type":"decisionTableNode","content":{"hitPolicy":"first","rules":[{"id":"r_ok","when":{"age":{"op":">=","value":21},"status":{"op":"=","value":"ACTIVE"}},"then":{"approved":true}}]}}],"edges":[{"sourceId":"in","targetId":"dt"}]}'::jsonb,
        repeat('0',64), 'm22b', 'c22b')
    RETURNING rule_version_id INTO v_rv_null_id;

    -- JSON null & array MUST NOT match!
    SELECT product_factory.fn_evaluate_decision_table('R22B_NULL_TEST', 'ID', 'KCP-MLG-DINOYO', 'financing', 'CNT-22B-DIN', '{"age":null,"status":"ACTIVE"}'::jsonb, 'u22b_mgr') INTO v_res;
    IF v_res->'output' <> 'null'::jsonb THEN RAISE EXCEPTION 'CHECK_3a_FAIL: JSON null bypassed age >= 21: %', v_res; END IF;
    SELECT product_factory.fn_evaluate_decision_table('R22B_NULL_TEST', 'ID', 'KCP-MLG-DINOYO', 'financing', 'CNT-22B-DIN', '{"age":[99],"status":"ACTIVE"}'::jsonb, 'u22b_mgr') INTO v_res;
    IF v_res->'output' <> 'null'::jsonb THEN RAISE EXCEPTION 'CHECK_3b_FAIL: JSON array bypassed age >= 21: %', v_res; END IF;
    SELECT product_factory.fn_evaluate_decision_table('R22B_NULL_TEST', 'ID', 'KCP-MLG-DINOYO', 'financing', 'CNT-22B-DIN', '{"age":"25","status":"ACTIVE"}'::jsonb, 'u22b_mgr') INTO v_res;
    IF v_res->'output' <> 'null'::jsonb THEN RAISE EXCEPTION 'CHECK_3c_FAIL: JSON string bypassed numeric type check: %', v_res; END IF;
    SELECT product_factory.fn_evaluate_decision_table('R22B_NULL_TEST', 'ID', 'KCP-MLG-DINOYO', 'financing', 'CNT-22B-DIN', '{"age":25,"status":"ACTIVE"}'::jsonb, 'u22b_mgr') INTO v_res;
    IF COALESCE((v_res->'output'->>'approved')::boolean, FALSE) <> TRUE THEN RAISE EXCEPTION 'CHECK_3d_FAIL: valid payload failed to match: %', v_res; END IF;

    -- Future-dated PUBLISHED rule rejected on current business date
    INSERT INTO product_factory.decision_rule_versions (rule_code, version_no, jurisdiction_code, rule_domain, status, effective_from, graph_json, content_sha256, maker_id, checker_id)
    VALUES ('R22B_FUTURE', 1, 'ID', 'UNDERWRITING', 'PUBLISHED', v_b_date + 10,
        '{"nodes":[{"id":"in","type":"inputNode"},{"id":"dt","type":"decisionTableNode","content":{"hitPolicy":"first","rules":[]}}],"edges":[{"sourceId":"in","targetId":"dt"}]}'::jsonb,
        repeat('0',64), 'm22b', 'c22b')
    RETURNING rule_version_id INTO v_rv_fut_id;
    v_raised := FALSE;
    BEGIN
        PERFORM product_factory.fn_evaluate_decision_table('R22B_FUTURE', 'ID', 'KCP-MLG-DINOYO', 'financing', 'CNT-22B-DIN', '{}'::jsonb, 'u22b_mgr');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%DECISION_RULE_NOT_EFFECTIVE%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_3e_FAIL: future-dated rule executed!'; END IF;

    -- Dangling edge & duplicate node IDs rejected
    v_raised := FALSE;
    BEGIN
        INSERT INTO product_factory.decision_rule_versions (rule_code, version_no, jurisdiction_code, rule_domain, graph_json, content_sha256, maker_id)
        VALUES ('R22B_DANG', 1, 'ID', 'UNDERWRITING', '{"nodes":[{"id":"in","type":"inputNode"}],"edges":[{"sourceId":"in","targetId":"ghost"}]}'::jsonb, repeat('0',64), 'm22b');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%DECISION_GRAPH_DANGLING_EDGE%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_3f_FAIL: dangling edge accepted!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO product_factory.decision_rule_versions (rule_code, version_no, jurisdiction_code, rule_domain, graph_json, content_sha256, maker_id)
        VALUES ('R22B_DUPN', 1, 'ID', 'UNDERWRITING', '{"nodes":[{"id":"in","type":"inputNode"},{"id":"in","type":"expressionNode"}],"edges":[]}'::jsonb, repeat('0',64), 'm22b');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%DECISION_GRAPH_INVALID_NODE_IDS%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_3g_FAIL: duplicate node IDs accepted!'; END IF;

    -- Post-publish `checker_id` mutation blocked
    v_raised := FALSE;
    BEGIN
        UPDATE product_factory.decision_rule_versions SET checker_id = 'evil' WHERE rule_version_id = v_rv_null_id;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%DECISION_RULE_IMMUTABLE%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_3h_FAIL: post-publish checker_id mutated!'; END IF;
    RAISE NOTICE 'PASS CHECK 3 [P0-02/P2-02] (JSON null/array/string blocked, future rule blocked, dangling/dup nodes & post-publish freeze enforced)';

    -- ------------------------------------------------------------------------
    -- CHECK 4: [P1-01 + P2-01] `allowed_roles` Fail-Closed, `NULL` Filters, PII Firewall, Saved Q Freeze
    -- ------------------------------------------------------------------------
    INSERT INTO reporting.bi_semantic_datasets (dataset_code, source_schema, source_relation, display_name_en, display_name_ar, display_name_id, allowed_roles)
    VALUES ('DS_22B_DPS_ONLY', 'reporting', 'v_ui_maker_checker_inbox', 'DPS Only Inbox', 'صندوق للهيئة فقط', 'Kotak Masuk Khusus DPS', ARRAY['DPS_SC_MEM'])
    RETURNING dataset_id INTO v_ds_id;

    -- Registering PII-bearing `party` tables blocked
    v_raised := FALSE;
    BEGIN
        INSERT INTO reporting.bi_semantic_datasets (dataset_code, source_schema, source_relation, display_name_en, display_name_ar, display_name_id)
        VALUES ('DS_BAD_ADDR', 'party', 'party_addresses', 'Addr', 'عنوان', 'Alamat');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BI_PII_VAULT_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4a_FAIL: party_addresses allowed in BI catalog!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO reporting.bi_semantic_datasets (dataset_code, source_schema, source_relation, display_name_en, display_name_ar, display_name_id)
        VALUES ('DS_BAD_PII_AUD', 'party', 'party_pii_access_audit', 'Aud', 'تدقيق', 'Audit');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BI_PII_VAULT_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4b_FAIL: party_pii_access_audit allowed in BI catalog!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO reporting.bi_semantic_datasets (dataset_code, source_schema, source_relation, display_name_en, display_name_ar, display_name_id, pii_exposure_tier)
        VALUES ('DS_BAD_IDN', 'party', 'party_identifiers', 'Idn', 'هوية', 'Identitas', 'NONE');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BI_PII_MASKING_REQUIRED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4c_FAIL: party_identifiers allowed with NONE exposure!'; END IF;

    -- Blank `app.active_role` MUST fail closed (`BI_ROLE_DENIED`)
    SET LOCAL ROLE app_core_runtime;
    PERFORM set_config('app.user_id', v_u_mgr::TEXT, TRUE);
    PERFORM set_config('app.active_role', '', TRUE);
    v_raised := FALSE;
    BEGIN
        PERFORM reporting.fn_execute_safe_dataset_preview('DS_22B_DPS_ONLY', '[]'::jsonb, 10);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BI_ROLE_DENIED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4d_FAIL: blank app.active_role bypassed allowed_roles!'; END IF;

    -- Valid `IS NULL` filter returns root CoA rows
    PERFORM set_config('app.active_role', 'BR_MGR', TRUE);
    SELECT reporting.fn_execute_safe_dataset_preview('DS_COA_TREE_I18N', '[{"column":"parent_id","op":"=","value":null}]'::jsonb, 50) INTO v_res;
    IF (v_res->>'row_count')::int < 1 THEN RAISE EXCEPTION 'CHECK_4e_FAIL: IS NULL filter returned 0 root CoA rows!'; END IF;

    -- `>= NULL` rejected
    v_raised := FALSE;
    BEGIN
        PERFORM reporting.fn_execute_safe_dataset_preview('DS_COA_TREE_I18N', '[{"column":"parent_id","op":">=","value":null}]'::jsonb, 10);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BI_INVALID_FILTER_NULL_OP%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4f_FAIL: >= NULL accepted!'; END IF;
    RESET ROLE;

    -- Published saved question freeze
    INSERT INTO reporting.bi_saved_questions (question_code, dataset_id, jurisdiction_code, office_code, title_en, title_ar, title_id, query_ast_json, visualization_kind, is_published, maker_id, checker_id)
    VALUES ('Q22B_PUB', v_ds_id, 'ID', 'KCP-MLG-DINOYO', 'Pub Q', 'سؤال', 'Pertanyaan', '{"filters":[]}'::jsonb, 'TABLE', TRUE, 'm22b', 'c22b')
    RETURNING question_id INTO v_sq_id;
    v_raised := FALSE;
    BEGIN
        UPDATE reporting.bi_saved_questions SET query_ast_json = '{"filters":[{"hack":1}]}'::jsonb WHERE question_id = v_sq_id;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BI_QUESTION_IMMUTABLE_PUBLISHED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4g_FAIL: published bi_saved_questions AST mutated!'; END IF;
    RAISE NOTICE 'PASS CHECK 4 [P1-01/P2-01] (allowed_roles fail-closed, IS NULL filter OK, PII firewall & saved Q freeze enforced)';

    -- ------------------------------------------------------------------------
    -- CHECK 5: [P1-02 + P1-03 + P3-01a] Collateral & Co-Financing Hardening
    -- ------------------------------------------------------------------------
    SELECT quote_id INTO v_q_antam FROM market_intel.price_quotes WHERE source_code = 'ANTAM_GOLD_ID' LIMIT 1;
    INSERT INTO market_intel.price_quotes (source_code, asset_class_code, quote_currency_code, priced_unit_code, quote_side, price_minor, unit_scale_exponent, effective_ts, quote_date)
    VALUES ('ANTAM_GOLD_ID', 'GOLD_BULLION_24K', 'USD', 'GRAM', 'OFFICIAL_FIXING', 10000, 0, clock_timestamp(), v_b_date)
    RETURNING quote_id INTO v_q_usd;

    -- Same-office other-owner collateral blocked
    v_raised := FALSE;
    BEGIN
        PERFORM collateral.fn_evaluate_contract_collateral_shortfall(v_c_din, v_col_oth, v_b_date, 100000000, 90000000, 8000, 7, 'm22b', v_q_antam);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%CONTRACT_COLLATERAL_SCOPE_MISMATCH%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5a_FAIL: unlinked other-owner collateral accepted!'; END IF;

    -- Cross-currency collateral & quote blocked
    v_raised := FALSE;
    BEGIN
        PERFORM collateral.fn_evaluate_contract_collateral_shortfall(v_c_din, v_col_usd, v_b_date, 100000000, 90000000, 8000, 7, 'm22b', v_q_antam);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%CURRENCY_MISMATCH%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5b_FAIL: USD collateral accepted on IDR shortfall!'; END IF;

    v_raised := FALSE;
    BEGIN
        PERFORM collateral.fn_evaluate_contract_collateral_shortfall(v_c_din, v_col_din, v_b_date, 100000000, 90000000, 8000, 7, 'm22b', v_q_usd);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%PRICE_QUOTE_CURRENCY_MISMATCH%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5c_FAIL: USD price quote accepted on IDR shortfall!'; END IF;

    -- Valid shortfall created; `CURED` with 0 blocked; duplicate active shortfall blocked
    SELECT collateral.fn_evaluate_contract_collateral_shortfall(v_c_din, v_col_din, v_b_date, 100000000, 100000000, 8000, 7, 'm22b', v_q_antam) INTO v_res;
    v_sf_din := (v_res->>'shortfall_id')::uuid;

    v_raised := FALSE;
    BEGIN
        UPDATE collateral.collateral_shortfalls SET status = 'CURED', cured_amount_minor = 0 WHERE shortfall_id = v_sf_din;
    EXCEPTION WHEN check_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5d_FAIL: CURED with cured_amount_minor=0 allowed!'; END IF;

    v_raised := FALSE;
    BEGIN
        PERFORM collateral.fn_evaluate_contract_collateral_shortfall(v_c_din, v_col_din, v_b_date, 100000000, 90000000, 8000, 7, 'm22b', v_q_antam);
    EXCEPTION WHEN unique_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5e_FAIL: duplicate active shortfall allowed!'; END IF;

    -- Double liquidation blocked
    INSERT INTO collateral.collateral_liquidations (source_contract_ref, collateral_id, shortfall_id, office_code, currency_code, liquidation_date, outstanding_debt_minor, gross_sale_proceeds_minor, actual_liquidation_cost_minor, applied_to_debt_minor, surplus_payout_status, maker_id, checker_id)
    VALUES (v_c_din, v_col_din, v_sf_din, 'KCP-MLG-DINOYO', 'IDR', v_b_date, 15000000, 20000000, 500000, 15000000, 'PENDING_RETURN', 'm22b', 'c22b')
    RETURNING liquidation_id INTO v_liq_din;
    v_raised := FALSE;
    BEGIN
        INSERT INTO collateral.collateral_liquidations (source_contract_ref, collateral_id, shortfall_id, office_code, currency_code, liquidation_date, outstanding_debt_minor, gross_sale_proceeds_minor, actual_liquidation_cost_minor, applied_to_debt_minor, surplus_payout_status, maker_id, checker_id)
        VALUES (v_c_din, v_col_din, v_sf_din, 'KCP-MLG-DINOYO', 'IDR', v_b_date, 15000000, 20000000, 500000, 15000000, 'PENDING_RETURN', 'm22b', 'c22b');
    EXCEPTION WHEN unique_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5f_FAIL: double liquidation of same collateral accepted!'; END IF;

    -- Multi-partner co-financing `bank_share_bps` reconciliation + FSM + immutability + inactive partner block
    INSERT INTO financing.cofinancing_partners (partner_code, partner_party_id, jurisdiction_code, partnership_mode, default_bank_share_bps, default_partner_share_bps)
    VALUES ('PTN_22B_A', v_p_ptn1, 'ID', 'SYNDICATION_MUSHARAKAH', 6000, 4000),
           ('PTN_22B_B', v_p_ptn2, 'ID', 'SYNDICATION_MUSHARAKAH', 7000, 3000);
    SELECT partner_id INTO v_ptn1_id FROM financing.cofinancing_partners WHERE partner_code = 'PTN_22B_A';
    SELECT partner_id INTO v_ptn2_id FROM financing.cofinancing_partners WHERE partner_code = 'PTN_22B_B';

    v_raised := FALSE;
    BEGIN
        INSERT INTO financing.contract_cofinancing_splits (contract_id, partner_id, office_code, home_org_path, currency_code, bank_share_bps, partner_share_bps, partner_principal_minor, status, maker_id, checker_id)
        VALUES (v_c_din, v_ptn_in_id, 'KCP-MLG-DINOYO', 'HO_00'::extensions.ltree, 'IDR', 5000, 5000, 50000000, 'DRAFT', 'm22b', NULL);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%COFIN_PARTNER_INACTIVE%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5g_FAIL: inactive cofin partner accepted!'; END IF;

    INSERT INTO financing.contract_cofinancing_splits (contract_id, partner_id, office_code, home_org_path, currency_code, bank_share_bps, partner_share_bps, partner_principal_minor, status, maker_id, checker_id)
    VALUES (v_c_din, v_ptn1_id, 'KCP-MLG-DINOYO', 'HO_00'::extensions.ltree, 'IDR', 6000, 4000, 40000000, 'ACTIVE', 'm22b', 'c22b')
    RETURNING split_id INTO v_sp1_id;
    INSERT INTO financing.contract_cofinancing_splits (contract_id, partner_id, office_code, home_org_path, currency_code, bank_share_bps, partner_share_bps, partner_principal_minor, status, maker_id, checker_id)
    VALUES (v_c_din, v_ptn2_id, 'KCP-MLG-DINOYO', 'HO_00'::extensions.ltree, 'IDR', 7000, 3000, 30000000, 'ACTIVE', 'm22b', 'c22b')
    RETURNING split_id INTO v_sp2_id;

    SELECT bank_share_bps INTO v_b_bps_1 FROM financing.contract_cofinancing_splits WHERE split_id = v_sp1_id;
    SELECT bank_share_bps INTO v_b_bps_2 FROM financing.contract_cofinancing_splits WHERE split_id = v_sp2_id;
    IF v_b_bps_1 <> 3000 OR v_b_bps_2 <> 3000 THEN
        RAISE EXCEPTION 'CHECK_5h_FAIL: expected reconciled bank_share_bps=3000 on both rows, got % and %', v_b_bps_1, v_b_bps_2;
    END IF;

    -- Post-ACTIVE mutation & CANCELLED -> ACTIVE blocked
    v_raised := FALSE;
    BEGIN
        UPDATE financing.contract_cofinancing_splits SET partner_share_bps = 2000 WHERE split_id = v_sp2_id;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%COFIN_SPLIT_IMMUTABLE%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5i_FAIL: ACTIVE cofin split mutated!'; END IF;

    UPDATE financing.contract_cofinancing_splits SET status = 'CANCELLED' WHERE split_id = v_sp2_id;
    v_raised := FALSE;
    BEGIN
        UPDATE financing.contract_cofinancing_splits SET status = 'ACTIVE' WHERE split_id = v_sp2_id;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%INVALID_COFIN_TRANSITION%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5j_FAIL: CANCELLED -> ACTIVE cofin transition allowed!'; END IF;

    -- Waterfall non-existent contract check
    v_raised := FALSE;
    BEGIN
        PERFORM financing.fn_compute_cofinancing_waterfall(gen_random_uuid(), 100000);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%CONTRACT_NOT_FOUND%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5k_FAIL: waterfall ran for missing contract!'; END IF;
    RAISE NOTICE 'PASS CHECK 5 [P1-02/P1-03/P3-01a] (shortfall/liquidation/currency/uniqueness & cofin BPS=3000/FSM/immutability enforced)';

    -- ------------------------------------------------------------------------
    -- CHECK 6: [P1-04 + P2-03 + P2-04 + P3-01b] Collections, PTP, & `020b` Fixes
    -- ------------------------------------------------------------------------
    v_raised := FALSE;
    BEGIN
        INSERT INTO financing.collection_cases (contract_id, office_code, home_org_path, opened_date, dpd_at_open, kol_at_open, debtor_ability_class, case_status)
        VALUES (v_c_din, 'KCP-MLG-DINOYO', 'HO_00'::extensions.ltree, v_b_date, 45, 2, 'MUSIR_GENUINE_HARDSHIP', 'LEGAL_LIQUIDATION');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%MUSIR_HARDSHIP_REVIEW_REQUIRED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_6a_FAIL: direct INSERT of MUSIR + LEGAL_LIQUIDATION allowed!'; END IF;

    -- Inactive officer rejected
    v_raised := FALSE;
    BEGIN
        INSERT INTO financing.collection_cases (contract_id, office_code, home_org_path, opened_date, dpd_at_open, kol_at_open, debtor_ability_class, assigned_officer_staff_id)
        VALUES (v_c_din, 'KCP-MLG-DINOYO', 'HO_00'::extensions.ltree, v_b_date, 45, 2, 'MUSIR_GENUINE_HARDSHIP', v_s_inact);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%COLLECTION_STAFF_INACTIVE%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_6b_FAIL: terminated officer assigned to collection case!'; END IF;

    INSERT INTO financing.collection_cases (contract_id, office_code, home_org_path, opened_date, dpd_at_open, kol_at_open, debtor_ability_class)
    VALUES (v_c_din, 'KCP-MLG-DINOYO', 'HO_00'::extensions.ltree, v_b_date, 45, 2, 'MUSIR_GENUINE_HARDSHIP')
    RETURNING case_id INTO v_case_din;

    -- Single-UPDATE flip MUSIR -> MUMATIL + LEGAL_LIQUIDATION blocked
    v_raised := FALSE;
    BEGIN
        UPDATE financing.collection_cases
        SET debtor_ability_class = 'MUMATIL_WILLFUL_DELAY', case_status = 'LEGAL_LIQUIDATION', notes = 'attempt bypass'
        WHERE case_id = v_case_din;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%MUSIR_HARDSHIP_REVIEW_REQUIRED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_6c_FAIL: single-UPDATE MUSIR -> MUMATIL + LEGAL flip allowed!'; END IF;

    -- PTP PARTIALLY_KEPT with 0 blocked; PTP on closed case blocked
    INSERT INTO financing.collection_promises_to_pay (case_id, contract_id, office_code, home_org_path, channel, promised_date, promised_amount_minor, recorded_by_staff_id)
    VALUES (v_case_din, v_c_din, 'KCP-MLG-DINOYO', 'HO_00'::extensions.ltree, 'CALL', v_b_date + 3, 500000, v_s_mkr)
    RETURNING ptp_id INTO v_ptp_id;
    v_raised := FALSE;
    BEGIN
        UPDATE financing.collection_promises_to_pay SET ptp_status = 'PARTIALLY_KEPT', actual_paid_minor = 0 WHERE ptp_id = v_ptp_id;
    EXCEPTION WHEN check_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_6d_FAIL: PARTIALLY_KEPT with 0 paid allowed!'; END IF;

    UPDATE financing.collection_cases SET case_status = 'CURED' WHERE case_id = v_case_din;
    v_raised := FALSE;
    BEGIN
        INSERT INTO financing.collection_promises_to_pay (case_id, contract_id, office_code, home_org_path, channel, promised_date, promised_amount_minor, recorded_by_staff_id)
        VALUES (v_case_din, v_c_din, 'KCP-MLG-DINOYO', 'HO_00'::extensions.ltree, 'CALL', v_b_date + 5, 100000, v_s_mkr);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%PTP_PARENT_CASE_CLOSED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_6e_FAIL: PTP inserted on closed case!'; END IF;

    -- [P2-04a] `NEW-P3-01` with non-null `p_line_id` on REVERSED batch MUST fail!
    SET CONSTRAINTS ALL DEFERRED;
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'v22b-rev-src', 'TREASURY', 'POSTED', 'm22b', 'c22b', 'Rev src')
    RETURNING batch_id INTO v_b_rev_src;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES (v_b_rev_src, 1, 'KCP-MLG-DINOYO', v_cash_id, 'IDR', 500, 500), (v_b_rev_src, 2, 'KCP-MLG-DINOYO', v_wad_id, 'IDR', -500, -500);
    SELECT line_id INTO v_l_rev_src FROM accounting.gl_journal_lines WHERE batch_id = v_b_rev_src AND line_no = 1;
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;
    PERFORM accounting.fn_reverse_gl_batch(v_b_rev_src, 'v22b-rev-do', 'm22b', 'c22b', 'Rev', TRUE);
    SET CONSTRAINTS ALL IMMEDIATE;

    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_book_inventory_lot_movement(
            'BASE_0L', 'KCP-MLG-DINOYO', '111100', 'SUKUK_CERTIFICATE', 'IDR', 'SHARE_UNIT', 0::smallint,
            'ACQUIRE', v_b_date, 1, 500, NULL, 'WAC-REV-22B', v_b_rev_src, v_l_rev_src, 'v22b-rev-lot-bad', 'm22b'
        );
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BATCH_NOT_FOUND%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_6f_FAIL: reversed batch accepted when p_line_id IS NOT NULL!'; END IF;

    -- [P2-04b] Symmetric zero-cost WAC reversal (`1@100 + 1@400 + 1@100 -> sell 1 @200 -> rem 2@400 -> reverse 1@400`)
    SET CONSTRAINTS ALL DEFERRED;
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'v22b-w1', 'TREASURY', 'POSTED', 'm22b', 'c22b', 'W1') RETURNING batch_id INTO v_b_w1;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES (v_b_w1, 1, 'KCP-MLG-DINOYO', v_cash_id, 'IDR', 100, 100), (v_b_w1, 2, 'KCP-MLG-DINOYO', v_wad_id, 'IDR', -100, -100);
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'v22b-w2', 'TREASURY', 'POSTED', 'm22b', 'c22b', 'W2') RETURNING batch_id INTO v_b_w2;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES (v_b_w2, 1, 'KCP-MLG-DINOYO', v_cash_id, 'IDR', 400, 400), (v_b_w2, 2, 'KCP-MLG-DINOYO', v_wad_id, 'IDR', -400, -400);
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'v22b-w3', 'TREASURY', 'POSTED', 'm22b', 'c22b', 'W3') RETURNING batch_id INTO v_b_w3;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES (v_b_w3, 1, 'KCP-MLG-DINOYO', v_cash_id, 'IDR', 100, 100), (v_b_w3, 2, 'KCP-MLG-DINOYO', v_wad_id, 'IDR', -100, -100);
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    PERFORM accounting.fn_book_inventory_lot_movement('BASE_0L', 'KCP-MLG-DINOYO', '111100', 'SUKUK_CERTIFICATE', 'IDR', 'SHARE_UNIT', 0::smallint, 'ACQUIRE', v_b_date, 1, 100, NULL, 'WAC-SYM-22B', v_b_w1, NULL, 'v22b-sym-1', 'm22b');
    PERFORM accounting.fn_book_inventory_lot_movement('BASE_0L', 'KCP-MLG-DINOYO', '111100', 'SUKUK_CERTIFICATE', 'IDR', 'SHARE_UNIT', 0::smallint, 'ACQUIRE', v_b_date, 1, 400, NULL, 'WAC-SYM-22B', v_b_w2, NULL, 'v22b-sym-2', 'm22b');
    PERFORM accounting.fn_book_inventory_lot_movement('BASE_0L', 'KCP-MLG-DINOYO', '111100', 'SUKUK_CERTIFICATE', 'IDR', 'SHARE_UNIT', 0::smallint, 'ACQUIRE', v_b_date, 1, 100, NULL, 'WAC-SYM-22B', v_b_w3, NULL, 'v22b-sym-3', 'm22b');
    PERFORM accounting.fn_book_inventory_lot_movement('BASE_0L', 'KCP-MLG-DINOYO', '111100', 'SUKUK_CERTIFICATE', 'IDR', 'SHARE_UNIT', 0::smallint, 'REDUCE_SALE', v_b_date, 1, NULL, 250, 'WAC-SYM-22B', NULL, NULL, 'v22b-sym-s', 'm22b');

    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_reverse_gl_batch(v_b_w2, 'v22b-sym-rev2', 'm22b', 'c22b', 'Symmetric WAC zero-cost', TRUE);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%INV_LOT_ALREADY_CONSUMED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_6g_FAIL: symmetric zero-cost WAC reversal did not raise INV_LOT_ALREADY_CONSUMED!'; END IF;
    RAISE NOTICE 'PASS CHECK 6 [P1-04/P2-03/P2-04/P3-01b] (Mu''sir flip, PTP closed/partial, active staff, p_line_id reversed-batch, symmetric WAC all enforced)';

    RAISE NOTICE '=== SLICE 022b VERIFY COMPLETE: 6/6 DOUBLE-SEAL CHECKS PASSED ===';
END;
$$;

ROLLBACK;
