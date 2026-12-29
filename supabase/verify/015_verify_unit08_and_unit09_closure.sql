-- ============================================================================
-- VERIFICATION SUITE 015: `party` Unit 08 (4 Tables) + `platform_ops` Unit 09
--                         (4 Tables) — FULL 18/18 SCHEMA & FINERACT CLOSURE
-- Wrapped in BEGIN ... ROLLBACK — zero synthetic leaks!
-- ============================================================================

BEGIN;

DO $$
DECLARE
    v_party_rls INT;
    v_ops_rls   INT;
    v_missing   INT;
    v_s_maker   UUID;
    v_s_checker UUID;
    v_s_other   UUID;
    v_u_maker   UUID;
    v_u_checker UUID;
    v_u_other   UUID;
    v_doc_csv   UUID;
    v_p_a       UUID;
    v_p_b       UUID;
    v_grp_top   UUID;
    v_grp_sub   UUID;
    v_job_id    UUID;
    v_note_id   UUID;
    v_cnt       INT;
    v_raised    BOOLEAN;
BEGIN
    -- CHECK 1: All 18 schemas populated, 0 tables missing ENABLE + FORCE RLS
    SELECT COUNT(*) INTO v_party_rls FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='party'        AND c.relkind='r' AND c.relrowsecurity AND c.relforcerowsecurity;
    SELECT COUNT(*) INTO v_ops_rls   FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='platform_ops' AND c.relkind='r' AND c.relrowsecurity AND c.relforcerowsecurity;
    IF v_party_rls < 14 OR v_ops_rls <> 16 THEN
        RAISE EXCEPTION 'CHECK_1a_FAIL: expected party>=14 ops=16, got party=% ops=%', v_party_rls, v_ops_rls;
    END IF;
    SELECT COUNT(*) INTO v_missing
    FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname IN (
        'ref_data','party','accounting','doc_registry','security_iam','platform_ops',
        'product_factory','collateral','trade_asset','origination',
        'funding','financing','bullion','social_finance','cash_payment','treasury',
        'reporting','market_intel'
    ) AND c.relkind='r' AND NOT (c.relrowsecurity AND c.relforcerowsecurity);
    IF v_missing <> 0 THEN RAISE EXCEPTION 'CHECK_1b_FAIL: % tables missing FORCE RLS!', v_missing; END IF;
    RAISE NOTICE 'PASS CHECK 1 (18/18 schemas FORCE RLS complete: party=14/14, platform_ops=16/16, missing=0)';

    -- Fixtures
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-15-MKR', 'Maker 15', 'ID', 'KCP-MLG-DINOYO', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_maker;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-15-CHK', 'Checker 15', 'ID', 'HO-00', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_checker;
    INSERT INTO security_iam.staff (employee_nip, full_name, jurisdiction_code, home_office_code, employment_status, smr_cert_valid_to)
    VALUES ('NIP-15-OTH', 'Other 15', 'ID', 'KCP-MLG-DINOYO', 'ACTIVE', DATE '2028-01-01') RETURNING staff_id INTO v_s_other;

    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_maker,   'u15_mkr') RETURNING user_id INTO v_u_maker;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_checker, 'u15_chk') RETURNING user_id INTO v_u_checker;
    INSERT INTO security_iam.app_users (staff_id, username) VALUES (v_s_other,   'u15_oth') RETURNING user_id INTO v_u_other;

    INSERT INTO security_iam.user_role_assignments (user_id, staff_id, role_code, scoped_office_code, assignment_type, valid_period, maker_user_id, checker_user_id)
    VALUES (v_u_maker, v_s_maker, 'BR_CSO', 'KCP-MLG-DINOYO', 'PERMANENT', tstzrange(now() - interval '1 hour', NULL, '[)'), v_u_other, v_u_checker);

    INSERT INTO doc_registry.documents (jurisdiction_code, office_code, policy_code, entity_schema, entity_ref_id, doc_type, storage_bucket, storage_uri, s3_object_version_id, mime_type, byte_size, sha256_hex, retention_until, uploaded_by_uid)
    VALUES ('ID', 'KCP-MLG-DINOYO', 'ID_AKAD_10Y', 'platform_ops', 'imp-15', 'BULK_CSV', 'bss-worm', 's3://bss/imp15.csv', 'v1', 'text/csv', 512, repeat('9',64), DATE '2036-12-27', v_u_maker) RETURNING document_id INTO v_doc_csv;

    INSERT INTO party.parties (cif_no, jurisdiction_code, home_office_code, party_kind, party_roles, legal_name, display_name, kyc_status, activated_on)
    VALUES
        ('CIF-15-A', 'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', ARRAY['CUSTOMER'], 'Member A 15', 'Mem A', 'ACTIVE', DATE '2026-12-01'),
        ('CIF-15-B', 'ID', 'KCP-MLG-DINOYO', 'INDIVIDUAL', ARRAY['CUSTOMER'], 'Member B 15', 'Mem B', 'ACTIVE', DATE '2026-12-01');
    SELECT party_id INTO v_p_a FROM party.parties WHERE cif_no = 'CIF-15-A';
    SELECT party_id INTO v_p_b FROM party.parties WHERE cif_no = 'CIF-15-B';

    -- CHECK 2: Self-family / self-relationship blocked + overlapping GIST blocked
    v_raised := FALSE;
    BEGIN
        INSERT INTO party.party_family_members (party_id, linked_party_id, full_name, relationship_kind)
        VALUES (v_p_a, v_p_a, 'Self', 'SPOUSE');
    EXCEPTION WHEN check_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2a_FAIL: self family member allowed!'; END IF;

    INSERT INTO party.party_relationships (from_party_id, to_party_id, relationship_type, ownership_share_bps)
    VALUES (v_p_a, v_p_b, 'GUARANTOR_KAFIL', 5000);
    v_raised := FALSE;
    BEGIN
        INSERT INTO party.party_relationships (from_party_id, to_party_id, relationship_type, ownership_share_bps)
        VALUES (v_p_a, v_p_b, 'GUARANTOR_KAFIL', 3000);
    EXCEPTION WHEN exclusion_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_2b_FAIL: overlapping party relationship allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 2 (Self-link blocked + GIST non-overlapping party_relationships enforced)';

    -- CHECK 3: `ltree` client_groups hierarchy & cycle prevention
    INSERT INTO party.client_groups (group_code, group_name, group_kind, group_level, office_code, group_path)
    VALUES ('GRP-TOP-15', 'Majelis Malang Top', 'BMT_MAJELIS_CENTER', 1, 'KCP-MLG-DINOYO', 'placeholder'::extensions.ltree)
    RETURNING group_id INTO v_grp_top;

    INSERT INTO party.client_groups (group_code, group_name, group_kind, group_level, parent_group_id, office_code, group_path)
    VALUES ('GRP-SUB-15', 'Kelompok Dinoyo 1', 'BMT_SOLIDARITY_GROUP', 2, v_grp_top, 'KCP-MLG-DINOYO', 'placeholder'::extensions.ltree)
    RETURNING group_id INTO v_grp_sub;

    INSERT INTO party.client_group_memberships (group_id, party_id, member_role, joined_on)
    VALUES (v_grp_sub, v_p_a, 'LEADER_KETUA', DATE '2026-12-01');

    v_raised := FALSE;
    BEGIN
        UPDATE party.client_groups SET parent_group_id = v_grp_sub, group_level = 3 WHERE group_id = v_grp_top;
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%GROUP_CYCLE_FORBIDDEN%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_3_FAIL: cyclic client_groups reparent allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 3 (ltree client_groups hierarchy built + cycle BLOCKED)';

    -- CHECK 4: `bulk_import_jobs` conservation + NO_DELETE
    v_raised := FALSE;
    BEGIN
        INSERT INTO platform_ops.bulk_import_jobs (jurisdiction_code, office_code, target_domain, source_doc_id, idempotency_key, total_rows, success_rows, failed_rows, submitted_by_staff_id)
        VALUES ('ID', 'KCP-MLG-DINOYO', 'PARTIES_CIF', v_doc_csv, 'imp-bad-15', 10, 7, 5, v_s_maker);
    EXCEPTION WHEN check_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4a_FAIL: bad bulk import counters allowed!'; END IF;

    INSERT INTO platform_ops.bulk_import_jobs (jurisdiction_code, office_code, target_domain, source_doc_id, idempotency_key, total_rows, success_rows, failed_rows, submitted_by_staff_id)
    VALUES ('ID', 'KCP-MLG-DINOYO', 'PARTIES_CIF', v_doc_csv, 'imp-ok-15', 10, 9, 1, v_s_maker) RETURNING import_job_id INTO v_job_id;

    v_raised := FALSE;
    BEGIN
        DELETE FROM platform_ops.bulk_import_jobs WHERE import_job_id = v_job_id;
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%NO_AUDIT_ERASURE%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_4b_FAIL: bulk_import_jobs DELETE allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 4 (bulk_import_jobs row conservation + NO_DELETE)';

    -- CHECK 5: `entity_notes` Append-Only
    INSERT INTO platform_ops.entity_notes (entity_domain, entity_id, office_code, note_category, note_body, created_by_staff_id)
    VALUES ('PARTY', v_p_a, 'KCP-MLG-DINOYO', 'SHARIA_REVIEW', 'Initial KYC clear.', v_s_maker) RETURNING note_id INTO v_note_id;
    v_raised := FALSE;
    BEGIN
        UPDATE platform_ops.entity_notes SET note_body = 'tampered' WHERE note_id = v_note_id;
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%NO_AUDIT_ERASURE%' THEN v_raised := TRUE; ELSE RAISE; END IF;
    END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_5_FAIL: entity_notes UPDATE allowed!'; END IF;
    RAISE NOTICE 'PASS CHECK 5 (entity_notes strictly Append-Only)';

    -- CHECK 6: `webhook_subscriptions` HTTPS-only + PG17 anti-secret JSONPath
    v_raised := FALSE;
    BEGIN
        INSERT INTO platform_ops.webhook_subscriptions (jurisdiction_code, subscription_name, target_url, subscribed_events, secret_vault_ref, created_by_staff_id)
        VALUES ('ID', 'bad_http', 'http://insecure.local/hook', ARRAY['TXN'], 'vault:wh1', v_s_checker);
    EXCEPTION WHEN check_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_6a_FAIL: plain HTTP webhook allowed!'; END IF;

    v_raised := FALSE;
    BEGIN
        INSERT INTO platform_ops.webhook_subscriptions (jurisdiction_code, subscription_name, target_url, subscribed_events, secret_vault_ref, headers_metadata_json, created_by_staff_id)
        VALUES ('ID', 'bad_secret', 'https://ok.local/hook', ARRAY['TXN'], 'vault:wh2', '{"nested":{"api_key":"leak"}}'::jsonb, v_s_checker);
    EXCEPTION WHEN check_violation THEN v_raised := TRUE; END;
    IF NOT v_raised THEN RAISE EXCEPTION 'CHECK_6b_FAIL: embedded api_key secret allowed!'; END IF;

    INSERT INTO platform_ops.webhook_subscriptions (jurisdiction_code, subscription_name, target_url, subscribed_events, secret_vault_ref, headers_metadata_json, created_by_staff_id)
    VALUES ('ID', 'ok_hook_15', 'https://hooks.partner-bank.example/v1/events', ARRAY['TXN'], 'vault:wh3', '{"x_env":"staging","retries":[1,2,3]}'::jsonb, v_s_checker);
    RAISE NOTICE 'PASS CHECK 6 (webhook_subscriptions HTTPS-only + anti-secret JSONPath incl. nested primitives)';

    -- CHECK 7: `user_notifications` personal inbox isolation under REAL `app_core_runtime`
    INSERT INTO platform_ops.user_notifications (recipient_user_id, recipient_staff_id, office_code, severity, category, title, message_body)
    VALUES
        (v_u_maker, v_s_maker, 'KCP-MLG-DINOYO', 'ACTION_REQUIRED', 'APPROVAL_4EYES', 'My Ticket', 'Please review'),
        (v_u_other, v_s_other, 'KCP-MLG-DINOYO', 'SHARIA_ALERT',    'EWS_COVENANT',   'Other Ticket', 'Private alert');

    SET LOCAL ROLE app_core_runtime;
    PERFORM set_config('app.user_id', v_u_maker::TEXT, TRUE);
    PERFORM set_config('app.active_role', 'BR_CSO', TRUE);
    SELECT COUNT(*) INTO v_cnt FROM platform_ops.user_notifications;
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'CHECK_7_FAIL: maker saw % notifications (expected strictly 1 own)!', v_cnt; END IF;
    RESET ROLE;
    RAISE NOTICE 'PASS CHECK 7 (REAL app_core_runtime personal inbox isolation: maker saw strictly 1/2)';

    RAISE NOTICE '=== SLICE 015 VERIFY COMPLETE: 7/7 ADVERSARIAL CHECKS PASSED ===';
END;
$$;

ROLLBACK;
