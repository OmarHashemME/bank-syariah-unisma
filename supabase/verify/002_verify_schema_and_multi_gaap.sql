-- ============================================================================
-- VERIFICATION SUITE 002: 17-Schema DAG, Shariah Firewalls, OBS Isolation,
--   PG 17 Partitioned Exclusion, `MERGE ... RETURNING` & 4-Framework BS!
-- Safe to run repeatedly: every synthetic row is rolled back cleanly at end.
-- ============================================================================

DO $$
DECLARE
    v_cnt           INT;
    v_bad_fks       INT;
    v_batch_id      BIGINT;
    v_cash_id       BIGINT;
    v_wadiah_id     BIGINT;
    v_mudh_id       BIGINT;
    v_murb_gross_id BIGINT;
    v_ckpn_id       BIGINT;
    v_ckpn_exp_id   BIGINT;
    v_tazir_id      BIGINT;
    v_fee_rev_id    BIGINT;
    v_bullion_id    BIGINT;
    v_custody_dr_id BIGINT;
    v_custody_cr_id BIGINT;
    v_header_id     BIGINT;
    v_rak_rh        BIGINT;
    v_rak_rb        BIGINT;
    v_rak_ph        BIGINT;
    v_rak_pb        BIGINT;
    v_node_id       BIGINT;
    v_ins           BIGINT;
    v_upd           BIGINT;
    v_val           BIGINT;
    v_id_dana       BIGINT;
    v_id_murb       BIGINT;
    v_aaoifi_qe     BIGINT;
    v_my_ia         BIGINT;
    v_my_fin        BIGINT;
    v_sa_cust       BIGINT;
    v_test_date     DATE := DATE '2026-12-23';
BEGIN
    -- Look up atomic GL account IDs from `accounting` schema
    SELECT id INTO v_cash_id       FROM accounting.gl_accounts WHERE gl_code = '101100';
    SELECT id INTO v_wadiah_id     FROM accounting.gl_accounts WHERE gl_code = '211100';
    SELECT id INTO v_mudh_id       FROM accounting.gl_accounts WHERE gl_code = '311100';
    SELECT id INTO v_murb_gross_id FROM accounting.gl_accounts WHERE gl_code = '121100';
    SELECT id INTO v_ckpn_id       FROM accounting.gl_accounts WHERE gl_code = '121900';
    SELECT id INTO v_ckpn_exp_id   FROM accounting.gl_accounts WHERE gl_code = '721100';
    SELECT id INTO v_tazir_id      FROM accounting.gl_accounts WHERE gl_code = '262100';
    SELECT id INTO v_fee_rev_id    FROM accounting.gl_accounts WHERE gl_code = '521100';
    SELECT id INTO v_bullion_id    FROM accounting.gl_accounts WHERE gl_code = '142100';
    SELECT id INTO v_custody_dr_id FROM accounting.gl_accounts WHERE gl_code = '912100';
    SELECT id INTO v_custody_cr_id FROM accounting.gl_accounts WHERE gl_code = '922100';
    SELECT id INTO v_header_id     FROM accounting.gl_accounts WHERE gl_code = '100000';
    SELECT id INTO v_rak_rh        FROM accounting.gl_accounts WHERE gl_code = '811100';
    SELECT id INTO v_rak_rb        FROM accounting.gl_accounts WHERE gl_code = '811200';
    SELECT id INTO v_rak_ph        FROM accounting.gl_accounts WHERE gl_code = '821100';
    SELECT id INTO v_rak_pb        FROM accounting.gl_accounts WHERE gl_code = '821200';

    -- ------------------------------------------------------------------------
    -- CHECK 1: Exact 17 schemas exist & `public` has zero `gl_*` tables
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_cnt
    FROM information_schema.schemata
    WHERE schema_name IN (
        'ref_data','party','accounting','doc_registry','security_iam','platform_ops',
        'product_factory','collateral','trade_asset','origination',
        'funding','financing','bullion','social_finance','cash_payment','treasury',
        'reporting'
    );
    IF v_cnt <> 17 THEN
        RAISE EXCEPTION 'CHECK_1_FAILED: expected 17 schemas, found %.', v_cnt;
    END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM information_schema.tables
    WHERE table_schema = 'public' AND table_name LIKE 'gl_%';
    IF v_cnt <> 0 THEN
        RAISE EXCEPTION 'CHECK_1_FAILED: found % lingering gl_* tables in public schema.', v_cnt;
    END IF;
    RAISE NOTICE 'PASS CHECK 1 (17/17 schemas created & public cleaned of gl_* tables)';

    -- ------------------------------------------------------------------------
    -- CHECK 2: Strict DAG Accounting Independence (zero FKs to operational schemas)
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_bad_fks
    FROM pg_constraint c
    JOIN pg_class src      ON src.oid = c.conrelid
    JOIN pg_namespace sn   ON sn.oid = src.relnamespace
    JOIN pg_class tgt      ON tgt.oid = c.confrelid
    JOIN pg_namespace tn   ON tn.oid = tgt.relnamespace
    WHERE c.contype = 'f'
      AND sn.nspname = 'accounting'
      AND tn.nspname NOT IN ('accounting', 'ref_data');

    IF v_bad_fks <> 0 THEN
        RAISE EXCEPTION 'CHECK_2_FAILED: accounting has % forbidden FK(s) pointing outside accounting/ref_data.', v_bad_fks;
    END IF;
    RAISE NOTICE 'PASS CHECK 2 (DAG Accounting Independence: 0 FKs from accounting to operational schemas)';

    -- ------------------------------------------------------------------------
    -- CHECK 3: Slice 001 Regression inside `accounting.*`
    -- ------------------------------------------------------------------------
    -- 3a: Unbalanced batch blocked
    BEGIN
        INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
        VALUES ('BASE_0L', v_test_date, v_test_date, v_test_date, 'V02_UNBAL', 'VERIFY', FALSE, 'sys_m', 'sys_c', 'Unbalanced')
        RETURNING batch_id INTO v_batch_id;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
        VALUES
            (v_batch_id, 1, 'KCP-MLG-SOETTA', v_cash_id,   'IDR',  10000000,  10000000),
            (v_batch_id, 2, 'KCP-MLG-SOETTA', v_wadiah_id, 'IDR', -9000000, -9000000);
        SET CONSTRAINTS ALL IMMEDIATE;
        RAISE EXCEPTION 'CHECK_3A_FAILED';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%DOUBLE_ENTRY_VIOLATION%' THEN RAISE; END IF;
    END;

    -- 3b: Append-only DELETE blocked
    BEGIN
        INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
        VALUES ('BASE_0L', v_test_date, v_test_date, v_test_date, 'V02_DEL', 'VERIFY', FALSE, 'sys_m', 'sys_c', 'Delete test')
        RETURNING batch_id INTO v_batch_id;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
        VALUES
            (v_batch_id, 1, 'KCP-MLG-SOETTA', v_cash_id,   'IDR',  5000000,  5000000),
            (v_batch_id, 2, 'KCP-MLG-SOETTA', v_wadiah_id, 'IDR', -5000000, -5000000);
        DELETE FROM accounting.gl_journal_lines WHERE batch_id = v_batch_id;
        RAISE EXCEPTION 'CHECK_3B_FAILED';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%STRICTLY_APPEND_ONLY%' THEN RAISE; END IF;
    END;

    -- 3c: maker = checker blocked
    BEGIN
        INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
        VALUES ('BASE_0L', v_test_date, v_test_date, v_test_date, 'V02_SELF', 'VERIFY', TRUE, 'omar_1', 'omar_1', 'Self approve');
        RAISE EXCEPTION 'CHECK_3C_FAILED';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    -- 3d: HEADER posting blocked
    BEGIN
        INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
        VALUES ('BASE_0L', v_test_date, v_test_date, v_test_date, 'V02_HDR', 'VERIFY', FALSE, 'sys_m', 'sys_c', 'Header post')
        RETURNING batch_id INTO v_batch_id;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
        VALUES (v_batch_id, 1, 'KCP-MLG-SOETTA', v_header_id, 'IDR', 1000000, 1000000);
        RAISE EXCEPTION 'CHECK_3D_FAILED';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%HEADER_ACCOUNT_NOT_POSTABLE%' THEN RAISE; END IF;
    END;

    -- 3e: Closed period blocked
    BEGIN
        INSERT INTO accounting.gl_closures (office_code, closing_date, comments, created_by)
        VALUES ('KCP-MLG-KAWI', '2026-11-30', 'Month-end close', 'bosm_test');
        INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
        VALUES ('BASE_0L', '2026-11-30', '2026-11-30', v_test_date, 'V02_CLOSED', 'VERIFY', FALSE, 'sys_m', 'sys_c', 'Closed period')
        RETURNING batch_id INTO v_batch_id;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
        VALUES (v_batch_id, 1, 'KCP-MLG-KAWI', v_cash_id, 'IDR', 1000000, 1000000);
        RAISE EXCEPTION 'CHECK_3E_FAILED';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%ACCOUNTING_CLOSED%' THEN RAISE; END IF;
    END;

    -- 3f: Cross-branch without RAK blocked
    BEGIN
        INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
        VALUES ('BASE_0L', v_test_date, v_test_date, v_test_date, 'V02_NORAK', 'VERIFY', FALSE, 'sys_m', 'sys_c', 'No RAK')
        RETURNING batch_id INTO v_batch_id;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
        VALUES
            (v_batch_id, 1, 'KCP-MLG-SOETTA',      v_cash_id,   'IDR',  50000000,  50000000),
            (v_batch_id, 2, 'KCP-MLG-PASAR-BESAR', v_wadiah_id, 'IDR', -50000000, -50000000);
        SET CONSTRAINTS ALL IMMEDIATE;
        RAISE EXCEPTION 'CHECK_3F_FAILED';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%DOUBLE_ENTRY_VIOLATION%' THEN RAISE; END IF;
    END;

    RAISE NOTICE 'PASS CHECK 3 (All 6 Slice 001 regression guards active in accounting schema)';

    -- ------------------------------------------------------------------------
    -- CHECK 4: Fatwa DSN-MUI 123/2018 Shariah Firewall (negative tests)
    -- ------------------------------------------------------------------------
    -- 4a: Batch mixing SOCIAL_BAITUL_MAAL (262100) with COMMERCIAL REVENUE (521100) MUST FAIL
    BEGIN
        INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
        VALUES ('BASE_0L', v_test_date, v_test_date, v_test_date, 'V02_TAZIR_MIX', 'VERIFY', FALSE, 'sys_m', 'sys_c', 'Forbidden Tazir to revenue')
        RETURNING batch_id INTO v_batch_id;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
        VALUES
            (v_batch_id, 1, 'KCP-MLG-DINOYO', v_tazir_id,   'IDR',  250000,  250000),
            (v_batch_id, 2, 'KCP-MLG-DINOYO', v_fee_rev_id, 'IDR', -250000, -250000);
        SET CONSTRAINTS ALL IMMEDIATE;
        RAISE EXCEPTION 'CHECK_4A_FAILED: mixing SOCIAL_BAITUL_MAAL with commercial revenue was allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%SHARIA_FUND_COMMINGLING_VIOLATION%' THEN RAISE; END IF;
    END;

    -- 4b: Line-level guard: SOCIAL_FUND pool on commercial P&L account (521100) MUST FAIL
    BEGIN
        INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
        VALUES ('BASE_0L', v_test_date, v_test_date, v_test_date, 'V02_SOCIAL_POOL_PL', 'VERIFY', FALSE, 'sys_m', 'sys_c', 'Forbidden social pool P&L')
        RETURNING batch_id INTO v_batch_id;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code)
        VALUES (v_batch_id, 1, 'KCP-MLG-DINOYO', v_fee_rev_id, 'IDR', -250000, -250000, 'SOCIAL_FUND');
        RAISE EXCEPTION 'CHECK_4B_FAILED: SOCIAL_FUND on commercial P&L was allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%SHARIA_FUND_COMMINGLING_VIOLATION%' THEN RAISE; END IF;
    END;

    RAISE NOTICE 'PASS CHECK 4 (Fatwa 123/2018 Shariah Firewall blocked batch & line commingling)';

    -- ------------------------------------------------------------------------
    -- CHECK 5: POJK 17/2024 Pasal 17 Off-BS Penitipan Emas Isolation (negative)
    -- ------------------------------------------------------------------------
    BEGIN
        INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
        VALUES ('BASE_0L', v_test_date, v_test_date, v_test_date, 'V02_OBS_LEAK', 'VERIFY', FALSE, 'sys_m', 'sys_c', 'Forbidden custody gold onto BS')
        RETURNING batch_id INTO v_batch_id;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
        VALUES
            (v_batch_id, 1, 'HO-00', v_bullion_id,    'IDR',  15000000,  15000000),
            (v_batch_id, 2, 'HO-00', v_custody_cr_id, 'IDR', -15000000, -15000000);
        SET CONSTRAINTS ALL IMMEDIATE;
        RAISE EXCEPTION 'CHECK_5_FAILED: OBS Penitipan Emas leaked onto BS!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%OBS_MEMO_ISOLATION_VIOLATION%' THEN RAISE; END IF;
    END;
    RAISE NOTICE 'PASS CHECK 5 (POJK 17/2024 OBS Penitipan Emas isolation blocked BS leak)';

    -- ------------------------------------------------------------------------
    -- CHECK 6: PG 17 Partitioned `EXCLUDE USING GIST` (overlapping taxonomy date)
    -- ------------------------------------------------------------------------
    SELECT node_sk INTO v_node_id
    FROM reporting.dim_reporting_framework_node
    WHERE framework_code = 'ID_PSAK401_2027' AND node_code = 'BS_ASSETS_CASH'
    LIMIT 1;

    BEGIN
        INSERT INTO reporting.bridge_account_taxonomy_map (
            framework_code, statement_type, account_code, fund_pool_filter,
            balance_condition, node_sk, sign_multiplier, valid_range
        )
        VALUES (
            'ID_PSAK401_2027', 'BS', '101100', '*',
            'ALL', v_node_id, 1, '[2026-06-01,2027-06-01)'::DATERANGE
        );
        RAISE EXCEPTION 'CHECK_6_FAILED: overlapping taxonomy mapping was allowed!';
    EXCEPTION WHEN exclusion_violation THEN
        RAISE NOTICE 'PASS CHECK 6 (PG 17 partitioned EXCLUDE USING GIST blocked overlapping range)';
    END;

    -- ------------------------------------------------------------------------
    -- CHECK 7: Positive legitimate Ta'zir collection (Cash DR / Dana Kebajikan CR)
    --          NOTE: 262100 intentionally blocks manual entries (is_manual=TRUE),
    --                so legitimate Ta'zir posts via system sub-ledger (is_manual=FALSE)!
    -- ------------------------------------------------------------------------
    SET CONSTRAINTS ALL DEFERRED;
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_test_date, v_test_date, v_test_date, 'V02_TAZIR_OK', 'FINANCING', FALSE, 'sys_financing', 'sys_auto', 'Legitimate sub-ledger Tazir collection')
    RETURNING batch_id INTO v_batch_id;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code)
    VALUES
        (v_batch_id, 1, 'KCP-MLG-DINOYO', v_cash_id,  'IDR',  500000,  500000, 'SOCIAL_FUND'),
        (v_batch_id, 2, 'KCP-MLG-DINOYO', v_tazir_id, 'IDR', -500000, -500000, 'SOCIAL_FUND');
    SET CONSTRAINTS ALL IMMEDIATE;
    RAISE NOTICE 'PASS CHECK 7 (Legitimate Ta''zir collection DR 101100 / CR 262100 succeeded)';

    -- ------------------------------------------------------------------------
    -- CHECK 8: Positive self-balancing Penitipan Emas OBS memo (DR 912100 / CR 922100)
    -- ------------------------------------------------------------------------
    SET CONSTRAINTS ALL DEFERRED;
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_test_date, v_test_date, v_test_date, 'V02_CUSTODY_OK', 'VERIFY', FALSE, 'bullion_m', 'bullion_c', 'Allocated gold custody 1:1')
    RETURNING batch_id INTO v_batch_id;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES
        (v_batch_id, 1, 'HO-00', v_custody_dr_id, 'IDR',  150000000,  150000000),
        (v_batch_id, 2, 'HO-00', v_custody_cr_id, 'IDR', -150000000, -150000000);
    SET CONSTRAINTS ALL IMMEDIATE;
    RAISE NOTICE 'PASS CHECK 8 (Self-balancing OBS Penitipan Emas DR 912100 / CR 922100 succeeded)';

    -- ------------------------------------------------------------------------
    -- CHECK 9: 4-Framework Balance Sheet from ONE Neutral BASE_0L + EXT_MY_BNM_MFRS Delta
    --          via PG 17 `MERGE ... RETURNING merge_action()`
    -- ------------------------------------------------------------------------
    SET CONSTRAINTS ALL DEFERRED;
    -- Post Mudharabah Dana funding = Rp 100,000,000 (DR Cash 101100 / CR Dana 311100)
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_test_date, v_test_date, v_test_date, 'V02_DANA_100M', 'FUNDING', FALSE, 'sys_m', 'sys_c', 'Unrestricted Mudharabah deposit')
    RETURNING batch_id INTO v_batch_id;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code)
    VALUES
        (v_batch_id, 1, 'KCP-MLG-SOETTA', v_cash_id, 'IDR',  100000000,  100000000, 'QUASI_EQUITY_POOL'),
        (v_batch_id, 2, 'KCP-MLG-SOETTA', v_mudh_id, 'IDR', -100000000, -100000000, 'QUASI_EQUITY_POOL');

    -- Post Murabahah gross financing = Rp 80,000,000 (DR 121100 / CR 101100)
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_test_date, v_test_date, v_test_date, 'V02_MURB_80M', 'FINANCING', FALSE, 'sys_m', 'sys_c', 'Murabahah financing receivable')
    RETURNING batch_id INTO v_batch_id;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES
        (v_batch_id, 1, 'KCP-MLG-SOETTA', v_murb_gross_id, 'IDR',  80000000,  80000000),
        (v_batch_id, 2, 'KCP-MLG-SOETTA', v_cash_id,       'IDR', -80000000, -80000000);

    -- Post Undiscounted CKPN (PSAK 413 baseline) = Rp 5,000,000 (DR 721100 / CR 121900)
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_test_date, v_test_date, v_test_date, 'V02_CKPN_5M', 'RISK', FALSE, 'sys_m', 'sys_c', 'CKPN undiscounted 5M')
    RETURNING batch_id INTO v_batch_id;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES
        (v_batch_id, 1, 'KCP-MLG-SOETTA', v_ckpn_exp_id, 'IDR',  5000000,  5000000),
        (v_batch_id, 2, 'KCP-MLG-SOETTA', v_ckpn_id,     'IDR', -5000000, -5000000);

    -- Post Malaysia MFRS 9 TVM discounting delta = -500,000 (reduces allowance 5M -> 4.5M!)
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
    VALUES ('EXT_MY_BNM_MFRS', v_test_date, v_test_date, v_test_date, 'V02_MFRS_TVM_DELTA', 'RISK', FALSE, 'sys_m', 'sys_c', 'MFRS 9 TVM discount delta')
    RETURNING batch_id INTO v_batch_id;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES
        (v_batch_id, 1, 'KCP-MLG-SOETTA', v_ckpn_id,     'IDR',  500000,  500000),
        (v_batch_id, 2, 'KCP-MLG-SOETTA', v_ckpn_exp_id, 'IDR', -500000, -500000);

    SET CONSTRAINTS ALL IMMEDIATE;

    -- Run PG 17 MERGE ... RETURNING daily fact refresh twice (idempotency check!)
    SELECT inserted_count, updated_count INTO v_ins, v_upd
    FROM reporting.fn_refresh_fact_gl_daily_balances(v_test_date);
    IF v_ins < 5 THEN
        RAISE EXCEPTION 'CHECK_9_FAILED: expected >=5 inserted fact rows, got %.', v_ins;
    END IF;

    SELECT inserted_count, updated_count INTO v_ins, v_upd
    FROM reporting.fn_refresh_fact_gl_daily_balances(v_test_date);
    IF v_ins <> 0 OR v_upd < 5 THEN
        RAISE EXCEPTION 'CHECK_9_FAILED: idempotent second MERGE expected 0 inserts & >=5 updates (got ins=%, upd=%).', v_ins, v_upd;
    END IF;

    -- Assert 4 jurisdictions show DIFFERENT taxonomy placement & delta numbers from ONE ledger!
    SELECT reported_minor INTO v_id_dana  FROM reporting.fn_get_balance_sheet('ID_PSAK401_2027', v_test_date) WHERE node_path = 'BS.MEZZANINE.DANA';
    SELECT reported_minor INTO v_id_murb  FROM reporting.fn_get_balance_sheet('ID_PSAK401_2027', v_test_date) WHERE node_path = 'BS.ASSETS.MURABAHAH_NET';
    SELECT reported_minor INTO v_aaoifi_qe FROM reporting.fn_get_balance_sheet('AAOIFI_FAS1R', v_test_date)  WHERE node_path = 'BS.QUASI_EQUITY';
    SELECT reported_minor INTO v_my_ia    FROM reporting.fn_get_balance_sheet('MY_BNM_MFRS', v_test_date)    WHERE node_path = 'BS.LIABILITIES.INVESTMENT_ACCOUNTS';
    SELECT reported_minor INTO v_my_fin   FROM reporting.fn_get_balance_sheet('MY_BNM_MFRS', v_test_date)    WHERE node_path = 'BS.ASSETS.FINANCING_NET';
    SELECT reported_minor INTO v_sa_cust  FROM reporting.fn_get_balance_sheet('SA_SAMA_IFRS', v_test_date)   WHERE node_path = 'BS.LIABILITIES.CUSTOMERS_DEPOSITS';

    IF v_id_dana <> 100000000 OR v_id_murb <> 75000000 THEN
        RAISE EXCEPTION 'CHECK_9_FAILED (ID_PSAK401_2027): dana=%, murb_net=% (expected 100M, 75M)', v_id_dana, v_id_murb;
    END IF;
    IF v_aaoifi_qe <> 100000000 THEN
        RAISE EXCEPTION 'CHECK_9_FAILED (AAOIFI_FAS1R): quasi_equity=% (expected 100M)', v_aaoifi_qe;
    END IF;
    IF v_my_ia <> 100000000 OR v_my_fin <> 75500000 THEN
        RAISE EXCEPTION 'CHECK_9_FAILED (MY_BNM_MFRS): ia=%, fin_net=% (expected 100M, 75.5M)', v_my_ia, v_my_fin;
    END IF;
    IF v_sa_cust <> 100000000 THEN
        RAISE EXCEPTION 'CHECK_9_FAILED (SA_SAMA_IFRS): cust_deposits=% (expected 100M)', v_sa_cust;
    END IF;

    RAISE NOTICE 'PASS CHECK 9 (4-Framework BS from BASE_0L + EXT_MY_BNM_MFRS delta via MERGE...RETURNING!): ID Dana=%, ID MurbNet=%, AAOIFI QE=%, MY IA=%, MY FinNet=%, SA CustDep=%',
        v_id_dana, v_id_murb, v_aaoifi_qe, v_my_ia, v_my_fin, v_sa_cust;

    -- Clean rollback so zero synthetic rows remain in Supabase
    RAISE EXCEPTION 'CLEAN_ROLLBACK_OK';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'CLEAN_ROLLBACK_OK' THEN RAISE; END IF;
END;
$$;
