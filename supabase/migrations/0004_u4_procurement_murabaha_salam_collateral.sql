-- ============================================================================
-- 0004_u4_procurement_murabaha_salam_collateral.sql
-- Module U4: Islamic Procurement, Move-Centric Inventory (Odoo 20 Ministock),
--            Murabaha (PSAK 402 ownership-before-sale FK guard), Salam (PSAK 403),
--            Non-Riba Payment Waterfall (Fineract M06), Collaterals/Guarantors
--            (Fineract M08 Rahn/Kafalah), and OJK Kol 1-5 Collectibility
-- ============================================================================

-- 28. Purchase Orders
CREATE TABLE purchase_orders (
  po_id TEXT PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  epoch_id TEXT NOT NULL,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  product_code TEXT NOT NULL DEFAULT 'PROC-STD',
  supplier_party_id TEXT NOT NULL REFERENCES parties(id) ON DELETE RESTRICT,
  sku TEXT NOT NULL,
  batch_id TEXT NOT NULL,
  item_name TEXT NOT NULL,
  warehouse_id TEXT NOT NULL,
  ordered_qty_minor BIGINT NOT NULL CHECK (ordered_qty_minor > 0),
  received_qty_minor BIGINT NOT NULL DEFAULT 0 CHECK (received_qty_minor >= 0),
  rejected_qty_minor BIGINT NOT NULL DEFAULT 0 CHECK (rejected_qty_minor >= 0),
  unit_cost_minor BIGINT NOT NULL CHECK (unit_cost_minor > 0),
  ordered_total_cost_minor BIGINT NOT NULL CHECK (ordered_total_cost_minor > 0),
  received_total_cost_minor BIGINT NOT NULL DEFAULT 0 CHECK (received_total_cost_minor >= 0),
  settled_amount_minor BIGINT NOT NULL DEFAULT 0 CHECK (settled_amount_minor >= 0),
  status TEXT NOT NULL CHECK (
    status IN ('DRAFT', 'PENDING_APPROVAL', 'APPROVED', 'PARTIALLY_RECEIVED', 'RECEIVED', 'SETTLED', 'REJECTED', 'CANCELLED')
  ),
  created_by_user_id TEXT NOT NULL,
  approved_by_user_id TEXT NULL,
  approved_at TIMESTAMPTZ NULL,
  cancel_or_reject_reason TEXT NULL,
  version INT NOT NULL DEFAULT 1,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 29. Bank-Owned Inventory Lots (Sharia Qabd / Ownership Guard Table)
CREATE TABLE inventory_lots (
  lot_id TEXT PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  epoch_id TEXT NOT NULL,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  warehouse_id TEXT NOT NULL,
  sku TEXT NOT NULL,
  batch_id TEXT NOT NULL,
  item_name TEXT NOT NULL,
  source_type TEXT NOT NULL CHECK (source_type IN ('PROCUREMENT', 'SALAM_DELIVERY')),
  source_gl_role TEXT NOT NULL CHECK (source_gl_role IN ('INVENTORY_ASSET', 'SALAM_INVENTORY')),
  initial_qty_minor BIGINT NOT NULL CHECK (initial_qty_minor > 0),
  -- GUARD 3A: Negative stock physically impossible in PostgreSQL
  remaining_qty_minor BIGINT NOT NULL CHECK (remaining_qty_minor >= 0),
  unit_cost_minor BIGINT NOT NULL CHECK (unit_cost_minor > 0),
  total_carrying_value_minor BIGINT NOT NULL CHECK (total_carrying_value_minor >= 0),
  status TEXT NOT NULL DEFAULT 'AVAILABLE' CHECK (status IN ('AVAILABLE', 'DEPLETED', 'QUARANTINED')),
  version INT NOT NULL DEFAULT 1,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 30. Goods Receipt Notes (GRN)
CREATE TABLE goods_receipt_notes (
  grn_id TEXT PRIMARY KEY,
  po_id TEXT NOT NULL REFERENCES purchase_orders(po_id) ON DELETE RESTRICT,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  warehouse_id TEXT NOT NULL,
  lot_id TEXT NOT NULL REFERENCES inventory_lots(lot_id) ON DELETE RESTRICT,
  sku TEXT NOT NULL,
  batch_id TEXT NOT NULL,
  accepted_qty_minor BIGINT NOT NULL CHECK (accepted_qty_minor >= 0),
  rejected_qty_minor BIGINT NOT NULL DEFAULT 0 CHECK (rejected_qty_minor >= 0),
  rejection_reason TEXT NULL,
  receipt_cost_minor BIGINT NOT NULL CHECK (receipt_cost_minor >= 0),
  journal_id TEXT NULL REFERENCES journal_entries(entry_id) ON DELETE RESTRICT,
  reversed BOOLEAN NOT NULL DEFAULT false,
  reversal_journal_id TEXT NULL REFERENCES journal_entries(entry_id) ON DELETE RESTRICT,
  received_by_user_id TEXT NOT NULL,
  received_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 31. Supplier Settlements
CREATE TABLE supplier_settlements (
  settlement_id TEXT PRIMARY KEY,
  po_id TEXT NOT NULL REFERENCES purchase_orders(po_id) ON DELETE RESTRICT,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  supplier_party_id TEXT NOT NULL REFERENCES parties(id) ON DELETE RESTRICT,
  payment_type TEXT NOT NULL CHECK (payment_type IN ('CASH_VAULT', 'WIRE')),
  amount_minor BIGINT NOT NULL CHECK (amount_minor > 0),
  journal_id TEXT NOT NULL REFERENCES journal_entries(entry_id) ON DELETE RESTRICT,
  reversed BOOLEAN NOT NULL DEFAULT false,
  reversal_journal_id TEXT NULL REFERENCES journal_entries(entry_id) ON DELETE RESTRICT,
  settled_by_user_id TEXT NOT NULL,
  settled_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 32. Move-Centric Inventory Valuation (Odoo 20 stock.move / Ministock)
CREATE TABLE inventory_moves (
  move_id BIGSERIAL PRIMARY KEY,
  lot_id TEXT NOT NULL REFERENCES inventory_lots(lot_id) ON DELETE RESTRICT,
  direction TEXT NOT NULL CHECK (direction IN ('IN', 'OUT', 'SCRAP')),
  qty_minor BIGINT NOT NULL CHECK (qty_minor > 0),
  value_minor BIGINT NOT NULL CHECK (value_minor >= 0),
  remaining_qty_after_minor BIGINT NOT NULL CHECK (remaining_qty_after_minor >= 0),
  source_module TEXT NOT NULL,
  source_ref_id TEXT NOT NULL,
  journal_entry_id TEXT NULL REFERENCES journal_entries(entry_id) ON DELETE RESTRICT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 33. Non-Riba Payment Allocation Waterfall Rules (Fineract M06 adapted for Sharia)
CREATE TABLE payment_allocation_rules (
  rule_code TEXT PRIMARY KEY,
  product_code TEXT NOT NULL,
  priority_order TEXT[] NOT NULL DEFAULT ARRAY[
    'TAWIDH_RECOVERY', 'OVERDUE_PRINCIPAL', 'OVERDUE_MARGIN', 'CURRENT_PRINCIPAL', 'CURRENT_MARGIN'
  ]::TEXT[],
  active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 34. Murabaha Contracts (PSAK 402 — Ownership-Before-Sale Enforced by FK!)
CREATE TABLE murabaha_contracts (
  contract_id TEXT PRIMARY KEY,
  contract_number TEXT NOT NULL UNIQUE,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  epoch_id TEXT NOT NULL,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  office_hierarchy TEXT NOT NULL,
  party_id TEXT NOT NULL REFERENCES parties(id) ON DELETE RESTRICT,
  product_code TEXT NOT NULL DEFAULT 'MRB-RETAIL-01',
  asset_code TEXT NOT NULL DEFAULT 'USD' CHECK (asset_code = 'USD'),
  status TEXT NOT NULL CHECK (
    status IN ('ACTIVE', 'CLOSED_PAID', 'CLOSED_EARLY_IBRA', 'WRITTEN_OFF', 'WRITTEN_OFF_RECOVERED')
  ),
  -- GUARD 3B: Hard Sharia Ownership-Before-Sale constraint inside PostgreSQL
  lot_id TEXT NOT NULL REFERENCES inventory_lots(lot_id) ON DELETE RESTRICT,
  sku_id TEXT NOT NULL,
  qty_minor BIGINT NOT NULL CHECK (qty_minor > 0),
  inventory_source_gl_role TEXT NOT NULL CHECK (inventory_source_gl_role IN ('INVENTORY_ASSET', 'SALAM_INVENTORY')),
  cost_price_minor BIGINT NOT NULL CHECK (cost_price_minor > 0),
  margin_minor BIGINT NOT NULL CHECK (margin_minor >= 0),
  total_sale_price_minor BIGINT NOT NULL,
  CONSTRAINT chk_murabaha_sale_price CHECK (total_sale_price_minor = cost_price_minor + margin_minor),
  installment_count INT NOT NULL CHECK (installment_count >= 1),
  origination_business_date DATE NOT NULL,
  first_due_date DATE NOT NULL,
  maturity_date DATE NOT NULL CHECK (maturity_date >= first_due_date),
  paid_principal_minor BIGINT NOT NULL DEFAULT 0 CHECK (paid_principal_minor >= 0),
  paid_margin_minor BIGINT NOT NULL DEFAULT 0 CHECK (paid_margin_minor >= 0),
  outstanding_principal_minor BIGINT NOT NULL CHECK (outstanding_principal_minor >= 0),
  accrued_margin_minor BIGINT NOT NULL DEFAULT 0 CHECK (accrued_margin_minor >= 0),
  unaccrued_margin_minor BIGINT NOT NULL CHECK (unaccrued_margin_minor >= 0),
  ibra_rebate_minor BIGINT NOT NULL DEFAULT 0 CHECK (ibra_rebate_minor >= 0),
  outstanding_deferred_margin_minor BIGINT NOT NULL CHECK (outstanding_deferred_margin_minor >= 0),
  outstanding_tawidh_minor BIGINT NOT NULL DEFAULT 0 CHECK (outstanding_tawidh_minor >= 0),
  overpayment_suspense_minor BIGINT NOT NULL DEFAULT 0 CHECK (overpayment_suspense_minor >= 0),
  days_past_due INT NOT NULL DEFAULT 0 CHECK (days_past_due >= 0),
  par_bucket TEXT NOT NULL DEFAULT 'CURRENT' CHECK (par_bucket IN ('CURRENT', 'PAR_1_30', 'PAR_31_60', 'PAR_61_90', 'PAR_90_PLUS')),
  current_allowance_minor BIGINT NOT NULL DEFAULT 0 CHECK (current_allowance_minor >= 0),
  written_off_principal_minor BIGINT NOT NULL DEFAULT 0 CHECK (written_off_principal_minor >= 0),
  written_off_margin_minor BIGINT NOT NULL DEFAULT 0 CHECK (written_off_margin_minor >= 0),
  recovered_principal_minor BIGINT NOT NULL DEFAULT 0 CHECK (recovered_principal_minor >= 0),
  reschedule_count INT NOT NULL DEFAULT 0 CHECK (reschedule_count >= 0),
  allocation_waterfall TEXT[] NOT NULL DEFAULT ARRAY[
    'TAWIDH_RECOVERY', 'OVERDUE_PRINCIPAL', 'OVERDUE_MARGIN', 'CURRENT_PRINCIPAL', 'CURRENT_MARGIN'
  ]::TEXT[],
  origination_journal_entry_id TEXT NOT NULL REFERENCES journal_entries(entry_id) ON DELETE RESTRICT,
  closed_business_date DATE NULL,
  created_by_user_id TEXT NOT NULL,
  version INT NOT NULL DEFAULT 1,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 35. Murabaha Installment Schedules
CREATE TABLE murabaha_installments (
  installment_id TEXT PRIMARY KEY,
  contract_id TEXT NOT NULL REFERENCES murabaha_contracts(contract_id) ON DELETE RESTRICT,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  seq INT NOT NULL CHECK (seq >= 1),
  schedule_version INT NOT NULL DEFAULT 1,
  due_date DATE NOT NULL,
  principal_due_minor BIGINT NOT NULL CHECK (principal_due_minor >= 0),
  margin_due_minor BIGINT NOT NULL CHECK (margin_due_minor >= 0),
  total_due_minor BIGINT NOT NULL,
  CHECK (total_due_minor = principal_due_minor + margin_due_minor),
  paid_principal_minor BIGINT NOT NULL DEFAULT 0 CHECK (paid_principal_minor >= 0),
  paid_margin_minor BIGINT NOT NULL DEFAULT 0 CHECK (paid_margin_minor >= 0),
  waived_ibra_margin_minor BIGINT NOT NULL DEFAULT 0 CHECK (waived_ibra_margin_minor >= 0),
  written_off_principal_minor BIGINT NOT NULL DEFAULT 0 CHECK (written_off_principal_minor >= 0),
  written_off_margin_minor BIGINT NOT NULL DEFAULT 0 CHECK (written_off_margin_minor >= 0),
  accrued_margin_minor BIGINT NOT NULL DEFAULT 0 CHECK (accrued_margin_minor >= 0),
  accrual_journal_entry_id TEXT NULL REFERENCES journal_entries(entry_id) ON DELETE RESTRICT,
  status TEXT NOT NULL CHECK (
    status IN ('SCHEDULED', 'PARTIALLY_PAID', 'OVERDUE', 'PAID', 'WAIVED_IBRA', 'WRITTEN_OFF', 'SUPERSEDED_RESCHEDULE')
  ),
  paid_business_date DATE NULL,
  version INT NOT NULL DEFAULT 1,
  UNIQUE (contract_id, seq)
);

-- 36. Murabaha Transactions
CREATE TABLE murabaha_transactions (
  tx_id TEXT PRIMARY KEY,
  contract_id TEXT NOT NULL REFERENCES murabaha_contracts(contract_id) ON DELETE RESTRICT,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  tx_type TEXT NOT NULL CHECK (
    tx_type IN (
      'ORIGINATION', 'REPAYMENT', 'EARLY_SETTLEMENT_IBRA', 'ACCRUAL_MARGIN',
      'OVERDUE_TAZIR', 'OVERDUE_TAWIDH', 'PROVISION_DELTA', 'RESCHEDULE',
      'WRITE_OFF', 'WRITEOFF_RECOVERY', 'REVERSAL'
    )
  ),
  amount_minor BIGINT NOT NULL CHECK (amount_minor >= 0),
  business_date DATE NOT NULL,
  journal_entry_id TEXT NOT NULL REFERENCES journal_entries(entry_id) ON DELETE RESTRICT,
  reversed BOOLEAN NOT NULL DEFAULT false,
  created_by_user_id TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 37. Murabaha Overdue Events (Ta'zir Charity vs Ta'widh Actual-Cost Recovery)
CREATE TABLE murabaha_overdue_events (
  event_id TEXT PRIMARY KEY,
  contract_id TEXT NOT NULL REFERENCES murabaha_contracts(contract_id) ON DELETE RESTRICT,
  policy_mode TEXT NOT NULL CHECK (policy_mode IN ('TAZIR_CHARITY', 'TAWIDH_RECOVERY', 'NEUTRAL_COMPARISON')),
  amount_minor BIGINT NOT NULL CHECK (amount_minor >= 0),
  actual_cost_evidence_ref TEXT NULL,
  journal_entry_id TEXT NOT NULL REFERENCES journal_entries(entry_id) ON DELETE RESTRICT,
  business_date DATE NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 38. Salam Contracts (PSAK 403 — Full Upfront Payment, Future Delivery)
CREATE TABLE salam_contracts (
  contract_id TEXT PRIMARY KEY,
  contract_number TEXT NOT NULL UNIQUE,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  epoch_id TEXT NOT NULL,
  salam_role TEXT NOT NULL CHECK (salam_role IN ('BANK_AS_BUYER', 'BANK_AS_SELLER_PARALLEL')),
  product_code TEXT NOT NULL DEFAULT 'SLM-AGRI-01',
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  office_hierarchy TEXT NOT NULL,
  seller_party_id TEXT NOT NULL REFERENCES parties(id) ON DELETE RESTRICT,
  buyer_party_id TEXT NOT NULL REFERENCES parties(id) ON DELETE RESTRICT,
  parallel_source_contract_id TEXT NULL REFERENCES salam_contracts(contract_id) ON DELETE RESTRICT,
  sku TEXT NOT NULL,
  item_name TEXT NOT NULL,
  commodity_grade_spec TEXT NOT NULL,
  warehouse_id TEXT NOT NULL,
  asset_code TEXT NOT NULL DEFAULT 'USD' CHECK (asset_code = 'USD'),
  spec_asset_code TEXT NOT NULL DEFAULT 'SPEC_UNIT' CHECK (spec_asset_code = 'SPEC_UNIT'),
  payment_type TEXT NOT NULL CHECK (payment_type IN ('CASH', 'WIRE', 'DEPOSIT_AUTO')),
  total_advance_minor BIGINT NOT NULL CHECK (total_advance_minor > 0),
  settled_advance_minor BIGINT NOT NULL DEFAULT 0 CHECK (settled_advance_minor >= 0),
  refunded_advance_minor BIGINT NOT NULL DEFAULT 0 CHECK (refunded_advance_minor >= 0),
  outstanding_advance_minor BIGINT NOT NULL CHECK (outstanding_advance_minor >= 0),
  contracted_qty_minor BIGINT NOT NULL CHECK (contracted_qty_minor > 0),
  delivered_qty_minor BIGINT NOT NULL DEFAULT 0 CHECK (delivered_qty_minor >= 0 AND delivered_qty_minor <= contracted_qty_minor),
  cancelled_qty_minor BIGINT NOT NULL DEFAULT 0 CHECK (cancelled_qty_minor >= 0),
  implied_unit_cost_minor BIGINT NOT NULL CHECK (implied_unit_cost_minor > 0),
  origination_date DATE NOT NULL,
  maturity_date DATE NOT NULL,
  original_maturity_date DATE NOT NULL,
  -- GUARD 3C: Delivery maturity must be strictly after contract origination
  CONSTRAINT chk_salam_future_delivery CHECK (maturity_date > origination_date),
  extension_count INT NOT NULL DEFAULT 0,
  status TEXT NOT NULL CHECK (
    status IN ('ACTIVE', 'PARTIALLY_DELIVERED', 'FULFILLED', 'EXTENDED', 'DEFAULTED', 'CANCELLED_REFUNDED', 'WRITTEN_OFF')
  ),
  advance_journal_id TEXT NOT NULL REFERENCES journal_entries(entry_id) ON DELETE RESTRICT,
  written_off_advance_minor BIGINT NOT NULL DEFAULT 0 CHECK (written_off_advance_minor >= 0),
  version INT NOT NULL DEFAULT 1,
  created_by_user_id TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 39. Salam Deliveries
CREATE TABLE salam_deliveries (
  delivery_id TEXT PRIMARY KEY,
  contract_id TEXT NOT NULL REFERENCES salam_contracts(contract_id) ON DELETE RESTRICT,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  seq_no INT NOT NULL CHECK (seq_no >= 1),
  delivery_mode TEXT NOT NULL CHECK (delivery_mode IN ('PARTIAL', 'FINAL')),
  business_date DATE NOT NULL,
  lot_id TEXT NOT NULL REFERENCES inventory_lots(lot_id) ON DELETE RESTRICT,
  delivered_qty_minor BIGINT NOT NULL CHECK (delivered_qty_minor > 0),
  cost_transfer_minor BIGINT NOT NULL CHECK (cost_transfer_minor >= 0),
  quality_inspection_ref TEXT NOT NULL,
  journal_entry_id TEXT NOT NULL REFERENCES journal_entries(entry_id) ON DELETE RESTRICT,
  created_by_user_id TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (contract_id, seq_no)
);

-- 40. Salam Spot Sales
CREATE TABLE salam_spot_sales (
  sale_id TEXT PRIMARY KEY,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  lot_id TEXT NOT NULL REFERENCES inventory_lots(lot_id) ON DELETE RESTRICT,
  buyer_party_id TEXT NOT NULL REFERENCES parties(id) ON DELETE RESTRICT,
  sold_qty_minor BIGINT NOT NULL CHECK (sold_qty_minor > 0),
  carrying_cost_minor BIGINT NOT NULL CHECK (carrying_cost_minor >= 0),
  sale_proceeds_minor BIGINT NOT NULL CHECK (sale_proceeds_minor >= 0),
  gain_or_loss_minor BIGINT NOT NULL,
  payment_type TEXT NOT NULL CHECK (payment_type IN ('CASH', 'WIRE', 'DEPOSIT_AUTO')),
  business_date DATE NOT NULL,
  journal_entry_id TEXT NOT NULL REFERENCES journal_entries(entry_id) ON DELETE RESTRICT,
  created_by_user_id TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 41. Collaterals & Guarantors (Fineract M08 — Rahn & Kafalah)
CREATE TABLE collaterals (
  collateral_id TEXT PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  contract_type TEXT NOT NULL CHECK (contract_type IN ('MURABAHA', 'SALAM')),
  contract_id TEXT NOT NULL,
  owner_party_id TEXT NOT NULL REFERENCES parties(id) ON DELETE RESTRICT,
  binding_type TEXT NOT NULL CHECK (binding_type IN ('HT', 'FIDUSIA', 'GADAI', 'SHM', 'BPKB')),
  description TEXT NOT NULL,
  appraisal_value_minor BIGINT NOT NULL CHECK (appraisal_value_minor > 0),
  ftv_bps INT NOT NULL CHECK (ftv_bps BETWEEN 0 AND 10000),
  adk_verified_by TEXT NULL,
  adk_verified_at TIMESTAMPTZ NULL,
  status TEXT NOT NULL DEFAULT 'PLEDGED' CHECK (status IN ('PENDING', 'PLEDGED', 'RELEASED', 'LIQUIDATED')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE guarantors (
  guarantor_id TEXT PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  contract_type TEXT NOT NULL CHECK (contract_type IN ('MURABAHA', 'SALAM')),
  contract_id TEXT NOT NULL,
  guarantor_party_id TEXT NOT NULL REFERENCES parties(id) ON DELETE RESTRICT,
  guaranteed_amount_minor BIGINT NOT NULL CHECK (guaranteed_amount_minor > 0),
  kafalah_ref TEXT NULL,
  status TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'RELEASED', 'INVOKED')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 42. OJK Collectibility Assessments (Kol 1-5 & CKPN Allowance)
CREATE TABLE ojk_collectibility_assessments (
  id BIGSERIAL PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  contract_type TEXT NOT NULL CHECK (contract_type IN ('MURABAHA', 'SALAM')),
  contract_id TEXT NOT NULL,
  assessment_date DATE NOT NULL,
  dpd INT NOT NULL CHECK (dpd >= 0),
  kol_grade SMALLINT NOT NULL CHECK (kol_grade BETWEEN 1 AND 5),
  ckpn_bps INT NOT NULL CHECK (ckpn_bps BETWEEN 0 AND 10000),
  allowance_minor BIGINT NOT NULL CHECK (allowance_minor >= 0),
  assessed_by TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Seed default non-riba Murabaha payment allocation waterfall
INSERT INTO payment_allocation_rules (rule_code, product_code, priority_order, active) VALUES
  ('MRB_DEFAULT_WATERFALL', 'MRB-RETAIL-01', ARRAY['TAWIDH_RECOVERY', 'OVERDUE_PRINCIPAL', 'OVERDUE_MARGIN', 'CURRENT_PRINCIPAL', 'CURRENT_MARGIN'], true)
ON CONFLICT (rule_code) DO NOTHING;

-- Force RLS on financing contracts
ALTER TABLE murabaha_contracts ENABLE ROW LEVEL SECURITY;
ALTER TABLE murabaha_contracts FORCE ROW LEVEL SECURITY;
CREATE POLICY p_murabaha_isolation ON murabaha_contracts
  USING (
    tenant_id = current_setting('app.tenant_id', true)
    AND (
      current_setting('app.scope_mode', true) = 'INSTITUTION_WIDE'
      OR office_id = ANY(string_to_array(COALESCE(current_setting('app.allowed_office_ids', true), ''), ','))
    )
  );
