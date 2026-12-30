-- ============================================================================
-- VERIFICATION SUITE 020b: WAVE 2A-2 (`020`) RED-TEAM DOUBLE-SEAL (8 CHECKS)
-- Proves ALL 15 findings (`5 P0 + 5 P1 + 4 P2 + 1 P3`) from Carbon Audit
-- `dcb9e7a3` are closed with `0` new tables (`266` unchanged, `platform_ops=16`).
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
    v_rak_br_id   BIGINT;
    v_rak_ho_id   BIGINT;
    v_charity_id  BIGINT;
    v_fx_pos_id   BIGINT;
    v_fx_eq_id    BIGINT;
    v_fx_gain_id  BIGINT;
    v_gold_id     BIGINT;
    v_mur_rev_id  BIGINT;
    v_exp_id      BIGINT;
    v_sal_id      BIGINT;
    v_m_dist_id   BIGINT;
    v_tanazul_id  BIGINT;
    v_bull_g_id   BIGINT;
    v_mur_id      BIGINT;
    v_b1          BIGINT;
    v_b2          BIGINT;
    v_b_ext       BIGINT;
    v_b_rev       BIGINT;
    v_ln1         BIGINT;
    v_lot_gold    UUID;
    v_q_antam     BIGINT;
    v_q_oz        BIGINT;
    v_q_synth     BIGINT;
    v_snap1       UUID;
    v_res         JSONB;
    v_mv          BIGINT;
    v_pool_val    BIGINT;
    v_ppa         BOOLEAN;
    v_bdate_chk   DATE;
    v_s_mkr       UUID;
    v_s_chk       UUID;
    v_s_mgr       UUID;
    v_u_mkr       UUID;
    v_u_chk       UUID;
    v_u_mgr       UUID;
BEGIN
    SELECT ref_data.fn_current_business_date('ID') INTO v_b_date;
    SELECT id INTO v_cash_id    FROM accounting.gl_accounts WHERE gl_code = '101100';
    SELECT id INTO v_wad_id     FROM accounting.gl_accounts WHERE gl_code = '211100';
    SELECT id INTO v_rak_br_id  FROM accounting.gl_accounts WHERE gl_code = '811100';
    SELECT id INTO v_rak_ho_id  FROM accounting.gl_accounts WHERE gl_code = '821200';
    SELECT id INTO v_charity_id FROM accounting.gl_accounts WHERE gl_code = '262100';
    SELECT id INTO v_fx_pos_id  FROM accounting.gl_accounts WHERE gl_code = '831100';
    SELECT id INTO v_fx_eq_id   FROM accounting.gl_accounts WHERE gl_code = '831200';
    SELECT id INTO v_fx_gain_id FROM accounting.gl_accounts WHERE gl_code = '524100';
    SELECT id INTO v_gold_id    FROM accounting.gl_accounts WHERE gl_code = '142100';
    SELECT id INTO v_mur_id     FROM accounting.gl_accounts WHERE gl_code = '121100';
    SELECT id INTO v_mur_rev_id FROM accounting.gl_accounts WHERE gl_code = '511100';
    SELECT id INTO v_exp_id     FROM accounting.gl_accounts WHERE gl_code = '711200';
    SELECT id INTO v_sal_id     FROM accounting.gl_accounts WHERE gl_code = '711100';
    SELECT id INTO v_m_dist_id  FROM accounting.gl_accounts WHERE gl_code = '611100';
    SELECT id INTO v_tanazul_id FROM accounting.gl_accounts WHERE gl_code = '612300';
    SELECT id INTO v_bull_g_id  FROM accounting.gl_accounts WHERE gl_code = '524200';

    -- ------------------------------------------------------------------------
    -- CHECK 1 [P0-01]: Fatwa DSN-MUI 123/2018 blocks 262100 + 831100/831200 FX
    --                  while allowing 262100 + domestic RAK 811100/821200!
    -- ------------------------------------------------------------------------
    SET CONSTRAINTS ALL DEFERRED;
    v_raised := FALSE;
    BEGIN
        INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
        VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'v20b-fx-launder', 'TREASURY', 'POSTED', 'm20b', 'c20b', 'FX charity laundering attempt')
        RETURNING batch_id INTO v_b1;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code)
        VALUES
            (v_b1, 1, 'KCP-MLG-DINOYO', v_charity_id, 'USD',  100000,  1600000000, 'SOCIAL_FUND'),
            (v_b1, 2, 'KCP-MLG-DINOYO', v_fx_pos_id,  'USD', -100000, -1600000000, 'OWN_EQUITY'),
            (v_b1, 3, 'KCP-MLG-DINOYO', v_fx_eq_id,   'IDR',  10000000,  10000000, 'OWN_EQUITY'),
            (v_b1, 4, 'KCP-MLG-DINOYO', v_cash_id,    'IDR', -10000000, -10000000, 'OWN_EQUITY');
        SET CONSTRAINTS ALL IMMEDIATE;
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%SHARIA_FUND_COMMINGLING_VIOLATION%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    SET CONSTRAINTS ALL DEFERRED;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_1a_FAIL: 262100 + 831100/831200 FX laundering allowed!'; END IF;

    -- Domestic RAK (811100/821200) with 262100 MUST still pass!
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'v20b-rak-soc-ok', 'SOCIAL', 'POSTED', 'm20b', 'c20b', 'Valid domestic RAK charity remittance')
    RETURNING batch_id INTO v_b1;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, counterparty_office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code)
    VALUES
        (v_b1, 1, 'KCP-MLG-DINOYO', 'HO-00',          v_cash_id,    'IDR',  50000,  50000, 'SOCIAL_FUND'),
        (v_b1, 2, 'KCP-MLG-DINOYO', 'HO-00',          v_rak_br_id,  'IDR', -50000, -50000, 'SOCIAL_FUND'),
        (v_b1, 3, 'HO-00',          'KCP-MLG-DINOYO', v_rak_ho_id,  'IDR',  50000,  50000, 'SOCIAL_FUND'),
        (v_b1, 4, 'HO-00',          'KCP-MLG-DINOYO', v_charity_id, 'IDR', -50000, -50000, 'SOCIAL_FUND');
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;
    RAISE NOTICE 'PASS CHECK 1 [P0-01] (262100 + 831100/831200 FX blocked; domestic RAK 811100/821200 allowed)';

    -- ------------------------------------------------------------------------
    -- CHECK 2 [P0-02 + P1-05]: `INAU -> POSTED` Lock & Close Gate + Whitespace 4-Eyes
    -- ------------------------------------------------------------------------
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'v20b-inau-stage', 'FINANCING', 'INAU', 'm20b', 'Staged INAU batch')
    RETURNING batch_id INTO v_b1;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES
        (v_b1, 1, 'KCP-MLG-SOETTA', v_cash_id, 'IDR',  10000,  10000),
        (v_b1, 2, 'KCP-MLG-SOETTA', v_wad_id,  'IDR', -10000, -10000);
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    -- Whitespace self-approval on module period lock override MUST fail!
    v_raised := FALSE;
    BEGIN
        INSERT INTO accounting.gl_module_period_locks (office_code, source_module, locked_through_date, lock_reason, locked_by, override_ticket_ref, override_maker_id, override_checker_id, override_expires_at, override_reason)
        VALUES ('KCP-MLG-SOETTA', 'FINANCING', v_b_date, 'Lock 20b', 'ctrl', 'TKT-WS', 'mkr', 'mkr ', clock_timestamp() + interval '2 hours', 'Space spoof');
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%OVERRIDE_4EYES_REQUIRED%' OR SQLSTATE = '23514' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2a_FAIL: whitespace self-approval allowed on module lock!'; END IF;

    INSERT INTO accounting.gl_module_period_locks (office_code, source_module, locked_through_date, lock_reason, locked_by)
    VALUES ('KCP-MLG-SOETTA', 'FINANCING', v_b_date, 'Post-stage lock', 'ctrl');

    v_raised := FALSE;
    BEGIN
        UPDATE accounting.gl_journal_batches SET status = 'POSTED', checker_id = 'c20b' WHERE batch_id = v_b1;
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%MODULE_PERIOD_LOCKED%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2b_FAIL: INAU->POSTED bypassed module period lock!'; END IF;

    -- Release lock, then close account `211100` -> INAU->POSTED MUST fail with ACCOUNT_CLOSED!
    UPDATE accounting.gl_module_period_locks SET is_active = FALSE WHERE office_code = 'KCP-MLG-SOETTA' AND source_module = 'FINANCING';
    UPDATE accounting.gl_accounts SET closed_date = v_b_date - 1 WHERE id = v_wad_id;

    v_raised := FALSE;
    BEGIN
        UPDATE accounting.gl_journal_batches SET status = 'POSTED', checker_id = 'c20b' WHERE batch_id = v_b1;
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%ACCOUNT_CLOSED%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2c_FAIL: INAU->POSTED bypassed closed_date!'; END IF;
    UPDATE accounting.gl_accounts SET closed_date = NULL WHERE id = v_wad_id;
    RAISE NOTICE 'PASS CHECK 2 [P0-02 + P1-05] (INAU->POSTED blocked by post-stage lock & closed_date; whitespace 4-eyes blocked)';

    -- ------------------------------------------------------------------------
    -- CHECK 3 [P0-03 + P1-03 + P1-04 + P2-04b]: Cost Lots Unit/Scale, Sub-Penny,
    --                                           Direct INSERT Block, & GL Reversal Sync
    -- ------------------------------------------------------------------------
    -- 3a: WAC pool rejects unit/scale mismatch
    PERFORM accounting.fn_book_inventory_lot_movement(
        'BASE_0L', 'KCP-MLG-DINOYO', '111100', 'SUKUK_CERTIFICATE', 'IDR', 'GRAM', 6::smallint,
        'ACQUIRE', v_b_date, 1000000, 100000, NULL, 'WAC-UNIT-20B', NULL, NULL, 'v20b-wac-g', 'm20b'
    );
    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_book_inventory_lot_movement(
            'BASE_0L', 'KCP-MLG-DINOYO', '111100', 'SUKUK_CERTIFICATE', 'IDR', 'KG', 0::smallint,
            'ACQUIRE', v_b_date, 1, 100000, NULL, 'WAC-UNIT-20B', NULL, NULL, 'v20b-wac-kg', 'm20b'
        );
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%INV_LOT_UNIT_SCALE_MISMATCH%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_3a_FAIL: WAC allowed KG scale-0 into GRAM scale-6 pool!'; END IF;

    -- 3b: Sub-penny 3 units @ 1 minor -> sell 2 (cost=1, left 1@0) -> sell final 1 (cost=0!)
    PERFORM accounting.fn_book_inventory_lot_movement(
        'BASE_0L', 'KCP-MLG-SOETTA', '111100', 'SUKUK_CERTIFICATE', 'IDR', 'SHARE_UNIT', 0::smallint,
        'ACQUIRE', v_b_date, 3, 1, NULL, 'WAC-PENNY-20B', NULL, NULL, 'v20b-p-buy', 'm20b'
    );
    PERFORM accounting.fn_book_inventory_lot_movement(
        'BASE_0L', 'KCP-MLG-SOETTA', '111100', 'SUKUK_CERTIFICATE', 'IDR', 'SHARE_UNIT', 0::smallint,
        'REDUCE_SALE', v_b_date, 2, NULL, 2, 'WAC-PENNY-20B', NULL, NULL, 'v20b-p-s1', 'm20b'
    );
    PERFORM accounting.fn_book_inventory_lot_movement(
        'BASE_0L', 'KCP-MLG-SOETTA', '111100', 'SUKUK_CERTIFICATE', 'IDR', 'SHARE_UNIT', 0::smallint,
        'REDUCE_SALE', v_b_date, 1, NULL, 1, 'WAC-PENNY-20B', NULL, NULL, 'v20b-p-s2', 'm20b'
    );

    -- 3c: Idempotency conflict on altered qty
    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_book_inventory_lot_movement(
            'BASE_0L', 'KCP-MLG-SOETTA', '111100', 'SUKUK_CERTIFICATE', 'IDR', 'SHARE_UNIT', 0::smallint,
            'ACQUIRE', v_b_date, 99, 1, NULL, 'WAC-PENNY-20B', NULL, NULL, 'v20b-p-buy', 'm20b'
        );
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%IDEMPOTENCY_CONFLICT%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_3c_FAIL: altered replay did not raise IDEMPOTENCY_CONFLICT!'; END IF;

    -- 3d: Direct INSERT into gl_inventory_lot_movements BLOCKED!
    v_raised := FALSE;
    BEGIN
        INSERT INTO accounting.gl_inventory_lot_movements (lot_id, movement_type, movement_date, qty_delta_minor, cost_basis_delta_minor, qty_after_minor, cost_after_minor, maker_id, idempotency_key)
        SELECT lot_id, 'ACQUIRE', v_b_date, 1, 1, 1, 1, 'hacker', 'v20b-direct-mv'
        FROM accounting.gl_inventory_cost_lots WHERE lot_ref_code = 'WAC-PENNY-20B';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%INV_LOT_MOV_DIRECT_INSERT_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_3d_FAIL: direct INSERT into gl_inventory_lot_movements allowed!'; END IF;

    -- 3e: GL reversal sync (`ACQUIRE` consumed -> BLOCKED; `REDUCE_SALE` -> REVERSAL_RESTORE!)
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'v20b-lot-acq-b', 'TREASURY', 'POSTED', 'm20b', 'c20b', 'Gold acq')
    RETURNING batch_id INTO v_b1;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES (v_b1, 1, 'HO-BULLION-01', v_cash_id, 'IDR', 1500000000, 1500000000),
           (v_b1, 2, 'HO-BULLION-01', v_wad_id,  'IDR', -1500000000, -1500000000);
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'v20b-lot-red-b', 'TREASURY', 'POSTED', 'm20b', 'c20b', 'Gold sale')
    RETURNING batch_id INTO v_b2;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES (v_b2, 1, 'HO-BULLION-01', v_cash_id, 'IDR', 700000000, 700000000),
           (v_b2, 2, 'HO-BULLION-01', v_wad_id,  'IDR', -700000000, -700000000);
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    SELECT (accounting.fn_book_inventory_lot_movement(
        'BASE_0L', 'HO-BULLION-01', '142100', 'GOLD_BULLION_24K', 'IDR', 'GRAM', 6::smallint,
        'ACQUIRE', v_b_date, 10000000, 1500000000, NULL, 'ANTAM-20B-01', v_b1, NULL, 'v20b-g-acq', 'm20b'
    )->>'lot_id')::uuid INTO v_lot_gold;

    PERFORM accounting.fn_book_inventory_lot_movement(
        'BASE_0L', 'HO-BULLION-01', '142100', 'GOLD_BULLION_24K', 'IDR', 'GRAM', 6::smallint,
        'REDUCE_SALE', v_b_date, 4000000, NULL, 700000000, 'ANTAM-20B-01', v_b2, NULL, 'v20b-g-red', 'm20b'
    );

    -- Reversing ACQUIRE while 4g already sold MUST fail!
    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_reverse_gl_batch(v_b1, 'v20b-rev-acq-bad', 'm20b', 'c20b', 'Should fail', TRUE);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%INV_LOT_ALREADY_CONSUMED%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_3e1_FAIL: reversing consumed ACQUIRE lot allowed!'; END IF;

    -- Reversing REDUCE_SALE restores 4g cleanly back to 10g!
    PERFORM accounting.fn_reverse_gl_batch(v_b2, 'v20b-rev-red-ok', 'm20b', 'c20b', 'Restore sale', TRUE);
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;
    SELECT remaining_qty_minor INTO v_cnt FROM accounting.gl_inventory_cost_lots WHERE lot_id = v_lot_gold;
    IF v_cnt <> 10000000 THEN RAISE EXCEPTION 'CHECK_3e2_FAIL: expected 10g restored, got %', v_cnt; END IF;
    RAISE NOTICE 'PASS CHECK 3 [P0-03 + P1-03 + P1-04 + P2-04b] (WAC unit lock, sub-penny OK, direct INSERT blocked, GL reversal sync OK)';

    -- ------------------------------------------------------------------------
    -- CHECK 4 [P0-04 + P2-04a]: MtM Unit-Match + `DEMO_SYNTHETIC` Poisoning Block
    -- ------------------------------------------------------------------------
    SELECT quote_id INTO v_q_antam FROM market_intel.price_quotes
    WHERE source_code = 'ANTAM_GOLD_ID' AND asset_class_code = 'GOLD_BULLION_24K' AND priced_unit_code = 'GRAM'
    ORDER BY quote_date DESC, quote_id DESC LIMIT 1;

    INSERT INTO market_intel.price_quotes (source_code, asset_class_code, quote_currency_code, priced_unit_code, quote_side, price_minor, unit_scale_exponent, effective_ts, quote_date)
    VALUES
        ('ANTAM_GOLD_ID',        'GOLD_BULLION_24K', 'IDR', 'TROY_OZ', 'OFFICIAL_FIXING', 7500000000, 0, clock_timestamp() + interval '1 hour', v_b_date + 10),
        ('RANDA_DEMO_SYNTHETIC', 'GOLD_BULLION_24K', 'IDR', 'GRAM',    'OFFICIAL_FIXING',  999000000, 0, clock_timestamp() + interval '2 hours', v_b_date + 10);
    SELECT quote_id INTO v_q_oz    FROM market_intel.price_quotes WHERE source_code = 'ANTAM_GOLD_ID' AND priced_unit_code = 'TROY_OZ' ORDER BY quote_id DESC LIMIT 1;
    SELECT quote_id INTO v_q_synth FROM market_intel.price_quotes WHERE source_code = 'RANDA_DEMO_SYNTHETIC' AND priced_unit_code = 'GRAM' ORDER BY quote_id DESC LIMIT 1;

    -- Under postgres/service_role, view MUST ignore both TROY_OZ and DEMO_SYNTHETIC -> Antam GRAM 1,550,000,000!
    SELECT market_value_minor INTO v_mv FROM reporting.v_inventory_lot_mtm_valuation WHERE lot_id = v_lot_gold;
    IF v_mv <> 1550000000 THEN RAISE EXCEPTION 'CHECK_4a_FAIL: MtM view poisoned! Expected 1550000000, got %', v_mv; END IF;

    -- Snapshot rejects TROY_OZ mismatch & DEMO_SYNTHETIC & whitespace 4-eyes & double supersede
    v_raised := FALSE;
    BEGIN
        INSERT INTO accounting.gl_valuation_snapshots (ledger_code, office_code, gl_account_id, asset_class_code, lot_id, valuation_date, price_quote_id, currency_code, qty_minor, carrying_cost_minor, market_value_minor, valuation_basis, maker_id, checker_id)
        VALUES ('BASE_0L', 'HO-BULLION-01', v_gold_id, 'GOLD_BULLION_24K', v_lot_gold, v_b_date, v_q_oz, 'IDR', 10000000, 1500000000, 1550000000, 'MARK_TO_MARKET_INFO', 'm20b', 'c20b');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%PRICE_QUOTE_INVALID_OR_UNTRUSTED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4b_FAIL: TROY_OZ quote accepted for GRAM lot!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO accounting.gl_valuation_snapshots (ledger_code, office_code, gl_account_id, asset_class_code, lot_id, valuation_date, price_quote_id, currency_code, qty_minor, carrying_cost_minor, market_value_minor, valuation_basis, maker_id, checker_id)
        VALUES ('BASE_0L', 'HO-BULLION-01', v_gold_id, 'GOLD_BULLION_24K', v_lot_gold, v_b_date, v_q_synth, 'IDR', 10000000, 1500000000, 1550000000, 'MARK_TO_MARKET_INFO', 'm20b', 'c20b');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%PRICE_QUOTE_INVALID_OR_UNTRUSTED%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4c_FAIL: RANDA_DEMO_SYNTHETIC quote accepted!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO accounting.gl_valuation_snapshots (ledger_code, office_code, gl_account_id, asset_class_code, lot_id, valuation_date, price_quote_id, currency_code, qty_minor, carrying_cost_minor, market_value_minor, valuation_basis, maker_id, checker_id)
        VALUES ('BASE_0L', 'HO-BULLION-01', v_gold_id, 'GOLD_BULLION_24K', v_lot_gold, v_b_date, v_q_antam, 'IDR', 10000000, 1500000000, 1550000000, 'MARK_TO_MARKET_INFO', 'm20b', 'm20b ');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%VALUATION_4EYES_REQUIRED%' OR SQLSTATE = '23514' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4d_FAIL: whitespace self-approval accepted on snapshot!'; END IF;

    INSERT INTO accounting.gl_valuation_snapshots (ledger_code, office_code, gl_account_id, asset_class_code, lot_id, valuation_date, price_quote_id, currency_code, qty_minor, carrying_cost_minor, market_value_minor, valuation_basis, maker_id, checker_id)
    VALUES ('BASE_0L', 'HO-BULLION-01', v_gold_id, 'GOLD_BULLION_24K', v_lot_gold, v_b_date, v_q_antam, 'IDR', 10000000, 1500000000, 1550000000, 'MARK_TO_MARKET_INFO', 'm20b', 'c20b')
    RETURNING snapshot_id INTO v_snap1;

    -- Valid supersede #1 succeeds; duplicate supersede #2 fails!
    INSERT INTO accounting.gl_valuation_snapshots (ledger_code, office_code, gl_account_id, asset_class_code, lot_id, valuation_date, price_quote_id, currency_code, qty_minor, carrying_cost_minor, market_value_minor, valuation_basis, supersedes_snapshot_id, maker_id, checker_id)
    VALUES ('BASE_0L', 'HO-BULLION-01', v_gold_id, 'GOLD_BULLION_24K', v_lot_gold, v_b_date, v_q_antam, 'IDR', 10000000, 1500000000, 1550000000, 'MARK_TO_MARKET_INFO', v_snap1, 'm20b', 'c20b');
    v_raised := FALSE;
    BEGIN
        INSERT INTO accounting.gl_valuation_snapshots (ledger_code, office_code, gl_account_id, asset_class_code, lot_id, valuation_date, price_quote_id, currency_code, qty_minor, carrying_cost_minor, market_value_minor, valuation_basis, supersedes_snapshot_id, maker_id, checker_id)
        VALUES ('BASE_0L', 'HO-BULLION-01', v_gold_id, 'GOLD_BULLION_24K', v_lot_gold, v_b_date, v_q_antam, 'IDR', 10000000, 1500000000, 1550000000, 'MARK_TO_MARKET_INFO', v_snap1, 'm20b', 'c20b');
    EXCEPTION WHEN unique_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4e_FAIL: double supersede allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 4 [P0-04 + P2-04a] (MtM ignores TROY_OZ/DEMO_SYNTHETIC; snapshot unit/trust/4eyes/unique-supersede OK)';

    -- ------------------------------------------------------------------------
    -- CHECK 5 [P0-05 + P1-02]: Mudharabah Pool Ring-Fencing + Cash Realization Guards
    -- ------------------------------------------------------------------------
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'v20b-mudh-mix', 'FINANCING', 'POSTED', 'm20b', 'c20b', 'Mixed commercial + pool + attribution + bullion')
    RETURNING batch_id INTO v_b1;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code)
    VALUES
        (v_b1, 1, 'KCP-MLG-KAWI', v_mur_id,     'IDR',  1200000,  1200000, 'DEPOSIT_POOL'),
        (v_b1, 2, 'KCP-MLG-KAWI', v_mur_rev_id, 'IDR', -1000000, -1000000, 'DEPOSIT_POOL'),  -- INCLUDED (+1,000,000)
        (v_b1, 3, 'KCP-MLG-KAWI', v_exp_id,     'IDR',   200000,   200000, 'DEPOSIT_POOL'),  -- INCLUDED (-200,000)
        (v_b1, 4, 'KCP-MLG-KAWI', v_m_dist_id,  'IDR',   300000,   300000, 'DEPOSIT_POOL'),  -- EXCLUDED (EXPENSE_OR_ATTRIBUTION)
        (v_b1, 5, 'KCP-MLG-KAWI', v_tanazul_id, 'IDR',   100000,   100000, 'DEPOSIT_POOL'),  -- EXCLUDED (Tanazul)
        (v_b1, 6, 'KCP-MLG-KAWI', v_sal_id,     'IDR',   400000,   400000, 'OWN_EQUITY'),    -- EXCLUDED (OWN_EQUITY)
        (v_b1, 7, 'KCP-MLG-KAWI', v_fx_gain_id, 'IDR',  -500000,  -500000, 'OWN_EQUITY'),    -- EXCLUDED (OWN_EQUITY)
        (v_b1, 8, 'KCP-MLG-KAWI', v_bull_g_id,  'IDR',  -600000,  -600000, 'DEPOSIT_POOL'),  -- EXCLUDED (BULLION_ON_BS)
        (v_b1, 9, 'KCP-MLG-KAWI', v_wad_id,     'IDR',  -100000,  -100000, 'DEPOSIT_POOL');
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    SELECT accounting.fn_record_cash_realization(v_b1, NULL, v_b_date, 1, 1, 'v20b-mudh-cr', 'm20b') INTO v_res;
    IF (v_res->>'idempotent_replay')::boolean THEN RAISE EXCEPTION 'CHECK_5a_FAIL: first call marked replay!'; END IF;

    -- Idempotent replay succeeds cleanly without 23505
    SELECT accounting.fn_record_cash_realization(v_b1, NULL, v_b_date, 1, 1, 'v20b-mudh-cr', 'm20b') INTO v_res;
    IF NOT (v_res->>'idempotent_replay')::boolean THEN RAISE EXCEPTION 'CHECK_5b_FAIL: retry not marked idempotent_replay!'; END IF;

    -- Mudharabah PROFIT_SHARING MUST equal 1,000,000 - 200,000 = 800,000 ONLY!
    SELECT distributable_pool_minor INTO v_pool_val
    FROM reporting.fn_report_mudharabah_cash_pool('BASE_0L', 'KCP-MLG-KAWI', v_b_date, v_b_date, 'PROFIT_SHARING')
    WHERE currency_code = 'IDR';
    IF v_pool_val <> 800000 THEN
        RAISE EXCEPTION 'CHECK_5c_FAIL: Mudharabah PROFIT_SHARING expected 800000, got %', v_pool_val;
    END IF;

    -- Direct INSERT over-realization blocked by trigger guard
    SELECT line_id INTO v_ln1 FROM accounting.gl_journal_lines WHERE batch_id = v_b1 AND line_no = 2;
    v_raised := FALSE;
    BEGIN
        INSERT INTO accounting.gl_cash_realization_events (ledger_code, office_code, accrual_batch_id, accrual_line_id, gl_account_id, currency_code, fund_pool_code, event_kind, realization_date, realized_amount_minor, realized_lcy_minor, idempotency_key, maker_id)
        VALUES ('BASE_0L', 'KCP-MLG-KAWI', v_b1, v_ln1, v_mur_rev_id, 'IDR', 'DEPOSIT_POOL', 'COLLECT', v_b_date, -1, -1, 'v20b-over-real', 'hacker');
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%OVER_REALIZATION_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5d_FAIL: direct over-realization allowed!'; END IF;

    -- Realization against reversing batch MUST be blocked!
    SELECT accounting.fn_reverse_gl_batch(v_b1, 'v20b-mudh-rev', 'm20b', 'c20b', 'Rev for 5e', TRUE) INTO v_b_rev;
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;
    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_record_cash_realization(v_b_rev, NULL, v_b_date, 1, 1, 'v20b-rev-real-bad', 'm20b');
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%REVERSAL_BATCH_CASH_REALIZATION_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5e_FAIL: realization against reversing batch allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 5 [P0-05 + P1-02] (Mudharabah pool=800k ring-fenced, idempotent replay, over-realization & reversal-realization blocked)';

    -- ------------------------------------------------------------------------
    -- CHECK 6 [P1-01]: FX Legal-Entity Base Currency, `business_date`, & Idempotency
    -- ------------------------------------------------------------------------
    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_post_fcy_settlement_with_fx(
            'KCP-MLG-DINOYO', v_b_date - 5, v_b_date - 5, 'BUY_FCY',
            '101100', 'USD', 1000, '101100', 'SGD', 1350, 1300,
            'OWN_EQUITY', 'FX-BAD-LCY', 'v20b-fx-badlcy', 'm20b', 'c20b'
        );
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%FX_LCY_MISMATCH%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_6a_FAIL: SGD accepted as LCY at IDR branch!'; END IF;

    SELECT accounting.fn_post_fcy_settlement_with_fx(
        'KCP-MLG-DINOYO', v_b_date - 3, v_b_date - 3, 'BUY_FCY',
        '101100', 'USD', 1000, '101100', 'IDR', 16000000, 15900000,
        'OWN_EQUITY', 'FX-20B-IDEM', 'v20b-fx-idem', 'm20b', 'c20b'
    ) INTO v_res;
    SELECT business_date INTO v_bdate_chk FROM accounting.gl_journal_batches WHERE batch_id = (v_res->>'batch_id')::bigint;
    IF v_bdate_chk <> v_b_date THEN RAISE EXCEPTION 'CHECK_6b_FAIL: business_date % != authoritative %', v_bdate_chk, v_b_date; END IF;

    SELECT accounting.fn_post_fcy_settlement_with_fx(
        'KCP-MLG-DINOYO', v_b_date - 3, v_b_date - 3, 'BUY_FCY',
        '101100', 'USD', 1000, '101100', 'IDR', 16000000, 15900000,
        'OWN_EQUITY', 'FX-20B-IDEM', 'v20b-fx-idem', 'm20b', 'c20b'
    ) INTO v_res;
    IF NOT (v_res->>'idempotent_replay')::boolean THEN RAISE EXCEPTION 'CHECK_6c_FAIL: FX retry not marked idempotent_replay!'; END IF;
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;
    RAISE NOTICE 'PASS CHECK 6 [P1-01] (FX rejects wrong LCY, stamps authoritative business_date, replays idempotently)';

    -- ------------------------------------------------------------------------
    -- CHECK 7 [P2-02 + P2-03 + P3-01b]: HEADER guard, Journal Drawer overlays/reversals,
    --                                     INAU `before_signed_minor`, & soft-lock PPA flag
    -- ------------------------------------------------------------------------
    v_raised := FALSE;
    BEGIN
        PERFORM accounting.fn_assert_gl_account_balance('BASE_0L', 'KCP-MLG-DINOYO', '100000', 'IDR', v_b_date, 0, 'aud20b', FALSE);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%HEADER_ACCOUNT_REQUIRES_SUBTREE%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_7a_FAIL: HEADER balance assertion with subtree=FALSE allowed!'; END IF;

    -- Journal drawer: base + linked EXT_AAOIFI overlay with DIFFERENT source_ref_id + reversal!
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, source_ref_id, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date - 2, v_b_date - 2, v_b_date - 2, 'v20b-drw-base', 'FINANCING', 'REF-20B-ANCHOR', 'POSTED', 'm20b', 'c20b', 'Base batch')
    RETURNING batch_id INTO v_b1;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES (v_b1, 1, 'KCP-MLG-PASAR-BESAR', v_cash_id, 'IDR',  50000,  50000),
           (v_b1, 2, 'KCP-MLG-PASAR-BESAR', v_wad_id,  'IDR', -50000, -50000);
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, source_ref_id, status, maker_id, checker_id, parent_base_batch_id, description)
    VALUES ('EXT_AAOIFI', v_b_date - 2, v_b_date - 2, v_b_date - 2, 'v20b-drw-ext', 'OVERLAY', 'DIFF-REF-EXT', 'POSTED', 'm20b', 'c20b', v_b1, 'Overlay batch')
    RETURNING batch_id INTO v_b_ext;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES (v_b_ext, 1, 'KCP-MLG-PASAR-BESAR', v_mur_rev_id, 'IDR',  1000,  1000),
           (v_b_ext, 2, 'KCP-MLG-PASAR-BESAR', v_m_dist_id,  'IDR', -1000, -1000);
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    SELECT accounting.fn_reverse_gl_batch(v_b1, 'v20b-drw-rev', 'm20b', 'c20b', 'Forward soft-lock rev', FALSE) INTO v_b_rev;
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;
    SELECT prior_period_adjustment INTO v_ppa FROM accounting.gl_journal_batches WHERE batch_id = v_b_rev;
    IF NOT v_ppa THEN RAISE EXCEPTION 'CHECK_7b_FAIL: forward reversal out of prior date did not set prior_period_adjustment=TRUE!'; END IF;

    SELECT reporting.fn_get_journal_by_reference('FINANCING', 'REF-20B-ANCHOR') INTO v_res;
    IF (v_res->>'batch_count')::int <> 4 THEN
        RAISE EXCEPTION 'CHECK_7c_FAIL: expected 4 batches (base+ext+rev_base+rev_ext), got %', v_res->>'batch_count';
    END IF;

    -- INAU context includes same-day batch posted AFTER INAU creation!
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'v20b-inau-ctx', 'TEST', 'INAU', 'm20b', 'Draft before later post')
    RETURNING batch_id INTO v_b1;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES (v_b1, 1, 'KCP-MLG-PASAR-BESAR', v_cash_id, 'IDR',  500,  500),
           (v_b1, 2, 'KCP-MLG-PASAR-BESAR', v_wad_id,  'IDR', -500, -500);
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'v20b-later-post', 'TEST', 'POSTED', 'm20b', 'c20b', 'Posted after INAU draft')
    RETURNING batch_id INTO v_b2;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES (v_b2, 1, 'KCP-MLG-PASAR-BESAR', v_cash_id, 'IDR',  777,  777),
           (v_b2, 2, 'KCP-MLG-PASAR-BESAR', v_wad_id,  'IDR', -777, -777);
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;
    SELECT (x->>'before_signed_minor')::bigint INTO v_mv
    FROM jsonb_array_elements((reporting.fn_get_batch_impact_context(v_b1))->'impacts') x
    WHERE x->>'gl_code' = '101100';
    IF v_mv <> 777 THEN RAISE EXCEPTION 'CHECK_7d_FAIL: INAU before_signed_minor expected 777 (including later same-day post), got %', v_mv; END IF;
    RAISE NOTICE 'PASS CHECK 7 [P2-02 + P2-03 + P3-01b] (HEADER guard, drawer=4 batches, INAU before=777, soft-lock PPA=TRUE)';

    -- ------------------------------------------------------------------------
    -- CHECK 8 [P2-01]: RESTRICTIVE RLS Policies & Unchanged 266-Table Budget
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_cnt
    FROM pg_policies
    WHERE schemaname = 'accounting'
      AND permissive = 'RESTRICTIVE'
      AND policyname = 'p_restrict_active_actor'
      AND tablename IN ('gl_module_period_locks','gl_inventory_cost_lots','gl_inventory_lot_movements','gl_valuation_snapshots','gl_balance_assertions','gl_cash_realization_events','gl_journal_lines','gl_journal_batches');
    IF v_cnt <> 8 THEN RAISE EXCEPTION 'CHECK_8a_FAIL: expected 8 RESTRICTIVE active-actor policies, got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM pg_policies
    WHERE schemaname = 'accounting'
      AND permissive = 'RESTRICTIVE'
      AND policyname = 'p_restrict_deny_office'
      AND tablename IN ('gl_module_period_locks','gl_inventory_cost_lots','gl_valuation_snapshots','gl_balance_assertions','gl_cash_realization_events','gl_journal_lines');
    IF v_cnt <> 6 THEN RAISE EXCEPTION 'CHECK_8b_FAIL: expected 6 RESTRICTIVE deny-office policies, got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM information_schema.tables
    WHERE table_type = 'BASE TABLE'
      AND table_schema IN ('ref_data','party','accounting','doc_registry','security_iam','platform_ops','product_factory','collateral','trade_asset','origination','funding','financing','bullion','social_finance','cash_payment','treasury','reporting','market_intel');
    IF v_cnt <> 266 THEN RAISE EXCEPTION 'CHECK_8c_FAIL: expected 266 base tables (0 new in 020b), got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM information_schema.tables
    WHERE table_type = 'BASE TABLE' AND table_schema = 'platform_ops';
    IF v_cnt <> 16 THEN RAISE EXCEPTION 'CHECK_8d_FAIL: expected platform_ops = 16, got %', v_cnt; END IF;

    -- Also verify runtime MtM view ignores TROY_OZ & DEMO_SYNTHETIC
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-20B-M', 'M', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01'),
           ('NIP-20B-C', 'C', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01'),
           ('NIP-20B-G', 'G', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01');
    SELECT staff_id INTO v_s_mkr FROM security_iam.staff WHERE employee_nip = 'NIP-20B-M';
    SELECT staff_id INTO v_s_chk FROM security_iam.staff WHERE employee_nip = 'NIP-20B-C';
    SELECT staff_id INTO v_s_mgr FROM security_iam.staff WHERE employee_nip = 'NIP-20B-G';
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_mkr, 'u20b_m') RETURNING user_id INTO v_u_mkr;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_chk, 'u20b_c') RETURNING user_id INTO v_u_chk;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_mgr, 'u20b_g') RETURNING user_id INTO v_u_mgr;
    INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
    VALUES (v_u_mgr, v_s_mgr, 'BR_MGR', 'HO-00', 'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_mkr, v_u_chk);

    SET LOCAL ROLE app_core_runtime;
    PERFORM set_config('app.user_id', v_u_mgr::TEXT, TRUE);
    PERFORM set_config('app.active_role', 'BR_MGR', TRUE);
    SELECT market_value_minor INTO v_mv FROM reporting.v_inventory_lot_mtm_valuation WHERE lot_id = v_lot_gold;
    IF v_mv <> 1550000000 THEN RAISE EXCEPTION 'CHECK_8e_FAIL: runtime MtM view expected 1550000000, got %', v_mv; END IF;
    RESET ROLE;
    RAISE NOTICE 'PASS CHECK 8 [P2-01] (8 active-actor + 6 deny-office RESTRICTIVE policies, 266 tables, platform_ops=16, runtime MtM=1.55B)';

    RAISE NOTICE '=== SLICE 020b VERIFY COMPLETE: 8/8 WAVE 2A-2 DOUBLE-SEAL CHECKS PASSED ===';
END;
$$;

ROLLBACK;
