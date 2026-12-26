-- ============================================================================
-- VERIFICATION SUITE 001: Negative "Break-the-Rules" & Positive RAK Tests
-- Safe to run repeatedly: every test rolls back its synthetic rows cleanly.
-- Run via Supabase SQL Editor or psql (with ON_ERROR_STOP=1).
-- ============================================================================

DO $$
DECLARE
    v_batch_id  BIGINT;
    v_cash_id   BIGINT;
    v_wadiah_id BIGINT;
    v_header_id BIGINT;
    v_rak_rh    BIGINT;
    v_rak_rb    BIGINT;
    v_rak_ph    BIGINT;
    v_rak_pb    BIGINT;
    v_net_rak   BIGINT;
BEGIN
    SELECT id INTO v_cash_id   FROM public.gl_accounts WHERE gl_code = '101100';
    SELECT id INTO v_wadiah_id FROM public.gl_accounts WHERE gl_code = '211100';
    SELECT id INTO v_header_id FROM public.gl_accounts WHERE gl_code = '100000';
    SELECT id INTO v_rak_rh    FROM public.gl_accounts WHERE gl_code = '811100';
    SELECT id INTO v_rak_rb    FROM public.gl_accounts WHERE gl_code = '811200';
    SELECT id INTO v_rak_ph    FROM public.gl_accounts WHERE gl_code = '821100';
    SELECT id INTO v_rak_pb    FROM public.gl_accounts WHERE gl_code = '821200';

    -- TEST 1: Unbalanced journal (+10M vs -9M) MUST FAIL
    BEGIN
        INSERT INTO public.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
        VALUES ('BASE_0L', '2026-12-23', '2026-12-23', '2026-12-23', 'TEST_UNBALANCED', 'VERIFY', FALSE, 'sys_maker', 'sys_checker', 'Unbalanced test')
        RETURNING batch_id INTO v_batch_id;
        INSERT INTO public.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
        VALUES
            (v_batch_id, 1, 'KCP-MLG-SOETTA', v_cash_id,   'IDR',  10000000,  10000000),
            (v_batch_id, 2, 'KCP-MLG-SOETTA', v_wadiah_id, 'IDR', -9000000, -9000000);
        SET CONSTRAINTS ALL IMMEDIATE;
        RAISE EXCEPTION 'TEST_1_FAILED: unbalanced batch was allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%DOUBLE_ENTRY_VIOLATION%' THEN RAISE; END IF;
        RAISE NOTICE 'PASS TEST 1 (Unbalanced blocked): %', SQLERRM;
    END;

    -- TEST 2: UPDATE / DELETE on posted gl_journal_lines MUST FAIL
    BEGIN
        INSERT INTO public.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
        VALUES ('BASE_0L', '2026-12-23', '2026-12-23', '2026-12-23', 'TEST_APPEND_ONLY', 'VERIFY', FALSE, 'sys_maker', 'sys_checker', 'Append only test')
        RETURNING batch_id INTO v_batch_id;
        INSERT INTO public.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
        VALUES
            (v_batch_id, 1, 'KCP-MLG-SOETTA', v_cash_id,   'IDR',  5000000,  5000000),
            (v_batch_id, 2, 'KCP-MLG-SOETTA', v_wadiah_id, 'IDR', -5000000, -5000000);
        DELETE FROM public.gl_journal_lines WHERE batch_id = v_batch_id;
        RAISE EXCEPTION 'TEST_2_FAILED: delete on gl_journal_lines was allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%STRICTLY_APPEND_ONLY%' THEN RAISE; END IF;
        RAISE NOTICE 'PASS TEST 2 (Append-only delete blocked): %', SQLERRM;
    END;

    -- TEST 3: Manual journal with maker_id = checker_id MUST FAIL
    BEGIN
        INSERT INTO public.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
        VALUES ('BASE_0L', '2026-12-23', '2026-12-23', '2026-12-23', 'TEST_SAME_MAKER_CHECKER', 'VERIFY', TRUE, 'omar_1', 'omar_1', 'Self-approval test');
        RAISE EXCEPTION 'TEST_3_FAILED: maker=checker was allowed!';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE 'PASS TEST 3 (maker=checker blocked): %', SQLERRM;
    END;

    -- TEST 4: Posting to HEADER account 100000 MUST FAIL
    BEGIN
        INSERT INTO public.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
        VALUES ('BASE_0L', '2026-12-23', '2026-12-23', '2026-12-23', 'TEST_HEADER_POST', 'VERIFY', FALSE, 'sys_maker', 'sys_checker', 'Header test')
        RETURNING batch_id INTO v_batch_id;
        INSERT INTO public.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
        VALUES (v_batch_id, 1, 'KCP-MLG-SOETTA', v_header_id, 'IDR', 1000000, 1000000);
        RAISE EXCEPTION 'TEST_4_FAILED: posting to HEADER account was allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%HEADER_ACCOUNT_NOT_POSTABLE%' THEN RAISE; END IF;
        RAISE NOTICE 'PASS TEST 4 (HEADER blocked): %', SQLERRM;
    END;

    -- TEST 5: Posting into closed period MUST FAIL
    BEGIN
        INSERT INTO public.gl_closures (office_code, closing_date, comments, created_by)
        VALUES ('KCP-TEST-CLOSE', '2026-11-30', 'Month-end close test', 'bosm_test');
        INSERT INTO public.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
        VALUES ('BASE_0L', '2026-11-30', '2026-11-30', '2026-12-23', 'TEST_CLOSED_PERIOD', 'VERIFY', FALSE, 'sys_maker', 'sys_checker', 'Closed period test')
        RETURNING batch_id INTO v_batch_id;
        INSERT INTO public.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
        VALUES (v_batch_id, 1, 'KCP-TEST-CLOSE', v_cash_id, 'IDR', 1000000, 1000000);
        RAISE EXCEPTION 'TEST_5_FAILED: posting in closed period was allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%ACCOUNTING_CLOSED%' THEN RAISE; END IF;
        RAISE NOTICE 'PASS TEST 5 (Closed period blocked): %', SQLERRM;
    END;

    -- TEST 6: Cross-branch posting without balanced RAK legs MUST FAIL
    BEGIN
        INSERT INTO public.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
        VALUES ('BASE_0L', '2026-12-23', '2026-12-23', '2026-12-23', 'TEST_NO_RAK', 'VERIFY', FALSE, 'sys_maker', 'sys_checker', 'Missing RAK test')
        RETURNING batch_id INTO v_batch_id;
        INSERT INTO public.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
        VALUES
            (v_batch_id, 1, 'KCP-MLG-SOETTA',      v_cash_id,   'IDR',  50000000,  50000000),
            (v_batch_id, 2, 'KCP-MLG-PASAR-BESAR', v_wadiah_id, 'IDR', -50000000, -50000000);
        SET CONSTRAINTS ALL IMMEDIATE;
        RAISE EXCEPTION 'TEST_6_FAILED: cross-branch without RAK was allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%DOUBLE_ENTRY_VIOLATION%' THEN RAISE; END IF;
        RAISE NOTICE 'PASS TEST 6 (Cross-branch without RAK blocked): %', SQLERRM;
    END;

    -- TEST 7: Positive 6-leg Hub-and-Spoke RAK (Rp 50,000,000) MUST PASS and net Class 8xxx to 0
    INSERT INTO public.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
    VALUES ('BASE_0L', '2026-12-23', '2026-12-23', '2026-12-23', 'TEST_RAK_6LEG_OK', 'VERIFY', FALSE, 'teller_soetta', 'sys_auto', 'Cross-branch Wadiah deposit via HO hub')
    RETURNING batch_id INTO v_batch_id;

    INSERT INTO public.gl_journal_lines (batch_id, line_no, office_code, counterparty_office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, open_item_ref)
    VALUES
        (v_batch_id, 1, 'KCP-MLG-SOETTA',      NULL,                  v_cash_id,   'IDR',  50000000,  50000000, NULL),
        (v_batch_id, 2, 'KCP-MLG-SOETTA',      'HO-00',               v_rak_ph,    'IDR', -50000000, -50000000, 'RAK-20261223-001'),
        (v_batch_id, 3, 'HO-00',               'KCP-MLG-SOETTA',      v_rak_rb,    'IDR',  50000000,  50000000, 'RAK-20261223-001'),
        (v_batch_id, 4, 'HO-00',               'KCP-MLG-PASAR-BESAR', v_rak_pb,    'IDR', -50000000, -50000000, 'RAK-20261223-001'),
        (v_batch_id, 5, 'KCP-MLG-PASAR-BESAR', 'HO-00',               v_rak_rh,    'IDR',  50000000,  50000000, 'RAK-20261223-001'),
        (v_batch_id, 6, 'KCP-MLG-PASAR-BESAR', NULL,                  v_wadiah_id, 'IDR', -50000000, -50000000, NULL);

    SET CONSTRAINTS ALL IMMEDIATE;

    SELECT SUM(l.amount_minor) INTO v_net_rak
    FROM public.gl_journal_lines l
    JOIN public.gl_accounts a ON a.id = l.gl_account_id
    WHERE l.batch_id = v_batch_id AND a.gl_code LIKE '8%';

    IF v_net_rak <> 0 THEN
        RAISE EXCEPTION 'TEST_7_FAILED: consolidated RAK did not net to zero (got %)!', v_net_rak;
    END IF;
    RAISE NOTICE 'PASS TEST 7 (6-leg RAK balanced per branch & consolidated net=0)!';

    -- Force rollback so no dummy test rows stay in the live ledger
    RAISE EXCEPTION 'CLEAN_ROLLBACK_OK';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'CLEAN_ROLLBACK_OK' THEN RAISE; END IF;
END;
$$;
