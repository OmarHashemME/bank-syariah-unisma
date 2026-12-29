-- ============================================================================
-- VERIFICATION SUITE 014: `social_finance` (10 Tables) + `bullion` (5 Tables)
-- Updated for Slice 017 target-bound tickets & exact 9999 mg 1:1 bar proof
-- Wrapped in BEGIN ... ROLLBACK — zero synthetic leaks!
-- ============================================================================

BEGIN;

DO $$
DECLARE
    v_bad_fks     INT;
    v_sf_rls      INT;
    v_bul_rls     INT;
    v_s_maker     UUID;
    v_s_checker   UUID;
    v_s_dps       UUID;
    v_s_bul       UUID;
    v_s_mgr       UUID;
    v_u_maker     UUID;
    v_u_checker   UUID;
    v_u_dps       UUID;
    v_u_bul       UUID;
    v_u_mgr       UUID;
    v_doc_dps     UUID;
    v_tkt_wy      UUID;
    v_tkt_wqf_bad UUID;
    v_tkt_qh_bad  UUID;
    v_tkt_zbatch  UUID;
    v_tkt_au_lock UUID;
    v_party_d     UUID;
    v_party_s     UUID;
    v_f_zakat     UUID;
    v_f_waqf      UUID;
    v_f_wyield    UUID;
    v_f_qh        UUID;
    v_zbatch_id   UUID;
    v_sum         BIGINT;
    v_survey_id   UUID;
    v_bar_ok      UUID;
    v_b_acct_pen  UUID;
    v_b_acct_qhd  UUID;
    v_b_acct_spt  UUID;
    v_b_date      DATE;
    v_cnt         INT;
    v_backed      BOOLEAN;
    v_raised      BOOLEAN;
BEGIN
    SELECT ref_data.fn_current_business_date('ID') INTO v_b_date;

    -- CHECK 1: Strict DAG & FORCE RLS (10 social_finance + 5 bullion)
    SELECT COUNT(*) INTO v_bad_fks
    FROM pg_constraint con
    JOIN pg_class src ON src.oid = con.conrelid
    JOIN pg_namespace sn ON sn.oid = src.relnamespace
    JOIN pg_class dst ON dst.oid = con.confrelid
    JOIN pg_namespace dn ON dn.oid = dst.relnamespace
    WHERE con.contype = 'f'
      AND sn.nspname IN ('social_finance', 'bullion')
      AND dn.nspname IN ('accounting', 'market_intel', 'reporting');
    IF v_bad_fks <> 0 THEN RAISE EXCEPTION 'CHECK_1_FAIL: % illegal FK(s)!', v_bad_fks; END IF;

    SELECT COUNT(*) INTO v_sf_rls  FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='social_finance' AND c.relkind='r' AND c.relrowsecurity AND c.relforcerowsecurity;
    SELECT COUNT(*) INTO v_bul_rls FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='bullion'        AND c.relkind='r' AND c.relrowsecurity AND c.relforcerowsecurity;
    IF v_sf_rls <> 10 OR v_bul_rls <> 5 THEN
        RAISE EXCEPTION 'CHECK_1_FAIL: FORCE RLS mismatch sf=% bul=%', v_sf_rls, v_bul_rls;
    END IF;
    RAISE NOTICE 'PASS CHECK 1 (Strict DAG: 0 illegal FKs; FORCE RLS sf=10/10, bul=5/5)';

    -- Fixtures
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-14-MKR', 'Maker 14', 'ID', 'KCP-MLG-DINOYO', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_maker;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-14-CHK', 'Checker 14', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_checker;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-14-DPS', 'DPS 14', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_dps;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-14-BUL', 'Bullion Officer 14', 'ID', 'HO-BULLION-01', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_bul;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-14-MGR', 'KC Mgr 14', 'ID', 'KC-MLG-SUPRAPTO', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_mgr;

    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_maker,   'u14_mkr') RETURNING user_id INTO v_u_maker;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_checker, 'u14_chk') RETURNING user_id INTO v_u_checker;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_dps,     'u14_dps') RETURNING user_id INTO v_u_dps;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_bul,     'u14_bul') RETURNING user_id INTO v_u_bul;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_mgr,     'u14_mgr') RETURNING user_id INTO v_u_mgr;

    INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
    VALUES
        (v_u_dps, v_s_dps, 'DPS_SC_MEM', 'HO-00',           'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker),
        (v_u_bul, v_s_bul, 'BUL_UNIT',   'HO-BULLION-01',   'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker),
        (v_u_mgr, v_s_mgr, 'BR_MGR',     'KC-MLG-SUPRAPTO', 'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker);
    INSERT INTO security_iam.user_permission_overrides (user_id, staff_id, effect, override_type, target_key, valid_period, reason_code, maker_user_id, checker_user_id)
    VALUES (v_u_mgr, v_s_mgr, 'DENY', 'OFFICE', 'KCP-MLG-SOETTA', tstzrange(now() - interval '1 hour', now() + interval '1 day', '[)'), 'COI_14', v_u_maker, v_u_checker);

    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES ('ID', 'HO-00', 'ID_FATWA_25Y', 'social_finance', 'dps-14', 'DPS_OPINI', 'bss-worm', 's3://bss/dps14.pdf', 'v1', 'application/pdf', 1024, repeat('4',64), DATE '2051-12-27', v_u_dps) RETURNING document_id INTO v_doc_dps;

    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'social_finance', 'fund_movements',          '{"m":1}'::jsonb, repeat('1',64), v_b_date, 1, 4, v_u_checker, v_s_checker, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_wy;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'social_finance', 'fund_movements',          '{"m":2}'::jsonb, repeat('2',64), v_b_date, 1, 4, v_u_checker, v_s_checker, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_wqf_bad;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'social_finance', 'fund_movements',          '{"m":3}'::jsonb, repeat('3',64), v_b_date, 1, 4, v_u_checker, v_s_checker, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_qh_bad;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'KCP-MLG-DINOYO', 'social_finance', 'zakat_asnaf_allocations', '{"z":1}'::jsonb, repeat('4',64), v_b_date, 1, 4, v_u_maker,   v_s_maker,   'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_zbatch;
    INSERT INTO platform_ops.approval_tickets (permission_code, office_code, target_schema, target_table, payload_json, payload_sha256, captured_business_date, captured_epoch_no, required_eyes, maker_user_id, maker_staff_id, status)
    VALUES ('APPROVE_CIF', 'HO-BULLION-01',  'bullion',        'gold_movements',          '{"g":1}'::jsonb, repeat('5',64), v_b_date, 1, 4, v_u_checker, v_s_checker, 'AWAITING_APPROVAL') RETURNING ticket_id INTO v_tkt_au_lock;
    UPDATE platform_ops.approval_tickets SET status = 'APPROVED_EXECUTED'
    WHERE ticket_id IN (v_tkt_wy, v_tkt_wqf_bad, v_tkt_qh_bad, v_tkt_zbatch, v_tkt_au_lock);

    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, party_roles, legal_name, display_name, kyc_status, activated_on)
    VALUES
        ('CIF-14-DIN', 'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', ARRAY['CUSTOMER'], 'Beneficiary D', 'Ben D', 'ACTIVE', v_b_date - 30),
        ('CIF-14-SOE', 'ID', 'KCP-MLG-SOETTA', 'INDIVIDUAL', ARRAY['CUSTOMER'], 'Beneficiary S', 'Ben S', 'ACTIVE', v_b_date - 30);
    SELECT party_id INTO v_party_d FROM party.parties WHERE cif_no = 'CIF-14-DIN';
    SELECT party_id INTO v_party_s FROM party.parties WHERE cif_no = 'CIF-14-SOE';

    -- CHECK 2: COA exact binding + Tahbis al-Asl (263100 inviolable, 263200 distributable!)
    INSERT INTO social_finance.custodial_funds (fund_code, fund_name, jurisdiction_code, office_code, currency_code, fund_kind, control_gl_code, is_perpetual_principal)
    VALUES
        ('ZKT-MUZ-14',  'Zakat Trust 14',    'ID', 'KCP-MLG-DINOYO', 'IDR', 'ZAKAT_TRUST_MUZAKKI',           '261100', FALSE),
        ('WQF-PRP-14',  'Cash Waqf 14',      'ID', 'KCP-MLG-DINOYO', 'IDR', 'CASH_WAQF_PERPETUAL',           '263100', TRUE),
        ('WQF-YLD-14',  'Waqf Yield 14',     'ID', 'KCP-MLG-DINOYO', 'IDR', 'CASH_WAQF_DISTRIBUTABLE_YIELD', '263200', FALSE),
        ('QH-SOC-14',   'Social QH Pool 14', 'ID', 'KCP-MLG-SOETTA', 'IDR', 'QARDHUL_HASAN_REVOLVING',       '262400', FALSE);
    SELECT fund_id INTO v_f_zakat  FROM social_finance.custodial_funds WHERE fund_code = 'ZKT-MUZ-14';
    SELECT fund_id INTO v_f_waqf   FROM social_finance.custodial_funds WHERE fund_code = 'WQF-PRP-14';
    SELECT fund_id INTO v_f_wyield FROM social_finance.custodial_funds WHERE fund_code = 'WQF-YLD-14';
    SELECT fund_id INTO v_f_qh     FROM social_finance.custodial_funds WHERE fund_code = 'QH-SOC-14';

    INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, idempotency_key, recorded_by_staff_id)
    VALUES
        (v_f_waqf,   'WAQF_ENDOWMENT_IN',   'CREDIT', 10000000, v_b_date, 'sf-wqf-in', v_s_maker),
        (v_f_wyield, 'WAQF_YIELD_CREDITED', 'CREDIT',   500000, v_b_date, 'sf-wy-in',  v_s_maker),
        (v_f_zakat,  'MUZAKKI_INFLOW',      'CREDIT',      100, v_b_date, 'sf-zk-in',  v_s_maker);

    v_raised := FALSE;
    BEGIN
        INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, approval_ticket_id, idempotency_key, recorded_by_staff_id)
        VALUES (v_f_waqf, 'MAUQUF_ALAIH_DISBURSEMENT', 'DEBIT', 1000, v_b_date, v_tkt_wqf_bad, 'sf-wqf-bad', v_s_maker);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%WAQF_PERPETUAL_PRINCIPAL_INVIOLABLE%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2_FAIL: perpetual Cash Waqf principal debit was allowed!'; END IF;

    INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, approval_ticket_id, idempotency_key, recorded_by_staff_id)
    VALUES (v_f_wyield, 'MAUQUF_ALAIH_DISBURSEMENT', 'DEBIT', 200000, v_b_date, v_tkt_wy, 'sf-wy-out', v_s_maker);
    RAISE NOTICE 'PASS CHECK 2 (Tahbis al-Asl blocked 263100 debit; 263200 yield disbursement passed)';

    -- CHECK 3: 8-Asnaf Amil <= 12.5% cap + Hamilton 0-cent sum
    INSERT INTO social_finance.zakat_asnaf_allocations (fund_id, jurisdiction_code, currency_code, distribution_date, total_distributable_minor, approval_ticket_id, dps_approved_by_staff_id)
    VALUES (v_f_zakat, 'ID', 'IDR', v_b_date, 100, v_tkt_zbatch, v_s_dps) RETURNING allocation_batch_id INTO v_zbatch_id;

    v_raised := FALSE;
    BEGIN
        PERFORM social_finance.fn_allocate_zakat_8asnaf_hamilton(
            v_zbatch_id,
            '[{"asnaf_category":"AMIL","weight_bps":2000},{"asnaf_category":"FAKIR","weight_bps":8000}]'::jsonb
        );
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%AMIL_CAP_EXCEEDED%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_3a_FAIL: AMIL > 12.5%% allowed!'; END IF;

    SELECT social_finance.fn_allocate_zakat_8asnaf_hamilton(
        v_zbatch_id,
        '[{"asnaf_category":"FAKIR","weight_bps":3333},{"asnaf_category":"MISKIN","weight_bps":3333},{"asnaf_category":"AMIL","weight_bps":1250},{"asnaf_category":"GHARIMIN","weight_bps":2084}]'::jsonb
    ) INTO v_sum;
    IF v_sum <> 100 THEN RAISE EXCEPTION 'CHECK_3b_FAIL: expected 100, got %', v_sum; END IF;
    RAISE NOTICE 'PASS CHECK 3 (8-Asnaf Amil <=12.5%% enforced + Hamilton exact sum=100/100)';

    -- CHECK 4: Social QH isolation (262400 required)
    v_raised := FALSE;
    BEGIN
        INSERT INTO social_finance.fund_movements (fund_id, movement_kind, direction, amount_minor, business_date, approval_ticket_id, idempotency_key, recorded_by_staff_id)
        VALUES (v_f_zakat, 'SOCIAL_QH_DISBURSEMENT', 'DEBIT', 10, v_b_date, v_tkt_qh_bad, 'sf-qh-bad', v_s_maker);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%SOCIAL_QH_POOL_REQUIRED%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4_FAIL: QH disbursement from Zakat fund allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 4 (Social QH disbursement blocked outside 262400 pool)';

    -- CHECK 5: PPI/CIBEST GIST non-overlap + reporting view
    INSERT INTO social_finance.impact_surveys (survey_code, jurisdiction_code, methodology, survey_name, description, country_code, valid_period)
    VALUES ('CIBEST_ID_2026', 'ID', 'COMBINED_PPI_CIBEST', 'CIBEST + PPI Indonesia', 'Text description fixes Fineract int32 bug!', 'ID', daterange(v_b_date - 30, NULL, '[)'))
    RETURNING survey_id INTO v_survey_id;

    INSERT INTO social_finance.impact_lookup_tables (survey_id, lookup_key, score_range, poverty_likelihood_bps, label_text)
    VALUES (v_survey_id, 'PPI_NAT_100', int4range(0, 50, '[)'), 8500, 'High poverty risk');
    v_raised := FALSE;
    BEGIN
        INSERT INTO social_finance.impact_lookup_tables (survey_id, lookup_key, score_range, poverty_likelihood_bps, label_text)
        VALUES (v_survey_id, 'PPI_NAT_100', int4range(40, 80, '[)'), 4000, 'Overlapping band');
    EXCEPTION WHEN exclusion_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5_FAIL: overlapping PPI score range allowed!'; END IF;

    INSERT INTO social_finance.impact_scorecards (survey_id, party_id, office_code, linked_fund_id, assessment_wave, assessment_date, total_score, material_score, spiritual_score, cibest_quadrant, poverty_likelihood_bps, is_graduated_to_muzakki, enumerator_staff_id)
    VALUES (v_survey_id, v_party_d, 'KCP-MLG-DINOYO', v_f_zakat, 'ENDLINE_12M', v_b_date, 78, 40, 38, 'Q1_SEJAHTERA', 1200, TRUE, v_s_maker);
    RAISE NOTICE 'PASS CHECK 5 (PPI/CIBEST TEXT desc + GIST non-overlap + scorecard recorded)';

    -- CHECK 6: POJK 17/2024 Vault dual custody + BUL_UNIT segregation + non-rehypothecatable 912100
    v_raised := FALSE;
    BEGIN
        INSERT INTO bullion.vault_inventory_bars (sku_code, serial_number, assay_cert_no, vault_office_code, custody_ring, owner_party_id, custodian_a_staff_id, custodian_b_staff_id, received_on)
        VALUES ('GOLD_BAR_10G_ANTAM', 'SN-NO-BUL', 'AS-1', 'HO-BULLION-01', 'CUSTOMER_PENITIPAN_OBS_912100', v_party_d, v_s_maker, v_s_checker, v_b_date);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%POJK17_BUL_UNIT_REQUIRED%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_6a_FAIL: vault bar allowed without BUL_UNIT custodian!'; END IF;

    INSERT INTO bullion.vault_inventory_bars (sku_code, serial_number, assay_cert_no, vault_office_code, custody_ring, owner_party_id, custodian_a_staff_id, custodian_b_staff_id, received_on)
    VALUES ('GOLD_BAR_10G_ANTAM', 'SN-OK-BUL', 'AS-2', 'HO-BULLION-01', 'CUSTOMER_PENITIPAN_OBS_912100', v_party_d, v_s_bul, v_s_checker, v_b_date)
    RETURNING bar_id INTO v_bar_ok;

    v_raised := FALSE;
    BEGIN
        UPDATE bullion.vault_inventory_bars SET custody_ring = 'BANK_PROPRIETARY_ON_BS_142100' WHERE serial_number = 'SN-OK-BUL';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%BULLION_RING_COMMINGLING_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_6b_FAIL: Penitipan Emas commingled to proprietary!'; END IF;
    RAISE NOTICE 'PASS CHECK 6 (POJK 17/2024 BUL_UNIT enforced + Penitipan commingling BLOCKED)';

    -- CHECK 7: Real 1:1 9999 mg bar deposit + non-rehypothecatable 912100 + Sarf T+2 + zero gold Riba al-Fadl
    INSERT INTO bullion.custody_accounts (account_no, party_id, office_code, account_kind, control_gl_code, opened_on)
    VALUES
        ('AU91200001', v_party_d, 'KCP-MLG-DINOYO', 'PENITIPAN_ALLOCATED_OBS', '912100', v_b_date - 5),
        ('AU14220001', v_party_d, 'KCP-MLG-DINOYO', 'BULLION_QARDH_FINANCING', '142200', v_b_date - 5),
        ('AU14210001', v_party_d, 'KCP-MLG-DINOYO', 'BULLION_TRADING_SPOT',    '142100', v_b_date - 5);
    SELECT bullion_account_id INTO v_b_acct_pen FROM bullion.custody_accounts WHERE account_no = 'AU91200001';
    SELECT bullion_account_id INTO v_b_acct_qhd FROM bullion.custody_accounts WHERE account_no = 'AU14220001';
    SELECT bullion_account_id INTO v_b_acct_spt FROM bullion.custody_accounts WHERE account_no = 'AU14210001';

    INSERT INTO bullion.gold_movements (bullion_account_id, bar_id, movement_kind, direction, fine_weight_mg, business_date, settlement_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_b_acct_pen, v_bar_ok, 'PHYSICAL_DEPOSIT_CUSTODY', 'CREDIT', 9999, v_b_date, v_b_date, 'au-dep-1', v_s_bul);

    v_raised := FALSE;
    BEGIN
        INSERT INTO bullion.gold_movements (bullion_account_id, movement_kind, direction, fine_weight_mg, business_date, settlement_date, approval_ticket_id, idempotency_key, recorded_by_staff_id)
        VALUES (v_b_acct_pen, 'RAHN_PLEDGE_LOCK', 'DEBIT', 1000, v_b_date, v_b_date, v_tkt_au_lock, 'au-lock-bad', v_s_bul);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%BULLION_PENITIPAN_NON_REHYPOTHECATABLE%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_7a_FAIL: Penitipan Emas pledge lock allowed!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO bullion.gold_movements (bullion_account_id, movement_kind, direction, fine_weight_mg, business_date, settlement_date, idempotency_key, recorded_by_staff_id)
        VALUES (v_b_acct_spt, 'SPOT_PURCHASE_T0', 'CREDIT', 5000, v_b_date, v_b_date + 3, 'au-t3-bad', v_s_bul);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%SHARIA_SARF_SPOT_T2_EXCEEDED%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_7b_FAIL: T+3 spot gold trade allowed!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO bullion.gold_movements (bullion_account_id, movement_kind, direction, fine_weight_mg, fiat_currency_code, fiat_settlement_minor, business_date, settlement_date, idempotency_key, recorded_by_staff_id)
        VALUES (v_b_acct_qhd, 'BULLION_QARDH_REPAY_EXACT_WEIGHT', 'CREDIT', 5000, 'IDR', 100000, v_b_date, v_b_date, 'au-qhd-riba', v_s_bul);
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%SHARIA_GOLD_RIBA_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_7c_FAIL: gold Qardh fiat markup allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 7 (Exact 9999mg bar 1:1 + Non-rehypothecatable 912100 + Sarf T+2 + zero gold Riba al-Fadl)';

    -- CHECK 8: EXACT 1:1 recon snapshot (9999 / 9999) + reporting views + REAL `app_core_runtime` RLS
    INSERT INTO bullion.reconciliation_snapshots (jurisdiction_code, vault_office_code, business_date, custody_ring, physical_vault_fine_mg, ledger_liability_fine_mg, verified_by_custodian_a, verified_by_custodian_b)
    VALUES ('ID', 'HO-BULLION-01', v_b_date, 'CUSTOMER_PENITIPAN_OBS_912100', 9999, 9999, v_s_bul, v_s_checker);

    SELECT is_fully_backed_1to1 INTO v_backed FROM reporting.v_bullion_1to1_coverage_status WHERE vault_office_code = 'HO-BULLION-01';
    IF NOT COALESCE(v_backed, FALSE) THEN RAISE EXCEPTION 'CHECK_8a_FAIL: expected 1:1 backed=true!'; END IF;

    SET LOCAL ROLE app_core_runtime;
    PERFORM set_config('app.user_id', v_u_mgr::TEXT, TRUE);
    PERFORM set_config('app.active_role', 'BR_MGR', TRUE);
    SELECT COUNT(*) INTO v_cnt FROM social_finance.custodial_funds WHERE office_code = 'KCP-MLG-SOETTA';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_8b_FAIL: KC Mgr bypassed DENY OFFICE on Soetta social fund!'; END IF;
    SELECT COUNT(*) INTO v_cnt FROM reporting.v_social_finance_cibest_impact WHERE office_code = 'KCP-MLG-DINOYO';
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'CHECK_8c_FAIL: KC Mgr expected 1 Dinoyo CIBEST row, got %', v_cnt; END IF;
    RESET ROLE;
    RAISE NOTICE 'PASS CHECK 8 (Exact 9999/9999 1:1 recon view + CIBEST view + REAL app_core_runtime FORCE RLS)';

    RAISE NOTICE '=== SLICE 014 VERIFY COMPLETE: 8/8 ADVERSARIAL CHECKS PASSED ===';
END;
$$;

ROLLBACK;
