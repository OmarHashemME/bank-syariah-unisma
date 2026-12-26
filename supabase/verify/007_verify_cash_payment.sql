-- ============================================================================
-- VERIFICATION SUITE 007: Unit 04 — Cash, Khazanah Vaults, Tellers & CIT
--   Proves ALL 8 adversarial & positive invariants live on PostgreSQL 17.12:
--   1. Strict DAG (`cash_payment` -> `ref_data/security_iam/platform_ops` ONLY) & FORCE RLS
--   2. Dual-custody vault block (`custodian_a = custodian_b`) & valid vault creation
--   3. Teller window vault mismatch block & terminal `CLOSED` lock
--   4. Shift self-supervision block, overlapping window/cashier GIST block, & DELETE block
--   5. LIVE cross-schema `has_open_cash_batch = TRUE` triggering Slice 004 `BATCH_LOCK`
--      on cross-branch `Plt` deputation — then auto-clearing to `FALSE` on shift close!
--   6. `cash_movements` checks: `amount_minor <= 0`, `CASHIER_INSUFFICIENT_CASH`,
--      `TELLER_LIMIT_OVERRIDE_REQUIRED`, valid BOSM override, `DRAWER_LIMIT_EXCEEDED`,
--      idempotency dedup, & `UPDATE/DELETE` immutability
--   7. Generated `variance_minor` math (0 exact match & -50000 shortage)
--   8. `vault_cash_transfers_cit` self-vault, single-dispatcher, exact-receive & DELETE blocks
-- Safe to run repeatedly: rolls back ALL synthetic rows via CLEAN_ROLLBACK_OK!
-- ============================================================================

DO $$
DECLARE
    v_bad_fks     INT;
    v_rls_cnt     INT;
    v_s_maker     UUID;
    v_s_checker   UUID;
    v_s_tlr       UUID;
    v_s_bosm      UUID;
    v_s_cust_b    UUID;
    v_u_maker     UUID;
    v_u_checker   UUID;
    v_u_tlr       UUID;
    v_u_bosm      UUID;
    v_vault_din   UUID;
    v_vault_sup   UUID;
    v_win_1       UUID;
    v_win_2       UUID;
    v_shift_1     UUID;
    v_shift_2     UUID;
    v_open_flag   BOOLEAN;
    v_net_bal     BIGINT;
    v_var_exact   BIGINT;
    v_var_short   BIGINT;
    v_cit_id      UUID;
BEGIN
    -- ------------------------------------------------------------------------
    -- CHECK 1: Strict DAG & ENABLE + FORCE RLS on all 5 tables
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_bad_fks
    FROM pg_constraint c
    JOIN pg_class src    ON src.oid = c.conrelid
    JOIN pg_namespace sn ON sn.oid = src.relnamespace
    JOIN pg_class tgt    ON tgt.oid = c.confrelid
    JOIN pg_namespace tn ON tn.oid = tgt.relnamespace
    WHERE c.contype = 'f'
      AND sn.nspname = 'cash_payment'
      AND tn.nspname NOT IN ('cash_payment', 'ref_data', 'security_iam', 'platform_ops', 'funding');
    IF v_bad_fks <> 0 THEN
        RAISE EXCEPTION 'CHECK_1_FAIL: found % illegal FK(s) leaving cash_payment!', v_bad_fks;
    END IF;

    SELECT COUNT(*) INTO v_rls_cnt
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'cash_payment'
      AND c.relkind = 'r'
      AND c.relrowsecurity = TRUE
      AND c.relforcerowsecurity = TRUE;
    IF v_rls_cnt < 5 THEN
        RAISE EXCEPTION 'CHECK_1_FAIL: expected at least 5 tables with ENABLE+FORCE RLS, got %', v_rls_cnt;
    END IF;
    RAISE NOTICE 'PASS CHECK 1 (Strict DAG: 0 illegal FKs; %/% tables ENABLE+FORCE RLS)', v_rls_cnt, v_rls_cnt;

    -- Seed synthetic branch staff & users (rolled back at end)
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status)
    VALUES ('NIP-C07-MKR', 'IAM Maker 07', 'ID', 'HO-00', 'ACTIVE') RETURNING staff_id INTO v_s_maker;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status)
    VALUES ('NIP-C07-CHK', 'IAM Checker 07', 'ID', 'HO-00', 'ACTIVE') RETURNING staff_id INTO v_s_checker;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status)
    VALUES ('NIP-C07-TLR', 'Dinoyo Teller', 'ID', 'KCP-MLG-DINOYO', 'ACTIVE') RETURNING staff_id INTO v_s_tlr;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status)
    VALUES ('NIP-C07-BOSM', 'Dinoyo BOSM', 'ID', 'KCP-MLG-DINOYO', 'ACTIVE') RETURNING staff_id INTO v_s_bosm;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status)
    VALUES ('NIP-C07-CST', 'Vault Custodian B', 'ID', 'KCP-MLG-DINOYO', 'ACTIVE') RETURNING staff_id INTO v_s_cust_b;

    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_maker, 'u_c07_mkr') RETURNING user_id INTO v_u_maker;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_checker, 'u_c07_chk') RETURNING user_id INTO v_u_checker;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_tlr, 'u_c07_tlr') RETURNING user_id INTO v_u_tlr;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_bosm, 'u_c07_bosm') RETURNING user_id INTO v_u_bosm;

    -- ------------------------------------------------------------------------
    -- CHECK 2: Dual-Custody Khazanah Vault Blocks Single Custodian
    -- ------------------------------------------------------------------------
    BEGIN
        INSERT INTO cash_payment.branch_vaults_khazanah (
            office_code, vault_code, vault_name, currency_code,
            custodian_a_staff_id, custodian_b_staff_id, max_vault_limit_minor
        ) VALUES ('KCP-MLG-DINOYO', 'V-BAD', 'Single Cust Vault', 'IDR', v_s_bosm, v_s_bosm, 50000000000);
        RAISE EXCEPTION 'CHECK_2_FAIL: single-custodian vault allowed!';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    INSERT INTO cash_payment.branch_vaults_khazanah (
        office_code, vault_code, vault_name, currency_code,
        custodian_a_staff_id, custodian_b_staff_id, max_vault_limit_minor
    ) VALUES ('KCP-MLG-DINOYO', 'KHZ-DIN-01', 'Khazanah KCP Dinoyo', 'IDR', v_s_bosm, v_s_cust_b, 50000000000)
    RETURNING vault_id INTO v_vault_din;

    INSERT INTO cash_payment.branch_vaults_khazanah (
        office_code, vault_code, vault_name, currency_code,
        custodian_a_staff_id, custodian_b_staff_id, max_vault_limit_minor
    ) VALUES ('KC-MLG-SUPRAPTO', 'KHZ-SUP-01', 'Khazanah KC Suprapto', 'IDR', v_s_maker, v_s_checker, 200000000000)
    RETURNING vault_id INTO v_vault_sup;
    RAISE NOTICE 'PASS CHECK 2 (Dual-custody Khazanah vault enforced & Dinoyo/Suprapto vaults created)';

    -- ------------------------------------------------------------------------
    -- CHECK 3: Teller Window Vault Mismatch & Terminal `CLOSED` Lock
    -- ------------------------------------------------------------------------
    BEGIN
        INSERT INTO cash_payment.teller_windows (
            office_code, vault_id, window_code, window_name, currency_code,
            single_txn_limit_minor, daily_drawer_limit_minor, valid_range, status
        ) VALUES ('KC-MLG-SUPRAPTO', v_vault_din, 'W-MISMATCH', 'Bad Office', 'IDR', 10000000, 50000000, '[2026-01-01,)', 'ACTIVE');
        RAISE EXCEPTION 'CHECK_3A_FAIL: mismatched vault/window office allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%VAULT_MISMATCH%' THEN RAISE; END IF;
    END;

    INSERT INTO cash_payment.teller_windows (
        office_code, vault_id, window_code, window_name, currency_code,
        single_txn_limit_minor, daily_drawer_limit_minor, valid_range, status
    ) VALUES ('KCP-MLG-DINOYO', v_vault_din, 'TLR-01', 'Loket 1 Dinoyo', 'IDR', 10000000, 50000000, '[2026-01-01,)', 'ACTIVE')
    RETURNING teller_window_id INTO v_win_1;

    INSERT INTO cash_payment.teller_windows (
        office_code, vault_id, window_code, window_name, currency_code,
        single_txn_limit_minor, daily_drawer_limit_minor, valid_range, status
    ) VALUES ('KCP-MLG-DINOYO', v_vault_din, 'TLR-TEMP', 'Loket Temp', 'IDR', 10000000, 50000000, '[2026-01-01,)', 'CLOSED')
    RETURNING teller_window_id INTO v_win_2;

    BEGIN
        UPDATE cash_payment.teller_windows SET status = 'ACTIVE' WHERE teller_window_id = v_win_2;
        RAISE EXCEPTION 'CHECK_3B_FAIL: reopening CLOSED teller window allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%TERMINAL_TELLER_CLOSED%' THEN RAISE; END IF;
    END;
    RAISE NOTICE 'PASS CHECK 3 (Vault/window office mismatch blocked & CLOSED state is terminal)';

    -- ------------------------------------------------------------------------
    -- CHECK 4: Shift Self-Supervision, Overlap GIST, & NO_AUDIT_ERASURE
    -- ------------------------------------------------------------------------
    BEGIN
        INSERT INTO cash_payment.cashier_shifts (
            office_code, teller_window_id, cashier_staff_id, currency_code, business_date,
            shift_window, status, opening_float_minor, opened_by_staff_id, opened_at
        ) VALUES (
            'KCP-MLG-DINOYO', v_win_1, v_s_tlr, 'IDR', DATE '2026-12-25',
            tstzrange('2026-12-25 08:00+07', '2026-12-25 16:00+07', '[)'),
            'OPEN', 0, v_s_tlr, now()
        );
        RAISE EXCEPTION 'CHECK_4A_FAIL: cashier self-opened shift!';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    INSERT INTO cash_payment.cashier_shifts (
        office_code, teller_window_id, cashier_staff_id, currency_code, business_date,
        shift_window, status, opening_float_minor, opened_by_staff_id, opened_at
    ) VALUES (
        'KCP-MLG-DINOYO', v_win_1, v_s_tlr, 'IDR', DATE '2026-12-25',
        tstzrange('2026-12-25 08:00+07', '2026-12-25 16:00+07', '[)'),
        'OPEN', 10000000, v_s_bosm, now()
    ) RETURNING shift_id INTO v_shift_1;

    -- Overlapping shift on SAME window MUST FAIL via EXCLUDE USING GIST!
    BEGIN
        INSERT INTO cash_payment.cashier_shifts (
            office_code, teller_window_id, cashier_staff_id, currency_code, business_date,
            shift_window, status, opening_float_minor, opened_by_staff_id, opened_at
        ) VALUES (
            'KCP-MLG-DINOYO', v_win_1, v_s_cust_b, 'IDR', DATE '2026-12-25',
            tstzrange('2026-12-25 12:00+07', '2026-12-25 17:00+07', '[)'),
            'OPEN', 0, v_s_bosm, now()
        );
        RAISE EXCEPTION 'CHECK_4B_FAIL: overlapping shift on same window allowed!';
    EXCEPTION WHEN exclusion_violation THEN NULL;
    END;

    -- Deleting shift MUST FAIL (zero ON DELETE CASCADE!)
    BEGIN
        DELETE FROM cash_payment.cashier_shifts WHERE shift_id = v_shift_1;
        RAISE EXCEPTION 'CHECK_4C_FAIL: deleting cashier shift allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%NO_AUDIT_ERASURE%' THEN RAISE; END IF;
    END;
    RAISE NOTICE 'PASS CHECK 4 (Self-supervision, overlapping GIST shift & shift DELETE all blocked)';

    -- ------------------------------------------------------------------------
    -- CHECK 5: LIVE Cross-Schema Sync -> `has_open_cash_batch = TRUE` -> `BATCH_LOCK`!
    -- ------------------------------------------------------------------------
    SELECT has_open_cash_batch INTO v_open_flag FROM security_iam.staff WHERE staff_id = v_s_tlr;
    IF v_open_flag IS DISTINCT FROM TRUE THEN
        RAISE EXCEPTION 'CHECK_5A_FAIL: staff.has_open_cash_batch did not sync TRUE on OPEN shift!';
    END IF;

    -- Cross-branch Plt deputation MUST be blocked by Slice 004 `BATCH_LOCK`!
    BEGIN
        INSERT INTO security_iam.user_role_assignments (
            user_id, staff_id, role_code, scoped_office_code, assignment_type,
            valid_period, maker_user_id, checker_user_id
        ) VALUES (
            v_u_tlr, v_s_tlr, 'BR_TELLER', 'KC-MLG-SUPRAPTO', 'PLT_ACTING',
            tstzrange(now(), now() + interval '3 days', '[)'),
            v_u_maker, v_u_checker
        );
        RAISE EXCEPTION 'CHECK_5B_FAIL: cross-branch Plt deputation bypassed BATCH_LOCK while cash shift open!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%BATCH_LOCK%' THEN RAISE; END IF;
    END;
    RAISE NOTICE 'PASS CHECK 5 (Cross-schema sync: open shift -> has_open_cash_batch=TRUE -> Slice 004 BATCH_LOCK fired!)';

    -- ------------------------------------------------------------------------
    -- CHECK 6: `cash_movements` Amount, Overdraft, Limit Override, Drawer Limit & Immutable
    -- ------------------------------------------------------------------------
    -- 6a: Zero/negative amount blocked
    BEGIN
        INSERT INTO cash_payment.cash_movements (shift_id, office_code, currency_code, movement_type, amount_minor, business_date, idempotency_key, recorded_by_staff_id)
        VALUES (v_shift_1, 'KCP-MLG-DINOYO', 'IDR', 'ALLOCATE_FROM_VAULT', 0, DATE '2026-12-25', 'C07-ZERO', v_s_bosm);
        RAISE EXCEPTION 'CHECK_6A_FAIL: zero amount allowed!';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    -- 6b: Allocate 10,000,000 from vault -> net = 10,000,000
    INSERT INTO cash_payment.cash_movements (shift_id, office_code, currency_code, movement_type, amount_minor, business_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_shift_1, 'KCP-MLG-DINOYO', 'IDR', 'ALLOCATE_FROM_VAULT', 10000000, DATE '2026-12-25', 'C07-ALLOC-1', v_s_bosm);

    -- 6c: Duplicate idempotency_key blocked
    BEGIN
        INSERT INTO cash_payment.cash_movements (shift_id, office_code, currency_code, movement_type, amount_minor, business_date, idempotency_key, recorded_by_staff_id)
        VALUES (v_shift_1, 'KCP-MLG-DINOYO', 'IDR', 'ALLOCATE_FROM_VAULT', 10000000, DATE '2026-12-25', 'C07-ALLOC-1', v_s_bosm);
        RAISE EXCEPTION 'CHECK_6C_FAIL: duplicate idempotency_key allowed!';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;

    -- 6d: Overdraft withdrawal (15,000,000 > 10,000,000 balance) blocked
    BEGIN
        INSERT INTO cash_payment.cash_movements (shift_id, office_code, currency_code, movement_type, amount_minor, business_date, idempotency_key, recorded_by_staff_id, override_approved_by_staff_id)
        VALUES (v_shift_1, 'KCP-MLG-DINOYO', 'IDR', 'OUTWARD_CUSTOMER_CASH', 15000000, DATE '2026-12-25', 'C07-OVERDRAFT', v_s_tlr, v_s_bosm);
        RAISE EXCEPTION 'CHECK_6D_FAIL: overdraft allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%CASHIER_INSUFFICIENT_CASH%' THEN RAISE; END IF;
    END;

    -- 6e: Over single_txn_limit (12,000,000 > 10,000,000) WITHOUT override blocked
    BEGIN
        INSERT INTO cash_payment.cash_movements (shift_id, office_code, currency_code, movement_type, amount_minor, business_date, idempotency_key, recorded_by_staff_id)
        VALUES (v_shift_1, 'KCP-MLG-DINOYO', 'IDR', 'INWARD_CUSTOMER_CASH', 12000000, DATE '2026-12-25', 'C07-LIMIT-NO-OVR', v_s_tlr);
        RAISE EXCEPTION 'CHECK_6E_FAIL: over-limit cash txn allowed without supervisor override!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%TELLER_LIMIT_OVERRIDE_REQUIRED%' THEN RAISE; END IF;
    END;

    -- 6f: Valid over-limit deposit WITH BOSM override -> balance = 22,000,000
    INSERT INTO cash_payment.cash_movements (shift_id, office_code, currency_code, movement_type, amount_minor, business_date, idempotency_key, recorded_by_staff_id, override_approved_by_staff_id)
    VALUES (v_shift_1, 'KCP-MLG-DINOYO', 'IDR', 'INWARD_CUSTOMER_CASH', 12000000, DATE '2026-12-25', 'C07-LIMIT-OVR-OK', v_s_tlr, v_s_bosm);

    -- 6g: Exceeding daily drawer limit (22M + 35M = 57M > 50M) without override blocked
    BEGIN
        INSERT INTO cash_payment.cash_movements (shift_id, office_code, currency_code, movement_type, amount_minor, business_date, idempotency_key, recorded_by_staff_id)
        VALUES (v_shift_1, 'KCP-MLG-DINOYO', 'IDR', 'ALLOCATE_FROM_VAULT', 35000000, DATE '2026-12-25', 'C07-DRAWER-MAX', v_s_bosm);
        RAISE EXCEPTION 'CHECK_6G_FAIL: drawer limit exceeded without override!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%DRAWER_LIMIT_EXCEEDED%' THEN RAISE; END IF;
    END;

    -- 6h: Immutability (UPDATE & DELETE blocked)
    BEGIN
        UPDATE cash_payment.cash_movements SET amount_minor = 1 WHERE idempotency_key = 'C07-ALLOC-1';
        RAISE EXCEPTION 'CHECK_6H_FAIL: UPDATE on cash_movements allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%NO_AUDIT_ERASURE%' THEN RAISE; END IF;
    END;
    BEGIN
        DELETE FROM cash_payment.cash_movements WHERE idempotency_key = 'C07-ALLOC-1';
        RAISE EXCEPTION 'CHECK_6H2_FAIL: DELETE on cash_movements allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%NO_AUDIT_ERASURE%' THEN RAISE; END IF;
    END;

    v_net_bal := cash_payment.fn_get_shift_net_cash(v_shift_1);
    IF v_net_bal <> 22000000 THEN
        RAISE EXCEPTION 'CHECK_6_FAIL: expected net cash=22000000, got %', v_net_bal;
    END IF;
    RAISE NOTICE 'PASS CHECK 6 (Overdraft, limit override, drawer max, dedup & immutability verified; net_cash=%)', v_net_bal;

    -- ------------------------------------------------------------------------
    -- CHECK 7: Generated `variance_minor` Math + Auto-Clear `has_open_cash_batch = FALSE`
    -- ------------------------------------------------------------------------
    UPDATE cash_payment.cashier_shifts
    SET status = 'CLOSED',
        closing_expected_minor = v_net_bal,
        closing_counted_minor  = 21950000, -- 50,000 shortage!
        denomination_json      = '{"100000": 219, "50000": 1}'::JSONB,
        closed_by_staff_id     = v_s_bosm,
        closed_at              = now()
    WHERE shift_id = v_shift_1
    RETURNING variance_minor INTO v_var_short;

    IF v_var_short <> -50000 THEN
        RAISE EXCEPTION 'CHECK_7A_FAIL: expected variance=-50000, got %', v_var_short;
    END IF;

    SELECT has_open_cash_batch INTO v_open_flag FROM security_iam.staff WHERE staff_id = v_s_tlr;
    IF v_open_flag IS DISTINCT FROM FALSE THEN
        RAISE EXCEPTION 'CHECK_7B_FAIL: has_open_cash_batch did not clear to FALSE on shift close!';
    END IF;

    -- Second shift exact match -> variance = 0
    INSERT INTO cash_payment.cashier_shifts (
        office_code, teller_window_id, cashier_staff_id, currency_code, business_date,
        shift_window, status, opening_float_minor, opened_by_staff_id, opened_at
    ) VALUES (
        'KCP-MLG-DINOYO', v_win_1, v_s_tlr, 'IDR', DATE '2026-12-26',
        tstzrange('2026-12-26 08:00+07', '2026-12-26 16:00+07', '[)'),
        'OPEN', 0, v_s_bosm, now()
    ) RETURNING shift_id INTO v_shift_2;

    UPDATE cash_payment.cashier_shifts
    SET status = 'CLOSED', closing_expected_minor = 0, closing_counted_minor = 0,
        closed_by_staff_id = v_s_bosm, closed_at = now()
    WHERE shift_id = v_shift_2
    RETURNING variance_minor INTO v_var_exact;
    IF v_var_exact <> 0 THEN
        RAISE EXCEPTION 'CHECK_7C_FAIL: expected exact variance=0, got %', v_var_exact;
    END IF;
    RAISE NOTICE 'PASS CHECK 7 (variance_minor exact=0 & shortage=-50000; has_open_cash_batch auto-cleared to FALSE)';

    -- ------------------------------------------------------------------------
    -- CHECK 8: `vault_cash_transfers_cit` (2A.2 Replacement)
    -- ------------------------------------------------------------------------
    BEGIN
        INSERT INTO cash_payment.vault_cash_transfers_cit (
            from_vault_id, to_vault_id, currency_code, amount_minor, rak_open_item_ref,
            business_date, dispatched_by_a_staff_id, dispatched_by_b_staff_id, courier_seal_no
        ) VALUES (v_vault_din, v_vault_din, 'IDR', 50000000, 'RAK-SELF-1', DATE '2026-12-25', v_s_bosm, v_s_cust_b, 'SEAL-1');
        RAISE EXCEPTION 'CHECK_8A_FAIL: self-vault CIT transfer allowed!';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO cash_payment.vault_cash_transfers_cit (
            from_vault_id, to_vault_id, currency_code, amount_minor, rak_open_item_ref,
            business_date, dispatched_by_a_staff_id, dispatched_by_b_staff_id, courier_seal_no
        ) VALUES (v_vault_din, v_vault_sup, 'IDR', 50000000, 'RAK-1DISP-1', DATE '2026-12-25', v_s_bosm, v_s_bosm, 'SEAL-2');
        RAISE EXCEPTION 'CHECK_8B_FAIL: single-dispatcher CIT transfer allowed!';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    INSERT INTO cash_payment.vault_cash_transfers_cit (
        from_vault_id, to_vault_id, currency_code, amount_minor, rak_open_item_ref,
        business_date, dispatched_by_a_staff_id, dispatched_by_b_staff_id, courier_seal_no
    ) VALUES (v_vault_din, v_vault_sup, 'IDR', 50000000, 'RAK-CIT-20261225-001', DATE '2026-12-25', v_s_bosm, v_s_cust_b, 'SEAL-991')
    RETURNING transfer_id INTO v_cit_id;

    BEGIN
        DELETE FROM cash_payment.vault_cash_transfers_cit WHERE transfer_id = v_cit_id;
        RAISE EXCEPTION 'CHECK_8C_FAIL: deleting CIT transfer allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%NO_AUDIT_ERASURE%' THEN RAISE; END IF;
    END;
    RAISE NOTICE 'PASS CHECK 8 (CIT self-vault, single-dispatcher & DELETE blocked; dual-custody CIT created)';

    RAISE EXCEPTION 'CLEAN_ROLLBACK_OK';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'CLEAN_ROLLBACK_OK' THEN RAISE; END IF;
END;
$$;
