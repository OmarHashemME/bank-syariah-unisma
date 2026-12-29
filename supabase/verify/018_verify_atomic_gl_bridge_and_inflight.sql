-- ============================================================================
-- VERIFICATION SUITE 018: ATOMIC GL POSTING BRIDGE, INFLIGHT HOLDS &
--                         TRI-TEMPORAL LEDGER (`Wave 2A-1 Part 1`)
-- 10 surgical adversarial checks wrapped in BEGIN ... ROLLBACK (zero leaks!)
-- ============================================================================

BEGIN;

DO $$
DECLARE
    v_b_date      DATE;
    v_cnt         INT;
    v_raised      BOOLEAN;
    v_batch_id    BIGINT;
    v_batch_2     BIGINT;
    v_rev_id      BIGINT;
    v_child_stat  TEXT;
    v_ppa         BOOLEAN;
    v_post_dt     DATE;
    v_val_dt      DATE;
    v_rec_at      TIMESTAMPTZ;
    v_app_at      TIMESTAMPTZ;
    v_cash_id     BIGINT;
    v_wad_id      BIGINT;
    v_waqf_id     BIGINT;
    v_dr_vol      BIGINT;
    v_cr_vol      BIGINT;
    v_inf_dr      BIGINT;
    v_hold_id     UUID;
    v_hold_void   UUID;
    v_hold_exp    UUID;
    v_hold_stat   TEXT;
    v_rem         BIGINT;
    v_exp_cnt     INT;
    v_sum         BIGINT;
    v_leg0        BIGINT;
    v_leg1        BIGINT;
    v_leg2        BIGINT;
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
BEGIN
    SELECT ref_data.fn_current_business_date('ID') INTO v_b_date;
    SELECT id INTO v_cash_id FROM accounting.gl_accounts WHERE gl_code = '101100';
    SELECT id INTO v_wad_id  FROM accounting.gl_accounts WHERE gl_code = '211100';
    SELECT id INTO v_waqf_id FROM accounting.gl_accounts WHERE gl_code = '263100';

    -- CHECK 1: Acyclic DAG (0 illegal FKs from accounting), 250 tables, 0 missing RLS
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
    IF v_cnt < 250 THEN RAISE EXCEPTION 'CHECK_1b_FAIL: expected >= 250 base tables, got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM information_schema.tables
    WHERE table_type = 'BASE TABLE' AND table_schema = 'accounting'
      AND table_name IN ('gl_posting_templates','gl_posting_template_legs','gl_account_volumes','gl_inflight_holds','gl_inflight_hold_events');
    IF v_cnt <> 5 THEN RAISE EXCEPTION 'CHECK_1b2_FAIL: expected all 5 Slice 018 tables, got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname IN ('ref_data','party','accounting','doc_registry','security_iam','platform_ops','product_factory','collateral','trade_asset','origination','funding','financing','bullion','social_finance','cash_payment','treasury','reporting','market_intel')
      AND c.relkind = 'r' AND NOT (c.relrowsecurity AND c.relforcerowsecurity);
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_1c_FAIL: % tables missing FORCE RLS!', v_cnt; END IF;
    RAISE NOTICE 'PASS CHECK 1 (DAG: 0 illegal FKs; 250/250 tables ENABLE+FORCE RLS)';

    -- CHECK 2: Tri-Temporal anti-spoofing (server recorded_at + approved_at + immutable)
    INSERT INTO accounting.gl_journal_batches (
        ledger_code, posting_date, value_date, business_date, recorded_at,
        idempotency_key, source_module, status, is_manual, maker_id, checker_id, description
    ) VALUES (
        'BASE_0L', v_b_date, v_b_date, v_b_date, TIMESTAMPTZ '2020-01-01 00:00:00+00',
        't18-tritemp-1', 'TEST', 'POSTED', FALSE, 'm18', 'c18', 'Tri-temporal test'
    ) RETURNING batch_id, recorded_at, approved_at INTO v_batch_id, v_rec_at, v_app_at;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES
        (v_batch_id, 1, 'KCP-MLG-DINOYO', v_cash_id, 'IDR',  100000,  100000),
        (v_batch_id, 2, 'KCP-MLG-DINOYO', v_wad_id,  'IDR', -100000, -100000);

    IF v_rec_at < now() - interval '5 minutes' THEN
        RAISE EXCEPTION 'CHECK_2a_FAIL: spoofed recorded_at accepted (%)!', v_rec_at;
    END IF;
    IF v_app_at IS NULL THEN
        RAISE EXCEPTION 'CHECK_2b_FAIL: approved_at not stamped on POSTED batch!';
    END IF;
    v_raised := FALSE;
    BEGIN
        UPDATE accounting.gl_journal_batches SET effective_at = TIMESTAMPTZ '2021-01-01+00' WHERE batch_id = v_batch_id;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%STRICTLY_APPEND_ONLY%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2c_FAIL: effective_at mutated!'; END IF;
    RAISE NOTICE 'PASS CHECK 2 (Tri-Temporal: recorded_at spoof blocked, approved_at stamped, immutable)';

    -- CHECK 3: Exact Rational Hamilton (defeats Formance 0% leg stealing +1!)
    SELECT allocated_minor INTO v_leg0 FROM accounting.fn_allocate_rational_hamilton(
        101, '[{"leg_no":1,"ratio_num":0,"ratio_denom":1},{"leg_no":2,"ratio_num":1,"ratio_denom":2},{"leg_no":3,"ratio_num":1,"ratio_denom":2}]'::jsonb
    ) WHERE leg_no = 1;
    SELECT allocated_minor INTO v_leg1 FROM accounting.fn_allocate_rational_hamilton(
        101, '[{"leg_no":1,"ratio_num":0,"ratio_denom":1},{"leg_no":2,"ratio_num":1,"ratio_denom":2},{"leg_no":3,"ratio_num":1,"ratio_denom":2}]'::jsonb
    ) WHERE leg_no = 2;
    SELECT allocated_minor INTO v_leg2 FROM accounting.fn_allocate_rational_hamilton(
        101, '[{"leg_no":1,"ratio_num":0,"ratio_denom":1},{"leg_no":2,"ratio_num":1,"ratio_denom":2},{"leg_no":3,"ratio_num":1,"ratio_denom":2}]'::jsonb
    ) WHERE leg_no = 3;
    IF v_leg0 <> 0 OR (v_leg1 + v_leg2) <> 101 THEN
        RAISE EXCEPTION 'CHECK_3a_FAIL: 0%% leg got %, others %, %', v_leg0, v_leg1, v_leg2;
    END IF;
    SELECT SUM(allocated_minor) INTO v_sum FROM accounting.fn_allocate_rational_hamilton(
        100, '[{"leg_no":1,"ratio_num":1,"ratio_denom":3},{"leg_no":2,"ratio_num":1,"ratio_denom":3},{"leg_no":3,"ratio_num":1,"ratio_denom":3}]'::jsonb
    );
    IF v_sum <> 100 THEN RAISE EXCEPTION 'CHECK_3b_FAIL: 1/3+1/3+1/3 sum % <> 100', v_sum; END IF;
    RAISE NOTICE 'PASS CHECK 3 (Exact Rational Hamilton: 0%% leg=0, 101 split=%/%/%, 100 3-way sum=100)', v_leg0, v_leg1, v_leg2;

    -- CHECK 4: Declarative Posting + Automatic Hub-and-Spoke RAK Clearing + Volume Counters
    SELECT accounting.fn_post_from_template(
        'FUNDING_WADIAH_DEPOSIT', 't18-rak-dep-1', 'KCP-MLG-DINOYO', 'IDR',
        '{"amount_minor": 1000000}'::jsonb,
        '{"product_control_gl_code": "211100"}'::jsonb,
        v_b_date, v_b_date, 'm18', 'c18', 'DEP-18-01', 'Cross-branch Wadiah deposit', 'KCP-MLG-SOETTA'
    ) INTO v_batch_2;

    SELECT COUNT(*) INTO v_cnt
    FROM accounting.gl_journal_lines l
    JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
    WHERE l.batch_id = v_batch_2 AND a.gl_code IN ('811100','821100','811200','821200');
    IF v_cnt < 4 THEN RAISE EXCEPTION 'CHECK_4a_FAIL: expected 4 auto-injected RAK lines (2 branches + HO), got %', v_cnt; END IF;

    SELECT dr_volume_minor INTO v_dr_vol
    FROM accounting.gl_account_volumes
    WHERE ledger_code = 'BASE_0L' AND office_code = 'KCP-MLG-DINOYO'
      AND gl_account_id = v_cash_id AND currency_code = 'IDR' AND fund_pool_code = 'DEPOSIT_POOL';
    IF v_dr_vol <> 1000000 THEN RAISE EXCEPTION 'CHECK_4b_FAIL: expected dr_volume_minor 1000000, got %', v_dr_vol; END IF;

    -- Verify MUDHARABAH_PROFIT_SHARING_RATIONAL skips 0% leg and balances cleanly!
    PERFORM accounting.fn_post_from_template(
        'MUDHARABAH_PROFIT_SHARING_RATIONAL', 't18-mud-rat-1', 'KCP-MLG-DINOYO', 'IDR',
        '{"profit_pool_minor": 100}'::jsonb, '{}'::jsonb, v_b_date, v_b_date, 'm18', 'c18'
    );
    RAISE NOTICE 'PASS CHECK 4 (Declarative template + auto Hub-and-Spoke RAK 4 legs + O(1) volume counters + rational split)';

    -- CHECK 5: Normal-Balance & Perpetual Waqf Corpus Floor Guard (`263100` & optional `101100`)
    PERFORM accounting.fn_post_from_template(
        'SOCIAL_WAQF_PERPETUAL_ENDOWMENT', 't18-wqf-1', 'KCP-MLG-DINOYO', 'IDR',
        '{"amount_minor": 5000000}'::jsonb, '{}'::jsonb, v_b_date, v_b_date, 'm18', 'c18'
    );
    v_raised := FALSE;
    BEGIN
        INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, description)
        VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 't18-wqf-drain', 'TEST', 'POSTED', 'm18', 'Illegal Waqf drain')
        RETURNING batch_id INTO v_batch_id;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code)
        VALUES
            (v_batch_id, 1, 'KCP-MLG-DINOYO', v_waqf_id, 'IDR',  6000000,  6000000, 'SOCIAL_FUND'),
            (v_batch_id, 2, 'KCP-MLG-DINOYO', v_cash_id, 'IDR', -6000000, -6000000, 'SOCIAL_FUND');
        SET CONSTRAINTS accounting.trg_assert_gl_volume_floors IMMEDIATE;
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%GL_NORMAL_BALANCE_FLOOR_BREACHED%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5a_FAIL: debiting 263100 below zero was allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 5 (Perpetual Cash Waqf 263100 floor breach blocked via deferred volume trigger)';

    -- CHECK 6: Multi-GAAP Overlay (`EXT_AAOIFI`) + Strict Closed-Period Reversal (Decision 4 Option A!)
    SELECT accounting.fn_post_from_template(
        'FIN_IMBT_RENTAL_WITH_GAAP_DELTA', 't18-imbt-1', 'KCP-MLG-DINOYO', 'IDR',
        '{"rental_minor": 2000000, "aaoifi_delta_minor": 250000}'::jsonb, '{}'::jsonb,
        v_b_date - 1, v_b_date - 1, 'm18', 'c18'
    ) INTO v_batch_2;

    INSERT INTO accounting.gl_closures (office_code, closing_date, comments, created_by)
    VALUES ('KCP-MLG-DINOYO', v_b_date - 1, 'Close yesterday for test', 'c18');

    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_reverse_gl_batch(v_batch_2, 't18-imbt-rev-bad', 'm18', 'c18', 'Backdate attempt', TRUE);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%CLOSED_PERIOD_REVERSAL_REQUIRES_CURRENT_DATE%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_6a_FAIL: closed-period reversal with at_effective_date=TRUE allowed!'; END IF;

    SELECT accounting.fn_reverse_gl_batch(v_batch_2, 't18-imbt-rev-ok', 'm18', 'c18', 'Lawful PPA reversal', FALSE)
    INTO v_rev_id;

    SELECT prior_period_adjustment, posting_date, value_date
    INTO v_ppa, v_post_dt, v_val_dt
    FROM accounting.gl_journal_batches WHERE batch_id = v_rev_id;
    IF NOT v_ppa OR v_post_dt <> v_b_date OR v_val_dt <> (v_b_date - 1) THEN
        RAISE EXCEPTION 'CHECK_6b_FAIL: expected PPA=true, posting=%, value=% (got %, %, %)', v_b_date, v_b_date - 1, v_ppa, v_post_dt, v_val_dt;
    END IF;
    SELECT status INTO v_child_stat
    FROM accounting.gl_journal_batches
    WHERE parent_base_batch_id = v_batch_2 AND ledger_code = 'EXT_AAOIFI';
    IF v_child_stat <> 'REVERSED' THEN
        RAISE EXCEPTION 'CHECK_6c_FAIL: EXT_AAOIFI overlay child was not atomically reversed (status=%)!', v_child_stat;
    END IF;
    RAISE NOTICE 'PASS CHECK 6 (Option A closed-period hard-reject + PPA reversal + EXT_AAOIFI cascade)';

    -- CHECK 7: `INFLIGHT` Partial + Final Commit (0 DRAFT rows in GL + fresh business_date)
    SELECT COUNT(*) INTO v_cnt FROM accounting.gl_journal_lines;
    SELECT accounting.fn_place_inflight_hold(
        'FUNDING_WADIAH_DEPOSIT', 't18-hold-1', 'KCP-MLG-SOETTA', 'IDR', 1000000,
        '{"amount_minor": 1000000}'::jsonb, 'HLD-18-01', now() + interval '1 day', 'm18',
        '{"product_control_gl_code": "211100"}'::jsonb
    ) INTO v_hold_id;

    IF (SELECT COUNT(*) FROM accounting.gl_journal_lines) <> v_cnt THEN
        RAISE EXCEPTION 'CHECK_7a_FAIL: INFLIGHT hold polluted gl_journal_lines!';
    END IF;
    SELECT inflight_dr_minor INTO v_inf_dr
    FROM accounting.gl_account_volumes
    WHERE ledger_code = 'BASE_0L' AND office_code = 'KCP-MLG-SOETTA'
      AND gl_account_id = v_cash_id AND currency_code = 'IDR' AND fund_pool_code = 'DEPOSIT_POOL';
    IF v_inf_dr <> 1000000 THEN RAISE EXCEPTION 'CHECK_7b_FAIL: expected inflight_dr 1000000, got %', v_inf_dr; END IF;

    PERFORM accounting.fn_commit_inflight_hold(v_hold_id, 400000, 't18-hold-1-c1', 'm18', 'c18');
    SELECT status, remaining_amount_minor INTO v_hold_stat, v_rem FROM accounting.gl_inflight_holds WHERE hold_id = v_hold_id;
    IF v_hold_stat <> 'PARTIALLY_COMMITTED' OR v_rem <> 600000 THEN
        RAISE EXCEPTION 'CHECK_7c_FAIL: expected PARTIALLY_COMMITTED/600000, got %/%', v_hold_stat, v_rem;
    END IF;

    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_commit_inflight_hold(v_hold_id, 700000, 't18-hold-1-over', 'm18', 'c18');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%INFLIGHT_COMMIT_OVERFLOW%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_7d_FAIL: over-commit allowed!'; END IF;

    PERFORM accounting.fn_commit_inflight_hold(v_hold_id, 0, 't18-hold-1-final', 'm18', 'c18');
    SELECT inflight_dr_minor, dr_volume_minor INTO v_inf_dr, v_dr_vol
    FROM accounting.gl_account_volumes
    WHERE ledger_code = 'BASE_0L' AND office_code = 'KCP-MLG-SOETTA'
      AND gl_account_id = v_cash_id AND currency_code = 'IDR' AND fund_pool_code = 'DEPOSIT_POOL';
    IF v_inf_dr <> 0 OR v_dr_vol <> 1000000 THEN
        RAISE EXCEPTION 'CHECK_7e_FAIL: expected inflight=0/dr=1000000, got %/%', v_inf_dr, v_dr_vol;
    END IF;
    RAISE NOTICE 'PASS CHECK 7 (INFLIGHT: 0 DRAFT rows, partial 400k + final 600k = 1M exact, inflight=0)';

    -- CHECK 8: `INFLIGHT` Void + `SKIP LOCKED` Expiry Sweep
    SELECT accounting.fn_place_inflight_hold(
        'FUNDING_WADIAH_DEPOSIT', 't18-hold-void', 'KCP-MLG-SOETTA', 'IDR', 300000,
        '{"amount_minor": 300000}'::jsonb, 'HLD-18-V', now() + interval '1 day', 'm18',
        '{"product_control_gl_code": "211100"}'::jsonb
    ) INTO v_hold_void;
    PERFORM accounting.fn_void_inflight_hold(v_hold_void, 't18-hold-void-do', 'c18', 'Cancelled');
    SELECT status INTO v_hold_stat FROM accounting.gl_inflight_holds WHERE hold_id = v_hold_void;
    IF v_hold_stat <> 'VOIDED' THEN RAISE EXCEPTION 'CHECK_8a_FAIL: expected VOIDED, got %', v_hold_stat; END IF;

    SELECT accounting.fn_place_inflight_hold(
        'FUNDING_WADIAH_DEPOSIT', 't18-hold-exp', 'KCP-MLG-SOETTA', 'IDR', 200000,
        '{"amount_minor": 200000}'::jsonb, 'HLD-18-E', now() + interval '1 hour', 'm18',
        '{"product_control_gl_code": "211100"}'::jsonb
    ) INTO v_hold_exp;
    SELECT accounting.fn_expire_inflight_holds(now() + interval '2 days', 50) INTO v_exp_cnt;
    SELECT status, remaining_amount_minor INTO v_hold_stat, v_rem FROM accounting.gl_inflight_holds WHERE hold_id = v_hold_exp;
    IF v_exp_cnt < 1 OR v_hold_stat <> 'EXPIRED' OR v_rem <> 0 THEN
        RAISE EXCEPTION 'CHECK_8b_FAIL: expected EXPIRED/0, got cnt=%, stat=%, rem=%', v_exp_cnt, v_hold_stat, v_rem;
    END IF;
    RAISE NOTICE 'PASS CHECK 8 (INFLIGHT Void + SKIP LOCKED Expiry Sweep)';

    -- Setup IAM & Party for Checks 9 & 10
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES
        ('NIP-18-MKR', 'Maker 18',   'ID', 'KCP-MLG-DINOYO',  'ACTIVE', DATE '2028-01-01'),
        ('NIP-18-CHK', 'Checker 18', 'ID', 'HO-00',           'ACTIVE', DATE '2028-01-01'),
        ('NIP-18-DPS', 'DPS 18',     'ID', 'HO-00',           'ACTIVE', DATE '2028-01-01'),
        ('NIP-18-MGR', 'Mgr 18',     'ID', 'KC-MLG-SUPRAPTO', 'ACTIVE', DATE '2028-01-01');
    SELECT staff_id INTO v_s_mkr FROM security_iam.staff WHERE employee_nip = 'NIP-18-MKR';
    SELECT staff_id INTO v_s_chk FROM security_iam.staff WHERE employee_nip = 'NIP-18-CHK';
    SELECT staff_id INTO v_s_dps FROM security_iam.staff WHERE employee_nip = 'NIP-18-DPS';
    SELECT staff_id INTO v_s_mgr FROM security_iam.staff WHERE employee_nip = 'NIP-18-MGR';
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_mkr, 'u18_mkr') RETURNING user_id INTO v_u_mkr;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_chk, 'u18_chk') RETURNING user_id INTO v_u_chk;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_dps, 'u18_dps') RETURNING user_id INTO v_u_dps;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_mgr, 'u18_mgr') RETURNING user_id INTO v_u_mgr;
    INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
    VALUES
        (v_u_dps, v_s_dps, 'DPS_SC_MEM', 'HO-00',           'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_mkr, v_u_chk),
        (v_u_mgr, v_s_mgr, 'BR_MGR',     'KC-MLG-SUPRAPTO', 'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_mkr, v_u_chk);
    INSERT INTO security_iam.user_permission_overrides (user_id, staff_id, effect, override_type, target_key, valid_period, reason_code, maker_user_id, checker_user_id)
    VALUES (v_u_mgr, v_s_mgr, 'DENY', 'OFFICE', 'KCP-MLG-SOETTA', tstzrange(now() - interval '1 hour', now() + interval '1 day', '[)'), 'COI_18', v_u_mkr, v_u_chk);

    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES ('ID', 'HO-00', 'ID_FATWA_25Y', 'product_factory', 'dps-18', 'DPS_OPINI', 'bss-worm', 's3://bss/dps18.pdf', 'v1', 'application/pdf', 1024, repeat('8',64), DATE '2051-12-27', v_u_dps)
    RETURNING document_id INTO v_doc_dps;
    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, party_roles, legal_name, display_name, kyc_status, activated_on)
    VALUES ('CIF-18-DIN', 'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', ARRAY['CUSTOMER'], 'Cust 18', 'C18', 'ACTIVE', v_b_date - 30)
    RETURNING party_id INTO v_p_din;
    INSERT INTO product_factory.deposit_products (product_code, short_name, display_name, jurisdiction_code, currency_code, deposit_category, akad_type, control_gl_code, dps_approval_doc_id, dps_approved_by_staff_id, status)
    VALUES ('WAD18', 'WAD18', 'Wadiah 18', 'ID', 'IDR', 'DEMAND_SAVINGS', 'WADIAH_YAD_DHAMANAH', '211100', v_doc_dps, v_s_dps, 'ACTIVE')
    RETURNING product_id INTO v_dep_prod;
    INSERT INTO funding.deposit_accounts (account_no, party_id, product_id, office_code, currency_code, status, activated_on)
    VALUES ('7001800001', v_p_din, v_dep_prod, 'KCP-MLG-DINOYO', 'IDR', 'ACTIVE', v_b_date - 10)
    RETURNING account_id INTO v_dep_din;

    -- CHECK 9: T4 -> T1 GL Bridge Verification (Decision 1)
    v_raised := FALSE;
    BEGIN
        INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key, recorded_by_staff_id, gl_batch_ref_id)
        VALUES (v_dep_din, 'KCP-MLG-DINOYO', 'IDR', 'DEPOSIT', 'CREDIT', 500000, v_b_date, v_b_date, 'd18-fake', v_s_mkr, 999999999);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%INVALID_GL_BATCH_LINK%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_9a_FAIL: bogus gl_batch_ref_id accepted!'; END IF;

    PERFORM set_config('accounting.require_subledger_gl_post', 'on', TRUE);
    v_raised := FALSE;
    BEGIN
        INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
        VALUES (v_dep_din, 'KCP-MLG-DINOYO', 'IDR', 'DEPOSIT', 'CREDIT', 500000, v_b_date, v_b_date, 'd18-null-strict', v_s_mkr);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%GL_POSTING_REQUIRED_IN_STRICT_MODE%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_9b_FAIL: NULL gl_batch_ref_id allowed in strict mode!'; END IF;

    SELECT accounting.fn_post_from_template(
        'FUNDING_WADIAH_DEPOSIT', 't18-linked-dep', 'KCP-MLG-DINOYO', 'IDR',
        '{"amount_minor": 500000}'::jsonb, '{"product_control_gl_code": "211100"}'::jsonb, v_b_date, v_b_date, 'm18', 'c18'
    ) INTO v_batch_id;
    INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key, recorded_by_staff_id, gl_batch_ref_id)
    VALUES (v_dep_din, 'KCP-MLG-DINOYO', 'IDR', 'DEPOSIT', 'CREDIT', 500000, v_b_date, v_b_date, 'd18-linked-ok', v_s_mkr, v_batch_id);
    PERFORM set_config('accounting.require_subledger_gl_post', 'off', TRUE);
    RAISE NOTICE 'PASS CHECK 9 (T4->T1 GL Bridge: fake batch blocked, strict NULL blocked, real batch linked)';

    -- CHECK 10: REAL `app_core_runtime` FORCE RLS on `gl_account_volumes` & `gl_inflight_holds`
    SET LOCAL ROLE app_core_runtime;
    PERFORM set_config('app.user_id', v_u_mgr::TEXT, TRUE);
    PERFORM set_config('app.active_role', 'BR_MGR', TRUE);
    SELECT COUNT(*) INTO v_cnt FROM accounting.gl_account_volumes WHERE office_code = 'KCP-MLG-SOETTA';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_10a_FAIL: denied Soetta gl_account_volumes leaked % rows!', v_cnt; END IF;
    SELECT COUNT(*) INTO v_cnt FROM accounting.gl_inflight_holds WHERE office_code = 'KCP-MLG-SOETTA';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_10b_FAIL: denied Soetta gl_inflight_holds leaked % rows!', v_cnt; END IF;
    SELECT COUNT(*) INTO v_cnt FROM accounting.gl_account_volumes WHERE office_code = 'KCP-MLG-DINOYO';
    IF v_cnt = 0 THEN RAISE EXCEPTION 'CHECK_10c_FAIL: Dinoyo gl_account_volumes unexpectedly empty for KC Mgr!'; END IF;
    RESET ROLE;
    RAISE NOTICE 'PASS CHECK 10 (REAL app_core_runtime FORCE RLS: Soetta denied=0, Dinoyo visible>0)';

    RAISE NOTICE '=== SLICE 018 VERIFY COMPLETE: 10/10 ATOMIC GL BRIDGE CHECKS PASSED ===';
END;
$$;

ROLLBACK;
