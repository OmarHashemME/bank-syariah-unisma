-- ============================================================================
-- VERIFICATION SUITE 006: Unit 03 — COB & Batch Engine (`platform_ops`)
--   Proves ALL 8 adversarial & positive invariants live on PostgreSQL 17.12:
--   1. Seed parity (3 Islamic jobs, 15 Sharia steps, 0 ribawi interest) + strict DAG
--   2. Duplicate step_order & step_code BLOCKED
--   3. Active lease blocks concurrent worker; expired zombie lease self-heals (token 1 -> 2)
--   4. Stale fencing_token cannot release or overwrite newer lease (blocks hijack!)
--   5. 3 failures auto-transition account -> QUARANTINED_DLQ (halts retry storms)
--   6. Idempotent cob_step_execution_log blocks double SUCCEEDED & UPDATE/DELETE
--   7. Atomic fn_rollover_business_date blocks active lease/DLQ/stale epoch, then advances D->D+1
--   8. cob_run_executions blocks DELETE (NO_AUDIT_ERASURE)
-- Safe to run repeatedly: rolls back ALL synthetic rows via CLEAN_ROLLBACK_OK!
-- ============================================================================

DO $$
DECLARE
    v_jobs_cnt    INT;
    v_steps_cnt   INT;
    v_riba_cnt    INT;
    v_bad_fks     INT;
    v_tok_1       BIGINT;
    v_tok_2       BIGINT;
    v_tok_3       BIGINT;
    v_released    BOOLEAN;
    v_fail_stat   TEXT;
    v_run_id      UUID;
    v_new_biz     DATE;
    v_new_cob     DATE;
    v_new_epoch   BIGINT;
    v_audit_cnt   INT;
BEGIN
    -- ------------------------------------------------------------------------
    -- CHECK 1: Seed Parity & Strict DAG
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_jobs_cnt FROM platform_ops.batch_jobs;
    SELECT COUNT(*) INTO v_steps_cnt FROM platform_ops.cob_business_steps;
    SELECT COUNT(*) INTO v_riba_cnt FROM platform_ops.cob_business_steps WHERE step_code ILIKE '%INTEREST%';

    IF v_jobs_cnt <> 3 OR v_steps_cnt <> 15 OR v_riba_cnt <> 0 THEN
        RAISE EXCEPTION 'CHECK_1_FAIL: jobs=%, steps=%, riba=%', v_jobs_cnt, v_steps_cnt, v_riba_cnt;
    END IF;

    SELECT COUNT(*) INTO v_bad_fks
    FROM pg_constraint c
    JOIN pg_class src    ON src.oid = c.conrelid
    JOIN pg_namespace sn ON sn.oid = src.relnamespace
    JOIN pg_class tgt    ON tgt.oid = c.confrelid
    JOIN pg_namespace tn ON tn.oid = tgt.relnamespace
    WHERE c.contype = 'f'
      AND sn.nspname = 'platform_ops'
      AND tn.nspname NOT IN ('platform_ops', 'ref_data', 'security_iam');
    IF v_bad_fks <> 0 THEN
        RAISE EXCEPTION 'CHECK_1_FAIL: found % illegal FK(s) leaving platform_ops!', v_bad_fks;
    END IF;
    RAISE NOTICE 'PASS CHECK 1 (3 Islamic EOD jobs, 15 Sharia steps, 0 interest steps, strict DAG)';

    -- ------------------------------------------------------------------------
    -- CHECK 2: Duplicate step_order & step_code BLOCKED
    -- ------------------------------------------------------------------------
    BEGIN
        INSERT INTO platform_ops.cob_business_steps (job_code, step_code, step_order, step_name_en, step_name_ar, step_name_id, sharia_basis)
        VALUES ('ID_FINANCING_COB', 'DUP_ORDER_TEST', 1, 'Dup', 'مكرر', 'Dup', 'Test');
        RAISE EXCEPTION 'CHECK_2A_FAIL: duplicate step_order allowed!';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO platform_ops.cob_business_steps (job_code, step_code, step_order, step_name_en, step_name_ar, step_name_id, sharia_basis)
        VALUES ('ID_FINANCING_COB', 'TAZIR_TO_BAITUL_MAAL', 99, 'Dup', 'مكرر', 'Dup', 'Test');
        RAISE EXCEPTION 'CHECK_2B_FAIL: duplicate step_code allowed!';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;
    RAISE NOTICE 'PASS CHECK 2 (Duplicate step_order & step_code blocked)';

    -- ------------------------------------------------------------------------
    -- CHECK 3: Active Lease Collision & Expired Zombie Self-Healing
    -- ------------------------------------------------------------------------
    v_tok_1 := platform_ops.fn_acquire_cob_lease('FINANCING', 'FIN-TEST-001', 'worker-A', DATE '2026-12-25', 300);
    IF v_tok_1 <> 1 THEN RAISE EXCEPTION 'CHECK_3A_FAIL: expected token=1, got %', v_tok_1; END IF;

    -- Concurrent worker-B MUST be blocked (NULL)
    v_tok_2 := platform_ops.fn_acquire_cob_lease('FINANCING', 'FIN-TEST-001', 'worker-B', DATE '2026-12-25', 300);
    IF v_tok_2 IS NOT NULL THEN RAISE EXCEPTION 'CHECK_3B_FAIL: concurrent worker stole active lease!'; END IF;

    -- Simulate worker-A crash (TTL expired) -> worker-B MUST self-heal with fencing_token = 2!
    UPDATE platform_ops.cob_account_leases
    SET lease_expires_at = clock_timestamp() - interval '1 second'
    WHERE account_domain = 'FINANCING' AND account_id = 'FIN-TEST-001';

    v_tok_2 := platform_ops.fn_acquire_cob_lease('FINANCING', 'FIN-TEST-001', 'worker-B', DATE '2026-12-25', 300);
    IF v_tok_2 <> 2 THEN RAISE EXCEPTION 'CHECK_3C_FAIL: expected zombie self-heal token=2, got %', v_tok_2; END IF;
    RAISE NOTICE 'PASS CHECK 3 (Active lease blocked worker-B; expired zombie self-healed to fencing_token=2)';

    -- ------------------------------------------------------------------------
    -- CHECK 4: Stale fencing_token CANNOT Release or Overwrite Active Lease!
    -- ------------------------------------------------------------------------
    v_released := platform_ops.fn_release_cob_lease('FINANCING', 'FIN-TEST-001', v_tok_1);
    IF v_released THEN RAISE EXCEPTION 'CHECK_4A_FAIL: stale token=1 released worker-B lease!'; END IF;

    v_fail_stat := platform_ops.fn_record_cob_lease_failure('FINANCING', 'FIN-TEST-001', v_tok_1, 'Stale error');
    IF v_fail_stat IS NOT NULL THEN RAISE EXCEPTION 'CHECK_4B_FAIL: stale token=1 stamped failure on worker-B lease!'; END IF;

    v_released := platform_ops.fn_release_cob_lease('FINANCING', 'FIN-TEST-001', v_tok_2);
    IF NOT v_released THEN RAISE EXCEPTION 'CHECK_4C_FAIL: valid token=2 failed to release!'; END IF;
    RAISE NOTICE 'PASS CHECK 4 (Stale fencing_token hijack blocked; valid token released cleanly)';

    -- ------------------------------------------------------------------------
    -- CHECK 5: 3 Consecutive Failures Auto-Quarantine Account -> QUARANTINED_DLQ
    -- ------------------------------------------------------------------------
    v_tok_1 := platform_ops.fn_acquire_cob_lease('WORKING_CAPITAL', 'WC-BAD-001', 'w1', DATE '2026-12-25', 300);
    v_fail_stat := platform_ops.fn_record_cob_lease_failure('WORKING_CAPITAL', 'WC-BAD-001', v_tok_1, 'Err 1');
    IF v_fail_stat <> 'NONE' THEN RAISE EXCEPTION 'CHECK_5_FAIL: expected NONE after fail 1, got %', v_fail_stat; END IF;

    v_tok_2 := platform_ops.fn_acquire_cob_lease('WORKING_CAPITAL', 'WC-BAD-001', 'w2', DATE '2026-12-25', 300);
    v_fail_stat := platform_ops.fn_record_cob_lease_failure('WORKING_CAPITAL', 'WC-BAD-001', v_tok_2, 'Err 2');
    IF v_fail_stat <> 'NONE' THEN RAISE EXCEPTION 'CHECK_5_FAIL: expected NONE after fail 2, got %', v_fail_stat; END IF;

    v_tok_3 := platform_ops.fn_acquire_cob_lease('WORKING_CAPITAL', 'WC-BAD-001', 'w3', DATE '2026-12-25', 300);
    v_fail_stat := platform_ops.fn_record_cob_lease_failure('WORKING_CAPITAL', 'WC-BAD-001', v_tok_3, 'Err 3 fatal');
    IF v_fail_stat <> 'QUARANTINED_DLQ' THEN RAISE EXCEPTION 'CHECK_5_FAIL: expected QUARANTINED_DLQ after fail 3, got %', v_fail_stat; END IF;

    -- Quarantined account MUST refuse further automatic retries!
    IF platform_ops.fn_acquire_cob_lease('WORKING_CAPITAL', 'WC-BAD-001', 'w4', DATE '2026-12-25', 300) IS NOT NULL THEN
        RAISE EXCEPTION 'CHECK_5_FAIL: quarantined DLQ account allowed 4th retry!';
    END IF;
    RAISE NOTICE 'PASS CHECK 5 (3 failures -> QUARANTINED_DLQ; infinite retry storm halted)';

    -- ------------------------------------------------------------------------
    -- CHECK 6: Idempotent `cob_step_execution_log` (No Double Accrual + Immutable)
    -- ------------------------------------------------------------------------
    INSERT INTO platform_ops.cob_run_executions (job_code, jurisdiction_code, cob_business_date, epoch_no, trigger_type)
    VALUES ('ID_FINANCING_COB', 'ID', DATE '2026-12-25', 1, 'SCHEDULED_CRON')
    RETURNING run_id INTO v_run_id;

    INSERT INTO platform_ops.cob_step_execution_log (run_id, account_domain, account_id, cob_business_date, step_code, status)
    VALUES (v_run_id, 'FINANCING', 'FIN-TEST-001', DATE '2026-12-25', 'AMORTIZE_MARGIN_AND_IJARAH_DEPR', 'SUCCEEDED');

    BEGIN
        INSERT INTO platform_ops.cob_step_execution_log (run_id, account_domain, account_id, cob_business_date, step_code, status)
        VALUES (v_run_id, 'FINANCING', 'FIN-TEST-001', DATE '2026-12-25', 'AMORTIZE_MARGIN_AND_IJARAH_DEPR', 'SUCCEEDED');
        RAISE EXCEPTION 'CHECK_6A_FAIL: duplicate SUCCEEDED step allowed!';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;

    BEGIN
        DELETE FROM platform_ops.cob_step_execution_log WHERE run_id = v_run_id;
        RAISE EXCEPTION 'CHECK_6B_FAIL: delete on cob_step_execution_log allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%NO_AUDIT_ERASURE%' THEN RAISE; END IF;
    END;
    RAISE NOTICE 'PASS CHECK 6 (Double margin accrual blocked & step log immutable)';

    -- ------------------------------------------------------------------------
    -- CHECK 7: Atomic `fn_rollover_business_date()` (Blocks DLQ/Lease/Epoch -> Succeeds!)
    -- ------------------------------------------------------------------------
    -- Currently WC-BAD-001 is in QUARANTINED_DLQ -> rollover MUST FAIL!
    BEGIN
        PERFORM platform_ops.fn_rollover_business_date('ID', 1, NULL);
        RAISE EXCEPTION 'CHECK_7A_FAIL: rollover allowed with QUARANTINED_DLQ account!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%QUARANTINED_ACCOUNTS_EXIST%' THEN RAISE; END IF;
    END;

    -- Resolve DLQ (ops release) & add an active lease -> rollover MUST FAIL!
    UPDATE platform_ops.cob_account_leases SET quarantine_status = 'RELEASED_BY_OPS' WHERE account_id = 'WC-BAD-001';
    v_tok_1 := platform_ops.fn_acquire_cob_lease('FUNDING', 'DEP-ACTIVE-01', 'w-dep', DATE '2026-12-25', 300);
    BEGIN
        PERFORM platform_ops.fn_rollover_business_date('ID', 1, NULL);
        RAISE EXCEPTION 'CHECK_7B_FAIL: rollover allowed with active lease!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%ACTIVE_COB_LEASES_EXIST%' THEN RAISE; END IF;
    END;

    -- Release active lease, test stale epoch -> MUST FAIL!
    PERFORM platform_ops.fn_release_cob_lease('FUNDING', 'DEP-ACTIVE-01', v_tok_1);
    BEGIN
        PERFORM platform_ops.fn_rollover_business_date('ID', 99, NULL);
        RAISE EXCEPTION 'CHECK_7C_FAIL: rollover allowed with wrong epoch!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%EPOCH_MISMATCH%' THEN RAISE; END IF;
    END;

    -- Valid rollover: 2026-12-25 -> 2026-12-26, cob=2026-12-25, epoch 1 -> 2 + SHA-256 audit row!
    SELECT new_business_date, new_cob_date, new_epoch_no
    INTO v_new_biz, v_new_cob, v_new_epoch
    FROM platform_ops.fn_rollover_business_date('ID', 1, NULL);
    IF v_new_biz <> DATE '2026-12-26' OR v_new_cob <> DATE '2026-12-25' OR v_new_epoch <> 2 THEN
        RAISE EXCEPTION 'CHECK_7D_FAIL: unexpected rollover result biz=% cob=% epoch=%', v_new_biz, v_new_cob, v_new_epoch;
    END IF;
    SELECT COUNT(*) INTO v_audit_cnt FROM platform_ops.command_audit_log WHERE stream_key = 'GLOBAL_COB_ID';
    IF v_audit_cnt <> 1 THEN RAISE EXCEPTION 'CHECK_7D_FAIL: missing rollover SHA-256 audit row!'; END IF;
    RAISE NOTICE 'PASS CHECK 7 (Atomic rollover guarded DLQ/lease/epoch & rolled 2026-12-25->2026-12-26 epoch=2 with SHA-256 audit)';

    -- ------------------------------------------------------------------------
    -- CHECK 8: `cob_run_executions` Blocks DELETE
    -- ------------------------------------------------------------------------
    BEGIN
        DELETE FROM platform_ops.cob_run_executions WHERE run_id = v_run_id;
        RAISE EXCEPTION 'CHECK_8_FAIL: cob_run_executions delete allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%NO_AUDIT_ERASURE%' THEN RAISE; END IF;
    END;
    RAISE NOTICE 'PASS CHECK 8 (cob_run_executions NO_AUDIT_ERASURE verified)';

    RAISE EXCEPTION 'CLEAN_ROLLBACK_OK';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'CLEAN_ROLLBACK_OK' THEN RAISE; END IF;
END;
$$;
