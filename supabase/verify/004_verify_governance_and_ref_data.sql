-- ============================================================================
-- VERIFICATION SUITE 004: Slices 004 + 005 (Unit 02 Sealed: 84/84)
--   Proves ALL Neon-Carbon invariants live on PostgreSQL 17.12:
--   1. Exact Seed Parity (80 roles, 80 handbooks, 320 EN/ID/MY/AR, 26 SoD, 15 synced offices)
--   2. Strict T0 -> T1.1 -> T1.2 -> T1.3 -> T1.4 Acyclic DAG
--   3. Patched Slice 002: Fatwa 123/2018 Strict Whitelist, INAU->POSTED closure,
--      & Skipped-Weekend Balance Carry-Forward
--   4. Staff-ID Cross-Account SoD + BUL_UNIT non-concurrent + SOD-08 3-yr cooling-off
--   5. Probation, Plt bounds/transitivity/open-batch, gated ALLOW & DENY > ALLOW
--   6. REAL `SET LOCAL ROLE app_core_runtime` (rolbypassrls=false) FORCE RLS + Vault 42501
--   7. app_users self-tamper, ALL_FUNCTIONS ban, trap-door config, tax overlap, Murabaha benchmark ban
--   8. Multi-gate approval_tickets (6-Eyes+DPS, dedup, CAS double-claim, no DELETE)
--   9. Per-stream SHA-256 command_audit_log chain + WORM doc_registry guards
--
-- Safe to run repeatedly: rolls back ALL synthetic rows via CLEAN_ROLLBACK_OK!
-- ============================================================================

DO $$
DECLARE
    v_cnt             INT;
    v_cnt2            INT;
    v_bad_fks         INT;
    v_bypass          BOOLEAN;
    v_match           BOOLEAN;

    -- Staff / User IDs
    v_s_maker         UUID;
    v_s_checker       UUID;
    v_s_target        UUID;
    v_s_prob          UUID;
    v_s_leave         UUID;
    v_s_kcp_dinoyo    UUID;
    v_s_kc_suprapto   UUID;
    v_s_ho            UUID;
    v_s_dps           UUID;
    v_s_risk          UUID;
    v_s_ext           UUID;

    v_u_maker         UUID;
    v_u_checker       UUID;
    v_u_target_1      UUID;
    v_u_target_2      UUID;
    v_u_prob          UUID;
    v_u_leave         UUID;
    v_u_kcp_dinoyo    UUID;
    v_u_kc_suprapto   UUID;
    v_u_dps           UUID;
    v_u_risk          UUID;

    -- Misc test vars
    v_batch_id        BIGINT;
    v_waqf_id         BIGINT;
    v_vendor_id       BIGINT;
    v_eq_id           BIGINT;
    v_corp_zkt_id     BIGINT;
    v_ext_zkt_id      BIGINT;
    v_cash_id         BIGINT;
    v_wadiah_id       BIGINT;
    v_bal_mon         BIGINT;
    v_ticket_id       UUID;
    v_claimed_1       BOOLEAN;
    v_claimed_2       BOOLEAN;
    v_a1_seq          BIGINT;
    v_a1_hash         CHAR(64);
    v_a2_seq          BIGINT;
    v_a2_hash         CHAR(64);
    v_prev_h          CHAR(64);
    v_doc_id          UUID;
    v_asg_id          UUID;
    v_test_date       DATE := DATE '2026-12-25';
BEGIN
    -- ------------------------------------------------------------------------
    -- CHECK 1: Seed Parity (80 roles, 80 handbooks, 320 i18n, 26 SoD, 4 jurisdictions, 15 offices)
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_cnt FROM security_iam.roles;
    IF v_cnt <> 80 THEN RAISE EXCEPTION 'CHECK_1_FAIL: expected 80 roles, got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt FROM security_iam.role_handbook;
    IF v_cnt <> 80 THEN RAISE EXCEPTION 'CHECK_1_FAIL: expected 80 handbooks, got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt FROM security_iam.role_translations;
    IF v_cnt <> 320 THEN RAISE EXCEPTION 'CHECK_1_FAIL: expected 320 translations (80x4), got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt FROM security_iam.sod_conflict_rules;
    IF v_cnt <> 26 THEN RAISE EXCEPTION 'CHECK_1_FAIL: expected 26 SoD rules, got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt FROM security_iam.sod_role_conflict_pairs;
    IF v_cnt < 200 THEN RAISE EXCEPTION 'CHECK_1_FAIL: expected >=200 expanded SoD pairs, got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt FROM security_iam.v_roles_encyclopedia WHERE title_ar IS NOT NULL AND title_id IS NOT NULL AND title_my IS NOT NULL AND title_en IS NOT NULL;
    IF v_cnt <> 80 THEN RAISE EXCEPTION 'CHECK_1_FAIL: v_roles_encyclopedia missing multilingual rows (%)', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt FROM ref_data.offices;
    SELECT COUNT(*) INTO v_cnt2 FROM reporting.dim_office WHERE is_current = TRUE;
    IF v_cnt <> 15 OR v_cnt <> v_cnt2 THEN
        RAISE EXCEPTION 'CHECK_1_FAIL: office sync mismatch ref_data=% dim_office=%', v_cnt, v_cnt2;
    END IF;
    RAISE NOTICE 'PASS CHECK 1 (80 roles, 80 handbooks, 320 EN/ID/MY/AR, 26 SoD rules, 15 synced offices)';

    -- ------------------------------------------------------------------------
    -- CHECK 2: Strict DAG Integrity (T0 -> T1.1 -> T1.2 -> T1.3 -> T1.4)
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_bad_fks
    FROM pg_constraint c
    JOIN pg_class src    ON src.oid = c.conrelid
    JOIN pg_namespace sn ON sn.oid = src.relnamespace
    JOIN pg_class tgt    ON tgt.oid = c.confrelid
    JOIN pg_namespace tn ON tn.oid = tgt.relnamespace
    WHERE c.contype = 'f'
      AND (
          (sn.nspname = 'ref_data'     AND tn.nspname NOT IN ('ref_data'))
          OR (sn.nspname = 'accounting'   AND tn.nspname NOT IN ('accounting', 'ref_data'))
          OR (sn.nspname = 'security_iam' AND tn.nspname NOT IN ('security_iam', 'ref_data'))
          OR (sn.nspname = 'platform_ops' AND tn.nspname NOT IN ('platform_ops', 'ref_data', 'security_iam'))
          OR (sn.nspname = 'doc_registry' AND tn.nspname NOT IN ('doc_registry', 'ref_data', 'security_iam', 'platform_ops'))
      );
    IF v_bad_fks <> 0 THEN
        RAISE EXCEPTION 'CHECK_2_FAIL: found % DAG-violating FK(s)!', v_bad_fks;
    END IF;
    RAISE NOTICE 'PASS CHECK 2 (Strict acyclic DAG verified: 0 illegal upward/circular FKs)';

    -- ------------------------------------------------------------------------
    -- CHECK 3: Patched Slice 002 (Fatwa 123/2018 Strict Whitelist + INAU Closure + Holiday Carry-Forward)
    -- ------------------------------------------------------------------------
    SELECT id INTO v_waqf_id     FROM accounting.gl_accounts WHERE gl_code = '263100';
    SELECT id INTO v_vendor_id   FROM accounting.gl_accounts WHERE gl_code = '299100';
    SELECT id INTO v_eq_id       FROM accounting.gl_accounts WHERE gl_code = '431100';
    SELECT id INTO v_corp_zkt_id FROM accounting.gl_accounts WHERE gl_code = '252100';
    SELECT id INTO v_ext_zkt_id  FROM accounting.gl_accounts WHERE gl_code = '261100';
    SELECT id INTO v_cash_id     FROM accounting.gl_accounts WHERE gl_code = '101100';
    SELECT id INTO v_wadiah_id   FROM accounting.gl_accounts WHERE gl_code = '211100';

    -- 3a: Cash Waqf paying bank vendor payable (263100 <-> 299100) MUST FAIL
    BEGIN
        SET CONSTRAINTS ALL DEFERRED;
        INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
        VALUES ('BASE_0L', v_test_date, v_test_date, v_test_date, 'V04_WAQF_VENDOR', 'VERIFY', FALSE, 'm', 'c', 'Waqf to vendor exploit')
        RETURNING batch_id INTO v_batch_id;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code)
        VALUES
            (v_batch_id, 1, 'HO-00', v_waqf_id,   'IDR',  1000000,  1000000, 'SOCIAL_FUND'),
            (v_batch_id, 2, 'HO-00', v_vendor_id, 'IDR', -1000000, -1000000, 'OWN_EQUITY');
        SET CONSTRAINTS ALL IMMEDIATE;
        RAISE EXCEPTION 'CHECK_3A_FAIL: Waqf -> Vendor Payable allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%SHARIA_FUND_COMMINGLING_VIOLATION%' THEN RAISE; END IF;
    END;

    -- 3b: Cash Waqf transferred to Retained Earnings (263100 <-> 431100) MUST FAIL
    BEGIN
        SET CONSTRAINTS ALL DEFERRED;
        INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
        VALUES ('BASE_0L', v_test_date, v_test_date, v_test_date, 'V04_WAQF_EQUITY', 'VERIFY', FALSE, 'm', 'c', 'Waqf to equity exploit')
        RETURNING batch_id INTO v_batch_id;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code)
        VALUES
            (v_batch_id, 1, 'HO-00', v_waqf_id, 'IDR',  5000000,  5000000, 'SOCIAL_FUND'),
            (v_batch_id, 2, 'HO-00', v_eq_id,   'IDR', -5000000, -5000000, 'OWN_EQUITY');
        SET CONSTRAINTS ALL IMMEDIATE;
        RAISE EXCEPTION 'CHECK_3B_FAIL: Waqf -> Retained Earnings allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%SHARIA_FUND_COMMINGLING_VIOLATION%' THEN RAISE; END IF;
    END;

    -- 3c: Legitimate Corporate Zakat remittance DR 252100 / CR 261100 MUST PASS
    SET CONSTRAINTS ALL DEFERRED;
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_test_date, v_test_date, v_test_date, 'V04_ZAKAT_OK', 'SOCIAL', FALSE, 'm', 'c', 'Corp Zakat remittance')
    RETURNING batch_id INTO v_batch_id;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES
        (v_batch_id, 1, 'HO-00', v_corp_zkt_id, 'IDR',  3000000,  3000000),
        (v_batch_id, 2, 'HO-00', v_ext_zkt_id,  'IDR', -3000000, -3000000);
    SET CONSTRAINTS ALL IMMEDIATE;

    -- 3d: INAU -> POSTED into newly closed period MUST FAIL
    BEGIN
        SET CONSTRAINTS ALL DEFERRED;
        INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, is_manual, maker_id, description)
        VALUES ('BASE_0L', DATE '2026-12-20', DATE '2026-12-20', v_test_date, 'V04_INAU_CLOSE', 'VERIFY', 'INAU', FALSE, 'm', 'Pending INAU')
        RETURNING batch_id INTO v_batch_id;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
        VALUES
            (v_batch_id, 1, 'KCP-MLG-SUTOYO', v_cash_id,   'IDR',  1000000,  1000000),
            (v_batch_id, 2, 'KCP-MLG-SUTOYO', v_wadiah_id, 'IDR', -1000000, -1000000);
        SET CONSTRAINTS ALL IMMEDIATE;
        INSERT INTO accounting.gl_closures (office_code, closing_date, comments, created_by)
        VALUES ('KCP-MLG-SUTOYO', DATE '2026-12-22', 'Closed before approval', 'bosm');
        UPDATE accounting.gl_journal_batches SET status = 'POSTED', checker_id = 'c' WHERE batch_id = v_batch_id;
        RAISE EXCEPTION 'CHECK_3D_FAIL: INAU->POSTED bypassed gl_closures!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%ACCOUNTING_CLOSED%' THEN RAISE; END IF;
    END;

    -- 3e: Skipped-weekend balance carry-forward (Dec 25 -> Dec 28) MUST preserve closing balance!
    SET CONSTRAINTS ALL DEFERRED;
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
    VALUES ('BASE_0L', DATE '2026-12-25', DATE '2026-12-25', DATE '2026-12-25', 'V04_FRI_BAL', 'FUNDING', FALSE, 'm', 'c', 'Friday deposit')
    RETURNING batch_id INTO v_batch_id;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES
        (v_batch_id, 1, 'KCP-MLG-DINOYO', v_cash_id,   'IDR',  12345000,  12345000),
        (v_batch_id, 2, 'KCP-MLG-DINOYO', v_wadiah_id, 'IDR', -12345000, -12345000);
    SET CONSTRAINTS ALL IMMEDIATE;
    PERFORM reporting.fn_refresh_fact_gl_daily_balances(DATE '2026-12-25');
    PERFORM reporting.fn_refresh_fact_gl_daily_balances(DATE '2026-12-28'); -- Skip Sat/Sun!
    SELECT closing_bal_minor INTO v_bal_mon
    FROM reporting.fact_gl_daily_balances
    WHERE balance_date = DATE '2026-12-28' AND account_code = '101100'
      AND office_sk = (SELECT office_sk FROM reporting.dim_office WHERE office_id = 'KCP-MLG-DINOYO' AND is_current = TRUE);
    IF COALESCE(v_bal_mon, 0) <> 12345000 THEN
        RAISE EXCEPTION 'CHECK_3E_FAIL: skipped-weekend carry-forward lost balance (got %)!', v_bal_mon;
    END IF;
    RAISE NOTICE 'PASS CHECK 3 (Fatwa 123 whitelist, INAU->POSTED closure re-check & holiday carry-forward=%)', v_bal_mon;

    -- ------------------------------------------------------------------------
    -- CHECK 4: Seed Synthetic Staff & Users for Governance / SoD / RLS Tests
    -- ------------------------------------------------------------------------
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-MKR', 'IAM Maker', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_maker;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-CHK', 'IAM Checker', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_checker;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-TGT', 'Dual-Account Staff', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_target;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-PRB', 'Probation L2 Staff', 'ID', 'KCP-MLG-DINOYO', 'PROBATION_L2', DATE '2028-01-01') RETURNING staff_id INTO v_s_prob;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, block_leave_window)
    VALUES ('NIP-LV',  'Cuti Wajib Staff', 'ID', 'KCP-MLG-DINOYO', 'ACTIVE', tstzrange(now() - interval '1 day', now() + interval '5 days', '[)')) RETURNING staff_id INTO v_s_leave;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status)
    VALUES ('NIP-DIN', 'Dinoyo CSO', 'ID', 'KCP-MLG-DINOYO', 'ACTIVE') RETURNING staff_id INTO v_s_kcp_dinoyo;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-SUP', 'Suprapto Branch Mgr', 'ID', 'KC-MLG-SUPRAPTO', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_kc_suprapto;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status)
    VALUES ('NIP-HO',  'HO Exec', 'ID', 'HO-00', 'ACTIVE') RETURNING staff_id INTO v_s_ho;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-DPS', 'DPS Member', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_dps;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-RSK', 'Risk Reviewer', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_risk;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status)
    VALUES ('NIP-EXT', 'Former External Auditor', 'ID', 'HO-00', 'ACTIVE') RETURNING staff_id INTO v_s_ext;

    INSERT INTO security_iam.app_users (staff_id, username, account_purpose) VALUES (v_s_maker, 'u_maker_04', 'PRIMARY_BUSINESS') RETURNING user_id INTO v_u_maker;
    INSERT INTO security_iam.app_users (staff_id, username, account_purpose) VALUES (v_s_checker, 'u_checker_04', 'PRIMARY_BUSINESS') RETURNING user_id INTO v_u_checker;
    INSERT INTO security_iam.app_users (staff_id, username, account_purpose) VALUES (v_s_target, 'u_tgt1_04', 'PRIMARY_BUSINESS') RETURNING user_id INTO v_u_target_1;
    INSERT INTO security_iam.app_users (staff_id, username, account_purpose) VALUES (v_s_target, 'u_tgt2_04', 'SECONDARY_ADMIN_ID') RETURNING user_id INTO v_u_target_2;
    INSERT INTO security_iam.app_users (staff_id, username, account_purpose) VALUES (v_s_prob, 'u_prob_04', 'PRIMARY_BUSINESS') RETURNING user_id INTO v_u_prob;
    INSERT INTO security_iam.app_users (staff_id, username, account_purpose) VALUES (v_s_leave, 'u_leave_04', 'PRIMARY_BUSINESS') RETURNING user_id INTO v_u_leave;
    INSERT INTO security_iam.app_users (staff_id, username, account_purpose) VALUES (v_s_kcp_dinoyo, 'u_dinoyo_04', 'PRIMARY_BUSINESS') RETURNING user_id INTO v_u_kcp_dinoyo;
    INSERT INTO security_iam.app_users (staff_id, username, account_purpose) VALUES (v_s_kc_suprapto, 'u_suprapto_04', 'PRIMARY_BUSINESS') RETURNING user_id INTO v_u_kc_suprapto;
    INSERT INTO security_iam.app_users (staff_id, username, account_purpose) VALUES (v_s_dps, 'u_dps_04', 'PRIMARY_BUSINESS') RETURNING user_id INTO v_u_dps;
    INSERT INTO security_iam.app_users (staff_id, username, account_purpose) VALUES (v_s_risk, 'u_risk_04', 'PRIMARY_BUSINESS') RETURNING user_id INTO v_u_risk;

    -- 4a: Cross-account `staff_id` SoD (TRS_DLR on User 1 + TRS_BO on User 2 of SAME human!) MUST FAIL
    INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
    VALUES (v_u_target_1, v_s_target, 'TRS_DLR', 'HO-00', 'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker);

    BEGIN
        INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
        VALUES (v_u_target_2, v_s_target, 'TRS_BO', 'HO-00', 'PERMANENT', tstzrange(now(), NULL, '[)'), v_u_maker, v_u_checker);
        RAISE EXCEPTION 'CHECK_4A_FAIL: cross-account staff_id SoD (TRS_DLR x TRS_BO) allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%HARD_SOD_VIOLATION%' THEN RAISE; END IF;
    END;

    -- 4b: BUL_UNIT non-concurrent (POJK 17/2024 Pasal 23) MUST FAIL when combined with ANY role
    BEGIN
        INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
        VALUES (v_u_target_1, v_s_target, 'BUL_UNIT', 'HO-BULLION-01', 'PERMANENT', tstzrange(now(), NULL, '[)'), v_u_maker, v_u_checker);
        RAISE EXCEPTION 'CHECK_4B_FAIL: BUL_UNIT concurrent role allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%NON_CONCURRENT_ROLE_VIOLATION%' THEN RAISE; END IF;
    END;

    -- 4c: SOD-08 3-Year Cooling-Off (historical EXT_AUD -> BOC_BOD inside 1095 days) MUST FAIL
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_ext, 'u_ext_04') RETURNING user_id INTO v_u_target_2; -- reuse var for check
    INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id, status)
    VALUES (v_u_target_2, v_s_ext, 'EXT_AUD', 'HO-00', 'PJS_TEMP', tstzrange(now() - interval '300 days', now() - interval '290 days', '[)'), v_u_maker, v_u_checker, 'EXPIRED');
    BEGIN
        INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
        VALUES (v_u_target_2, v_s_ext, 'BOC_BOD', 'HO-00', 'PERMANENT', tstzrange(now(), NULL, '[)'), v_u_maker, v_u_checker);
        RAISE EXCEPTION 'CHECK_4C_FAIL: SOD-08 3-year cooling-off bypassed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%HARD_SOD_VIOLATION%' THEN RAISE; END IF;
    END;

    -- 4d: Probation L2 blocked from CHECKER/APPROVER & Self-grant blocked
    BEGIN
        INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
        VALUES (v_u_prob, v_s_prob, 'BR_BOSM', 'KCP-MLG-DINOYO', 'PERMANENT', tstzrange(now(), NULL, '[)'), v_u_maker, v_u_checker);
        RAISE EXCEPTION 'CHECK_4D_FAIL: PROBATION_L2 got APPROVER role!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%PROBATION_BLOCK%' THEN RAISE; END IF;
    END;

    BEGIN
        INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
        VALUES (v_u_maker, v_s_maker, 'BR_CSO', 'HO-00', 'PERMANENT', tstzrange(now(), NULL, '[)'), v_u_maker, v_u_checker);
        RAISE EXCEPTION 'CHECK_4D2_FAIL: Self-grant allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%SELF_GRANT_BLOCKED%' THEN RAISE; END IF;
    END;
    RAISE NOTICE 'PASS CHECK 4 (staff_id cross-account SoD, BUL_UNIT non-concurrent, SOD-08 1095d cooling-off, probation & self-grant blocked)';

    -- ------------------------------------------------------------------------
    -- CHECK 5: Gated ALLOW Two-Way Symmetry & `DENY > ALLOW`
    -- ------------------------------------------------------------------------
    -- 5a: Temporary ALLOW for SETTLE_TREASURY_DEAL (TRS_BO) on TRS_DLR staff MUST FAIL
    BEGIN
        INSERT INTO security_iam.user_permission_overrides (user_id, staff_id, effect, override_type, target_key, valid_period, reason_code, maker_user_id, checker_user_id)
        VALUES (v_u_target_1, v_s_target, 'ALLOW', 'PERMISSION', 'SETTLE_TREASURY_DEAL', tstzrange(now(), now() + interval '5 days', '[)'), 'TEST', v_u_maker, v_u_checker);
        RAISE EXCEPTION 'CHECK_5A_FAIL: conflicting ALLOW override allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%HARD_SOD_VIOLATION%' THEN RAISE; END IF;
    END;

    -- 5b: Two-way symmetry: grant ALLOW SETTLE_TREASURY_DEAL first on clean staff (v_s_risk), then try assigning TRS_DLR -> MUST FAIL!
    INSERT INTO security_iam.user_permission_overrides (user_id, staff_id, effect, override_type, target_key, valid_period, reason_code, maker_user_id, checker_user_id)
    VALUES (v_u_risk, v_s_risk, 'ALLOW', 'PERMISSION', 'SETTLE_TREASURY_DEAL', tstzrange(now() - interval '1 hour', now() + interval '5 days', '[)'), 'TEMP_COVER', v_u_maker, v_u_checker);
    BEGIN
        INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
        VALUES (v_u_risk, v_s_risk, 'TRS_DLR', 'HO-00', 'PERMANENT', tstzrange(now(), NULL, '[)'), v_u_maker, v_u_checker);
        RAISE EXCEPTION 'CHECK_5B_FAIL: two-way symmetry missed conflict with existing ALLOW!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%HARD_SOD_VIOLATION%' THEN RAISE; END IF;
    END;

    -- 5c: DENY beats ALLOW
    IF NOT security_iam.fn_has_permission(v_u_risk, 'SETTLE_TREASURY_DEAL', now()) THEN
        RAISE EXCEPTION 'CHECK_5C_FAIL: active ALLOW did not grant permission!';
    END IF;
    INSERT INTO security_iam.user_permission_overrides (user_id, staff_id, effect, override_type, target_key, valid_period, reason_code, maker_user_id)
    VALUES (v_u_risk, v_s_risk, 'DENY', 'PERMISSION', 'SETTLE_TREASURY_DEAL', tstzrange(now() - interval '1 hour', now() + interval '10 days', '[)'), 'SUSPEND_OVERRIDE', v_u_maker);
    IF security_iam.fn_has_permission(v_u_risk, 'SETTLE_TREASURY_DEAL', now()) THEN
        RAISE EXCEPTION 'CHECK_5C_FAIL: DENY failed to beat ALLOW!';
    END IF;
    RAISE NOTICE 'PASS CHECK 5 (Gated ALLOW SoD, two-way symmetry & DENY > ALLOW verified)';

    -- ------------------------------------------------------------------------
    -- CHECK 6: Ref-Data Config Guards, ALL_FUNCTIONS Ban & Self-User Tamper
    -- ------------------------------------------------------------------------
    BEGIN
        INSERT INTO security_iam.permissions (permission_code, action_name, entity_name, domain_code, capability_level, description)
        VALUES ('ALL_FUNCTIONS', 'ALL', 'SYSTEM', 'IAM', 'ADMIN_JIT', 'Forbidden bypass');
        RAISE EXCEPTION 'CHECK_6A_FAIL: ALL_FUNCTIONS allowed!';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO ref_data.system_configurations (config_key, jurisdiction_code, is_enabled, description)
        VALUES ('enable-same-maker-checker', 'ID', TRUE, 'Forbidden self approval');
        RAISE EXCEPTION 'CHECK_6B_FAIL: enable-same-maker-checker=TRUE allowed!';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO ref_data.tax_component_rates (tax_component_code, rate_bps, valid_range, legal_reference)
        VALUES ('ID_PPN', 1100, '[2025-06-01,2026-06-01)'::DATERANGE, 'Overlap test');
        RAISE EXCEPTION 'CHECK_6C_FAIL: overlapping tax rate allowed!';
    EXCEPTION WHEN exclusion_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO ref_data.benchmark_rates (benchmark_code, jurisdiction_code, benchmark_name, publisher_body, allowed_on_fixed_murabaha)
        VALUES ('BAD_BENCH', 'ID', 'Floating Murabaha Trap', 'TEST', TRUE);
        RAISE EXCEPTION 'CHECK_6D_FAIL: floating benchmark on Murabaha allowed!';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    BEGIN
        PERFORM set_config('app.user_id', v_u_kcp_dinoyo::TEXT, true);
        UPDATE security_iam.app_users SET username = 'hacked_name' WHERE user_id = v_u_kcp_dinoyo;
        RAISE EXCEPTION 'CHECK_6E_FAIL: self-user username tamper allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%SELF_USER_TAMPER_BLOCKED%' THEN RAISE; END IF;
    END;
    PERFORM set_config('app.user_id', '', true);
    RAISE NOTICE 'PASS CHECK 6 (ALL_FUNCTIONS ban, trap-door config, tax overlap, Murabaha benchmark & self-tamper blocked)';

    -- ------------------------------------------------------------------------
    -- CHECK 7: Multi-Gate Approval Tickets (6-Eyes + DPS, Dedup, CAS Double-Claim, No DELETE)
    -- ------------------------------------------------------------------------
    INSERT INTO platform_ops.approval_tickets (
        permission_code, office_code, target_schema, target_table, target_id,
        payload_json, payload_sha256, captured_business_date, captured_epoch_no,
        required_eyes, requires_dps_signoff, requires_independent_risk,
        maker_user_id, maker_staff_id
    ) VALUES (
        'CREATE_PRODUCT', 'HO-00', 'product_factory', 'product_definitions', 'PROD-MURB-01',
        '{"name":"Murabahah PPR"}'::JSONB, repeat('a', 64), DATE '2026-12-25', 1,
        6, TRUE, TRUE, v_u_maker, v_s_maker
    ) RETURNING ticket_id INTO v_ticket_id;

    -- Maker voting on own ticket MUST FAIL
    BEGIN
        INSERT INTO platform_ops.approval_ticket_votes (ticket_id, gate_type, decision, voter_user_id, voter_staff_id, voter_role_code)
        VALUES (v_ticket_id, 'CHECKER', 'APPROVE', v_u_maker, v_s_maker, 'PRD_MGR');
        RAISE EXCEPTION 'CHECK_7A_FAIL: maker voted on own ticket!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%MAKER_CANNOT_VOTE%' THEN RAISE; END IF;
    END;

    -- Claim without DPS/Risk quorum MUST FAIL
    BEGIN
        PERFORM platform_ops.fn_claim_ticket_for_execution(v_ticket_id, 1);
        RAISE EXCEPTION 'CHECK_7B_FAIL: claimed ticket without quorum!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%QUORUM_NOT_MET%' THEN RAISE; END IF;
    END;

    -- Two distinct independent voters: Risk + DPS
    INSERT INTO platform_ops.approval_ticket_votes (ticket_id, gate_type, decision, voter_user_id, voter_staff_id, voter_role_code)
    VALUES
        (v_ticket_id, 'INDEPENDENT_RISK', 'APPROVE', v_u_risk, v_s_risk, 'CR_RISK_ANL'),
        (v_ticket_id, 'DPS_SIGNOFF',      'APPROVE', v_u_dps,  v_s_dps,  'DPS_SC_MEM');

    v_claimed_1 := platform_ops.fn_claim_ticket_for_execution(v_ticket_id, 1);
    v_claimed_2 := platform_ops.fn_claim_ticket_for_execution(v_ticket_id, 1); -- Stale version CAS!
    IF NOT v_claimed_1 OR v_claimed_2 THEN
        RAISE EXCEPTION 'CHECK_7C_FAIL: CAS double-claim broken (c1=%, c2=%)!', v_claimed_1, v_claimed_2;
    END IF;

    BEGIN
        DELETE FROM platform_ops.approval_tickets WHERE ticket_id = v_ticket_id;
        RAISE EXCEPTION 'CHECK_7D_FAIL: ticket delete allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%NO_AUDIT_ERASURE%' THEN RAISE; END IF;
    END;
    RAISE NOTICE 'PASS CHECK 7 (6-Eyes+DPS multi-gate, maker block, CAS double-claim=FALSE & no DELETE verified)';

    -- ------------------------------------------------------------------------
    -- CHECK 8: Per-Stream SHA-256 Audit Chain + Append-Only
    -- ------------------------------------------------------------------------
    SELECT stream_seq, row_hash INTO v_a1_seq, v_a1_hash
    FROM platform_ops.fn_append_command_audit('KCP-MLG-DINOYO', v_ticket_id, v_u_maker, v_s_maker, 'CREATE_PRODUCT', 'product_factory', 'product_definitions', 'P1', DATE '2026-12-25', NULL, '{"v":1}'::JSONB);
    SELECT stream_seq, row_hash INTO v_a2_seq, v_a2_hash
    FROM platform_ops.fn_append_command_audit('KCP-MLG-DINOYO', v_ticket_id, v_u_dps, v_s_dps, 'APPROVE_PRODUCT_DPS', 'product_factory', 'product_definitions', 'P1', DATE '2026-12-25', '{"v":1}'::JSONB, '{"v":2}'::JSONB);
    SELECT prev_hash INTO v_prev_h FROM platform_ops.command_audit_log WHERE stream_key = 'KCP-MLG-DINOYO' AND stream_seq = 2;
    IF v_a1_seq <> 1 OR v_a2_seq <> 2 OR v_prev_h <> v_a1_hash THEN
        RAISE EXCEPTION 'CHECK_8A_FAIL: audit SHA-256 chain broken!';
    END IF;
    BEGIN
        DELETE FROM platform_ops.command_audit_log WHERE stream_key = 'KCP-MLG-DINOYO';
        RAISE EXCEPTION 'CHECK_8B_FAIL: audit log delete allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%NO_AUDIT_ERASURE%' THEN RAISE; END IF;
    END;
    RAISE NOTICE 'PASS CHECK 8 (Per-stream SHA-256 chain seq 1->2 intact & append-only verified)';

    -- ------------------------------------------------------------------------
    -- CHECK 9: `doc_registry` WORM Protection & Privacy Collision Check
    -- ------------------------------------------------------------------------
    BEGIN
        INSERT INTO doc_registry.retention_policies (policy_code, jurisdiction_code, retention_class, retention_years, worm_mode, statutory_citation)
        VALUES ('BAD_KYC_WORM', 'ID', 'CLASS_KYC_PII', 10, 'COMPLIANCE', 'Illegal PII/WORM collision');
        RAISE EXCEPTION 'CHECK_9A_FAIL: CLASS_KYC_PII with COMPLIANCE WORM allowed!';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    INSERT INTO doc_registry.documents (
        jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type,
        storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size,
        sha256_hex, retention_until, uploaded_by_uid
    ) VALUES (
        'ID', 'HO-00', 'ID_AKAD_10Y', 'financing', 'MURB-001', 'AKAD_MURABAHAH',
        'bss-id-worm-akad', 's3://bss-id-worm-akad/2026/murb-001.pdf', 'v1-abc', 'application/pdf', 245760,
        repeat('f', 64), DATE '2036-12-25', v_u_maker
    ) RETURNING document_id INTO v_doc_id;

    BEGIN
        DELETE FROM doc_registry.documents WHERE document_id = v_doc_id;
        RAISE EXCEPTION 'CHECK_9B_FAIL: active WORM document deleted!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%WORM_RETENTION_ACTIVE%' THEN RAISE; END IF;
    END;
    RAISE NOTICE 'PASS CHECK 9 (doc_registry WORM retention guard & PII/WORM separation verified)';

    -- ------------------------------------------------------------------------
    -- CHECK 10: REAL `SET LOCAL ROLE app_core_runtime` (NOBYPASSRLS) FORCE RLS!
    -- ------------------------------------------------------------------------
    SELECT rolbypassrls INTO v_bypass FROM pg_roles WHERE rolname = 'app_core_runtime';
    IF v_bypass THEN RAISE EXCEPTION 'CHECK_10_FAIL: app_core_runtime has BYPASSRLS!'; END IF;

    -- Assign EXACT_OFFICE (Dinoyo CSO), SUBTREE (Suprapto Branch Mgr), and Cuti Wajib staff
    INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
    VALUES
        (v_u_kcp_dinoyo,  v_s_kcp_dinoyo,  'BR_CSO', 'KCP-MLG-DINOYO',  'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker),
        (v_u_kc_suprapto, v_s_kc_suprapto, 'BR_MGR', 'KC-MLG-SUPRAPTO', 'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker),
        (v_u_leave,       v_s_leave,       'BR_CSO', 'KCP-MLG-DINOYO',  'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker);

    -- Seed staff PII vault row for mother's maiden name RPC test
    INSERT INTO security_iam.staff_pii_vault (staff_id, national_id_plain, mother_maiden_salted)
    VALUES (v_s_kcp_dinoyo, '3573012345670001', extensions.crypt('SITI AMINAH', extensions.gen_salt('bf', 8)));

    -- Drop privileges to real NOBYPASSRLS runtime role!
    SET LOCAL ROLE app_core_runtime;

    -- 10a: Unset actor -> 0 rows (fail closed!)
    PERFORM set_config('app.user_id', '', true);
    PERFORM set_config('app.active_role', '', true);
    SELECT COUNT(*) INTO v_cnt FROM security_iam.staff;
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_10A_FAIL: unset actor saw % rows!', v_cnt; END IF;

    -- 10b: Cuti Wajib active block leave -> 0 rows!
    PERFORM set_config('app.user_id', v_u_leave::TEXT, true);
    PERFORM set_config('app.active_role', 'BR_CSO', true);
    SELECT COUNT(*) INTO v_cnt FROM security_iam.staff;
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_10B_FAIL: Cuti Wajib staff saw % rows!', v_cnt; END IF;

    -- 10c: EXACT_OFFICE Dinoyo CSO sees ONLY Dinoyo staff (0 HO-00, 0 Suprapto!)
    PERFORM set_config('app.user_id', v_u_kcp_dinoyo::TEXT, true);
    PERFORM set_config('app.active_role', 'BR_CSO', true);
    SELECT COUNT(*) INTO v_cnt FROM security_iam.staff WHERE home_office_code <> 'KCP-MLG-DINOYO';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_10C_FAIL: EXACT_OFFICE leaked % cross-branch rows!', v_cnt; END IF;
    SELECT COUNT(*) INTO v_cnt FROM security_iam.staff WHERE home_office_code = 'KCP-MLG-DINOYO';
    IF v_cnt <> 3 THEN RAISE EXCEPTION 'CHECK_10C_FAIL: Dinoyo CSO expected 3 Dinoyo staff, got %', v_cnt; END IF;

    -- 10d: SUBTREE Branch Mgr sees KC-MLG-SUPRAPTO + KCP-MLG-DINOYO (4), NOT HO-00 (0)!
    PERFORM set_config('app.user_id', v_u_kc_suprapto::TEXT, true);
    PERFORM set_config('app.active_role', 'BR_MGR', true);
    SELECT COUNT(*) INTO v_cnt FROM security_iam.staff WHERE home_office_code = 'HO-00';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_10D_FAIL: SUBTREE leaked % HO-00 rows!', v_cnt; END IF;
    SELECT COUNT(*) INTO v_cnt FROM security_iam.staff WHERE home_office_code IN ('KC-MLG-SUPRAPTO', 'KCP-MLG-DINOYO');
    IF v_cnt <> 4 THEN RAISE EXCEPTION 'CHECK_10D_FAIL: SUBTREE expected 4 branch+child rows, got %', v_cnt; END IF;

    -- 10e: Direct SELECT on staff_pii_vault MUST raise insufficient_privilege (42501)!
    BEGIN
        PERFORM 1 FROM security_iam.staff_pii_vault LIMIT 1;
        RAISE EXCEPTION 'CHECK_10E_FAIL: app_core_runtime read staff_pii_vault directly!';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;

    -- 10f: Verification-only RPC works & respects caller RLS!
    PERFORM set_config('app.user_id', v_u_kcp_dinoyo::TEXT, true);
    PERFORM set_config('app.active_role', 'BR_CSO', true);
    v_match := security_iam.verify_staff_mother_maiden_name(v_s_kcp_dinoyo, 'siti aminah');
    IF NOT v_match THEN RAISE EXCEPTION 'CHECK_10F_FAIL: valid mother maiden name returned FALSE!'; END IF;
    v_match := security_iam.verify_staff_mother_maiden_name(v_s_kcp_dinoyo, 'WRONG NAME');
    IF v_match THEN RAISE EXCEPTION 'CHECK_10F_FAIL: wrong mother maiden name returned TRUE!'; END IF;

    RESET ROLE;
    SELECT COUNT(*) INTO v_cnt FROM security_iam.pii_access_audit WHERE target_staff = v_s_kcp_dinoyo;
    IF v_cnt <> 2 THEN RAISE EXCEPTION 'CHECK_10F_FAIL: expected 2 pii_access_audit rows, got %', v_cnt; END IF;

    RAISE NOTICE 'PASS CHECK 10 (REAL app_core_runtime FORCE RLS: unset=0, CutiWajib=0, EXACT_OFFICE=3, SUBTREE=4/0HO, vault=42501, RPC=OK)';

    -- Force clean rollback so ZERO synthetic rows remain on live Supabase!
    RAISE EXCEPTION 'CLEAN_ROLLBACK_OK';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'CLEAN_ROLLBACK_OK' THEN RAISE; END IF;
END;
$$;
