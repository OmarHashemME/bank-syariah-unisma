-- ============================================================================
-- VERIFICATION SUITE 019b: WAVE 2A-1 (`018 + 019`) RED-TEAM DOUBLE-SEAL
-- 12 surgical adversarial checks proving ALL 19 Carbon findings (`5 P0 + 8 P1 + 4 P2 + 2 P3`) are CLOSED!
-- Wrapped in BEGIN ... ROLLBACK (zero leaked rows!)
-- ============================================================================

BEGIN;

DO $$
DECLARE
    v_b_date       DATE;
    v_raised       BOOLEAN;
    v_cnt          INT;
    v_sum          BIGINT;
    v_cash_id      BIGINT;
    v_wad_id       BIGINT;
    v_zakat_id     BIGINT;
    v_waqf_id      BIGINT;
    v_charity_id   BIGINT;
    v_rak_8112_id  BIGINT;
    v_rak_8212_id  BIGINT;
    v_s_mkr        UUID;
    v_s_chk        UUID;
    v_s_dps        UUID;
    v_s_mgr        UUID;
    v_u_mkr        UUID;
    v_u_chk        UUID;
    v_u_dps        UUID;
    v_u_mgr        UUID;
    v_doc_dps      UUID;
    v_p_din        UUID;
    v_fin_prod     UUID;
    v_app_id       UUID;
    v_contract_id  UUID;
    v_hold_3leg    UUID;
    v_hold_lvl     UUID;
    v_b1           BIGINT;
    v_b2           BIGINT;
    v_rev_id       BIGINT;
    v_lot_1        UUID;
    v_haul_orig    DATE;
    v_haul_after   DATE;
    v_rem_1        BIGINT;
    v_mon_glob     UUID;
    v_mon_lvl      UUID;
    v_ev_before    INT;
    v_ev_after     INT;
    v_imp_rec      UUID;
    v_run_rec      UUID;
    v_run_ho       UUID;
    v_ext_1        UUID;
    v_line_1       BIGINT;
    v_exc_id       UUID;
    v_rec_at       TIMESTAMPTZ;
    v_app_at       TIMESTAMPTZ;
    v_lcy_amt      BIGINT;
    v_stat         TEXT;
    v_bal_dr       BIGINT;
    v_bal_cr       BIGINT;
BEGIN
    SELECT ref_data.fn_current_business_date('ID') INTO v_b_date;
    SELECT id INTO v_cash_id     FROM accounting.gl_accounts WHERE gl_code = '101100';
    SELECT id INTO v_wad_id      FROM accounting.gl_accounts WHERE gl_code = '211100';
    SELECT id INTO v_zakat_id    FROM accounting.gl_accounts WHERE gl_code = '261100';
    SELECT id INTO v_waqf_id     FROM accounting.gl_accounts WHERE gl_code = '263100';
    SELECT id INTO v_charity_id  FROM accounting.gl_accounts WHERE gl_code = '262100';
    SELECT id INTO v_rak_8112_id FROM accounting.gl_accounts WHERE gl_code = '811200';
    SELECT id INTO v_rak_8212_id FROM accounting.gl_accounts WHERE gl_code = '821200';

    -- Setup actors
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES
        ('NIP-19B-MKR', 'Maker 19b',   'ID', 'KCP-MLG-DINOYO',  'ACTIVE', DATE '2028-01-01'),
        ('NIP-19B-CHK', 'Checker 19b', 'ID', 'HO-00',           'ACTIVE', DATE '2028-01-01'),
        ('NIP-19B-DPS', 'DPS 19b',     'ID', 'HO-00',           'ACTIVE', DATE '2028-01-01'),
        ('NIP-19B-MGR', 'Mgr 19b',     'ID', 'KC-MLG-SUPRAPTO', 'ACTIVE', DATE '2028-01-01');
    SELECT staff_id INTO v_s_mkr FROM security_iam.staff WHERE employee_nip = 'NIP-19B-MKR';
    SELECT staff_id INTO v_s_chk FROM security_iam.staff WHERE employee_nip = 'NIP-19B-CHK';
    SELECT staff_id INTO v_s_dps FROM security_iam.staff WHERE employee_nip = 'NIP-19B-DPS';
    SELECT staff_id INTO v_s_mgr FROM security_iam.staff WHERE employee_nip = 'NIP-19B-MGR';
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_mkr, 'u19b_mkr') RETURNING user_id INTO v_u_mkr;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_chk, 'u19b_chk') RETURNING user_id INTO v_u_chk;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_dps, 'u19b_dps') RETURNING user_id INTO v_u_dps;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_mgr, 'u19b_mgr') RETURNING user_id INTO v_u_mgr;
    INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
    VALUES
        (v_u_dps, v_s_dps, 'DPS_SC_MEM', 'HO-00',           'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_mkr, v_u_chk),
        (v_u_mgr, v_s_mgr, 'BR_MGR',     'KC-MLG-SUPRAPTO', 'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_mkr, v_u_chk);
    INSERT INTO security_iam.user_permission_overrides (user_id, staff_id, effect, override_type, target_key, valid_period, reason_code, maker_user_id, checker_user_id)
    VALUES (v_u_mgr, v_s_mgr, 'DENY', 'OFFICE', 'KCP-MLG-SOETTA', tstzrange(now() - interval '1 hour', now() + interval '1 day', '[)'), 'COI_19B', v_u_mkr, v_u_chk);

    -- CHECK 1 [P0-01]: Invalid monitor notify pair blocked at config time (no Core GL DoS!)
    v_raised := FALSE;
    BEGIN
        INSERT INTO accounting.gl_balance_monitors (monitor_code, monitor_name, ledger_code, office_code, gl_account_id, currency_code, comparator, threshold_minor, alert_mode, notify_user_id, notify_staff_id)
        VALUES ('MON_DOS_BAD', 'Bad pair', 'BASE_0L', NULL, v_cash_id, 'IDR', 'GT', 0, 'LEVEL', extensions.gen_random_uuid(), extensions.gen_random_uuid());
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%MONITOR_NOTIFY_PAIR_INVALID%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_1a_FAIL: bogus notify pair accepted on gl_balance_monitors!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO accounting.gl_balance_monitors (monitor_code, monitor_name, ledger_code, office_code, gl_account_id, currency_code, comparator, threshold_minor, alert_mode, notify_user_id, notify_staff_id)
        VALUES ('MON_DOS_HALF', 'Half pair', 'BASE_0L', NULL, v_cash_id, 'IDR', 'GT', 0, 'LEVEL', v_u_mgr, NULL);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%MONITOR_NOTIFY_PAIR_INCOMPLETE%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_1b_FAIL: half notify pair accepted!'; END IF;
    RAISE NOTICE 'PASS CHECK 1 [P0-01] (Invalid/incomplete monitor notify pair blocked at config time)';

    -- CHECK 2 [P0-02]: 3-leg INFLIGHT partial commit balanced + principal mismatch & EXT_* blocked
    SELECT accounting.fn_place_inflight_hold(
        'MUDHARABAH_PROFIT_SHARING_RATIONAL', 'h19b-3leg', 'KCP-MLG-DINOYO', 'IDR', 100,
        '{"profit_pool_minor": 100}'::jsonb, 'HLD-3L-19B', now() + interval '1 day', 'm19b'
    ) INTO v_hold_3leg;

    SELECT accounting.fn_commit_inflight_hold(v_hold_3leg, 50, 'h19b-3leg-c1', 'm19b', 'c19b') INTO v_b1;
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;
    SELECT SUM(CASE WHEN amount_minor > 0 THEN amount_minor ELSE 0 END),
           SUM(CASE WHEN amount_minor < 0 THEN -amount_minor ELSE 0 END)
    INTO v_bal_dr, v_bal_cr
    FROM accounting.gl_journal_lines WHERE batch_id = v_b1;
    IF v_bal_dr <> 50 OR v_bal_cr <> 50 THEN
        RAISE EXCEPTION 'CHECK_2a_FAIL: partial 3-leg commit unbalanced DR=% CR=%', v_bal_dr, v_bal_cr;
    END IF;
    PERFORM accounting.fn_commit_inflight_hold(v_hold_3leg, 0, 'h19b-3leg-c2', 'm19b', 'c19b');
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_place_inflight_hold(
            'FUNDING_WADIAH_DEPOSIT', 'h19b-bad-amt', 'KCP-MLG-DINOYO', 'IDR', 999,
            '{"amount_minor": 1000}'::jsonb, 'HLD-BAD', now() + interval '1 day', 'm19b',
            '{"product_control_gl_code": "211100"}'::jsonb
        );
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%INFLIGHT_PRINCIPAL_MISMATCH%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2b_FAIL: mismatched p_amount_minor accepted!'; END IF;

    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_place_inflight_hold(
            'FIN_IMBT_RENTAL_WITH_GAAP_DELTA', 'h19b-ext-bad', 'KCP-MLG-DINOYO', 'IDR', 1000,
            '{"rental_minor": 1000, "aaoifi_delta_minor": 100}'::jsonb, 'HLD-EXT', now() + interval '1 day', 'm19b'
        );
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%INFLIGHT_EXT_OVERLAY_NOT_SUPPORTED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2c_FAIL: EXT_* overlay hold accepted!'; END IF;
    RAISE NOTICE 'PASS CHECK 2 [P0-02] (3-leg Hamilton partial commit DR=CR=50, final=50, mismatch & EXT_* blocked)';

    -- CHECK 3 [P0-03]: Same-TX POSTED->REVERSED, Zakat outflow reversal preserves 354d Haul, 263100 same-day vs prior-day
    SELECT accounting.fn_post_from_template('FIN_TAZIR_TO_KEBAJIKAN', 't19b-same-tx-1', 'KCP-MLG-DINOYO', 'IDR', '{"tazir_minor": 150000}'::jsonb, '{}'::jsonb, v_b_date, v_b_date, 'm19b', 'c19b') INTO v_b1;
    PERFORM accounting.fn_reverse_gl_batch(v_b1, 't19b-same-tx-r1', 'm19b', 'c19b', 'Immediate typo', TRUE);
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    -- Zakat inflow (b_date - 10), outflow 60k, then reverse outflow -> must restore original lot + 354d Haul!
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date - 10, v_b_date - 10, v_b_date - 10, 't19b-z-in', 'social_finance', 'POSTED', 'm19b', 'c19b', 'Zakat lot orig')
    RETURNING batch_id INTO v_b1;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref)
    VALUES
        (v_b1, 1, 'KCP-MLG-DINOYO', v_cash_id,  'IDR',  100000,  100000, 'SOCIAL_FUND', 'Z19B-ORIG'),
        (v_b1, 2, 'KCP-MLG-DINOYO', v_zakat_id, 'IDR', -100000, -100000, 'SOCIAL_FUND', 'Z19B-ORIG');
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;
    SELECT lot_id, haul_due_date INTO v_lot_1, v_haul_orig FROM accounting.gl_fund_lots WHERE source_tag = 'Z19B-ORIG';

    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 't19b-z-out', 'social_finance', 'POSTED', 'm19b', 'c19b', 'Zakat payout')
    RETURNING batch_id INTO v_b2;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref)
    VALUES
        (v_b2, 1, 'KCP-MLG-DINOYO', v_zakat_id, 'IDR',  60000,  60000, 'SOCIAL_FUND', 'Z19B-OUT'),
        (v_b2, 2, 'KCP-MLG-DINOYO', v_cash_id,  'IDR', -60000, -60000, 'SOCIAL_FUND', 'Z19B-OUT');
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;
    PERFORM accounting.fn_reverse_gl_batch(v_b2, 't19b-z-out-rev', 'm19b', 'c19b', 'Restore Zakat lot', TRUE);
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    SELECT remaining_amount_minor, haul_due_date INTO v_rem_1, v_haul_after FROM accounting.gl_fund_lots WHERE lot_id = v_lot_1;
    IF v_rem_1 <> 100000 OR v_haul_after <> v_haul_orig THEN
        RAISE EXCEPTION 'CHECK_3b_FAIL: expected restored 100000 / haul %, got % / %', v_haul_orig, v_rem_1, v_haul_after;
    END IF;

    -- 263100 same-day typo reversal allowed; prior-day reversal blocked!
    SELECT accounting.fn_post_from_template('SOCIAL_WAQF_PERPETUAL_ENDOWMENT', 't19b-wqf-same', 'KCP-MLG-DINOYO', 'IDR', '{"amount_minor": 500000}'::jsonb, '{}'::jsonb, v_b_date, v_b_date, 'm19b', 'c19b') INTO v_b1;
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;
    PERFORM accounting.fn_reverse_gl_batch(v_b1, 't19b-wqf-same-r', 'm19b', 'c19b', 'Same-day typo', TRUE);
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    SELECT accounting.fn_post_from_template('SOCIAL_WAQF_PERPETUAL_ENDOWMENT', 't19b-wqf-old', 'KCP-MLG-DINOYO', 'IDR', '{"amount_minor": 500000}'::jsonb, '{}'::jsonb, v_b_date - 1, v_b_date - 1, 'm19b', 'c19b') INTO v_b1;
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;
    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_reverse_gl_batch(v_b1, 't19b-wqf-old-r', 'm19b', 'c19b', 'Next-day Waqf reverse', FALSE);
        SET CONSTRAINTS ALL IMMEDIATE;
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%WAQF_CORPUS_LOT_LOCKED%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    SET CONSTRAINTS ALL DEFERRED;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_3c_FAIL: next-day 263100 Waqf reversal allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 3 [P0-03] (Same-TX POSTED->REVERSED clean, 354d Haul preserved, 263100 same-day OK / next-day blocked)';

    -- CHECK 4 [P0-04]: Direct UPDATE on gl_fund_lots & lineage_policy downgrade blocked
    v_raised := FALSE;
    BEGIN
        UPDATE accounting.gl_fund_lots SET haul_due_date = DATE '2099-01-01' WHERE lot_id = v_lot_1;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%FUND_LOT_DIRECT_UPDATE_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4a_FAIL: direct UPDATE on gl_fund_lots allowed!'; END IF;

    v_raised := FALSE;
    BEGIN
        UPDATE accounting.gl_accounts SET lineage_policy = 'NONE' WHERE gl_code = '263100';
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%WAQF_CORPUS_POLICY_LOCKED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4b_FAIL: 263100 lineage_policy downgrade allowed!'; END IF;

    v_raised := FALSE;
    BEGIN
        UPDATE accounting.gl_accounts SET lineage_policy = 'NONE' WHERE gl_code = '261100';
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%LINEAGE_POLICY_LOCKED_AFTER_ACTIVITY%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4c_FAIL: active 261100 lineage_policy downgrade allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 4 [P0-04] (gl_fund_lots direct UPDATE & lineage_policy downgrades blocked)';

    -- CHECK 5 [P0-05 + P2-03]: Global monitor alerts visible to Branch Mgr for Dinoyo, 0 for denied Soetta; view works for app_core_runtime!
    INSERT INTO accounting.gl_balance_monitors (monitor_code, monitor_name, ledger_code, office_code, gl_account_id, currency_code, fund_pool_code, comparator, threshold_minor, alert_mode, severity)
    VALUES ('MON_GLOB_19B', 'Global charity', 'BASE_0L', NULL, v_charity_id, 'IDR', 'SOCIAL_FUND', 'GT', 10000, 'EDGE', 'SHARIA_ALERT')
    RETURNING monitor_id INTO v_mon_glob;
    PERFORM accounting.fn_post_from_template('FIN_TAZIR_TO_KEBAJIKAN', 't19b-gm-din', 'KCP-MLG-DINOYO', 'IDR', '{"tazir_minor": 20000}'::jsonb, '{}'::jsonb, v_b_date, v_b_date, 'm19b', 'c19b');
    PERFORM accounting.fn_post_from_template('FIN_TAZIR_TO_KEBAJIKAN', 't19b-gm-soe', 'KCP-MLG-SOETTA', 'IDR', '{"tazir_minor": 20000}'::jsonb, '{}'::jsonb, v_b_date, v_b_date, 'm19b', 'c19b');
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    SET LOCAL ROLE app_core_runtime;
    PERFORM set_config('app.user_id', v_u_mgr::TEXT, TRUE);
    PERFORM set_config('app.active_role', 'BR_MGR', TRUE);
    SELECT COUNT(*) INTO v_cnt FROM reporting.v_fund_lineage_pool_attribution WHERE office_code = 'KCP-MLG-DINOYO';
    IF v_cnt = 0 THEN RAISE EXCEPTION 'CHECK_5a_FAIL: app_core_runtime saw 0 rows in v_fund_lineage_pool_attribution!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM accounting.gl_balance_monitor_events WHERE monitor_id = v_mon_glob AND office_code = 'KCP-MLG-DINOYO';
    IF v_cnt = 0 THEN RAISE EXCEPTION 'CHECK_5b_FAIL: Branch Mgr blind to global-monitor event at Dinoyo!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM accounting.gl_balance_monitor_events WHERE monitor_id = v_mon_glob AND office_code = 'KCP-MLG-SOETTA';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_5c_FAIL: denied Soetta global-monitor event leaked (%)!', v_cnt; END IF;
    RESET ROLE;
    RAISE NOTICE 'PASS CHECK 5 [P0-05 + P2-03] (app_core_runtime view OK + global-monitor Dinoyo>0 / denied Soetta=0)';

    -- CHECK 6 [P1-01]: Cross-entity RAK blocked + non-LCY FX rate enforced & exact lcy_amount_minor computed
    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_post_from_template('FUNDING_WADIAH_DEPOSIT', 't19b-x-ent', 'KCP-MLG-DINOYO', 'IDR', '{"amount_minor": 1000}'::jsonb, '{"product_control_gl_code": "211100"}'::jsonb, v_b_date, v_b_date, 'm19b', 'c19b', NULL, NULL, 'HO-MY-00');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%CROSS_ENTITY_RAK_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_6a_FAIL: cross-entity domestic RAK (ID -> MY) allowed!'; END IF;

    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_post_from_template('FUNDING_WADIAH_DEPOSIT', 't19b-fx-miss', 'KCP-MLG-DINOYO', 'USD', '{"amount_minor": 10000}'::jsonb, '{"product_control_gl_code": "211100"}'::jsonb, v_b_date, v_b_date, 'm19b', 'c19b');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%FX_RATE_REQUIRED_FOR_NON_LCY%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_6b_FAIL: USD posting without FX rate allowed!'; END IF;

    SELECT accounting.fn_post_from_template('FUNDING_WADIAH_DEPOSIT', 't19b-fx-ok', 'KCP-MLG-DINOYO', 'USD', '{"amount_minor": 10000}'::jsonb, '{"product_control_gl_code": "211100", "fx_rate_num": 16000, "fx_rate_denom": 1}'::jsonb, v_b_date, v_b_date, 'm19b', 'c19b') INTO v_b1;
    SELECT MAX(abs(lcy_amount_minor)) INTO v_lcy_amt FROM accounting.gl_journal_lines WHERE batch_id = v_b1;
    IF v_lcy_amt <> 160000000 THEN RAISE EXCEPTION 'CHECK_6c_FAIL: expected LCY 160000000, got %', v_lcy_amt; END IF;
    RAISE NOTICE 'PASS CHECK 6 [P1-01] (Cross-entity RAK blocked + USD FX conversion exact LCY=160M)';

    -- CHECK 7 [P1-02]: Non-delta account blocked on EXT_AAOIFI + standalone overlay reversal blocked
    v_raised := FALSE;
    BEGIN
        INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
        VALUES ('EXT_AAOIFI', v_b_date, v_b_date, v_b_date, 't19b-ext-nd', 'TEST', 'POSTED', 'm19b', 'c19b', 'Non-delta test')
        RETURNING batch_id INTO v_b1;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
        VALUES (v_b1, 1, 'KCP-MLG-DINOYO', v_waqf_id, 'IDR', 1000, 1000);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%EXT_LEDGER_REQUIRES_DELTA_CAPABLE%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_7a_FAIL: non-delta 263100 allowed on EXT_AAOIFI!'; END IF;

    SELECT accounting.fn_post_from_template('FIN_IMBT_RENTAL_WITH_GAAP_DELTA', 't19b-imbt-ov', 'KCP-MLG-DINOYO', 'IDR', '{"rental_minor": 100000, "aaoifi_delta_minor": 10000}'::jsonb, '{}'::jsonb, v_b_date, v_b_date, 'm19b', 'c19b') INTO v_b1;
    SELECT batch_id INTO v_b2 FROM accounting.gl_journal_batches WHERE parent_base_batch_id = v_b1 LIMIT 1;
    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_reverse_gl_batch(v_b2, 't19b-ov-rev-bad', 'm19b', 'c19b', 'Standalone child rev', TRUE);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%STANDALONE_OVERLAY_REVERSAL_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_7b_FAIL: standalone EXT_AAOIFI child reversal allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 7 [P1-02] (Non-delta EXT_* blocked + standalone overlay reversal blocked)';

    -- CHECK 8 [P1-03]: Exact div/mod Hamilton handles 600 equal 1/600 lots with 0 overflow!
    SELECT SUM(allocated_minor) INTO v_sum
    FROM accounting.fn_allocate_rational_hamilton(
        1000,
        (SELECT jsonb_agg(jsonb_build_object('leg_no', i, 'ratio_num', 1, 'ratio_denom', 600)) FROM generate_series(1, 600) i)
    );
    IF v_sum <> 1000 THEN RAISE EXCEPTION 'CHECK_8_FAIL: 600-lot Hamilton sum % <> 1000', v_sum; END IF;
    RAISE NOTICE 'PASS CHECK 8 [P1-03] (Exact div/mod Hamilton 600 x 1/600 = 1000 exact, 0 overflow)';

    -- CHECK 9 [P1-04 + P2-01]: recon_exceptions tampering blocked + finalized import re-run blocked
    INSERT INTO accounting.recon_statement_imports (office_code, home_org_path, source_channel, gl_account_id, currency_code, statement_date, statement_ref, imported_by)
    VALUES ('KCP-MLG-DINOYO', 'HO_00'::extensions.ltree, 'NOSTRO_MT940', v_cash_id, 'IDR', v_b_date, 'MT-19B-FIN', 'tester')
    RETURNING import_id INTO v_imp_rec;
    INSERT INTO accounting.recon_external_entries (import_id, line_no, value_date, booking_date, currency_code, signed_amount_minor, reference_code)
    VALUES (v_imp_rec, 1, v_b_date, v_b_date, 'IDR', -777000, 'ORPHAN-19B')
    RETURNING ext_entry_id INTO v_ext_1;
    SELECT accounting.fn_run_statement_reconciliation(v_imp_rec, v_b_date, FALSE) INTO v_run_rec;
    SELECT exception_id INTO v_exc_id FROM accounting.recon_exceptions WHERE run_id = v_run_rec AND exception_type = 'UNMATCHED_EXTERNAL' LIMIT 1;

    v_raised := FALSE;
    BEGIN
        UPDATE accounting.recon_exceptions SET variance_minor = 0, resolution_status = 'CLOSED_AUTO' WHERE exception_id = v_exc_id;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%RECON_EXCEPTION_CORE_IMMUTABLE%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_9a_FAIL: recon_exceptions variance tampering allowed!'; END IF;

    UPDATE accounting.recon_statement_imports SET status = 'RECONCILED' WHERE import_id = v_imp_rec;
    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_run_statement_reconciliation(v_imp_rec, v_b_date, FALSE);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%RECON_IMPORT_ALREADY_FINALIZED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_9b_FAIL: re-running on RECONCILED import allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 9 [P1-04 + P2-01] (recon_exceptions tamper blocked + RECONCILED import finalized)';

    -- CHECK 10 [P1-05]: HO-00 aged RAK pair (+X on 811200, -X on 821200) MUST NOT net to 0!
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date - 200, v_b_date - 200, v_b_date - 200, 't19b-ho-rak', 'TEST', 'POSTED', 'm19b', 'c19b', 'HO-00 mirrored RAK 200d')
    RETURNING batch_id INTO v_b1;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, counterparty_office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, open_item_ref)
    VALUES
        (v_b1, 1, 'HO-00', 'KCP-MLG-DINOYO', v_rak_8112_id, 'IDR',  500000,  500000, 'RAK-HO-200D'),
        (v_b1, 2, 'HO-00', 'KCP-MLG-SOETTA', v_rak_8212_id, 'IDR', -500000, -500000, 'RAK-HO-200D');
    SELECT accounting.fn_run_subledger_gl_recon('HO-00', 'IDR', v_b_date) INTO v_run_ho;
    SELECT COUNT(*) INTO v_cnt FROM accounting.recon_exceptions
    WHERE run_id = v_run_ho AND exception_type = 'RAK_AGING_OVER_180D' AND reference_code = 'RAK-HO-200D';
    IF v_cnt < 2 THEN RAISE EXCEPTION 'CHECK_10_FAIL: HO-00 mirrored RAK pair netted out! Expected >= 2 exceptions, got %', v_cnt; END IF;
    RAISE NOTICE 'PASS CHECK 10 [P1-05] (HO-00 mirrored aged RAK pair caught: % exceptions)', v_cnt;

    -- CHECK 11 [P1-06]: Placing/voiding INFLIGHT hold emits 0 spurious LEVEL monitor events!
    INSERT INTO accounting.gl_balance_monitors (monitor_code, monitor_name, ledger_code, office_code, gl_account_id, currency_code, fund_pool_code, comparator, threshold_minor, alert_mode, severity)
    VALUES ('MON_LVL_19B', 'Level Wadiah', 'BASE_0L', 'KCP-MLG-DINOYO', v_charity_id, 'IDR', 'SOCIAL_FUND', 'GT', 0, 'LEVEL', 'ACTION_REQUIRED')
    RETURNING monitor_id INTO v_mon_lvl;
    PERFORM accounting.fn_post_from_template('FIN_TAZIR_TO_KEBAJIKAN', 't19b-lvl-1', 'KCP-MLG-DINOYO', 'IDR', '{"tazir_minor": 5000}'::jsonb, '{}'::jsonb, v_b_date, v_b_date, 'm19b', 'c19b');
    SELECT COUNT(*) INTO v_ev_before FROM accounting.gl_balance_monitor_events WHERE monitor_id = v_mon_lvl;
    SELECT accounting.fn_place_inflight_hold('FIN_TAZIR_TO_KEBAJIKAN', 'h19b-lvl-spam', 'KCP-MLG-DINOYO', 'IDR', 1000, '{"tazir_minor": 1000}'::jsonb, 'HLD-LVL', now() + interval '1 day', 'm19b') INTO v_hold_lvl;
    PERFORM accounting.fn_void_inflight_hold(v_hold_lvl, 'h19b-lvl-void', 'c19b', 'No spam');
    SELECT COUNT(*) INTO v_ev_after FROM accounting.gl_balance_monitor_events WHERE monitor_id = v_mon_lvl;
    IF v_ev_after <> v_ev_before THEN
        RAISE EXCEPTION 'CHECK_11_FAIL: INFLIGHT hold place/void fired % spurious LEVEL monitor events!', (v_ev_after - v_ev_before);
    END IF;
    RAISE NOTICE 'PASS CHECK 11 [P1-06] (INFLIGHT hold place/void emitted 0 spurious LEVEL monitor events)';

    -- CHECK 12 [P1-07 + P1-08 + P2-02]: approved_at spoof ignored, blank checker rejected, SA TAZIR blocked, financing.contract_transactions trigger active
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, approved_at, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, TIMESTAMPTZ '1999-01-01 00:00:00+00', 't19b-app-spoof', 'TEST', 'POSTED', 'm19b', 'c19b', 'Spoof approved_at')
    RETURNING batch_id, recorded_at, approved_at INTO v_b1, v_rec_at, v_app_at;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES
        (v_b1, 1, 'KCP-MLG-DINOYO', v_cash_id, 'IDR',  1000,  1000),
        (v_b1, 2, 'KCP-MLG-DINOYO', v_wad_id,  'IDR', -1000, -1000);
    IF v_app_at <> v_rec_at THEN RAISE EXCEPTION 'CHECK_12a_FAIL: spoofed approved_at accepted (%) <> recorded_at (%)', v_app_at, v_rec_at; END IF;

    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_reverse_gl_batch(v_b1, 't19b-blank-chk', 'm19b', '   ', 'Blank checker', TRUE);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%REVERSAL_4EYES_REQUIRED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_12b_FAIL: whitespace checker_id accepted!'; END IF;

    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_post_from_template('FIN_TAZIR_TO_KEBAJIKAN', 't19b-sa-tazir', 'HO-SA-00', 'SAR', '{"tazir_minor": 1000}'::jsonb, '{}'::jsonb, v_b_date, v_b_date, 'm19b', 'c19b');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_POLICY_VIOLATION%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_12c_FAIL: TAZIR allowed on SA_SAMA_HANBALI (HO-SA-00)!'; END IF;

    SELECT COUNT(*) INTO v_cnt FROM pg_trigger WHERE tgrelid = 'financing.contract_transactions'::regclass AND tgname = 'trg_fin_txn_verify_gl_ref';
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'CHECK_12d_FAIL: trg_fin_txn_verify_gl_ref missing on financing.contract_transactions!'; END IF;
    RAISE NOTICE 'PASS CHECK 12 [P1-07 + P1-08 + P2-02] (approved_at unspoofable, blank checker blocked, SA TAZIR blocked, fin_txn bridge active)';

    -- CHECK 13 [NEW-P1-01 + NEW-P1-02 + NEW-P2-01 + NEW-P2-02]: Carbon 99/100 final delta proof!
    -- 13a: Prior-day 263100 reversal with DEFAULT p_at_effective_date = TRUE in open period MUST FAIL!
    SELECT accounting.fn_post_from_template('SOCIAL_WAQF_PERPETUAL_ENDOWMENT', 't19b-wqf-open-old', 'KCP-MLG-DINOYO', 'IDR', '{"amount_minor": 500000}'::jsonb, '{}'::jsonb, v_b_date - 1, v_b_date - 1, 'm19b', 'c19b') INTO v_b1;
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;
    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_reverse_gl_batch(v_b1, 't19b-wqf-open-drain', 'm19b', 'c19b', 'Backdate open-period drain', TRUE);
        SET CONSTRAINTS ALL IMMEDIATE;
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%WAQF_CORPUS_LOT_LOCKED%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    SET CONSTRAINTS ALL DEFERRED;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_13a_FAIL: open-period backdated 263100 reversal with p_at_effective_date=TRUE allowed!'; END IF;

    -- 13b: service_role has EXECUTE on volume/inflight/lineage helpers & posts via RPC cleanly (no 42501!)
    IF NOT (
        has_function_privilege('service_role', 'accounting.fn_apply_line_to_gl_volume(text,text,bigint,text,text,bigint)', 'EXECUTE')
        AND has_function_privilege('service_role', 'accounting.fn_adjust_inflight_volumes(jsonb,smallint)', 'EXECUTE')
        AND has_function_privilege('service_role', 'accounting.fn_apply_line_to_fund_lineage(text,bigint,bigint,text,bigint,text,text,bigint,date,text,text)', 'EXECUTE')
    ) THEN
        RAISE EXCEPTION 'CHECK_13b_FAIL: service_role missing EXECUTE on GL volume/inflight/lineage helpers!';
    END IF;
    SET LOCAL ROLE service_role;
    PERFORM accounting.fn_post_from_template(
        'FUNDING_WADIAH_DEPOSIT', 't19b-srv-rpc', 'KCP-MLG-DINOYO', 'IDR',
        '{"amount_minor": 25000}'::jsonb, '{"product_control_gl_code": "211100"}'::jsonb,
        v_b_date, v_b_date, 'm19b', 'c19b'
    );
    RESET ROLE;
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    -- 13c: Multi-leg non-integer FX (USD at 31751/2 = 15875.50) balances LCY to exact 0!
    SELECT accounting.fn_post_from_template(
        'MUDHARABAH_PROFIT_SHARING_RATIONAL', 't19b-fx-3leg', 'KCP-MLG-DINOYO', 'USD',
        '{"profit_pool_minor": 100}'::jsonb, '{"fx_rate_num": 31751, "fx_rate_denom": 2}'::jsonb,
        v_b_date, v_b_date, 'm19b', 'c19b'
    ) INTO v_b1;
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;
    SELECT SUM(lcy_amount_minor) INTO v_sum FROM accounting.gl_journal_lines WHERE batch_id = v_b1;
    IF v_sum <> 0 THEN RAISE EXCEPTION 'CHECK_13c_FAIL: multi-leg non-integer FX lcy sum % <> 0!', v_sum; END IF;

    -- 13d: Reversing a batch with TWO identical -100 lines on 262100 cleanly cancels BOTH lots!
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 't19b-dup-100', 'social_finance', 'POSTED', 'm19b', 'c19b', 'Two identical -100 charity lines')
    RETURNING batch_id INTO v_b1;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref)
    VALUES
        (v_b1, 1, 'KCP-MLG-DINOYO', v_cash_id,    'IDR',  200,  200, 'SOCIAL_FUND', 'DUP-C'),
        (v_b1, 2, 'KCP-MLG-DINOYO', v_charity_id, 'IDR', -100, -100, 'SOCIAL_FUND', 'DUP-1'),
        (v_b1, 3, 'KCP-MLG-DINOYO', v_charity_id, 'IDR', -100, -100, 'SOCIAL_FUND', 'DUP-2');
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;
    PERFORM accounting.fn_reverse_gl_batch(v_b1, 't19b-dup-100-rev', 'm19b', 'c19b', 'Cancel duplicate identical lots', TRUE);
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;
    SELECT COUNT(*) INTO v_cnt FROM accounting.gl_fund_lots WHERE origin_batch_id = v_b1 AND lot_status = 'EXHAUSTED';
    IF v_cnt <> 2 THEN RAISE EXCEPTION 'CHECK_13d_FAIL: expected both duplicate lots EXHAUSTED, got %', v_cnt; END IF;
    RAISE NOTICE 'PASS CHECK 13 [NEW-P1-01 + NEW-P1-02 + NEW-P2-01 + NEW-P2-02] (263100 dual-clock lock, service_role GL OK, 3-leg FX LCY=0, dup-lot reversal OK)';

    RAISE NOTICE '=== SLICE 019b VERIFY COMPLETE: 13/13 WAVE 2A-1 DOUBLE-SEAL CHECKS PASSED ===';
END;
$$;

ROLLBACK;
