-- ============================================================================
-- VERIFICATION SUITE 003: Fiqh-Pure Atomic COA, 100% i18n/Handbook Parity,
--   3-Contract Gadai Emas (Qardh + Rahn OBS + Ijarah Fee),
--   Social Qardhul Hasan Firewall & Trilingual View Check
-- Safe to run repeatedly: all synthetic test rows roll back cleanly!
-- ============================================================================

DO $$
DECLARE
    v_total         INT;
    v_detail        INT;
    v_hb            INT;
    v_en            INT;
    v_ar            INT;
    v_id            INT;
    v_missing_dim   INT;
    v_purity_cnt    INT;
    v_tril_cnt      INT;
    v_batch_id      BIGINT;
    v_test_date     DATE := DATE '2026-12-24';

    v_cash_id       BIGINT;
    v_qardh_id      BIGINT;
    v_rahn_dr_id    BIGINT;
    v_rahn_cr_id    BIGINT;
    v_rahn_fee_id   BIGINT;
    v_social_qh_id  BIGINT;
    v_qh_pool_id    BIGINT;
    v_ckpn_exp_id   BIGINT;
    v_qard_bonus_ck INT;
BEGIN
    -- ------------------------------------------------------------------------
    -- CHECK 1: 100% Handbook & Trilingual Translation Completeness
    -- ------------------------------------------------------------------------
    SELECT COUNT(*), COUNT(*) FILTER (WHERE account_usage = 'DETAIL')
    INTO v_total, v_detail
    FROM accounting.gl_accounts;

    SELECT COUNT(*) INTO v_hb FROM accounting.gl_account_handbook;
    SELECT COUNT(*) INTO v_en FROM accounting.gl_account_translations WHERE lang_code = 'en';
    SELECT COUNT(*) INTO v_ar FROM accounting.gl_account_translations WHERE lang_code = 'ar';
    SELECT COUNT(*) INTO v_id FROM accounting.gl_account_translations WHERE lang_code = 'id';

    IF v_hb <> v_total OR v_en <> v_total OR v_ar <> v_total OR v_id <> v_total THEN
        RAISE EXCEPTION 'CHECK_1_FAILED: total=%, hb=%, en=%, ar=%, id=%', v_total, v_hb, v_en, v_ar, v_id;
    END IF;
    RAISE NOTICE 'PASS CHECK 1 (100%% handbook & EN/AR/ID coverage: % accounts x 3 langs = % translation rows)', v_total, v_total * 3;

    -- ------------------------------------------------------------------------
    -- CHECK 2: 100% `reporting.dim_gl_account` Parity with DETAIL accounts
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_missing_dim
    FROM accounting.gl_accounts a
    WHERE a.account_usage = 'DETAIL'
      AND NOT EXISTS (
          SELECT 1 FROM reporting.dim_gl_account d
          WHERE d.account_code = a.gl_code AND d.is_current = TRUE
      );
    IF v_missing_dim <> 0 THEN
        RAISE EXCEPTION 'CHECK_2_FAILED: % DETAIL accounts missing from reporting.dim_gl_account', v_missing_dim;
    END IF;
    RAISE NOTICE 'PASS CHECK 2 (100%% parity between accounting.gl_accounts DETAIL=% and reporting.dim_gl_account)', v_detail;

    -- ------------------------------------------------------------------------
    -- CHECK 3: Fiqh Contract Purity & Everyday Bank Ops Accounts Exist
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_purity_cnt
    FROM accounting.gl_accounts
    WHERE gl_code IN (
        '101200', '157100', '159200', '294100', '299200', -- 5 everyday clearing/transit/suspense
        '121100', '125100', '126100', '129100',           -- Murabaha / Mutajara / Tawarruq / BBA
        '122100', '122300', '122400', '127100', '127200', -- Istishna vs Salam
        '215100', '215200',                               -- Parallel Salam & Parallel Istishna
        '123100', '123200', '123500',                     -- Mudharabah / Musyarakah / MMQ
        '124100', '124200',                               -- Commercial Qardh vs Social Qardhul Hasan
        '131100', '132100', '133100',                     -- Operating Ijarah / IMBT / Multijasa
        '203300', '203400', '221200', '221300',           -- Omar's extra atomic splits
        '611800', '611900', '611950', '612300',           -- Sukuk profit splits + Tanazul top-up
        '263100', '263200', '915100', '925100', '521400', -- Cash Waqf + Rahn OBS + Rahn Ijarah Fee
        '916100', '926100'                                -- Wadiah Yad Amanah pure custody
    );
    IF v_purity_cnt <> 39 THEN
        RAISE EXCEPTION 'CHECK_3_FAILED: expected 39 key pure/ops accounts, found %', v_purity_cnt;
    END IF;

    -- Confirm 611200 no longer references Qard in its name!
    SELECT COUNT(*) INTO v_qard_bonus_ck
    FROM accounting.gl_accounts
    WHERE gl_code = '611200' AND (name ILIKE '%qard%');
    IF v_qard_bonus_ck <> 0 THEN
        RAISE EXCEPTION 'CHECK_3_FAILED: 611200 still mentions Qard!';
    END IF;
    RAISE NOTICE 'PASS CHECK 3 (39/39 Fiqh-pure & everyday ops accounts verified; Qard stripped from 611200)';

    -- ------------------------------------------------------------------------
    -- CHECK 4: Positive 3-Contract Gadai Emas / Ar-Rahnu Flow
    --   (a) Qardh loan DR 124100 / CR 101100
    --   (b) Rahn gold custody OBS DR 915100 / CR 925100
    --   (c) Ijarah safekeeping fee DR 101100 / CR 521400
    -- ------------------------------------------------------------------------
    SELECT id INTO v_cash_id     FROM accounting.gl_accounts WHERE gl_code = '101100';
    SELECT id INTO v_qardh_id    FROM accounting.gl_accounts WHERE gl_code = '124100';
    SELECT id INTO v_rahn_dr_id  FROM accounting.gl_accounts WHERE gl_code = '915100';
    SELECT id INTO v_rahn_cr_id  FROM accounting.gl_accounts WHERE gl_code = '925100';
    SELECT id INTO v_rahn_fee_id FROM accounting.gl_accounts WHERE gl_code = '521400';

    SET CONSTRAINTS ALL DEFERRED;
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_test_date, v_test_date, v_test_date, 'V03_RAHN_QARD', 'FINANCING', FALSE, 'pawn_m', 'pawn_c', 'Ar-Rahnu 3-contract: Qardh + Rahn OBS + Ijarah fee')
    RETURNING batch_id INTO v_batch_id;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES
        (v_batch_id, 1, 'KCP-MLG-DINOYO', v_qardh_id,    'IDR',  10000000,  10000000),
        (v_batch_id, 2, 'KCP-MLG-DINOYO', v_cash_id,     'IDR', -10000000, -10000000),
        (v_batch_id, 3, 'KCP-MLG-DINOYO', v_rahn_dr_id,  'IDR',  15000000,  15000000),
        (v_batch_id, 4, 'KCP-MLG-DINOYO', v_rahn_cr_id,  'IDR', -15000000, -15000000),
        (v_batch_id, 5, 'KCP-MLG-DINOYO', v_cash_id,     'IDR',    150000,    150000),
        (v_batch_id, 6, 'KCP-MLG-DINOYO', v_rahn_fee_id, 'IDR',   -150000,   -150000);
    SET CONSTRAINTS ALL IMMEDIATE;
    RAISE NOTICE 'PASS CHECK 4 (3-Contract Gadai Emas / Ar-Rahnu passed cleanly: Qardh + Rahn OBS + Ijarah Ujrah)';

    -- ------------------------------------------------------------------------
    -- CHECK 5: Social Qardhul Hasan Firewall (124200 vs 721100 BLOCKED; vs 262400 PASSES)
    -- ------------------------------------------------------------------------
    SELECT id INTO v_social_qh_id FROM accounting.gl_accounts WHERE gl_code = '124200';
    SELECT id INTO v_qh_pool_id   FROM accounting.gl_accounts WHERE gl_code = '262400';
    SELECT id INTO v_ckpn_exp_id  FROM accounting.gl_accounts WHERE gl_code = '721100';

    BEGIN
        SET CONSTRAINTS ALL DEFERRED;
        INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
        VALUES ('BASE_0L', v_test_date, v_test_date, v_test_date, 'V03_QH_BAD_WO', 'SOCIAL', FALSE, 'soc_m', 'soc_c', 'Forbidden social QH writeoff to commercial P&L')
        RETURNING batch_id INTO v_batch_id;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code)
        VALUES
            (v_batch_id, 1, 'HO-00', v_ckpn_exp_id,  'IDR',  2000000,  2000000, 'SOCIAL_FUND'),
            (v_batch_id, 2, 'HO-00', v_social_qh_id, 'IDR', -2000000, -2000000, 'SOCIAL_FUND');
        SET CONSTRAINTS ALL IMMEDIATE;
        RAISE EXCEPTION 'CHECK_5A_FAILED: social Qardhul Hasan hit commercial P&L!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%SHARIA_FUND_COMMINGLING_VIOLATION%' THEN RAISE; END IF;
    END;

    SET CONSTRAINTS ALL DEFERRED;
    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, is_manual, maker_id, checker_id, description)
    VALUES ('BASE_0L', v_test_date, v_test_date, v_test_date, 'V03_QH_OK_WO', 'SOCIAL', FALSE, 'soc_m', 'soc_c', 'Valid social QH writeoff from 262400 pool')
    RETURNING batch_id INTO v_batch_id;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code)
    VALUES
        (v_batch_id, 1, 'HO-00', v_qh_pool_id,   'IDR',  2000000,  2000000, 'SOCIAL_FUND'),
        (v_batch_id, 2, 'HO-00', v_social_qh_id, 'IDR', -2000000, -2000000, 'SOCIAL_FUND');
    SET CONSTRAINTS ALL IMMEDIATE;
    RAISE NOTICE 'PASS CHECK 5 (Social Qardhul Hasan firewall: 721100 BLOCKED, 262400 PASSED)';

    -- ------------------------------------------------------------------------
    -- CHECK 6: Trilingual View Populates Cleanly
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_tril_cnt
    FROM accounting.v_gl_accounts_trilingual
    WHERE gl_code IN ('121100', '125100', '126100', '127100', '133100', '263100', '915100')
      AND name_en IS NOT NULL
      AND name_ar IS NOT NULL
      AND name_id IS NOT NULL
      AND source_basis IS NOT NULL;
    IF v_tril_cnt <> 7 THEN
        RAISE EXCEPTION 'CHECK_6_FAILED: expected 7 complete trilingual view rows, got %', v_tril_cnt;
    END IF;
    RAISE NOTICE 'PASS CHECK 6 (v_gl_accounts_trilingual returned 7/7 complete EN/AR/ID/source rows)';

    -- Clean rollback so zero synthetic rows remain
    RAISE EXCEPTION 'CLEAN_ROLLBACK_OK';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'CLEAN_ROLLBACK_OK' THEN RAISE; END IF;
END;
$$;
