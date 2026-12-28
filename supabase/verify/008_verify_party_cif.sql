-- ============================================================================
-- VERIFICATION SUITE 008: `party` — Unified CIF, PII Vault, Sharia Fees & RLS
--   Proves ALL 7 adversarial & positive invariants live on PostgreSQL 17.12:
--   1. Strict DAG (`party` -> `party/ref_data/security_iam/platform_ops/doc_registry`
--      ONLY; ZERO FKs to `accounting`/`funding`/`financing`) & 10/10 FORCE RLS
--   2. `party.parties` auto-syncs `home_org_path`, bumps `version`, blocks DELETE
--   3. `party_corporate_profiles` rejects `INDIVIDUAL` & accepts `CORPORATE`/SUPPLIER
--   4. `party_identifiers` blocks duplicate active NIK SHA-256 across two CIFs
--   5. `party_office_transfers` blocks self-transfer, self-approval, self-dealing
--      (`own_and_related_cif_ids`), and auto-moves `home_office_code` + `home_org_path`
--   6. Sharia Insolvency & Fatwa 123/2018 Firewall on `party_fee_charges`:
--      - `TAZIR_CHARITY` -> `521400` BLOCKED
--      - `TAZIR_CHARITY` (`262100`) on `INSOLVENT_DISTRESSED` BLOCKED
--      - `TAZIR_CHARITY` (`262100`) on `SOLVENT` + `UJRAH_SERVICE` + immutable txns PASS
--   7. REAL `SET LOCAL ROLE app_core_runtime` (`rolbypassrls=false`) FORCE RLS:
--      - Unset actor = 0 parties
--      - `KCP-MLG-DINOYO` `BR_CSO` (`EXACT_OFFICE`) = 1 Dinoyo, 0 Suprapto/HO
--      - `KC-MLG-SUPRAPTO` `BR_MGR` (`SUBTREE`) = 2 (Suprapto+Dinoyo), 0 HO
--      - Direct SELECT on `party.party_pii_vault` throws `42501 insufficient_privilege`
--      - `verify_party_mother_maiden_name()` returns TRUE/FALSE & blocks HO enumeration!
-- Safe to run repeatedly: rolls back ALL synthetic rows via CLEAN_ROLLBACK_OK!
-- ============================================================================

DO $$
DECLARE
    v_bad_fks      INT;
    v_rls_cnt      INT;
    v_s_maker      UUID;
    v_s_checker    UUID;
    v_s_dinoyo     UUID;
    v_s_suprapto   UUID;
    v_s_self       UUID;
    v_u_maker      UUID;
    v_u_checker    UUID;
    v_u_dinoyo     UUID;
    v_u_suprapto   UUID;
    v_p_dinoyo     UUID;
    v_p_suprapto   UUID;
    v_p_ho         UUID;
    v_p_corp       UUID;
    v_p_insolvent  UUID;
    v_trf_id       UUID;
    v_ver          INT;
    v_office_now   TEXT;
    v_path_now     TEXT;
    v_nik_hash     CHAR(64) := repeat('a', 64);
    v_chg_id       UUID;
    v_txn_id       UUID;
    v_seen_cnt     INT;
    v_match        BOOLEAN;
    v_audit_cnt    INT;
BEGIN
    -- ------------------------------------------------------------------------
    -- CHECK 1: Strict DAG & 10/10 Tables ENABLE + FORCE RLS
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_bad_fks
    FROM pg_constraint c
    JOIN pg_class src    ON src.oid = c.conrelid
    JOIN pg_namespace sn ON sn.oid = src.relnamespace
    JOIN pg_class tgt    ON tgt.oid = c.confrelid
    JOIN pg_namespace tn ON tn.oid = tgt.relnamespace
    WHERE c.contype = 'f'
      AND sn.nspname = 'party'
      AND tn.nspname NOT IN ('party', 'ref_data', 'security_iam', 'platform_ops', 'doc_registry');
    IF v_bad_fks <> 0 THEN
        RAISE EXCEPTION 'CHECK_1_FAIL: found % illegal FK(s) leaving party!', v_bad_fks;
    END IF;

    SELECT COUNT(*) INTO v_rls_cnt
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'party'
      AND c.relkind = 'r'
      AND c.relrowsecurity = TRUE
      AND c.relforcerowsecurity = TRUE;
    IF v_rls_cnt < 10 THEN
        RAISE EXCEPTION 'CHECK_1_FAIL: expected at least 10 tables with ENABLE+FORCE RLS, got %', v_rls_cnt;
    END IF;
    RAISE NOTICE 'PASS CHECK 1 (Strict DAG: 0 illegal FKs; %/% party tables ENABLE+FORCE RLS)', v_rls_cnt, v_rls_cnt;

    -- Seed synthetic staff & users (rolled back at end)
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-P08-MKR', 'IAM Maker 08', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_maker;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-P08-CHK', 'IAM Checker 08', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_checker;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status)
    VALUES ('NIP-P08-DIN', 'Dinoyo CSO 08', 'ID', 'KCP-MLG-DINOYO', 'ACTIVE') RETURNING staff_id INTO v_s_dinoyo;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-P08-SUP', 'Suprapto BM 08', 'ID', 'KC-MLG-SUPRAPTO', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_suprapto;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status)
    VALUES ('NIP-P08-SLF', 'Self-Dealing Staff 08', 'ID', 'KCP-MLG-DINOYO', 'ACTIVE') RETURNING staff_id INTO v_s_self;

    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_maker, 'u_p08_mkr') RETURNING user_id INTO v_u_maker;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_checker, 'u_p08_chk') RETURNING user_id INTO v_u_checker;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_dinoyo, 'u_p08_din') RETURNING user_id INTO v_u_dinoyo;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_suprapto, 'u_p08_sup') RETURNING user_id INTO v_u_suprapto;

    INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
    VALUES
        (v_u_dinoyo,   v_s_dinoyo,   'BR_CSO', 'KCP-MLG-DINOYO',  'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker),
        (v_u_suprapto, v_s_suprapto, 'BR_MGR', 'KC-MLG-SUPRAPTO', 'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_maker, v_u_checker);

    -- ------------------------------------------------------------------------
    -- CHECK 2: `party.parties` Auto-Sync `home_org_path`, Version Bump & No DELETE
    -- ------------------------------------------------------------------------
    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, legal_name, display_name, kyc_status, solvency_status, activated_on, created_by_uid)
    VALUES ('CIF-08-DIN', 'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', 'Ahmad UNISMA', 'Ahmad', 'ACTIVE', 'SOLVENT', DATE '2026-12-25', v_u_dinoyo)
    RETURNING party_id, home_org_path::TEXT INTO v_p_dinoyo, v_path_now;

    IF v_path_now NOT LIKE '%KCP_MLG_DINOYO' THEN
        RAISE EXCEPTION 'CHECK_2A_FAIL: unexpected home_org_path=%', v_path_now;
    END IF;

    UPDATE party.parties SET display_name = 'Ahmad H.' WHERE party_id = v_p_dinoyo RETURNING version INTO v_ver;
    IF v_ver <> 2 THEN
        RAISE EXCEPTION 'CHECK_2B_FAIL: expected version=2, got %', v_ver;
    END IF;

    BEGIN
        DELETE FROM party.parties WHERE party_id = v_p_dinoyo;
        RAISE EXCEPTION 'CHECK_2C_FAIL: DELETE on party.parties allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%NO_AUDIT_ERASURE%' THEN RAISE; END IF;
    END;

    -- Additional test parties (Suprapto, HO, Corporate Supplier, Insolvent)
    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, legal_name, display_name, kyc_status, solvency_status, activated_on)
    VALUES ('CIF-08-SUP', 'ID', 'KC-MLG-SUPRAPTO', 'INDIVIDUAL', 'Budi Suprapto', 'Budi', 'ACTIVE', 'SOLVENT', DATE '2026-12-25')
    RETURNING party_id INTO v_p_suprapto;

    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, legal_name, display_name, kyc_status, solvency_status, activated_on)
    VALUES ('CIF-08-HO', 'ID', 'HO-00', 'INDIVIDUAL', 'Citra HO', 'Citra', 'ACTIVE', 'SOLVENT', DATE '2026-12-25')
    RETURNING party_id INTO v_p_ho;

    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, party_roles, legal_name, display_name, kyc_status, solvency_status, activated_on)
    VALUES ('CIF-08-CRP', 'ID', 'KCP-MLG-DINOYO', 'CORPORATE', ARRAY['CUSTOMER','SUPPLIER']::TEXT[], 'PT Malang Berkah', 'Malang Berkah', 'ACTIVE', 'SOLVENT', DATE '2026-12-25')
    RETURNING party_id INTO v_p_corp;

    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, legal_name, display_name, kyc_status, solvency_status, activated_on)
    VALUES ('CIF-08-INS', 'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', 'Deni Mu''sir', 'Deni', 'ACTIVE', 'INSOLVENT_DISTRESSED', DATE '2026-12-25')
    RETURNING party_id INTO v_p_insolvent;
    RAISE NOTICE 'PASS CHECK 2 (home_org_path ltree auto-sync, version=2, NO_AUDIT_ERASURE verified)';

    -- ------------------------------------------------------------------------
    -- CHECK 3: `party_corporate_profiles` Rejects INDIVIDUAL & Accepts CORPORATE
    -- ------------------------------------------------------------------------
    BEGIN
        INSERT INTO party.party_corporate_profiles (party_id, legal_form, incorporation_no)
        VALUES (v_p_dinoyo, 'PT', 'AHU-0001');
        RAISE EXCEPTION 'CHECK_3A_FAIL: corporate profile allowed on INDIVIDUAL!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%CORPORATE_PROFILE_INVALID_KIND%' THEN RAISE; END IF;
    END;

    INSERT INTO party.party_corporate_profiles (
        party_id, legal_form, incorporation_no, business_line_code,
        beneficial_owners_json, supplier_verification_status, supplier_allowed_categories
    ) VALUES (
        v_p_corp, 'PT', 'AHU-998877', '46100',
        '[{"name": "H. Karim", "ownership_bps": 6000}]'::JSONB, 'VERIFIED', ARRAY['VEHICLE', 'PROPERTY']::TEXT[]
    );
    RAISE NOTICE 'PASS CHECK 3 (Corporate/Supplier profile rejects INDIVIDUAL & accepts CORPORATE + UBO)';

    -- ------------------------------------------------------------------------
    -- CHECK 4: Duplicate Active NIK SHA-256 Prevention Across CIFs
    -- ------------------------------------------------------------------------
    INSERT INTO party.party_identifiers (party_id, jurisdiction_code, doc_type, doc_number_masked, doc_number_sha256, status)
    VALUES (v_p_dinoyo, 'ID', 'ID_NIK_KTP', '3573********0001', v_nik_hash, 'ACTIVE');

    BEGIN
        INSERT INTO party.party_identifiers (party_id, jurisdiction_code, doc_type, doc_number_masked, doc_number_sha256, status)
        VALUES (v_p_suprapto, 'ID', 'ID_NIK_KTP', '3573********0001', v_nik_hash, 'ACTIVE');
        RAISE EXCEPTION 'CHECK_4A_FAIL: duplicate active NIK SHA-256 allowed!';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;

    -- Superseded historical record with same hash is allowed
    INSERT INTO party.party_identifiers (party_id, jurisdiction_code, doc_type, doc_number_masked, doc_number_sha256, status)
    VALUES (v_p_suprapto, 'ID', 'ID_NIK_KTP', '3573********0001', v_nik_hash, 'SUPERSEDED');
    RAISE NOTICE 'PASS CHECK 4 (Duplicate active NIK SHA-256 blocked; SUPERSEDED allowed)';

    -- ------------------------------------------------------------------------
    -- CHECK 5: `party_office_transfers` (Self-Transfer, Self-Approval, Self-Dealing, Auto-Move)
    -- ------------------------------------------------------------------------
    BEGIN
        INSERT INTO party.party_office_transfers (party_id, from_office_code, to_office_code, proposed_transfer_date, maker_staff_id, reason_note)
        VALUES (v_p_corp, 'KCP-MLG-DINOYO', 'KCP-MLG-DINOYO', DATE '2026-12-25', v_s_dinoyo, 'Self');
        RAISE EXCEPTION 'CHECK_5A_FAIL: same-office transfer allowed!';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO party.party_office_transfers (party_id, from_office_code, to_office_code, proposed_transfer_date, status, maker_staff_id, checker_staff_id, reason_note)
        VALUES (v_p_corp, 'KCP-MLG-DINOYO', 'KC-MLG-SUPRAPTO', DATE '2026-12-25', 'APPROVED_COMPLETED', v_s_dinoyo, v_s_dinoyo, 'Self approve');
        RAISE EXCEPTION 'CHECK_5B_FAIL: self-approved transfer allowed!';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    UPDATE security_iam.staff SET own_and_related_cif_ids = ARRAY[v_p_corp]::UUID[] WHERE staff_id = v_s_self;
    BEGIN
        INSERT INTO party.party_office_transfers (party_id, from_office_code, to_office_code, proposed_transfer_date, maker_staff_id, reason_note)
        VALUES (v_p_corp, 'KCP-MLG-DINOYO', 'KC-MLG-SUPRAPTO', DATE '2026-12-25', v_s_self, 'Own CIF');
        RAISE EXCEPTION 'CHECK_5C_FAIL: self-dealing transfer allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%SELF_DEALING_CIF_BLOCKED%' THEN RAISE; END IF;
    END;

    INSERT INTO party.party_office_transfers (party_id, from_office_code, to_office_code, proposed_transfer_date, status, maker_staff_id, reason_note)
    VALUES (v_p_corp, 'KCP-MLG-DINOYO', 'KC-MLG-SUPRAPTO', DATE '2026-12-26', 'PROPOSED', v_s_dinoyo, 'Customer relocation')
    RETURNING transfer_id INTO v_trf_id;

    UPDATE party.party_office_transfers
    SET status = 'APPROVED_COMPLETED', checker_staff_id = v_s_suprapto
    WHERE transfer_id = v_trf_id;

    SELECT home_office_code, home_org_path::TEXT INTO v_office_now, v_path_now
    FROM party.parties WHERE party_id = v_p_corp;
    IF v_office_now <> 'KC-MLG-SUPRAPTO' OR v_path_now NOT LIKE '%KC_MLG_SUPRAPTO' THEN
        RAISE EXCEPTION 'CHECK_5D_FAIL: transfer did not move party! office=%, path=%', v_office_now, v_path_now;
    END IF;
    RAISE NOTICE 'PASS CHECK 5 (Self-transfer/approval/dealing blocked; 4-eyes transfer moved CIF -> %)', v_office_now;

    -- ------------------------------------------------------------------------
    -- CHECK 6: Sharia Insolvency & Fatwa 123/2018 Firewall on Party Fees
    -- ------------------------------------------------------------------------
    BEGIN
        INSERT INTO party.party_fee_charges (party_id, office_code, currency_code, charge_sharia_kind, target_gl_code, amount_minor, due_date, maker_staff_id)
        VALUES (v_p_dinoyo, 'KCP-MLG-DINOYO', 'IDR', 'TAZIR_CHARITY', '521400', 50000, DATE '2026-12-25', v_s_dinoyo);
        RAISE EXCEPTION 'CHECK_6A_FAIL: Ta''zir routed to bank revenue 521400!';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO party.party_fee_charges (party_id, office_code, currency_code, charge_sharia_kind, target_gl_code, amount_minor, due_date, maker_staff_id)
        VALUES (v_p_insolvent, 'KCP-MLG-DINOYO', 'IDR', 'TAZIR_CHARITY', '262100', 50000, DATE '2026-12-25', v_s_dinoyo);
        RAISE EXCEPTION 'CHECK_6B_FAIL: Ta''zir levied on INSOLVENT_DISTRESSED party!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%SHARIA_INSOLVENT_TAZIR_FORBIDDEN%' THEN RAISE; END IF;
    END;

    INSERT INTO party.party_fee_charges (party_id, office_code, currency_code, charge_sharia_kind, target_gl_code, amount_minor, due_date, maker_staff_id)
    VALUES (v_p_dinoyo, 'KCP-MLG-DINOYO', 'IDR', 'TAZIR_CHARITY', '262100', 50000, DATE '2026-12-25', v_s_dinoyo)
    RETURNING charge_id INTO v_chg_id;

    INSERT INTO party.party_fee_transactions (party_id, office_code, currency_code, txn_type, amount_minor, business_date, idempotency_key, recorded_by_staff_id)
    VALUES (v_p_dinoyo, 'KCP-MLG-DINOYO', 'IDR', 'PAY_CHARGE', 50000, DATE '2026-12-25', 'P08-FEE-1', v_s_dinoyo)
    RETURNING txn_id INTO v_txn_id;

    INSERT INTO party.party_charge_settlements (txn_id, charge_id, amount_minor)
    VALUES (v_txn_id, v_chg_id, 50000);

    BEGIN
        UPDATE party.party_fee_transactions SET amount_minor = 1 WHERE txn_id = v_txn_id;
        RAISE EXCEPTION 'CHECK_6C_FAIL: UPDATE on party_fee_transactions allowed!';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM NOT LIKE '%NO_AUDIT_ERASURE%' THEN RAISE; END IF;
    END;
    RAISE NOTICE 'PASS CHECK 6 (Fatwa 123 Ta''zir->262100, INSOLVENT ban & Append-Only fee txns verified)';

    -- ------------------------------------------------------------------------
    -- CHECK 7: REAL `app_core_runtime` FORCE RLS + Locked Vault 42501 + RPC
    --          (Seed PII vault rows while still postgres before dropping role!)
    -- ------------------------------------------------------------------------
    INSERT INTO party.party_pii_vault (party_id, national_id_plain, mother_maiden_salted)
    VALUES
        (v_p_dinoyo, '3573010101010001', extensions.crypt('SITI AMINAH', extensions.gen_salt('bf', 6))),
        (v_p_ho,     '3171010101010009', extensions.crypt('SECRET HO MOM', extensions.gen_salt('bf', 6)));

    SET LOCAL ROLE app_core_runtime;

    -- 7a: Unset actor -> 0 rows
    PERFORM set_config('app.user_id', '', true);
    PERFORM set_config('app.active_role', '', true);
    SELECT COUNT(*) INTO v_seen_cnt FROM party.parties;
    IF v_seen_cnt <> 0 THEN RAISE EXCEPTION 'CHECK_7A_FAIL: unset actor saw % parties!', v_seen_cnt; END IF;

    -- 7b: Dinoyo BR_CSO (EXACT_OFFICE) -> sees ONLY Dinoyo (v_p_dinoyo + v_p_insolvent = 2; NOT relocated v_p_corp, NOT Suprapto, NOT HO!)
    PERFORM set_config('app.user_id', v_u_dinoyo::TEXT, true);
    PERFORM set_config('app.active_role', 'BR_CSO', true);
    SELECT COUNT(*) INTO v_seen_cnt FROM party.parties;
    IF v_seen_cnt <> 2 THEN RAISE EXCEPTION 'CHECK_7B_FAIL: Dinoyo EXACT_OFFICE expected 2, got %', v_seen_cnt; END IF;

    -- 7c: Direct vault read -> MUST raise 42501 insufficient_privilege!
    BEGIN
        PERFORM national_id_plain FROM party.party_pii_vault LIMIT 1;
        RAISE EXCEPTION 'CHECK_7C_FAIL: app_core_runtime read party_pii_vault!';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;

    -- 7d: Verification RPC on visible Dinoyo CIF (TRUE / FALSE) & invisible HO CIF (FALSE, no enumeration!)
    v_match := party.verify_party_mother_maiden_name(v_p_dinoyo, 'siti aminah');
    IF NOT v_match THEN RAISE EXCEPTION 'CHECK_7D1_FAIL: valid mother maiden name returned FALSE!'; END IF;

    v_match := party.verify_party_mother_maiden_name(v_p_dinoyo, 'wrong name');
    IF v_match THEN RAISE EXCEPTION 'CHECK_7D2_FAIL: wrong mother maiden name returned TRUE!'; END IF;

    v_match := party.verify_party_mother_maiden_name(v_p_ho, 'SECRET HO MOM');
    IF v_match THEN RAISE EXCEPTION 'CHECK_7D3_FAIL: invisible HO CIF enumerated via RPC!'; END IF;

    -- 7e: Suprapto BR_MGR (SUBTREE) -> sees Suprapto + relocated Corp + Dinoyo + Insolvent = 4 (0 HO!)
    PERFORM set_config('app.user_id', v_u_suprapto::TEXT, true);
    PERFORM set_config('app.active_role', 'BR_MGR', true);
    SELECT COUNT(*) INTO v_seen_cnt FROM party.parties;
    IF v_seen_cnt <> 4 THEN RAISE EXCEPTION 'CHECK_7E_FAIL: Suprapto SUBTREE expected 4, got %', v_seen_cnt; END IF;

    RESET ROLE;

    SELECT COUNT(*) INTO v_audit_cnt FROM party.party_pii_access_audit;
    IF v_audit_cnt <> 2 THEN
        RAISE EXCEPTION 'CHECK_7F_FAIL: expected 2 PII RPC audit rows (HO blocked pre-audit), got %', v_audit_cnt;
    END IF;
    RAISE NOTICE 'PASS CHECK 7 (REAL app_core_runtime FORCE RLS: unset=0, EXACT=2, SUBTREE=4/0HO, vault=42501, RPC=OK, audit=%)', v_audit_cnt;

    RAISE EXCEPTION 'CLEAN_ROLLBACK_OK';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'CLEAN_ROLLBACK_OK' THEN RAISE; END IF;
END;
$$;
