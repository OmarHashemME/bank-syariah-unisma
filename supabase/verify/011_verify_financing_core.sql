-- ============================================================================
-- VERIFICATION SUITE 011: 6-EYES RED-TEAM ADVERSARIAL SUITE (`T4 financing` CORE)
--   Tests ALL 12 invariants:
--     1. 18-Schema Strict DAG (0 illegal FKs) & 100% FORCE RLS (ori=8, fin=30)
--     2. `party_addresses` 4-Country Geo Auto-Sync & Drift Block (ID/MY/SA/BH)
--     3. `credit_bureau_checks` PII/Secret Firewall & Mandatory SLIK Gate
--     4. Anti-Genesis-Teleportation, 1:1 Type Mismatch & `QARDH` Zero-Markup
--     5. Murabaha & Tawarruq Stage-2 Qabdh, Double-Sale & BO >=33.33% 'Inah Loop
--     6. Salam Upfront Ra's al-Mal (ID 0d vs BH <=3d) & Istishna Non-Linkage
--     7. IMBT Separate Title-Transfer Deed, Unilateral Wa'd & Lessor Dhaman
--     8. MMQ / Mudharabah Capital Guarantee Ban & Exact BIGINT 1/3 Loss Ratio
--     9. Fatwa 153/2022 Mandatory Ibra', Ta'zir Solvency/SAMA Ban & CASH_BASED
--    10. Anti-Qalb al-Dayn & Restructuring Margin Inflation
--    11. Double-Reversal, Reversal-of-Reversal, Cross-Contract FK, Hold Reuse, PDC & Kafalah
--    12. Live `app_core_runtime` FORCE RLS + Trigger-Only Helper Block (42501)
-- Safe to run repeatedly: ends with `RAISE EXCEPTION 'CLEAN_ROLLBACK_OK';`.
-- ============================================================================

DO $$
DECLARE
    v_cnt           INT;
    v_bad_fks       INT;
    v_ori_rls       INT;
    v_fin_rls       INT;
    v_blocked       BOOLEAN;

    -- Staff & users
    v_s_maker       UUID;
    v_s_checker     UUID;
    v_s_dps         UUID;
    v_s_mgr         UUID;
    v_s_dinoyo      UUID;
    v_u_maker       UUID;
    v_u_checker     UUID;
    v_u_dps         UUID;
    v_u_mgr         UUID;
    v_u_dinoyo      UUID;

    -- Docs & tickets
    v_doc_dps       UUID;
    v_doc_akad      UUID;
    v_doc_hibah     UUID;
    v_doc_qabdh     UUID;
    v_doc_lpa       UUID;
    v_doc_loss      UUID;
    v_ticket_ok     UUID;

    -- Parties
    v_p_cust        UUID;
    v_p_insolv      UUID;
    v_p_sup_ok      UUID;
    v_p_buyer_ok    UUID;
    v_p_buyer_bo    UUID;
    v_p_guar        UUID;

    -- Geo IDs
    v_geo_din       BIGINT;
    v_geo_kl        BIGINT;
    v_geo_bh317     BIGINT;
    v_addr_id       UUID;
    v_city          TEXT;
    v_prov          TEXT;

    -- Deposit products/accounts/txns/holds
    v_dp_prod       UUID;
    v_dep_din       UUID;
    v_dep_soe       UUID;
    v_dep_guar      UUID;
    v_dep_txn_disb  UUID;
    v_hold_guar     UUID;

    -- Collateral
    v_col_id        UUID;
    v_lien_id       UUID;

    -- Financing products
    v_prod_mrb      UUID;
    v_prod_mrb_cash UUID;
    v_prod_twq_id   UUID;
    v_prod_twq_my   UUID;
    v_prod_salam_id UUID;
    v_prod_salam_bh UUID;
    v_prod_ist_id   UUID;
    v_prod_imbt     UUID;
    v_prod_mud      UUID;
    v_prod_mmq      UUID;
    v_prod_qardh    UUID;
    v_prod_mrb_sa   UUID;

    -- Applications / Wa'd / Trade Assets
    v_app_mrb1      UUID;
    v_app_mrb2      UUID;
    v_app_mrb_soe   UUID;
    v_app_mrb_cash  UUID;
    v_app_mrb_sa    UUID;
    v_app_twq_id    UUID;
    v_app_twq_my    UUID;
    v_app_salam_id  UUID;
    v_app_salam_bh  UUID;
    v_app_ist_id    UUID;
    v_app_imbt      UUID;
    v_app_mud       UUID;
    v_app_mmq       UUID;
    v_app_qardh     UUID;
    v_wad_imbt      UUID;
    v_po_ok         UUID;
    v_grn_ok        UUID;
    v_unit_qabdh    UUID;
    v_unit_ijarah   UUID;

    -- Contracts / schedules / txs / charges
    v_c_mrb1        UUID;
    v_c_mrb2        UUID;
    v_c_mrb_soe     UUID;
    v_c_mrb_cash    UUID;
    v_c_mrb_sa      UUID;
    v_c_twq_id      UUID;
    v_c_twq_my      UUID;
    v_c_salam_id    UUID;
    v_c_salam_bh    UUID;
    v_c_ist_id      UUID;
    v_c_imbt        UUID;
    v_c_mud         UUID;
    v_c_mmq         UUID;
    v_c_qardh       UUID;
    v_sv_mrb1_v1    UUID;
    v_sv_mrb1_v2    UUID;
    v_sv_soe_v1     UUID;
    v_sv_mrb2_v1    UUID;
    v_sv_salam_id   UUID;
    v_sv_salam_bh   UUID;
    v_sv_imbt       UUID;
    v_sv_mrb_sa     UUID;
    v_sch_mrb1_1    UUID;
    v_sch_mrb1_2    UUID;
    v_sch_soe_1     UUID;
    v_tx_disb       UUID;
    v_tx_repay      UUID;
    v_tx_rev        UUID;
    v_def_item      UUID;
    v_ch_id         UUID;
    v_req_id        UUID;
    v_g_id          UUID;
    v_g_bh_id       UUID;
    v_b_date        DATE := DATE '2026-12-25';
    v_batch_fwd     BIGINT;
    v_acc_141100    BIGINT;
    v_acc_101100    BIGINT;
BEGIN
    -- ========================================================================
    -- CHECK 1: 18-Schema Strict DAG & 100% FORCE RLS (`origination=8`, `financing=30`)
    -- ========================================================================
    SELECT COUNT(*) INTO v_bad_fks
    FROM pg_constraint c
    JOIN pg_class src ON src.oid = c.conrelid
    JOIN pg_namespace sn ON sn.oid = src.relnamespace
    JOIN pg_class tgt ON tgt.oid = c.confrelid
    JOIN pg_namespace tn ON tn.oid = tgt.relnamespace
    WHERE c.contype = 'f'
      AND (
          (sn.nspname = 'origination' AND tn.nspname NOT IN ('origination','ref_data','security_iam','platform_ops','doc_registry','party','product_factory','collateral'))
          OR (sn.nspname = 'financing' AND tn.nspname NOT IN ('financing','ref_data','security_iam','platform_ops','doc_registry','party','product_factory','collateral','origination','trade_asset','funding'))
          OR (sn.nspname = 'funding'   AND tn.nspname = 'financing')
          OR (sn.nspname = 'trade_asset' AND tn.nspname = 'financing')
      );
    IF v_bad_fks <> 0 THEN RAISE EXCEPTION 'CHECK_1_FAIL: found % illegal DAG FK(s)!', v_bad_fks; END IF;

    SELECT COUNT(*) INTO v_ori_rls FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='origination' AND c.relkind='r' AND c.relrowsecurity AND c.relforcerowsecurity;
    SELECT COUNT(*) INTO v_fin_rls FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='financing'   AND c.relkind='r' AND c.relrowsecurity AND c.relforcerowsecurity;
    IF v_ori_rls < 8 OR v_fin_rls < 30 THEN
        RAISE EXCEPTION 'CHECK_1_FAIL: FORCE RLS expected ori>=8 fin>=30, got ori=% fin=%', v_ori_rls, v_fin_rls;
    END IF;
    RAISE NOTICE 'PASS CHECK 1 (18-Schema DAG: 0 illegal FKs; 100%% FORCE RLS ori>=8/8 (%), fin>=30/30 (%))', v_ori_rls, v_fin_rls;

    -- ========================================================================
    -- CHECK 2: `party_addresses` 4-Country Geo Auto-Sync & Drift Block
    -- ========================================================================
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-11-MKR', 'Maker 11', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_maker;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-11-CHK', 'Checker 11', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_checker;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-11-DPS', 'DPS 11', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_dps;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-11-MGR', 'KC Mgr 11', 'ID', 'KC-MLG-SUPRAPTO', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_mgr;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-11-DIN', 'Dinoyo RM 11', 'ID', 'KCP-MLG-DINOYO', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_dinoyo;

    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_maker,   'u_11_mkr') RETURNING user_id INTO v_u_maker;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_checker, 'u_11_chk') RETURNING user_id INTO v_u_checker;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_dps,     'u_11_dps') RETURNING user_id INTO v_u_dps;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_mgr,     'u_11_mgr') RETURNING user_id INTO v_u_mgr;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_dinoyo,  'u_11_din') RETURNING user_id INTO v_u_dinoyo;

    INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
    VALUES
        (v_u_dps,    v_s_dps,    'DPS_SC_MEM', 'HO-00',           'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker),
        (v_u_mgr,    v_s_mgr,    'BR_MGR',     'KC-MLG-SUPRAPTO', 'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker),
        (v_u_dinoyo, v_s_dinoyo, 'BR_RET_RM',  'KCP-MLG-DINOYO',  'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker);

    -- KC Manager DENY OFFICE on Soetta (for CHECK 12 RLS test!)
    INSERT INTO security_iam.user_permission_overrides (user_id, staff_id, effect, override_type, target_key, valid_period, reason_code, maker_user_id, checker_user_id)
    VALUES (v_u_mgr, v_s_mgr, 'DENY', 'OFFICE', 'KCP-MLG-SOETTA', tstzrange(now() - interval '1 hour', now() + interval '1 day', '[)'), 'COI_RECUSAL_11', v_u_maker, v_u_checker);

    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, party_roles, legal_name, display_name, kyc_status, solvency_status, activated_on)
    VALUES
        ('CIF-11-CUST',   'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', ARRAY['CUSTOMER'],            'Omar Customer 11',   'Omar11',    'ACTIVE', 'SOLVENT',            DATE '2026-12-01'),
        ('CIF-11-INSOLV', 'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', ARRAY['CUSTOMER'],            'Distressed Debtor',  'Insolv11',  'ACTIVE', 'INSOLVENT_DISTRESSED', DATE '2026-12-01'),
        ('CIF-11-SUPOK',  'ID', 'HO-00',          'CORPORATE',  ARRAY['COMMERCIAL_SUPPLIER'], 'PT Clean Vendor 11', 'SupOK11',   'ACTIVE', 'SOLVENT',            DATE '2026-12-01'),
        ('CIF-11-BUYOK',  'ID', 'HO-00',          'CORPORATE',  ARRAY['COMMERCIAL_SUPPLIER'], 'PT Clean Buyer 11',  'BuyOK11',   'ACTIVE', 'SOLVENT',            DATE '2026-12-01'),
        ('CIF-11-BUYBO',  'ID', 'HO-00',          'CORPORATE',  ARRAY['COMMERCIAL_SUPPLIER'], 'PT Shell Buyer 40',  'BuyBO11',   'ACTIVE', 'SOLVENT',            DATE '2026-12-01'),
        ('CIF-11-GUAR',   'ID', 'KCP-MLG-SOETTA', 'INDIVIDUAL', ARRAY['GUARANTOR'],           'Kafil Soetta 11',    'Guar11',    'ACTIVE', 'SOLVENT',            DATE '2026-12-01');

    SELECT party_id INTO v_p_cust     FROM party.parties WHERE cif_no = 'CIF-11-CUST';
    SELECT party_id INTO v_p_insolv   FROM party.parties WHERE cif_no = 'CIF-11-INSOLV';
    SELECT party_id INTO v_p_sup_ok   FROM party.parties WHERE cif_no = 'CIF-11-SUPOK';
    SELECT party_id INTO v_p_buyer_ok FROM party.parties WHERE cif_no = 'CIF-11-BUYOK';
    SELECT party_id INTO v_p_buyer_bo FROM party.parties WHERE cif_no = 'CIF-11-BUYBO';
    SELECT party_id INTO v_p_guar     FROM party.parties WHERE cif_no = 'CIF-11-GUAR';

    INSERT INTO party.party_corporate_profiles (party_id, legal_form, incorporation_no, supplier_verification_status, supplier_verified_by_uid, supplier_verified_at, beneficial_owners_json)
    VALUES
        (v_p_sup_ok,   'PT', 'NIB-11-SUP', 'VERIFIED', v_u_checker, now(), '[]'::jsonb),
        (v_p_buyer_ok, 'PT', 'NIB-11-BYO', 'VERIFIED', v_u_checker, now(), '[]'::jsonb),
        (v_p_buyer_bo, 'PT', 'NIB-11-BYB', 'VERIFIED', v_u_checker, now(), jsonb_build_array(jsonb_build_object('party_id', v_p_sup_ok::TEXT, 'ownership_bps', 4000)));

    -- Geo auto-sync tests
    SELECT geo_location_id INTO v_geo_din   FROM ref_data.geo_locations WHERE geo_code = 'ID_JI_MLG_DINOYO';
    SELECT geo_location_id INTO v_geo_kl    FROM ref_data.geo_locations WHERE geo_code = 'MY_14_KL';
    SELECT geo_location_id INTO v_geo_bh317 FROM ref_data.geo_locations WHERE geo_code = 'BH_13_BLK_317';

    -- Auto-fill NULL city_kabupaten & province_state for Malang Dinoyo
    INSERT INTO party.party_addresses (party_id, address_type, jurisdiction_code, street_line_1, city_kabupaten, province_state, leaf_geo_location_id, postal_code)
    VALUES (v_p_cust, 'RESIDENTIAL_DOMISILI', 'ID', 'Jl. MT Haryono 193', NULL, NULL, v_geo_din, '65144')
    RETURNING address_id, city_kabupaten, province_state INTO v_addr_id, v_city, v_prov;
    IF v_city <> 'Kota Malang' OR v_prov <> 'Jawa Timur' THEN
        RAISE EXCEPTION 'CHECK_2_FAIL: expected auto-fill Kota Malang / Jawa Timur, got % / %', v_city, v_prov;
    END IF;

    -- Malaysia WP Kuala Lumpur accepts WP name
    INSERT INTO party.party_addresses (party_id, address_type, jurisdiction_code, street_line_1, city_kabupaten, province_state, leaf_geo_location_id, postal_code)
    VALUES (v_p_cust, 'OFFICE_BUSINESS', 'MY', 'Jalan Ampang 1', 'WP Kuala Lumpur', 'WP Kuala Lumpur', v_geo_kl, '50450');

    -- Bahrain Block 317 (Governorate -> Block) auto-fills cleanly
    INSERT INTO party.party_addresses (party_id, address_type, jurisdiction_code, street_line_1, city_kabupaten, province_state, leaf_geo_location_id, country_address_fields)
    VALUES (v_p_cust, 'CORRESPONDENCE', 'BH', '', NULL, NULL, v_geo_bh317, '{"block_no":"317","road_no":"1702","building_no":"45"}'::jsonb);

    -- Mismatched Kabupaten Malang on Kota Malang leaf MUST fail!
    v_blocked := FALSE;
    BEGIN
        INSERT INTO party.party_addresses (party_id, address_type, jurisdiction_code, street_line_1, city_kabupaten, province_state, leaf_geo_location_id, postal_code)
        VALUES (v_p_cust, 'LEGAL_KTP', 'ID', 'Jl. Test', 'Kabupaten Malang', 'Jawa Timur', v_geo_din, '65144');
    EXCEPTION WHEN check_violation THEN IF SQLERRM LIKE '%ADDRESS_GEO_LABEL_MISMATCH%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_2_FAIL: Kabupaten Malang accepted on Kota Malang Dinoyo leaf!'; END IF;
    RAISE NOTICE 'PASS CHECK 2 (party_addresses 4-country geo auto-sync ID/MY/BH & Kabupaten vs Kota drift block!)';

    -- Seed shared docs & approved ticket
    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES
        ('ID', 'HO-00',          'ID_FATWA_25Y', 'product_factory', 'dps-11',   'DPS_OPINI',     'bss-worm', 's3://bss/dps11.pdf',   'v1', 'application/pdf', 1024, repeat('a',64), DATE '2051-12-27', v_u_maker) RETURNING document_id INTO v_doc_dps;
    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES
        ('ID', 'KCP-MLG-DINOYO', 'ID_AKAD_10Y',  'financing',       'akad-11',  'AKAD_SIGNED',   'bss-worm', 's3://bss/akad11.pdf',  'v1', 'application/pdf', 2048, repeat('b',64), DATE '2036-12-27', v_u_maker) RETURNING document_id INTO v_doc_akad;
    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES
        ('ID', 'KCP-MLG-DINOYO', 'ID_AKAD_10Y',  'financing',       'hibah-11', 'HIBAH_DEED',    'bss-worm', 's3://bss/hibah11.pdf', 'v1', 'application/pdf', 2048, repeat('c',64), DATE '2036-12-27', v_u_maker) RETURNING document_id INTO v_doc_hibah;
    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES
        ('ID', 'KCP-MLG-DINOYO', 'ID_AKAD_10Y',  'trade_asset',     'qbd-11',   'QABDH_BAST',    'bss-worm', 's3://bss/qbd11.pdf',   'v1', 'application/pdf', 2048, repeat('d',64), DATE '2036-12-27', v_u_maker) RETURNING document_id INTO v_doc_qabdh;
    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES
        ('ID', 'KCP-MLG-DINOYO', 'ID_AKAD_10Y',  'collateral',      'lpa-11',   'LPA_APPRAISAL', 'bss-worm', 's3://bss/lpa11.pdf',   'v1', 'application/pdf', 2048, repeat('e',64), DATE '2036-12-27', v_u_maker) RETURNING document_id INTO v_doc_lpa;
    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES
        ('ID', 'KCP-MLG-DINOYO', 'ID_AKAD_10Y',  'financing',       'loss-11',  'LOSS_PROOF',    'bss-worm', 's3://bss/loss11.pdf',  'v1', 'application/pdf', 1024, repeat('f',64), DATE '2036-12-27', v_u_maker) RETURNING document_id INTO v_doc_loss;

    INSERT INTO platform_ops.approval_tickets (
        permission_code, office_code, target_schema, target_table,
        payload_json, payload_sha256, captured_business_date, captured_epoch_no,
        required_eyes, maker_user_id, maker_staff_id, status
    ) VALUES (
        'APPROVE_CIF', 'KCP-MLG-DINOYO', 'financing', 'restructuring_requests',
        '{"ok":true}'::jsonb, repeat('0',64), v_b_date, 1,
        4, v_u_maker, v_s_maker, 'AWAITING_APPROVAL'
    ) RETURNING ticket_id INTO v_ticket_ok;
    UPDATE platform_ops.approval_tickets SET status = 'APPROVED_EXECUTED' WHERE ticket_id = v_ticket_ok;

    -- Seed funding deposit accounts, disbursement txn & guarantor hold (at Soetta for cross-branch test!)
    INSERT INTO product_factory.deposit_products (product_code, short_name, display_name, jurisdiction_code, currency_code, deposit_category, akad_type, control_gl_code, dps_approval_doc_id, dps_approved_by_staff_id, status)
    VALUES ('DEP-11', 'DEP11', 'Wadiah 11', 'ID', 'IDR', 'DEMAND_SAVINGS', 'WADIAH_YAD_DHAMANAH', '211100', v_doc_dps, v_s_dps, 'ACTIVE')
    RETURNING product_id INTO v_dp_prod;

    INSERT INTO funding.deposit_accounts (account_no, party_id, product_id, office_code, currency_code, status, activated_on)
    VALUES
        ('1100000001', v_p_cust, v_dp_prod, 'KCP-MLG-DINOYO', 'IDR', 'ACTIVE', DATE '2026-12-01'),
        ('1100000002', v_p_cust, v_dp_prod, 'KCP-MLG-SOETTA', 'IDR', 'ACTIVE', DATE '2026-12-01'),
        ('1100000003', v_p_guar, v_dp_prod, 'KCP-MLG-SOETTA', 'IDR', 'ACTIVE', DATE '2026-12-01');
    SELECT account_id INTO v_dep_din  FROM funding.deposit_accounts WHERE account_no = '1100000001';
    SELECT account_id INTO v_dep_soe  FROM funding.deposit_accounts WHERE account_no = '1100000002';
    SELECT account_id INTO v_dep_guar FROM funding.deposit_accounts WHERE account_no = '1100000003';

    INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_dep_soe, 'KCP-MLG-SOETTA', 'IDR', 'DEPOSIT', 'CREDIT', 100000000, v_b_date, v_b_date, 'DEP-11-DISB-1', v_s_maker)
    RETURNING txn_id INTO v_dep_txn_disb;

    INSERT INTO funding.deposit_transactions (account_id, office_code, currency_code, txn_type, direction, amount_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_dep_guar, 'KCP-MLG-SOETTA', 'IDR', 'DEPOSIT', 'CREDIT', 50000000, v_b_date, v_b_date, 'DEP-11-GUAR-1', v_s_maker);

    INSERT INTO funding.account_holds (account_id, hold_reason, original_amount_minor, placed_by_staff_id)
    VALUES (v_dep_guar, 'FINANCING_GUARANTOR', 20000000, v_s_maker)
    RETURNING hold_id INTO v_hold_guar;

    -- Seed collateral + lien
    INSERT INTO collateral.collateral_assets (collateral_no, jurisdiction_code, office_code, owner_party_id, collateral_kind, legal_title_no, currency_code, status)
    VALUES ('COL-11-BATU', 'ID', 'KCP-BATU-DIPO', v_p_cust, 'LAND_BUILDING_SHM', 'SHM-11', 'IDR', 'ACTIVE')
    RETURNING collateral_id INTO v_col_id;
    INSERT INTO collateral.collateral_appraisals (collateral_id, appraisal_kind, appraiser_staff_id, appraisal_date, valid_until_date, currency_code, market_value_minor, liquidation_value_minor, haircut_bps, report_doc_id)
    VALUES (v_col_id, 'INTERNAL_AO', v_s_dinoyo, DATE '2026-12-01', DATE '2027-12-01', 'IDR', 300000000, 240000000, 2000, v_doc_lpa);
    INSERT INTO collateral.collateral_liens (collateral_id, lien_type, lien_rank, pledged_amount_minor, status)
    VALUES (v_col_id, 'HT_EL', 1, 150000000, 'PERFECTED_ACTIVE')
    RETURNING lien_id INTO v_lien_id;

    -- Seed charge definitions (Ta'zir 262100 + Ta'widh)
    INSERT INTO product_factory.charge_definitions (charge_code, jurisdiction_code, currency_code, charge_name, charge_sharia_kind, target_gl_code, calculation_mode, default_amount_minor)
    VALUES
        ('CHG_TAZIR_11',  'ID', 'IDR', 'Late Ta''zir 11', 'TAZIR_CHARITY',      '262100', 'FLAT_MINOR', 50000),
        ('CHG_TAWIDH_11', 'ID', 'IDR', 'Real Ta''widh 11', 'TAWIDH_ACTUAL_LOSS', '519100', 'FLAT_MINOR', 100000)
    ON CONFLICT (charge_code) DO NOTHING;

    -- Seed financing products across all 11 contract types
    INSERT INTO product_factory.financing_products (product_code, short_name, display_name, jurisdiction_code, currency_code, sharia_contract_type, subject_matter_class, precondition_mode, accounting_basis, pricing_method, early_settlement_policy, min_principal_minor, default_principal_minor, max_principal_minor, min_tenor_months, max_tenor_months, default_margin_or_ujrah_bps, control_gl_code, dps_approval_doc_id, dps_approved_by_staff_id, status)
    VALUES
        ('P11-MRB',      'P11MRB',   'MRB ID Accrual',   'ID', 'IDR', 'MURABAHA',      'AYN_ASSET',             'DIRECT_PO_QABDH_FIRST',           'ACCRUAL_PERIODIC', 'FIXED_SALE_MARGIN',   'IBRA_MANDATORY_153', 1000000, 100000000, 50000000000, 1, 60, 800, '121100', v_doc_dps, v_s_dps, 'ACTIVE'),
        ('P11-MRB-CASH', 'P11MRBC',  'MRB ID Cash',      'ID', 'IDR', 'MURABAHA',      'AYN_ASSET',             'DIRECT_PO_QABDH_FIRST',           'CASH_BASED',       'FIXED_SALE_MARGIN',   'IBRA_MANDATORY_153', 1000000, 100000000, 50000000000, 1, 60, 800, '121100', v_doc_dps, v_s_dps, 'ACTIVE'),
        ('P11-MRB-SA',   'P11MRBSA', 'MRB SA',           'SA', 'SAR', 'MURABAHA',      'AYN_ASSET',             'DIRECT_PO_QABDH_FIRST',           'ACCRUAL_PERIODIC', 'FIXED_SALE_MARGIN',   'IBRA_DISCRETIONARY', 1000000, 100000000, 50000000000, 1, 60, 600, '121100', v_doc_dps, v_s_dps, 'ACTIVE'),
        ('P11-TWQ-ID',   'P11TWQID', 'TWQ ID',           'ID', 'IDR', 'TAWARRUQ',      'AYN_ASSET',             'DIRECT_PO_QABDH_FIRST',           'ACCRUAL_PERIODIC', 'FIXED_SALE_MARGIN',   'IBRA_MANDATORY_153', 1000000, 100000000, 50000000000, 1, 60, 800, '126100', v_doc_dps, v_s_dps, 'ACTIVE'),
        ('P11-TWQ-MY',   'P11TWQMY', 'TWQ MY',           'MY', 'MYR', 'TAWARRUQ',      'AYN_ASSET',             'DIRECT_PO_QABDH_FIRST',           'ACCRUAL_PERIODIC', 'FIXED_SALE_MARGIN',   'IBRA_MANDATORY_153', 1000000, 100000000, 50000000000, 1, 60, 600, '126100', v_doc_dps, v_s_dps, 'ACTIVE'),
        ('P11-SLM-ID',   'P11SLMID', 'Salam ID',         'ID', 'IDR', 'SALAM',         'AYN_ASSET',             'UPFRONT_RASUL_MAL_NO_PRIOR_ASSET','ACCRUAL_PERIODIC', 'FIXED_SALE_MARGIN',   'PAR_SETTLEMENT',     1000000, 50000000,  50000000000, 1, 24, 500, '127100', v_doc_dps, v_s_dps, 'ACTIVE'),
        ('P11-SLM-BH',   'P11SLMBH', 'Salam BH',         'BH', 'BHD', 'SALAM',         'AYN_ASSET',             'UPFRONT_RASUL_MAL_NO_PRIOR_ASSET','ACCRUAL_PERIODIC', 'FIXED_SALE_MARGIN',   'PAR_SETTLEMENT',     1000000, 50000000,  50000000000, 1, 24, 500, '127100', v_doc_dps, v_s_dps, 'ACTIVE'),
        ('P11-IST-ID',   'P11ISTID', 'Istishna ID',      'ID', 'IDR', 'ISTISHNA',      'AYN_ASSET',             'MANUFACTURE_SPEC_PROGRESS',       'ACCRUAL_PERIODIC', 'FIXED_SALE_MARGIN',   'PAR_SETTLEMENT',     1000000, 50000000,  50000000000, 1, 60, 700, '122100', v_doc_dps, v_s_dps, 'ACTIVE'),
        ('P11-IMBT',     'P11IMBT',  'IMBT ID',          'ID', 'IDR', 'IMBT',          'MANFAAH_SERVICE',       'OWN_ASSET_OR_USUFRUCT_FIRST',     'ACCRUAL_PERIODIC', 'RENT_REVIEW_INDEXED', 'PRO_RATA_RENT',      1000000, 100000000, 50000000000, 1, 120,700, '132100', v_doc_dps, v_s_dps, 'ACTIVE'),
        ('P11-QRD',      'P11QRD',   'Qardh ID',         'ID', 'IDR', 'QARDH',         'DHIMMAH_OBLIGATION',    'PRINCIPAL_ONLY_ZERO_MARKUP',      'CASH_BASED',       'ZERO_RETURN_QARDH',   'PAR_SETTLEMENT',     1000000, 10000000,  50000000000, 1, 24, 0,   '124100', v_doc_dps, v_s_dps, 'ACTIVE');

    INSERT INTO product_factory.financing_products (product_code, short_name, display_name, jurisdiction_code, currency_code, sharia_contract_type, subject_matter_class, precondition_mode, accounting_basis, pricing_method, early_settlement_policy, min_principal_minor, default_principal_minor, max_principal_minor, min_tenor_months, max_tenor_months, default_margin_or_ujrah_bps, default_bank_nisbah_bps, default_customer_nisbah_bps, control_gl_code, dps_approval_doc_id, dps_approved_by_staff_id, status)
    VALUES
        ('P11-MUD', 'P11MUD', 'Mudharabah Fin', 'ID', 'IDR', 'MUDHARABAH_FINANCING', 'SHIRKAH_PARTICIPATORY', 'PARTNERSHIP_CAPITAL_POOL', 'ACCRUAL_PERIODIC', 'PROFIT_SHARING_NISBAH', 'PAR_SETTLEMENT', 1000000, 100000000, 50000000000, 1, 60, 0, 4000, 6000, '123100', v_doc_dps, v_s_dps, 'ACTIVE'),
        ('P11-MMQ', 'P11MMQ', 'MMQ Fin',        'ID', 'IDR', 'MUSYARAKAH_MMQ',       'SHIRKAH_PARTICIPATORY', 'PARTNERSHIP_CAPITAL_POOL', 'ACCRUAL_PERIODIC', 'PROFIT_SHARING_NISBAH', 'PAR_SETTLEMENT', 1000000, 100000000, 50000000000, 1, 120,0, 3333, 6667, '123500', v_doc_dps, v_s_dps, 'ACTIVE');

    SELECT product_id INTO v_prod_mrb      FROM product_factory.financing_products WHERE product_code = 'P11-MRB';
    SELECT product_id INTO v_prod_mrb_cash FROM product_factory.financing_products WHERE product_code = 'P11-MRB-CASH';
    SELECT product_id INTO v_prod_mrb_sa   FROM product_factory.financing_products WHERE product_code = 'P11-MRB-SA';
    SELECT product_id INTO v_prod_twq_id   FROM product_factory.financing_products WHERE product_code = 'P11-TWQ-ID';
    SELECT product_id INTO v_prod_twq_my   FROM product_factory.financing_products WHERE product_code = 'P11-TWQ-MY';
    SELECT product_id INTO v_prod_salam_id FROM product_factory.financing_products WHERE product_code = 'P11-SLM-ID';
    SELECT product_id INTO v_prod_salam_bh FROM product_factory.financing_products WHERE product_code = 'P11-SLM-BH';
    SELECT product_id INTO v_prod_ist_id   FROM product_factory.financing_products WHERE product_code = 'P11-IST-ID';
    SELECT product_id INTO v_prod_imbt     FROM product_factory.financing_products WHERE product_code = 'P11-IMBT';
    SELECT product_id INTO v_prod_mud      FROM product_factory.financing_products WHERE product_code = 'P11-MUD';
    SELECT product_id INTO v_prod_mmq      FROM product_factory.financing_products WHERE product_code = 'P11-MMQ';
    SELECT product_id INTO v_prod_qardh    FROM product_factory.financing_products WHERE product_code = 'P11-QRD';

    -- Attach mandatory SLIK check rule to P11-MRB!
    INSERT INTO product_factory.product_credit_bureau_rules (product_id, bureau_code, is_mandatory, stale_period_days)
    VALUES (v_prod_mrb, 'ID_OJK_SLIK', TRUE, 30);

    -- Seed applications (must start in PRE_AKAD per 010b genesis lock!)
    INSERT INTO origination.financing_applications (application_no, jurisdiction_code, office_code, applicant_party_id, product_id, sharia_contract_type, currency_code, requested_amount_minor, proposed_tenor_months, rm_staff_id, sharia_validity_status, qimah_haliyyah_minor, qimah_ismiyyah_minor)
    VALUES
        ('APP-11-MRB1',    'ID', 'KCP-MLG-DINOYO', v_p_cust,   v_prod_mrb,      'MURABAHA',             'IDR', 100000000, 12, v_s_dinoyo, 'PRE_AKAD', 100000000, 120000000),
        ('APP-11-MRB2',    'ID', 'KCP-MLG-DINOYO', v_p_cust,   v_prod_mrb,      'MURABAHA',             'IDR', 100000000, 12, v_s_dinoyo, 'PRE_AKAD', 100000000, 120000000),
        ('APP-11-MRBSOE',  'ID', 'KCP-MLG-SOETTA', v_p_insolv, v_prod_mrb,      'MURABAHA',             'IDR', 100000000, 12, v_s_dinoyo, 'PRE_AKAD', 100000000, 120000000),
        ('APP-11-MRBCASH', 'ID', 'KCP-MLG-DINOYO', v_p_cust,   v_prod_mrb_cash, 'MURABAHA',             'IDR', 100000000, 12, v_s_dinoyo, 'PRE_AKAD', 100000000, 120000000),
        ('APP-11-MRBSA',   'SA', 'HO-SA-00',       v_p_cust,   v_prod_mrb_sa,   'MURABAHA',             'SAR', 100000000, 12, v_s_dinoyo, 'PRE_AKAD', 100000000, 120000000),
        ('APP-11-TWQID',   'ID', 'KCP-MLG-DINOYO', v_p_cust,   v_prod_twq_id,   'TAWARRUQ',             'IDR', 100000000, 12, v_s_dinoyo, 'PRE_AKAD', 100000000, 110000000),
        ('APP-11-TWQMY',   'MY', 'HO-MY-00',       v_p_cust,   v_prod_twq_my,   'TAWARRUQ',             'MYR', 100000000, 12, v_s_dinoyo, 'PRE_AKAD', 100000000, 110000000),
        ('APP-11-SLMID',   'ID', 'KCP-MLG-DINOYO', v_p_cust,   v_prod_salam_id, 'SALAM',                'IDR',  50000000,  6, v_s_dinoyo, 'PRE_AKAD', NULL,      NULL),
        ('APP-11-SLMBH',   'BH', 'HO-BH-00',       v_p_cust,   v_prod_salam_bh, 'SALAM',                'BHD',  50000000,  6, v_s_dinoyo, 'PRE_AKAD', NULL,      NULL),
        ('APP-11-ISTID',   'ID', 'KCP-MLG-DINOYO', v_p_cust,   v_prod_ist_id,   'ISTISHNA',             'IDR',  50000000, 12, v_s_dinoyo, 'PRE_AKAD', NULL,      NULL),
        ('APP-11-IMBT',    'ID', 'KCP-MLG-DINOYO', v_p_cust,   v_prod_imbt,     'IMBT',                 'IDR', 100000000, 24, v_s_dinoyo, 'PRE_AKAD', NULL,      NULL),
        ('APP-11-MUD',     'ID', 'KCP-MLG-DINOYO', v_p_cust,   v_prod_mud,      'MUDHARABAH_FINANCING', 'IDR', 100000000, 12, v_s_dinoyo, 'PRE_AKAD', NULL,      NULL),
        ('APP-11-MMQ',     'ID', 'KCP-MLG-DINOYO', v_p_cust,   v_prod_mmq,      'MUSYARAKAH_MMQ',       'IDR', 100000000, 24, v_s_dinoyo, 'PRE_AKAD', NULL,      NULL),
        ('APP-11-QRD',     'ID', 'KCP-MLG-DINOYO', v_p_cust,   v_prod_qardh,    'QARDH',                'IDR',  10000000,  6, v_s_dinoyo, 'PRE_AKAD', NULL,      NULL);

    SELECT application_id INTO v_app_mrb1     FROM origination.financing_applications WHERE application_no = 'APP-11-MRB1';
    SELECT application_id INTO v_app_mrb2     FROM origination.financing_applications WHERE application_no = 'APP-11-MRB2';
    SELECT application_id INTO v_app_mrb_soe  FROM origination.financing_applications WHERE application_no = 'APP-11-MRBSOE';
    SELECT application_id INTO v_app_mrb_cash FROM origination.financing_applications WHERE application_no = 'APP-11-MRBCASH';
    SELECT application_id INTO v_app_mrb_sa   FROM origination.financing_applications WHERE application_no = 'APP-11-MRBSA';
    SELECT application_id INTO v_app_twq_id   FROM origination.financing_applications WHERE application_no = 'APP-11-TWQID';
    SELECT application_id INTO v_app_twq_my   FROM origination.financing_applications WHERE application_no = 'APP-11-TWQMY';
    SELECT application_id INTO v_app_salam_id FROM origination.financing_applications WHERE application_no = 'APP-11-SLMID';
    SELECT application_id INTO v_app_salam_bh FROM origination.financing_applications WHERE application_no = 'APP-11-SLMBH';
    SELECT application_id INTO v_app_ist_id   FROM origination.financing_applications WHERE application_no = 'APP-11-ISTID';
    SELECT application_id INTO v_app_imbt     FROM origination.financing_applications WHERE application_no = 'APP-11-IMBT';
    SELECT application_id INTO v_app_mud      FROM origination.financing_applications WHERE application_no = 'APP-11-MUD';
    SELECT application_id INTO v_app_mmq      FROM origination.financing_applications WHERE application_no = 'APP-11-MMQ';
    SELECT application_id INTO v_app_qardh    FROM origination.financing_applications WHERE application_no = 'APP-11-QRD';

    -- Seed PO + GRN + Qabdh tracked unit (using atomic Triple-Entry!)
    INSERT INTO trade_asset.purchase_orders (po_no, jurisdiction_code, office_code, supplier_party_id, application_id, item_sku, item_description, ordered_qty_minor, unit_cost_minor, total_cost_minor, currency_code, created_by_staff_id)
    VALUES ('PO-11-MRB1', 'ID', 'KCP-MLG-DINOYO', v_p_sup_ok, v_app_mrb1, 'CAR', 'Avanza 2026', 1000, 100000000, 100000000, 'IDR', v_s_dinoyo)
    RETURNING po_id INTO v_po_ok;
    INSERT INTO trade_asset.goods_receipts_qabdh (po_id, qabdh_type, accepted_qty_minor, receipt_cost_minor, qabdh_date, inspection_doc_id, verified_by_staff_id)
    VALUES (v_po_ok, 'HAQIQI_PHYSICAL_WAREHOUSE', 1000, 100000000, DATE '2026-12-20', v_doc_qabdh, v_s_dinoyo)
    RETURNING grn_id INTO v_grn_ok;

    SELECT id INTO v_acc_141100 FROM accounting.gl_accounts WHERE gl_code = '141100';
    SELECT id INTO v_acc_101100 FROM accounting.gl_accounts WHERE gl_code = '101100';

    INSERT INTO trade_asset.tracked_economic_units (jurisdiction_code, office_code, substance_kind, asset_class_code, currency_code, nominal_amount_minor, physical_identifier, current_state_code)
    VALUES ('ID', 'KCP-MLG-DINOYO', 'PHYSICAL_ASSET_UNIT', 'NON_RIBAWI_TANGIBLE', 'IDR', 100000000, 'VIN-11-MRB1', 'SUPPLIER_INVENTORY')
    RETURNING unit_id INTO v_unit_qabdh;

    INSERT INTO accounting.gl_journal_batches (ledger_code, posting_date, value_date, business_date, idempotency_key, source_module, status, maker_id, description, gl_posting_template_code)
    VALUES ('BASE_0L', v_b_date, v_b_date, v_b_date, 'TEST-11-QABDH-1', 'TRADE_ASSET', 'POSTED', 'u_mkr', 'Qabdh 11', 'FAS28_RECOGNIZE_INVENTORY')
    RETURNING batch_id INTO v_batch_fwd;
    INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor)
    VALUES
        (v_batch_fwd, 1, 'KCP-MLG-DINOYO', v_acc_141100, 'IDR',  100000000,  100000000),
        (v_batch_fwd, 2, 'KCP-MLG-DINOYO', v_acc_101100, 'IDR', -100000000, -100000000);
    INSERT INTO trade_asset.juristic_lifecycle_events (unit_id, from_state_code, to_state_code, transition_event_code, legal_instrument_doc_id, currency_code, posting_amount_minor, gl_journal_batch_id, evidence_payload, created_by_staff_id)
    VALUES (v_unit_qabdh, 'SUPPLIER_INVENTORY', 'BANK_QABDH_INVENTORY', 'EXECUTE_BANK_QABDH', v_doc_qabdh, 'IDR', 100000000, v_batch_fwd, '{"qabdh_type":"HAQIQI"}'::jsonb, v_s_dinoyo);
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    INSERT INTO trade_asset.tracked_economic_units (jurisdiction_code, office_code, substance_kind, asset_class_code, currency_code, nominal_amount_minor, physical_identifier, current_state_code)
    VALUES ('ID', 'KCP-MLG-DINOYO', 'PHYSICAL_ASSET_UNIT', 'NON_RIBAWI_TANGIBLE', 'IDR', 100000000, 'VIN-11-IJARAH', 'SUPPLIER_INVENTORY')
    RETURNING unit_id INTO v_unit_ijarah;

    -- ========================================================================
    -- CHECK 3: `credit_bureau_checks` PII/Secret Firewall & Mandatory SLIK Gate
    -- ========================================================================
    v_blocked := FALSE;
    BEGIN
        INSERT INTO origination.credit_bureau_checks (jurisdiction_code, office_code, subject_party_id, application_id, bureau_code, subject_id_sha256, checked_on, result_status, currency_code, structured_summary_json, checked_by_staff_id)
        VALUES ('ID', 'KCP-MLG-DINOYO', v_p_cust, v_app_mrb1, 'ID_OJK_SLIK', repeat('1',64), DATE '2026-12-20', 'CLEAR', 'IDR', '{"nested":{"NIK":"3573050101010001"}}'::jsonb, v_s_dinoyo);
    EXCEPTION WHEN check_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_3_FAIL: nested NIK leaked into credit_bureau_checks!'; END IF;

    -- Create draft contracts (also tests CHECK 4!)
    INSERT INTO financing.contracts (contract_no, jurisdiction_code, office_code, sharia_policy_profile_code, application_id, product_id, accounting_basis, sharia_contract_type, subject_matter_class, early_settlement_policy, customer_party_id, linked_deposit_account_id, signed_akad_doc_id, rm_staff_id, currency_code, principal_minor, total_margin_or_ujrah_minor, qimah_haliyyah_minor, qimah_ismiyyah_minor, tenor_months, akad_date, first_due_date, maturity_date)
    VALUES
        ('CNT-11-MRB1', 'ID', 'KCP-MLG-DINOYO', 'ID_DSN_MUI', v_app_mrb1, v_prod_mrb, 'ACCRUAL_PERIODIC', 'MURABAHA', 'AYN_ASSET', 'IBRA_MANDATORY_153', v_p_cust, v_dep_din, v_doc_akad, v_s_dinoyo, 'IDR', 100000000, 20000000, 100000000, 120000000, 12, v_b_date, DATE '2027-01-25', DATE '2027-12-25')
    RETURNING contract_id INTO v_c_mrb1;

    INSERT INTO financing.murabaha_sale_terms (contract_id, acquisition_cost_minor, disclosed_margin_minor, gross_selling_price_minor, po_id, grn_id, tracked_unit_id, supplier_party_id, qabdh_verified_at, akad_signed_at)
    VALUES (v_c_mrb1, 100000000, 20000000, 120000000, v_po_ok, v_grn_ok, v_unit_qabdh, v_p_sup_ok, TIMESTAMPTZ '2026-12-20 08:00:00+07', TIMESTAMPTZ '2026-12-25 10:00:00+07');

    INSERT INTO financing.schedule_versions (contract_id, version_no, change_reason, is_current, created_by_staff_id)
    VALUES (v_c_mrb1, 1, 'INITIAL_AKAD', TRUE, v_s_dinoyo) RETURNING version_id INTO v_sv_mrb1_v1;
    INSERT INTO financing.repayment_schedules (contract_id, version_id, installment_no, from_date, due_date, principal_due_minor, margin_or_ujrah_due_minor)
    VALUES (v_c_mrb1, v_sv_mrb1_v1, 1, v_b_date, DATE '2026-12-25', 50000000, 10000000) RETURNING schedule_id INTO v_sch_mrb1_1;
    INSERT INTO financing.repayment_schedules (contract_id, version_id, installment_no, from_date, due_date, principal_due_minor, margin_or_ujrah_due_minor)
    VALUES (v_c_mrb1, v_sv_mrb1_v1, 2, DATE '2026-12-25', DATE '2027-06-25', 50000000, 10000000) RETURNING schedule_id INTO v_sch_mrb1_2;

    -- Activating WITHOUT SLIK check MUST fail!
    v_blocked := FALSE;
    BEGIN
        UPDATE financing.contracts SET lifecycle_status = 'SIGNED_PENDING_DISBURSEMENT' WHERE contract_id = v_c_mrb1;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%CREDIT_BUREAU_CHECK_REQUIRED%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_3_FAIL: P11-MRB activated without mandatory SLIK check!'; END IF;

    -- Record valid SLIK check for both v_p_cust and v_p_insolv
    INSERT INTO origination.credit_bureau_checks (jurisdiction_code, office_code, subject_party_id, application_id, bureau_code, subject_id_sha256, checked_on, result_status, worst_kol_code, currency_code, structured_summary_json, checked_by_staff_id)
    VALUES
        ('ID', 'KCP-MLG-DINOYO', v_p_cust,   v_app_mrb1,    'ID_OJK_SLIK', repeat('1',64), DATE '2026-12-20', 'CLEAR', 'KOL_1', 'IDR', '{"summary":"Clean SLIK"}'::jsonb, v_s_dinoyo),
        ('ID', 'KCP-MLG-SOETTA', v_p_insolv, v_app_mrb_soe, 'ID_OJK_SLIK', repeat('2',64), DATE '2026-12-20', 'CLEAR', 'KOL_1', 'IDR', '{"summary":"Clean SLIK"}'::jsonb, v_s_dinoyo);

    UPDATE financing.contracts SET lifecycle_status = 'SIGNED_PENDING_DISBURSEMENT' WHERE contract_id = v_c_mrb1;
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;
    RAISE NOTICE 'PASS CHECK 3 (credit_bureau_checks PII/NIK blocked & mandatory SLIK gate verified!)';

    -- ========================================================================
    -- CHECK 4: Anti-Genesis-Teleportation, 1:1 Type Mismatch & `QARDH` Zero-Markup
    -- ========================================================================
    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.contracts (contract_no, jurisdiction_code, office_code, sharia_policy_profile_code, application_id, product_id, accounting_basis, sharia_contract_type, subject_matter_class, early_settlement_policy, customer_party_id, signed_akad_doc_id, rm_staff_id, currency_code, principal_minor, total_margin_or_ujrah_minor, tenor_months, akad_date, first_due_date, maturity_date, lifecycle_status)
        VALUES ('CNT-11-TELE', 'ID', 'KCP-MLG-DINOYO', 'ID_DSN_MUI', v_app_qardh, v_prod_qardh, 'CASH_BASED', 'QARDH', 'DHIMMAH_OBLIGATION', 'PAR_SETTLEMENT', v_p_cust, v_doc_akad, v_s_dinoyo, 'IDR', 10000000, 0, 6, v_b_date, v_b_date, DATE '2027-06-25', 'ACTIVE');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%CONTRACT_GENESIS_TELEPORT_FORBIDDEN%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_4_FAIL: genesis ACTIVE teleportation allowed!'; END IF;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.contracts (contract_no, jurisdiction_code, office_code, sharia_policy_profile_code, application_id, product_id, accounting_basis, sharia_contract_type, subject_matter_class, early_settlement_policy, customer_party_id, rm_staff_id, currency_code, principal_minor, total_margin_or_ujrah_minor, tenor_months, akad_date, first_due_date, maturity_date)
        VALUES ('CNT-11-QBAD', 'ID', 'KCP-MLG-DINOYO', 'ID_DSN_MUI', v_app_qardh, v_prod_qardh, 'CASH_BASED', 'QARDH', 'DHIMMAH_OBLIGATION', 'PAR_SETTLEMENT', v_p_cust, v_s_dinoyo, 'IDR', 10000000, 500000, 6, v_b_date, v_b_date, DATE '2027-06-25');
    EXCEPTION WHEN check_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_4_FAIL: QARDH with markup allowed!'; END IF;

    INSERT INTO financing.contracts (contract_no, jurisdiction_code, office_code, sharia_policy_profile_code, application_id, product_id, accounting_basis, sharia_contract_type, subject_matter_class, early_settlement_policy, customer_party_id, rm_staff_id, currency_code, principal_minor, total_margin_or_ujrah_minor, tenor_months, akad_date, first_due_date, maturity_date)
    VALUES ('CNT-11-QRD', 'ID', 'KCP-MLG-DINOYO', 'ID_DSN_MUI', v_app_qardh, v_prod_qardh, 'CASH_BASED', 'QARDH', 'DHIMMAH_OBLIGATION', 'PAR_SETTLEMENT', v_p_cust, v_s_dinoyo, 'IDR', 10000000, 0, 6, v_b_date, v_b_date, DATE '2027-06-25')
    RETURNING contract_id INTO v_c_qardh;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.murabaha_sale_terms (contract_id, acquisition_cost_minor, disclosed_margin_minor, gross_selling_price_minor, supplier_party_id, qabdh_verified_at, akad_signed_at)
        VALUES (v_c_qardh, 10000000, 0, 10000000, v_p_sup_ok, TIMESTAMPTZ '2026-12-20 08:00:00+07', TIMESTAMPTZ '2026-12-25 08:00:00+07');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%CONTRACT_TYPE_MISMATCH%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_4_FAIL: murabaha_sale_terms attached to QARDH!'; END IF;
    RAISE NOTICE 'PASS CHECK 4 (Genesis ACTIVE block, QARDH zero-markup purity & 1:1 specialization type lock!)';

    -- ========================================================================
    -- CHECK 5: Murabaha Double-Sale, Pre-Qabdh, ID Retail Tawarruq & MY BO Inah Loop
    -- ========================================================================
    INSERT INTO financing.contracts (contract_no, jurisdiction_code, office_code, sharia_policy_profile_code, application_id, product_id, accounting_basis, sharia_contract_type, subject_matter_class, early_settlement_policy, customer_party_id, rm_staff_id, currency_code, principal_minor, total_margin_or_ujrah_minor, qimah_haliyyah_minor, qimah_ismiyyah_minor, tenor_months, akad_date, first_due_date, maturity_date)
    VALUES ('CNT-11-MRB2', 'ID', 'KCP-MLG-DINOYO', 'ID_DSN_MUI', v_app_mrb2, v_prod_mrb, 'ACCRUAL_PERIODIC', 'MURABAHA', 'AYN_ASSET', 'IBRA_MANDATORY_153', v_p_cust, v_s_dinoyo, 'IDR', 100000000, 20000000, 100000000, 120000000, 12, v_b_date, v_b_date, DATE '2027-12-25')
    RETURNING contract_id INTO v_c_mrb2;

    -- Double-sell same tracked_unit_id -> blocked!
    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.murabaha_sale_terms (contract_id, acquisition_cost_minor, disclosed_margin_minor, gross_selling_price_minor, tracked_unit_id, supplier_party_id, qabdh_verified_at, akad_signed_at)
        VALUES (v_c_mrb2, 100000000, 20000000, 120000000, v_unit_qabdh, v_p_sup_ok, TIMESTAMPTZ '2026-12-20 08:00:00+07', TIMESTAMPTZ '2026-12-25 10:00:00+07');
    EXCEPTION WHEN unique_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_5_FAIL: double-sold tracked_unit_id!'; END IF;

    -- Retail Tawarruq blocked under ID_DSN_MUI Fatwa 82/2011!
    INSERT INTO financing.contracts (contract_no, jurisdiction_code, office_code, sharia_policy_profile_code, application_id, product_id, accounting_basis, sharia_contract_type, subject_matter_class, early_settlement_policy, customer_party_id, rm_staff_id, currency_code, principal_minor, total_margin_or_ujrah_minor, qimah_haliyyah_minor, qimah_ismiyyah_minor, tenor_months, akad_date, first_due_date, maturity_date)
    VALUES
        ('CNT-11-TWQID', 'ID', 'KCP-MLG-DINOYO', 'ID_DSN_MUI', v_app_twq_id, v_prod_twq_id, 'ACCRUAL_PERIODIC', 'TAWARRUQ', 'AYN_ASSET', 'IBRA_MANDATORY_153', v_p_cust, v_s_dinoyo, 'IDR', 100000000, 10000000, 100000000, 110000000, 12, v_b_date, v_b_date, DATE '2027-12-25'),
        ('CNT-11-TWQMY', 'MY', 'HO-MY-00',       'MY_BNM_SAC', v_app_twq_my, v_prod_twq_my, 'ACCRUAL_PERIODIC', 'TAWARRUQ', 'AYN_ASSET', 'IBRA_MANDATORY_153', v_p_cust, v_s_dinoyo, 'MYR', 100000000, 10000000, 100000000, 110000000, 12, v_b_date, v_b_date, DATE '2027-12-25');
    SELECT contract_id INTO v_c_twq_id FROM financing.contracts WHERE contract_no = 'CNT-11-TWQID';
    SELECT contract_id INTO v_c_twq_my FROM financing.contracts WHERE contract_no = 'CNT-11-TWQMY';

    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.murabaha_sale_terms (contract_id, acquisition_cost_minor, disclosed_margin_minor, gross_selling_price_minor, supplier_party_id, qabdh_verified_at, akad_signed_at, tawarruq_leg2_buyer_party_id, tawarruq_exchange_code, tawarruq_product_scope)
        VALUES (v_c_twq_id, 100000000, 10000000, 110000000, v_p_sup_ok, TIMESTAMPTZ '2026-12-20 08:00:00+07', TIMESTAMPTZ '2026-12-25 10:00:00+07', v_p_buyer_ok, 'BBJ_JFX', 'RETAIL_CUSTOMER');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_TAWARRUQ_POLICY_REJECTED%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_5_FAIL: ID retail Tawarruq allowed under Fatwa 82/2011!'; END IF;

    -- MY Tawarruq BO 40% >= 33.33% 'Inah loop blocked!
    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.murabaha_sale_terms (contract_id, acquisition_cost_minor, disclosed_margin_minor, gross_selling_price_minor, supplier_party_id, qabdh_verified_at, akad_signed_at, tawarruq_leg2_buyer_party_id, tawarruq_product_scope, tawarruq_evidence_json)
        VALUES (v_c_twq_my, 100000000, 10000000, 110000000, v_p_sup_ok, TIMESTAMPTZ '2026-12-20 08:00:00+07', TIMESTAMPTZ '2026-12-25 10:00:00+07', v_p_buyer_bo, 'BURSA_SUQ', '{"delivery_option_disclosed":true,"delivery_restricted":false}'::jsonb);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_TAWARRUQ_INAH_LOOP_FORBIDDEN%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_5_FAIL: MY Tawarruq 40%% BO Inah loop allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 5 (Double-sale, ID retail Tawarruq Fatwa 82/2011 & MY 40%% BO Inah loop blocked!)';

    -- ========================================================================
    -- CHECK 6: Salam Upfront Ra's al-Mal (ID 0d vs BH <=3d) & Istishna Non-Linkage
    -- ========================================================================
    INSERT INTO financing.contracts (contract_no, jurisdiction_code, office_code, sharia_policy_profile_code, application_id, product_id, accounting_basis, sharia_contract_type, subject_matter_class, early_settlement_policy, customer_party_id, signed_akad_doc_id, rm_staff_id, currency_code, principal_minor, total_margin_or_ujrah_minor, tenor_months, akad_date, first_due_date, maturity_date)
    VALUES
        ('CNT-11-SLMID', 'ID', 'KCP-MLG-DINOYO', 'ID_DSN_MUI', v_app_salam_id, v_prod_salam_id, 'ACCRUAL_PERIODIC', 'SALAM',    'AYN_ASSET', 'PAR_SETTLEMENT', v_p_cust, v_doc_akad, v_s_dinoyo, 'IDR', 50000000, 5000000, 6,  v_b_date, DATE '2027-06-25', DATE '2027-06-25'),
        ('CNT-11-SLMBH', 'BH', 'HO-BH-00',       'BH_AAOIFI',  v_app_salam_bh, v_prod_salam_bh, 'ACCRUAL_PERIODIC', 'SALAM',    'AYN_ASSET', 'PAR_SETTLEMENT', v_p_cust, v_doc_akad, v_s_dinoyo, 'BHD', 50000000, 5000000, 6,  v_b_date, DATE '2027-06-25', DATE '2027-06-25'),
        ('CNT-11-ISTID', 'ID', 'KCP-MLG-DINOYO', 'ID_DSN_MUI', v_app_ist_id,   v_prod_ist_id,   'ACCRUAL_PERIODIC', 'ISTISHNA', 'AYN_ASSET', 'PAR_SETTLEMENT', v_p_cust, v_doc_akad, v_s_dinoyo, 'IDR', 50000000, 7000000, 12, v_b_date, DATE '2027-06-25', DATE '2027-12-25');
    SELECT contract_id INTO v_c_salam_id FROM financing.contracts WHERE contract_no = 'CNT-11-SLMID';
    SELECT contract_id INTO v_c_salam_bh FROM financing.contracts WHERE contract_no = 'CNT-11-SLMBH';
    SELECT contract_id INTO v_c_ist_id   FROM financing.contracts WHERE contract_no = 'CNT-11-ISTID';

    -- Salam multi-tranche blocked!
    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.contract_disbursement_tranches (contract_id, tranche_no, expected_date, planned_amount_minor)
        VALUES (v_c_salam_id, 2, v_b_date + 30, 25000000);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SALAM_MULTI_TRANCHE_FORBIDDEN%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_6_FAIL: Salam multi-tranche allowed!'; END IF;

    -- ID Salam 2-day delayed capital MUST fail on deferred check, while BH_AAOIFI <= 3d PASSES!
    INSERT INTO financing.salam_istishna_terms (contract_id, contract_mode, commodity_or_project_spec, quality_grade_spec, commodity_qty_minor, unit_code, delivery_location, delivery_date, salam_capital_due_date)
    VALUES
        (v_c_salam_id, 'SALAM', 'Grade A White Rice Malang', 'IR64-A', 10000, 'KG', 'Malang Warehouse', DATE '2027-06-25', v_b_date + 2),
        (v_c_salam_bh, 'SALAM', 'Grade A White Rice',        'BAS-A',  10000, 'KG', 'Manama Port',      DATE '2027-06-25', v_b_date + 2);
    INSERT INTO financing.schedule_versions (contract_id, version_no, change_reason, is_current) VALUES (v_c_salam_id, 1, 'INITIAL_AKAD', TRUE) RETURNING version_id INTO v_sv_salam_id;
    INSERT INTO financing.repayment_schedules (contract_id, version_id, installment_no, from_date, due_date, principal_due_minor, margin_or_ujrah_due_minor) VALUES (v_c_salam_id, v_sv_salam_id, 1, v_b_date, DATE '2027-06-25', 50000000, 5000000);
    INSERT INTO financing.schedule_versions (contract_id, version_no, change_reason, is_current) VALUES (v_c_salam_bh, 1, 'INITIAL_AKAD', TRUE) RETURNING version_id INTO v_sv_salam_bh;
    INSERT INTO financing.repayment_schedules (contract_id, version_id, installment_no, from_date, due_date, principal_due_minor, margin_or_ujrah_due_minor) VALUES (v_c_salam_bh, v_sv_salam_bh, 1, v_b_date, DATE '2027-06-25', 50000000, 5000000);

    v_blocked := FALSE;
    BEGIN
        UPDATE financing.contracts SET lifecycle_status = 'ACTIVE' WHERE contract_id = v_c_salam_id;
        SET CONSTRAINTS ALL IMMEDIATE;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_SALAM_CAPITAL_VIOLATION%' THEN v_blocked := TRUE; END IF;
    END;
    SET CONSTRAINTS ALL DEFERRED;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_6_FAIL: ID Salam accepted 2-day delayed capital!'; END IF;

    UPDATE financing.contracts SET lifecycle_status = 'ACTIVE' WHERE contract_id = v_c_salam_bh;
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    -- Interconditional Parallel Istishna blocked!
    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.salam_istishna_terms (contract_id, contract_mode, commodity_or_project_spec, quality_grade_spec, commodity_qty_minor, unit_code, delivery_location, delivery_date, is_parallel_interconditional)
        VALUES (v_c_ist_id, 'ISTISHNA', 'UNISMA Lab Annex Building', 'SNI-2025', 1, 'UNIT', 'Malang', DATE '2027-12-25', TRUE);
    EXCEPTION
        WHEN check_violation THEN v_blocked := TRUE;
        WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_ISTISHNA_POLICY_REJECTED%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_6_FAIL: interconditional Parallel Istishna allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 6 (Salam ID 0d vs BH <=3d deferred gate, multi-tranche block & Istishna non-linkage!)';

    -- ========================================================================
    -- CHECK 7: IMBT Separate Title-Transfer Deed, Unilateral Wa'd & Lessor Dhaman
    -- ========================================================================
    INSERT INTO origination.contract_promises_wad (application_id, promise_structure, promise_kind, bindingness_mode, madhhab_basis, promisor_party_id, promisee_party_id, currency_code, promised_price_minor, valid_until_date)
    VALUES (v_app_imbt, 'UNILATERAL_WAD', 'WAD_IMBT_TITLE_TRANSFER', 'MULZIM_UNILATERAL', 'ID_DSN_MUI', v_p_cust, v_p_sup_ok, 'IDR', 100000000, DATE '2029-12-25')
    RETURNING wad_id INTO v_wad_imbt;

    INSERT INTO financing.contracts (contract_no, jurisdiction_code, office_code, sharia_policy_profile_code, application_id, product_id, accounting_basis, sharia_contract_type, subject_matter_class, early_settlement_policy, customer_party_id, signed_akad_doc_id, rm_staff_id, currency_code, principal_minor, total_margin_or_ujrah_minor, tenor_months, akad_date, first_due_date, maturity_date)
    VALUES ('CNT-11-IMBT', 'ID', 'KCP-MLG-DINOYO', 'ID_DSN_MUI', v_app_imbt, v_prod_imbt, 'ACCRUAL_PERIODIC', 'IMBT', 'MANFAAH_SERVICE', 'PRO_RATA_RENT', v_p_cust, v_doc_akad, v_s_dinoyo, 'IDR', 100000000, 14000000, 24, v_b_date, DATE '2027-01-25', DATE '2028-12-25')
    RETURNING contract_id INTO v_c_imbt;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.ijarah_imbt_terms (contract_id, lease_mode, tracked_unit_id, lessor_ownership_doc_id, major_maintenance_bearer, imbt_transfer_wad_id, imbt_transfer_mechanism)
        VALUES (v_c_imbt, 'IMBT', v_unit_ijarah, v_doc_qabdh, 'CUSTOMER_LESSEE', v_wad_imbt, 'SEPARATE_HIBAH_DEED');
    EXCEPTION WHEN check_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_7_FAIL: lessee assigned major maintenance in IMBT!'; END IF;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.ijarah_imbt_terms (contract_id, lease_mode, tracked_unit_id, lessor_ownership_doc_id, imbt_transfer_wad_id, imbt_transfer_mechanism, imbt_title_transfer_doc_id, title_transferred_on)
        VALUES (v_c_imbt, 'IMBT', v_unit_ijarah, v_doc_qabdh, v_wad_imbt, 'SEPARATE_HIBAH_DEED', v_doc_akad, v_b_date + 30);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%IMBT_SINGLE_DOC_TRANSFER_FORBIDDEN%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_7_FAIL: IMBT reused signed_akad_doc_id for title transfer!'; END IF;

    INSERT INTO financing.ijarah_imbt_terms (contract_id, lease_mode, tracked_unit_id, lessor_ownership_doc_id, imbt_transfer_wad_id, imbt_transfer_mechanism, imbt_title_transfer_doc_id, title_transferred_on)
    VALUES (v_c_imbt, 'IMBT', v_unit_ijarah, v_doc_qabdh, v_wad_imbt, 'SEPARATE_HIBAH_DEED', v_doc_hibah, v_b_date + 730);
    RAISE NOTICE 'PASS CHECK 7 (IMBT lessor dhaman, single-doc transfer ban & separate Hibah deed verified!)';

    -- ========================================================================
    -- CHECK 8: MMQ / Mudharabah Capital Guarantee Ban & Exact BIGINT 1/3 Loss Ratio
    -- ========================================================================
    INSERT INTO financing.contracts (contract_no, jurisdiction_code, office_code, sharia_policy_profile_code, application_id, product_id, accounting_basis, sharia_contract_type, subject_matter_class, early_settlement_policy, customer_party_id, rm_staff_id, currency_code, principal_minor, total_margin_or_ujrah_minor, tenor_months, akad_date, first_due_date, maturity_date)
    VALUES
        ('CNT-11-MUD', 'ID', 'KCP-MLG-DINOYO', 'ID_DSN_MUI', v_app_mud, v_prod_mud, 'ACCRUAL_PERIODIC', 'MUDHARABAH_FINANCING', 'SHIRKAH_PARTICIPATORY', 'PAR_SETTLEMENT', v_p_cust, v_s_dinoyo, 'IDR', 100000000, 0, 12, v_b_date, v_b_date, DATE '2027-12-25'),
        ('CNT-11-MMQ', 'ID', 'KCP-MLG-DINOYO', 'ID_DSN_MUI', v_app_mmq, v_prod_mmq, 'ACCRUAL_PERIODIC', 'MUSYARAKAH_MMQ',       'SHIRKAH_PARTICIPATORY', 'PAR_SETTLEMENT', v_p_cust, v_s_dinoyo, 'IDR', 100000000, 0, 24, v_b_date, v_b_date, DATE '2028-12-25');
    SELECT contract_id INTO v_c_mud FROM financing.contracts WHERE contract_no = 'CNT-11-MUD';
    SELECT contract_id INTO v_c_mmq FROM financing.contracts WHERE contract_no = 'CNT-11-MMQ';

    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.partnership_terms (contract_id, partnership_mode, initial_bank_capital_minor, initial_customer_capital_minor, current_bank_capital_minor, current_customer_capital_minor, bank_profit_nisbah_bps, customer_profit_nisbah_bps, bank_loss_share_bps, customer_loss_share_bps, capital_guaranteed_by_customer, profit_sharing_basis)
        VALUES (v_c_mud, 'MUDHARABAH', 100000000, 0, 100000000, 0, 4000, 6000, 10000, 0, TRUE, 'PROFIT_AND_LOSS_SHARING');
    EXCEPTION WHEN check_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_8_FAIL: Mudharabah capital guarantee allowed!'; END IF;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.partnership_terms (contract_id, partnership_mode, initial_bank_capital_minor, initial_customer_capital_minor, current_bank_capital_minor, current_customer_capital_minor, bank_profit_nisbah_bps, customer_profit_nisbah_bps, bank_loss_share_bps, customer_loss_share_bps, profit_sharing_basis)
        VALUES (v_c_mmq, 'MUSYARAKAH_MMQ', 100000000, 200000000, 100000000, 200000000, 5000, 5000, 5000, 5000, 'PROFIT_AND_LOSS_SHARING');
    EXCEPTION WHEN check_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_8_FAIL: MMQ disproportionate 50%% loss on 1/3 capital allowed!'; END IF;

    -- Exact rounded 1/3 = 3333 / 6667 passes!
    INSERT INTO financing.partnership_terms (contract_id, partnership_mode, initial_bank_capital_minor, initial_customer_capital_minor, current_bank_capital_minor, current_customer_capital_minor, bank_profit_nisbah_bps, customer_profit_nisbah_bps, bank_loss_share_bps, customer_loss_share_bps, profit_sharing_basis, mmq_total_units, mmq_bank_remaining_units, mmq_unit_pricing_basis)
    VALUES (v_c_mmq, 'MUSYARAKAH_MMQ', 100000000, 200000000, 100000000, 200000000, 5000, 5000, 3333, 6667, 'PROFIT_AND_LOSS_SHARING', 100, 33, 'MARKET_VALUE_AT_BUYOUT');
    RAISE NOTICE 'PASS CHECK 8 (Mudharabah guarantee blocked; MMQ exact BIGINT 1/3=3333/6667 bps verified!)';

    -- ========================================================================
    -- CHECK 9: Fatwa 153/2022 Mandatory Ibra', Ta'zir Solvency/SAMA & CASH_BASED
    -- ========================================================================
    -- Disburse v_c_mrb1 using Soetta deposit txn (cross-branch trigger verifier!)
    INSERT INTO financing.contract_transactions (contract_id, jurisdiction_code, office_code, tx_type, currency_code, amount_minor, principal_portion_minor, business_date, value_date, idempotency_key, settlement_deposit_txn_id, recorded_by_staff_id)
    VALUES (v_c_mrb1, 'ID', 'KCP-MLG-DINOYO', 'DISBURSEMENT', 'IDR', 100000000, 100000000, v_b_date, v_b_date, 'TX-11-DISB-MRB1', v_dep_txn_disb, v_s_dinoyo)
    RETURNING tx_id INTO v_tx_disb;

    -- Early settlement with ibra_rebate_minor=0 MUST fail under Fatwa 153/2022 (installment #2 = 10M unearned margin!)
    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.contract_transactions (contract_id, jurisdiction_code, office_code, tx_type, currency_code, amount_minor, principal_portion_minor, margin_or_ujrah_portion_minor, ibra_rebate_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
        VALUES (v_c_mrb1, 'ID', 'KCP-MLG-DINOYO', 'EARLY_SETTLEMENT', 'IDR', 120000000, 100000000, 20000000, 0, v_b_date, v_b_date, 'TX-11-IBRA-ZERO', v_s_dinoyo);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%FATWA_153_2022_MANDATORY_IBRA_SHORTFALL%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_9_FAIL: Fatwa 153/2022 allowed 0 Ibra'' with 10M unearned margin!'; END IF;

    -- Ta'zir on INSOLVENT_DISTRESSED party blocked!
    INSERT INTO financing.contracts (contract_no, jurisdiction_code, office_code, sharia_policy_profile_code, application_id, product_id, accounting_basis, sharia_contract_type, subject_matter_class, early_settlement_policy, customer_party_id, signed_akad_doc_id, rm_staff_id, currency_code, principal_minor, total_margin_or_ujrah_minor, qimah_haliyyah_minor, qimah_ismiyyah_minor, tenor_months, akad_date, first_due_date, maturity_date)
    VALUES ('CNT-11-SOE', 'ID', 'KCP-MLG-SOETTA', 'ID_DSN_MUI', v_app_mrb_soe, v_prod_mrb, 'ACCRUAL_PERIODIC', 'MURABAHA', 'AYN_ASSET', 'IBRA_MANDATORY_153', v_p_insolv, v_doc_akad, v_s_dinoyo, 'IDR', 100000000, 20000000, 100000000, 120000000, 12, v_b_date, v_b_date, DATE '2027-12-25')
    RETURNING contract_id INTO v_c_mrb_soe;
    INSERT INTO financing.schedule_versions (contract_id, version_no, change_reason, is_current) VALUES (v_c_mrb_soe, 1, 'INITIAL_AKAD', TRUE) RETURNING version_id INTO v_sv_soe_v1;
    INSERT INTO financing.repayment_schedules (contract_id, version_id, installment_no, from_date, due_date, principal_due_minor, margin_or_ujrah_due_minor) VALUES (v_c_mrb_soe, v_sv_soe_v1, 1, v_b_date, DATE '2027-12-25', 100000000, 20000000) RETURNING schedule_id INTO v_sch_soe_1;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.contract_charges (contract_id, charge_code, charge_sharia_kind, target_gl_code, currency_code, assessed_amount_minor, solvency_verified, due_date, maker_staff_id)
        VALUES (v_c_mrb_soe, 'CHG_TAZIR_11', 'TAZIR_CHARITY', '262100', 'IDR', 50000, TRUE, v_b_date, v_s_dinoyo);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_TAZIR_ON_INSOLVENT_FORBIDDEN%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_9_FAIL: Ta''zir assessed on INSOLVENT_DISTRESSED party!'; END IF;

    -- Ta'zir blocked under SA_SAMA_HANBALI!
    INSERT INTO financing.contracts (contract_no, jurisdiction_code, office_code, sharia_policy_profile_code, application_id, product_id, accounting_basis, sharia_contract_type, subject_matter_class, early_settlement_policy, customer_party_id, signed_akad_doc_id, rm_staff_id, currency_code, principal_minor, total_margin_or_ujrah_minor, tenor_months, akad_date, first_due_date, maturity_date)
    VALUES ('CNT-11-SA', 'SA', 'HO-SA-00', 'SA_SAMA_HANBALI', v_app_mrb_sa, v_prod_mrb_sa, 'ACCRUAL_PERIODIC', 'MURABAHA', 'AYN_ASSET', 'IBRA_DISCRETIONARY', v_p_cust, v_doc_akad, v_s_dinoyo, 'SAR', 100000000, 12000000, 12, v_b_date, v_b_date, DATE '2027-12-25')
    RETURNING contract_id INTO v_c_mrb_sa;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.contract_transactions (contract_id, jurisdiction_code, office_code, tx_type, currency_code, amount_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
        VALUES (v_c_mrb_sa, 'SA', 'HO-SA-00', 'TAZIR_CHARITY_ASSESSMENT', 'SAR', 50000, v_b_date, v_b_date, 'TX-11-SA-TAZIR', v_s_dinoyo);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_TAZIR_FORBIDDEN%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_9_FAIL: Ta''zir allowed under SA_SAMA_HANBALI!'; END IF;

    -- Deferred items blocked on CASH_BASED contract; allowed + clawback math on ACCRUAL!
    INSERT INTO financing.contracts (contract_no, jurisdiction_code, office_code, sharia_policy_profile_code, application_id, product_id, accounting_basis, sharia_contract_type, subject_matter_class, early_settlement_policy, customer_party_id, rm_staff_id, currency_code, principal_minor, total_margin_or_ujrah_minor, tenor_months, akad_date, first_due_date, maturity_date)
    VALUES ('CNT-11-CASH', 'ID', 'KCP-MLG-DINOYO', 'ID_DSN_MUI', v_app_mrb_cash, v_prod_mrb_cash, 'CASH_BASED', 'MURABAHA', 'AYN_ASSET', 'IBRA_MANDATORY_153', v_p_cust, v_s_dinoyo, 'IDR', 100000000, 10000000, 12, v_b_date, v_b_date, DATE '2027-12-25')
    RETURNING contract_id INTO v_c_mrb_cash;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.deferred_items (contract_id, item_kind, currency_code, original_amount_minor, start_date, end_date)
        VALUES (v_c_mrb_cash, 'DEFERRED_UJRAH_FEE', 'IDR', 500000, v_b_date, DATE '2027-12-25');
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%DEFERRED_ITEM_FORBIDDEN_ON_CASH_BASIS%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_9_FAIL: deferred item created on CASH_BASED!'; END IF;

    INSERT INTO financing.deferred_items (contract_id, item_kind, currency_code, original_amount_minor, start_date, end_date)
    VALUES (v_c_mrb1, 'DEFERRED_ORIGINATION_COST', 'IDR', 1000000, v_b_date, DATE '2027-12-25') RETURNING item_id INTO v_def_item;
    INSERT INTO financing.deferred_item_amortizations (contract_id, item_id, entry_kind, amount_minor, business_date)
    VALUES (v_c_mrb1, v_def_item, 'AMORTIZATION', 400000, v_b_date),
           (v_c_mrb1, v_def_item, 'CLAWBACK',     600000, v_b_date);
    RAISE NOTICE 'PASS CHECK 9 (Fatwa 153/2022 Ibra'', insolvent/SAMA Ta''zir ban, CASH_BASED block & clawback math!)';

    -- ========================================================================
    -- CHECK 10: Anti-Qalb al-Dayn & Restructuring Margin Inflation
    -- ========================================================================
    v_blocked := FALSE;
    BEGIN
        UPDATE financing.schedule_versions SET is_current = FALSE WHERE version_id = v_sv_mrb1_v1;
        INSERT INTO financing.schedule_versions (contract_id, version_no, change_reason, is_current)
        VALUES (v_c_mrb1, 2, 'RESTRUCTURING_RESCHEDULE', TRUE) RETURNING version_id INTO v_sv_mrb1_v2;
        INSERT INTO financing.repayment_schedules (contract_id, version_id, installment_no, from_date, due_date, principal_due_minor, margin_or_ujrah_due_minor)
        VALUES (v_c_mrb1, v_sv_mrb1_v2, 1, v_b_date, DATE '2028-12-25', 100000000, 20000001); -- +1 minor unit inflation!
        SET CONSTRAINTS ALL IMMEDIATE;
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_QALB_AL_DAYN_MARGIN_INFLATION%' THEN v_blocked := TRUE; END IF;
    END;
    SET CONSTRAINTS ALL DEFERRED;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_10_FAIL: +1 minor unit margin inflation passed schedule conservation!'; END IF;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.contract_term_modifications (contract_id, modification_kind, old_total_margin_minor, new_total_margin_minor, recorded_by_staff_id)
        VALUES (v_c_mrb1, 'PRICE_CHANGE_PROPOSED', 20000000, 21000000, v_s_dinoyo);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_QALB_AL_DAYN_MARGIN_INFLATION%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_10_FAIL: term modification inflated Murabaha margin!'; END IF;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.contract_refinancing_links (old_contract_id, new_contract_id, link_type, old_debt_settled_minor, currency_code, dps_approved_by_staff_id, approval_ticket_id)
        VALUES (v_c_mrb1, v_c_mrb2, 'FASAKH_CONVERSION_TO_SYIRKAH_OR_IJARAH_49_2005', 100000000, 'IDR', v_s_dps, v_ticket_ok);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_QALB_AL_DAYN_ROLLOVER_FORBIDDEN%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_10_FAIL: internal Murabaha -> Murabaha rollover allowed!'; END IF;

    INSERT INTO financing.restructuring_requests (contract_id, request_kind, requested_date, justification_note, approval_ticket_id, requested_by_staff_id, approved_by_staff_id, status)
    VALUES (v_c_mrb1, 'RESCHEDULING_48_2005', v_b_date, 'Tenor extension keeping exact price', v_ticket_ok, v_s_dinoyo, v_s_mgr, 'APPROVED')
    RETURNING request_id INTO v_req_id;
    RAISE NOTICE 'PASS CHECK 10 (Schedule +1 inflation, term hike & Qalb al-Dayn rollover blocked; valid 48/2005 reschedule passed!)';

    -- ========================================================================
    -- CHECK 11: Ledger Integrity, Cross-Contract FK, Hold Reuse, PDC & Kafalah
    -- ========================================================================
    INSERT INTO financing.contract_transactions (contract_id, jurisdiction_code, office_code, tx_type, currency_code, amount_minor, principal_portion_minor, margin_or_ujrah_portion_minor, business_date, value_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_c_mrb1, 'ID', 'KCP-MLG-DINOYO', 'REPAYMENT', 'IDR', 60000000, 50000000, 10000000, v_b_date, v_b_date, 'TX-11-REP-1', v_s_dinoyo)
    RETURNING tx_id INTO v_tx_repay;

    -- Reversing DISBURSEMENT after repayment exists -> blocked!
    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.contract_transactions (contract_id, jurisdiction_code, office_code, tx_type, currency_code, amount_minor, principal_portion_minor, business_date, value_date, idempotency_key, reverses_tx_id, recorded_by_staff_id)
        VALUES (v_c_mrb1, 'ID', 'KCP-MLG-DINOYO', 'REVERSAL', 'IDR', 100000000, 100000000, v_b_date, v_b_date, 'TX-11-REV-DISB', v_tx_disb, v_s_dinoyo);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%DISBURSEMENT_REVERSAL_BLOCKED%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_11_FAIL: reversed disbursement after repayment!'; END IF;

    -- Reverse repayment once -> OK; twice or reverse-of-reversal -> blocked!
    INSERT INTO financing.contract_transactions (contract_id, jurisdiction_code, office_code, tx_type, currency_code, amount_minor, principal_portion_minor, margin_or_ujrah_portion_minor, business_date, value_date, idempotency_key, reverses_tx_id, recorded_by_staff_id)
    VALUES (v_c_mrb1, 'ID', 'KCP-MLG-DINOYO', 'REVERSAL', 'IDR', 60000000, 50000000, 10000000, v_b_date, v_b_date, 'TX-11-REV-REP1', v_tx_repay, v_s_dinoyo)
    RETURNING tx_id INTO v_tx_rev;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.contract_transactions (contract_id, jurisdiction_code, office_code, tx_type, currency_code, amount_minor, business_date, value_date, idempotency_key, reverses_tx_id, recorded_by_staff_id)
        VALUES (v_c_mrb1, 'ID', 'KCP-MLG-DINOYO', 'REVERSAL', 'IDR', 60000000, v_b_date, v_b_date, 'TX-11-REV-TWICE', v_tx_repay, v_s_dinoyo);
    EXCEPTION WHEN unique_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_11_FAIL: double reversal allowed!'; END IF;

    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.contract_transactions (contract_id, jurisdiction_code, office_code, tx_type, currency_code, amount_minor, business_date, value_date, idempotency_key, reverses_tx_id, recorded_by_staff_id)
        VALUES (v_c_mrb1, 'ID', 'KCP-MLG-DINOYO', 'REVERSAL', 'IDR', 60000000, v_b_date, v_b_date, 'TX-11-REV-REV', v_tx_rev, v_s_dinoyo);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%REVERSAL_OF_REVERSAL_FORBIDDEN%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_11_FAIL: reversal of reversal allowed!'; END IF;

    -- Cross-contract installment allocation blocked by composite FK!
    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.transaction_installment_allocations (contract_id, tx_id, schedule_id, principal_minor)
        VALUES (v_c_mrb1, v_tx_repay, v_sch_soe_1, 1000000);
    EXCEPTION WHEN foreign_key_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_11_FAIL: cross-contract allocation allowed!'; END IF;

    -- Kafalah bil Ujrah blocked under BH_AAOIFI, allowed under ID_DSN_MUI Fatwa 11/2000!
    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.contract_guarantors (contract_id, guarantor_party_id, guarantor_role_kind, guaranteed_amount_minor, currency_code, actual_direct_admin_cost_minor, ujrah_fee_minor, ujrah_disclosed_upfront, dps_approved_by_staff_id, created_by_staff_id)
        VALUES (v_c_salam_bh, v_p_guar, 'PERSONAL_KAFIL', 10000000, 'BHD', 100000, 500000, TRUE, v_s_dps, v_s_dinoyo);
    EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE '%SHARIA_KAFALAH_BIL_UJRAH_FORBIDDEN%' THEN v_blocked := TRUE; END IF;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_11_FAIL: paid Kafalah allowed under BH_AAOIFI!'; END IF;

    INSERT INTO financing.contract_guarantors (contract_id, guarantor_party_id, guarantor_role_kind, guaranteed_amount_minor, currency_code, actual_direct_admin_cost_minor, ujrah_fee_minor, ujrah_disclosed_upfront, dps_approved_by_staff_id, created_by_staff_id)
    VALUES (v_c_mrb1, v_p_guar, 'PERSONAL_KAFIL', 20000000, 'IDR', 100000, 500000, TRUE, v_s_dps, v_s_dinoyo)
    RETURNING guarantor_id INTO v_g_id;

    -- Cross-branch hold binding succeeds once; reusing same hold fails!
    INSERT INTO financing.guarantor_fund_allocations (contract_id, guarantor_id, account_hold_id, allocation_kind, amount_minor, currency_code)
    VALUES (v_c_mrb1, v_g_id, v_hold_guar, 'BIND_HOLD', 20000000, 'IDR');
    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.guarantor_fund_allocations (contract_id, guarantor_id, account_hold_id, allocation_kind, amount_minor, currency_code)
        VALUES (v_c_mrb1, v_g_id, v_hold_guar, 'BIND_HOLD', 10000000, 'IDR');
    EXCEPTION WHEN unique_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_11_FAIL: guarantor hold bound twice!'; END IF;

    -- Cross-branch collateral link (KCP-BATU-DIPO -> Dinoyo contract) succeeds!
    INSERT INTO financing.contract_collateral_links (contract_id, collateral_id, lien_id, allocated_coverage_minor, currency_code)
    VALUES (v_c_mrb1, v_col_id, v_lien_id, 100000000, 'IDR');

    -- PDC 3-column UNIQUE!
    INSERT INTO financing.post_dated_instruments (contract_id, schedule_id, issuing_bank_code, drawer_account_no, instrument_no, instrument_kind, currency_code, amount_minor, maturity_date)
    VALUES (v_c_mrb1, v_sch_mrb1_1, 'BSI', '7001234567', 'BG-0001', 'BILYET_GIRO_MUNDUR', 'IDR', 60000000, DATE '2027-01-25');
    v_blocked := FALSE;
    BEGIN
        INSERT INTO financing.post_dated_instruments (contract_id, schedule_id, issuing_bank_code, drawer_account_no, instrument_no, instrument_kind, currency_code, amount_minor, maturity_date)
        VALUES (v_c_mrb1, v_sch_mrb1_2, 'BSI', '7001234567', 'BG-0001', 'BILYET_GIRO_MUNDUR', 'IDR', 60000000, DATE '2027-02-25');
    EXCEPTION WHEN unique_violation THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_11_FAIL: duplicate PDC accepted!'; END IF;
    RAISE NOTICE 'PASS CHECK 11 (Reversals, cross-contract FK, Kafalah policy, hold reuse, collateral link & PDC 3-col UNIQUE!)';

    -- ========================================================================
    -- CHECK 12: Live `app_core_runtime` FORCE RLS & Trigger-Only Helper Block
    -- ========================================================================
    v_blocked := FALSE;
    BEGIN
        PERFORM * FROM party.fn_trg_get_party_compliance(v_p_cust);
    EXCEPTION WHEN insufficient_privilege THEN v_blocked := TRUE;
    END;
    IF NOT v_blocked THEN RAISE EXCEPTION 'CHECK_12_FAIL: direct call to trigger-only helper succeeded!'; END IF;

    SET LOCAL ROLE app_core_runtime;
    PERFORM set_config('app.user_id', v_u_dinoyo::TEXT, true);
    PERFORM set_config('app.active_role', 'BR_RET_RM', true);
    SELECT COUNT(*) INTO v_cnt FROM financing.contracts WHERE contract_id IN (v_c_mrb1, v_c_mrb_soe);
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'CHECK_12_FAIL: Dinoyo RM expected 1 contract, got %', v_cnt; END IF;

    PERFORM set_config('app.user_id', v_u_mgr::TEXT, true);
    PERFORM set_config('app.active_role', 'BR_MGR', true);
    SELECT COUNT(*) INTO v_cnt FROM financing.contracts WHERE contract_id IN (v_c_mrb1, v_c_mrb_soe);
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'CHECK_12_FAIL: KC Mgr with DENY Soetta expected 1 contract, got %', v_cnt; END IF;
    RESET ROLE;
    RAISE NOTICE 'PASS CHECK 12 (Trigger-only helper blocked 42501; live FORCE RLS Dinoyo=1 & KC Mgr DENY Soetta=1!)';

    RAISE EXCEPTION 'CLEAN_ROLLBACK_OK';
END;
$$;
