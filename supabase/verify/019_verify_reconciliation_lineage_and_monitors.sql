-- ============================================================================
-- VERIFICATION SUITE 019: DETERMINISTIC RECONCILIATION, FUND LINEAGE &
--                         BALANCE MONITORS (`Wave 2A-1 Part 2`)
-- 10 surgical adversarial checks wrapped in BEGIN ... ROLLBACK (zero leaks!)
-- ============================================================================

BEGIN;

DO $$
DECLARE
    v_b_date      DATE;
    v_cnt         INT;
    v_raised      BOOLEAN;
    v_nostro_id   BIGINT;
    v_cash_id     BIGINT;
    v_wad_id      BIGINT;
    v_zakat_id    BIGINT;
    v_waqf_id     BIGINT;
    v_charity_id  BIGINT;
    v_mur_id      BIGINT;
    v_imp_1n      UUID;
    v_imp_n1      UUID;
    v_imp_bad     UUID;
    v_ext_1       UUID;
    v_ext_2       UUID;
    v_run_dry     UUID;
    v_run_1n      UUID;
    v_run_n1      UUID;
    v_run_sub     UUID;
    v_batch_1     BIGINT;
    v_batch_2     BIGINT;
    v_batch_3     BIGINT;
    v_line_1      BIGINT;
    v_line_2      BIGINT;
    v_run_stat    TEXT;
    v_exc_cnt     INT;
    v_match_grp   INT;
    v_s_mkr       UUID;
    v_s_chk       UUID;
    v_s_dps       UUID;
    v_s_mgr       UUID;
    v_u_mkr       UUID;
    v_u_chk       UUID;
    v_u_dps       UUID;
    v_u_mgr       UUID;
    v_doc_dps     UUID;
    v_p_din       UUID;
    v_dep_prod    UUID;
    v_dep_din     UUID;
    v_lot_1       UUID;
    v_lot_2       UUID;
    v_lot_3       UUID;
    v_rem_1       BIGINT;
    v_rem_2       BIGINT;
    v_rem_3       BIGINT;
    v_haul_dt     DATE;
    v_sum_alloc   BIGINT;
    v_mon_edge    UUID;
    v_mon_lvl     UUID;
    v_mon_glob    UUID;
    v_batch_inau  BIGINT;
    v_ev_cnt      INT;
    v_notif_cnt   INT;
    v_outbox_cnt  INT;
    v_view_rem    BIGINT;
    v_grp_id      UUID;
BEGIN
    SELECT ref_data.fn_current_business_date('ID') INTO v_b_date;
    SELECT id INTO v_nostro_id  FROM accounting.gl_accounts WHERE gl_code = '103100';
    SELECT id INTO v_cash_id    FROM accounting.gl_accounts WHERE gl_code = '101100';
    SELECT id INTO v_wad_id     FROM accounting.gl_accounts WHERE gl_code = '211100';
    SELECT id INTO v_zakat_id   FROM accounting.gl_accounts WHERE gl_code = '261100';
    SELECT id INTO v_waqf_id    FROM accounting.gl_accounts WHERE gl_code = '263100';
    SELECT id INTO v_charity_id FROM accounting.gl_accounts WHERE gl_code = '262100';
    SELECT id INTO v_mur_id     FROM accounting.gl_accounts WHERE gl_code = '121100';

    -- CHECK 1: Acyclic DAG (0 illegal FKs from accounting), 260 tables, 0 missing RLS, platform_ops = 16
    SELECT COUNT(*) INTO v_cnt
    FROM pg_constraint c
    JOIN pg_class cl ON cl.oid = c.conrelid
    JOIN pg_namespace n ON n.oid = cl.relnamespace
    JOIN pg_class r ON r.oid = c.confrelid
    JOIN pg_namespace rn ON rn.oid = r.relnamespace
    WHERE c.contype = 'f'
      AND n.nspname = 'accounting'
      AND rn.nspname NOT IN ('accounting', 'ref_data');
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_1a_FAIL: accounting has % illegal upward FKs!', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM information_schema.tables
    WHERE table_type = 'BASE TABLE'
      AND table_schema IN ('ref_data','party','accounting','doc_registry','security_iam','platform_ops','product_factory','collateral','trade_asset','origination','funding','financing','bullion','social_finance','cash_payment','treasury','reporting','market_intel');
    IF v_cnt < 260 THEN RAISE EXCEPTION 'CHECK_1b_FAIL: expected >= 260 base tables, got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM information_schema.tables
    WHERE table_type = 'BASE TABLE' AND table_schema = 'accounting'
      AND table_name IN (
          'recon_matching_rules','recon_statement_imports','recon_external_entries','recon_runs','recon_matches','recon_exceptions',
          'gl_fund_lots','gl_fund_lot_allocations','gl_balance_monitors','gl_balance_monitor_events'
      );
    IF v_cnt <> 10 THEN RAISE EXCEPTION 'CHECK_1b2_FAIL: expected all 10 Slice 019 tables, got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname IN ('ref_data','party','accounting','doc_registry','security_iam','platform_ops','product_factory','collateral','trade_asset','origination','funding','financing','bullion','social_finance','cash_payment','treasury','reporting','market_intel')
      AND c.relkind = 'r' AND NOT (c.relrowsecurity AND c.relforcerowsecurity);
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_1c_FAIL: % tables missing FORCE RLS!', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM information_schema.tables
    WHERE table_type = 'BASE TABLE' AND table_schema = 'platform_ops';
    IF v_cnt <> 16 THEN RAISE EXCEPTION 'CHECK_1d_FAIL: expected platform_ops = 16 tables, got %', v_cnt; END IF;
    RAISE NOTICE 'PASS CHECK 1 (DAG: 0 illegal FKs; 260/260 tables FORCE RLS; platform_ops=16)';

    -- CHECK 2: Currency mismatch & cross-mode double-match ban on recon tables
    INSERT INTO accounting.recon_statement_imports (office_code, home_org_path, source_channel, gl_account_id, currency_code, statement_date, statement_ref, imported_by)
    VALUES ('KCP-MLG-DINOYO', 'HO_00'::extensions.ltree, 'NOSTRO_MT940', v_nostro_id, 'IDR', v_b_date, 'MT940-CHK2', 'tester')
    RETURNING import_id INTO v_imp_bad;

    v_raised := FALSE;
    BEGIN
        INSERT INTO accounting.recon_external_entries (import_id, line_no, value_date, booking_date, currency_code, signed_amount_minor, reference_code)
        VALUES (v_imp_bad, 1, v_b_date, v_b_date, 'USD', -100000, 'BAD-CCY');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%RECON_CURRENCY_MISMATCH%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2a_FAIL: mismatched entry currency accepted!'; END IF;

    INSERT INTO accounting.recon_external_entries (import_id, line_no, value_date, booking_date, currency_code, signed_amount_minor, reference_code)
    VALUES (v_imp_bad, 1, v_b_date, v_b_date, 'IDR', -500000, 'REF-DBL-1')
    RETURNING ext_entry_id INTO v_ext_1;

    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 't19-dbl-gl', 'TEST', 'POSTED', 'm19', 'c19', 'Recon test GL')
    RETURNING batch_id INTO v_batch_1;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, open_item_ref)
    VALUES
        (v_batch_1, 1, 'KCP-MLG-DINOYO', v_nostro_id, 'IDR',  500000,  500000, 'REF-DBL-1'),
        (v_batch_1, 2, 'KCP-MLG-DINOYO', v_wad_id,    'IDR', -500000, -500000, 'REF-DBL-1');
    SELECT line_id INTO v_line_1 FROM accounting.gl_journal_lines WHERE batch_id = v_batch_1 AND line_no = 1;

    INSERT INTO accounting.recon_runs (run_kind, import_id, rule_code, office_code, home_org_path, gl_account_id, currency_code, as_of_date, status)
    VALUES ('EXTERNAL_STATEMENT', v_imp_bad, 'NOSTRO_EXACT_1TO1', 'KCP-MLG-DINOYO', 'HO_00'::extensions.ltree, v_nostro_id, 'IDR', v_b_date, 'BALANCED')
    RETURNING run_id INTO v_run_dry;
    v_grp_id := extensions.gen_random_uuid();
    INSERT INTO accounting.recon_matches (run_id, match_group_id, rule_code, match_cardinality, ext_entry_id, gl_line_id, currency_code, ext_amount_minor, gl_amount_minor)
    VALUES (v_run_dry, v_grp_id, 'NOSTRO_EXACT_1TO1', 'ONE_TO_ONE', v_ext_1, v_line_1, 'IDR', -500000, 500000);

    -- Attempt cross-mode solo double-match on already-matched ext_entry_id
    v_raised := FALSE;
    BEGIN
        INSERT INTO accounting.recon_matches (run_id, match_group_id, rule_code, match_cardinality, ext_entry_id, gl_line_id, currency_code, ext_amount_minor)
        VALUES (v_run_dry, extensions.gen_random_uuid(), 'RAIL_BATCH_1TON', 'ONE_TO_MANY', v_ext_1, NULL, 'IDR', -500000);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%RECON_DOUBLE_MATCH_FORBIDDEN%' OR SQLSTATE = '23505' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2b_FAIL: double-matching same external entry allowed!'; END IF;

    -- Attempt direct pair duplicate on same gl_line_id
    INSERT INTO accounting.recon_external_entries (import_id, line_no, value_date, booking_date, currency_code, signed_amount_minor, reference_code)
    VALUES (v_imp_bad, 2, v_b_date, v_b_date, 'IDR', -500000, 'REF-DBL-2')
    RETURNING ext_entry_id INTO v_ext_2;
    v_raised := FALSE;
    BEGIN
        INSERT INTO accounting.recon_matches (run_id, match_group_id, rule_code, match_cardinality, ext_entry_id, gl_line_id, currency_code, ext_amount_minor, gl_amount_minor)
        VALUES (v_run_dry, extensions.gen_random_uuid(), 'NOSTRO_EXACT_1TO1', 'ONE_TO_ONE', v_ext_2, v_line_1, 'IDR', -500000, 500000);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%RECON_DOUBLE_MATCH_FORBIDDEN%' OR SQLSTATE = '23505' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2c_FAIL: double-matching same GL line allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 2 (Currency mismatch & cross-mode double-match strictly blocked)';

    -- CHECK 3: 1:1 + 1:N reconciliation + dry-run purity + variance outbox emission
    INSERT INTO accounting.recon_statement_imports (office_code, home_org_path, source_channel, gl_account_id, currency_code, statement_date, statement_ref, imported_by)
    VALUES ('KCP-MLG-SOETTA', 'HO_00'::extensions.ltree, 'BI_FAST', v_nostro_id, 'IDR', v_b_date, 'BIFAST-1TON-19', 'tester')
    RETURNING import_id INTO v_imp_1n;

    -- 1:1 line (250k), 1:N batch (150k = 100k + 50k), and 1 unmatched external line (99k)
    INSERT INTO accounting.recon_external_entries (import_id, line_no, value_date, booking_date, currency_code, signed_amount_minor, reference_code, batch_ref_code)
    VALUES
        (v_imp_1n, 1, v_b_date, v_b_date, 'IDR', -250000, 'EX-1TO1-19', NULL),
        (v_imp_1n, 2, v_b_date, v_b_date, 'IDR', -150000, 'EX-1TON-HDR', 'BATCH-1TON-19'),
        (v_imp_1n, 3, v_b_date, v_b_date, 'IDR',  -99000, 'EX-ORPHAN-19', NULL);

    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 't19-1ton-gl', 'TEST', 'POSTED', 'm19', 'c19', '1:1 + 1:N test')
    RETURNING batch_id INTO v_batch_2;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, open_item_ref)
    VALUES
        (v_batch_2, 1, 'KCP-MLG-SOETTA', v_nostro_id, 'IDR',  250000,  250000, 'EX-1TO1-19'),
        (v_batch_2, 2, 'KCP-MLG-SOETTA', v_nostro_id, 'IDR',  100000,  100000, 'BATCH-1TON-19'),
        (v_batch_2, 3, 'KCP-MLG-SOETTA', v_nostro_id, 'IDR',   50000,   50000, 'BATCH-1TON-19'),
        (v_batch_2, 4, 'KCP-MLG-SOETTA', v_wad_id,    'IDR', -400000, -400000, 'BAL-19');

    -- Dry run writes zero matches/exceptions/outbox
    SELECT accounting.fn_run_statement_reconciliation(v_imp_1n, v_b_date, TRUE) INTO v_run_dry;
    SELECT COUNT(*) INTO v_cnt FROM accounting.recon_matches WHERE run_id = v_run_dry;
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_3a_FAIL: dry_run persisted % matches!', v_cnt; END IF;

    -- Live run persists 1:1 + 1:N + 1 UNMATCHED_EXTERNAL + outbox event
    SELECT accounting.fn_run_statement_reconciliation(v_imp_1n, v_b_date, FALSE) INTO v_run_1n;
    SELECT status, matched_groups, exception_count INTO v_run_stat, v_match_grp, v_exc_cnt
    FROM accounting.recon_runs WHERE run_id = v_run_1n;
    IF v_run_stat <> 'VARIANCE_OPEN' OR v_match_grp <> 2 OR v_exc_cnt <> 1 THEN
        RAISE EXCEPTION 'CHECK_3b_FAIL: expected VARIANCE_OPEN/2/1, got %/%/%', v_run_stat, v_match_grp, v_exc_cnt;
    END IF;
    SELECT COUNT(*) INTO v_outbox_cnt FROM platform_ops.outbox_events WHERE event_type = 'GL_RECON_VARIANCE' AND aggregate_id = v_run_1n::TEXT;
    IF v_outbox_cnt <> 1 THEN RAISE EXCEPTION 'CHECK_3c_FAIL: expected 1 GL_RECON_VARIANCE outbox event, got %', v_outbox_cnt; END IF;
    RAISE NOTICE 'PASS CHECK 3 (1:1 + 1:N recon + dry-run purity + variance outbox emitted)';

    -- CHECK 4: N:1 BALANCED reconciliation (2 external splits <-> 1 GL line)
    INSERT INTO accounting.recon_statement_imports (office_code, home_org_path, source_channel, gl_account_id, currency_code, statement_date, statement_ref, imported_by)
    VALUES ('KCP-MLG-KEPANJEN-1', 'HO_00'::extensions.ltree, 'QRIS', v_nostro_id, 'IDR', v_b_date, 'QRIS-NTO1-19', 'tester')
    RETURNING import_id INTO v_imp_n1;
    INSERT INTO accounting.recon_external_entries (import_id, line_no, value_date, booking_date, currency_code, signed_amount_minor, reference_code, batch_ref_code)
    VALUES
        (v_imp_n1, 1, v_b_date, v_b_date, 'IDR', -120000, 'QRIS-A', 'SPLIT-N1-19'),
        (v_imp_n1, 2, v_b_date, v_b_date, 'IDR',  -80000, 'QRIS-B', 'SPLIT-N1-19');
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 't19-nto1-gl', 'TEST', 'POSTED', 'm19', 'c19', 'N:1 test')
    RETURNING batch_id INTO v_batch_3;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, open_item_ref)
    VALUES
        (v_batch_3, 1, 'KCP-MLG-KEPANJEN-1', v_nostro_id, 'IDR',  200000,  200000, 'SPLIT-N1-19'),
        (v_batch_3, 2, 'KCP-MLG-KEPANJEN-1', v_wad_id,    'IDR', -200000, -200000, 'BAL-N1-19');
    SELECT accounting.fn_run_statement_reconciliation(v_imp_n1, v_b_date, FALSE) INTO v_run_n1;
    SELECT status, matched_groups, exception_count INTO v_run_stat, v_match_grp, v_exc_cnt
    FROM accounting.recon_runs WHERE run_id = v_run_n1;
    IF v_run_stat <> 'BALANCED' OR v_match_grp <> 1 OR v_exc_cnt <> 0 THEN
        RAISE EXCEPTION 'CHECK_4_FAIL: expected BALANCED/1/0, got %/%/%', v_run_stat, v_match_grp, v_exc_cnt;
    END IF;
    RAISE NOTICE 'PASS CHECK 4 (N:1 split settlement reconciliation BALANCED with 0 variance)';

    -- Setup IAM, Party, Deposit Account for Checks 5, 9, 10
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES
        ('NIP-19-MKR', 'Maker 19',   'ID', 'KCP-MLG-DINOYO',  'ACTIVE', DATE '2028-01-01'),
        ('NIP-19-CHK', 'Checker 19', 'ID', 'HO-00',           'ACTIVE', DATE '2028-01-01'),
        ('NIP-19-DPS', 'DPS 19',     'ID', 'HO-00',           'ACTIVE', DATE '2028-01-01'),
        ('NIP-19-MGR', 'Mgr 19',     'ID', 'KC-MLG-SUPRAPTO', 'ACTIVE', DATE '2028-01-01');
    SELECT staff_id INTO v_s_mkr FROM security_iam.staff WHERE employee_nip = 'NIP-19-MKR';
    SELECT staff_id INTO v_s_chk FROM security_iam.staff WHERE employee_nip = 'NIP-19-CHK';
    SELECT staff_id INTO v_s_dps FROM security_iam.staff WHERE employee_nip = 'NIP-19-DPS';
    SELECT staff_id INTO v_s_mgr FROM security_iam.staff WHERE employee_nip = 'NIP-19-MGR';
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_mkr, 'u19_mkr') RETURNING user_id INTO v_u_mkr;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_chk, 'u19_chk') RETURNING user_id INTO v_u_chk;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_dps, 'u19_dps') RETURNING user_id INTO v_u_dps;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_mgr, 'u19_mgr') RETURNING user_id INTO v_u_mgr;
    INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
    VALUES
        (v_u_dps, v_s_dps, 'DPS_SC_MEM', 'HO-00',           'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_mkr, v_u_chk),
        (v_u_mgr, v_s_mgr, 'BR_MGR',     'KC-MLG-SUPRAPTO', 'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_mkr, v_u_chk);
    INSERT INTO security_iam.user_permission_overrides (user_id, staff_id, effect, override_type, target_key, valid_period, reason_code, maker_user_id, checker_user_id)
    VALUES (v_u_mgr, v_s_mgr, 'DENY', 'OFFICE', 'KCP-MLG-SOETTA', tstzrange(now() - interval '1 hour', now() + interval '1 day', '[)'), 'COI_19', v_u_mkr, v_u_chk);
    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES ('ID', 'HO-00', 'ID_FATWA_25Y', 'product_factory', 'dps-19', 'DPS_OPINI', 'bss-worm', 's3://bss/dps19.pdf', 'v1', 'application/pdf', 1024, repeat('9',64), DATE '2051-12-27', v_u_dps)
    RETURNING document_id INTO v_doc_dps;
    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, party_roles, legal_name, display_name, kyc_status, activated_on)
    VALUES ('CIF-19-DIN', 'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', ARRAY['CUSTOMER'], 'Cust 19', 'C19', 'ACTIVE', v_b_date - 30)
    RETURNING party_id INTO v_p_din;
    INSERT INTO product_factory.deposit_products (product_code, short_name, display_name, jurisdiction_code, currency_code, deposit_category, akad_type, control_gl_code, dps_approval_doc_id, dps_approved_by_staff_id, status)
    VALUES ('WAD19', 'WAD19', 'Wadiah 19', 'ID', 'IDR', 'DEMAND_SAVINGS', 'WADIAH_YAD_DHAMANAH', '211100', v_doc_dps, v_s_dps, 'ACTIVE')
    RETURNING product_id INTO v_dep_prod;
    INSERT INTO funding.deposit_accounts (account_no, party_id, product_id, office_code, currency_code, status, activated_on)
    VALUES ('7001900001', v_p_din, v_dep_prod, 'KCP-MLG-DINOYO', 'IDR', 'ACTIVE', v_b_date - 10)
    RETURNING account_id INTO v_dep_din;

    -- CHECK 5: Sub-ledger <-> GL recon + UNPOSTED_SUBLEDGER_TXN + RAK > 180d aging
    INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key, recorded_by_staff_id, gl_batch_ref_id)
    VALUES (v_dep_din, 'KCP-MLG-DINOYO', 'IDR', 'DEPOSIT', 'CREDIT', 333000, v_b_date, v_b_date, 'd19-unposted', v_s_mkr, NULL);

    -- Aged RAK open item (200 days old!)
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date - 200, v_b_date - 200, v_b_date - 200, 't19-rak-old', 'TEST', 'POSTED', 'm19', 'c19', 'Aged RAK 200d')
    RETURNING batch_id INTO v_batch_1;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, counterparty_office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, open_item_ref)
    VALUES
        (v_batch_1, 1, 'KCP-MLG-DINOYO', 'HO-00', (SELECT id FROM accounting.gl_accounts WHERE gl_code = '811100'), 'IDR',  125000,  125000, 'RAK-OLD-200D'),
        (v_batch_1, 2, 'KCP-MLG-DINOYO', 'HO-00', v_wad_id, 'IDR', -125000, -125000, 'BAL-OLD');

    SELECT accounting.fn_run_subledger_gl_recon('KCP-MLG-DINOYO', 'IDR', v_b_date) INTO v_run_sub;
    SELECT COUNT(*) INTO v_cnt FROM accounting.recon_exceptions WHERE run_id = v_run_sub AND exception_type = 'UNPOSTED_SUBLEDGER_TXN';
    IF v_cnt = 0 THEN RAISE EXCEPTION 'CHECK_5a_FAIL: UNPOSTED_SUBLEDGER_TXN not flagged!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM accounting.recon_exceptions WHERE run_id = v_run_sub AND exception_type = 'RAK_AGING_OVER_180D' AND aging_days >= 200;
    IF v_cnt = 0 THEN RAISE EXCEPTION 'CHECK_5b_FAIL: RAK_AGING_OVER_180D (>=200d) not flagged!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM accounting.recon_exceptions WHERE run_id = v_run_sub AND exception_type = 'SUBLEDGER_GL_VARIANCE';
    IF v_cnt = 0 THEN RAISE EXCEPTION 'CHECK_5c_FAIL: SUBLEDGER_GL_VARIANCE not flagged!'; END IF;
    RAISE NOTICE 'PASS CHECK 5 (Sub-ledger<->GL + UNPOSTED_SUBLEDGER_TXN + RAK_AGING_OVER_180D)';

    -- CHECK 6: FIFO_RESTRICTED on 261100 Zakat + 354-day lunar Haul
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date - 10, v_b_date - 10, v_b_date - 10, 't19-zak-in1', 'social_finance', 'POSTED', 'm19', 'c19', 'Zakat lot 1')
    RETURNING batch_id INTO v_batch_1;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref)
    VALUES
        (v_batch_1, 1, 'KCP-MLG-DINOYO', v_cash_id,  'IDR',  100000,  100000, 'SOCIAL_FUND', 'ZAK-L1'),
        (v_batch_1, 2, 'KCP-MLG-DINOYO', v_zakat_id, 'IDR', -100000, -100000, 'SOCIAL_FUND', 'ZAK-L1');

    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 't19-zak-in2', 'social_finance', 'POSTED', 'm19', 'c19', 'Zakat lot 2')
    RETURNING batch_id INTO v_batch_2;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref)
    VALUES
        (v_batch_2, 1, 'KCP-MLG-DINOYO', v_cash_id,  'IDR',  200000,  200000, 'SOCIAL_FUND', 'ZAK-L2'),
        (v_batch_2, 2, 'KCP-MLG-DINOYO', v_zakat_id, 'IDR', -200000, -200000, 'SOCIAL_FUND', 'ZAK-L2');

    -- Verify 354-day lunar Haul on Lot 1
    SET CONSTRAINTS accounting.trg_zz_gl_line_apply_lineage IMMEDIATE;
    SELECT lot_id, haul_due_date INTO v_lot_1, v_haul_dt FROM accounting.gl_fund_lots WHERE source_tag = 'ZAK-L1';
    SELECT lot_id INTO v_lot_2 FROM accounting.gl_fund_lots WHERE source_tag = 'ZAK-L2';
    IF v_haul_dt <> (v_b_date - 10 + 354) THEN
        RAISE EXCEPTION 'CHECK_6a_FAIL: expected 354-day lunar haul %, got %', (v_b_date - 10 + 354), v_haul_dt;
    END IF;

    -- Disburse 150k -> must exhaust Lot 1 (100k) first, then take 50k from Lot 2!
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 't19-zak-out', 'social_finance', 'POSTED', 'm19', 'c19', 'Zakat payout 150k')
    RETURNING batch_id INTO v_batch_3;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref)
    VALUES
        (v_batch_3, 1, 'KCP-MLG-DINOYO', v_zakat_id, 'IDR',  150000,  150000, 'SOCIAL_FUND', 'ZAK-OUT'),
        (v_batch_3, 2, 'KCP-MLG-DINOYO', v_cash_id,  'IDR', -150000, -150000, 'SOCIAL_FUND', 'ZAK-OUT');
    SET CONSTRAINTS accounting.trg_zz_gl_line_apply_lineage IMMEDIATE;

    SELECT remaining_amount_minor INTO v_rem_1 FROM accounting.gl_fund_lots WHERE lot_id = v_lot_1;
    SELECT remaining_amount_minor INTO v_rem_2 FROM accounting.gl_fund_lots WHERE lot_id = v_lot_2;
    IF v_rem_1 <> 0 OR v_rem_2 <> 150000 THEN
        RAISE EXCEPTION 'CHECK_6b_FAIL: expected FIFO remaining 0 / 150000, got % / %', v_rem_1, v_rem_2;
    END IF;

    -- Same-TX INAU -> POSTED idempotency check (must create exactly 1 lot, no duplicate error!)
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 't19-zak-inau-same-tx', 'social_finance', 'INAU', 'm19', 'Same-TX INAU->POSTED Zakat')
    RETURNING batch_id INTO v_batch_inau;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref)
    VALUES
        (v_batch_inau, 1, 'KCP-MLG-DINOYO', v_cash_id,  'IDR',  50000,  50000, 'SOCIAL_FUND', 'ZAK-INAU-19'),
        (v_batch_inau, 2, 'KCP-MLG-DINOYO', v_zakat_id, 'IDR', -50000, -50000, 'SOCIAL_FUND', 'ZAK-INAU-19');
    UPDATE accounting.gl_journal_batches SET status = 'POSTED', checker_id = 'c19' WHERE batch_id = v_batch_inau;
    SET CONSTRAINTS accounting.trg_zz_gl_line_apply_lineage IMMEDIATE;
    SET CONSTRAINTS accounting.trg_zz_gl_batch_post_apply_lineage IMMEDIATE;
    SELECT COUNT(*) INTO v_cnt FROM accounting.gl_fund_lots WHERE source_tag = 'ZAK-INAU-19';
    IF v_cnt <> 1 THEN
        RAISE EXCEPTION 'CHECK_6c_FAIL: expected exactly 1 lot for same-TX INAU->POSTED, got %', v_cnt;
    END IF;
    RAISE NOTICE 'PASS CHECK 6 (FIFO_RESTRICTED on 261100 Zakat + 354d lunar Haul + same-TX INAU->POSTED idempotency)';

    -- CHECK 7: LOCKED_CORPUS on 263100 + PROPORTIONAL_HAMILTON [100,100,1] debit 200 exact 0-loss!
    PERFORM accounting.fn_post_from_template(
        'SOCIAL_WAQF_PERPETUAL_ENDOWMENT', 't19-wqf-lock', 'KCP-MLG-DINOYO', 'IDR',
        '{"amount_minor": 1000000}'::jsonb, '{}'::jsonb, v_b_date, v_b_date, 'm19', 'c19'
    );
    v_raised := FALSE;
    BEGIN
        INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, description)
        VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 't19-wqf-bad', 'TEST', 'POSTED', 'm19', 'Illegal Waqf drain')
        RETURNING batch_id INTO v_batch_1;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code)
        VALUES
            (v_batch_1, 1, 'KCP-MLG-DINOYO', v_waqf_id, 'IDR',  50000,  50000, 'SOCIAL_FUND'),
            (v_batch_1, 2, 'KCP-MLG-DINOYO', v_cash_id, 'IDR', -50000, -50000, 'SOCIAL_FUND');
        SET CONSTRAINTS accounting.trg_zz_gl_line_apply_lineage IMMEDIATE;
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%GL_NORMAL_BALANCE_FLOOR_BREACHED%' AND SQLERRM LIKE '%WAQF_CORPUS_LOT_LOCKED%' THEN
            v_raised := TRUE;
        ELSE RAISE;
        END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_7a_FAIL: LOCKED_CORPUS did not raise both required error tokens!'; END IF;

    -- PROPORTIONAL_HAMILTON on 262100? Switch temporarily inside rollback txn on a test pool account (or 262200)
    UPDATE accounting.gl_accounts SET lineage_policy = 'PROPORTIONAL_HAMILTON' WHERE gl_code = '262200';
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 't19-ham-in', 'TEST', 'POSTED', 'm19', 'c19', 'Hamilton lots [100,100,1]')
    RETURNING batch_id INTO v_batch_2;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref)
    VALUES
        (v_batch_2, 1, 'KCP-MLG-KEPANJEN-1', v_cash_id, 'IDR', 201, 201, 'SOCIAL_FUND', 'HAM-C'),
        (v_batch_2, 2, 'KCP-MLG-KEPANJEN-1', (SELECT id FROM accounting.gl_accounts WHERE gl_code = '262200'), 'IDR', -100, -100, 'SOCIAL_FUND', 'HAM-1'),
        (v_batch_2, 3, 'KCP-MLG-KEPANJEN-1', (SELECT id FROM accounting.gl_accounts WHERE gl_code = '262200'), 'IDR', -100, -100, 'SOCIAL_FUND', 'HAM-2'),
        (v_batch_2, 4, 'KCP-MLG-KEPANJEN-1', (SELECT id FROM accounting.gl_accounts WHERE gl_code = '262200'), 'IDR',   -1,   -1, 'SOCIAL_FUND', 'HAM-3');

    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 't19-ham-out', 'TEST', 'POSTED', 'm19', 'c19', 'Hamilton debit 200')
    RETURNING batch_id INTO v_batch_3;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref)
    VALUES
        (v_batch_3, 1, 'KCP-MLG-KEPANJEN-1', (SELECT id FROM accounting.gl_accounts WHERE gl_code = '262200'), 'IDR',  200,  200, 'SOCIAL_FUND', 'HAM-OUT'),
        (v_batch_3, 2, 'KCP-MLG-KEPANJEN-1', v_cash_id, 'IDR', -200, -200, 'SOCIAL_FUND', 'HAM-OUT');
    SET CONSTRAINTS accounting.trg_zz_gl_line_apply_lineage IMMEDIATE;
    SELECT line_id INTO v_line_2 FROM accounting.gl_journal_lines WHERE batch_id = v_batch_3 AND line_no = 1;

    SELECT SUM(allocated_minor) INTO v_sum_alloc FROM accounting.gl_fund_lot_allocations WHERE consuming_line_id = v_line_2;
    SELECT remaining_amount_minor INTO v_rem_1 FROM accounting.gl_fund_lots WHERE source_tag = 'HAM-1';
    SELECT remaining_amount_minor INTO v_rem_2 FROM accounting.gl_fund_lots WHERE source_tag = 'HAM-2';
    SELECT remaining_amount_minor INTO v_rem_3 FROM accounting.gl_fund_lots WHERE source_tag = 'HAM-3';
    IF v_sum_alloc <> 200 OR (v_rem_1 + v_rem_2 + v_rem_3) <> 1 THEN
        RAISE EXCEPTION 'CHECK_7b_FAIL: Hamilton expected alloc=200/rem_sum=1, got %/%', v_sum_alloc, (v_rem_1 + v_rem_2 + v_rem_3);
    END IF;
    RAISE NOTICE 'PASS CHECK 7 (LOCKED_CORPUS 263100 dual-token block + PROPORTIONAL_HAMILTON [100,100,1]-200 rem=%/%/%)', v_rem_1, v_rem_2, v_rem_3;

    -- CHECK 8: reporting.v_fund_lineage_pool_attribution view
    SELECT total_remaining_minor INTO v_view_rem
    FROM reporting.v_fund_lineage_pool_attribution
    WHERE office_code = 'KCP-MLG-DINOYO' AND gl_code = '261100' AND currency_code = 'IDR' AND fund_pool_code = 'SOCIAL_FUND';
    IF v_view_rem <> 200000 THEN
        RAISE EXCEPTION 'CHECK_8_FAIL: view expected 200000 remaining on 261100 (150k + 50k INAU->POSTED), got %', v_view_rem;
    END IF;
    RAISE NOTICE 'PASS CHECK 8 (reporting.v_fund_lineage_pool_attribution accurate: 261100 rem=200000)';

    -- CHECK 9: Synchronous EDGE vs LEVEL Balance Monitors + outbox_events & user_notifications
    INSERT INTO accounting.gl_balance_monitors (monitor_code, monitor_name, ledger_code, office_code, gl_account_id, currency_code, fund_pool_code, comparator, threshold_minor, alert_mode, severity, notify_user_id, notify_staff_id)
    VALUES
        ('MON_EDGE_19', 'Edge charity alert',  'BASE_0L', 'KCP-MLG-SOETTA', v_charity_id, 'IDR', 'SOCIAL_FUND', 'GT', 100000, 'EDGE',  'SHARIA_ALERT',    v_u_mgr, v_s_mgr),
        ('MON_LVL_19',  'Level charity alert', 'BASE_0L', 'KCP-MLG-SOETTA', v_charity_id, 'IDR', 'SOCIAL_FUND', 'GT', 100000, 'LEVEL', 'ACTION_REQUIRED', v_u_mgr, v_s_mgr);
    SELECT monitor_id INTO v_mon_edge FROM accounting.gl_balance_monitors WHERE monitor_code = 'MON_EDGE_19';
    SELECT monitor_id INTO v_mon_lvl  FROM accounting.gl_balance_monitors WHERE monitor_code = 'MON_LVL_19';

    -- Breach 1: 150k > 100k -> BOTH EDGE and LEVEL emit BREACH_ENTERED
    PERFORM accounting.fn_post_from_template('FIN_TAZIR_TO_KEBAJIKAN', 't19-mon-1', 'KCP-MLG-SOETTA', 'IDR', '{"tazir_minor": 150000}'::jsonb, '{}'::jsonb, v_b_date, v_b_date, 'm19', 'c19');
    -- Breach 2: 250k > 100k -> EDGE stays SILENT, LEVEL emits BREACH_PERSISTING!
    PERFORM accounting.fn_post_from_template('FIN_TAZIR_TO_KEBAJIKAN', 't19-mon-2', 'KCP-MLG-SOETTA', 'IDR', '{"tazir_minor": 100000}'::jsonb, '{}'::jsonb, v_b_date, v_b_date, 'm19', 'c19');

    SELECT COUNT(*) INTO v_ev_cnt FROM accounting.gl_balance_monitor_events WHERE monitor_id = v_mon_edge;
    IF v_ev_cnt <> 1 THEN RAISE EXCEPTION 'CHECK_9a_FAIL: EDGE monitor expected 1 event, got %', v_ev_cnt; END IF;
    SELECT COUNT(*) INTO v_ev_cnt FROM accounting.gl_balance_monitor_events WHERE monitor_id = v_mon_lvl;
    IF v_ev_cnt <> 2 THEN RAISE EXCEPTION 'CHECK_9b_FAIL: LEVEL monitor expected 2 events, got %', v_ev_cnt; END IF;
    SELECT COUNT(*) INTO v_notif_cnt FROM platform_ops.user_notifications WHERE category = 'BALANCE_MONITOR' AND entity_id IN (v_mon_edge, v_mon_lvl);
    IF v_notif_cnt <> 3 THEN RAISE EXCEPTION 'CHECK_9c_FAIL: expected 3 BALANCE_MONITOR notifications, got %', v_notif_cnt; END IF;
    SELECT COUNT(*) INTO v_outbox_cnt FROM platform_ops.outbox_events WHERE event_type = 'BALANCE_MONITOR_BREACH' AND aggregate_id IN (v_mon_edge::TEXT, v_mon_lvl::TEXT);
    IF v_outbox_cnt <> 3 THEN RAISE EXCEPTION 'CHECK_9d_FAIL: expected 3 BALANCE_MONITOR_BREACH outbox events, got %', v_outbox_cnt; END IF;

    -- Global EDGE monitor (office_code IS NULL) must fire independently per branch!
    INSERT INTO accounting.gl_balance_monitors (monitor_code, monitor_name, ledger_code, office_code, gl_account_id, currency_code, fund_pool_code, comparator, threshold_minor, alert_mode, severity)
    VALUES ('MON_GLOB_EDGE_19', 'Global Edge charity alert', 'BASE_0L', NULL, v_charity_id, 'IDR', 'SOCIAL_FUND', 'GT', 50000, 'EDGE', 'SHARIA_ALERT')
    RETURNING monitor_id INTO v_mon_glob;
    PERFORM accounting.fn_post_from_template('FIN_TAZIR_TO_KEBAJIKAN', 't19-mon-glob-din', 'KCP-MLG-DINOYO', 'IDR', '{"tazir_minor": 60000}'::jsonb, '{}'::jsonb, v_b_date, v_b_date, 'm19', 'c19');
    PERFORM accounting.fn_post_from_template('FIN_TAZIR_TO_KEBAJIKAN', 't19-mon-glob-soe', 'KCP-MLG-SOETTA', 'IDR', '{"tazir_minor": 60000}'::jsonb, '{}'::jsonb, v_b_date, v_b_date, 'm19', 'c19');
    -- Second Dinoyo breach stays silent (already breached for Dinoyo:SOCIAL_FUND)
    PERFORM accounting.fn_post_from_template('FIN_TAZIR_TO_KEBAJIKAN', 't19-mon-glob-din2', 'KCP-MLG-DINOYO', 'IDR', '{"tazir_minor": 10000}'::jsonb, '{}'::jsonb, v_b_date, v_b_date, 'm19', 'c19');
    SELECT COUNT(*) INTO v_ev_cnt FROM accounting.gl_balance_monitor_events WHERE monitor_id = v_mon_glob AND transition_kind = 'BREACH_ENTERED';
    IF v_ev_cnt <> 2 THEN RAISE EXCEPTION 'CHECK_9e_FAIL: Global EDGE monitor expected 2 per-branch BREACH_ENTERED events, got %', v_ev_cnt; END IF;
    RAISE NOTICE 'PASS CHECK 9 (EDGE=1 vs LEVEL=2 + Global per-branch EDGE=2 + 3 notifications + 3 outbox events)';

    -- CHECK 10: REAL app_core_runtime FORCE RLS on recon_runs, gl_fund_lots, gl_balance_monitors
    SET LOCAL ROLE app_core_runtime;
    PERFORM set_config('app.user_id', v_u_mgr::TEXT, TRUE);
    PERFORM set_config('app.active_role', 'BR_MGR', TRUE);
    SELECT COUNT(*) INTO v_cnt FROM accounting.recon_runs WHERE office_code = 'KCP-MLG-SOETTA';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_10a_FAIL: denied Soetta recon_runs leaked % rows!', v_cnt; END IF;
    SELECT COUNT(*) INTO v_cnt FROM accounting.gl_fund_lots WHERE office_code = 'KCP-MLG-SOETTA';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_10b_FAIL: denied Soetta gl_fund_lots leaked % rows!', v_cnt; END IF;
    SELECT COUNT(*) INTO v_cnt FROM accounting.gl_balance_monitors WHERE office_code = 'KCP-MLG-SOETTA';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_10c_FAIL: denied Soetta gl_balance_monitors leaked % rows!', v_cnt; END IF;
    SELECT COUNT(*) INTO v_cnt FROM accounting.recon_runs WHERE office_code = 'KCP-MLG-DINOYO';
    IF v_cnt = 0 THEN RAISE EXCEPTION 'CHECK_10d_FAIL: Dinoyo recon_runs unexpectedly empty!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM accounting.gl_fund_lots WHERE office_code = 'KCP-MLG-DINOYO';
    IF v_cnt = 0 THEN RAISE EXCEPTION 'CHECK_10e_FAIL: Dinoyo gl_fund_lots unexpectedly empty!'; END IF;
    RESET ROLE;
    RAISE NOTICE 'PASS CHECK 10 (REAL app_core_runtime FORCE RLS: Soetta denied=0 across all 3 tables, Dinoyo visible>0)';

    RAISE NOTICE '=== SLICE 019 VERIFY COMPLETE: 10/10 RECON, LINEAGE & MONITOR CHECKS PASSED ===';
END;
$$;

ROLLBACK;
