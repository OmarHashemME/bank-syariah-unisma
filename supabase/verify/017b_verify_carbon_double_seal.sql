-- ============================================================================
-- VERIFICATION SUITE 017b: CARBON DOUBLE-SEAL CLOSURE PROOF
-- 10 surgical adversarial checks closing ALL 11 findings (2 P0 + 4 P1 + 4 P2 + 1 P3)
-- Wrapped in BEGIN ... ROLLBACK (zero leaked rows!)
-- ============================================================================

BEGIN;

DO $$
DECLARE
    v_b_date      DATE;
    v_s_mkr       UUID;
    v_s_chk       UUID;
    v_s_dps       UUID;
    v_s_bul       UUID;
    v_u_mkr       UUID;
    v_u_chk       UUID;
    v_u_dps       UUID;
    v_u_bul       UUID;
    v_doc_dps     UUID;
    v_doc_rups    UUID;
    v_p_din       UUID;
    v_p_din2      UUID;
    v_p_din3      UUID;
    v_p_soe       UUID;
    v_dep_prod    UUID;
    v_dep_din     UUID;
    v_dep_cr_div  UUID;
    v_dep_dr_eq   UUID;
    v_dep_dr_1    UUID;
    v_f_wqf_prp   UUID;
    v_f_wqf_tmp   UUID;
    v_cert_tmp    UUID;
    v_mv_tmp_ret  UUID;
    v_uc_eq       UUID;
    v_uc_cwls     UUID;
    v_sh_eq       UUID;
    v_sh_eq2      UUID;
    v_sh_cwls     UUID;
    v_sh_sub_cwls UUID;
    v_sh_sub_eq   UUID;
    v_sh_chg_pay  UUID;
    v_chg_id      UUID;
    v_decl_id     UUID;
    v_div_item_id UUID;
    v_pen_acct    UUID;
    v_tab_acct    UUID;
    v_spt_acct    UUID;
    v_bar_1       UUID;
    v_bar_2       UUID;
    v_grp_parent  UUID;
    v_grp_child   UUID;
    v_srv_id      UUID;
    v_q_id        UUID;
    v_notif_id    UUID;
    v_raised      BOOLEAN;
    v_cnt         INT;
    v_t_sa1       UUID;
    v_t_sa2       UUID;
    v_t_sacls     UUID;
    v_t_cwls_sub  UUID;
    v_t_cwls_rev  UUID;
    v_t_eq_sub    UUID;
    v_t_eq_red    UUID;
    v_t_chg_rev   UUID;
    v_t_div       UUID;
    v_t_suk1      UUID;
    v_t_wret1     UUID;
    v_t_wret_rev  UUID;
    v_t_wret2     UUID;
    v_t_au_wd     UUID;
    v_t_au_rev    UUID;
    v_t_zbat_self UUID;
    v_f_zkt       UUID;
    v_t_tmp_early UUID;
BEGIN
    SELECT ref_data.fn_current_business_date('ID') INTO v_b_date;

    -- Actors
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES
        ('NIP-17B-MKR', 'Maker 17b',   'ID', 'KCP-MLG-DINOYO', 'ACTIVE', DATE '2028-01-01'),
        ('NIP-17B-CHK', 'Checker 17b', 'ID', 'HO-00',          'ACTIVE', DATE '2028-01-01'),
        ('NIP-17B-DPS', 'DPS 17b',     'ID', 'HO-00',          'ACTIVE', DATE '2028-01-01'),
        ('NIP-17B-BUL', 'Bullion 17b', 'ID', 'HO-BULLION-01',  'ACTIVE', DATE '2028-01-01');
    SELECT staff_id INTO v_s_mkr FROM security_iam.staff WHERE employee_nip = 'NIP-17B-MKR';
    SELECT staff_id INTO v_s_chk FROM security_iam.staff WHERE employee_nip = 'NIP-17B-CHK';
    SELECT staff_id INTO v_s_dps FROM security_iam.staff WHERE employee_nip = 'NIP-17B-DPS';
    SELECT staff_id INTO v_s_bul FROM security_iam.staff WHERE employee_nip = 'NIP-17B-BUL';

    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_mkr, 'u17b_mkr') RETURNING user_id INTO v_u_mkr;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_chk, 'u17b_chk') RETURNING user_id INTO v_u_chk;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_dps, 'u17b_dps') RETURNING user_id INTO v_u_dps;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_bul, 'u17b_bul') RETURNING user_id INTO v_u_bul;

    INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
    VALUES
        (v_u_dps, v_s_dps, 'DPS_SC_MEM', 'HO-00',         'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_mkr, v_u_chk),
        (v_u_bul, v_s_bul, 'BUL_UNIT',   'HO-BULLION-01', 'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_mkr, v_u_chk);

    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES ('ID', 'HO-00', 'ID_FATWA_25Y', 'product_factory', 'dps-17b', 'DPS_OPINI', 'bss-worm', 's3://bss/dps17b.pdf', 'v1', 'application/pdf', 1024, repeat('a',64), DATE '2051-12-27', v_u_dps)
    RETURNING document_id INTO v_doc_dps;
    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES ('ID', 'HO-00', 'ID_AKAD_10Y', 'treasury', 'rups-17b', 'RUPS_RESOLUTION', 'bss-worm', 's3://bss/rups17b.pdf', 'v1', 'application/pdf', 1024, repeat('b',64), DATE '2036-12-27', v_u_chk)
    RETURNING document_id INTO v_doc_rups;

    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, party_roles, legal_name, display_name, kyc_status, activated_on)
    VALUES
        ('CIF-17B-D1', 'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', ARRAY['INVESTOR','CUSTOMER'], 'Cust 17b A', '17bA', 'ACTIVE', v_b_date - 60),
        ('CIF-17B-D2', 'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', ARRAY['INVESTOR','CUSTOMER'], 'Cust 17b B', '17bB', 'ACTIVE', v_b_date - 60),
        ('CIF-17B-D3', 'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', ARRAY['INVESTOR','CUSTOMER'], 'Cust 17b C', '17bC', 'ACTIVE', v_b_date - 60),
        ('CIF-17B-SO', 'ID', 'KCP-MLG-SOETTA', 'CORPORATE',  ARRAY['INVESTOR','CUSTOMER'], 'Corp 17b S', '17bS', 'ACTIVE', v_b_date - 60);
    SELECT party_id INTO v_p_din  FROM party.parties WHERE cif_no = 'CIF-17B-D1';
    SELECT party_id INTO v_p_din2 FROM party.parties WHERE cif_no = 'CIF-17B-D2';
    SELECT party_id INTO v_p_din3 FROM party.parties WHERE cif_no = 'CIF-17B-D3';
    SELECT party_id INTO v_p_soe  FROM party.parties WHERE cif_no = 'CIF-17B-SO';

    -- Helper tickets (all target-bound & unique)
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF','KCP-MLG-DINOYO','treasury','shareholder_accounts','{"t":1}'::jsonb,repeat('1',64),v_b_date,1,4,v_u_chk,v_s_chk,'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_sa1;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF','KCP-MLG-DINOYO','treasury','shareholder_accounts','{"t":2}'::jsonb,repeat('2',64),v_b_date,1,4,v_u_chk,v_s_chk,'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_sa2;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF','KCP-MLG-DINOYO','treasury','shareholder_accounts','{"t":3}'::jsonb,repeat('3',64),v_b_date,1,4,v_u_chk,v_s_chk,'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_sacls;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF','KCP-MLG-DINOYO','treasury','shareholder_transactions','{"t":4}'::jsonb,repeat('4',64),v_b_date,1,4,v_u_mkr,v_s_mkr,'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_cwls_sub;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF','KCP-MLG-DINOYO','treasury','shareholder_transactions','{"t":5}'::jsonb,repeat('5',64),v_b_date,1,4,v_u_mkr,v_s_mkr,'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_cwls_rev;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF','KCP-MLG-DINOYO','treasury','shareholder_transactions','{"t":6}'::jsonb,repeat('6',64),v_b_date,1,4,v_u_mkr,v_s_mkr,'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_eq_sub;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF','KCP-MLG-DINOYO','treasury','shareholder_transactions','{"t":7}'::jsonb,repeat('7',64),v_b_date,1,4,v_u_mkr,v_s_mkr,'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_eq_red;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF','KCP-MLG-DINOYO','treasury','shareholder_transactions','{"t":8}'::jsonb,repeat('8',64),v_b_date,1,4,v_u_mkr,v_s_mkr,'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_chg_rev;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF','HO-00','treasury','dividend_declarations','{"t":9}'::jsonb,repeat('9',64),v_b_date,1,4,v_u_mkr,v_s_mkr,'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_div;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF','KCP-MLG-DINOYO','treasury','sukuk_and_pool_transfers','{"t":10}'::jsonb,repeat('0',64),v_b_date,1,4,v_u_mkr,v_s_mkr,'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_suk1;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF','KCP-MLG-DINOYO','social_finance','fund_movements','{"t":11}'::jsonb,repeat('c',64),v_b_date,1,4,v_u_mkr,v_s_mkr,'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_wret1;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF','KCP-MLG-DINOYO','social_finance','fund_movements','{"t":12}'::jsonb,repeat('d',64),v_b_date,1,4,v_u_mkr,v_s_mkr,'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_wret_rev;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF','KCP-MLG-DINOYO','social_finance','fund_movements','{"t":13}'::jsonb,repeat('e',64),v_b_date,1,4,v_u_mkr,v_s_mkr,'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_wret2;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF','KCP-MLG-DINOYO','social_finance','fund_movements','{"t":14}'::jsonb,repeat('f',64),v_b_date,1,4,v_u_mkr,v_s_mkr,'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_tmp_early;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF','KCP-MLG-DINOYO','bullion','gold_movements','{"t":15}'::jsonb,repeat('a',64),v_b_date,1,4,v_u_mkr,v_s_mkr,'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_au_wd;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF','KCP-MLG-DINOYO','bullion','gold_movements','{"t":16}'::jsonb,repeat('b',64),v_b_date,1,4,v_u_mkr,v_s_mkr,'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_au_rev;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF','KCP-MLG-DINOYO','social_finance','zakat_asnaf_allocations','{"t":17}'::jsonb,repeat('1',63)||'9',v_b_date,1,4,v_u_dps,v_s_dps,'AWAITING_APPROVAL') RETURNING ticket_id INTO v_t_zbat_self;

    UPDATE platform_ops.approval_tickets SET status = 'APPROVED_EXECUTED'
    WHERE ticket_id IN (
        v_t_sa1, v_t_sa2, v_t_sacls, v_t_cwls_sub, v_t_cwls_rev, v_t_eq_sub, v_t_eq_red,
        v_t_chg_rev, v_t_div, v_t_suk1, v_t_wret1, v_t_wret_rev, v_t_wret2, v_t_tmp_early,
        v_t_au_wd, v_t_au_rev, v_t_zbat_self
    );

    -- CHECK 1 [NEW-P0-01]: Freeze parent ledger container core fields
    INSERT INTO social_finance.custodial_funds (fund_code, fund_name, jurisdiction_code, office_code, currency_code, fund_kind, control_gl_code, is_perpetual_principal)
    VALUES ('WQF17B-PRP', 'Perp 17b', 'ID', 'KCP-MLG-DINOYO', 'IDR', 'CASH_WAQF_PERPETUAL', '263100', TRUE) RETURNING fund_id INTO v_f_wqf_prp;
    v_raised := FALSE;
    BEGIN
        UPDATE social_finance.custodial_funds SET fund_kind = 'CASH_WAQF_TEMPORARY_MUAQQAT', is_perpetual_principal = FALSE WHERE fund_id = v_f_wqf_prp;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SOCIAL_FUND_CORE_IMMUTABLE%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_1a_FAIL: perpetual Waqf fund downgraded!'; END IF;

    INSERT INTO product_factory.equity_and_unit_classes (class_code, short_name, display_name, jurisdiction_code, currency_code, unit_class_kind, is_redeemable_principal, par_value_minor, total_authorized_units, capital_gl_code, dividend_gl_code, dps_approval_doc_id, dps_approved_by_staff_id, status)
    VALUES ('CWLS17B', 'CWLS17B', 'CWLS 17b', 'ID', 'IDR', 'CASH_WAQF_CERTIFICATE_CWLS', FALSE, 1000000, 1000, '263100', '263200', v_doc_dps, v_s_dps, 'ACTIVE') RETURNING unit_class_id INTO v_uc_cwls;
    v_raised := FALSE;
    BEGIN
        UPDATE product_factory.equity_and_unit_classes SET unit_class_kind = 'MUSYARAKAH_POOL_UNIT', is_redeemable_principal = TRUE WHERE unit_class_id = v_uc_cwls;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%UNIT_CLASS_CORE_IMMUTABLE%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_1b_FAIL: CWLS unit class reclassified to redeemable!'; END IF;

    INSERT INTO bullion.custody_accounts (account_no, party_id, office_code, account_kind, control_gl_code, opened_on)
    VALUES ('AU17B91201', v_p_din, 'KCP-MLG-DINOYO', 'PENITIPAN_ALLOCATED_OBS', '912100', v_b_date - 5) RETURNING bullion_account_id INTO v_pen_acct;
    v_raised := FALSE;
    BEGIN
        UPDATE bullion.custody_accounts SET account_kind = 'TABUNGAN_EMAS_ALLOCATED_OBS' WHERE bullion_account_id = v_pen_acct;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BULLION_ACCOUNT_CORE_IMMUTABLE%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_1c_FAIL: PENITIPAN account reclassified to TABUNGAN_EMAS!'; END IF;
    RAISE NOTICE 'PASS CHECK 1 ([NEW-P0-01]: custodial_funds, equity_and_unit_classes, custody_accounts core fields frozen)';

    -- CHECK 2 [NEW-P0-02]: Bar owner immutable + no resurrection of RELEASED_DELIVERED bar + 912100/142100 recon
    INSERT INTO bullion.vault_inventory_bars (sku_code, serial_number, assay_cert_no, vault_office_code, custody_ring, owner_party_id, custodian_a_staff_id, custodian_b_staff_id, received_on)
    VALUES ('GOLD_BAR_10G_ANTAM', 'SN-17B-1', 'AS-17B1', 'HO-BULLION-01', 'CUSTOMER_PENITIPAN_OBS_912100', v_p_din, v_s_bul, v_s_chk, v_b_date) RETURNING bar_id INTO v_bar_1;
    v_raised := FALSE;
    BEGIN
        UPDATE bullion.vault_inventory_bars SET owner_party_id = v_p_din2 WHERE bar_id = v_bar_1;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BULLION_BAR_IMMUTABLE_IDENTITY%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2a_FAIL: vault bar owner_party_id mutated!'; END IF;

    INSERT INTO bullion.gold_movements (bullion_account_id, bar_id, movement_kind, direction, fine_weight_mg, business_date, settlement_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_pen_acct, v_bar_1, 'PHYSICAL_DEPOSIT_CUSTODY', 'CREDIT', 9999, v_b_date, v_b_date, 'au17b-dep1', v_s_bul) RETURNING movement_id INTO v_bar_2;
    INSERT INTO bullion.gold_movements (bullion_account_id, bar_id, movement_kind, direction, fine_weight_mg, business_date, settlement_date, approval_ticket_id, idempotency_key, recorded_by_staff_id)
    VALUES (v_pen_acct, v_bar_1, 'PHYSICAL_WITHDRAWAL_CUSTODY', 'DEBIT', 9999, v_b_date, v_b_date, v_t_au_wd, 'au17b-wd1', v_s_bul);
    v_raised := FALSE;
    BEGIN
        INSERT INTO bullion.gold_movements (bullion_account_id, bar_id, movement_kind, direction, fine_weight_mg, business_date, settlement_date, reverses_movement_id, approval_ticket_id, idempotency_key, recorded_by_staff_id)
        VALUES (v_pen_acct, v_bar_1, 'REVERSAL', 'DEBIT', 9999, v_b_date, v_b_date, v_bar_2, v_t_au_rev, 'au17b-resurrect', v_s_bul);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BULLION_BAR_STATE_CONFLICT%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2b_FAIL: delivered gold bar resurrected to IN_VAULT!'; END IF;

    INSERT INTO bullion.custody_accounts (account_no, party_id, office_code, account_kind, control_gl_code, opened_on)
    VALUES ('AU17B91202', v_p_din, 'KCP-MLG-DINOYO', 'TABUNGAN_EMAS_ALLOCATED_OBS', '912100', v_b_date - 5) RETURNING bullion_account_id INTO v_tab_acct;
    INSERT INTO bullion.gold_movements (bullion_account_id, movement_kind, direction, fine_weight_mg, business_date, settlement_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_tab_acct, 'PHYSICAL_DEPOSIT_CUSTODY', 'CREDIT', 5000, v_b_date, v_b_date, 'au17b-tab-dep', v_s_bul);
    v_raised := FALSE;
    BEGIN
        INSERT INTO bullion.reconciliation_snapshots (jurisdiction_code, vault_office_code, business_date, custody_ring, physical_vault_fine_mg, ledger_liability_fine_mg, verified_by_custodian_a, verified_by_custodian_b)
        VALUES ('ID', 'HO-BULLION-01', v_b_date, 'CUSTOMER_PENITIPAN_OBS_912100', 0, 0, v_s_bul, v_s_chk);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BULLION_RECON_MANUAL_MISMATCH%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2c_FAIL: 912100 recon omitted TABUNGAN_EMAS_ALLOCATED_OBS!'; END IF;

    INSERT INTO bullion.custody_accounts (account_no, party_id, office_code, account_kind, control_gl_code, opened_on)
    VALUES ('AU17B14201', v_p_din, 'KCP-MLG-DINOYO', 'BULLION_TRADING_SPOT', '142100', v_b_date - 5) RETURNING bullion_account_id INTO v_spt_acct;
    INSERT INTO bullion.gold_movements (bullion_account_id, movement_kind, direction, fine_weight_mg, spot_price_per_gram_minor, fiat_currency_code, fiat_settlement_minor, business_date, settlement_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_spt_acct, 'SPOT_PURCHASE_T0', 'CREDIT', 2000, 1500000, 'IDR', 3000000, v_b_date, v_b_date, 'au17b-spot', v_s_bul);
    v_raised := FALSE;
    BEGIN
        INSERT INTO bullion.reconciliation_snapshots (jurisdiction_code, vault_office_code, business_date, custody_ring, physical_vault_fine_mg, ledger_liability_fine_mg, verified_by_custodian_a, verified_by_custodian_b)
        VALUES ('ID', 'HO-BULLION-01', v_b_date, 'BANK_PROPRIETARY_ON_BS_142100', 0, 0, v_s_bul, v_s_chk);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BULLION_RECON_MANUAL_MISMATCH%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2d_FAIL: 142100 recon omitted BULLION_TRADING_SPOT!'; END IF;
    RAISE NOTICE 'PASS CHECK 2 ([NEW-P0-02]: bar owner frozen, resurrection blocked, 912100+142100 recon strict)';

    -- Shared deposit setup for Checks 3, 4, 5, 6
    INSERT INTO product_factory.deposit_products (product_code, short_name, display_name, jurisdiction_code, currency_code, deposit_category, akad_type, control_gl_code, dps_approval_doc_id, dps_approved_by_staff_id, status)
    VALUES ('WAD17B', 'WAD17B', 'Wadiah 17b', 'ID', 'IDR', 'DEMAND_SAVINGS', 'WADIAH_YAD_DHAMANAH', '211100', v_doc_dps, v_s_dps, 'ACTIVE') RETURNING product_id INTO v_dep_prod;
    INSERT INTO funding.deposit_accounts (account_no, party_id, product_id, office_code, currency_code, status, activated_on)
    VALUES ('70017B0001', v_p_din, v_dep_prod, 'KCP-MLG-DINOYO', 'IDR', 'ACTIVE', v_b_date - 20) RETURNING account_id INTO v_dep_din;
    INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_dep_din, 'KCP-MLG-DINOYO', 'IDR', 'DEPOSIT', 'CREDIT', 50000000, v_b_date, v_b_date, 'd17b-fund', v_s_mkr) RETURNING txn_id INTO v_dep_cr_div;
    INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_dep_din, 'KCP-MLG-DINOYO', 'IDR', 'WITHDRAWAL', 'DEBIT', 10000000, v_b_date, v_b_date, 'd17b-dr-cwls', v_s_mkr) RETURNING txn_id INTO v_dep_dr_1;
    INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_dep_din, 'KCP-MLG-DINOYO', 'IDR', 'WITHDRAWAL', 'DEBIT', 5000000, v_b_date, v_b_date, 'd17b-dr-eq', v_s_mkr) RETURNING txn_id INTO v_dep_dr_eq;

    -- CHECK 3 [NEW-P1-01]: Dual-clock anti-spoofing (backdated CWLS reversal + future-dated Muaqqat return)
    INSERT INTO treasury.shareholder_accounts (account_no, unit_class_id, party_id, linked_deposit_account_id, office_code, currency_code, status, opened_by_staff_id, approval_ticket_id)
    VALUES ('SH17BCW01', v_uc_cwls, v_p_din, v_dep_din, 'KCP-MLG-DINOYO', 'IDR', 'ACTIVE', v_s_mkr, v_t_sa1) RETURNING share_account_id INTO v_sh_cwls;
    INSERT INTO treasury.shareholder_transactions (share_account_id, txn_type, units, unit_price_minor, gross_amount_minor, net_amount_minor, business_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_sh_cwls, 'SUBSCRIPTION_REQUEST', 10, 1000000, 10000000, 10000000, v_b_date - 1, 'sh17b-cw-req', v_s_mkr);
    INSERT INTO treasury.shareholder_transactions (share_account_id, txn_type, units, unit_price_minor, gross_amount_minor, net_amount_minor, business_date, settlement_deposit_txn_id, idempotency_key, recorded_by_staff_id, approval_ticket_id)
    VALUES (v_sh_cwls, 'SUBSCRIPTION_APPROVE', 10, 1000000, 10000000, 10000000, v_b_date - 1, v_dep_dr_1, 'sh17b-cw-app', v_s_chk, v_t_cwls_sub)
    RETURNING txn_id INTO v_sh_sub_cwls;
    v_raised := FALSE;
    BEGIN
        INSERT INTO treasury.shareholder_transactions (share_account_id, txn_type, units, unit_price_minor, gross_amount_minor, net_amount_minor, business_date, reverses_txn_id, idempotency_key, recorded_by_staff_id, approval_ticket_id)
        VALUES (v_sh_cwls, 'REVERSAL', 10, 1000000, 10000000, 10000000, v_b_date - 1, v_sh_sub_cwls, 'sh17b-cw-spoof', v_s_chk, v_t_cwls_rev);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_PERPETUAL_PRINCIPAL_REVERSAL_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_3a_FAIL: backdated CWLS reversal bypassed perpetual lock!'; END IF;

    INSERT INTO social_finance.custodial_funds (fund_code, fund_name, jurisdiction_code, office_code, currency_code, fund_kind, control_gl_code, is_perpetual_principal)
    VALUES ('WQF17B-TMP', 'Temp 17b', 'ID', 'KCP-MLG-DINOYO', 'IDR', 'CASH_WAQF_TEMPORARY_MUAQQAT', '263100', FALSE) RETURNING fund_id INTO v_f_wqf_tmp;
    INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_f_wqf_tmp, 'WAQF_ENDOWMENT_IN', 'CREDIT', 3000000, v_b_date - 5, 'w17b-tmp-in', v_s_mkr);
    INSERT INTO social_finance.waqf_certificates_and_projects (cert_no, fund_id, wakif_party_id, office_code, currency_code, waqf_duration_kind, principal_minor, endowment_date, maturity_date, mauquf_alaih_sector)
    VALUES ('WC17B-TMP', v_f_wqf_tmp, v_p_din, 'KCP-MLG-DINOYO', 'IDR', 'TEMPORARY_MUAQQAT', 3000000, v_b_date - 5, v_b_date + 30, 'SCHOOL') RETURNING waqf_cert_id INTO v_cert_tmp;
    v_raised := FALSE;
    BEGIN
        INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, linked_waqf_cert_id, approval_ticket_id, idempotency_key, recorded_by_staff_id)
        VALUES (v_f_wqf_tmp, 'WAQF_MUAQQAT_MATURITY_RETURN', 'DEBIT', 3000000, v_b_date + 30, v_cert_tmp, v_t_tmp_early, 'w17b-spoof-mat', v_s_chk);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%WAQF_NOT_YET_MATURED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_3b_FAIL: future-dated Muaqqat return bypassed maturity gate!'; END IF;
    RAISE NOTICE 'PASS CHECK 3 ([NEW-P1-01]: dual-clock anti-spoofing blocked backdated CWLS & future-dated Muaqqat)';

    -- CHECK 4 [NEW-P1-02]: 3 asymmetric treasury bypasses
    INSERT INTO product_factory.equity_and_unit_classes (class_code, short_name, display_name, jurisdiction_code, currency_code, unit_class_kind, is_redeemable_principal, par_value_minor, total_authorized_units, capital_gl_code, dividend_gl_code, dps_approval_doc_id, dps_approved_by_staff_id, status)
    VALUES ('EQ17B', 'EQ17B', 'Common 17b', 'ID', 'IDR', 'BUS_COMMON_EQUITY', TRUE, 100000, 10000, '411100', '431100', v_doc_dps, v_s_dps, 'ACTIVE') RETURNING unit_class_id INTO v_uc_eq;
    INSERT INTO treasury.shareholder_accounts (account_no, unit_class_id, party_id, linked_deposit_account_id, office_code, currency_code, status, opened_by_staff_id, approval_ticket_id)
    VALUES ('SH17BEQ01', v_uc_eq, v_p_din, v_dep_din, 'KCP-MLG-DINOYO', 'IDR', 'ACTIVE', v_s_mkr, v_t_sa2) RETURNING share_account_id INTO v_sh_eq;
    INSERT INTO treasury.shareholder_transactions (share_account_id, txn_type, units, unit_price_minor, gross_amount_minor, net_amount_minor, business_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_sh_eq, 'SUBSCRIPTION_REQUEST', 50, 100000, 5000000, 5000000, v_b_date, 'sh17b-eq-req', v_s_mkr);
    INSERT INTO treasury.shareholder_transactions (share_account_id, txn_type, units, unit_price_minor, gross_amount_minor, net_amount_minor, business_date, settlement_deposit_txn_id, idempotency_key, recorded_by_staff_id, approval_ticket_id)
    VALUES (v_sh_eq, 'SUBSCRIPTION_APPROVE', 50, 100000, 5000000, 5000000, v_b_date, v_dep_dr_eq, 'sh17b-eq-app', v_s_chk, v_t_eq_sub)
    RETURNING txn_id INTO v_sh_sub_eq;

    INSERT INTO treasury.dividend_declarations (unit_class_id, jurisdiction_code, currency_code, fiscal_period_start, fiscal_period_end, declaration_date, distributable_profit_minor, total_declared_dividend_minor, rups_resolution_doc_id, approval_ticket_id, declared_by_staff_id)
    VALUES (v_uc_eq, 'ID', 'IDR', v_b_date - 365, v_b_date, v_b_date, 50000000, 50000000, v_doc_rups, v_t_div, v_s_chk) RETURNING declaration_id INTO v_decl_id;

    -- 4c: COMPUTED UPDATE tamper + REVERSED terminal
    INSERT INTO treasury.dividend_payout_items (declaration_id, share_account_id, share_days, entitled_amount_minor, status)
    VALUES (v_decl_id, v_sh_eq, 30, 50000000, 'COMPUTED') RETURNING payout_item_id INTO v_div_item_id;
    v_raised := FALSE;
    BEGIN
        UPDATE treasury.dividend_payout_items SET entitled_amount_minor = 99999999 WHERE payout_item_id = v_div_item_id;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%DIVIDEND_ENTITLEMENT_IMMUTABLE%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4c1_FAIL: COMPUTED dividend entitled_amount_minor mutated!'; END IF;

    -- 4a: Mark PAID with v_dep_cr_div FIRST -> attempt REDEMPTION_SETTLE with v_dep_cr_div SECOND
    UPDATE treasury.dividend_payout_items SET deposit_txn_id = v_dep_cr_div, status = 'PAID' WHERE payout_item_id = v_div_item_id;
    v_raised := FALSE;
    BEGIN
        INSERT INTO treasury.shareholder_transactions (share_account_id, txn_type, units, unit_price_minor, gross_amount_minor, net_amount_minor, business_date, settlement_deposit_txn_id, idempotency_key, recorded_by_staff_id, approval_ticket_id)
        VALUES (v_sh_eq, 'REDEMPTION_SETTLE', 50, 100000, 5000000, 5000000, v_b_date, v_dep_cr_div, 'sh17b-dbl', v_s_chk, v_t_eq_red);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%DEPOSIT_TXN_DOUBLE_USE%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4a_FAIL: reverse-order CREDIT deposit double-spend allowed!'; END IF;

    UPDATE treasury.dividend_payout_items SET status = 'REVERSED' WHERE payout_item_id = v_div_item_id;
    v_raised := FALSE;
    BEGIN
        UPDATE treasury.dividend_payout_items SET status = 'PAID' WHERE payout_item_id = v_div_item_id;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%DIVIDEND_REVERSED_TERMINAL%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4c2_FAIL: REVERSED dividend payout reactivated!'; END IF;

    -- 4b: Reversed CHARGE_PAYMENT settling charges
    INSERT INTO product_factory.charge_definitions (charge_code, jurisdiction_code, currency_code, charge_name, charge_sharia_kind, target_gl_code, calculation_mode, default_amount_minor)
    VALUES ('CERT_FEE_17B', 'ID', 'IDR', 'Share Cert Fee 17b', 'TAZIR_CHARITY', '262100', 'FLAT_MINOR', 50000);
    INSERT INTO treasury.shareholder_charges (share_account_id, charge_code, amount_minor, maker_staff_id)
    VALUES (v_sh_eq, 'CERT_FEE_17B', 50000, v_s_mkr) RETURNING charge_id INTO v_chg_id;
    INSERT INTO treasury.shareholder_transactions (share_account_id, txn_type, units, unit_price_minor, gross_amount_minor, net_amount_minor, business_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_sh_eq, 'CHARGE_PAYMENT', 1, 50000, 50000, 50000, v_b_date, 'sh17b-chg1', v_s_mkr) RETURNING txn_id INTO v_sh_chg_pay;
    INSERT INTO treasury.shareholder_transactions (share_account_id, txn_type, units, unit_price_minor, gross_amount_minor, net_amount_minor, business_date, reverses_txn_id, idempotency_key, recorded_by_staff_id, approval_ticket_id)
    VALUES (v_sh_eq, 'REVERSAL', 1, 50000, 50000, 50000, v_b_date, v_sh_chg_pay, 'sh17b-chg1-rev', v_s_chk, v_t_chg_rev);
    v_raised := FALSE;
    BEGIN
        INSERT INTO treasury.shareholder_charge_settlements (charge_id, share_txn_id, amount_minor)
        VALUES (v_chg_id, v_sh_chg_pay, 50000);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%CHARGE_SETTLEMENT_TXN_INVALID%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4b_FAIL: reversed CHARGE_PAYMENT settled charge!'; END IF;
    RAISE NOTICE 'PASS CHECK 4 ([NEW-P1-02]: double-spend CREDIT, reversed CHARGE_PAYMENT, dividend UPDATE tampering all blocked)';

    -- CHECK 5 [NEW-P1-03]: Single-use tickets on shareholder_accounts/sukuk, ACTIVE->CLOSED replay, Zakat DPS self-approval
    v_raised := FALSE;
    BEGIN
        INSERT INTO treasury.shareholder_accounts (account_no, unit_class_id, party_id, office_code, currency_code, status, opened_by_staff_id, approval_ticket_id)
        VALUES ('SH17B-DUP', v_uc_eq, v_p_din2, 'KCP-MLG-DINOYO', 'IDR', 'ACTIVE', v_s_mkr, v_t_sa2);
    EXCEPTION WHEN unique_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5a_FAIL: duplicate ticket reused on shareholder_accounts!'; END IF;

    v_raised := FALSE;
    BEGIN
        UPDATE treasury.shareholder_accounts SET status = 'CLOSED' WHERE share_account_id = v_sh_eq;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%APPROVAL_TICKET_REPLAY_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5b_FAIL: ACTIVE->CLOSED replayed activation ticket!'; END IF;

    INSERT INTO treasury.sukuk_and_pool_transfers (transfer_ref, jurisdiction_code, office_code, transfer_kind, external_investor_party_id, currency_code, nominal_principal_minor, transfer_price_minor, purchase_price_ratio_bps, approval_ticket_id, status, recorded_by_staff_id)
    VALUES ('SUK17B-T1', 'ID', 'KCP-MLG-DINOYO', 'HAWALA_PAR_TRANSFER', v_p_soe, 'IDR', 100000, 100000, 10000, v_t_suk1, 'ACTIVE', v_s_chk);
    v_raised := FALSE;
    BEGIN
        INSERT INTO treasury.sukuk_and_pool_transfers (transfer_ref, jurisdiction_code, office_code, transfer_kind, external_investor_party_id, currency_code, nominal_principal_minor, transfer_price_minor, purchase_price_ratio_bps, approval_ticket_id, status, recorded_by_staff_id)
        VALUES ('SUK17B-T2', 'ID', 'KCP-MLG-DINOYO', 'HAWALA_PAR_TRANSFER', v_p_soe, 'IDR', 100000, 100000, 10000, v_t_suk1, 'ACTIVE', v_s_chk);
    EXCEPTION WHEN unique_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5c_FAIL: duplicate ticket reused on sukuk_and_pool_transfers!'; END IF;

    INSERT INTO social_finance.custodial_funds (fund_code, fund_name, jurisdiction_code, office_code, currency_code, fund_kind, control_gl_code)
    VALUES ('ZKT17B', 'Zakat 17b', 'ID', 'KCP-MLG-DINOYO', 'IDR', 'ZAKAT_TRUST_MUZAKKI', '261100') RETURNING fund_id INTO v_f_zkt;
    INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_f_zkt, 'MUZAKKI_INFLOW', 'CREDIT', 100000, v_b_date, 'z17b-in', v_s_mkr);
    v_raised := FALSE;
    BEGIN
        INSERT INTO social_finance.zakat_asnaf_allocations (fund_id, jurisdiction_code, currency_code, distribution_date, total_distributable_minor, approval_ticket_id, dps_approved_by_staff_id)
        VALUES (v_f_zkt, 'ID', 'IDR', v_b_date, 50000, v_t_zbat_self, v_s_dps);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%APPROVAL_TICKET_REQUIRED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5d_FAIL: self-approved Zakat batch allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 5 ([NEW-P1-03]: single-use ticket indexes, ACTIVE->CLOSED replay & Zakat DPS self-approval blocked)';

    -- CHECK 6 [NEW-P1-04]: Deposit single-reversal unique + mirror check
    INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_dep_din, 'KCP-MLG-DINOYO', 'IDR', 'DEPOSIT', 'CREDIT', 200000, v_b_date, v_b_date, 'd17b-m1', v_s_mkr) RETURNING txn_id INTO v_dep_dr_1;
    v_raised := FALSE;
    BEGIN
        INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, reverses_txn_id, idempotency_key, recorded_by_staff_id)
        VALUES (v_dep_din, 'KCP-MLG-DINOYO', 'IDR', 'REVERSAL', 'DEBIT', 100000, v_b_date, v_b_date, v_dep_dr_1, 'd17b-m1-bad', v_s_chk);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%DEPOSIT_REVERSAL_MIRROR_MISMATCH%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_6a_FAIL: mismatched amount deposit reversal allowed!'; END IF;
    INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, reverses_txn_id, idempotency_key, recorded_by_staff_id)
    VALUES (v_dep_din, 'KCP-MLG-DINOYO', 'IDR', 'REVERSAL', 'DEBIT', 200000, v_b_date, v_b_date, v_dep_dr_1, 'd17b-m1-ok', v_s_chk);
    v_raised := FALSE;
    BEGIN
        INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, reverses_txn_id, idempotency_key, recorded_by_staff_id)
        VALUES (v_dep_din, 'KCP-MLG-DINOYO', 'IDR', 'REVERSAL', 'DEBIT', 200000, v_b_date, v_b_date, v_dep_dr_1, 'd17b-m1-dup', v_s_chk);
    EXCEPTION WHEN unique_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_6b_FAIL: double deposit reversal allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 6 ([NEW-P1-04]: deposit reversal mirror check + single-reversal unique enforced)';

    -- CHECK 7 [NEW-P2-01]: Reversed Muaqqat return restores principal cap + ALLOCATED dividend_declaration locked
    UPDATE social_finance.waqf_certificates_and_projects SET status = status WHERE waqf_cert_id = v_cert_tmp;
    -- Create an already-matured temporary certificate to verify return -> reverse -> re-return
    INSERT INTO social_finance.waqf_certificates_and_projects (cert_no, fund_id, wakif_party_id, office_code, currency_code, waqf_duration_kind, principal_minor, endowment_date, maturity_date, mauquf_alaih_sector)
    VALUES ('WC17B-MAT', v_f_wqf_tmp, v_p_din2, 'KCP-MLG-DINOYO', 'IDR', 'TEMPORARY_MUAQQAT', 2000000, v_b_date - 30, v_b_date, 'MOSQUE') RETURNING waqf_cert_id INTO v_cert_tmp;
    INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, linked_waqf_cert_id, approval_ticket_id, idempotency_key, recorded_by_staff_id)
    VALUES (v_f_wqf_tmp, 'WAQF_MUAQQAT_MATURITY_RETURN', 'DEBIT', 2000000, v_b_date, v_cert_tmp, v_t_wret1, 'w17b-ret1', v_s_chk) RETURNING movement_id INTO v_mv_tmp_ret;
    INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, reverses_movement_id, approval_ticket_id, idempotency_key, recorded_by_staff_id)
    VALUES (v_f_wqf_tmp, 'REVERSAL', 'CREDIT', 2000000, v_b_date, v_mv_tmp_ret, v_t_wret_rev, 'w17b-ret1-rev', v_s_chk);
    INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, linked_waqf_cert_id, approval_ticket_id, idempotency_key, recorded_by_staff_id)
    VALUES (v_f_wqf_tmp, 'WAQF_MUAQQAT_MATURITY_RETURN', 'DEBIT', 2000000, v_b_date, v_cert_tmp, v_t_wret2, 'w17b-ret2', v_s_chk);

    UPDATE treasury.dividend_declarations SET status = 'ALLOCATED' WHERE declaration_id = v_decl_id;
    v_raised := FALSE;
    BEGIN
        UPDATE treasury.dividend_declarations SET total_declared_dividend_minor = 1000 WHERE declaration_id = v_decl_id;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%DIVIDEND_DECLARATION_LOCKED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_7b_FAIL: ALLOCATED dividend_declaration mutated!'; END IF;
    RAISE NOTICE 'PASS CHECK 7 ([NEW-P2-01]: reversed Muaqqat return freed cap + ALLOCATED declaration locked)';

    -- CHECK 8 [NEW-P2-02, NEW-P2-03]: client_groups downward check + survey question lock + <51% Sukuk with linked contract
    INSERT INTO party.client_groups (group_code, group_name, group_kind, group_level, office_code, group_path)
    VALUES ('GRP17B-P', 'Parent 17b', 'BMPD_CONNECTED_BORROWERS', 1, 'KCP-MLG-DINOYO', 'x'::extensions.ltree) RETURNING group_id INTO v_grp_parent;
    INSERT INTO party.client_groups (group_code, group_name, group_kind, group_level, parent_group_id, office_code, group_path)
    VALUES ('GRP17B-C', 'Child 17b', 'BMPD_CONNECTED_BORROWERS', 2, v_grp_parent, 'KCP-MLG-DINOYO', 'x'::extensions.ltree) RETURNING group_id INTO v_grp_child;
    v_raised := FALSE;
    BEGIN
        UPDATE party.client_groups SET group_level = 2 WHERE group_id = v_grp_parent;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%GROUP_LEVEL_INVALID%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_8a_FAIL: parent group_level raised >= child level!'; END IF;

    INSERT INTO social_finance.impact_surveys (survey_code, jurisdiction_code, methodology, survey_name, description, country_code, valid_period)
    VALUES ('SRV17B', 'ID', 'CIBEST', 'Survey 17b', 'Lock test', 'ID', daterange(v_b_date - 10, NULL, '[)')) RETURNING survey_id INTO v_srv_id;
    INSERT INTO social_finance.impact_survey_questions (survey_id, component_code, question_key, dimension_axis, question_text, sequence_no)
    VALUES (v_srv_id, 'COMP_1', 'Q1', 'MATERIAL', 'Original text', 1) RETURNING question_id INTO v_q_id;
    INSERT INTO social_finance.impact_scorecards (survey_id, party_id, office_code, assessment_wave, assessment_date, enumerator_staff_id)
    VALUES (v_srv_id, v_p_din3, 'KCP-MLG-DINOYO', 'BASELINE_PRE_DISBURSEMENT', v_b_date, v_s_mkr);
    v_raised := FALSE;
    BEGIN
        UPDATE social_finance.impact_survey_questions SET question_text = 'Tampered' WHERE question_id = v_q_id;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SURVEY_DEF_LOCKED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_8b_FAIL: impact_survey_questions mutated after scorecard!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO treasury.sukuk_and_pool_transfers (transfer_ref, jurisdiction_code, office_code, transfer_kind, external_investor_party_id, currency_code, nominal_principal_minor, transfer_price_minor, purchase_price_ratio_bps, tangible_asset_ratio_bps, recorded_by_staff_id)
        VALUES ('SUK17B-40', 'ID', 'KCP-MLG-DINOYO', 'ASSET_BACKED_SUKUK_POOL', v_p_soe, 'IDR', 100000, 90000, 9000, 4000, v_s_mkr);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_BAI_AL_DAYN_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_8c_FAIL: <51%% tangible Sukuk pool allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 8 ([NEW-P2-02, NEW-P2-03]: group downward check, survey question lock, <51%% Sukuk blocked)';

    -- CHECK 9 [NEW-P2-04]: Tightened SSRF regex on webhook_subscriptions
    FOREACH v_cnt IN ARRAY ARRAY[1,2,3,4] LOOP
        v_raised := FALSE;
        BEGIN
            INSERT INTO platform_ops.webhook_subscriptions (jurisdiction_code, subscription_name, target_url, subscribed_events, secret_vault_ref, created_by_staff_id)
            VALUES (
                'ID', 'bad_ssrf_' || v_cnt,
                CASE v_cnt
                    WHEN 1 THEN 'https://0.0.0.0/hook'
                    WHEN 2 THEN 'https://[fe80::1]/hook'
                    WHEN 3 THEN 'https://2130706433/hook'
                    ELSE 'https://hooks.example.com/v1#frag'
                END,
                ARRAY['TXN'], 'vault:ssrf' || v_cnt, v_s_chk
            );
        EXCEPTION WHEN check_violation THEN v_raised := TRUE; END;
        IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_9_FAIL: SSRF variant % accepted!', v_cnt; END IF;
    END LOOP;
    RAISE NOTICE 'PASS CHECK 9 ([NEW-P2-04]: 0.0.0.0, IPv6 literal, integer IP, and # fragment all blocked)';

    -- CHECK 10 [NEW-P3-01]: Privileges, notification_id immutability, COMPLETED_WITH_ERRORS > 0
    IF has_function_privilege('authenticated', 'party.verify_party_mother_maiden_name(uuid,text)', 'EXECUTE') THEN
        RAISE EXCEPTION 'CHECK_10a_FAIL: authenticated still has EXECUTE on verify_party_mother_maiden_name!';
    END IF;
    IF has_table_privilege('dba_maint_group', 'party.party_family_pii_vault', 'SELECT') THEN
        RAISE EXCEPTION 'CHECK_10b_FAIL: dba_maint_group has SELECT on party_family_pii_vault!';
    END IF;
    INSERT INTO platform_ops.user_notifications (recipient_user_id, recipient_staff_id, office_code, severity, category, title, message_body)
    VALUES (v_u_mkr, v_s_mkr, 'KCP-MLG-DINOYO', 'INFO', 'APPROVAL_4EYES', 'N17b', 'M17b') RETURNING notification_id INTO v_notif_id;
    v_raised := FALSE;
    BEGIN
        UPDATE platform_ops.user_notifications SET notification_id = gen_random_uuid() WHERE notification_id = v_notif_id;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%NOTIFICATION_CONTENT_IMMUTABLE%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_10c_FAIL: notification_id PK mutated!'; END IF;
    v_raised := FALSE;
    BEGIN
        INSERT INTO platform_ops.bulk_import_jobs (jurisdiction_code, office_code, target_domain, source_doc_id, idempotency_key, total_rows, success_rows, failed_rows, status, submitted_by_staff_id)
        VALUES ('ID', 'KCP-MLG-DINOYO', 'PARTIES_CIF', v_doc_rups, 'imp-17b-bad', 10, 10, 0, 'COMPLETED_WITH_ERRORS', v_s_mkr);
    EXCEPTION WHEN check_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_10d_FAIL: COMPLETED_WITH_ERRORS allowed with failed_rows=0!'; END IF;
    RAISE NOTICE 'PASS CHECK 10 ([NEW-P3-01]: revokes, notification_id immutable, COMPLETED_WITH_ERRORS guard)';

    RAISE NOTICE '=== SLICE 017b VERIFY COMPLETE: 10/10 CARBON DOUBLE-SEAL CHECKS PASSED ===';
END;
$$;

ROLLBACK;
