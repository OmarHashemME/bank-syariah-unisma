-- ============================================================================
-- 0002_u2_gl_ledger_append_only_triggers.sql
-- Module U2: Double-Entry General Ledger, Self-Referencing COA (parent_gl_code),
--            Product-to-GL Mapping, Odoo 20 Review Gate, Bi-Temporal Journal
--            Entries, Deferred Balance Trigger & Append-Only Immutability
-- ============================================================================

-- 11. Hierarchical Chart of Accounts (70 canonical rows: 17 HEADER + 53 DETAIL)
--     Direct parent_gl_code self-FK (Odoo 20 pattern — no separate account.group table)
CREATE TABLE gl_accounts (
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  epoch_id TEXT NOT NULL,
  gl_code TEXT NOT NULL,
  name TEXT NOT NULL,
  parent_gl_code TEXT NULL,
  classification TEXT NOT NULL CHECK (
    classification IN ('ASSET', 'LIABILITY', 'EQUITY_AND_TEMP_SYIRKAH', 'INCOME', 'EXPENSE', 'OFF_BALANCE_MEMO')
  ),
  usage TEXT NOT NULL CHECK (usage IN ('HEADER', 'DETAIL')),
  normal_side TEXT NOT NULL CHECK (normal_side IN ('DEBIT', 'CREDIT')),
  manual_entries_allowed BOOLEAN NOT NULL DEFAULT false,
  disabled BOOLEAN NOT NULL DEFAULT false,
  allowed_assets TEXT[] NOT NULL DEFAULT ARRAY['USD']::TEXT[],
  tag_code TEXT NULL,
  description TEXT NULL,
  version INT NOT NULL DEFAULT 1,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (tenant_id, epoch_id, gl_code),
  FOREIGN KEY (tenant_id, epoch_id) REFERENCES epochs(tenant_id, epoch_id) ON DELETE RESTRICT,
  FOREIGN KEY (tenant_id, epoch_id, parent_gl_code) REFERENCES gl_accounts(tenant_id, epoch_id, gl_code) ON DELETE RESTRICT
);

-- 12. GL Closures per Office (Fineract acc_gl_closure)
CREATE TABLE gl_closures (
  id TEXT PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  epoch_id TEXT NOT NULL,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  closing_date DATE NOT NULL,
  comments TEXT NULL,
  active BOOLEAN NOT NULL DEFAULT true,
  created_by_actor_id TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  reopened_by_actor_id TEXT NULL,
  reopened_at TIMESTAMPTZ NULL,
  version INT NOT NULL DEFAULT 1,
  UNIQUE (tenant_id, epoch_id, office_id, closing_date),
  FOREIGN KEY (tenant_id, epoch_id) REFERENCES epochs(tenant_id, epoch_id) ON DELETE RESTRICT
);

-- 13. Product-to-GL Mappings (8 canonical Islamic banking products)
CREATE TABLE product_gl_mappings (
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  epoch_id TEXT NOT NULL,
  product_code TEXT NOT NULL,
  display_name TEXT NOT NULL,
  domain_type TEXT NOT NULL CHECK (
    domain_type IN (
      'DEPOSIT_WADIAH', 'CUSTODY_METAL', 'PROCUREMENT', 'TELLER_VAULT',
      'MURABAHA', 'SALAM', 'INVESTMENT_POOL_SYIRKAH', 'MEMBER_SHARES'
    )
  ),
  primary_asset TEXT NOT NULL CHECK (primary_asset IN ('USD', 'GOLD_G', 'SPEC_UNIT')),
  supported_assets TEXT[] NOT NULL DEFAULT ARRAY['USD']::TEXT[],
  accounting_regime TEXT NOT NULL CHECK (accounting_regime IN ('CASH_BASED', 'ACCRUAL_PERIODIC', 'ACCRUAL_UPFRONT')),
  status TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('DRAFT', 'ACTIVE', 'DEPRECATED', 'ARCHIVED')),
  role_bindings JSONB NOT NULL DEFAULT '{}'::jsonb,
  payment_type_overrides JSONB NOT NULL DEFAULT '{}'::jsonb,
  charge_overrides JSONB NOT NULL DEFAULT '{}'::jsonb,
  updated_by_user_id TEXT NOT NULL,
  version INT NOT NULL DEFAULT 1,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (tenant_id, epoch_id, product_code),
  FOREIGN KEY (tenant_id, epoch_id) REFERENCES epochs(tenant_id, epoch_id) ON DELETE RESTRICT
);

-- 14. Append-Only Product GL Mapping Revisions
CREATE TABLE product_gl_mapping_revisions (
  revision_id TEXT PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  epoch_id TEXT NOT NULL,
  product_code TEXT NOT NULL,
  version INT NOT NULL,
  snapshot_json JSONB NOT NULL,
  updated_by_user_id TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  FOREIGN KEY (tenant_id, epoch_id, product_code)
    REFERENCES product_gl_mappings(tenant_id, epoch_id, product_code) ON DELETE RESTRICT
);

-- 15. Accounting Rules (Manual/Template Rules)
CREATE TABLE accounting_rules (
  rule_id TEXT PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  epoch_id TEXT NOT NULL,
  rule_code TEXT NOT NULL,
  name TEXT NOT NULL,
  debit_gl_code TEXT NOT NULL,
  credit_gl_code TEXT NOT NULL,
  active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, epoch_id, rule_code),
  FOREIGN KEY (tenant_id, epoch_id, debit_gl_code)
    REFERENCES gl_accounts(tenant_id, epoch_id, gl_code) ON DELETE RESTRICT,
  FOREIGN KEY (tenant_id, epoch_id, credit_gl_code)
    REFERENCES gl_accounts(tenant_id, epoch_id, gl_code) ON DELETE RESTRICT
);

-- 16. Bi-Temporal Journal Entry Header + Odoo 20 5-State Review Gate
CREATE TABLE journal_entries (
  entry_id TEXT PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  epoch_id TEXT NOT NULL,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  effective_date DATE NOT NULL,                       -- Business / accounting effect date
  recorded_at TIMESTAMPTZ NOT NULL DEFAULT now(),     -- Immutable ledger record time (Bi-Temporal)
  source_module TEXT NOT NULL,
  source_ref_id TEXT NOT NULL,
  memo TEXT NULL,
  status TEXT NOT NULL DEFAULT 'POSTED' CHECK (status IN ('POSTED', 'REVERSED')),
  reversal_of_entry_id TEXT NULL REFERENCES journal_entries(entry_id) ON DELETE RESTRICT,
  review_state TEXT NOT NULL DEFAULT 'NO_REVIEW' CHECK (
    review_state IN ('NO_REVIEW', 'TO_REVIEW', 'REVIEWED', 'SUPERVISED', 'ANOMALY')
  ),
  created_by_actor_id TEXT NOT NULL,
  FOREIGN KEY (tenant_id, epoch_id) REFERENCES epochs(tenant_id, epoch_id) ON DELETE RESTRICT
);

CREATE INDEX idx_journal_entries_tenant_date ON journal_entries(tenant_id, epoch_id, effective_date);
CREATE INDEX idx_journal_entries_source ON journal_entries(source_module, source_ref_id);

-- 17. Immutable Double-Entry Journal Lines (Zero Float Law: BIGINT minor units > 0)
CREATE TABLE journal_entry_lines (
  line_id BIGSERIAL PRIMARY KEY,
  entry_id TEXT NOT NULL REFERENCES journal_entries(entry_id) ON DELETE RESTRICT,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  epoch_id TEXT NOT NULL,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  line_no SMALLINT NOT NULL CHECK (line_no >= 1),
  gl_code TEXT NOT NULL,
  asset_code TEXT NOT NULL CHECK (asset_code IN ('USD', 'GOLD_G', 'SPEC_UNIT')),
  side TEXT NOT NULL CHECK (side IN ('DEBIT', 'CREDIT')),
  amount_minor BIGINT NOT NULL CHECK (amount_minor > 0),
  memo TEXT NULL,
  UNIQUE (entry_id, line_no),
  FOREIGN KEY (tenant_id, epoch_id, gl_code)
    REFERENCES gl_accounts(tenant_id, epoch_id, gl_code) ON DELETE RESTRICT
);

CREATE INDEX idx_journal_lines_gl_lookup ON journal_entry_lines(tenant_id, epoch_id, office_id, gl_code, asset_code);

-- 18. Journal Idempotency Table (strictly deduplicated per scope key)
CREATE TABLE journal_idempotency (
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  epoch_id TEXT NOT NULL,
  scope_key TEXT NOT NULL,
  request_sha256 CHAR(64) NOT NULL,
  entry_id TEXT NOT NULL REFERENCES journal_entries(entry_id) ON DELETE RESTRICT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (tenant_id, epoch_id, scope_key)
);

-- 19. Materialized/Locked GL Balance Projection (reconciled against journal_entry_lines)
CREATE TABLE gl_balances (
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  epoch_id TEXT NOT NULL,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  gl_code TEXT NOT NULL,
  asset_code TEXT NOT NULL CHECK (asset_code IN ('USD', 'GOLD_G', 'SPEC_UNIT')),
  debit_total_minor BIGINT NOT NULL DEFAULT 0 CHECK (debit_total_minor >= 0),
  credit_total_minor BIGINT NOT NULL DEFAULT 0 CHECK (credit_total_minor >= 0),
  net_balance_minor BIGINT NOT NULL DEFAULT 0,
  last_entry_id TEXT NULL REFERENCES journal_entries(entry_id) ON DELETE RESTRICT,
  last_effective_date DATE NULL,
  version INT NOT NULL DEFAULT 1,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (tenant_id, epoch_id, office_id, gl_code, asset_code),
  FOREIGN KEY (tenant_id, epoch_id, gl_code)
    REFERENCES gl_accounts(tenant_id, epoch_id, gl_code) ON DELETE RESTRICT
);

-- ============================================================================
-- GUARD 1: Deferred Double-Entry Balance Check per (entry_id, asset_code)
-- ============================================================================
CREATE OR REPLACE FUNCTION fn_assert_journal_balanced()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE
  v_entry_id TEXT := COALESCE(NEW.entry_id, OLD.entry_id);
  v_bad RECORD;
BEGIN
  SELECT asset_code,
         COALESCE(SUM(CASE WHEN side = 'DEBIT'  THEN amount_minor ELSE 0 END), 0) AS dr,
         COALESCE(SUM(CASE WHEN side = 'CREDIT' THEN amount_minor ELSE 0 END), 0) AS cr
  INTO v_bad
  FROM journal_entry_lines
  WHERE entry_id = v_entry_id
  GROUP BY asset_code
  HAVING COALESCE(SUM(CASE WHEN side = 'DEBIT'  THEN amount_minor ELSE 0 END), 0)
      <> COALESCE(SUM(CASE WHEN side = 'CREDIT' THEN amount_minor ELSE 0 END), 0)
  LIMIT 1;

  IF FOUND THEN
    RAISE EXCEPTION 'UNBALANCED_JOURNAL_ENTRY: entry=% asset=% dr=% cr=%',
      v_entry_id, v_bad.asset_code, v_bad.dr, v_bad.cr;
  END IF;
  RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_journal_balanced
AFTER INSERT OR UPDATE OR DELETE ON journal_entry_lines
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION fn_assert_journal_balanced();

-- ============================================================================
-- GUARD 2: Strict Append-Only Immutability Function & Triggers
-- ============================================================================
CREATE OR REPLACE FUNCTION fn_forbid_mutation()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  RAISE EXCEPTION 'IMMUTABLE_LEDGER_VIOLATION: % on % is strictly forbidden; post a reversal entry instead.',
    TG_OP, TG_TABLE_NAME;
END;
$$;

CREATE TRIGGER trg_immutable_journal_lines
BEFORE UPDATE OR DELETE ON journal_entry_lines
FOR EACH ROW EXECUTE FUNCTION fn_forbid_mutation();

CREATE TRIGGER trg_immutable_mapping_revisions
BEFORE UPDATE OR DELETE ON product_gl_mapping_revisions
FOR EACH ROW EXECUTE FUNCTION fn_forbid_mutation();

-- ============================================================================
-- GUARD 6: FORCE ROW LEVEL SECURITY on General Ledger
-- ============================================================================
ALTER TABLE journal_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE journal_entries FORCE ROW LEVEL SECURITY;
CREATE POLICY p_journal_entries_isolation ON journal_entries
  USING (
    tenant_id = current_setting('app.tenant_id', true)
    AND (
      current_setting('app.scope_mode', true) = 'INSTITUTION_WIDE'
      OR office_id = ANY(string_to_array(COALESCE(current_setting('app.allowed_office_ids', true), ''), ','))
    )
  );

ALTER TABLE journal_entry_lines ENABLE ROW LEVEL SECURITY;
ALTER TABLE journal_entry_lines FORCE ROW LEVEL SECURITY;
CREATE POLICY p_journal_lines_isolation ON journal_entry_lines
  USING (
    tenant_id = current_setting('app.tenant_id', true)
    AND (
      current_setting('app.scope_mode', true) = 'INSTITUTION_WIDE'
      OR office_id = ANY(string_to_array(COALESCE(current_setting('app.allowed_office_ids', true), ''), ','))
    )
  );
