-- ============================================================================
-- VERIFICATION SUITE 016: XHIGH RED-TEAM HARDENING OF SLICES 013–015
-- Updated for Slice 017 target-bound tickets & exact 4249mg 24K Dinar bar proof
-- Wrapped in BEGIN ... ROLLBACK — zero synthetic leaks!
-- ============================================================================

BEGIN;

DO $$
DECLARE
    v_b_date         DATE;
    v_s_maker        UUID;
    v_s_checker      UUID;
    v_s_dps          UUID;
    v_s_bul          UUID;
    v_s_din          UUID;
    v_u_maker        UUID;
    v_u_checker      UUID;
    v_u_dps          UUID;
    v_u_bul          UUID;
    v_u_din          UUID;
    v_doc_dps        UUID;
    v_doc_rups       UUID;
    v_doc_csv        UUID;
    v_tkt_sh_a1      UUID;
    v_tkt_sh_a2      UUID;
    v_tkt_st_bad     UUID;
    v_tkt_st_app     UUID;
    v_tkt_st_dbl     UUID;
    v_tkt_st_lck     UUID;
    v_tkt_st_rev     UUID;
    v_tkt_div_eq     UUID;
    v_tkt_div_cw     UUID;
    v_tkt_suk_bad    UUID;
    v_tkt_sf_wrev    UUID;
    v_tkt_sf_amil    UUID;
    v_tkt_sf_zbat    UUID;
    v_tkt_au_rev     UUID;
    v_p_din          UUID;
    v_p_soe          UUID;
    v_p_sup          UUID;
    v_p_self         UUID;
    v_dep_prod       UUID;
    v_dep_din        UUID;
    v_dep_cr         UUID;
    v_dep_dr1        UUID;
    v_dep_dr2        UUID;
    v_dep_div_cr     UUID;
    v_uc_eq          UUID;
    v_uc_cwls        UUID;
    v_sh_eq          UUID;
    v_sh_cwls        UUID;
    v_sh_txn_app     UUID;
    v_approved_u     BIGINT;
    v_issued_u       BIGINT;
    v_decl_eq        UUID;
    v_decl_cwls      UUID;
    v_fin_prod       UUID;
    v_app_mrb        UUID;
    v_c_mrb          UUID;
    v_f_waqf         UUID;
    v_f_zakat        UUID;
    v_wqf_in_mvmt    UUID;
    v_survey_id      UUID;
    v_bar_24k        UUID;
    v_b_pen          UUID;
    v_b_dep_mvmt     UUID;
    v_grp_new_top    UUID;
    v_grp_mid        UUID;
    v_grp_sub        UUID;
    v_sub_path       TEXT;
    v_cnt            INT;
    v_read_at        TIMESTAMPTZ;
    v_notif_id       UUID;
    v_raised         BOOLEAN;
BEGIN
    SELECT ref_data.fn_current_business_date('ID') INTO v_b_date;

    -- Shared actors
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-16-MKR', 'Maker 16', 'ID', 'KCP-MLG-DINOYO', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_maker;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-16-CHK', 'Checker 16', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_checker;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-16-DPS', 'DPS 16', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_dps;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-16-BUL', 'Bullion 16', 'ID', 'HO-BULLION-01', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_bul;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-16-DIN', 'Dinoyo RM 16', 'ID', 'KCP-MLG-DINOYO', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_din;

    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_maker,   'u16_mkr') RETURNING user_id INTO v_u_maker;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_checker, 'u16_chk') RETURNING user_id INTO v_u_checker;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_dps,     'u16_dps') RETURNING user_id INTO v_u_dps;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_bul,     'u16_bul') RETURNING user_id INTO v_u_bul;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_din,     'u16_din') RETURNING user_id INTO v_u_din;

    INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
    VALUES
        (v_u_dps, v_s_dps, 'DPS_SC_MEM', 'HO-00',          'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker),
        (v_u_bul, v_s_bul, 'BUL_UNIT',   'HO-BULLION-01',  'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker),
        (v_u_din, v_s_din, 'BR_RET_RM',  'KCP-MLG-DINOYO', 'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker);

    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES ('ID', 'HO-00', 'ID_FATWA_25Y', 'product_factory', 'dps-16', 'DPS_OPINI', 'bss-worm', 's3://bss/dps16.pdf', 'v1', 'application/pdf', 1024, repeat('a',64), DATE '2051-12-27', v_u_dps)
    RETURNING document_id INTO v_doc_dps;
    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES ('ID', 'HO-00', 'ID_AKAD_10Y', 'treasury', 'rups-16', 'RUPS_RESOLUTION', 'bss-worm', 's3://bss/rups16.pdf', 'v1', 'application/pdf', 1024, repeat('b',64), DATE '2036-12-27', v_u_checker)
    RETURNING document_id INTO v_doc_rups;
    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES ('ID', 'KCP-MLG-DINOYO', 'ID_AKAD_10Y', 'platform_ops', 'csv-16', 'BULK_CSV', 'bss-worm', 's3://bss/csv16.csv', 'v1', 'text/csv', 512, repeat('c',64), DATE '2036-12-27', v_u_maker)
    RETURNING document_id INTO v_doc_csv;

    -- Distinct target-bound approved tickets (maker <> executor!)
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'treasury', 'shareholder_accounts',     '{"a":1}'::jsonb, repeat('1',64), v_b_date, 1, 4, v_u_checker, v_s_checker, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_sh_a1;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'treasury', 'shareholder_accounts',     '{"a":2}'::jsonb, repeat('2',64), v_b_date, 1, 4, v_u_checker, v_s_checker, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_sh_a2;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'treasury', 'shareholder_transactions', '{"t":1}'::jsonb, repeat('3',64), v_b_date, 1, 4, v_u_maker,   v_s_maker,   'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_st_bad;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'treasury', 'shareholder_transactions', '{"t":2}'::jsonb, repeat('4',64), v_b_date, 1, 4, v_u_maker,   v_s_maker,   'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_st_app;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'treasury', 'shareholder_transactions', '{"t":3}'::jsonb, repeat('5',64), v_b_date, 1, 4, v_u_maker,   v_s_maker,   'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_st_dbl;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'treasury', 'shareholder_transactions', '{"t":4}'::jsonb, repeat('6',64), v_b_date, 1, 4, v_u_maker,   v_s_maker,   'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_st_lck;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'treasury', 'shareholder_transactions', '{"t":5}'::jsonb, repeat('7',64), v_b_date, 1, 4, v_u_maker,   v_s_maker,   'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_st_rev;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'HO-00',          'treasury', 'dividend_declarations',    '{"d":1}'::jsonb, repeat('8',64), v_b_date, 1, 4, v_u_maker,   v_s_maker,   'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_div_eq;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'HO-00',          'treasury', 'dividend_declarations',    '{"d":2}'::jsonb, repeat('9',64), v_b_date, 1, 4, v_u_maker,   v_s_maker,   'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_div_cw;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'treasury', 'sukuk_and_pool_transfers', '{"k":1}'::jsonb, repeat('a',64), v_b_date, 1, 4, v_u_checker, v_s_checker, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_suk_bad;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'social_finance', 'fund_movements',     '{"s":1}'::jsonb, repeat('b',64), v_b_date, 1, 4, v_u_maker,   v_s_maker,   'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_sf_wrev;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'social_finance', 'fund_movements',     '{"s":2}'::jsonb, repeat('c',64), v_b_date, 1, 4, v_u_maker,   v_s_maker,   'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_sf_amil;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'social_finance', 'zakat_asnaf_allocations', '{"z":1}'::jsonb, repeat('d',64), v_b_date, 1, 4, v_u_maker, v_s_maker, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_sf_zbat;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'HO-BULLION-01',  'bullion',        'gold_movements',     '{"g":1}'::jsonb, repeat('e',64), v_b_date, 1, 4, v_u_maker,   v_s_maker,   'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_au_rev;
    UPDATE platform_ops.approval_tickets SET status = 'APPROVED_EXECUTED'
    WHERE ticket_id IN (v_tkt_sh_a1, v_tkt_sh_a2, v_tkt_st_bad, v_tkt_st_app, v_tkt_st_dbl, v_tkt_st_lck, v_tkt_st_rev, v_tkt_div_eq, v_tkt_div_cw, v_tkt_suk_bad, v_tkt_sf_wrev, v_tkt_sf_amil, v_tkt_sf_zbat, v_tkt_au_rev);

    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, party_roles, legal_name, display_name, kyc_status, activated_on)
    VALUES
        ('CIF-16-DIN',  'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', ARRAY['INVESTOR','CUSTOMER'], 'Cust D 16', 'Cust D', 'ACTIVE', v_b_date - 60),
        ('CIF-16-SOE',  'ID', 'KCP-MLG-SOETTA', 'CORPORATE',  ARRAY['INVESTOR','CUSTOMER'], 'Corp S 16', 'Corp S', 'ACTIVE', v_b_date - 60),
        ('CIF-16-SUP',  'ID', 'HO-00',          'CORPORATE',  ARRAY['COMMERCIAL_SUPPLIER'], 'Vend 16',   'Vend16', 'ACTIVE', v_b_date - 60);
    SELECT party_id INTO v_p_din FROM party.parties WHERE cif_no = 'CIF-16-DIN';
    SELECT party_id INTO v_p_soe FROM party.parties WHERE cif_no = 'CIF-16-SOE';
    SELECT party_id INTO v_p_sup FROM party.parties WHERE cif_no = 'CIF-16-SUP';

    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, party_roles, legal_name, display_name, kyc_status, is_staff_flag, linked_staff_id, activated_on)
    VALUES ('CIF-16-SELF', 'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', ARRAY['CUSTOMER'], 'Staff Self 16', 'Self16', 'ACTIVE', TRUE, v_s_maker, v_b_date - 60)
    RETURNING party_id INTO v_p_self;

    INSERT INTO product_factory.deposit_products (product_code, short_name, display_name, jurisdiction_code, currency_code, deposit_category, akad_type, control_gl_code, dps_approval_doc_id, dps_approved_by_staff_id, status)
    VALUES ('WADIAH_16', 'WAD16', 'Wadiah 16', 'ID', 'IDR', 'DEMAND_SAVINGS', 'WADIAH_YAD_DHAMANAH', '211100', v_doc_dps, v_s_dps, 'ACTIVE')
    RETURNING product_id INTO v_dep_prod;
    INSERT INTO funding.deposit_accounts (account_no, party_id, product_id, office_code, currency_code, status, activated_on)
    VALUES ('7001600001', v_p_din, v_dep_prod, 'KCP-MLG-DINOYO', 'IDR', 'ACTIVE', v_b_date - 30) RETURNING account_id INTO v_dep_din;

    INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_dep_din, 'KCP-MLG-DINOYO', 'IDR', 'DEPOSIT', 'CREDIT', 100000000, v_b_date, v_b_date, 'd16-cr', v_s_maker) RETURNING txn_id INTO v_dep_cr;
    INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_dep_din, 'KCP-MLG-DINOYO', 'IDR', 'WITHDRAWAL', 'DEBIT', 10000000, v_b_date, v_b_date, 'd16-dr1', v_s_maker) RETURNING txn_id INTO v_dep_dr1;
    INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_dep_din, 'KCP-MLG-DINOYO', 'IDR', 'WITHDRAWAL', 'DEBIT', 10000000, v_b_date, v_b_date, 'd16-dr2', v_s_maker) RETURNING txn_id INTO v_dep_dr2;
    INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_dep_din, 'KCP-MLG-DINOYO', 'IDR', 'PROFIT_DISTRIBUTION', 'CREDIT', 500, v_b_date, v_b_date, 'd16-div', v_s_maker) RETURNING txn_id INTO v_dep_div_cr;

    INSERT INTO product_factory.equity_and_unit_classes (
        class_code, short_name, display_name, jurisdiction_code, currency_code, unit_class_kind,
        par_value_minor, total_authorized_units, lockin_period_days, capital_gl_code, dividend_gl_code,
        dps_approval_doc_id, dps_approved_by_staff_id, status
    ) VALUES ('BUS_EQ_16', 'BUSEQ16', 'BUS Equity 16', 'ID', 'IDR', 'BUS_COMMON_EQUITY', 100000, 10000, 90, '411100', '431100', v_doc_dps, v_s_dps, 'ACTIVE')
    RETURNING unit_class_id INTO v_uc_eq;

    INSERT INTO product_factory.equity_and_unit_classes (
        class_code, short_name, display_name, jurisdiction_code, currency_code, unit_class_kind,
        is_redeemable_principal, par_value_minor, total_authorized_units, capital_gl_code, dividend_gl_code,
        dps_approval_doc_id, dps_approved_by_staff_id, status
    ) VALUES ('CWLS_16', 'CWLS16', 'CWLS 16', 'ID', 'IDR', 'CASH_WAQF_CERTIFICATE_CWLS', FALSE, 1000000, 1000, '263100', '263200', v_doc_dps, v_s_dps, 'ACTIVE')
    RETURNING unit_class_id INTO v_uc_cwls;

    INSERT INTO treasury.shareholder_accounts (account_no, unit_class_id, party_id, linked_deposit_account_id, office_code, currency_code, status, activated_on, opened_by_staff_id, approval_ticket_id)
    VALUES ('SH16000001', v_uc_eq,   v_p_din, v_dep_din, 'KCP-MLG-DINOYO', 'IDR', 'ACTIVE', v_b_date - 10, v_s_maker, v_tkt_sh_a1) RETURNING share_account_id INTO v_sh_eq;
    INSERT INTO treasury.shareholder_accounts (account_no, unit_class_id, party_id, linked_deposit_account_id, office_code, currency_code, status, activated_on, opened_by_staff_id, approval_ticket_id)
    VALUES ('SH16000002', v_uc_cwls, v_p_din, v_dep_din, 'KCP-MLG-DINOYO', 'IDR', 'ACTIVE', v_b_date - 10, v_s_maker, v_tkt_sh_a2) RETURNING share_account_id INTO v_sh_cwls;

    -- CHECK 1: Double-spend + CREDIT direction + lock-in + REAL REVERSAL
    INSERT INTO treasury.shareholder_transactions (share_account_id, txn_type, units, unit_price_minor, gross_amount_minor, net_amount_minor, business_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_sh_eq, 'SUBSCRIPTION_REQUEST', 100, 100000, 10000000, 10000000, v_b_date, 'sh16-req', v_s_maker);

    v_raised := FALSE;
    BEGIN
        INSERT INTO treasury.shareholder_transactions (share_account_id, txn_type, units, unit_price_minor, gross_amount_minor, net_amount_minor, business_date, settlement_deposit_txn_id, idempotency_key, recorded_by_staff_id, approval_ticket_id)
        VALUES (v_sh_eq, 'SUBSCRIPTION_APPROVE', 100, 100000, 10000000, 10000000, v_b_date, v_dep_cr, 'sh16-app-bad-dir', v_s_checker, v_tkt_st_bad);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%SETTLEMENT_DEPOSIT_TXN_INVALID%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_1a_FAIL: wrong direction deposit txn accepted!'; END IF;

    INSERT INTO treasury.shareholder_transactions (share_account_id, txn_type, units, unit_price_minor, gross_amount_minor, net_amount_minor, business_date, settlement_deposit_txn_id, idempotency_key, recorded_by_staff_id, approval_ticket_id)
    VALUES (v_sh_eq, 'SUBSCRIPTION_APPROVE', 100, 100000, 10000000, 10000000, v_b_date, v_dep_dr1, 'sh16-app-ok', v_s_checker, v_tkt_st_app)
    RETURNING txn_id INTO v_sh_txn_app;

    INSERT INTO treasury.shareholder_transactions (share_account_id, txn_type, units, unit_price_minor, gross_amount_minor, net_amount_minor, business_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_sh_cwls, 'SUBSCRIPTION_REQUEST', 10, 1000000, 10000000, 10000000, v_b_date, 'sh16-cwls-req', v_s_maker);
    v_raised := FALSE;
    BEGIN
        INSERT INTO treasury.shareholder_transactions (share_account_id, txn_type, units, unit_price_minor, gross_amount_minor, net_amount_minor, business_date, settlement_deposit_txn_id, idempotency_key, recorded_by_staff_id, approval_ticket_id)
        VALUES (v_sh_cwls, 'SUBSCRIPTION_APPROVE', 10, 1000000, 10000000, 10000000, v_b_date, v_dep_dr1, 'sh16-dbl-spend', v_s_checker, v_tkt_st_dbl);
    EXCEPTION WHEN unique_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_1b_FAIL: double-spend settlement_deposit_txn_id accepted!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO treasury.shareholder_transactions (share_account_id, txn_type, units, unit_price_minor, gross_amount_minor, net_amount_minor, business_date, settlement_deposit_txn_id, idempotency_key, recorded_by_staff_id, approval_ticket_id)
        VALUES (v_sh_eq, 'REDEMPTION_SETTLE', 10, 100000, 1000000, 1000000, v_b_date, v_dep_div_cr, 'sh16-lockin', v_s_checker, v_tkt_st_lck);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%LOCKIN_PERIOD_ACTIVE%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_1c_FAIL: lock-in redemption allowed!'; END IF;

    INSERT INTO treasury.shareholder_transactions (share_account_id, txn_type, units, unit_price_minor, gross_amount_minor, net_amount_minor, business_date, reverses_txn_id, idempotency_key, recorded_by_staff_id, approval_ticket_id)
    VALUES (v_sh_eq, 'REVERSAL', 100, 100000, 10000000, 10000000, v_b_date, v_sh_txn_app, 'sh16-rev-ok', v_s_checker, v_tkt_st_rev);
    SELECT approved_units INTO v_approved_u FROM treasury.shareholder_accounts WHERE share_account_id = v_sh_eq;
    SELECT total_issued_units INTO v_issued_u FROM product_factory.equity_and_unit_classes WHERE unit_class_id = v_uc_eq;
    IF v_approved_u <> 0 OR v_issued_u <> 0 THEN
        RAISE EXCEPTION 'CHECK_1d_FAIL: REVERSAL did not restore balances (approved=%, issued=%)!', v_approved_u, v_issued_u;
    END IF;
    RAISE NOTICE 'PASS CHECK 1 (Double-spend blocked, CREDIT direction blocked, lock-in enforced, REVERSAL restored 0/0)';

    -- CHECK 2: Dividend overallocation + CWLS Wakif personal profit ban
    INSERT INTO treasury.dividend_declarations (unit_class_id, jurisdiction_code, currency_code, fiscal_period_start, fiscal_period_end, declaration_date, distributable_profit_minor, total_declared_dividend_minor, rups_resolution_doc_id, approval_ticket_id, declared_by_staff_id)
    VALUES (v_uc_eq, 'ID', 'IDR', v_b_date - 365, v_b_date, v_b_date, 1000, 500, v_doc_rups, v_tkt_div_eq, v_s_checker) RETURNING declaration_id INTO v_decl_eq;

    v_raised := FALSE;
    BEGIN
        INSERT INTO treasury.dividend_payout_items (declaration_id, share_account_id, share_days, entitled_amount_minor)
        VALUES (v_decl_eq, v_sh_eq, 10, 600);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%DIVIDEND_OVERALLOCATION_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2a_FAIL: dividend overallocation allowed!'; END IF;

    INSERT INTO treasury.dividend_declarations (unit_class_id, jurisdiction_code, currency_code, fiscal_period_start, fiscal_period_end, declaration_date, distributable_profit_minor, total_declared_dividend_minor, rups_resolution_doc_id, approval_ticket_id, declared_by_staff_id)
    VALUES (v_uc_cwls, 'ID', 'IDR', v_b_date - 365, v_b_date, v_b_date, 1000, 500, v_doc_rups, v_tkt_div_cw, v_s_checker) RETURNING declaration_id INTO v_decl_cwls;

    v_raised := FALSE;
    BEGIN
        INSERT INTO treasury.dividend_payout_items (declaration_id, share_account_id, share_days, entitled_amount_minor, deposit_txn_id, status)
        VALUES (v_decl_cwls, v_sh_cwls, 10, 500, v_dep_div_cr, 'PAID');
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%SHARIA_CWLS_WAKIF_PROFIT_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2b_FAIL: CWLS personal Wakif dividend payout allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 2 (Dividend overallocation blocked + CWLS Wakif personal profit BLOCKED)';

    -- CHECK 3: Closed Bai' al-Dayn bypasses + ratio_bps math check
    v_raised := FALSE;
    BEGIN
        INSERT INTO treasury.sukuk_and_pool_transfers (transfer_ref, jurisdiction_code, office_code, transfer_kind, external_investor_party_id, currency_code, nominal_principal_minor, transfer_price_minor, purchase_price_ratio_bps, recorded_by_staff_id)
        VALUES ('JFC-DISC-16', 'ID', 'KCP-MLG-DINOYO', 'JOINT_FINANCING_CHANNELING', v_p_soe, 'IDR', 100000000, 80000000, 8000, v_s_maker);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%SHARIA_BAI_AL_DAYN_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_3a_FAIL: JOINT_FINANCING_CHANNELING discount bypassed Bai al-Dayn!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO treasury.sukuk_and_pool_transfers (transfer_ref, jurisdiction_code, office_code, transfer_kind, external_investor_party_id, currency_code, nominal_principal_minor, transfer_price_minor, purchase_price_ratio_bps, recorded_by_staff_id)
        VALUES ('RATIO-BAD-16', 'ID', 'KCP-MLG-DINOYO', 'HAWALA_PAR_TRANSFER', v_p_soe, 'IDR', 100000000, 90000000, 10000, v_s_maker);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%TRANSFER_RATIO_MISMATCH%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_3b_FAIL: mismatched ratio_bps accepted!'; END IF;

    INSERT INTO product_factory.financing_products (product_code, short_name, display_name, jurisdiction_code, currency_code, sharia_contract_type, subject_matter_class, precondition_mode, accounting_basis, pricing_method, early_settlement_policy, min_principal_minor, default_principal_minor, max_principal_minor, min_tenor_months, max_tenor_months, default_margin_or_ujrah_bps, control_gl_code, dps_approval_doc_id, dps_approved_by_staff_id, status)
    VALUES ('P16-MRB', 'P16MRB', 'MRB 16', 'ID', 'IDR', 'MURABAHA', 'AYN_ASSET', 'DIRECT_PO_QABDH_FIRST', 'ACCRUAL_PERIODIC', 'FIXED_SALE_MARGIN', 'IBRA_MANDATORY_153', 1000000, 100000000, 1000000000000, 1, 60, 800, '121100', v_doc_dps, v_s_dps, 'ACTIVE')
    RETURNING product_id INTO v_fin_prod;
    INSERT INTO origination.financing_applications (application_no, jurisdiction_code, office_code, applicant_party_id, product_id, sharia_contract_type, currency_code, requested_amount_minor, proposed_tenor_months, rm_staff_id, qimah_haliyyah_minor, qimah_ismiyyah_minor)
    VALUES ('APP-16-MRB', 'ID', 'KCP-MLG-DINOYO', v_p_din, v_fin_prod, 'MURABAHA', 'IDR', 100000000, 12, v_s_din, 100000000, 120000000)
    RETURNING application_id INTO v_app_mrb;
    INSERT INTO financing.contracts (contract_no, jurisdiction_code, office_code, sharia_policy_profile_code, application_id, product_id, accounting_basis, sharia_contract_type, subject_matter_class, early_settlement_policy, customer_party_id, signed_akad_doc_id, rm_staff_id, currency_code, principal_minor, total_margin_or_ujrah_minor, qimah_haliyyah_minor, qimah_ismiyyah_minor, tenor_months, akad_date, first_due_date, maturity_date)
    VALUES ('CTR-16-MRB', 'ID', 'KCP-MLG-DINOYO', 'ID_DSN_MUI', v_app_mrb, v_fin_prod, 'ACCRUAL_PERIODIC', 'MURABAHA', 'AYN_ASSET', 'IBRA_MANDATORY_153', v_p_din, v_doc_rups, v_s_din, 'IDR', 100000000, 20000000, 100000000, 120000000, 12, v_b_date, v_b_date, DATE '2027-12-25')
    RETURNING contract_id INTO v_c_mrb;

    v_raised := FALSE;
    BEGIN
        INSERT INTO treasury.sukuk_and_pool_transfers (transfer_ref, jurisdiction_code, office_code, transfer_kind, external_investor_party_id, linked_contract_id, currency_code, nominal_principal_minor, transfer_price_minor, purchase_price_ratio_bps, underlying_asset_doc_id, dps_approved_by_staff_id, approval_ticket_id, status, recorded_by_staff_id)
        VALUES ('SUK-DEBT-16', 'ID', 'KCP-MLG-DINOYO', 'ASSET_BACKED_SUKUK_POOL', v_p_soe, v_c_mrb, 'IDR', 100000000, 80000000, 8000, v_doc_rups, v_s_dps, v_tkt_suk_bad, 'ACTIVE', v_s_maker);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%SHARIA_BAI_AL_DAYN_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_3c_FAIL: pure MURABAHA debt wrapped in Sukuk bypassed Bai al-Dayn!'; END IF;
    RAISE NOTICE 'PASS CHECK 3 (All Bai al-Dayn bypasses + ratio_bps math check SEALED)';

    -- CHECK 4: Tahbis al-Asl blocks fake `REVERSAL` drain once Waqf cert exists
    INSERT INTO social_finance.custodial_funds (fund_code, fund_name, jurisdiction_code, office_code, currency_code, fund_kind, control_gl_code, is_perpetual_principal)
    VALUES ('WQF-16', 'Waqf 16', 'ID', 'KCP-MLG-DINOYO', 'IDR', 'CASH_WAQF_PERPETUAL', '263100', TRUE) RETURNING fund_id INTO v_f_waqf;
    INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_f_waqf, 'WAQF_ENDOWMENT_IN', 'CREDIT', 5000000, v_b_date, 'sf16-wqf-in', v_s_maker) RETURNING movement_id INTO v_wqf_in_mvmt;
    INSERT INTO social_finance.waqf_certificates_and_projects (cert_no, fund_id, wakif_party_id, office_code, currency_code, waqf_duration_kind, principal_minor, endowment_date, mauquf_alaih_sector)
    VALUES ('WC-16-001', v_f_waqf, v_p_din, 'KCP-MLG-DINOYO', 'IDR', 'PERPETUAL_MUABBAD', 5000000, v_b_date, 'EDUCATION');

    v_raised := FALSE;
    BEGIN
        INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, reverses_movement_id, approval_ticket_id, idempotency_key, recorded_by_staff_id)
        VALUES (v_f_waqf, 'REVERSAL', 'DEBIT', 5000000, v_b_date, v_wqf_in_mvmt, v_tkt_sf_wrev, 'sf16-wqf-drain', v_s_checker);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%WAQF_PERPETUAL_PRINCIPAL_INVIOLABLE%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4_FAIL: fake REVERSAL drained perpetual 263100 Waqf!'; END IF;
    RAISE NOTICE 'PASS CHECK 4 (Tahbis al-Asl locked 263100 against REVERSAL drain after Waqf cert)';

    -- CHECK 5: Direction inversion + direct AMIL <= 12.5% + Zakat batch <= balance
    INSERT INTO social_finance.custodial_funds (fund_code, fund_name, jurisdiction_code, office_code, currency_code, fund_kind, control_gl_code)
    VALUES ('ZKT-16', 'Zakat 16', 'ID', 'KCP-MLG-DINOYO', 'IDR', 'ZAKAT_TRUST_MUZAKKI', '261100') RETURNING fund_id INTO v_f_zakat;

    v_raised := FALSE;
    BEGIN
        INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, idempotency_key, recorded_by_staff_id)
        VALUES (v_f_zakat, 'MUZAKKI_INFLOW', 'DEBIT', 1000, v_b_date, 'sf16-inv-dir', v_s_maker);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%SOCIAL_MOVEMENT_DIRECTION_MISMATCH%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5a_FAIL: MUZAKKI_INFLOW DEBIT accepted!'; END IF;

    INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_f_zakat, 'MUZAKKI_INFLOW', 'CREDIT', 100000, v_b_date, 'sf16-zk-in', v_s_maker);

    v_raised := FALSE;
    BEGIN
        INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, approval_ticket_id, idempotency_key, recorded_by_staff_id)
        VALUES (v_f_zakat, 'AMIL_FEE_DEDUCTION', 'DEBIT', 15000, v_b_date, v_tkt_sf_amil, 'sf16-amil-over', v_s_checker);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%AMIL_MOVEMENT_CAP_EXCEEDED%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5b_FAIL: Amil fee > 12.5%% allowed on fund_movements!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO social_finance.zakat_asnaf_allocations (fund_id, jurisdiction_code, currency_code, distribution_date, total_distributable_minor, approval_ticket_id, dps_approved_by_staff_id)
        VALUES (v_f_zakat, 'ID', 'IDR', v_b_date, 200000, v_tkt_sf_zbat, v_s_dps);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%ZAKAT_BATCH_EXCEEDS_FUND_BALANCE%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5c_FAIL: Zakat batch > balance allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 5 (Direction matrix + direct Amil <=12.5%% + Zakat balance ceiling)';

    -- CHECK 6: `impact_scorecards` enumerator self-dealing blocked
    INSERT INTO social_finance.impact_surveys (survey_code, jurisdiction_code, methodology, survey_name, description, country_code, valid_period)
    VALUES ('CIBEST_16', 'ID', 'CIBEST', 'CIBEST 16', 'Self-dealing test', 'ID', daterange(v_b_date - 30, NULL, '[)')) RETURNING survey_id INTO v_survey_id;
    v_raised := FALSE;
    BEGIN
        INSERT INTO social_finance.impact_scorecards (survey_id, party_id, office_code, assessment_wave, assessment_date, enumerator_staff_id)
        VALUES (v_survey_id, v_p_self, 'KCP-MLG-DINOYO', 'BASELINE_PRE_DISBURSEMENT', v_b_date, v_s_maker);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%SELF_DEALING_CIF_BLOCKED%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_6_FAIL: self-dealing scorecard allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 6 (impact_scorecards enumerator self-dealing BLOCKED)';

    -- CHECK 7: Bullion POJK 17/2024 purity + BUL_UNIT + exact 4249mg bar REVERSAL
    v_raised := FALSE;
    BEGIN
        INSERT INTO bullion.vault_inventory_bars (sku_code, serial_number, assay_cert_no, vault_office_code, custody_ring, owner_party_id, custodian_a_staff_id, custodian_b_staff_id, received_on)
        VALUES ('GOLD_COIN_DINAR_4250_22K', 'SN-22K-BAD', 'AS-16a', 'HO-BULLION-01', 'CUSTOMER_PENITIPAN_OBS_912100', v_p_din, v_s_bul, v_s_checker, v_b_date);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%POJK17_FINENESS_BELOW_9990%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_7a_FAIL: 22K Dinar allowed in 912100 bullion custody!'; END IF;

    INSERT INTO bullion.vault_inventory_bars (sku_code, serial_number, assay_cert_no, vault_office_code, custody_ring, owner_party_id, custodian_a_staff_id, custodian_b_staff_id, received_on)
    VALUES ('GOLD_COIN_DINAR_4250_24K', 'SN-24K-OK', 'AS-16b', 'HO-BULLION-01', 'CUSTOMER_PENITIPAN_OBS_912100', v_p_din, v_s_bul, v_s_checker, v_b_date)
    RETURNING bar_id INTO v_bar_24k;

    INSERT INTO bullion.custody_accounts (account_no, party_id, office_code, account_kind, control_gl_code, opened_on)
    VALUES ('AU16912001', v_p_din, 'KCP-MLG-DINOYO', 'PENITIPAN_ALLOCATED_OBS', '912100', v_b_date - 5) RETURNING bullion_account_id INTO v_b_pen;

    v_raised := FALSE;
    BEGIN
        INSERT INTO bullion.gold_movements (bullion_account_id, bar_id, movement_kind, direction, fine_weight_mg, business_date, settlement_date, idempotency_key, recorded_by_staff_id)
        VALUES (v_b_pen, v_bar_24k, 'PHYSICAL_DEPOSIT_CUSTODY', 'CREDIT', 4249, v_b_date, v_b_date, 'au16-nobul', v_s_maker);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%POJK17_BUL_UNIT_REQUIRED%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_7b_FAIL: non-BUL_UNIT recorded gold movement!'; END IF;

    INSERT INTO bullion.gold_movements (bullion_account_id, bar_id, movement_kind, direction, fine_weight_mg, business_date, settlement_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_b_pen, v_bar_24k, 'PHYSICAL_DEPOSIT_CUSTODY', 'CREDIT', 4249, v_b_date, v_b_date, 'au16-dep', v_s_bul) RETURNING movement_id INTO v_b_dep_mvmt;
    INSERT INTO bullion.gold_movements (bullion_account_id, bar_id, movement_kind, direction, fine_weight_mg, business_date, settlement_date, reverses_movement_id, approval_ticket_id, idempotency_key, recorded_by_staff_id)
    VALUES (v_b_pen, v_bar_24k, 'REVERSAL', 'DEBIT', 4249, v_b_date, v_b_date, v_b_dep_mvmt, v_tkt_au_rev, 'au16-rev', v_s_bul);
    SELECT total_fine_weight_mg INTO v_approved_u FROM bullion.custody_accounts WHERE bullion_account_id = v_b_pen;
    IF v_approved_u <> 0 THEN RAISE EXCEPTION 'CHECK_7c_FAIL: bullion reversal left % mg!', v_approved_u; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO bullion.reconciliation_snapshots (jurisdiction_code, vault_office_code, business_date, custody_ring, physical_vault_fine_mg, ledger_liability_fine_mg, verified_by_custodian_a, verified_by_custodian_b)
        VALUES ('ID', 'HO-BULLION-01', v_b_date, 'CUSTOMER_PENITIPAN_OBS_912100', 4249, 0, v_s_maker, v_s_checker);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%POJK17_BUL_UNIT_REQUIRED%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_7d_FAIL: recon signoff allowed without BUL_UNIT!'; END IF;
    RAISE NOTICE 'PASS CHECK 7 (POJK 17/2024 purity >=99.9%%, BUL_UNIT on mvmt+recon, exact 4249mg REVERSAL=0mg)';

    -- CHECK 8: `party.client_groups` ltree cascade on reparenting
    INSERT INTO party.client_groups (group_code, group_name, group_kind, group_level, office_code, group_path)
    VALUES ('GRP-NTOP-16', 'New Top 16', 'BMT_MAJELIS_CENTER', 1, 'KCP-MLG-DINOYO', 'x'::extensions.ltree) RETURNING group_id INTO v_grp_new_top;
    INSERT INTO party.client_groups (group_code, group_name, group_kind, group_level, office_code, group_path)
    VALUES ('GRP-MID-16', 'Mid 16', 'BMT_MAJELIS_CENTER', 2, 'KCP-MLG-DINOYO', 'x'::extensions.ltree) RETURNING group_id INTO v_grp_mid;
    INSERT INTO party.client_groups (group_code, group_name, group_kind, group_level, parent_group_id, office_code, group_path)
    VALUES ('GRP-SUB-16', 'Sub 16', 'BMT_SOLIDARITY_GROUP', 3, v_grp_mid, 'KCP-MLG-DINOYO', 'x'::extensions.ltree) RETURNING group_id INTO v_grp_sub;

    UPDATE party.client_groups SET parent_group_id = v_grp_new_top WHERE group_id = v_grp_mid;
    SELECT group_path::TEXT INTO v_sub_path FROM party.client_groups WHERE group_id = v_grp_sub;
    IF v_sub_path <> 'GRP_NTOP_16.GRP_MID_16.GRP_SUB_16' THEN
        RAISE EXCEPTION 'CHECK_8_FAIL: expected cascaded path GRP_NTOP_16.GRP_MID_16.GRP_SUB_16, got %', v_sub_path;
    END IF;
    RAISE NOTICE 'PASS CHECK 8 (client_groups ltree subtree cascade updated grandchild path cleanly)';

    -- CHECK 9: `bulk_import_jobs` error_report_doc_id + incoming party_relationships RLS
    v_raised := FALSE;
    BEGIN
        INSERT INTO platform_ops.bulk_import_jobs (jurisdiction_code, office_code, target_domain, source_doc_id, error_report_doc_id, idempotency_key, submitted_by_staff_id)
        VALUES ('ID', 'KCP-MLG-DINOYO', 'PARTIES_CIF', v_doc_csv, gen_random_uuid(), 'imp16-bad-err', v_s_maker);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%ERROR_REPORT_DOC_INVALID%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_9a_FAIL: fake error_report_doc_id accepted!'; END IF;

    INSERT INTO party.party_relationships (from_party_id, to_party_id, relationship_type, ownership_share_bps)
    VALUES (v_p_soe, v_p_din, 'GUARANTOR_KAFIL', 10000);

    SET LOCAL ROLE app_core_runtime;
    PERFORM set_config('app.user_id', v_u_din::TEXT, TRUE);
    PERFORM set_config('app.active_role', 'BR_RET_RM', TRUE);
    SELECT COUNT(*) INTO v_cnt FROM party.party_relationships WHERE to_party_id = v_p_din;
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'CHECK_9b_FAIL: Dinoyo RM could not see incoming Kafalah link!'; END IF;
    RESET ROLE;
    RAISE NOTICE 'PASS CHECK 9 (Dangling error_report_doc_id blocked + incoming party_relationships RLS OK)';

    -- CHECK 10: `user_notifications` pair check + immutable content + auto read_at
    v_raised := FALSE;
    BEGIN
        INSERT INTO platform_ops.user_notifications (recipient_user_id, recipient_staff_id, office_code, severity, category, title, message_body)
        VALUES (v_u_maker, v_s_din, 'KCP-MLG-DINOYO', 'INFO', 'SYSTEM_COB', 'Bad Pair', 'Mismatch');
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%NOTIFICATION_USER_STAFF_MISMATCH%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_10a_FAIL: mismatched (user_id, staff_id) accepted!'; END IF;

    INSERT INTO platform_ops.user_notifications (recipient_user_id, recipient_staff_id, office_code, severity, category, title, message_body)
    VALUES (v_u_maker, v_s_maker, 'KCP-MLG-DINOYO', 'ACTION_REQUIRED', 'APPROVAL_4EYES', 'Orig Title', 'Orig Body')
    RETURNING notification_id INTO v_notif_id;

    v_raised := FALSE;
    BEGIN
        UPDATE platform_ops.user_notifications SET title = 'Tampered' WHERE notification_id = v_notif_id;
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%NOTIFICATION_CONTENT_IMMUTABLE%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_10b_FAIL: notification title tampered!'; END IF;

    UPDATE platform_ops.user_notifications SET is_read = TRUE WHERE notification_id = v_notif_id;
    SELECT read_at INTO v_read_at FROM platform_ops.user_notifications WHERE notification_id = v_notif_id;
    IF v_read_at IS NULL THEN RAISE EXCEPTION 'CHECK_10c_FAIL: read_at was not auto-stamped!'; END IF;
    RAISE NOTICE 'PASS CHECK 10 (user_notifications pair check + immutable content + auto read_at)';

    RAISE NOTICE '=== SLICE 016 VERIFY COMPLETE: 10/10 RED-TEAM HARDENING CHECKS PASSED ===';
END;
$$;

ROLLBACK;
