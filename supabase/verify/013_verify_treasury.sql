-- ============================================================================
-- VERIFICATION SUITE 013: `treasury` (Unit 07 9/9 + 6C.8-6C.14 Sukuk Hook)
-- Updated for Slice 017 target-bound single-use tickets & eligible dividend holders
-- Wrapped in BEGIN ... ROLLBACK — zero synthetic leaks!
-- ============================================================================

BEGIN;

DO $$
DECLARE
    v_bad_fks      INT;
    v_trs_rls      INT;
    v_pf_rls       INT;
    v_s_maker      UUID;
    v_s_checker    UUID;
    v_s_dps        UUID;
    v_s_mgr        UUID;
    v_u_maker      UUID;
    v_u_checker    UUID;
    v_u_dps        UUID;
    v_u_mgr        UUID;
    v_doc_dps      UUID;
    v_doc_rups     UUID;
    v_doc_nav      UUID;
    v_party_a      UUID;
    v_party_b      UUID;
    v_party_c      UUID;
    v_party_soetta UUID;
    v_dep_prod     UUID;
    v_dep_a        UUID;
    v_dep_b        UUID;
    v_dep_c        UUID;
    v_dep_txn_a    UUID;
    v_dep_txn_cwls UUID;
    v_dep_txn_b    UUID;
    v_dep_txn_c    UUID;
    v_tkt_acct_a   UUID;
    v_tkt_acct_b   UUID;
    v_tkt_acct_c   UUID;
    v_tkt_acct_w   UUID;
    v_tkt_acct_s   UUID;
    v_tkt_sub_a    UUID;
    v_tkt_sub_b    UUID;
    v_tkt_sub_c    UUID;
    v_tkt_sub_w    UUID;
    v_tkt_red_w    UUID;
    v_tkt_div      UUID;
    v_uc_eq        UUID;
    v_uc_cwls      UUID;
    v_sh_a         UUID;
    v_sh_b         UUID;
    v_sh_c         UUID;
    v_sh_cwls      UUID;
    v_sh_soetta    UUID;
    v_decl_id      UUID;
    v_sum_div      BIGINT;
    v_b_date       DATE;
    v_cnt          INT;
    v_nav          BIGINT;
    v_raised       BOOLEAN;
BEGIN
    SELECT ref_data.fn_current_business_date('ID') INTO v_b_date;

    -- Helper inline pattern: create target-bound ticket with maker <> executor
    -- CHECK 1: Strict Acyclic DAG & FORCE RLS on 8 treasury + 25 product_factory tables
    SELECT COUNT(*) INTO v_bad_fks
    FROM pg_constraint con
    JOIN pg_class src ON src.oid = con.conrelid
    JOIN pg_namespace sn ON sn.oid = src.relnamespace
    JOIN pg_class dst ON dst.oid = con.confrelid
    JOIN pg_namespace dn ON dn.oid = dst.relnamespace
    WHERE con.contype = 'f'
      AND sn.nspname IN ('treasury', 'product_factory')
      AND dn.nspname IN ('accounting', 'market_intel', 'reporting');
    IF v_bad_fks <> 0 THEN
        RAISE EXCEPTION 'CHECK_1_FAIL: % illegal FK(s) leaving treasury/product_factory!', v_bad_fks;
    END IF;

    SELECT COUNT(*) INTO v_trs_rls FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='treasury' AND c.relkind='r' AND c.relrowsecurity AND c.relforcerowsecurity;
    SELECT COUNT(*) INTO v_pf_rls  FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='product_factory' AND c.relkind='r' AND c.relrowsecurity AND c.relforcerowsecurity;
    IF v_trs_rls <> 8 OR v_pf_rls < 25 THEN
        RAISE EXCEPTION 'CHECK_1_FAIL: FORCE RLS mismatch trs=% pf=%', v_trs_rls, v_pf_rls;
    END IF;
    RAISE NOTICE 'PASS CHECK 1 (Strict DAG: 0 illegal FKs; FORCE RLS trs=8/8, pf=%)', v_pf_rls;

    -- Actors
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-T13-MKR', 'Treasury Maker 13', 'ID', 'KCP-MLG-DINOYO', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_maker;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-T13-CHK', 'Treasury Checker 13', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_checker;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-T13-DPS', 'DPS Member 13', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_dps;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-T13-MGR', 'KC Manager 13', 'ID', 'KC-MLG-SUPRAPTO', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_mgr;

    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_maker,   't13_maker')   RETURNING user_id INTO v_u_maker;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_checker, 't13_checker') RETURNING user_id INTO v_u_checker;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_dps,     't13_dps')     RETURNING user_id INTO v_u_dps;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_mgr,     't13_mgr')     RETURNING user_id INTO v_u_mgr;

    INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
    VALUES
        (v_u_maker, v_s_maker, 'BR_CSO',     'KCP-MLG-DINOYO',  'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_mgr,   v_u_checker),
        (v_u_dps,   v_s_dps,   'DPS_SC_MEM', 'HO-00',           'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker),
        (v_u_mgr,   v_s_mgr,   'BR_MGR',     'KC-MLG-SUPRAPTO', 'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker);
    INSERT INTO security_iam.user_permission_overrides (user_id, staff_id, effect, override_type, target_key, valid_period, reason_code, maker_user_id, checker_user_id)
    VALUES (v_u_mgr, v_s_mgr, 'DENY', 'OFFICE', 'KCP-MLG-SOETTA', tstzrange(now() - interval '1 hour', now() + interval '1 day', '[)'), 'COI_13', v_u_maker, v_u_checker);

    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES ('ID', 'HO-00', 'ID_FATWA_25Y', 'product_factory', 'dps-13', 'DPS_OPINI', 'bss-worm', 's3://bss/dps13.pdf', 'v1', 'application/pdf', 1024, repeat('1',64), DATE '2051-12-27', v_u_dps)
    RETURNING document_id INTO v_doc_dps;
    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES ('ID', 'HO-00', 'ID_AKAD_10Y', 'treasury', 'rups-13', 'RUPS_RESOLUTION', 'bss-worm', 's3://bss/rups13.pdf', 'v1', 'application/pdf', 2048, repeat('2',64), DATE '2036-12-27', v_u_checker)
    RETURNING document_id INTO v_doc_rups;
    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES ('ID', 'HO-00', 'ID_AKAD_10Y', 'treasury', 'nav-13', 'NAV_REPORT', 'bss-worm', 's3://bss/nav13.pdf', 'v1', 'application/pdf', 512, repeat('3',64), DATE '2036-12-27', v_u_checker)
    RETURNING document_id INTO v_doc_nav;

    -- Target-bound per-action tickets (maker = v_s_checker when executor = v_s_maker, and vice versa!)
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES
        ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'treasury', 'shareholder_accounts',     '{"a":1}'::jsonb, repeat('1',64), v_b_date, 1, 4, v_u_checker, v_s_checker, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_acct_a;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES
        ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'treasury', 'shareholder_accounts',     '{"a":2}'::jsonb, repeat('2',64), v_b_date, 1, 4, v_u_checker, v_s_checker, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_acct_b;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES
        ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'treasury', 'shareholder_accounts',     '{"a":3}'::jsonb, repeat('3',64), v_b_date, 1, 4, v_u_checker, v_s_checker, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_acct_c;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES
        ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'treasury', 'shareholder_accounts',     '{"a":4}'::jsonb, repeat('4',64), v_b_date, 1, 4, v_u_checker, v_s_checker, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_acct_w;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES
        ('APPROVE_CIF', 'KCP-MLG-SOETTA', 'treasury', 'shareholder_accounts',     '{"a":5}'::jsonb, repeat('5',64), v_b_date, 1, 4, v_u_checker, v_s_checker, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_acct_s;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES
        ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'treasury', 'shareholder_transactions', '{"s":1}'::jsonb, repeat('6',64), v_b_date, 1, 4, v_u_maker, v_s_maker, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_sub_a;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES
        ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'treasury', 'shareholder_transactions', '{"s":2}'::jsonb, repeat('7',64), v_b_date, 1, 4, v_u_maker, v_s_maker, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_sub_b;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES
        ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'treasury', 'shareholder_transactions', '{"s":3}'::jsonb, repeat('8',64), v_b_date, 1, 4, v_u_maker, v_s_maker, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_sub_c;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES
        ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'treasury', 'shareholder_transactions', '{"s":4}'::jsonb, repeat('9',64), v_b_date, 1, 4, v_u_maker, v_s_maker, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_sub_w;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES
        ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'treasury', 'shareholder_transactions', '{"r":1}'::jsonb, repeat('a',64), v_b_date, 1, 4, v_u_maker, v_s_maker, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_red_w;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES
        ('APPROVE_CIF', 'HO-00',          'treasury', 'dividend_declarations',    '{"d":1}'::jsonb, repeat('b',64), v_b_date, 1, 4, v_u_maker, v_s_maker, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_div;

    UPDATE platform_ops.approval_tickets SET status = 'APPROVED_EXECUTED'
    WHERE ticket_id IN (v_tkt_acct_a, v_tkt_acct_b, v_tkt_acct_c, v_tkt_acct_w, v_tkt_acct_s, v_tkt_sub_a, v_tkt_sub_b, v_tkt_sub_c, v_tkt_sub_w, v_tkt_red_w, v_tkt_div);

    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, party_roles, legal_name, display_name, kyc_status, activated_on)
    VALUES ('CIF-T13-A', 'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', ARRAY['INVESTOR','CUSTOMER'], 'Holder A', 'Holder A', 'ACTIVE', v_b_date - 30) RETURNING party_id INTO v_party_a;
    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, party_roles, legal_name, display_name, kyc_status, activated_on)
    VALUES ('CIF-T13-B', 'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', ARRAY['INVESTOR','CUSTOMER'], 'Holder B', 'Holder B', 'ACTIVE', v_b_date - 30) RETURNING party_id INTO v_party_b;
    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, party_roles, legal_name, display_name, kyc_status, activated_on)
    VALUES ('CIF-T13-C', 'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', ARRAY['INVESTOR','CUSTOMER'], 'Holder C', 'Holder C', 'ACTIVE', v_b_date - 30) RETURNING party_id INTO v_party_c;
    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, party_roles, legal_name, display_name, kyc_status, activated_on)
    VALUES ('CIF-T13-S', 'ID', 'KCP-MLG-SOETTA', 'CORPORATE', ARRAY['INVESTOR','CUSTOMER'], 'Soetta Corp', 'Soetta Corp', 'ACTIVE', v_b_date - 30) RETURNING party_id INTO v_party_soetta;

    INSERT INTO product_factory.deposit_products (
        product_code, short_name, display_name, jurisdiction_code, currency_code, deposit_category, akad_type,
        control_gl_code, dps_approval_doc_id, dps_approved_by_staff_id, status
    ) VALUES (
        'WADIAH_T13', 'WAD13', 'Wadiah Settlement T13', 'ID', 'IDR', 'DEMAND_SAVINGS', 'WADIAH_YAD_DHAMANAH',
        '211100', v_doc_dps, v_s_dps, 'ACTIVE'
    ) RETURNING product_id INTO v_dep_prod;

    INSERT INTO funding.deposit_accounts (account_no, party_id, product_id, office_code, currency_code, status, activated_on)
    VALUES ('7001300001', v_party_a, v_dep_prod, 'KCP-MLG-DINOYO', 'IDR', 'ACTIVE', v_b_date - 20) RETURNING account_id INTO v_dep_a;
    INSERT INTO funding.deposit_accounts (account_no, party_id, product_id, office_code, currency_code, status, activated_on)
    VALUES ('7001300002', v_party_b, v_dep_prod, 'KCP-MLG-DINOYO', 'IDR', 'ACTIVE', v_b_date - 20) RETURNING account_id INTO v_dep_b;
    INSERT INTO funding.deposit_accounts (account_no, party_id, product_id, office_code, currency_code, status, activated_on)
    VALUES ('7001300003', v_party_c, v_dep_prod, 'KCP-MLG-DINOYO', 'IDR', 'ACTIVE', v_b_date - 20) RETURNING account_id INTO v_dep_c;

    INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_dep_a, 'KCP-MLG-DINOYO', 'IDR', 'DEPOSIT', 'CREDIT', 50000000, v_b_date, v_b_date, 'dep-t13-a-fund', v_s_maker);
    INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_dep_a, 'KCP-MLG-DINOYO', 'IDR', 'WITHDRAWAL', 'DEBIT', 10000000, v_b_date, v_b_date, 'dep-t13-a', v_s_maker) RETURNING txn_id INTO v_dep_txn_a;
    INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_dep_a, 'KCP-MLG-DINOYO', 'IDR', 'WITHDRAWAL', 'DEBIT', 10000000, v_b_date, v_b_date, 'dep-t13-cwls', v_s_maker) RETURNING txn_id INTO v_dep_txn_cwls;
    INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_dep_b, 'KCP-MLG-DINOYO', 'IDR', 'DEPOSIT', 'CREDIT', 50000000, v_b_date, v_b_date, 'dep-t13-b-fund', v_s_maker);
    INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_dep_b, 'KCP-MLG-DINOYO', 'IDR', 'WITHDRAWAL', 'DEBIT', 10000000, v_b_date, v_b_date, 'dep-t13-b', v_s_maker) RETURNING txn_id INTO v_dep_txn_b;
    INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_dep_c, 'KCP-MLG-DINOYO', 'IDR', 'DEPOSIT', 'CREDIT', 50000000, v_b_date, v_b_date, 'dep-t13-c-fund', v_s_maker);
    INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_dep_c, 'KCP-MLG-DINOYO', 'IDR', 'WITHDRAWAL', 'DEBIT', 10000000, v_b_date, v_b_date, 'dep-t13-c', v_s_maker) RETURNING txn_id INTO v_dep_txn_c;

    -- CHECK 2: Guaranteed-return share class BLOCKED + DPS gate enforced
    v_raised := FALSE;
    BEGIN
        INSERT INTO product_factory.equity_and_unit_classes (
            class_code, short_name, display_name, jurisdiction_code, currency_code, unit_class_kind,
            is_guaranteed_return, par_value_minor, total_authorized_units, capital_gl_code, dividend_gl_code
        ) VALUES ('BAD_PREF', 'BADP', 'Preferred Fixed', 'ID', 'IDR', 'BUS_COMMON_EQUITY', TRUE, 100000, 1000, '411100', '431100');
    EXCEPTION WHEN check_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2a_FAIL: guaranteed-return share class allowed!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO product_factory.equity_and_unit_classes (
            class_code, short_name, display_name, jurisdiction_code, currency_code, unit_class_kind,
            par_value_minor, total_authorized_units, capital_gl_code, dividend_gl_code, status
        ) VALUES ('NO_DPS', 'NDPS', 'No DPS', 'ID', 'IDR', 'BUS_COMMON_EQUITY', 100000, 1000, '411100', '431100', 'ACTIVE');
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%DPS_APPROVAL_DOC_REQUIRED%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2b_FAIL: ACTIVE unit class allowed without DPS doc!'; END IF;

    INSERT INTO product_factory.equity_and_unit_classes (
        class_code, short_name, display_name, jurisdiction_code, currency_code, unit_class_kind,
        par_value_minor, total_authorized_units, capital_gl_code, dividend_gl_code,
        dps_approval_doc_id, dps_approved_by_staff_id, status
    ) VALUES ('BUS_EQ_T13', 'BUSEQ13', 'BUS Common Equity', 'ID', 'IDR', 'BUS_COMMON_EQUITY', 100000, 10000, '411100', '431100', v_doc_dps, v_s_dps, 'ACTIVE')
    RETURNING unit_class_id INTO v_uc_eq;

    INSERT INTO product_factory.equity_and_unit_classes (
        class_code, short_name, display_name, jurisdiction_code, currency_code, unit_class_kind,
        is_redeemable_principal, par_value_minor, total_authorized_units, capital_gl_code, dividend_gl_code,
        dps_approval_doc_id, dps_approved_by_staff_id, status
    ) VALUES ('CWLS_T13', 'CWLS13', 'Cash Waqf Cert', 'ID', 'IDR', 'CASH_WAQF_CERTIFICATE_CWLS', FALSE, 1000000, 1000, '263100', '263200', v_doc_dps, v_s_dps, 'ACTIVE')
    RETURNING unit_class_id INTO v_uc_cwls;
    RAISE NOTICE 'PASS CHECK 2 (Guaranteed-return blocked + DPS gate enforced + BUS/CWLS active)';

    -- CHECK 3: As-of NAV lookup & Append-Only valuation
    INSERT INTO treasury.equity_share_valuations (unit_class_id, jurisdiction_code, effective_date, nav_per_unit_minor, currency_code, valuation_method, evidence_doc_id, recorded_by_staff_id)
    VALUES (v_uc_eq, 'ID', v_b_date - 10, 125000, 'IDR', 'BOOK_VALUE_NAV', v_doc_nav, v_s_checker);
    SELECT treasury.fn_get_nav_as_of(v_uc_eq, v_b_date) INTO v_nav;
    IF v_nav <> 125000 THEN RAISE EXCEPTION 'CHECK_3_FAIL: expected NAV 125000, got %', v_nav; END IF;
    SELECT treasury.fn_get_nav_as_of(v_uc_eq, v_b_date - 30) INTO v_nav;
    IF v_nav <> 100000 THEN RAISE EXCEPTION 'CHECK_3_FAIL: expected fallback par 100000, got %', v_nav; END IF;
    RAISE NOTICE 'PASS CHECK 3 (As-of NAV resolver: latest=125000, fallback par=100000)';

    -- CHECK 4: Deposit-linked subscriptions (A, B, C, CWLS) + CWLS redemption FORBIDDEN
    INSERT INTO treasury.shareholder_accounts (account_no, unit_class_id, party_id, linked_deposit_account_id, office_code, currency_code, status, activated_on, opened_by_staff_id, approval_ticket_id)
    VALUES
        ('SH13000001', v_uc_eq,   v_party_a,      v_dep_a, 'KCP-MLG-DINOYO', 'IDR', 'ACTIVE', v_b_date - 10, v_s_maker, v_tkt_acct_a) RETURNING share_account_id INTO v_sh_a;
    INSERT INTO treasury.shareholder_accounts (account_no, unit_class_id, party_id, linked_deposit_account_id, office_code, currency_code, status, activated_on, opened_by_staff_id, approval_ticket_id)
    VALUES
        ('SH13000002', v_uc_eq,   v_party_b,      v_dep_b, 'KCP-MLG-DINOYO', 'IDR', 'ACTIVE', v_b_date - 10, v_s_maker, v_tkt_acct_b) RETURNING share_account_id INTO v_sh_b;
    INSERT INTO treasury.shareholder_accounts (account_no, unit_class_id, party_id, linked_deposit_account_id, office_code, currency_code, status, activated_on, opened_by_staff_id, approval_ticket_id)
    VALUES
        ('SH13000003', v_uc_eq,   v_party_c,      v_dep_c, 'KCP-MLG-DINOYO', 'IDR', 'ACTIVE', v_b_date - 10, v_s_maker, v_tkt_acct_c) RETURNING share_account_id INTO v_sh_c;
    INSERT INTO treasury.shareholder_accounts (account_no, unit_class_id, party_id, linked_deposit_account_id, office_code, currency_code, status, activated_on, opened_by_staff_id, approval_ticket_id)
    VALUES
        ('SH13000004', v_uc_cwls, v_party_a,      NULL, 'KCP-MLG-DINOYO', 'IDR', 'ACTIVE', v_b_date - 10, v_s_maker, v_tkt_acct_w) RETURNING share_account_id INTO v_sh_cwls;
    INSERT INTO treasury.shareholder_accounts (account_no, unit_class_id, party_id, linked_deposit_account_id, office_code, currency_code, status, activated_on, opened_by_staff_id, approval_ticket_id)
    VALUES
        ('SH13000005', v_uc_eq,   v_party_soetta, NULL, 'KCP-MLG-SOETTA', 'IDR', 'ACTIVE', v_b_date - 10, v_s_maker, v_tkt_acct_s) RETURNING share_account_id INTO v_sh_soetta;

    INSERT INTO treasury.shareholder_transactions (share_account_id, txn_type, units, unit_price_minor, gross_amount_minor, net_amount_minor, business_date, idempotency_key, recorded_by_staff_id)
    VALUES
        (v_sh_a,    'SUBSCRIPTION_REQUEST', 100,  100000, 10000000, 10000000, v_b_date, 'sh-req-a',    v_s_maker),
        (v_sh_b,    'SUBSCRIPTION_REQUEST', 100,  100000, 10000000, 10000000, v_b_date, 'sh-req-b',    v_s_maker),
        (v_sh_c,    'SUBSCRIPTION_REQUEST', 100,  100000, 10000000, 10000000, v_b_date, 'sh-req-c',    v_s_maker),
        (v_sh_cwls, 'SUBSCRIPTION_REQUEST',  10, 1000000, 10000000, 10000000, v_b_date, 'sh-req-cwls', v_s_maker);

    INSERT INTO treasury.shareholder_transactions (share_account_id, txn_type, units, unit_price_minor, gross_amount_minor, net_amount_minor, business_date, settlement_deposit_txn_id, idempotency_key, recorded_by_staff_id, approval_ticket_id)
    VALUES
        (v_sh_a,    'SUBSCRIPTION_APPROVE', 100,  100000, 10000000, 10000000, v_b_date, v_dep_txn_a,    'sh-app-a',    v_s_checker, v_tkt_sub_a),
        (v_sh_b,    'SUBSCRIPTION_APPROVE', 100,  100000, 10000000, 10000000, v_b_date, v_dep_txn_b,    'sh-app-b',    v_s_checker, v_tkt_sub_b),
        (v_sh_c,    'SUBSCRIPTION_APPROVE', 100,  100000, 10000000, 10000000, v_b_date, v_dep_txn_c,    'sh-app-c',    v_s_checker, v_tkt_sub_c),
        (v_sh_cwls, 'SUBSCRIPTION_APPROVE',  10, 1000000, 10000000, 10000000, v_b_date, v_dep_txn_cwls, 'sh-app-cwls', v_s_checker, v_tkt_sub_w);

    v_raised := FALSE;
    BEGIN
        INSERT INTO treasury.shareholder_transactions (share_account_id, txn_type, units, unit_price_minor, gross_amount_minor, net_amount_minor, business_date, settlement_deposit_txn_id, idempotency_key, recorded_by_staff_id, approval_ticket_id)
        VALUES (v_sh_cwls, 'REDEMPTION_SETTLE', 1, 1000000, 1000000, 1000000, v_b_date, v_dep_txn_a, 'sh-red-cwls', v_s_checker, v_tkt_red_w);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%SHARIA_WAQF_REDEMPTION_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4_FAIL: CWLS redemption was allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 4 (Deposit-linked subscription + CWLS perpetual redemption BLOCKED)';

    -- CHECK 5: UU PT 40/2007 capital-preservation CHECK + Hamilton 0-cent sum (100 / 3 = 34+33+33!)
    v_raised := FALSE;
    BEGIN
        INSERT INTO treasury.dividend_declarations (
            unit_class_id, jurisdiction_code, currency_code, fiscal_period_start, fiscal_period_end, declaration_date,
            distributable_profit_minor, statutory_reserve_appropriated_minor, corporate_zakat_appropriated_minor,
            total_declared_dividend_minor, rups_resolution_doc_id, approval_ticket_id, declared_by_staff_id
        ) VALUES (v_uc_eq, 'ID', 'IDR', v_b_date - 365, v_b_date, v_b_date, 1000, 200, 25, 800, v_doc_rups, v_tkt_div, v_s_checker);
    EXCEPTION WHEN check_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5a_FAIL: over-distributed dividend allowed!'; END IF;

    INSERT INTO treasury.dividend_declarations (
        unit_class_id, jurisdiction_code, currency_code, fiscal_period_start, fiscal_period_end, declaration_date,
        distributable_profit_minor, statutory_reserve_appropriated_minor, corporate_zakat_appropriated_minor,
        total_declared_dividend_minor, rups_resolution_doc_id, approval_ticket_id, declared_by_staff_id
    ) VALUES (v_uc_eq, 'ID', 'IDR', v_b_date - 365, v_b_date, v_b_date, 1000, 875, 25, 100, v_doc_rups, v_tkt_div, v_s_checker)
    RETURNING declaration_id INTO v_decl_id;

    SELECT treasury.fn_allocate_dividends_hamilton(
        v_decl_id,
        jsonb_build_array(
            jsonb_build_object('share_account_id', v_sh_a, 'share_days', 1),
            jsonb_build_object('share_account_id', v_sh_b, 'share_days', 1),
            jsonb_build_object('share_account_id', v_sh_c, 'share_days', 1)
        )
    ) INTO v_sum_div;
    IF v_sum_div <> 100 THEN RAISE EXCEPTION 'CHECK_5b_FAIL: Hamilton sum % <> 100', v_sum_div; END IF;
    RAISE NOTICE 'PASS CHECK 5 (UU PT 40/2007 capital guard + Hamilton exact sum=100/100 across 3 equal holders)';

    -- CHECK 6: Anti-Bai' al-Dayn firewall on discounted Hawalah transfer (ID_DSN_MUI!)
    v_raised := FALSE;
    BEGIN
        INSERT INTO treasury.sukuk_and_pool_transfers (
            transfer_ref, jurisdiction_code, office_code, transfer_kind, external_investor_party_id,
            currency_code, nominal_principal_minor, transfer_price_minor, purchase_price_ratio_bps,
            recorded_by_staff_id
        ) VALUES ('HWL-BAD-13', 'ID', 'KCP-MLG-DINOYO', 'HAWALA_PAR_TRANSFER', v_party_soetta, 'IDR', 100000000, 95000000, 9500, v_s_maker);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%SHARIA_BAI_AL_DAYN_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_6_FAIL: discounted Bai al-Dayn transfer allowed under ID_DSN_MUI!'; END IF;

    INSERT INTO treasury.sukuk_and_pool_transfers (
        transfer_ref, jurisdiction_code, office_code, transfer_kind, external_investor_party_id,
        currency_code, nominal_principal_minor, transfer_price_minor, purchase_price_ratio_bps,
        recorded_by_staff_id
    ) VALUES ('HWL-PAR-13', 'ID', 'KCP-MLG-DINOYO', 'HAWALA_PAR_TRANSFER', v_party_soetta, 'IDR', 100000000, 100000000, 10000, v_s_maker);
    RAISE NOTICE 'PASS CHECK 6 (Anti-Bai al-Dayn firewall blocked 95%% discount; 100%% par Hawalah passed)';

    -- CHECK 7: REAL `app_core_runtime` FORCE RLS + DENY OFFICE
    SET LOCAL ROLE app_core_runtime;
    PERFORM set_config('app.user_id', v_u_mgr::TEXT, TRUE);
    PERFORM set_config('app.active_role', 'BR_MGR', TRUE);
    SELECT COUNT(*) INTO v_cnt FROM treasury.shareholder_accounts WHERE office_code = 'KCP-MLG-SOETTA';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_7a_FAIL: KC Mgr bypassed DENY OFFICE on Soetta shareholder!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM treasury.shareholder_accounts WHERE office_code = 'KCP-MLG-DINOYO';
    IF v_cnt <> 4 THEN RAISE EXCEPTION 'CHECK_7b_FAIL: KC Mgr expected 4 Dinoyo shareholder accounts, got %', v_cnt; END IF;
    RESET ROLE;
    RAISE NOTICE 'PASS CHECK 7 (REAL app_core_runtime FORCE RLS: Soetta denied=0, Dinoyo=4)';

    RAISE NOTICE '=== SLICE 013 VERIFY COMPLETE: 7/7 ADVERSARIAL CHECKS PASSED ===';
END;
$$;

ROLLBACK;
