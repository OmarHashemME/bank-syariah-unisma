-- ============================================================================
-- 0005_u5_u6_deposits_teller_pools_views.sql
-- Modules U5 & U6: Sharia Deposits (Wadiah USD & GOLD_G 1:1 Bullion Custody),
--                  Account Holds, Standing Instructions (Fineract M05),
--                  Teller Sessions (GiST non-overlap shift guard — Fineract M04),
--                  Mudharabah Pools & Hamilton Distribution (Fineract M07),
--                  System Counters, and Read-Only Financial Reporting Views
-- ============================================================================

-- 43. Deposit Accounts
CREATE TABLE deposit_accounts (
  account_id TEXT PRIMARY KEY,
  account_number TEXT NOT NULL UNIQUE,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  epoch_id TEXT NOT NULL,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  party_id TEXT NOT NULL REFERENCES parties(id) ON DELETE RESTRICT,
  product_code TEXT NOT NULL CHECK (product_code IN ('WAD-USD-01', 'GLD-CUST-01')),
  asset_code TEXT NOT NULL CHECK (asset_code IN ('USD', 'GOLD_G')),
  status TEXT NOT NULL CHECK (status IN ('PENDING', 'ACTIVE', 'DORMANT', 'FROZEN', 'CLOSED')),
  ledger_balance_minor BIGINT NOT NULL DEFAULT 0 CHECK (ledger_balance_minor >= 0),
  active_holds_minor BIGINT NOT NULL DEFAULT 0 CHECK (active_holds_minor >= 0),
  available_balance_minor BIGINT NOT NULL DEFAULT 0 CHECK (available_balance_minor >= 0),
  CONSTRAINT chk_deposit_available_eq CHECK (available_balance_minor = ledger_balance_minor - active_holds_minor),
  opened_business_date DATE NOT NULL,
  last_activity_business_date DATE NOT NULL,
  closed_business_date DATE NULL,
  version INT NOT NULL DEFAULT 1,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 44. Teller Sessions (GUARD 5: Non-Overlapping Open Shifts via GiST)
CREATE TABLE teller_sessions (
  session_id TEXT PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  epoch_id TEXT NOT NULL,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  teller_user_id TEXT NOT NULL,
  asset_code TEXT NOT NULL DEFAULT 'USD' CHECK (asset_code = 'USD'),
  business_date DATE NOT NULL,
  shift_range TSTZRANGE NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('OPEN', 'CLOSED')),
  allocated_minor BIGINT NOT NULL DEFAULT 0 CHECK (allocated_minor >= 0),
  cash_in_minor BIGINT NOT NULL DEFAULT 0 CHECK (cash_in_minor >= 0),
  cash_out_minor BIGINT NOT NULL DEFAULT 0 CHECK (cash_out_minor >= 0),
  settled_minor BIGINT NOT NULL DEFAULT 0 CHECK (settled_minor >= 0),
  expected_cash_minor BIGINT NOT NULL DEFAULT 0,
  declared_cash_minor BIGINT NULL,
  variance_minor BIGINT NULL,
  close_journal_entry_id TEXT NULL REFERENCES journal_entries(entry_id) ON DELETE RESTRICT,
  opened_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  closed_at TIMESTAMPTZ NULL,
  version INT NOT NULL DEFAULT 1,
  CONSTRAINT excl_teller_shift_no_overlap
    EXCLUDE USING gist (teller_user_id WITH =, shift_range WITH &&)
    WHERE (status = 'OPEN')
);

-- 45. Deposit Transactions (Append-Only)
CREATE TABLE deposit_transactions (
  tx_id TEXT PRIMARY KEY,
  account_id TEXT NOT NULL REFERENCES deposit_accounts(account_id) ON DELETE RESTRICT,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  party_id TEXT NOT NULL REFERENCES parties(id) ON DELETE RESTRICT,
  asset_code TEXT NOT NULL CHECK (asset_code IN ('USD', 'GOLD_G')),
  tx_type TEXT NOT NULL CHECK (
    tx_type IN (
      'CASH_DEPOSIT', 'CASH_WITHDRAWAL', 'VAULT_BULLION_DEPOSIT',
      'VAULT_BULLION_WITHDRAWAL', 'INTERNAL_DEBIT', 'INTERNAL_CREDIT', 'CUSTODY_FEE'
    )
  ),
  direction TEXT NOT NULL CHECK (direction IN ('CREDIT', 'DEBIT')),
  amount_minor BIGINT NOT NULL CHECK (amount_minor > 0),
  running_ledger_minor BIGINT NOT NULL,
  running_available_minor BIGINT NOT NULL,
  business_date DATE NOT NULL,
  teller_session_id TEXT NULL REFERENCES teller_sessions(session_id) ON DELETE RESTRICT,
  journal_entry_id TEXT NOT NULL REFERENCES journal_entries(entry_id) ON DELETE RESTRICT,
  reference_id TEXT NULL,
  note TEXT NULL,
  reversed BOOLEAN NOT NULL DEFAULT false,
  created_by_user_id TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TRIGGER trg_immutable_deposit_tx
BEFORE UPDATE OR DELETE ON deposit_transactions
FOR EACH ROW EXECUTE FUNCTION fn_forbid_mutation();

-- 46. Account Holds (Escrow / Rahn Lock)
CREATE TABLE account_holds (
  hold_id TEXT PRIMARY KEY,
  account_id TEXT NOT NULL REFERENCES deposit_accounts(account_id) ON DELETE RESTRICT,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  asset_code TEXT NOT NULL CHECK (asset_code IN ('USD', 'GOLD_G')),
  original_amount_minor BIGINT NOT NULL CHECK (original_amount_minor > 0),
  released_amount_minor BIGINT NOT NULL DEFAULT 0 CHECK (released_amount_minor >= 0),
  captured_amount_minor BIGINT NOT NULL DEFAULT 0 CHECK (captured_amount_minor >= 0),
  remaining_amount_minor BIGINT NOT NULL CHECK (remaining_amount_minor >= 0),
  status TEXT NOT NULL CHECK (status IN ('ACTIVE', 'PARTIALLY_RELEASED', 'RELEASED', 'CAPTURED')),
  reason TEXT NOT NULL,
  place_journal_entry_id TEXT NOT NULL REFERENCES journal_entries(entry_id) ON DELETE RESTRICT,
  placed_business_date DATE NOT NULL,
  version INT NOT NULL DEFAULT 1,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 47. Standing Instructions (Fineract M05 — auto-debit Murabaha installments)
CREATE TABLE standing_instructions (
  instruction_id TEXT PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  source_account_id TEXT NOT NULL REFERENCES deposit_accounts(account_id) ON DELETE RESTRICT,
  target_contract_type TEXT NOT NULL CHECK (target_contract_type IN ('MURABAHA', 'POOL')),
  target_contract_id TEXT NOT NULL,
  active BOOLEAN NOT NULL DEFAULT true,
  next_run_date DATE NOT NULL,
  created_by_user_id TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 48. Teller Cash Events
CREATE TABLE teller_cash_events (
  event_id TEXT PRIMARY KEY,
  session_id TEXT NULL REFERENCES teller_sessions(session_id) ON DELETE RESTRICT,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  event_type TEXT NOT NULL CHECK (
    event_type IN ('FUND_VAULT', 'ALLOCATE_TO_TELLER', 'CASH_IN', 'CASH_OUT', 'SHIFT_CLOSE_SETTLEMENT')
  ),
  asset_code TEXT NOT NULL CHECK (asset_code IN ('USD', 'GOLD_G')),
  amount_minor BIGINT NOT NULL CHECK (amount_minor > 0),
  journal_entry_id TEXT NOT NULL REFERENCES journal_entries(entry_id) ON DELETE RESTRICT,
  business_date DATE NOT NULL,
  created_by_user_id TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 49. Mudharabah Investment Pools & Member Shares
CREATE TABLE pool_positions (
  pos_id TEXT PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  epoch_id TEXT NOT NULL,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  party_id TEXT NOT NULL REFERENCES parties(id) ON DELETE RESTRICT,
  linked_deposit_account_id TEXT NOT NULL REFERENCES deposit_accounts(account_id) ON DELETE RESTRICT,
  product_code TEXT NOT NULL CHECK (product_code IN ('DST-POOL-A', 'EQ-SHARES-01')),
  pool_type TEXT NOT NULL CHECK (pool_type IN ('DST_MUDHARABAH', 'MEMBER_SHARES')),
  asset_code TEXT NOT NULL DEFAULT 'USD' CHECK (asset_code = 'USD'),
  status TEXT NOT NULL CHECK (status IN ('ACTIVE', 'CLOSED')),
  principal_minor BIGINT NOT NULL DEFAULT 0 CHECK (principal_minor >= 0),
  lock_in_days INT NOT NULL DEFAULT 0 CHECK (lock_in_days >= 0),
  minimum_active_days INT NOT NULL DEFAULT 0 CHECK (minimum_active_days >= 0),
  total_distributed_minor BIGINT NOT NULL DEFAULT 0 CHECK (total_distributed_minor >= 0),
  opened_business_date DATE NOT NULL,
  closed_business_date DATE NULL,
  version INT NOT NULL DEFAULT 1,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 50. Hamilton Largest-Remainder Profit Distribution Runs
CREATE TABLE distribution_runs (
  run_id TEXT PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  epoch_id TEXT NOT NULL,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  product_code TEXT NOT NULL CHECK (product_code IN ('DST-POOL-A', 'EQ-SHARES-01')),
  pool_type TEXT NOT NULL CHECK (pool_type IN ('DST_MUDHARABAH', 'MEMBER_SHARES')),
  period_start_date DATE NOT NULL,
  period_end_date DATE NOT NULL CHECK (period_end_date >= period_start_date),
  gross_pool_profit_minor BIGINT NOT NULL CHECK (gross_pool_profit_minor >= 0),
  investor_nisbah_bps INT NOT NULL CHECK (investor_nisbah_bps BETWEEN 0 AND 10000),
  total_declared_minor BIGINT NOT NULL CHECK (total_declared_minor >= 0),
  rounding_step_minor BIGINT NOT NULL DEFAULT 1 CHECK (rounding_step_minor > 0),
  total_weight_unit_days NUMERIC(38, 0) NOT NULL CHECK (total_weight_unit_days >= 0),
  paid_minor BIGINT NOT NULL DEFAULT 0 CHECK (paid_minor >= 0),
  remaining_minor BIGINT NOT NULL DEFAULT 0 CHECK (remaining_minor >= 0),
  status TEXT NOT NULL CHECK (status IN ('DECLARED', 'SETTLING', 'SETTLED')),
  declaration_journal_entry_id TEXT NOT NULL REFERENCES journal_entries(entry_id) ON DELETE RESTRICT,
  declared_by_actor_id TEXT NOT NULL,
  declared_business_date DATE NOT NULL,
  settled_business_date DATE NULL,
  version INT NOT NULL DEFAULT 1,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 51. Distribution Items
CREATE TABLE distribution_items (
  item_id TEXT PRIMARY KEY,
  run_id TEXT NOT NULL REFERENCES distribution_runs(run_id) ON DELETE RESTRICT,
  pos_id TEXT NOT NULL REFERENCES pool_positions(pos_id) ON DELETE RESTRICT,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  party_id TEXT NOT NULL REFERENCES parties(id) ON DELETE RESTRICT,
  linked_deposit_account_id TEXT NOT NULL REFERENCES deposit_accounts(account_id) ON DELETE RESTRICT,
  weight_unit_days NUMERIC(38, 0) NOT NULL CHECK (weight_unit_days >= 0),
  payout_minor BIGINT NOT NULL CHECK (payout_minor >= 0),
  status TEXT NOT NULL CHECK (status IN ('INITIATED', 'POSTED', 'FAILED')),
  settlement_journal_entry_id TEXT NULL REFERENCES journal_entries(entry_id) ON DELETE RESTRICT,
  error_code TEXT NULL,
  attempts INT NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 52. Module U6: Gapless Sequence Counters
CREATE TABLE system_counters (
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  epoch_id TEXT NOT NULL,
  counter_key TEXT NOT NULL,
  last_value BIGINT NOT NULL DEFAULT 0 CHECK (last_value >= 0),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (tenant_id, epoch_id, counter_key)
);

-- ============================================================================
-- READ-ONLY FINANCIAL REPORTING VIEWS (MIS ART Compliance)
-- ============================================================================
CREATE OR REPLACE VIEW v_trial_balance AS
SELECT
  l.tenant_id,
  l.epoch_id,
  l.office_id,
  l.gl_code,
  a.name AS gl_name,
  a.classification,
  a.normal_side,
  l.asset_code,
  SUM(CASE WHEN l.side = 'DEBIT'  THEN l.amount_minor ELSE 0 END) AS debit_total_minor,
  SUM(CASE WHEN l.side = 'CREDIT' THEN l.amount_minor ELSE 0 END) AS credit_total_minor,
  CASE
    WHEN a.normal_side = 'DEBIT' THEN
      SUM(CASE WHEN l.side = 'DEBIT'  THEN l.amount_minor ELSE 0 END)
      - SUM(CASE WHEN l.side = 'CREDIT' THEN l.amount_minor ELSE 0 END)
    ELSE
      SUM(CASE WHEN l.side = 'CREDIT' THEN l.amount_minor ELSE 0 END)
      - SUM(CASE WHEN l.side = 'DEBIT'  THEN l.amount_minor ELSE 0 END)
  END AS net_balance_minor
FROM journal_entry_lines l
JOIN gl_accounts a
  ON a.tenant_id = l.tenant_id
 AND a.epoch_id  = l.epoch_id
 AND a.gl_code   = l.gl_code
GROUP BY l.tenant_id, l.epoch_id, l.office_id, l.gl_code, a.name, a.classification, a.normal_side, l.asset_code;

CREATE OR REPLACE VIEW v_balance_sheet AS
SELECT *
FROM v_trial_balance
WHERE classification IN ('ASSET', 'LIABILITY', 'EQUITY_AND_TEMP_SYIRKAH');

CREATE OR REPLACE VIEW v_income_statement AS
SELECT *
FROM v_trial_balance
WHERE classification IN ('INCOME', 'EXPENSE');
