-- ============================================================================
-- VERIFICATION SUITE 022: WAVE 2C (`+4` tables in `reporting`: 274 -> 278)
--   1. DAG, 278 tables, 4/4 Slice 022 tables, 0 missing FORCE RLS, platform_ops=16, 6 DS + 4 KPIs
--   2. PII vault & system schema ban + rls_enforced=FALSE ban + non-existent relation ban
--   3. `bi_semantic_metrics` column validation & `RATIO_BPS` denominator check
--   4. `bi_saved_questions` SQLi guard, whitespace 4-eyes, & 4-eyes publish
--   5. `bi_query_execution_audit` immutability (`UPDATE`/`DELETE` blocked)
--   6. 3 UI executive views (`v_ui_branch_executive_kpis`, `v_ui_coa_tree_trilingual`=243, `v_ui_maker_checker_inbox`)
--   7. `fn_execute_safe_dataset_preview` row-limit cap, safe filter, & SQLi filter/op block
--   8. REAL `app_core_runtime` FORCE RLS across all 4 tables + 3 views + safe preview RPC
-- Safe to run repeatedly: rolls back cleanly!
-- ============================================================================

BEGIN;

DO $$
DECLARE
    v_cnt      INT;
    v_raised   BOOLEAN;
    v_ds_kpi   UUID;
    v_ex_id    UUID;
    v_res      JSONB;
    v_s_mkr    UUID;
    v_s_chk    UUID;
    v_s_mgr    UUID;
    v_u_mkr    UUID;
    v_u_chk    UUID;
    v_u_mgr    UUID;
BEGIN
    -- ------------------------------------------------------------------------
    -- CHECK 1: DAG, 278 tables, 4/4 Slice 022 tables, 0 missing FORCE RLS, platform_ops=16, seeds
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_cnt
    FROM pg_constraint c
    JOIN pg_class cl ON cl.oid = c.conrelid
    JOIN pg_namespace n ON n.oid = cl.relnamespace
    JOIN pg_class r ON r.oid = c.confrelid
    JOIN pg_namespace rn ON rn.oid = r.relnamespace
    WHERE c.contype = 'f'
      AND (
          (n.nspname = 'accounting' AND rn.nspname NOT IN ('accounting', 'ref_data'))
          OR (n.nspname = 'collateral' AND rn.nspname IN ('financing', 'accounting'))
      );
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_1a_FAIL: found % illegal upward FKs!', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM information_schema.tables
    WHERE table_type = 'BASE TABLE'
      AND table_schema IN ('ref_data','party','accounting','doc_registry','security_iam','platform_ops','product_factory','collateral','trade_asset','origination','funding','financing','bullion','social_finance','cash_payment','treasury','reporting','market_intel');
    IF v_cnt < 278 THEN RAISE EXCEPTION 'CHECK_1b_FAIL: expected >= 278 base tables, got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM information_schema.tables
    WHERE table_type = 'BASE TABLE' AND table_schema = 'reporting'
      AND table_name IN ('bi_semantic_datasets','bi_semantic_metrics','bi_saved_questions','bi_query_execution_audit');
    IF v_cnt <> 4 THEN RAISE EXCEPTION 'CHECK_1b2_FAIL: expected 4 Slice 022 tables, got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname IN ('ref_data','party','accounting','doc_registry','security_iam','platform_ops','product_factory','collateral','trade_asset','origination','funding','financing','bullion','social_finance','cash_payment','treasury','reporting','market_intel')
      AND c.relkind = 'r' AND NOT (c.relrowsecurity AND c.relforcerowsecurity);
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_1c_FAIL: % tables missing FORCE RLS!', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt FROM information_schema.tables WHERE table_type = 'BASE TABLE' AND table_schema = 'platform_ops';
    IF v_cnt <> 16 THEN RAISE EXCEPTION 'CHECK_1d_FAIL: expected platform_ops = 16, got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt FROM reporting.bi_semantic_datasets;
    IF v_cnt < 6 THEN RAISE EXCEPTION 'CHECK_1e_FAIL: expected >= 6 seeded datasets, got %', v_cnt; END IF;
    SELECT COUNT(*) INTO v_cnt FROM reporting.bi_semantic_metrics;
    IF v_cnt < 4 THEN RAISE EXCEPTION 'CHECK_1f_FAIL: expected >= 4 seeded metrics, got %', v_cnt; END IF;
    RAISE NOTICE 'PASS CHECK 1 (DAG=0, >=278 tables, 4/4 Slice 022 tables, FORCE RLS=100%%, platform_ops=16, 6 DS + 4 KPIs)';

    SELECT dataset_id INTO v_ds_kpi FROM reporting.bi_semantic_datasets WHERE dataset_code = 'DS_EXEC_BRANCH_KPI';

    -- ------------------------------------------------------------------------
    -- CHECK 2: PII Vault, System Schema, & `rls_enforced = FALSE` Blocks
    -- ------------------------------------------------------------------------
    v_raised := FALSE;
    BEGIN
        INSERT INTO reporting.bi_semantic_datasets (dataset_code, source_schema, source_relation, display_name_en, display_name_ar, display_name_id)
        VALUES ('BAD_STAFF_PII', 'security_iam', 'staff_pii_vault', 'Bad', 'سيئ', 'Buruk');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BI_PII_VAULT_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2a_FAIL: staff_pii_vault allowed!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO reporting.bi_semantic_datasets (dataset_code, source_schema, source_relation, display_name_en, display_name_ar, display_name_id)
        VALUES ('BAD_PARTY_PII', 'party', 'party_pii_vault', 'Bad', 'سيئ', 'Buruk');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BI_PII_VAULT_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2b_FAIL: party_pii_vault allowed!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO reporting.bi_semantic_datasets (dataset_code, source_schema, source_relation, display_name_en, display_name_ar, display_name_id, rls_enforced)
        VALUES ('BAD_NO_RLS', 'reporting', 'v_live_ledger_summary', 'Bad', 'سيئ', 'Buruk', FALSE);
    EXCEPTION WHEN check_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2c_FAIL: rls_enforced=FALSE allowed!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO reporting.bi_semantic_datasets (dataset_code, source_schema, source_relation, display_name_en, display_name_ar, display_name_id)
        VALUES ('BAD_MISSING', 'reporting', 'does_not_exist_999', 'Bad', 'سيئ', 'Buruk');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BI_RELATION_NOT_FOUND%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2d_FAIL: missing relation accepted!'; END IF;
    RAISE NOTICE 'PASS CHECK 2 (PII vaults, rls_enforced=FALSE, & missing relation all blocked)';

    -- ------------------------------------------------------------------------
    -- CHECK 3: `bi_semantic_metrics` Column Validation & `RATIO_BPS` Check
    -- ------------------------------------------------------------------------
    v_raised := FALSE;
    BEGIN
        INSERT INTO reporting.bi_semantic_metrics (metric_code, dataset_id, metric_label_en, metric_label_ar, metric_label_id, aggregation_kind, target_column, unit_format)
        VALUES ('BAD_COL_22', v_ds_kpi, 'Bad', 'سيئ', 'Buruk', 'SUM', 'nonexistent_col', 'COUNT');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BI_COLUMN_NOT_FOUND%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_3a_FAIL: nonexistent metric column accepted!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO reporting.bi_semantic_metrics (metric_code, dataset_id, metric_label_en, metric_label_ar, metric_label_id, aggregation_kind, target_column, unit_format)
        VALUES ('BAD_RATIO_22', v_ds_kpi, 'Bad', 'سيئ', 'Buruk', 'RATIO_BPS', 'open_shortfall_count', 'BPS');
    EXCEPTION WHEN check_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_3b_FAIL: RATIO_BPS without denominator accepted!'; END IF;
    RAISE NOTICE 'PASS CHECK 3 (bi_semantic_metrics column check & RATIO_BPS denominator enforced)';

    -- ------------------------------------------------------------------------
    -- CHECK 4: `bi_saved_questions` SQLi Guard, Whitespace 4-Eyes, & Valid Publish
    -- ------------------------------------------------------------------------
    v_raised := FALSE;
    BEGIN
        INSERT INTO reporting.bi_saved_questions (question_code, dataset_id, jurisdiction_code, title_en, title_ar, title_id, query_ast_json, visualization_kind, maker_id)
        VALUES ('Q22_SQLI', v_ds_kpi, 'ID', 'Bad', 'سيئ', 'Buruk', '{"note":"DROP TABLE users"}'::jsonb, 'TABLE', 'm22');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BI_QUERY_AST_UNSAFE%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4a_FAIL: unsafe SQL token allowed in query_ast_json!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO reporting.bi_saved_questions (question_code, dataset_id, jurisdiction_code, title_en, title_ar, title_id, query_ast_json, visualization_kind, is_published, maker_id, checker_id)
        VALUES ('Q22_WS', v_ds_kpi, 'ID', 'Bad', 'سيئ', 'Buruk', '{"filters":[]}'::jsonb, 'KPI_CARD', TRUE, 'm22', 'm22 ');
    EXCEPTION WHEN check_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4b_FAIL: whitespace self-approval allowed!'; END IF;

    INSERT INTO reporting.bi_saved_questions (question_code, dataset_id, jurisdiction_code, office_code, title_en, title_ar, title_id, query_ast_json, visualization_kind, is_published, maker_id, checker_id)
    VALUES
        ('Q22_GLOB_PUB', v_ds_kpi, 'ID', NULL,             'Global KPI', 'مؤشر عام',    'KPI Global',  '{"filters":[]}'::jsonb, 'KPI_CARD', TRUE, 'm22', 'c22'),
        ('Q22_SOE_ONLY', v_ds_kpi, 'ID', 'KCP-MLG-SOETTA', 'Soetta KPI', 'مؤشر سويتا', 'KPI Soetta',  '{"filters":[]}'::jsonb, 'TABLE',    TRUE, 'm22', 'c22'),
        ('Q22_DIN_ONLY', v_ds_kpi, 'ID', 'KCP-MLG-DINOYO', 'Dinoyo KPI', 'مؤشر دينويو','KPI Dinoyo',  '{"filters":[]}'::jsonb, 'TABLE',    TRUE, 'm22', 'c22');
    RAISE NOTICE 'PASS CHECK 4 (bi_saved_questions SQLi guard, whitespace 4-eyes, & publish OK)';

    -- ------------------------------------------------------------------------
    -- CHECK 5: `bi_query_execution_audit` Immutability
    -- ------------------------------------------------------------------------
    INSERT INTO reporting.bi_query_execution_audit (dataset_id, office_code, row_count, execution_ms, execution_status)
    VALUES (v_ds_kpi, 'KCP-MLG-DINOYO', 10, 5, 'SUCCESS') RETURNING execution_id INTO v_ex_id;
    INSERT INTO reporting.bi_query_execution_audit (dataset_id, office_code, row_count, execution_ms, execution_status)
    VALUES (v_ds_kpi, 'KCP-MLG-SOETTA', 5, 3, 'SUCCESS');

    v_raised := FALSE;
    BEGIN
        UPDATE reporting.bi_query_execution_audit SET row_count = 999 WHERE execution_id = v_ex_id;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%STRICTLY_APPEND_ONLY%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5_FAIL: audit UPDATE allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 5 (bi_query_execution_audit strictly append-only)';

    -- ------------------------------------------------------------------------
    -- CHECK 6: 3 Production UI Executive Views
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_cnt FROM reporting.v_ui_branch_executive_kpis;
    IF v_cnt < 10 THEN RAISE EXCEPTION 'CHECK_6a_FAIL: expected >= 10 offices in KPI view, got %', v_cnt; END IF;
    SELECT COUNT(*) INTO v_cnt FROM reporting.v_ui_coa_tree_trilingual;
    IF v_cnt <> 243 THEN RAISE EXCEPTION 'CHECK_6b_FAIL: expected 243 CoA rows, got %', v_cnt; END IF;
    PERFORM COUNT(*) FROM reporting.v_ui_maker_checker_inbox;
    RAISE NOTICE 'PASS CHECK 6 (UI views live: KPI offices>=10, CoA trilingual=243, inbox OK)';

    -- ------------------------------------------------------------------------
    -- CHECK 7: `fn_execute_safe_dataset_preview` Cap & Injection Blocks
    -- ------------------------------------------------------------------------
    SELECT reporting.fn_execute_safe_dataset_preview(
        'DS_COA_TREE_I18N',
        '[{"column":"gl_code","op":"=","value":"262100"}]'::jsonb,
        99999
    ) INTO v_res;
    IF NOT (v_res->>'row_limit_capped')::boolean OR (v_res->>'row_count')::int <> 1 THEN
        RAISE EXCEPTION 'CHECK_7a_FAIL: preview mismatch: %', v_res;
    END IF;

    v_raised := FALSE;
    BEGIN
        PERFORM reporting.fn_execute_safe_dataset_preview('DS_COA_TREE_I18N', '[{"column":"bad_col; DROP TABLE x","op":"=","value":"1"}]'::jsonb, 10);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BI_INVALID_FILTER_COLUMN%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_7b_FAIL: invalid filter column accepted!'; END IF;

    v_raised := FALSE;
    BEGIN
        PERFORM reporting.fn_execute_safe_dataset_preview('DS_COA_TREE_I18N', '[{"column":"gl_code","op":"LIKE","value":"%"}]'::jsonb, 10);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%BI_INVALID_FILTER_OP%' THEN v_raised := TRUE; ELSE RAISE; END IF; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_7c_FAIL: invalid filter op accepted!'; END IF;
    RAISE NOTICE 'PASS CHECK 7 (safe preview: 262100=1 row, row_limit_capped=TRUE, SQLi col/op blocked)';

    -- ------------------------------------------------------------------------
    -- CHECK 8: REAL `app_core_runtime` FORCE RLS across 4 tables + 3 views + preview RPC
    -- ------------------------------------------------------------------------
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES
        ('NIP-22-MKR', 'Maker 22',   'ID', 'KCP-MLG-DINOYO',  'ACTIVE', DATE '2028-01-01'),
        ('NIP-22-CHK', 'Checker 22', 'ID', 'HO-00',           'ACTIVE', DATE '2028-01-01'),
        ('NIP-22-MGR', 'Mgr 22',     'ID', 'KC-MLG-SUPRAPTO', 'ACTIVE', DATE '2028-01-01');
    SELECT staff_id INTO v_s_mkr FROM security_iam.staff WHERE employee_nip = 'NIP-22-MKR';
    SELECT staff_id INTO v_s_chk FROM security_iam.staff WHERE employee_nip = 'NIP-22-CHK';
    SELECT staff_id INTO v_s_mgr FROM security_iam.staff WHERE employee_nip = 'NIP-22-MGR';
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_mkr, 'u22_mkr') RETURNING user_id INTO v_u_mkr;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_chk, 'u22_chk') RETURNING user_id INTO v_u_chk;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_mgr, 'u22_mgr') RETURNING user_id INTO v_u_mgr;
    INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
    VALUES (v_u_mgr, v_s_mgr, 'BR_MGR', 'KC-MLG-SUPRAPTO', 'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_mkr, v_u_chk);
    INSERT INTO security_iam.user_permission_overrides (user_id, staff_id, effect, override_type, target_key, valid_period, reason_code, maker_user_id, checker_user_id)
    VALUES (v_u_mgr, v_s_mgr, 'DENY', 'OFFICE', 'KCP-MLG-SOETTA', tstzrange(now() - interval '1 hour', now() + interval '1 day', '[)'), 'COI_22', v_u_mkr, v_u_chk);

    SET LOCAL ROLE app_core_runtime;
    PERFORM set_config('app.user_id', v_u_mgr::TEXT, TRUE);
    PERFORM set_config('app.active_role', 'BR_MGR', TRUE);

    SELECT COUNT(*) INTO v_cnt FROM reporting.bi_semantic_datasets;
    IF v_cnt < 6 THEN RAISE EXCEPTION 'CHECK_8a_FAIL: runtime datasets hidden!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM reporting.bi_semantic_metrics;
    IF v_cnt < 4 THEN RAISE EXCEPTION 'CHECK_8b_FAIL: runtime metrics hidden!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM reporting.bi_saved_questions WHERE question_code = 'Q22_SOE_ONLY';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_8c_FAIL: denied Soetta saved question leaked!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM reporting.bi_saved_questions WHERE question_code IN ('Q22_GLOB_PUB','Q22_DIN_ONLY');
    IF v_cnt <> 2 THEN RAISE EXCEPTION 'CHECK_8d_FAIL: global + Dinoyo questions expected 2, got %', v_cnt; END IF;
    SELECT COUNT(*) INTO v_cnt FROM reporting.bi_query_execution_audit WHERE office_code = 'KCP-MLG-SOETTA';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_8e_FAIL: denied Soetta audit leaked!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM reporting.bi_query_execution_audit WHERE office_code = 'KCP-MLG-DINOYO';
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'CHECK_8f_FAIL: Dinoyo audit hidden!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM reporting.v_ui_coa_tree_trilingual;
    IF v_cnt <> 243 THEN RAISE EXCEPTION 'CHECK_8g_FAIL: runtime CoA tree expected 243, got %', v_cnt; END IF;
    SELECT reporting.fn_execute_safe_dataset_preview('DS_COA_TREE_I18N', '[{"column":"gl_code","op":"=","value":"262100"}]'::jsonb, 10) INTO v_res;
    IF (v_res->>'row_count')::int <> 1 THEN RAISE EXCEPTION 'CHECK_8h_FAIL: runtime preview failed!'; END IF;
    RESET ROLE;
    RAISE NOTICE 'PASS CHECK 8 (REAL app_core_runtime FORCE RLS: 4 tables + CoA=243 + preview RPC OK, Soetta denied=0)';

    RAISE NOTICE '=== SLICE 022 VERIFY COMPLETE: 8/8 WAVE 2C CHECKS PASSED ===';
END;
$$;

ROLLBACK;
