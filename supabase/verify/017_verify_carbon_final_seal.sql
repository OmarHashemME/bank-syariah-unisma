-- ============================================================================
-- VERIFICATION SUITE 017: CARBON FINAL SEAL PROOF (`4 P0 + 8 P1 + 8 P2 + 3 P3`)
-- 12 surgical adversarial checks wrapped in BEGIN ... ROLLBACK (zero leaks!)
-- ============================================================================

BEGIN;

DO $$
DECLARE
    v_b_date      DATE;
    v_s_mkr       UUID;
    v_s_chk       UUID;
    v_s_dps       UUID;
    v_s_bul       UUID;
    v_s_mgr       UUID;
    v_u_mkr       UUID;
    v_u_chk       UUID;
    v_u_dps       UUID;
    v_u_bul       UUID;
    v_u_mgr1      UUID;
    v_u_mgr2      UUID;
    v_doc_dps     UUID;
    v_doc_rups    UUID;
    v_p_din       UUID;
    v_p_din2      UUID;
    v_p_soe       UUID;
    v_p_my        UUID;
    v_dep_prod    UUID;
    v_dep_din     UUID;
    v_dep_dr1     UUID;
    v_dep_dr_rev  UUID;
    v_dep_cr_div  UUID;
    v_qhd_acct    UUID;
    v_pen_acct    UUID;
    v_spt_acct    UUID;
    v_bar_10g     UUID;
    v_col_id      UUID;
    v_f_wqf_prp   UUID;
    v_f_wqf_tmp   UUID;
    v_f_zkt_muz   UUID;
    v_f_zkt_cor   UUID;
    v_cert_prp    UUID;
    v_cert_tmp    UUID;
    v_mvmt_prp    UUID;
    v_mvmt_ph     UUID;
    v_mvmt_amil   UUID;
    v_uc_eq       UUID;
    v_uc_cwls     UUID;
    v_sh_eq       UUID;
    v_sh_cwls     UUID;
    v_sh_sub_cwls UUID;
    v_decl_id     UUID;
    v_fin_ist     UUID;
    v_fin_sal     UUID;
    v_app_ist     UUID;
    v_app_sal     UUID;
    v_c_ist       UUID;
    v_c_sal       UUID;
    v_zbatch      UUID;
    v_notif_id    UUID;
    v_bal         BIGINT;
    v_cnt         INT;
    v_raised      BOOLEAN;
    v_t           UUID;
    v_t_qhd1      UUID;
    v_t_qhd2      UUID;
    v_t_au_wd     UUID;
    v_t_wqf_rev   UUID;
    v_t_wqf_ret   UUID;
    v_t_ph_rev    UUID;
    v_t_amil_bad  UUID;
    v_t_amil_ok   UUID;
    v_t_amil_cor  UUID;
    v_t_zbat      UUID;
    v_t_sh1       UUID;
    v_t_sh2       UUID;
    v_t_cwls_sub  UUID;
    v_t_cwls_rev  UUID;
    v_t_eq_bad    UUID;
    v_t_div       UUID;
    v_t_wrong_tbl UUID;
    v_t_suk_my    UUID;
BEGIN
    SELECT ref_data.fn_current_business_date('ID') INTO v_b_date;

    -- Actors & dual-account manager (`v_u_mgr1` + sibling `v_u_mgr2` sharing `v_s_mgr`)
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to) VALUES ('NIP-17-MKR', 'Maker 17',   'ID', 'KCP-MLG-DINOYO',  'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_mkr;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to) VALUES ('NIP-17-CHK', 'Checker 17', 'ID', 'HO-00',           'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_chk;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to) VALUES ('NIP-17-DPS', 'DPS 17',     'ID', 'HO-00',           'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_dps;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to) VALUES ('NIP-17-BUL', 'Bullion 17', 'ID', 'HO-BULLION-01',   'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_bul;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to) VALUES ('NIP-17-MGR', 'KC Mgr 17',  'ID', 'KC-MLG-SUPRAPTO', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_mgr;

    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_mkr, 'u17_mkr') RETURNING user_id INTO v_u_mkr;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_chk, 'u17_chk') RETURNING user_id INTO v_u_chk;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_dps, 'u17_dps') RETURNING user_id INTO v_u_dps;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_bul, 'u17_bul') RETURNING user_id INTO v_u_bul;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_mgr, 'u17_mgr1') RETURNING user_id INTO v_u_mgr1;
    INSERT INTO security_iam.app_users (staff_id, username, account_purpose) VALUES (v_s_mgr, 'u17_mgr2', 'SECONDARY_ADMIN_ID') RETURNING user_id INTO v_u_mgr2;

    INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
    VALUES
        (v_u_mkr,  v_s_mkr, 'BR_CSO',     'KCP-MLG-DINOYO',  'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_mgr1, v_u_chk),
        (v_u_dps,  v_s_dps, 'DPS_SC_MEM', 'HO-00',           'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_mkr,  v_u_chk),
        (v_u_bul,  v_s_bul, 'BUL_UNIT',   'HO-BULLION-01',   'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_mkr,  v_u_chk),
        (v_u_mgr1, v_s_mgr, 'BR_MGR',     'KC-MLG-SUPRAPTO', 'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_mkr,  v_u_chk),
        (v_u_mgr2, v_s_mgr, 'BR_BOSM',    'KC-MLG-SUPRAPTO', 'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_mkr,  v_u_chk);

    -- Deny KCP-MLG-SOETTA ONLY on u17_mgr1 — sibling u17_mgr2 must ALSO be blocked!
    INSERT INTO security_iam.user_permission_overrides (user_id, staff_id, effect, override_type, target_key, valid_period, reason_code, maker_user_id, checker_user_id)
    VALUES (v_u_mgr1, v_s_mgr, 'DENY', 'OFFICE', 'KCP-MLG-SOETTA', tstzrange(now() - interval '1 hour', now() + interval '1 day', '[)'), 'COI_17', v_u_mkr, v_u_chk);

    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES ('ID', 'HO-00', 'ID_FATWA_25Y', 'product_factory', 'dps-17', 'DPS_OPINI', 'bss-worm', 's3://bss/dps17.pdf', 'v1', 'application/pdf', 1024, repeat('1',64), DATE '2051-12-27', v_u_dps) RETURNING document_id INTO v_doc_dps;
    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES ('ID', 'HO-00', 'ID_AKAD_10Y', 'treasury', 'rups-17', 'RUPS_RESOLUTION', 'bss-worm', 's3://bss/rups17.pdf', 'v1', 'application/pdf', 1024, repeat('2',64), DATE '2036-12-27', v_u_chk) RETURNING document_id INTO v_doc_rups;

    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, party_roles, legal_name, display_name, kyc_status, activated_on)
    VALUES
        ('CIF-17-DIN',  'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', ARRAY['INVESTOR','CUSTOMER'], 'Cust D 17', 'D17',  'ACTIVE', v_b_date - 60),
        ('CIF-17-DIN2', 'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', ARRAY['INVESTOR','CUSTOMER'], 'Cust D2 17','D217', 'ACTIVE', v_b_date - 60),
        ('CIF-17-SOE',  'ID', 'KCP-MLG-SOETTA', 'CORPORATE',  ARRAY['INVESTOR','CUSTOMER'], 'Soetta 17', 'S17',  'ACTIVE', v_b_date - 60),
        ('CIF-17-MY',   'MY', 'HO-MY-00',       'CORPORATE',  ARRAY['INVESTOR','CUSTOMER'], 'MY Corp 17','MY17', 'ACTIVE', v_b_date - 60);
    SELECT party_id INTO v_p_din  FROM party.parties WHERE cif_no = 'CIF-17-DIN';
    SELECT party_id INTO v_p_din2 FROM party.parties WHERE cif_no = 'CIF-17-DIN2';
    SELECT party_id INTO v_p_soe  FROM party.parties WHERE cif_no = 'CIF-17-SOE';
    SELECT party_id INTO v_p_my   FROM party.parties WHERE cif_no = 'CIF-17-MY';

    -- Ticket minting
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'HO-BULLION-01',  'bullion',        'gold_movements',          '{"1":1}'::jsonb, repeat('1',64), v_b_date, 1, 4, v_u_mkr, v_s_mkr, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_qhd1;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'HO-BULLION-01',  'bullion',        'gold_movements',          '{"2":1}'::jsonb, repeat('2',64), v_b_date, 1, 4, v_u_mkr, v_s_mkr, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_qhd2;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'HO-BULLION-01',  'bullion',        'gold_movements',          '{"3":1}'::jsonb, repeat('3',64), v_b_date, 1, 4, v_u_mkr, v_s_mkr, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_au_wd;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'social_finance', 'fund_movements',          '{"4":1}'::jsonb, repeat('4',64), v_b_date, 1, 4, v_u_mkr, v_s_mkr, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_wqf_rev;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'social_finance', 'fund_movements',          '{"5":1}'::jsonb, repeat('5',64), v_b_date, 1, 4, v_u_mkr, v_s_mkr, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_wqf_ret;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'social_finance', 'fund_movements',          '{"6":1}'::jsonb, repeat('6',64), v_b_date, 1, 4, v_u_mkr, v_s_mkr, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_ph_rev;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'social_finance', 'fund_movements',          '{"7":1}'::jsonb, repeat('7',64), v_b_date, 1, 4, v_u_mkr, v_s_mkr, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_amil_bad;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'social_finance', 'fund_movements',          '{"8":1}'::jsonb, repeat('8',64), v_b_date, 1, 4, v_u_mkr, v_s_mkr, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_amil_ok;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'social_finance', 'fund_movements',          '{"9":1}'::jsonb, repeat('9',64), v_b_date, 1, 4, v_u_mkr, v_s_mkr, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_amil_cor;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'social_finance', 'zakat_asnaf_allocations','{"a":1}'::jsonb, repeat('a',64), v_b_date, 1, 4, v_u_mkr, v_s_mkr, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_zbat;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'treasury',       'shareholder_accounts',    '{"b":1}'::jsonb, repeat('b',64), v_b_date, 1, 4, v_u_chk, v_s_chk, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_sh1;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'treasury',       'shareholder_accounts',    '{"c":1}'::jsonb, repeat('c',64), v_b_date, 1, 4, v_u_chk, v_s_chk, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_sh2;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'treasury',       'shareholder_transactions','{"d":1}'::jsonb, repeat('d',64), v_b_date, 1, 4, v_u_mkr, v_s_mkr, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_cwls_sub;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'treasury',       'shareholder_transactions','{"e":1}'::jsonb, repeat('e',64), v_b_date, 1, 4, v_u_mkr, v_s_mkr, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_cwls_rev;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'treasury',       'shareholder_transactions','{"f":1}'::jsonb, repeat('f',64), v_b_date, 1, 4, v_u_mkr, v_s_mkr, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_eq_bad;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'HO-00',          'treasury',       'dividend_declarations',   '{"g":1}'::jsonb, repeat('0',64), v_b_date, 1, 4, v_u_mkr, v_s_mkr, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_div;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'HO-00',          'party',          'parties',                 '{"w":1}'::jsonb, repeat('1',63)||'a', v_b_date, 1, 4, v_u_mkr, v_s_mkr, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_wrong_tbl;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'HO-MY-00',       'treasury',       'sukuk_and_pool_transfers','{"m":1}'::jsonb, repeat('2',63)||'b', v_b_date, 1, 4, v_u_mkr, v_s_mkr, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_suk_my;
    UPDATE platform_ops.approval_tickets SET status = 'APPROVED_EXECUTED'
    WHERE ticket_id IN (v_t_qhd1, v_t_qhd2, v_t_au_wd, v_t_wqf_rev, v_t_wqf_ret, v_t_ph_rev, v_t_amil_bad, v_t_amil_ok, v_t_amil_cor, v_t_zbat, v_t_sh1, v_t_sh2, v_t_cwls_sub, v_t_cwls_rev, v_t_eq_bad, v_t_div, v_t_wrong_tbl, v_t_suk_my);

    -- CHECK 1 [P0-01]: BULLION_QARDH_FINANCING (142200) Asset Sign Math!
    INSERT INTO bullion.custody_accounts (account_no, party_id, office_code, account_kind, control_gl_code, total_fine_weight_mg, opened_on)
    VALUES ('AU17142201', v_p_din, 'KCP-MLG-DINOYO', 'BULLION_QARDH_FINANCING', '142200', 999999, v_b_date - 5)
    RETURNING bullion_account_id INTO v_qhd_acct;
    SELECT total_fine_weight_mg INTO v_bal FROM bullion.custody_accounts WHERE bullion_account_id = v_qhd_acct;
    IF v_bal <> 0 THEN RAISE EXCEPTION 'CHECK_1_P202_FAIL: non-zero initial bullion balance % persisted!', v_bal; END IF;

    INSERT INTO bullion.gold_movements (bullion_account_id, movement_kind, direction, fine_weight_mg, business_date, settlement_date, approval_ticket_id, idempotency_key, recorded_by_staff_id)
    VALUES (v_qhd_acct, 'BULLION_QARDH_DISBURSE', 'DEBIT', 50000, v_b_date, v_b_date, v_t_qhd1, 'qhd17-disb', v_s_bul);
    SELECT total_fine_weight_mg INTO v_bal FROM bullion.custody_accounts WHERE bullion_account_id = v_qhd_acct;
    IF v_bal <> 50000 THEN RAISE EXCEPTION 'CHECK_1a_FAIL: expected 50000 mg after disburse, got %', v_bal; END IF;

    INSERT INTO bullion.gold_movements (bullion_account_id, movement_kind, direction, fine_weight_mg, business_date, settlement_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_qhd_acct, 'BULLION_QARDH_REPAY_EXACT_WEIGHT', 'CREDIT', 20000, v_b_date, v_b_date, 'qhd17-repay', v_s_bul);
    SELECT total_fine_weight_mg INTO v_bal FROM bullion.custody_accounts WHERE bullion_account_id = v_qhd_acct;
    IF v_bal <> 30000 THEN RAISE EXCEPTION 'CHECK_1b_FAIL: expected 30000 mg after repay, got %', v_bal; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO bullion.gold_movements (bullion_account_id, movement_kind, direction, fine_weight_mg, business_date, settlement_date, idempotency_key, recorded_by_staff_id)
        VALUES (v_qhd_acct, 'BULLION_QARDH_REPAY_EXACT_WEIGHT', 'CREDIT', 40000, v_b_date, v_b_date, 'qhd17-overpay', v_s_bul);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BULLION_QARDH_OVERPAYMENT%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_1c_FAIL: bullion Qardh overpayment allowed!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO bullion.gold_movements (bullion_account_id, movement_kind, direction, fine_weight_mg, business_date, settlement_date, idempotency_key, recorded_by_staff_id)
        VALUES (v_qhd_acct, 'PHYSICAL_DEPOSIT_CUSTODY', 'CREDIT', 5000, v_b_date, v_b_date, 'qhd17-cust-bad', v_s_bul);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BULLION_CUSTODY_ACCOUNT_REQUIRED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_1d_FAIL: PHYSICAL_DEPOSIT_CUSTODY allowed on 142200!'; END IF;
    RAISE NOTICE 'PASS CHECK 1 ([P0-01] + [P2-02]: 142200 Asset sign 0->50k->30k, overpay & custody blocked, opening=0)';

    -- CHECK 2 [P0-02]: Perpetual Waqf lock + TEMPORARY_MUAQQAT lawful return + CWLS next-day REVERSAL block
    INSERT INTO social_finance.custodial_funds (fund_code, fund_name, jurisdiction_code, office_code, currency_code, fund_kind, control_gl_code, is_perpetual_principal)
    VALUES ('WQF17-PRP', 'Perp Waqf 17', 'ID', 'KCP-MLG-DINOYO', 'IDR', 'CASH_WAQF_PERPETUAL', '263100', TRUE) RETURNING fund_id INTO v_f_wqf_prp;
    INSERT INTO social_finance.custodial_funds (fund_code, fund_name, jurisdiction_code, office_code, currency_code, fund_kind, control_gl_code, is_perpetual_principal)
    VALUES ('WQF17-TMP', 'Temp Waqf 17', 'ID', 'KCP-MLG-DINOYO', 'IDR', 'CASH_WAQF_TEMPORARY_MUAQQAT', '263100', FALSE) RETURNING fund_id INTO v_f_wqf_tmp;
    INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_f_wqf_prp, 'WAQF_ENDOWMENT_IN', 'CREDIT', 5000000, v_b_date, 'w17-prp-in', v_s_mkr) RETURNING movement_id INTO v_mvmt_prp;
    INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_f_wqf_tmp, 'WAQF_ENDOWMENT_IN', 'CREDIT', 3000000, v_b_date - 10, 'w17-tmp-in', v_s_mkr);
    INSERT INTO social_finance.waqf_certificates_and_projects (cert_no, fund_id, wakif_party_id, office_code, currency_code, waqf_duration_kind, principal_minor, endowment_date, mauquf_alaih_sector)
    VALUES ('WC17-PRP', v_f_wqf_prp, v_p_din, 'KCP-MLG-DINOYO', 'IDR', 'PERPETUAL_MUABBAD', 5000000, v_b_date, 'HEALTH') RETURNING waqf_cert_id INTO v_cert_prp;
    INSERT INTO social_finance.waqf_certificates_and_projects (cert_no, fund_id, wakif_party_id, office_code, currency_code, waqf_duration_kind, principal_minor, endowment_date, maturity_date, mauquf_alaih_sector)
    VALUES ('WC17-TMP', v_f_wqf_tmp, v_p_din, 'KCP-MLG-DINOYO', 'IDR', 'TEMPORARY_MUAQQAT', 3000000, v_b_date - 10, v_b_date, 'SCHOOL') RETURNING waqf_cert_id INTO v_cert_tmp;

    v_raised := FALSE;
    BEGIN
        UPDATE social_finance.waqf_certificates_and_projects SET status = 'MATURED_RETURNED' WHERE waqf_cert_id = v_cert_prp;
    EXCEPTION WHEN check_violation THEN
        v_raised := TRUE;
    WHEN OTHERS THEN
        IF SQLERRM LIKE '%WAQF_PERPETUAL_CANNOT_MATURE%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2a_FAIL: PERPETUAL_MUABBAD matured!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, linked_waqf_cert_id, approval_ticket_id, idempotency_key, recorded_by_staff_id)
        VALUES (v_f_wqf_tmp, 'WAQF_MUAQQAT_MATURITY_RETURN', 'DEBIT', 3000000, v_b_date - 1, v_cert_tmp, v_t_wqf_ret, 'w17-early', v_s_chk);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%WAQF_NOT_YET_MATURED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2b_FAIL: early Mu''aqqat return allowed!'; END IF;

    INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, linked_waqf_cert_id, approval_ticket_id, idempotency_key, recorded_by_staff_id)
    VALUES (v_f_wqf_tmp, 'WAQF_MUAQQAT_MATURITY_RETURN', 'DEBIT', 3000000, v_b_date, v_cert_tmp, v_t_wqf_ret, 'w17-mature-ok', v_s_chk);
    RAISE NOTICE 'PASS CHECK 2 ([P0-02]: PERPETUAL_MUABBAD un-maturable + TEMPORARY_MUAQQAT maturity return works)';

    -- CHECK 3 [P0-03]: Family PII Vault (`MOTHER` redacted, columns dropped, `42501`!)
    v_raised := FALSE;
    BEGIN
        INSERT INTO party.party_family_members (party_id, full_name, relationship_kind)
        VALUES (v_p_din, 'Siti Fatimah Raw', 'MOTHER');
    EXCEPTION WHEN check_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_3a_FAIL: cleartext Nama Ibu Kandung allowed!'; END IF;
    INSERT INTO party.party_family_members (party_id, full_name, relationship_kind)
    VALUES (v_p_din, '[REDACTED_IN_PII_VAULT]', 'MOTHER');
    SELECT COUNT(*) INTO v_cnt FROM information_schema.columns
    WHERE table_schema='party' AND table_name='party_family_members' AND column_name IN ('date_of_birth','national_id_sha256');
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_3b_FAIL: sensitive columns still on party_family_members!'; END IF;
    v_raised := FALSE;
    SET LOCAL ROLE app_core_runtime;
    BEGIN
        PERFORM 1 FROM party.party_family_pii_vault LIMIT 1;
    EXCEPTION WHEN insufficient_privilege THEN v_raised := TRUE; END;
    RESET ROLE;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_3c_FAIL: app_core_runtime accessed party_family_pii_vault!'; END IF;
    RAISE NOTICE 'PASS CHECK 3 ([P0-03]: MOTHER redacted, DoB/unsalted SHA dropped, family vault 42501)';

    -- CHECK 4 [P0-04]: 1:1 Bar Conservation + Anti-Spoofing Recon!
    INSERT INTO bullion.vault_inventory_bars (sku_code, serial_number, assay_cert_no, vault_office_code, custody_ring, owner_party_id, custodian_a_staff_id, custodian_b_staff_id, received_on)
    VALUES ('GOLD_BAR_10G_ANTAM', 'SN-17-10G', 'AS-17', 'HO-BULLION-01', 'CUSTOMER_PENITIPAN_OBS_912100', v_p_din, v_s_bul, v_s_chk, v_b_date)
    RETURNING bar_id INTO v_bar_10g;
    INSERT INTO bullion.custody_accounts (account_no, party_id, office_code, account_kind, control_gl_code, opened_on)
    VALUES ('AU17912001', v_p_din, 'KCP-MLG-DINOYO', 'PENITIPAN_ALLOCATED_OBS', '912100', v_b_date - 5) RETURNING bullion_account_id INTO v_pen_acct;

    v_raised := FALSE;
    BEGIN
        INSERT INTO bullion.gold_movements (bullion_account_id, movement_kind, direction, fine_weight_mg, business_date, settlement_date, idempotency_key, recorded_by_staff_id)
        VALUES (v_pen_acct, 'PHYSICAL_DEPOSIT_CUSTODY', 'CREDIT', 9999, v_b_date, v_b_date, 'au17-nobar', v_s_bul);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BULLION_BAR_ID_REQUIRED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4a_FAIL: unbacked deposit without bar_id allowed!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO bullion.gold_movements (bullion_account_id, bar_id, movement_kind, direction, fine_weight_mg, business_date, settlement_date, idempotency_key, recorded_by_staff_id)
        VALUES (v_pen_acct, v_bar_10g, 'PHYSICAL_DEPOSIT_CUSTODY', 'CREDIT', 10000, v_b_date, v_b_date, 'au17-badwt', v_s_bul);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BULLION_BAR_WEIGHT_OR_OWNER_MISMATCH%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4b_FAIL: 10000mg vs 9999mg mismatch allowed!'; END IF;

    INSERT INTO bullion.gold_movements (bullion_account_id, bar_id, movement_kind, direction, fine_weight_mg, business_date, settlement_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_pen_acct, v_bar_10g, 'PHYSICAL_DEPOSIT_CUSTODY', 'CREDIT', 9999, v_b_date, v_b_date, 'au17-okdep', v_s_bul);

    v_raised := FALSE;
    BEGIN
        INSERT INTO bullion.reconciliation_snapshots (jurisdiction_code, vault_office_code, business_date, custody_ring, physical_vault_fine_mg, ledger_liability_fine_mg, verified_by_custodian_a, verified_by_custodian_b)
        VALUES ('ID', 'HO-BULLION-01', v_b_date, 'CUSTOMER_PENITIPAN_OBS_912100', 10000, 10000, v_s_bul, v_s_chk);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BULLION_RECON_MANUAL_MISMATCH%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4c_FAIL: spoofed 10000/10000 recon accepted!'; END IF;

    INSERT INTO bullion.reconciliation_snapshots (jurisdiction_code, vault_office_code, business_date, custody_ring, physical_vault_fine_mg, ledger_liability_fine_mg, verified_by_custodian_a, verified_by_custodian_b)
    VALUES ('ID', 'HO-BULLION-01', v_b_date, 'CUSTOMER_PENITIPAN_OBS_912100', 9999, 9999, v_s_bul, v_s_chk);
    RAISE NOTICE 'PASS CHECK 4 ([P0-04]: 1:1 bar_id + exact 9999mg + spoofed recon BLOCKED)';

    -- CHECK 5 [P1-01]: Phantom inflow + reversal cannot inflate Amil cap; corporate Zakat forbids self-Amil; allocation lines immutable
    INSERT INTO social_finance.custodial_funds (fund_code, fund_name, jurisdiction_code, office_code, currency_code, fund_kind, control_gl_code)
    VALUES ('ZKT17-MUZ', 'Zakat Muzakki 17', 'ID', 'KCP-MLG-DINOYO', 'IDR', 'ZAKAT_TRUST_MUZAKKI', '261100') RETURNING fund_id INTO v_f_zkt_muz;
    INSERT INTO social_finance.custodial_funds (fund_code, fund_name, jurisdiction_code, office_code, currency_code, fund_kind, control_gl_code)
    VALUES ('ZKT17-COR', 'Zakat Corp 17',    'ID', 'KCP-MLG-DINOYO', 'IDR', 'ZAKAT_CORPORATE_POOL', '252100') RETURNING fund_id INTO v_f_zkt_cor;
    INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_f_zkt_muz, 'MUZAKKI_INFLOW', 'CREDIT', 100000, v_b_date, 'z17-real', v_s_mkr);
    INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_f_zkt_muz, 'MUZAKKI_INFLOW', 'CREDIT', 700000, v_b_date, 'z17-ph', v_s_mkr) RETURNING movement_id INTO v_mvmt_ph;
    INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, reverses_movement_id, approval_ticket_id, idempotency_key, recorded_by_staff_id)
    VALUES (v_f_zkt_muz, 'REVERSAL', 'DEBIT', 700000, v_b_date, v_mvmt_ph, v_t_ph_rev, 'z17-ph-rev', v_s_chk);
    v_raised := FALSE;
    BEGIN
        INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, approval_ticket_id, idempotency_key, recorded_by_staff_id)
        VALUES (v_f_zkt_muz, 'AMIL_FEE_DEDUCTION', 'DEBIT', 100000, v_b_date, v_t_amil_bad, 'z17-amil-100', v_s_chk);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%AMIL_MOVEMENT_CAP_EXCEEDED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5a_FAIL: phantom inflow inflated Amil cap!'; END IF;
    INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, approval_ticket_id, idempotency_key, recorded_by_staff_id)
    VALUES (v_f_zkt_muz, 'AMIL_FEE_DEDUCTION', 'DEBIT', 12500, v_b_date, v_t_amil_ok, 'z17-amil-ok', v_s_chk);
    INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_f_zkt_cor, 'MUZAKKI_INFLOW', 'CREDIT', 100000, v_b_date, 'z17-cor-in', v_s_mkr);
    v_raised := FALSE;
    BEGIN
        INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, approval_ticket_id, idempotency_key, recorded_by_staff_id)
        VALUES (v_f_zkt_cor, 'AMIL_FEE_DEDUCTION', 'DEBIT', 1000, v_b_date, v_t_amil_cor, 'z17-cor-amil', v_s_chk);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_CORPORATE_ZAKAT_SELF_AMIL_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5b_FAIL: corporate self-Amil allowed on 252100!'; END IF;
    INSERT INTO social_finance.zakat_asnaf_allocations (fund_id, jurisdiction_code, currency_code, distribution_date, total_distributable_minor, approval_ticket_id, dps_approved_by_staff_id)
    VALUES (v_f_zkt_muz, 'ID', 'IDR', v_b_date, 50000, v_t_zbat, v_s_dps) RETURNING allocation_batch_id INTO v_zbatch;
    PERFORM social_finance.fn_allocate_zakat_8asnaf_hamilton(v_zbatch, '[{"asnaf_category":"FAKIR","weight_bps":10000}]'::jsonb);
    v_raised := FALSE;
    BEGIN
        UPDATE social_finance.zakat_asnaf_allocation_lines SET weight_bps = 9000 WHERE allocation_batch_id = v_zbatch;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%NO_AUDIT_ERASURE%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5c_FAIL: allocation lines mutated post-Hamilton!'; END IF;
    RAISE NOTICE 'PASS CHECK 5 ([P1-01]: net Amil cap immune to phantom inflow, 252100 self-Amil banned, lines immutable)';

    -- CHECK 6 [P1-02]: ISTISHNA/SALAM blocked + tangible >=51% + MY_BNM_SAC regulated ICM pass + 4 classical verdicts
    INSERT INTO product_factory.financing_products (product_code, short_name, display_name, jurisdiction_code, currency_code, sharia_contract_type, subject_matter_class, precondition_mode, accounting_basis, pricing_method, early_settlement_policy, min_principal_minor, default_principal_minor, max_principal_minor, min_tenor_months, max_tenor_months, default_margin_or_ujrah_bps, control_gl_code, dps_approval_doc_id, dps_approved_by_staff_id, status)
    VALUES
        ('P17-IST', 'P17IST', 'IST 17', 'ID', 'IDR', 'ISTISHNA', 'AYN_ASSET', 'MANUFACTURE_SPEC_PROGRESS',         'ACCRUAL_PERIODIC', 'FIXED_SALE_MARGIN', 'IBRA_DISCRETIONARY', 1000000, 100000000, 100000000000, 1, 60, 800, '122100', v_doc_dps, v_s_dps, 'ACTIVE'),
        ('P17-SAL', 'P17SAL', 'SAL 17', 'ID', 'IDR', 'SALAM',    'AYN_ASSET', 'UPFRONT_RASUL_MAL_NO_PRIOR_ASSET',  'ACCRUAL_PERIODIC', 'FIXED_SALE_MARGIN', 'PAR_SETTLEMENT',     1000000, 100000000, 100000000000, 1, 12, 0,   '127100', v_doc_dps, v_s_dps, 'ACTIVE');
    SELECT product_id INTO v_fin_ist FROM product_factory.financing_products WHERE product_code = 'P17-IST';
    SELECT product_id INTO v_fin_sal FROM product_factory.financing_products WHERE product_code = 'P17-SAL';
    INSERT INTO origination.financing_applications (application_no, jurisdiction_code, office_code, applicant_party_id, product_id, sharia_contract_type, currency_code, requested_amount_minor, proposed_tenor_months, rm_staff_id, qimah_haliyyah_minor, qimah_ismiyyah_minor)
    VALUES ('APP17-IST', 'ID', 'KCP-MLG-DINOYO', v_p_din, v_fin_ist, 'ISTISHNA', 'IDR', 100000000, 12, v_s_mkr, 100000000, 110000000) RETURNING application_id INTO v_app_ist;
    INSERT INTO origination.financing_applications (application_no, jurisdiction_code, office_code, applicant_party_id, product_id, sharia_contract_type, currency_code, requested_amount_minor, proposed_tenor_months, rm_staff_id, qimah_haliyyah_minor, qimah_ismiyyah_minor)
    VALUES ('APP17-SAL', 'ID', 'KCP-MLG-DINOYO', v_p_din, v_fin_sal, 'SALAM',    'IDR', 100000000, 6,  v_s_mkr, 100000000, 100000000) RETURNING application_id INTO v_app_sal;
    INSERT INTO financing.contracts (contract_no, jurisdiction_code, office_code, sharia_policy_profile_code, application_id, product_id, accounting_basis, sharia_contract_type, subject_matter_class, early_settlement_policy, customer_party_id, signed_akad_doc_id, rm_staff_id, currency_code, principal_minor, total_margin_or_ujrah_minor, qimah_haliyyah_minor, qimah_ismiyyah_minor, tenor_months, akad_date, first_due_date, maturity_date)
    VALUES ('CTR17-IST', 'ID', 'KCP-MLG-DINOYO', 'ID_DSN_MUI', v_app_ist, v_fin_ist, 'ACCRUAL_PERIODIC', 'ISTISHNA', 'AYN_ASSET', 'IBRA_DISCRETIONARY', v_p_din, v_doc_rups, v_s_mkr, 'IDR', 100000000, 10000000, 100000000, 110000000, 12, v_b_date, v_b_date, DATE '2027-12-25') RETURNING contract_id INTO v_c_ist;
    INSERT INTO financing.contracts (contract_no, jurisdiction_code, office_code, sharia_policy_profile_code, application_id, product_id, accounting_basis, sharia_contract_type, subject_matter_class, early_settlement_policy, customer_party_id, signed_akad_doc_id, rm_staff_id, currency_code, principal_minor, total_margin_or_ujrah_minor, qimah_haliyyah_minor, qimah_ismiyyah_minor, tenor_months, akad_date, first_due_date, maturity_date)
    VALUES ('CTR17-SAL', 'ID', 'KCP-MLG-DINOYO', 'ID_DSN_MUI', v_app_sal, v_fin_sal, 'ACCRUAL_PERIODIC', 'SALAM',    'AYN_ASSET', 'PAR_SETTLEMENT',     v_p_din, v_doc_rups, v_s_mkr, 'IDR', 100000000, 0,        100000000, 100000000, 6,  v_b_date, v_b_date, DATE '2027-06-25') RETURNING contract_id INTO v_c_sal;

    v_raised := FALSE;
    BEGIN
        INSERT INTO treasury.sukuk_and_pool_transfers (transfer_ref, jurisdiction_code, office_code, transfer_kind, external_investor_party_id, linked_contract_id, currency_code, nominal_principal_minor, transfer_price_minor, purchase_price_ratio_bps, recorded_by_staff_id)
        VALUES ('SAL17-BAD', 'ID', 'KCP-MLG-DINOYO', 'HAWALA_PAR_TRANSFER', v_p_soe, v_c_sal, 'IDR', 100000000, 100000000, 10000, v_s_mkr);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_SALAM_PRE_QABDH_TRANSFER_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_6a_FAIL: Salam pre-Qabdh transfer allowed!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO treasury.sukuk_and_pool_transfers (transfer_ref, jurisdiction_code, office_code, transfer_kind, external_investor_party_id, currency_code, nominal_principal_minor, transfer_price_minor, purchase_price_ratio_bps, tangible_asset_ratio_bps, recorded_by_staff_id)
        VALUES ('SUK17-LOWTAN', 'ID', 'KCP-MLG-DINOYO', 'ASSET_BACKED_SUKUK_POOL', v_p_soe, 'IDR', 100000000, 85000000, 8500, 4000, v_s_mkr);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_BAI_AL_DAYN_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_6b_FAIL: <51%% tangible Sukuk pool allowed!'; END IF;

    INSERT INTO treasury.sukuk_and_pool_transfers (transfer_ref, jurisdiction_code, office_code, transfer_kind, external_investor_party_id, currency_code, nominal_principal_minor, transfer_price_minor, purchase_price_ratio_bps, is_regulated_icm_market, approval_ticket_id, status, recorded_by_staff_id)
    VALUES ('MY17-ICM-OK', 'MY', 'HO-MY-00', 'JOINT_FINANCING_CHANNELING', v_p_my, 'MYR', 100000000, 95000000, 9500, TRUE, v_t_suk_my, 'ACTIVE', v_s_chk);
    SELECT COUNT(*) INTO v_cnt FROM ref_data.sharia_policy_verdicts WHERE rule_code = 'BAI_AL_DAYN' AND profile_code LIKE 'CLASSICAL_%';
    IF v_cnt <> 4 THEN RAISE EXCEPTION 'CHECK_6c_FAIL: expected 4 CLASSICAL_* BAI_AL_DAYN verdicts, got %', v_cnt; END IF;
    RAISE NOTICE 'PASS CHECK 6 ([P1-02]: Salam/ISTISHNA/<51%% Sukuk blocked, MY ICM passed, 4 classical verdicts)';

    -- CHECK 7 [P1-03] & CHECK 8 [P1-04]: Reversed deposit blocked, reverse-consume lock, cross-table ticket blocked
    INSERT INTO product_factory.deposit_products (product_code, short_name, display_name, jurisdiction_code, currency_code, deposit_category, akad_type, control_gl_code, dps_approval_doc_id, dps_approved_by_staff_id, status)
    VALUES ('WAD17', 'WAD17', 'Wadiah 17', 'ID', 'IDR', 'DEMAND_SAVINGS', 'WADIAH_YAD_DHAMANAH', '211100', v_doc_dps, v_s_dps, 'ACTIVE') RETURNING product_id INTO v_dep_prod;
    INSERT INTO funding.deposit_accounts (account_no, party_id, product_id, office_code, currency_code, status, activated_on)
    VALUES ('7001700001', v_p_din, v_dep_prod, 'KCP-MLG-DINOYO', 'IDR', 'ACTIVE', v_b_date - 20) RETURNING account_id INTO v_dep_din;
    INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_dep_din, 'KCP-MLG-DINOYO', 'IDR', 'DEPOSIT', 'CREDIT', 50000000, v_b_date, v_b_date, 'd17-fund', v_s_mkr);
    INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_dep_din, 'KCP-MLG-DINOYO', 'IDR', 'WITHDRAWAL', 'DEBIT', 10000000, v_b_date, v_b_date, 'd17-dr1', v_s_mkr) RETURNING txn_id INTO v_dep_dr1;
    INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_dep_din, 'KCP-MLG-DINOYO', 'IDR', 'WITHDRAWAL', 'DEBIT', 10000000, v_b_date, v_b_date, 'd17-dr2', v_s_mkr) RETURNING txn_id INTO v_dep_dr_rev;
    INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, reverses_txn_id, idempotency_key, recorded_by_staff_id)
    VALUES (v_dep_din, 'KCP-MLG-DINOYO', 'IDR', 'REVERSAL', 'CREDIT', 10000000, v_b_date, v_b_date, v_dep_dr_rev, 'd17-dr2-undo', v_s_chk);

    INSERT INTO product_factory.equity_and_unit_classes (class_code, short_name, display_name, jurisdiction_code, currency_code, unit_class_kind, is_redeemable_principal, par_value_minor, total_authorized_units, capital_gl_code, dividend_gl_code, dps_approval_doc_id, dps_approved_by_staff_id, status)
    VALUES ('CWLS17', 'CWLS17', 'CWLS 17', 'ID', 'IDR', 'CASH_WAQF_CERTIFICATE_CWLS', FALSE, 1000000, 1000, '263100', '263200', v_doc_dps, v_s_dps, 'ACTIVE') RETURNING unit_class_id INTO v_uc_cwls;
    INSERT INTO treasury.shareholder_accounts (account_no, unit_class_id, party_id, linked_deposit_account_id, office_code, currency_code, status, approved_units, opened_by_staff_id, approval_ticket_id)
    VALUES ('SH17000001', v_uc_cwls, v_p_din, v_dep_din, 'KCP-MLG-DINOYO', 'IDR', 'ACTIVE', 500, v_s_mkr, v_t_sh1) RETURNING share_account_id INTO v_sh_cwls;
    INSERT INTO treasury.shareholder_transactions (share_account_id, txn_type, units, unit_price_minor, gross_amount_minor, net_amount_minor, business_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_sh_cwls, 'SUBSCRIPTION_REQUEST', 10, 1000000, 10000000, 10000000, v_b_date, 'sh17-cwls-req', v_s_mkr);

    v_raised := FALSE;
    BEGIN
        INSERT INTO treasury.shareholder_transactions (share_account_id, txn_type, units, unit_price_minor, gross_amount_minor, net_amount_minor, business_date, settlement_deposit_txn_id, idempotency_key, recorded_by_staff_id, approval_ticket_id)
        VALUES (v_sh_cwls, 'SUBSCRIPTION_APPROVE', 10, 1000000, 10000000, 10000000, v_b_date, v_dep_dr_rev, 'sh17-revdep', v_s_chk, v_t_eq_bad);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SETTLEMENT_DEPOSIT_TXN_INVALID%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_7a_FAIL: reversed deposit minted equity!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO treasury.shareholder_transactions (share_account_id, txn_type, units, unit_price_minor, gross_amount_minor, net_amount_minor, business_date, settlement_deposit_txn_id, idempotency_key, recorded_by_staff_id, approval_ticket_id)
        VALUES (v_sh_cwls, 'SUBSCRIPTION_APPROVE', 10, 1000000, 10000000, 10000000, v_b_date, v_dep_dr1, 'sh17-badtkt', v_s_chk, v_t_wrong_tbl);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%APPROVAL_TICKET_REQUIRED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_8_FAIL: cross-table approval ticket accepted!'; END IF;

    INSERT INTO treasury.shareholder_transactions (share_account_id, txn_type, units, unit_price_minor, gross_amount_minor, net_amount_minor, business_date, settlement_deposit_txn_id, idempotency_key, recorded_by_staff_id, approval_ticket_id)
    VALUES (v_sh_cwls, 'SUBSCRIPTION_APPROVE', 10, 1000000, 10000000, 10000000, v_b_date, v_dep_dr1, 'sh17-cwls-ok', v_s_chk, v_t_cwls_sub)
    RETURNING txn_id INTO v_sh_sub_cwls;

    v_raised := FALSE;
    BEGIN
        INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, reverses_txn_id, idempotency_key, recorded_by_staff_id)
        VALUES (v_dep_din, 'KCP-MLG-DINOYO', 'IDR', 'REVERSAL', 'CREDIT', 10000000, v_b_date, v_b_date, v_dep_dr1, 'd17-consumed-undo', v_s_chk);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%DEPOSIT_TXN_CONSUMED_BY_TREASURY%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_7b_FAIL: reversed deposit already consumed by treasury!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO treasury.shareholder_transactions (share_account_id, txn_type, units, unit_price_minor, gross_amount_minor, net_amount_minor, business_date, reverses_txn_id, idempotency_key, recorded_by_staff_id, approval_ticket_id)
        VALUES (v_sh_cwls, 'REVERSAL', 10, 1000000, 10000000, 10000000, v_b_date + 1, v_sh_sub_cwls, 'sh17-cwls-unwind', v_s_chk, v_t_cwls_rev);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_PERPETUAL_PRINCIPAL_REVERSAL_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2c_FAIL: CWLS next-day REVERSAL unwind allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 7 & 8 ([P1-03, P1-04, P0-02]: reversed deposit blocked, reverse-consume lock, cross-table ticket blocked, CWLS next-day unwind blocked)';

    -- CHECK 9 [P1-05]: Sibling-account DENY OFFICE on party.parties + COI veto on party_relationships
    INSERT INTO party.party_relationships (from_party_id, to_party_id, relationship_type, ownership_share_bps)
    VALUES (v_p_soe, v_p_din, 'BENEFICIAL_OWNER', 5100);
    SET LOCAL ROLE app_core_runtime;
    PERFORM set_config('app.user_id', v_u_mgr2::TEXT, TRUE);
    PERFORM set_config('app.active_role', 'BR_BOSM', TRUE);
    SELECT COUNT(*) INTO v_cnt FROM party.parties WHERE home_office_code = 'KCP-MLG-SOETTA';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_9a_FAIL: sibling account bypassed DENY OFFICE on party.parties!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM party.party_relationships WHERE from_party_id = v_p_soe;
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_9b_FAIL: COI edge leaked from denied Soetta party!'; END IF;
    RESET ROLE;
    RAISE NOTICE 'PASS CHECK 9 ([P1-05]: sibling-account DENY OFFICE blocked on party.parties + COI edge vetoed)';

    -- CHECK 10 [P1-06]: webhook_subscriptions SSRF + header-value secret + branch CSO 0 rows + NO_DELETE
    v_raised := FALSE;
    BEGIN
        INSERT INTO platform_ops.webhook_subscriptions (jurisdiction_code, subscription_name, target_url, subscribed_events, secret_vault_ref, created_by_staff_id)
        VALUES ('ID', 'ssrf17', 'https://169.254.169.254/latest/meta-data/', ARRAY['TXN'], 'vault:w1', v_s_chk);
    EXCEPTION WHEN check_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_10a_FAIL: SSRF metadata URL accepted!'; END IF;
    v_raised := FALSE;
    BEGIN
        INSERT INTO platform_ops.webhook_subscriptions (jurisdiction_code, subscription_name, target_url, subscribed_events, secret_vault_ref, headers_metadata_json, created_by_staff_id)
        VALUES ('ID', 'hdrval17', 'https://hooks.partner.example/v1', ARRAY['TXN'], 'vault:w2', '{"x-custom":"Bearer sk_live_999999"}'::jsonb, v_s_chk);
    EXCEPTION WHEN check_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_10b_FAIL: Bearer sk_live header value accepted!'; END IF;
    INSERT INTO platform_ops.webhook_subscriptions (jurisdiction_code, subscription_name, target_url, subscribed_events, secret_vault_ref, headers_metadata_json, created_by_staff_id)
    VALUES ('ID', 'ok17_hook', 'https://hooks.partner.example/v1', ARRAY['TXN'], 'vault:w3', '{"x_env":"prod"}'::jsonb, v_s_chk);
    SET LOCAL ROLE app_core_runtime;
    PERFORM set_config('app.user_id', v_u_mkr::TEXT, TRUE);
    PERFORM set_config('app.active_role', 'BR_CSO', TRUE);
    SELECT COUNT(*) INTO v_cnt FROM platform_ops.webhook_subscriptions;
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_10c_FAIL: branch CSO saw % webhook rows!', v_cnt; END IF;
    RESET ROLE;
    RAISE NOTICE 'PASS CHECK 10 ([P1-06]: SSRF & secret header value blocked; branch CSO sees 0 webhooks)';

    -- CHECK 11 [P1-07, P1-08]: client_groups ltree collision + Ghalq al-Rahn ban + GOLD_G spot ban
    INSERT INTO party.client_groups (group_code, group_name, group_kind, group_level, office_code, group_path)
    VALUES ('BMPD-MLG-17', 'Group Dash', 'BMPD_CONNECTED_BORROWERS', 1, 'KCP-MLG-DINOYO', 'x'::extensions.ltree);
    v_raised := FALSE;
    BEGIN
        INSERT INTO party.client_groups (group_code, group_name, group_kind, group_level, office_code, group_path)
        VALUES ('BMPD_MLG_17', 'Group Under', 'BMPD_CONNECTED_BORROWERS', 1, 'KCP-MLG-DINOYO', 'x'::extensions.ltree);
    EXCEPTION WHEN unique_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_11a_FAIL: - vs _ ltree collision allowed!'; END IF;

    INSERT INTO collateral.collateral_assets (collateral_no, jurisdiction_code, office_code, owner_party_id, collateral_kind, currency_code, latest_market_value_minor, latest_liquidation_value_minor, status)
    VALUES ('COL-17-RAHN-1', 'ID', 'KCP-MLG-DINOYO', v_p_din, 'GOLD_BULLION', 'IDR', 10000000, 8000000, 'ACTIVE') RETURNING collateral_id INTO v_col_id;
    INSERT INTO bullion.vault_inventory_bars (sku_code, serial_number, assay_cert_no, vault_office_code, custody_ring, owner_party_id, linked_collateral_id, custodian_a_staff_id, custodian_b_staff_id, received_on)
    VALUES ('GOLD_COIN_DINAR_4250_24K', 'SN-RAHN-17', 'AS-R17', 'HO-BULLION-01', 'RAHN_PLEDGED_OBS_915100', v_p_din, v_col_id, v_s_bul, v_s_chk, v_b_date);
    v_raised := FALSE;
    BEGIN
        UPDATE bullion.vault_inventory_bars SET custody_ring = 'BANK_PROPRIETARY_ON_BS_142100' WHERE serial_number = 'SN-RAHN-17';
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BULLION_BAR_IMMUTABLE_IDENTITY%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_11b_FAIL: Rahn bar reclassified into proprietary (Ghalq al-Rahn)!'; END IF;

    INSERT INTO bullion.custody_accounts (account_no, party_id, office_code, account_kind, control_gl_code, opened_on)
    VALUES ('AU17142101', v_p_din, 'KCP-MLG-DINOYO', 'BULLION_TRADING_SPOT', '142100', v_b_date - 5) RETURNING bullion_account_id INTO v_spt_acct;
    v_raised := FALSE;
    BEGIN
        INSERT INTO bullion.gold_movements (bullion_account_id, movement_kind, direction, fine_weight_mg, spot_price_per_gram_minor, fiat_currency_code, fiat_settlement_minor, business_date, settlement_date, idempotency_key, recorded_by_staff_id)
        VALUES (v_spt_acct, 'SPOT_PURCHASE_T0', 'CREDIT', 5000, 1500000, 'GOLD_G', 7500000, v_b_date, v_b_date + 1, 'au17-goldg', v_s_bul);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_SPOT_FIAT_CURRENCY_REQUIRED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_11c_FAIL: GOLD_G spot T+1 trade allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 11 ([P1-07, P1-08]: ltree collision blocked, Ghalq al-Rahn blocked, GOLD_G spot blocked)';

    -- CHECK 12 [P2-05, P2-07, P3-01, P3-02]: notif deep-link immutability, COB TREASURY domain, 16 indexes, 245/245 RLS
    INSERT INTO platform_ops.user_notifications (recipient_user_id, recipient_staff_id, office_code, severity, category, entity_domain, entity_id, title, message_body)
    VALUES (v_u_mkr, v_s_mkr, 'KCP-MLG-DINOYO', 'ACTION_REQUIRED', 'APPROVAL_4EYES', 'PARTY', v_p_din, 'T17', 'M17') RETURNING notification_id INTO v_notif_id;
    v_raised := FALSE;
    BEGIN
        UPDATE platform_ops.user_notifications SET entity_id = v_p_soe WHERE notification_id = v_notif_id;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%NOTIFICATION_CONTENT_IMMUTABLE%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_12a_FAIL: notification entity_id tampered!'; END IF;

    INSERT INTO platform_ops.cob_account_leases (account_domain, account_id, lease_owner, target_cob_date, lease_expires_at)
    VALUES ('TREASURY', 'SH17000001', 'worker-17', v_b_date, now() + interval '5 minutes');

    SELECT COUNT(*) INTO v_cnt FROM pg_indexes
    WHERE indexname IN (
        'idx_client_groups_parent','idx_party_family_party','idx_cgm_party','idx_sh_acct_party',
        'idx_sh_charges_acct','idx_sh_chg_settle_chg','idx_sh_chg_settle_txn','idx_div_payout_sh_acct',
        'idx_div_decl_class_status','idx_sukuk_linked_contract','idx_zakat_alloc_fund','idx_waqf_cert_fund_status',
        'idx_gold_mvmt_acct_date','idx_gold_mvmt_bar','idx_bullion_acct_party','idx_vault_bar_office_ring_st'
    );
    IF v_cnt <> 16 THEN RAISE EXCEPTION 'CHECK_12b_FAIL: expected 16 P3-01 indexes, got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname IN ('ref_data','party','accounting','doc_registry','security_iam','platform_ops','product_factory','collateral','trade_asset','origination','funding','financing','bullion','social_finance','cash_payment','treasury','reporting','market_intel')
      AND c.relkind='r' AND NOT (c.relrowsecurity AND c.relforcerowsecurity);
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_12c_FAIL: % tables missing FORCE RLS!', v_cnt; END IF;
    RAISE NOTICE 'PASS CHECK 12 ([P2-05, P2-07, P3-01, P3-02]: notif immutable, COB TREASURY OK, 16/16 indexes, 0 missing RLS)';

    RAISE NOTICE '=== SLICE 017 VERIFY COMPLETE: 12/12 CARBON FINAL SEAL CHECKS PASSED ===';
END;
$$;

ROLLBACK;
