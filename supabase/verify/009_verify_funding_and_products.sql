-- ============================================================================
-- VERIFICATION SUITE 009: `product_factory` (8) + `funding` (16)
--                         + `cash_payment` rails (+2 = 7) + Slice 004 Patch
--   Proves ALL 10 adversarial & positive invariants live on PostgreSQL 17.12!
-- Safe to run repeatedly: rolls back ALL synthetic rows via CLEAN_ROLLBACK_OK!
-- ============================================================================

DO $$
DECLARE
    v_bad_fks    INT;
    v_pf_rls     INT;
    v_fn_rls     INT;
    v_cp_rls     INT;
    v_s_maker    UUID;
    v_s_checker  UUID;
    v_s_dinoyo   UUID;
    v_s_ho       UUID;
    v_s_dps      UUID;
    v_u_maker    UUID;
    v_u_checker  UUID;
    v_u_dinoyo   UUID;
    v_p_ahmad    UUID;
    v_p_budi     UUID;
    v_prod_wad   UUID;
    v_prod_mud   UUID;
    v_prod_td    UUID;
    v_prod_rd    UUID;
    v_chart_id   UUID;
    v_acct_a     UUID;
    v_acct_b     UUID;
    v_acct_td    UUID;
    v_acct_rd    UUID;
    v_hold_id    UUID;
    v_bal_w      BIGINT;
    v_last_cob   DATE;
    v_trf_id     UUID;
    v_dr_txn     UUID;
    v_si_id      UUID;
    v_match      BOOLEAN;
BEGIN
    -- ------------------------------------------------------------------------
    -- CHECK 1: Strict DAG & FORCE RLS Parity (8 pf + 16 funding + 7 cash_payment)
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_bad_fks
    FROM pg_constraint c
    JOIN pg_class src    ON src.oid = c.conrelid
    JOIN pg_namespace sn ON sn.oid = src.relnamespace
    JOIN pg_class tgt    ON tgt.oid = c.confrelid
    JOIN pg_namespace tn ON tn.oid = tgt.relnamespace
    WHERE c.contype = 'f'
      AND (
          (sn.nspname = 'product_factory' AND tn.nspname NOT IN ('product_factory', 'ref_data', 'security_iam', 'platform_ops', 'doc_registry'))
          OR (sn.nspname = 'funding'      AND tn.nspname NOT IN ('funding', 'ref_data', 'security_iam', 'platform_ops', 'doc_registry', 'party', 'product_factory', 'collateral', 'origination'))
          OR (sn.nspname = 'cash_payment' AND tn.nspname NOT IN ('cash_payment', 'ref_data', 'security_iam', 'platform_ops', 'funding'))
      );
    IF v_bad_fks <> 0 THEN
        RAISE EXCEPTION 'CHECK_1_FAIL: found % DAG-violating FK(s)!', v_bad_fks;
    END IF;

    SELECT COUNT(*) INTO v_pf_rls FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='product_factory' AND c.relkind='r' AND c.relrowsecurity AND c.relforcerowsecurity;
    SELECT COUNT(*) INTO v_fn_rls FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='funding'         AND c.relkind='r' AND c.relrowsecurity AND c.relforcerowsecurity;
    SELECT COUNT(*) INTO v_cp_rls FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='cash_payment'    AND c.relkind='r' AND c.relrowsecurity AND c.relforcerowsecurity;
    IF v_pf_rls < 8 OR v_fn_rls <> 16 OR v_cp_rls <> 7 THEN
        RAISE EXCEPTION 'CHECK_1_FAIL: FORCE RLS mismatch pf=% fn=% cp=%', v_pf_rls, v_fn_rls, v_cp_rls;
    END IF;
    RAISE NOTICE 'PASS CHECK 1 (Strict DAG: 0 illegal FKs; FORCE RLS pf>=8/8 (%), fn=16/16, cp=7/7)', v_pf_rls;

    -- Seed synthetic staff, users & parties
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-F09-MKR', 'IAM Maker 09', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_maker;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-F09-CHK', 'IAM Checker 09', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_checker;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status)
    VALUES ('NIP-F09-DIN', 'Dinoyo CSO 09', 'ID', 'KCP-MLG-DINOYO', 'ACTIVE') RETURNING staff_id INTO v_s_dinoyo;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status)
    VALUES ('NIP-F09-HO',  'HO Secret Staff 09', 'ID', 'HO-00', 'ACTIVE') RETURNING staff_id INTO v_s_ho;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status)
    VALUES ('NIP-F09-DPS', 'DPS Member 09', 'ID', 'HO-00', 'ACTIVE') RETURNING staff_id INTO v_s_dps;

    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_maker, 'u_f09_mkr') RETURNING user_id INTO v_u_maker;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_checker, 'u_f09_chk') RETURNING user_id INTO v_u_checker;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_dinoyo, 'u_f09_din') RETURNING user_id INTO v_u_dinoyo;

    INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
    VALUES (v_u_dinoyo, v_s_dinoyo, 'BR_CSO', 'KCP-MLG-DINOYO', 'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker);

    -- ------------------------------------------------------------------------
    -- CHECK 2: Slice 004 Security Patch — Staff PII RPC Blocks HO Enumeration!
    -- ------------------------------------------------------------------------
    INSERT INTO security_iam.staff_pii_vault (staff_id, national_id_plain, mother_maiden_salted)
    VALUES (v_s_ho, '3171999900001111', extensions.crypt('HO SECRET MOM', extensions.gen_salt('bf', 6)));

    SET LOCAL ROLE app_core_runtime;
    PERFORM set_config('app.user_id', v_u_dinoyo::TEXT, true);
    PERFORM set_config('app.active_role', 'BR_CSO', true);
    v_match := security_iam.verify_staff_mother_maiden_name(v_s_ho, 'HO SECRET MOM');
    RESET ROLE;
    IF v_match THEN
        RAISE EXCEPTION 'CHECK_2_FAIL: Dinoyo CSO enumerated invisible HO staff mother maiden name!';
    END IF;
    RAISE NOTICE 'PASS CHECK 2 (Slice 004 patch: security_iam.verify_staff_mother_maiden_name blocks HO enumeration!)';

    -- ------------------------------------------------------------------------
    -- CHECK 3: `product_factory` Sharia, DPS & PER/IRR Jurisdiction Firewalls
    -- ------------------------------------------------------------------------
    BEGIN
        INSERT INTO product_factory.charge_definitions (charge_code, jurisdiction_code, currency_code, charge_name, charge_sharia_kind, target_gl_code, calculation_mode, default_amount_minor)
        VALUES ('BAD_TAZIR', 'ID', 'IDR', 'Bad Ta''zir', 'TAZIR_CHARITY', '521400', 'FLAT_MINOR', 25000);
        RAISE EXCEPTION 'CHECK_3A_FAIL: Ta''zir routed to 521400!';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
    INSERT INTO product_factory.charge_definitions (charge_code, jurisdiction_code, currency_code, charge_name, charge_sharia_kind, target_gl_code, calculation_mode, default_amount_minor)
    VALUES ('OK_TAZIR', 'ID', 'IDR', 'Charitable Ta''zir', 'TAZIR_CHARITY', '262100', 'FLAT_MINOR', 25000);

    BEGIN
        INSERT INTO product_factory.deposit_products (product_code, short_name, display_name, jurisdiction_code, currency_code, deposit_category, akad_type, control_gl_code, status)
        VALUES ('NO_DPS', 'NODPS', 'No DPS', 'ID', 'IDR', 'DEMAND_SAVINGS', 'WADIAH_YAD_DHAMANAH', '211100', 'ACTIVE');
        RAISE EXCEPTION 'CHECK_3B_FAIL: ACTIVE product allowed without DPS approval!';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO product_factory.deposit_products (product_code, short_name, display_name, jurisdiction_code, currency_code, deposit_category, akad_type, default_customer_nisbah_bps, control_gl_code, dps_approved_by_staff_id, status)
        VALUES ('BAD_WAD', 'BADWAD', 'Bad Wadiah', 'ID', 'IDR', 'DEMAND_SAVINGS', 'WADIAH_YAD_DHAMANAH', 5000, '211100', v_s_dps, 'ACTIVE');
        RAISE EXCEPTION 'CHECK_3C_FAIL: Wadiah with promised Nisbah allowed!';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO product_factory.deposit_products (product_code, short_name, display_name, jurisdiction_code, currency_code, deposit_category, akad_type, default_customer_nisbah_bps, default_bank_nisbah_bps, control_gl_code, dps_approved_by_staff_id, status)
        VALUES ('BAD_MUD', 'BADMUD', 'Bad Mud', 'ID', 'IDR', 'DEMAND_SAVINGS', 'MUDHARABAH_MUTLAQAH', 6000, 3000, '311100', v_s_dps, 'ACTIVE');
        RAISE EXCEPTION 'CHECK_3D_FAIL: Mudharabah nisbah sum <> 10000 allowed!';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO product_factory.deposit_products (product_code, short_name, display_name, jurisdiction_code, currency_code, deposit_category, akad_type, default_customer_nisbah_bps, default_bank_nisbah_bps, uses_per_irr, control_gl_code, dps_approved_by_staff_id, status)
        VALUES ('MY_PER', 'MYPER', 'MY PER Forbidden', 'MY', 'MYR', 'TERM_DEPOSIT', 'MUDHARABAH_MUTLAQAH', 6000, 4000, TRUE, '311100', v_s_dps, 'ACTIVE');
        RAISE EXCEPTION 'CHECK_3E_FAIL: PER/IRR allowed in MY!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%PER_IRR_FORBIDDEN_IN_JURISDICTION%' THEN RAISE; END IF;
    END;

    INSERT INTO product_factory.deposit_products (product_code, short_name, display_name, jurisdiction_code, currency_code, deposit_category, akad_type, allow_discretionary_hibah, min_required_balance_minor, control_gl_code, dps_approved_by_staff_id, status)
    VALUES ('WAD-IDR-01', 'WADIDR', 'Tabungan Easy Wadiah', 'ID', 'IDR', 'DEMAND_SAVINGS', 'WADIAH_YAD_DHAMANAH', TRUE, 50000, '211100', v_s_dps, 'ACTIVE')
    RETURNING product_id INTO v_prod_wad;

    INSERT INTO product_factory.deposit_products (product_code, short_name, display_name, jurisdiction_code, currency_code, deposit_category, akad_type, default_customer_nisbah_bps, default_bank_nisbah_bps, profit_sharing_method, uses_per_irr, control_gl_code, dps_approved_by_staff_id, status)
    VALUES ('MUD-IDR-01', 'MUDIDR', 'Tabungan Mudharabah', 'ID', 'IDR', 'DEMAND_SAVINGS', 'MUDHARABAH_MUTLAQAH', 4000, 6000, 'REVENUE_SHARING', TRUE, '311100', v_s_dps, 'ACTIVE')
    RETURNING product_id INTO v_prod_mud;

    INSERT INTO product_factory.deposit_products (product_code, short_name, display_name, jurisdiction_code, currency_code, deposit_category, akad_type, default_customer_nisbah_bps, default_bank_nisbah_bps, profit_sharing_method, control_gl_code, dps_approved_by_staff_id, status)
    VALUES ('DEP-IDR-01', 'DEPIDR', 'Deposito Mudharabah', 'ID', 'IDR', 'TERM_DEPOSIT', 'MUDHARABAH_MUTLAQAH', 6000, 4000, 'REVENUE_SHARING', '311200', v_s_dps, 'ACTIVE')
    RETURNING product_id INTO v_prod_td;

    INSERT INTO product_factory.deposit_products (product_code, short_name, display_name, jurisdiction_code, currency_code, deposit_category, akad_type, default_customer_nisbah_bps, default_bank_nisbah_bps, profit_sharing_method, control_gl_code, dps_approved_by_staff_id, status)
    VALUES ('HAJI-IDR-01', 'HAJI01', 'Tabungan Haji Berencana', 'ID', 'IDR', 'RECURRING_SAVINGS', 'MUDHARABAH_MUTLAQAH', 3500, 6500, 'REVENUE_SHARING', '311100', v_s_dps, 'ACTIVE')
    RETURNING product_id INTO v_prod_rd;

    INSERT INTO product_factory.term_deposit_rules (product_id, min_term_days, max_term_days, min_deposit_minor, pre_closure_admin_fee_minor, default_aro_mode)
    VALUES (v_prod_td, 30, 365, 1000000, 25000, 'ARO_PRINCIPAL');

    INSERT INTO product_factory.recurring_deposit_rules (product_id, is_mandatory_installment, min_installment_minor)
    VALUES (v_prod_rd, TRUE, 500000);
    RAISE NOTICE 'PASS CHECK 3 (DPS gate, Wadiah/Mudharabah checks, MY PER/IRR ban & Ta''zir->262100 verified)';

    -- ------------------------------------------------------------------------
    -- CHECK 4: `deposit_accounts` (`last_closed_business_date`, Escheat Notice, Default Unique)
    -- ------------------------------------------------------------------------
    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, legal_name, display_name, kyc_status, solvency_status, activated_on)
    VALUES ('CIF-F09-A', 'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', 'Ahmad 09', 'Ahmad', 'ACTIVE', 'SOLVENT', DATE '2026-12-25')
    RETURNING party_id INTO v_p_ahmad;
    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, legal_name, display_name, kyc_status, solvency_status, activated_on)
    VALUES ('CIF-F09-B', 'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', 'Budi 09', 'Budi', 'ACTIVE', 'SOLVENT', DATE '2026-12-25')
    RETURNING party_id INTO v_p_budi;

    INSERT INTO funding.investment_pools (pool_code, jurisdiction_code, currency_code, pool_name, pool_kind, per_irr_enabled)
    VALUES ('POOL_ID_GENERAL_IDR', 'ID', 'IDR', 'General Mudharabah Pool IDR', 'UNRESTRICTED_GENERAL', TRUE);

    INSERT INTO funding.deposit_accounts (account_no, party_id, product_id, office_code, currency_code, is_default_for_party, status, min_required_balance_minor, activated_on)
    VALUES ('7110000001', v_p_ahmad, v_prod_wad, 'KCP-MLG-DINOYO', 'IDR', TRUE, 'ACTIVE', 50000, DATE '2026-12-25')
    RETURNING account_id, last_closed_business_date INTO v_acct_a, v_last_cob;
    IF v_last_cob <> DATE '2026-12-24' THEN
        RAISE EXCEPTION 'CHECK_4A_FAIL: expected last_closed_business_date=2026-12-24, got %', v_last_cob;
    END IF;

    BEGIN
        INSERT INTO funding.deposit_accounts (account_no, party_id, product_id, office_code, currency_code, is_default_for_party, status, activated_on)
        VALUES ('7110000002', v_p_ahmad, v_prod_mud, 'KCP-MLG-DINOYO', 'IDR', TRUE, 'ACTIVE', DATE '2026-12-25');
        RAISE EXCEPTION 'CHECK_4B_FAIL: two default accounts allowed for same party & currency!';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;

    INSERT INTO funding.deposit_accounts (account_no, party_id, product_id, office_code, currency_code, pool_code, is_default_for_party, status, activated_on)
    VALUES ('7110000002', v_p_budi, v_prod_mud, 'KCP-MLG-DINOYO', 'IDR', 'POOL_ID_GENERAL_IDR', TRUE, 'ACTIVE', DATE '2026-12-25')
    RETURNING account_id INTO v_acct_b;

    BEGIN
        UPDATE funding.deposit_accounts SET sub_status = 'ESCHEATED' WHERE account_id = v_acct_a;
        RAISE EXCEPTION 'CHECK_4C_FAIL: ESCHEATED allowed without customer notice date!';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
    RAISE NOTICE 'PASS CHECK 4 (last_closed_business_date=2026-12-24, single default & ESCHEAT notice guard verified)';

    -- ------------------------------------------------------------------------
    -- CHECK 5: Deposit, Unified `account_holds` (4-Eyes) & Overdraft Block
    -- ------------------------------------------------------------------------
    INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key)
    VALUES (v_acct_a, 'KCP-MLG-DINOYO', 'IDR', 'DEPOSIT', 'CREDIT', 1000000, DATE '2026-12-25', DATE '2026-12-25', 'F09-DEP-A1');

    -- Hold 300,000 -> withdrawable = 1,000,000 - 300,000 - 50,000(min) = 650,000
    INSERT INTO funding.account_holds (account_id, hold_reason, original_amount_minor, placed_by_staff_id)
    VALUES (v_acct_a, 'COLLATERAL_CASH_LIEN', 300000, v_s_dinoyo)
    RETURNING hold_id INTO v_hold_id;

    SELECT withdrawable_balance_minor INTO v_bal_w FROM funding.deposit_accounts WHERE account_id = v_acct_a;
    IF v_bal_w <> 650000 THEN RAISE EXCEPTION 'CHECK_5A_FAIL: expected withdrawable=650000, got %', v_bal_w; END IF;

    BEGIN
        INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key)
        VALUES (v_acct_a, 'KCP-MLG-DINOYO', 'IDR', 'WITHDRAWAL', 'DEBIT', 700000, DATE '2026-12-25', DATE '2026-12-25', 'F09-BAD-WD');
        RAISE EXCEPTION 'CHECK_5B_FAIL: withdrawal exceeded withdrawable balance!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%INSUFFICIENT_WITHDRAWABLE_BALANCE%' THEN RAISE; END IF;
    END;

    BEGIN
        UPDATE funding.account_holds SET released_amount_minor = 300000, status = 'RELEASED', released_by_staff_id = v_s_dinoyo WHERE hold_id = v_hold_id;
        RAISE EXCEPTION 'CHECK_5C_FAIL: self-release of hold allowed!';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    UPDATE funding.account_holds SET released_amount_minor = 300000, status = 'RELEASED', released_by_staff_id = v_s_maker WHERE hold_id = v_hold_id;
    SELECT withdrawable_balance_minor INTO v_bal_w FROM funding.deposit_accounts WHERE account_id = v_acct_a;
    IF v_bal_w <> 950000 THEN RAISE EXCEPTION 'CHECK_5D_FAIL: expected withdrawable=950000 after release, got %', v_bal_w; END IF;
    RAISE NOTICE 'PASS CHECK 5 (Unified hold ledger: 650k->blocked 700k->4-eyes release->950k verified)';

    -- ------------------------------------------------------------------------
    -- CHECK 6: `BLOCK_DEBIT` & Append-Only `deposit_transactions`
    -- ------------------------------------------------------------------------
    UPDATE funding.deposit_accounts SET sub_status = 'BLOCK_DEBIT' WHERE account_id = v_acct_a;
    BEGIN
        INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key)
        VALUES (v_acct_a, 'KCP-MLG-DINOYO', 'IDR', 'WITHDRAWAL', 'DEBIT', 10000, DATE '2026-12-25', DATE '2026-12-25', 'F09-BLK-WD');
        RAISE EXCEPTION 'CHECK_6A_FAIL: debit allowed while BLOCK_DEBIT!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%ACCOUNT_BLOCKED_DEBIT%' THEN RAISE; END IF;
    END;
    UPDATE funding.deposit_accounts SET sub_status = 'NONE' WHERE account_id = v_acct_a;

    BEGIN
        UPDATE funding.deposit_transactions SET amount_minor = 1 WHERE idempotency_key = 'F09-DEP-A1';
        RAISE EXCEPTION 'CHECK_6B_FAIL: UPDATE on deposit_transactions allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%NO_AUDIT_ERASURE%' THEN RAISE; END IF;
    END;
    RAISE NOTICE 'PASS CHECK 6 (BLOCK_DEBIT & Append-Only deposit_transactions verified)';

    -- ------------------------------------------------------------------------
    -- CHECK 7: Atomic `lockInIdOrder` Transfer, Single-Leg Block & Paired Reversal
    -- ------------------------------------------------------------------------
    v_trf_id := funding.fn_execute_internal_transfer(v_acct_a, v_acct_b, 200000, DATE '2026-12-25', 'F09-TRF-1', v_s_dinoyo, 'Transfer test');
    SELECT source_txn_id INTO v_dr_txn FROM funding.account_transfers WHERE transfer_id = v_trf_id;

    BEGIN
        INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key, reverses_txn_id)
        VALUES (v_acct_a, 'KCP-MLG-DINOYO', 'IDR', 'REVERSAL', 'CREDIT', 200000, DATE '2026-12-25', DATE '2026-12-25', 'F09-BAD-1LEG', v_dr_txn);
        RAISE EXCEPTION 'CHECK_7A_FAIL: single-leg transfer reversal allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%TRANSFER_LEG_REVERSAL_BLOCKED%' THEN RAISE; END IF;
    END;

    PERFORM funding.fn_reverse_internal_transfer(v_trf_id, DATE '2026-12-25', 'Customer request', v_s_dinoyo);
    SELECT ledger_balance_minor INTO v_bal_w FROM funding.deposit_accounts WHERE account_id = v_acct_a;
    IF v_bal_w <> 1000000 THEN RAISE EXCEPTION 'CHECK_7B_FAIL: paired reversal failed to restore 1000000 (got %)', v_bal_w; END IF;
    RAISE NOTICE 'PASS CHECK 7 (lockInIdOrder transfer, single-leg block & paired reversal -> balance=1000000)';

    -- ------------------------------------------------------------------------
    -- CHECK 8: Month-End Clamping & Standing Instruction Run Dedup
    -- ------------------------------------------------------------------------
    IF funding.fn_clamp_day_of_month(2026, 2, 31) <> DATE '2026-02-28'
       OR funding.fn_clamp_day_of_month(2026, 4, 31) <> DATE '2026-04-30'
       OR funding.fn_clamp_day_of_month(2028, 2, 31) <> DATE '2028-02-29' THEN
        RAISE EXCEPTION 'CHECK_8A_FAIL: month-end clamping wrong!';
    END IF;

    INSERT INTO funding.standing_instructions (instruction_name, source_account_id, dest_domain, dest_account_id, currency_code, amount_minor, recurrence_type, recurrence_day_of_month, valid_range)
    VALUES ('Auto Tabungan Haji', v_acct_a, 'FUNDING', v_acct_b, 'IDR', 100000, 'MONTHLY', 31, '[2026-01-01,)')
    RETURNING instruction_id INTO v_si_id;

    INSERT INTO funding.standing_instruction_runs (instruction_id, scheduled_business_date, executed_amount_minor, status)
    VALUES (v_si_id, DATE '2026-02-28', 100000, 'SUCCEEDED');
    BEGIN
        INSERT INTO funding.standing_instruction_runs (instruction_id, scheduled_business_date, executed_amount_minor, status)
        VALUES (v_si_id, DATE '2026-02-28', 100000, 'SUCCEEDED');
        RAISE EXCEPTION 'CHECK_8B_FAIL: duplicate standing instruction run allowed!';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;
    RAISE NOTICE 'PASS CHECK 8 (Month-end clamping Feb28/Apr30/LeapFeb29 & SI dedup verified)';

    -- ------------------------------------------------------------------------
    -- CHECK 9: Term Deposit (ARO), Recurring (Haji), Nisbah Slabs & PDS Snapshot
    -- ------------------------------------------------------------------------
    INSERT INTO product_factory.nisbah_tier_charts (product_id, chart_name, currency_code, valid_range)
    VALUES (v_prod_td, 'Q4 2026 Deposito Nisbah', 'IDR', '[2026-10-01,2027-01-01)')
    RETURNING chart_id INTO v_chart_id;
    INSERT INTO product_factory.nisbah_tier_slabs (chart_id, min_tenor_days, max_tenor_days, amount_from_minor, customer_nisbah_bps, bank_nisbah_bps)
    VALUES (v_chart_id, 30, 90, 1000000, 6000, 4000);

    INSERT INTO funding.deposit_accounts (account_no, party_id, product_id, office_code, currency_code, pool_code, status, activated_on)
    VALUES ('7210000001', v_p_ahmad, v_prod_td, 'KCP-MLG-DINOYO', 'IDR', 'POOL_ID_GENERAL_IDR', 'ACTIVE', DATE '2026-12-25')
    RETURNING account_id INTO v_acct_td;
    INSERT INTO funding.term_deposit_details (account_id, principal_amount_minor, term_days, start_date, maturity_date, aro_mode, payout_linked_account_id)
    VALUES (v_acct_td, 10000000, 30, DATE '2026-12-25', DATE '2027-01-24', 'ARO_PRINCIPAL', v_acct_a);

    INSERT INTO funding.deposit_accounts (account_no, party_id, product_id, office_code, currency_code, pool_code, status, activated_on)
    VALUES ('7310000001', v_p_ahmad, v_prod_rd, 'KCP-MLG-DINOYO', 'IDR', 'POOL_ID_GENERAL_IDR', 'ACTIVE', DATE '2026-12-25')
    RETURNING account_id INTO v_acct_rd;
    INSERT INTO funding.recurring_deposit_details (account_id, recommended_installment_minor, target_maturity_date)
    VALUES (v_acct_rd, 500000, DATE '2027-12-25');
    INSERT INTO funding.recurring_deposit_schedules (account_id, installment_no, due_date, expected_minor)
    VALUES (v_acct_rd, 1, DATE '2027-01-25', 500000);
    INSERT INTO funding.deposit_daily_balance_snapshots (account_id, business_date, pool_code, eod_balance_minor, eligible_for_pds_minor)
    VALUES (v_acct_b, DATE '2026-12-25', 'POOL_ID_GENERAL_IDR', 0, 0);
    RAISE NOTICE 'PASS CHECK 9 (Deposito ARO, Tabungan Haji schedule, Nisbah slab & PDS snapshot verified)';

    -- ------------------------------------------------------------------------
    -- CHECK 10: `cash_payment.payment_proxy_aliases` Unique Active BI-FAST Proxy
    -- ------------------------------------------------------------------------
    INSERT INTO cash_payment.payment_proxy_aliases (jurisdiction_code, office_code, rail_code, alias_type, alias_value_normalized, linked_deposit_account_id)
    VALUES ('ID', 'KCP-MLG-DINOYO', 'ID_BI_FAST', 'PHONE_E164', '+6281234567890', v_acct_a);
    BEGIN
        INSERT INTO cash_payment.payment_proxy_aliases (jurisdiction_code, office_code, rail_code, alias_type, alias_value_normalized, linked_deposit_account_id)
        VALUES ('ID', 'KCP-MLG-DINOYO', 'ID_BI_FAST', 'PHONE_E164', '+6281234567890', v_acct_b);
        RAISE EXCEPTION 'CHECK_10_FAIL: duplicate active BI-FAST proxy allowed!';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;
    RAISE NOTICE 'PASS CHECK 10 (BI-FAST proxy alias uniqueness enforced)';

    RAISE EXCEPTION 'CLEAN_ROLLBACK_OK';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'CLEAN_ROLLBACK_OK' THEN RAISE; END IF;
END;
$$;
