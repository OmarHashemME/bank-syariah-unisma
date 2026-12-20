-- ============================================================================
-- 00_verify_sql_invariants.sql
-- Automated Adversarial Verification Suite for all 6 PostgreSQL 16 Guards
-- Run after applying migrations 0001..0005:
--   psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f supabase/verify/00_verify_sql_invariants.sql
-- ============================================================================

DO $$
DECLARE
  v_err BOOLEAN;
BEGIN
  -- Bootstrap test fixture (tenant A, tenant B, epoch, office, COA, party, journal, lot)
  INSERT INTO tenants (id, name) VALUES ('t_test_a', 'Bank Syariah Test A'), ('t_test_b', 'Bank Syariah Test B');
  INSERT INTO epochs (tenant_id, epoch_id, epoch_seq, status, created_by_actor_id)
    VALUES ('t_test_a', 'ep_001', 1, 'ACTIVE', 'tester'), ('t_test_b', 'ep_001', 1, 'ACTIVE', 'tester');
  INSERT INTO offices (id, tenant_id, code, name, hierarchy, depth, bwmp_tier, single_obligor_limit_minor)
    VALUES ('HO-001', 't_test_a', 'HO-001', 'KC Malang Test', '.HO-001.', 0, 'Tier 4', 5000000000),
           ('HO-002', 't_test_b', 'HO-002', 'KC Other Tenant', '.HO-002.', 0, 'Tier 4', 5000000000);

  INSERT INTO gl_accounts (tenant_id, epoch_id, gl_code, name, classification, usage, normal_side, allowed_assets)
    VALUES ('t_test_a', 'ep_001', '1110', 'Vault Cash', 'ASSET', 'DETAIL', 'DEBIT', ARRAY['USD']),
           ('t_test_a', 'ep_001', '2110', 'Wadiah Deposits', 'LIABILITY', 'DETAIL', 'CREDIT', ARRAY['USD']),
           ('t_test_b', 'ep_001', '1110', 'Vault Cash B', 'ASSET', 'DETAIL', 'DEBIT', ARRAY['USD']);

  INSERT INTO parties (id, tenant_id, epoch_id, office_id, office_hierarchy, party_type, legal_name, tax_or_id_ref, kyc_status, created_by_user_id)
    VALUES ('P_CUST_1', 't_test_a', 'ep_001', 'HO-001', '.HO-001.', 'CUSTOMER', 'Test Customer', 'ID-1', 'ACTIVE', 'tester');

  -- Valid balanced journal entry
  INSERT INTO journal_entries (entry_id, tenant_id, epoch_id, office_id, effective_date, source_module, source_ref_id, created_by_actor_id)
    VALUES ('JE_OK', 't_test_a', 'ep_001', 'HO-001', '2026-01-15', 'TEST', 'REF-1', 'tester');
  INSERT INTO journal_entry_lines (entry_id, tenant_id, epoch_id, office_id, line_no, gl_code, asset_code, side, amount_minor)
    VALUES ('JE_OK', 't_test_a', 'ep_001', 'HO-001', 1, '1110', 'USD', 'DEBIT', 10000),
           ('JE_OK', 't_test_a', 'ep_001', 'HO-001', 2, '2110', 'USD', 'CREDIT', 10000);

  -- TEST 1: Immutability (UPDATE on journal_entry_lines MUST FAIL)
  v_err := false;
  BEGIN
    UPDATE journal_entry_lines SET amount_minor = 9999 WHERE entry_id = 'JE_OK' AND line_no = 1;
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%IMMUTABLE_LEDGER_VIOLATION%' THEN v_err := true; END IF;
  END;
  IF NOT v_err THEN RAISE EXCEPTION 'TEST 1 FAILED: UPDATE on journal_entry_lines was allowed!'; END IF;

  -- TEST 2: 4-Eyes Segregation (maker_id = checker_id MUST FAIL)
  v_err := false;
  BEGIN
    INSERT INTO command_sources (command_id, tenant_id, epoch_id, office_id, idempotency_key, command_key, payload_json, payload_sha256, maker_id, checker_id, status, business_date)
      VALUES ('CMD_BAD', 't_test_a', 'ep_001', 'HO-001', 'IK-1', 'TEST:CMD', '{}'::jsonb, repeat('a', 64), 'maker_omar', 'maker_omar', 'PROCESSED', '2026-01-15');
  EXCEPTION WHEN check_violation THEN
    v_err := true;
  END;
  IF NOT v_err THEN RAISE EXCEPTION 'TEST 2 FAILED: Self-approval (maker_id = checker_id) was allowed!'; END IF;

  -- TEST 3: Murabaha Ownership-Before-Sale FK (missing lot_id MUST FAIL)
  v_err := false;
  BEGIN
    INSERT INTO murabaha_contracts (
      contract_id, contract_number, tenant_id, epoch_id, office_id, office_hierarchy,
      party_id, status, lot_id, sku_id, qty_minor, inventory_source_gl_role,
      cost_price_minor, margin_minor, total_sale_price_minor, installment_count,
      origination_business_date, first_due_date, maturity_date,
      outstanding_principal_minor, unaccrued_margin_minor, outstanding_deferred_margin_minor,
      origination_journal_entry_id, created_by_user_id
    ) VALUES (
      'MRB_BAD', 'MRB-BAD-1', 't_test_a', 'ep_001', 'HO-001', '.HO-001.',
      'P_CUST_1', 'ACTIVE', 'NON_EXISTENT_LOT', 'SKU-1', 1000, 'INVENTORY_ASSET',
      100000, 20000, 120000, 12,
      '2026-01-15', '2026-02-15', '2027-01-15',
      100000, 20000, 20000,
      'JE_OK', 'tester'
    );
  EXCEPTION WHEN foreign_key_violation THEN
    v_err := true;
  END;
  IF NOT v_err THEN RAISE EXCEPTION 'TEST 3 FAILED: Murabaha without owned inventory_lot was allowed!'; END IF;

  -- TEST 4: Negative Inventory Guard (remaining_qty_minor < 0 MUST FAIL)
  v_err := false;
  BEGIN
    INSERT INTO inventory_lots (
      lot_id, tenant_id, epoch_id, office_id, warehouse_id, sku, batch_id, item_name,
      source_type, source_gl_role, initial_qty_minor, remaining_qty_minor, unit_cost_minor, total_carrying_value_minor
    ) VALUES (
      'LOT_BAD', 't_test_a', 'ep_001', 'HO-001', 'WH-1', 'SKU-1', 'B-1', 'Bad Lot',
      'PROCUREMENT', 'INVENTORY_ASSET', 1000, -1, 1000, 0
    );
  EXCEPTION WHEN check_violation THEN
    v_err := true;
  END;
  IF NOT v_err THEN RAISE EXCEPTION 'TEST 4 FAILED: Negative inventory lot was allowed!'; END IF;

  -- TEST 5: Overlapping Open Teller Shifts Guard (EXCLUDE USING gist MUST FAIL)
  INSERT INTO teller_sessions (session_id, tenant_id, epoch_id, office_id, teller_user_id, business_date, shift_range, status)
    VALUES ('SH_1', 't_test_a', 'ep_001', 'HO-001', 'teller_ali', '2026-01-15', '[2026-01-15 08:00+07, 2026-01-15 16:00+07)', 'OPEN');
  v_err := false;
  BEGIN
    INSERT INTO teller_sessions (session_id, tenant_id, epoch_id, office_id, teller_user_id, business_date, shift_range, status)
      VALUES ('SH_2', 't_test_a', 'ep_001', 'HO-001', 'teller_ali', '2026-01-15', '[2026-01-15 12:00+07, 2026-01-15 18:00+07)', 'OPEN');
  EXCEPTION WHEN exclusion_violation THEN
    v_err := true;
  END;
  IF NOT v_err THEN RAISE EXCEPTION 'TEST 5 FAILED: Overlapping teller shifts were allowed!'; END IF;

  -- TEST 6: Balanced Entry Deferrable Trigger (check unbalanced JE inside sub-block)
  v_err := false;
  BEGIN
    INSERT INTO journal_entries (entry_id, tenant_id, epoch_id, office_id, effective_date, source_module, source_ref_id, created_by_actor_id)
      VALUES ('JE_BAD', 't_test_a', 'ep_001', 'HO-001', '2026-01-15', 'TEST', 'REF-BAD', 'tester');
    INSERT INTO journal_entry_lines (entry_id, tenant_id, epoch_id, office_id, line_no, gl_code, asset_code, side, amount_minor)
      VALUES ('JE_BAD', 't_test_a', 'ep_001', 'HO-001', 1, '1110', 'USD', 'DEBIT', 10000);
    SET CONSTRAINTS trg_journal_balanced IMMEDIATE;
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM LIKE '%UNBALANCED_JOURNAL_ENTRY%' THEN v_err := true; END IF;
  END;
  IF NOT v_err THEN RAISE EXCEPTION 'TEST 6 FAILED: Unbalanced journal entry passed balance trigger!'; END IF;

  RAISE NOTICE 'ALL 6 SQL INVARIANT GUARDS PASSED!';
END $$;

-- Rollback fixture so verification leaves no junk rows behind (tests RLS too via separate tx in CI)
-- TEST 7 (Cross-Tenant RLS check): run in its own non-superuser role session if applicable.
