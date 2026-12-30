-- ============================================================================
-- VERIFICATION SUITE 020: WAVE 2A-2 (P04 + P09)
--   1. DAG / 266 base tables / 6 new tables / 0 missing FORCE RLS / platform_ops=16 / FX 3-lang & dim parity
--   2. gl_accounts lifecycle (opened_date / closed_date / allowed_currencies)
--   3. FIFO cost-basis lots + short-selling ban (`bai' ma'dum`) + SelfReduxError + cost_method lock
--   4. WEIGHTED_AVERAGE final-unit penny sweep + SPECIFIC_ID + direct UPDATE block
--   5. gl_valuation_snapshots (4-eyes, immutable, logical price_quote_id) + reporting.v_inventory_lot_mtm_valuation
--   6. gl_balance_assertions (0-tolerance leaf & ltree subtree PASS + FAIL + immutability)
--   7. gl_module_period_locks + 4-eyes expiring override + hard gl_closures supremacy
--   8. Dual-Basis P&L (ACCRUAL vs CASH) + Mudharabah pool + 262100/721100 ban + auto-negation on reversal
--   9. T24 Spot FX Settlement (BUY gain 524100, SELL loss 711400, 831100/831200 netting, Taqabudh gate)
--  10. Fava Before -> Delta -> After (`fn_get_batch_impact_context`) & Inline Journal Drawer (`fn_get_journal_by_reference`)
--  11. service_role deferred commit WITHOUT RESET ROLE (verifies SECURITY DEFINER fn_assert_gl_batch_balanced)
--  12. REAL app_core_runtime FORCE RLS across all 6 new tables + view + P&L/Mudharabah/context RPCs
-- Safe to run repeatedly: rolls back cleanly!
-- ============================================================================

BEGIN;

DO $$
DECLARE
    v_b_date      DATE;
    v_cnt         INT;
    v_raised      BOOLEAN;
    v_cash_id     BIGINT;
    v_wad_id      BIGINT;
    v_mur_id      BIGINT;
    v_mur_rev_id  BIGINT;
    v_exp_id      BIGINT;
    v_charity_id  BIGINT;
    v_ckpn_id     BIGINT;
    v_inv_id      BIGINT;
    v_gold_id     BIGINT;
    v_sukuk_id    BIGINT;
    v_fx_pos_id   BIGINT;
    v_fx_eq_id    BIGINT;
    v_fx_gain_id  BIGINT;
    v_fx_loss_id  BIGINT;
    v_batch_1     BIGINT;
    v_batch_2     BIGINT;
    v_batch_fx_g  BIGINT;
    v_batch_fx_l  BIGINT;
    v_batch_accr  BIGINT;
    v_batch_srv   BIGINT;
    v_lot_gold    UUID;
    v_quote_id    BIGINT;
    v_snap_id     UUID;
    v_res         JSONB;
    v_sum         BIGINT;
    v_mv          BIGINT;
    v_ugl         BIGINT;
    v_s_mkr       UUID;
    v_s_chk       UUID;
    v_s_mgr       UUID;
    v_u_mkr       UUID;
    v_u_chk       UUID;
    v_u_mgr       UUID;
    v_child_b     BIGINT;
BEGIN
    SELECT ref_data.fn_current_business_date('ID') INTO v_b_date;
    SELECT id INTO v_cash_id    FROM accounting.gl_accounts WHERE gl_code = '101100';
    SELECT id INTO v_wad_id     FROM accounting.gl_accounts WHERE gl_code = '211100';
    SELECT id INTO v_mur_id     FROM accounting.gl_accounts WHERE gl_code = '121100';
    SELECT id INTO v_mur_rev_id FROM accounting.gl_accounts WHERE gl_code = '511100';
    SELECT id INTO v_exp_id     FROM accounting.gl_accounts WHERE gl_code = '711200';
    SELECT id INTO v_charity_id FROM accounting.gl_accounts WHERE gl_code = '262100';
    SELECT id INTO v_ckpn_id    FROM accounting.gl_accounts WHERE gl_code = '721100';
    SELECT id INTO v_inv_id     FROM accounting.gl_accounts WHERE gl_code = '141100';
    SELECT id INTO v_gold_id    FROM accounting.gl_accounts WHERE gl_code = '142100';
    SELECT id INTO v_sukuk_id   FROM accounting.gl_accounts WHERE gl_code = '111100';
    SELECT id INTO v_fx_pos_id  FROM accounting.gl_accounts WHERE gl_code = '831100';
    SELECT id INTO v_fx_eq_id   FROM accounting.gl_accounts WHERE gl_code = '831200';
    SELECT id INTO v_fx_gain_id FROM accounting.gl_accounts WHERE gl_code = '524100';
    SELECT id INTO v_fx_loss_id FROM accounting.gl_accounts WHERE gl_code = '711400';

    -- ------------------------------------------------------------------------
    -- CHECK 1: DAG, 266 base tables, 6 new tables, 0 missing FORCE RLS,
    --          platform_ops = 16, FX 3-lang handbook & dim parity
    -- ------------------------------------------------------------------------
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
    IF v_cnt < 266 THEN RAISE EXCEPTION 'CHECK_1b_FAIL: expected >= 266 base tables, got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM information_schema.tables
    WHERE table_type = 'BASE TABLE' AND table_schema = 'accounting'
      AND table_name IN (
          'gl_module_period_locks','gl_inventory_cost_lots','gl_inventory_lot_movements',
          'gl_valuation_snapshots','gl_balance_assertions','gl_cash_realization_events'
      );
    IF v_cnt <> 6 THEN RAISE EXCEPTION 'CHECK_1b2_FAIL: expected 6 Slice 020 tables, got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname IN ('ref_data','party','accounting','doc_registry','security_iam','platform_ops','product_factory','collateral','trade_asset','origination','funding','financing','bullion','social_finance','cash_payment','treasury','reporting','market_intel')
      AND c.relkind = 'r' AND NOT (c.relrowsecurity AND c.relforcerowsecurity);
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_1c_FAIL: % tables missing FORCE RLS!', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM information_schema.tables
    WHERE table_type = 'BASE TABLE' AND table_schema = 'platform_ops';
    IF v_cnt <> 16 THEN RAISE EXCEPTION 'CHECK_1d_FAIL: expected platform_ops = 16, got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM accounting.gl_accounts a
    WHERE a.gl_code IN ('711400', '831100', '831200')
      AND EXISTS (SELECT 1 FROM accounting.gl_account_handbook h WHERE h.gl_account_id = a.id)
      AND (SELECT COUNT(*) FROM accounting.gl_account_translations t WHERE t.gl_account_id = a.id AND t.lang_code IN ('en','ar','id')) = 3
      AND EXISTS (SELECT 1 FROM reporting.dim_gl_account d WHERE d.account_code = a.gl_code AND d.is_current = TRUE);
    IF v_cnt <> 3 THEN RAISE EXCEPTION 'CHECK_1e_FAIL: expected 3 FX accounts with full handbook+3lang+dim parity, got %', v_cnt; END IF;
    RAISE NOTICE 'PASS CHECK 1 (DAG=0, >=266 tables, 6/6 Slice 020 tables, FORCE RLS=100%%, platform_ops=16, 3 FX COA parity)';

    -- ------------------------------------------------------------------------
    -- CHECK 2: Account lifecycle (`opened_date`, `closed_date`, `allowed_currencies`)
    -- ------------------------------------------------------------------------
    UPDATE accounting.gl_accounts
    SET opened_date = v_b_date, closed_date = v_b_date + 30, allowed_currencies = ARRAY['IDR']
    WHERE id = v_wad_id;

    SET CONSTRAINTS ALL DEFERRED;
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date - 1, v_b_date - 1, v_b_date - 1, 'v20-open-chk', 'TEST', 'POSTED', 'm20', 'c20', 'Before opened_date')
    RETURNING batch_id INTO v_batch_1;
    v_raised := FALSE;
    BEGIN
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
        VALUES (v_batch_1, 1, 'KCP-MLG-DINOYO', v_wad_id, 'IDR', -100, -100);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%ACCOUNT_NOT_YET_OPEN%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2a_FAIL: posting before opened_date allowed!'; END IF;
    -- Balance dummy batch header so deferred trigger stays happy
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES (v_batch_1, 1, 'KCP-MLG-DINOYO', v_cash_id, 'IDR', 100, 100),
           (v_batch_1, 2, 'KCP-MLG-DINOYO', v_mur_id,  'IDR', -100, -100);

    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date + 31, v_b_date + 31, v_b_date + 31, 'v20-close-chk', 'TEST', 'POSTED', 'm20', 'c20', 'After closed_date')
    RETURNING batch_id INTO v_batch_1;
    v_raised := FALSE;
    BEGIN
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
        VALUES (v_batch_1, 1, 'KCP-MLG-DINOYO', v_wad_id, 'IDR', -100, -100);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%ACCOUNT_CLOSED%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2b_FAIL: posting after closed_date allowed!'; END IF;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES (v_batch_1, 1, 'KCP-MLG-DINOYO', v_cash_id, 'IDR', 100, 100),
           (v_batch_1, 2, 'KCP-MLG-DINOYO', v_mur_id,  'IDR', -100, -100);

    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'v20-ccy-chk', 'TEST', 'POSTED', 'm20', 'c20', 'Disallowed currency')
    RETURNING batch_id INTO v_batch_1;
    v_raised := FALSE;
    BEGIN
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
        VALUES (v_batch_1, 1, 'KCP-MLG-DINOYO', v_wad_id, 'USD', -100, -1600000);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%ACCOUNT_CURRENCY_NOT_ALLOWED%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2c_FAIL: disallowed currency accepted!'; END IF;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES (v_batch_1, 1, 'KCP-MLG-DINOYO', v_cash_id, 'IDR', 100, 100),
           (v_batch_1, 2, 'KCP-MLG-DINOYO', v_mur_id,  'IDR', -100, -100);
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    -- Restore v_wad_id lifecycle
    UPDATE accounting.gl_accounts SET opened_date = NULL, closed_date = NULL, allowed_currencies = NULL WHERE id = v_wad_id;
    RAISE NOTICE 'PASS CHECK 2 (gl_accounts lifecycle: opened_date, closed_date, allowed_currencies strictly enforced)';

    -- ------------------------------------------------------------------------
    -- CHECK 3: FIFO Cost Lots + Short-Selling Ban + SelfReduxError + Cost-Method Lock
    -- ------------------------------------------------------------------------
    -- Post a real batch ID to anchor SelfReduxError test (use 101100/211100; 141100 is juristic triple-entry gated)
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'v20-selfredux', 'INVENTORY', 'POSTED', 'm20', 'c20', 'FIFO self-redux anchor')
    RETURNING batch_id INTO v_batch_1;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES (v_batch_1, 1, 'KCP-MLG-DINOYO', v_cash_id, 'IDR',  1000000,  1000000),
           (v_batch_1, 2, 'KCP-MLG-DINOYO', v_wad_id,  'IDR', -1000000, -1000000);
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    PERFORM accounting.fn_book_inventory_lot_movement(
        'BASE_0L', 'KCP-MLG-DINOYO', '141100', 'NON_RIBAWI_TANGIBLE', 'IDR', 'UNIT', 0::smallint,
        'ACQUIRE', v_b_date - 5, 10, 1000000, NULL, 'SKU-CAR-L1', v_batch_1, NULL, 'v20-fifo-a1', 'm20', 'Lot 1 @100k'
    );
    PERFORM accounting.fn_book_inventory_lot_movement(
        'BASE_0L', 'KCP-MLG-DINOYO', '141100', 'NON_RIBAWI_TANGIBLE', 'IDR', 'UNIT', 0::smallint,
        'ACQUIRE', v_b_date - 2, 10, 1200000, NULL, 'SKU-CAR-L2', NULL, NULL, 'v20-fifo-a2', 'm20', 'Lot 2 @120k'
    );

    -- SelfReduxError check (same batch_id tries to reduce SKU-CAR-L1 acquired in v_batch_1)
    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_book_inventory_lot_movement(
            'BASE_0L', 'KCP-MLG-DINOYO', '141100', 'NON_RIBAWI_TANGIBLE', 'IDR', 'UNIT', 0::smallint,
            'REDUCE_SALE', v_b_date, 1, NULL, 150000, 'SKU-CAR-L1', v_batch_1, NULL, 'v20-fifo-sr', 'm20'
        );
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%SELF_REDUX_ERROR%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_3a_FAIL: SelfReduxError not blocked!'; END IF;

    -- Short-selling ban (21 > 20 available)
    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_book_inventory_lot_movement(
            'BASE_0L', 'KCP-MLG-DINOYO', '141100', 'NON_RIBAWI_TANGIBLE', 'IDR', 'UNIT', 0::smallint,
            'REDUCE_SALE', v_b_date, 21, NULL, 3000000, NULL, NULL, NULL, 'v20-fifo-short', 'm20'
        );
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%SHORT_SELLING_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_3b_FAIL: short-selling allowed!'; END IF;

    -- FIFO sell 12 units for 1,600,001 proceeds -> consumes 10 from L1 (1,000,000) + 2 from L2 (240,000) = 1,240,000 cost
    SELECT accounting.fn_book_inventory_lot_movement(
        'BASE_0L', 'KCP-MLG-DINOYO', '141100', 'NON_RIBAWI_TANGIBLE', 'IDR', 'UNIT', 0::smallint,
        'REDUCE_SALE', v_b_date, 12, NULL, 1600001, NULL, NULL, NULL, 'v20-fifo-s1', 'm20', 'FIFO sale 12 units'
    ) INTO v_res;
    IF (v_res->>'total_cost_relieved_minor')::bigint <> 1240000 THEN
        RAISE EXCEPTION 'CHECK_3c_FAIL: FIFO expected cost relieved 1240000, got %', v_res->>'total_cost_relieved_minor';
    END IF;
    -- Hamilton proceeds sum MUST equal 1,600,001 exactly!
    SELECT SUM((x->>'proceeds_allocated_minor')::bigint) INTO v_sum
    FROM jsonb_array_elements(v_res->'allocations') x;
    IF v_sum <> 1600001 THEN
        RAISE EXCEPTION 'CHECK_3d_FAIL: Hamilton proceeds sum % <> 1600001', v_sum;
    END IF;

    -- Lock cost_booking_method once lots exist
    v_raised := FALSE;
    BEGIN
        UPDATE accounting.gl_accounts SET cost_booking_method = 'WEIGHTED_AVERAGE' WHERE id = v_inv_id;
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%COST_METHOD_LOCKED_AFTER_LOTS%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_3e_FAIL: changing cost_booking_method after lots allowed!'; END IF;

    -- CHECK 3f: LIFO/HIFO rejected by CHECK constraint
    v_raised := FALSE;
    BEGIN
        UPDATE accounting.gl_accounts SET cost_booking_method = 'LIFO' WHERE id = v_cash_id;
    EXCEPTION WHEN check_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_3f_FAIL: LIFO was not rejected!'; END IF;
    RAISE NOTICE 'PASS CHECK 3 (FIFO=1240000, Hamilton=1600001, short-sell/SelfRedux/LIFO/method-change all blocked)';

    -- ------------------------------------------------------------------------
    -- CHECK 4: WEIGHTED_AVERAGE final-unit penny sweep + SPECIFIC_ID + direct UPDATE block
    -- ------------------------------------------------------------------------
    -- Buy 3 units for 100 minor -> 33.333... each. Sell 1+1+1 -> remaining cost MUST be EXACTLY 0!
    PERFORM accounting.fn_book_inventory_lot_movement(
        'BASE_0L', 'KCP-MLG-DINOYO', '111100', 'SUKUK_CERTIFICATE', 'IDR', 'SHARE_UNIT', 0::smallint,
        'ACQUIRE', v_b_date, 3, 100, NULL, NULL, NULL, NULL, 'v20-wac-buy', 'm20'
    );
    PERFORM accounting.fn_book_inventory_lot_movement(
        'BASE_0L', 'KCP-MLG-DINOYO', '111100', 'SUKUK_CERTIFICATE', 'IDR', 'SHARE_UNIT', 0::smallint,
        'REDUCE_SALE', v_b_date, 1, NULL, 40, NULL, NULL, NULL, 'v20-wac-s1', 'm20'
    );
    PERFORM accounting.fn_book_inventory_lot_movement(
        'BASE_0L', 'KCP-MLG-DINOYO', '111100', 'SUKUK_CERTIFICATE', 'IDR', 'SHARE_UNIT', 0::smallint,
        'REDUCE_SALE', v_b_date, 1, NULL, 40, NULL, NULL, NULL, 'v20-wac-s2', 'm20'
    );
    PERFORM accounting.fn_book_inventory_lot_movement(
        'BASE_0L', 'KCP-MLG-DINOYO', '111100', 'SUKUK_CERTIFICATE', 'IDR', 'SHARE_UNIT', 0::smallint,
        'REDUCE_SALE', v_b_date, 1, NULL, 40, NULL, NULL, NULL, 'v20-wac-s3', 'm20'
    );
    SELECT remaining_cost_minor INTO v_sum
    FROM accounting.gl_inventory_cost_lots
    WHERE gl_account_id = v_sukuk_id AND office_code = 'KCP-MLG-DINOYO';
    IF v_sum <> 0 THEN RAISE EXCEPTION 'CHECK_4a_FAIL: WAC stranded cost % <> 0!', v_sum; END IF;

    -- SPECIFIC_ID requires explicit lot_ref_code; gold bullion 10g (10_000_000 scale 6) at cost 15,000,000.00 IDR
    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_book_inventory_lot_movement(
            'BASE_0L', 'HO-BULLION-01', '142100', 'GOLD_BULLION_24K', 'IDR', 'GRAM', 6::smallint,
            'ACQUIRE', v_b_date, 10000000, 1500000000, NULL, NULL, NULL, NULL, 'v20-spec-noref', 'm20'
        );
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%SPECIFIC_ID_REQUIRES_LOT_REF%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4b_FAIL: SPECIFIC_ID without lot_ref_code allowed!'; END IF;

    SELECT (accounting.fn_book_inventory_lot_movement(
        'BASE_0L', 'HO-BULLION-01', '142100', 'GOLD_BULLION_24K', 'IDR', 'GRAM', 6::smallint,
        'ACQUIRE', v_b_date, 10000000, 1500000000, NULL, 'ANTAM-BAR-2026-001', NULL, NULL, 'v20-gold-10g', 'm20'
    )->>'lot_id')::uuid INTO v_lot_gold;

    -- Direct UPDATE on gl_inventory_cost_lots MUST be blocked!
    v_raised := FALSE;
    BEGIN
        UPDATE accounting.gl_inventory_cost_lots SET remaining_cost_minor = 1 WHERE lot_id = v_lot_gold;
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%INV_LOT_DIRECT_UPDATE_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4c_FAIL: direct UPDATE on gl_inventory_cost_lots allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 4 (WAC 3->0 penny sweep=0, SPECIFIC_ID ref enforced, direct lot UPDATE blocked)';

    -- ------------------------------------------------------------------------
    -- CHECK 5: `gl_valuation_snapshots` (4-eyes, immutable, logical quote) + MtM view
    -- ------------------------------------------------------------------------
    SELECT quote_id INTO v_quote_id FROM market_intel.price_quotes
    WHERE asset_class_code = 'GOLD_BULLION_24K' AND quote_currency_code = 'IDR'
    ORDER BY quote_date DESC, quote_id DESC LIMIT 1;
    IF v_quote_id IS NULL THEN RAISE EXCEPTION 'CHECK_5a_FAIL: expected live GOLD_BULLION_24K IDR quote!'; END IF;

    -- Check live view calculation (10g * 1,550,000.00 IDR = 15,500,000.00 = 1,550,000,000 minor; cost = 1,500,000,000; gain = +50,000,000)
    SELECT market_value_minor, unrealized_gain_loss_minor INTO v_mv, v_ugl
    FROM reporting.v_inventory_lot_mtm_valuation
    WHERE lot_id = v_lot_gold;
    IF v_mv <> 1550000000 OR v_ugl <> 50000000 THEN
        RAISE EXCEPTION 'CHECK_5b_FAIL: MtM view expected mv=1550000000 ugl=50000000, got mv=% ugl=%', v_mv, v_ugl;
    END IF;

    -- Snapshot 4-eyes & immutability
    v_raised := FALSE;
    BEGIN
        INSERT INTO accounting.gl_valuation_snapshots (ledger_code, office_code, gl_account_id, asset_class_code, lot_id, valuation_date, price_quote_id, currency_code, qty_minor, carrying_cost_minor, market_value_minor, valuation_basis, maker_id, checker_id)
        VALUES ('BASE_0L', 'HO-BULLION-01', v_gold_id, 'GOLD_BULLION_24K', v_lot_gold, v_b_date, v_quote_id, 'IDR', 10000000, 1500000000, 1550000000, 'MARK_TO_MARKET_INFO', 'm20', 'm20');
    EXCEPTION WHEN check_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5c_FAIL: snapshot maker=checker allowed!'; END IF;

    INSERT INTO accounting.gl_valuation_snapshots (ledger_code, office_code, gl_account_id, asset_class_code, lot_id, valuation_date, price_quote_id, currency_code, qty_minor, carrying_cost_minor, market_value_minor, valuation_basis, maker_id, checker_id)
    VALUES ('BASE_0L', 'HO-BULLION-01', v_gold_id, 'GOLD_BULLION_24K', v_lot_gold, v_b_date, v_quote_id, 'IDR', 10000000, 1500000000, 1550000000, 'MARK_TO_MARKET_INFO', 'm20', 'c20')
    RETURNING snapshot_id INTO v_snap_id;

    v_raised := FALSE;
    BEGIN
        UPDATE accounting.gl_valuation_snapshots SET market_value_minor = 1600000000 WHERE snapshot_id = v_snap_id;
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%STRICTLY_APPEND_ONLY%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5d_FAIL: snapshot UPDATE allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 5 (MtM view 10g gold=1,550,000,000 / ugl=+50,000,000; 4-eyes & immutable snapshot OK)';

    -- ------------------------------------------------------------------------
    -- CHECK 6: `gl_balance_assertions` (0-tolerance leaf & ltree subtree)
    -- ------------------------------------------------------------------------
    -- At KCP-MLG-DINOYO as of v_b_date:
    --   CHECK 2 posted (v_b_date-1: 101100 +100, 121100 -100), (v_b_date: 101100 +100, 121100 -100),
    --   (v_b_date+31: excluded by as_of_date = v_b_date!).
    --   CHECK 3 posted (v_b_date: 101100 +1,000,000, 211100 -1,000,000).
    --   So as of v_b_date: 101100 = +1,000,200; 100000 Asset subtree = +1,000,000!
    SELECT accounting.fn_assert_gl_account_balance('BASE_0L', 'KCP-MLG-DINOYO', '101100', 'IDR', v_b_date, 1000200, 'aud20', FALSE) INTO v_res;
    IF v_res->>'assertion_status' <> 'PASS' THEN RAISE EXCEPTION 'CHECK_6a_FAIL: leaf assertion failed: %', v_res; END IF;

    -- ltree subtree assertion on 100000 (Asset header): 101100 (+1,000,200) + 121100 (-200) = +1,000,000!
    SELECT accounting.fn_assert_gl_account_balance('BASE_0L', 'KCP-MLG-DINOYO', '100000', 'IDR', v_b_date, 1000000, 'aud20', TRUE) INTO v_res;
    IF v_res->>'assertion_status' <> 'PASS' THEN RAISE EXCEPTION 'CHECK_6b_FAIL: subtree assertion failed: %', v_res; END IF;

    -- Off by 1 minor MUST fail under zero tolerance!
    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_assert_gl_account_balance('BASE_0L', 'KCP-MLG-DINOYO', '101100', 'IDR', v_b_date, 1000199, 'aud20', FALSE, NULL, 'off-by-1', TRUE);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%BALANCE_ASSERTION_FAILED%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_6c_FAIL: 1-minor variance allowed!'; END IF;

    -- Non-raising FAIL records audit row
    SELECT accounting.fn_assert_gl_account_balance('BASE_0L', 'KCP-MLG-DINOYO', '101100', 'IDR', v_b_date, 1000199, 'aud20', FALSE, NULL, 'audit-fail', FALSE) INTO v_res;
    IF v_res->>'assertion_status' <> 'FAIL' OR (v_res->>'variance_minor')::bigint <> 1 THEN
        RAISE EXCEPTION 'CHECK_6d_FAIL: audit FAIL row mismatch: %', v_res;
    END IF;
    RAISE NOTICE 'PASS CHECK 6 (0-tolerance balance assertions: leaf=1000200 PASS, ltree subtree=1000000 PASS, 1-minor FAIL, future excluded)';

    -- ------------------------------------------------------------------------
    -- CHECK 7: `gl_module_period_locks` + 4-eyes override + hard `gl_closures` supremacy
    -- ------------------------------------------------------------------------
    INSERT INTO accounting.gl_module_period_locks (office_code, source_module, locked_through_date, lock_reason, locked_by)
    VALUES ('KCP-MLG-SOETTA', 'FINANCING', v_b_date, 'Month-end Financing review', 'fin_ctrl');

    v_raised := FALSE;
    BEGIN
        INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
        VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'v20-mpl-blk', 'FINANCING', 'POSTED', 'm20', 'c20', 'Locked module test')
        RETURNING batch_id INTO v_batch_2;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
        VALUES (v_batch_2, 1, 'KCP-MLG-SOETTA', v_cash_id, 'IDR', 100, 100);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%MODULE_PERIOD_LOCKED%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_7a_FAIL: module period lock did not block FINANCING!'; END IF;

    -- Other module (`TREASURY`) at same branch & date stays OPEN!
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'v20-mpl-other-ok', 'TREASURY', 'POSTED', 'm20', 'c20', 'Unlocked module')
    RETURNING batch_id INTO v_batch_2;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES (v_batch_2, 1, 'KCP-MLG-SOETTA', v_cash_id, 'IDR', 100, 100),
           (v_batch_2, 2, 'KCP-MLG-SOETTA', v_wad_id,  'IDR', -100, -100);
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    -- Grant 4-eyes expiring override -> FINANCING allowed
    UPDATE accounting.gl_module_period_locks
    SET override_ticket_ref = 'CHG-2026-020',
        override_maker_id   = 'fin_mkr',
        override_checker_id = 'fin_chk',
        override_expires_at = clock_timestamp() + interval '4 hours',
        override_reason     = 'Late Murabaha settlement ticket'
    WHERE office_code = 'KCP-MLG-SOETTA' AND source_module = 'FINANCING';

    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'v20-mpl-ovr-ok', 'FINANCING', 'POSTED', 'm20', 'c20', 'Override unlocked')
    RETURNING batch_id INTO v_batch_2;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES (v_batch_2, 1, 'KCP-MLG-SOETTA', v_cash_id, 'IDR', 100, 100),
           (v_batch_2, 2, 'KCP-MLG-SOETTA', v_wad_id,  'IDR', -100, -100);
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    -- Hard `gl_closures` supremacy: override ticket CANNOT bypass hard closure!
    INSERT INTO accounting.gl_closures (office_code, closing_date, comments, created_by)
    VALUES ('KCP-MLG-SOETTA', v_b_date, 'Hard EOM close', 'cfo');

    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'v20-mpl-hard-blk', 'FINANCING', 'POSTED', 'm20', 'c20', 'Override vs hard close')
    RETURNING batch_id INTO v_batch_2;
    v_raised := FALSE;
    BEGIN
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
        VALUES (v_batch_2, 1, 'KCP-MLG-SOETTA', v_cash_id, 'IDR', 100, 100);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%ACCOUNTING_CLOSED%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_7b_FAIL: module override bypassed hard gl_closures!'; END IF;
    -- Dummy balanced line on non-closed office so deferred commit stays valid
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES (v_batch_2, 1, 'KCP-MLG-DINOYO', v_cash_id, 'IDR', 1, 1),
           (v_batch_2, 2, 'KCP-MLG-DINOYO', v_wad_id,  'IDR', -1, -1);
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;
    RAISE NOTICE 'PASS CHECK 7 (module lock blocks FINANCING, TREASURY open, 4-eyes override works, hard gl_closures supreme)';

    -- ------------------------------------------------------------------------
    -- CHECK 8: Dual-Basis P&L (ACCRUAL vs CASH) + Mudharabah Pool + 262100/721100 ban + Reversal Auto-Negation
    -- ------------------------------------------------------------------------
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, source_ref_id, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'v20-dual-accr', 'FINANCING', 'AKAD-MRB-20', 'POSTED', 'm20', 'c20', 'Accrual margin + direct expense')
    RETURNING batch_id INTO v_batch_accr;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code)
    VALUES
        (v_batch_accr, 1, 'KCP-MLG-KAWI', v_mur_id,     'IDR',  1000000,  1000000, 'DEPOSIT_POOL'),
        (v_batch_accr, 2, 'KCP-MLG-KAWI', v_mur_rev_id, 'IDR', -1000000, -1000000, 'DEPOSIT_POOL'),
        (v_batch_accr, 3, 'KCP-MLG-KAWI', v_exp_id,     'IDR',   200000,   200000, 'DEPOSIT_POOL'),
        (v_batch_accr, 4, 'KCP-MLG-KAWI', v_wad_id,     'IDR',  -200000,  -200000, 'DEPOSIT_POOL');
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    -- Collect 50% (1/2) -> Cash revenue = 500k, Cash expense = 100k
    SELECT accounting.fn_record_cash_realization(v_batch_accr, NULL, v_b_date, 1, 2, 'v20-cash-50', 'm20', '50% installment collected') INTO v_res;
    IF (v_res->>'events_created')::int <> 2 THEN RAISE EXCEPTION 'CHECK_8a_FAIL: expected 2 cash events, got %', v_res; END IF;

    -- Verify ACCRUAL vs CASH P&L
    SELECT display_amount_minor INTO v_sum FROM reporting.fn_report_profit_and_loss('BASE_0L', 'KCP-MLG-KAWI', v_b_date, v_b_date, 'ACCRUAL') WHERE gl_code = '511100';
    IF v_sum <> 1000000 THEN RAISE EXCEPTION 'CHECK_8b_FAIL: ACCRUAL rev expected 1000000, got %', v_sum; END IF;
    SELECT display_amount_minor INTO v_sum FROM reporting.fn_report_profit_and_loss('BASE_0L', 'KCP-MLG-KAWI', v_b_date, v_b_date, 'CASH') WHERE gl_code = '511100';
    IF v_sum <> 500000 THEN RAISE EXCEPTION 'CHECK_8c_FAIL: CASH rev expected 500000, got %', v_sum; END IF;

    -- Verify Mudharabah pool: REVENUE_SHARING = 500k, PROFIT_SHARING = 400k
    SELECT distributable_pool_minor INTO v_sum FROM reporting.fn_report_mudharabah_cash_pool('BASE_0L', 'KCP-MLG-KAWI', v_b_date, v_b_date, 'REVENUE_SHARING') WHERE currency_code = 'IDR';
    IF v_sum <> 500000 THEN RAISE EXCEPTION 'CHECK_8d_FAIL: Mudharabah REVENUE_SHARING expected 500000, got %', v_sum; END IF;
    SELECT distributable_pool_minor INTO v_sum FROM reporting.fn_report_mudharabah_cash_pool('BASE_0L', 'KCP-MLG-KAWI', v_b_date, v_b_date, 'PROFIT_SHARING') WHERE currency_code = 'IDR';
    IF v_sum <> 400000 THEN RAISE EXCEPTION 'CHECK_8e_FAIL: Mudharabah PROFIT_SHARING expected 400000, got %', v_sum; END IF;

    -- Ban SOCIAL_BAITUL_MAAL (262100) & CKPN (721100) from gl_cash_realization_events! (Separate batches per Fatwa 123/2018)
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'v20-ban-soc', 'TEST', 'POSTED', 'm20', 'c20', 'Social only test')
    RETURNING batch_id INTO v_batch_2;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code)
    VALUES
        (v_batch_2, 1, 'KCP-MLG-KAWI', v_cash_id,    'IDR',  10000,  10000, 'SOCIAL_FUND'),
        (v_batch_2, 2, 'KCP-MLG-KAWI', v_charity_id, 'IDR', -10000, -10000, 'SOCIAL_FUND');
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_record_cash_realization(v_batch_2, NULL, v_b_date, 1, 1, 'v20-cash-bad-soc', 'm20');
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%NO_ELIGIBLE_PL_LINES%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_8f1_FAIL: 262100 accepted into cash realization!'; END IF;

    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'v20-ban-ckpn', 'TEST', 'POSTED', 'm20', 'c20', 'CKPN only test')
    RETURNING batch_id INTO v_batch_2;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code)
    VALUES
        (v_batch_2, 1, 'KCP-MLG-KAWI', v_ckpn_id, 'IDR',  50000,  50000, 'OWN_EQUITY'),
        (v_batch_2, 2, 'KCP-MLG-KAWI', v_wad_id,  'IDR', -50000, -50000, 'OWN_EQUITY');
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_record_cash_realization(v_batch_2, NULL, v_b_date, 1, 1, 'v20-cash-bad-ckpn', 'm20');
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%NO_ELIGIBLE_PL_LINES%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_8f2_FAIL: 721100 accepted into cash realization!'; END IF;

    -- Auto-negation when accrual batch is reversed!
    PERFORM accounting.fn_reverse_gl_batch(v_batch_accr, 'v20-dual-accr-rev', 'm20', 'c20', 'Reverse accrual batch', TRUE);
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;
    SELECT COUNT(*) INTO v_cnt FROM accounting.gl_cash_realization_events WHERE accrual_batch_id = v_batch_accr AND event_kind = 'REVERSAL_NEGATE';
    IF v_cnt <> 2 THEN RAISE EXCEPTION 'CHECK_8g_FAIL: expected 2 REVERSAL_NEGATE events, got %', v_cnt; END IF;
    SELECT COALESCE(SUM(realized_amount_minor), 0)::bigint INTO v_sum FROM accounting.gl_cash_realization_events WHERE accrual_batch_id = v_batch_accr;
    IF v_sum <> 0 THEN RAISE EXCEPTION 'CHECK_8h_FAIL: net cash realization after reversal expected 0, got %', v_sum; END IF;
    RAISE NOTICE 'PASS CHECK 8 (Dual-Basis ACCRUAL=1M vs CASH=500k, Mudharabah 500k/400k, 262100/721100 excluded, auto-negate=0)';

    -- ------------------------------------------------------------------------
    -- CHECK 9: T24 Position (`831100`) & Equivalence (`831200`) Spot FX Settlement
    -- ------------------------------------------------------------------------
    -- Taqabudh violation (`value_date <> posting_date`) MUST be blocked!
    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_post_fcy_settlement_with_fx(
            'KCP-MLG-DINOYO', v_b_date, v_b_date + 2, 'BUY_FCY',
            '101100', 'USD', 100000, '101100', 'IDR', 1600000000, 1550000000,
            'OWN_EQUITY', 'FX-FWD-BAD', 'v20-fx-fwd', 'm20', 'c20'
        );
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%SHARF_TAQABUDH_VIOLATION%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_9a_FAIL: forward FX (value_date != posting_date) allowed!'; END IF;

    -- BUY USD gain (+500,000.00 IDR = 50,000,000 minor -> CR 524100)
    SELECT accounting.fn_post_fcy_settlement_with_fx(
        'KCP-MLG-DINOYO', v_b_date, v_b_date, 'BUY_FCY',
        '101100', 'USD', 100000, '101100', 'IDR', 1600000000, 1550000000,
        'OWN_EQUITY', 'FX-DEAL-GAIN-01', 'v20-fx-gain', 'm20', 'c20'
    ) INTO v_res;
    v_batch_fx_g := (v_res->>'batch_id')::bigint;
    IF v_res->>'fx_pnl_gl_code' <> '524100' OR (v_res->>'fx_pnl_minor')::bigint <> 50000000 THEN
        RAISE EXCEPTION 'CHECK_9b_FAIL: expected FX gain 524100 +50M, got %', v_res;
    END IF;

    -- SELL USD loss (-300,000.00 IDR = -30,000,000 minor -> DR 711400)
    SELECT accounting.fn_post_fcy_settlement_with_fx(
        'KCP-MLG-DINOYO', v_b_date, v_b_date, 'SELL_FCY',
        '101100', 'USD', 100000, '101100', 'IDR', 1600000000, 1570000000,
        'OWN_EQUITY', 'FX-DEAL-LOSS-01', 'v20-fx-loss', 'm20', 'c20'
    ) INTO v_res;
    v_batch_fx_l := (v_res->>'batch_id')::bigint;
    IF v_res->>'fx_pnl_gl_code' <> '711400' OR (v_res->>'fx_pnl_minor')::bigint <> -30000000 THEN
        RAISE EXCEPTION 'CHECK_9c_FAIL: expected FX loss 711400 -30M, got %', v_res;
    END IF;
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    -- Confirm 831100 (USD) nets to exact 0 and 831200 (IDR) nets to exact 0 across paired BUY+SELL!
    SELECT COALESCE(SUM(amount_minor), -1) INTO v_sum FROM accounting.gl_journal_lines WHERE batch_id IN (v_batch_fx_g, v_batch_fx_l) AND gl_account_id = v_fx_pos_id;
    IF v_sum <> 0 THEN RAISE EXCEPTION 'CHECK_9d_FAIL: 831100 FX Position did not net to 0 (got %)', v_sum; END IF;
    SELECT COALESCE(SUM(amount_minor), -1) INTO v_sum FROM accounting.gl_journal_lines WHERE batch_id IN (v_batch_fx_g, v_batch_fx_l) AND gl_account_id = v_fx_eq_id;
    IF v_sum <> 0 THEN RAISE EXCEPTION 'CHECK_9e_FAIL: 831200 FX Equivalence did not net to 0 (got %)', v_sum; END IF;
    RAISE NOTICE 'PASS CHECK 9 (T24 FX Sharf: Taqabudh gate, gain 524100 +50M, loss 711400 -30M, 831100/831200 net=0)';

    -- ------------------------------------------------------------------------
    -- CHECK 10: `fn_get_batch_impact_context` (Before->Delta->After) & `fn_get_journal_by_reference`
    -- ------------------------------------------------------------------------
    SELECT reporting.fn_get_batch_impact_context(v_batch_fx_l) INTO v_res;
    IF (v_res->>'batch_id')::bigint <> v_batch_fx_l OR jsonb_array_length(v_res->'impacts') <> 5 THEN
        RAISE EXCEPTION 'CHECK_10a_FAIL: unexpected batch context: %', v_res;
    END IF;
    -- Check 831100 USD impact: before = -100000 (from gain batch), delta = +100000, after = 0!
    SELECT (x->>'before_signed_minor')::bigint, (x->>'after_signed_minor')::bigint
    INTO v_sum, v_mv
    FROM jsonb_array_elements(v_res->'impacts') x
    WHERE x->>'gl_code' = '831100' AND x->>'currency_code' = 'USD';
    IF v_sum <> -100000 OR v_mv <> 0 THEN
        RAISE EXCEPTION 'CHECK_10b_FAIL: 831100 before->after expected -100000 -> 0, got % -> %', v_sum, v_mv;
    END IF;

    -- Inline journal drawer for AKAD-MRB-20 (includes original accrual + reversal!)
    SELECT reporting.fn_get_journal_by_reference('FINANCING', 'AKAD-MRB-20') INTO v_res;
    IF (v_res->>'batch_count')::int < 2 THEN
        RAISE EXCEPTION 'CHECK_10c_FAIL: expected >= 2 batches (orig + rev) for AKAD-MRB-20, got %', v_res;
    END IF;
    RAISE NOTICE 'PASS CHECK 10 (Before->Delta->After context 831100: -100k -> 0 & Inline Journal Drawer batches=%)', v_res->>'batch_count';

    -- ------------------------------------------------------------------------
    -- CHECK 11: `service_role` deferred commit WITHOUT RESET ROLE!
    --           (Verifies upgraded SECURITY DEFINER `fn_assert_gl_batch_balanced()`
    --            when `service_role` posts via RPC and commits without RESET ROLE)
    -- ------------------------------------------------------------------------
    SET LOCAL ROLE service_role;
    PERFORM accounting.fn_post_fcy_settlement_with_fx(
        'KCP-MLG-DINOYO', v_b_date, v_b_date, 'BUY_FCY',
        '101100', 'USD', 1000, '101100', 'IDR', 16000000, 15900000,
        'OWN_EQUITY', 'FX-SRV-DEF-20', 'v20-srv-def-ok', 'srv_m', 'srv_c', 'service_role RPC deferred commit'
    );
    SET CONSTRAINTS ALL IMMEDIATE;
    RESET ROLE;
    SET CONSTRAINTS ALL DEFERRED;
    RAISE NOTICE 'PASS CHECK 11 (service_role RPC deferred commit succeeded WITHOUT RESET ROLE — SECURITY DEFINER verified)';

    -- ------------------------------------------------------------------------
    -- CHECK 12: REAL `app_core_runtime` FORCE RLS across all 6 new tables + view + P&L RPC
    -- ------------------------------------------------------------------------
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES
        ('NIP-20-MKR', 'Maker 20',   'ID', 'KCP-MLG-DINOYO',  'ACTIVE', DATE '2028-01-01'),
        ('NIP-20-CHK', 'Checker 20', 'ID', 'HO-00',           'ACTIVE', DATE '2028-01-01'),
        ('NIP-20-MGR', 'Mgr 20',     'ID', 'KC-MLG-SUPRAPTO', 'ACTIVE', DATE '2028-01-01');
    SELECT staff_id INTO v_s_mkr FROM security_iam.staff WHERE employee_nip = 'NIP-20-MKR';
    SELECT staff_id INTO v_s_chk FROM security_iam.staff WHERE employee_nip = 'NIP-20-CHK';
    SELECT staff_id INTO v_s_mgr FROM security_iam.staff WHERE employee_nip = 'NIP-20-MGR';
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_mkr, 'u20_mkr') RETURNING user_id INTO v_u_mkr;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_chk, 'u20_chk') RETURNING user_id INTO v_u_chk;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_mgr, 'u20_mgr') RETURNING user_id INTO v_u_mgr;
    INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
    VALUES (v_u_mgr, v_s_mgr, 'BR_MGR', 'KC-MLG-SUPRAPTO', 'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_mkr, v_u_chk);
    INSERT INTO security_iam.user_permission_overrides (user_id, staff_id, effect, override_type, target_key, valid_period, reason_code, maker_user_id, checker_user_id)
    VALUES (v_u_mgr, v_s_mgr, 'DENY', 'OFFICE', 'KCP-MLG-SOETTA', tstzrange(now() - interval '1 hour', now() + interval '1 day', '[)'), 'COI_20', v_u_mkr, v_u_chk);

    SET LOCAL ROLE app_core_runtime;
    PERFORM set_config('app.user_id', v_u_mgr::TEXT, TRUE);
    PERFORM set_config('app.active_role', 'BR_MGR', TRUE);

    -- Denied office (`KCP-MLG-SOETTA`) & out-of-subtree (`HO-BULLION-01`) MUST return 0 rows!
    SELECT COUNT(*) INTO v_cnt FROM accounting.gl_module_period_locks WHERE office_code = 'KCP-MLG-SOETTA';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_12a_FAIL: denied gl_module_period_locks leaked %', v_cnt; END IF;
    SELECT COUNT(*) INTO v_cnt FROM accounting.gl_inventory_cost_lots WHERE office_code = 'HO-BULLION-01';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_12b_FAIL: out-of-subtree gl_inventory_cost_lots leaked %', v_cnt; END IF;
    SELECT COUNT(*) INTO v_cnt FROM accounting.gl_valuation_snapshots WHERE office_code = 'HO-BULLION-01';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_12c_FAIL: out-of-subtree gl_valuation_snapshots leaked %', v_cnt; END IF;
    SELECT COUNT(*) INTO v_cnt FROM reporting.v_inventory_lot_mtm_valuation WHERE office_code = 'HO-BULLION-01';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_12d_FAIL: MtM view leaked HO-BULLION-01!'; END IF;

    -- Allowed subtree (`KCP-MLG-DINOYO`) MUST be visible!
    SELECT COUNT(*) INTO v_cnt FROM accounting.gl_inventory_cost_lots WHERE office_code = 'KCP-MLG-DINOYO';
    IF v_cnt = 0 THEN RAISE EXCEPTION 'CHECK_12e_FAIL: Dinoyo lots unexpectedly empty!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM accounting.gl_inventory_lot_movements m JOIN accounting.gl_inventory_cost_lots l ON l.lot_id = m.lot_id WHERE l.office_code = 'KCP-MLG-DINOYO';
    IF v_cnt = 0 THEN RAISE EXCEPTION 'CHECK_12f_FAIL: Dinoyo lot movements unexpectedly empty!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM accounting.gl_balance_assertions WHERE office_code = 'KCP-MLG-DINOYO';
    IF v_cnt = 0 THEN RAISE EXCEPTION 'CHECK_12g_FAIL: Dinoyo balance assertions unexpectedly empty!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM accounting.gl_cash_realization_events WHERE office_code = 'KCP-MLG-KAWI';
    IF v_cnt = 0 THEN RAISE EXCEPTION 'CHECK_12h_FAIL: Kawi cash realizations unexpectedly empty!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM reporting.fn_report_profit_and_loss('BASE_0L', 'KCP-MLG-DINOYO', v_b_date, v_b_date, 'ACCRUAL');
    IF v_cnt = 0 THEN RAISE EXCEPTION 'CHECK_12i_FAIL: Dinoyo ACCRUAL P&L returned 0 rows under runtime!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM reporting.fn_report_profit_and_loss('BASE_0L', 'KCP-MLG-SOETTA', v_b_date, v_b_date, 'ACCRUAL');
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_12j_FAIL: denied Soetta P&L leaked % rows!', v_cnt; END IF;
    RESET ROLE;
    RAISE NOTICE 'PASS CHECK 12 (REAL app_core_runtime FORCE RLS across all 6 new tables + MtM view + Dual-Basis P&L RPC)';

    RAISE NOTICE '=== SLICE 020 VERIFY COMPLETE: 12/12 WAVE 2A-2 CHECKS PASSED ===';
END;
$$;

ROLLBACK;
