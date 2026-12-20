-- ============================================================================
-- BANK SYARIAH SIMULATOR (BSS) — ONE-CLICK UNIFIED SUPABASE / POSTGRESQL 16 SCHEMA
-- Synthesized from: BSS_Odoo19_Malang_Edition + Apache Fineract R01_v2 + Odoo 20 CE
-- Paste this entire file into Supabase Dashboard -> SQL Editor -> Run
-- Generated: 2026-12-20
-- ============================================================================

-- >>> BEGIN 0001_u1_tenancy_ir_access_periods.sql <<<
-- ============================================================================
-- 0001_u1_tenancy_ir_access_periods.sql
-- Module U1: Core Tenancy, Malang Offices, Parties, 14 BUS Roles,
--            Odoo 20 Unified ir_access (OR/AND), and Temporal Periods
-- Synthesized from: BSS_Odoo19_Malang_Edition + Apache Fineract R01_v2 (M02/M08)
--                   + Odoo 20.0 CE (ir.access) + OCA (date_range / role_history)
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS btree_gist;
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- 1. Tenants
CREATE TABLE tenants (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  timezone TEXT NOT NULL DEFAULT 'Asia/Jakarta',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 2. Isolated Demo / Simulation Epochs
CREATE TABLE epochs (
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  epoch_id TEXT NOT NULL,
  epoch_seq INT NOT NULL CHECK (epoch_seq >= 1),
  status TEXT NOT NULL CHECK (status IN ('ACTIVE', 'ARCHIVED')),
  seed_version TEXT NOT NULL DEFAULT 'v3.0.0',
  created_by_actor_id TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  archived_at TIMESTAMPTZ NULL,
  PRIMARY KEY (tenant_id, epoch_id),
  UNIQUE (tenant_id, epoch_seq)
);

-- 3. Offices (6 Authentic Malang BUS Branch Nodes + Hierarchy)
CREATE TABLE offices (
  id TEXT PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  code TEXT NOT NULL,
  name TEXT NOT NULL,
  parent_office_id TEXT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  hierarchy TEXT NOT NULL,
  depth SMALLINT NOT NULL CHECK (depth BETWEEN 0 AND 2),
  bwmp_tier TEXT NOT NULL,
  opening_date DATE NOT NULL DEFAULT CURRENT_DATE,
  single_obligor_limit_minor BIGINT NOT NULL CHECK (single_obligor_limit_minor >= 0),
  status TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'CLOSED')),
  version INT NOT NULL DEFAULT 1,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, code)
);

-- 4. Parties (Customers, Suppliers, Investors, Staff)
CREATE TABLE parties (
  id TEXT PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  epoch_id TEXT NOT NULL,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  office_hierarchy TEXT NOT NULL,
  party_type TEXT NOT NULL CHECK (party_type IN ('CUSTOMER', 'SUPPLIER', 'INVESTOR', 'STAFF')),
  legal_name TEXT NOT NULL,
  tax_or_id_ref TEXT NOT NULL,
  solvency_status TEXT NOT NULL DEFAULT 'SOLVENT' CHECK (solvency_status IN ('SOLVENT', 'INSOLVENT_DISTRESSED')),
  kyc_status TEXT NOT NULL DEFAULT 'PENDING' CHECK (kyc_status IN ('PENDING', 'ACTIVE', 'ON_HOLD', 'CLOSED', 'BLACKLISTED')),
  single_obligor_override_limit_minor BIGINT NULL CHECK (single_obligor_override_limit_minor IS NULL OR single_obligor_override_limit_minor >= 0),
  supplier_profile JSONB NULL,
  additional_identifiers JSONB NOT NULL DEFAULT '{}'::jsonb, -- Odoo 20 pattern
  created_by_user_id TEXT NOT NULL,
  version INT NOT NULL DEFAULT 1,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  FOREIGN KEY (tenant_id, epoch_id) REFERENCES epochs(tenant_id, epoch_id) ON DELETE RESTRICT
);

CREATE INDEX idx_parties_tenant_office ON parties(tenant_id, epoch_id, office_id);
CREATE INDEX idx_parties_type_kyc ON parties(tenant_id, epoch_id, party_type, kyc_status);

-- 5. Append-Only Party Status Audit History (normalized out of array)
CREATE TABLE party_status_history (
  id BIGSERIAL PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  party_id TEXT NOT NULL REFERENCES parties(id) ON DELETE RESTRICT,
  from_status TEXT NULL,
  to_status TEXT NOT NULL,
  reason TEXT NOT NULL,
  changed_by_user_id TEXT NOT NULL,
  changed_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 6. Users (Path 2 Server Authentication)
CREATE TABLE users (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  email TEXT NOT NULL UNIQUE,
  display_name TEXT NOT NULL,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 7. Roles (14 Authentic Indonesian Islamic Bank BUS Roles)
CREATE TABLE roles (
  code TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  indonesian_title TEXT NOT NULL,
  line_of_defense TEXT NOT NULL,
  kernel_role TEXT NOT NULL CHECK (kernel_role IN ('MAKER', 'CHECKER', 'ADMIN', 'TELLER', 'AUDITOR')),
  bwmp_limit_minor BIGINT NULL CHECK (bwmp_limit_minor IS NULL OR bwmp_limit_minor >= 0),
  description TEXT NOT NULL DEFAULT ''
);

-- 8. Time-Bounded User Role Assignments (OCA/base_user_role_history)
CREATE TABLE user_roles (
  id BIGSERIAL PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  role_code TEXT NOT NULL REFERENCES roles(code) ON DELETE RESTRICT,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  valid_during DATERANGE NOT NULL,
  assigned_by TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT excl_user_role_no_overlap
    EXCLUDE USING gist (user_id WITH =, role_code WITH =, office_id WITH =, valid_during WITH &&)
);

-- 9. Odoo 20 Unified Access Control Table: Domain.OR(permissions) & Domain.AND(restrictions)
--    role_code IS NULL  => global restriction (AND)
--    role_code IS NOT NULL => role permission (OR)
CREATE TABLE ir_access (
  id BIGSERIAL PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  role_code TEXT NULL REFERENCES roles(code) ON DELETE CASCADE,
  resource TEXT NOT NULL,
  operation TEXT NOT NULL CHECK (operation IN ('READ', 'CREATE', 'UPDATE', 'APPROVE', 'EXECUTE')),
  effect TEXT NOT NULL CHECK (effect IN ('ALLOW', 'RESTRICT')),
  domain_filter JSONB NOT NULL DEFAULT '{}'::jsonb,
  description TEXT NOT NULL DEFAULT '',
  active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_ir_access_lookup ON ir_access(tenant_id, resource, operation, active);

-- 10. Non-Overlapping Accounting Periods (OCA/date_range)
CREATE TABLE accounting_periods (
  id TEXT PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  name TEXT NOT NULL,
  period_range DATERANGE NOT NULL,
  status TEXT NOT NULL DEFAULT 'OPEN' CHECK (status IN ('OPEN', 'CLOSING', 'CLOSED')),
  closed_by_user_id TEXT NULL,
  closed_at TIMESTAMPTZ NULL,
  CONSTRAINT excl_accounting_period_no_overlap
    EXCLUDE USING gist (tenant_id WITH =, period_range WITH &&)
);

-- Enable & Force Row-Level Security on core tenant-scoped tables
ALTER TABLE offices ENABLE ROW LEVEL SECURITY;
ALTER TABLE offices FORCE ROW LEVEL SECURITY;
CREATE POLICY p_offices_tenant ON offices
  USING (tenant_id = current_setting('app.tenant_id', true));

ALTER TABLE parties ENABLE ROW LEVEL SECURITY;
ALTER TABLE parties FORCE ROW LEVEL SECURITY;
CREATE POLICY p_parties_tenant_office ON parties
  USING (
    tenant_id = current_setting('app.tenant_id', true)
    AND (
      current_setting('app.scope_mode', true) = 'INSTITUTION_WIDE'
      OR office_id = ANY(string_to_array(COALESCE(current_setting('app.allowed_office_ids', true), ''), ','))
    )
  );

ALTER TABLE ir_access ENABLE ROW LEVEL SECURITY;
ALTER TABLE ir_access FORCE ROW LEVEL SECURITY;
CREATE POLICY p_ir_access_tenant ON ir_access
  USING (tenant_id = current_setting('app.tenant_id', true));

-- Seed 14 Authentic Indonesian Islamic Bank (BUS) Roles
INSERT INTO roles (code, name, indonesian_title, line_of_defense, kernel_role, bwmp_limit_minor, description) VALUES
  ('AO',   'Account Officer (AO)',          'Account Officer / Relationship Manager',       '1st Line · Business',     'MAKER',   0,    'Origination, 5C screening & Murabaha/Salam input'),
  ('RISK', 'Analis Pembiayaan (Risk)',      'Analis Pembiayaan / Financing Risk',           '2nd Line · Risk',         'CHECKER', NULL, 'Independent 5C, SLIK OJK, FTV/LTV & Sharia risk opinion'),
  ('BM',   'Branch Manager (KC)',           'Kepala Cabang (BM / Pinca)',                   '1st Line · KC Lead',      'CHECKER', NULL, 'Chairs KC Komite Pembiayaan within Tier-3 BWMP'),
  ('SBM',  'Sub-Branch Manager (KCP)',      'Pemimpin KCP (SBM / Pimcapem)',                '1st Line · KCP Lead',     'CHECKER', NULL, 'Leads KCP retail/micro under Tier-2 BWMP'),
  ('ADK',  'ADK Legal & Taksasi',           'Administrasi Pembiayaan & Legal',              'Support · Pre-Droping',   'CHECKER', NULL, 'Collateral appraisal (Taksasi), akad binding & SP3 release'),
  ('BOSM', 'BOSM (Ops Manager)',            'Branch Operations & Service Manager',          '1st Line · Ops Control',  'CHECKER', NULL, 'Vault dual-custody, Maker-Checker release & EOD WIB close'),
  ('HT',   'Head Teller',                   'Head Teller / Penyelia Kas',                   '1st Line · Cash Lead',    'TELLER',  NULL, 'Vault kunci panjang & daily vault balancing'),
  ('TLR',  'Teller',                        'Teller / Layanan Kas',                         '1st Line · Front Cash',   'TELLER',  NULL, 'Wadiah/Mudharabah cash & GOLD_G bullion 1:1 counter'),
  ('CS',   'Customer Service (CS)',         'Customer Service / Onboarding',                '1st Line · Front Office', 'MAKER',   0,    'CIF creation, KYC/CDD verification & account opening'),
  ('BO',   'Back Office (CBS)',             'Back Office / Operasional CBS',                '1st Line · Non-Cash',     'MAKER',   0,    'Clearing (BI-FAST/RTGS), GL overbooking & droping'),
  ('COL',  'Collection & Remedial',         'Collection & Recovery Officer',                'Asset Quality',           'MAKER',   0,    'DPD aging (Kol 1-5), SP 1/2/3 & NPF restructuring'),
  ('RBC',  'Regional Control (RBC)',        'Regional Business Control & Kepatuhan Syariah','2nd Line · Compliance',   'AUDITOR', NULL, 'Malang area exceptions & POJK 2/2024 Sharia compliance'),
  ('SKAI', 'SKAI (Internal Audit)',         'Satuan Kerja Audit Intern (POJK 1/2019)',      '3rd Line · Audit',        'AUDITOR', NULL, 'Read-only CBS audit trail & hash-chain verification'),
  ('DPS',  'Dewan Pengawas Syariah',        'Dewan Pengawas Syariah (Min 3 Members)',       'Board · Shariah',         'AUDITOR', NULL, 'DSN-MUI 2026 Fatwa oversight & monthly Sharia audit')
ON CONFLICT (code) DO NOTHING;

-- >>> END 0001_u1_tenancy_ir_access_periods.sql <<<

-- >>> BEGIN 0002_u2_gl_ledger_append_only_triggers.sql <<<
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

-- >>> END 0002_u2_gl_ledger_append_only_triggers.sql <<<

-- >>> BEGIN 0003_u3_governance_commands_audit_cob.sql <<<
-- ============================================================================
-- 0003_u3_governance_commands_audit_cob.sql
-- Module U3: Governance, Command Pipeline, 4-Eyes Maker-Checker Separation,
--            Separated Idempotency Claims, Hash-Chained Audit Log (BIGSERIAL
--            — eliminates Firestore meta/audit_head bottleneck), and COB Engine
--            with Lease-Protected Contract Locks (fixes Fineract M03 zombies)
-- ============================================================================

-- 20. Tenant Business Date & EOD Lease State
CREATE TABLE tenant_business_state (
  tenant_id TEXT PRIMARY KEY REFERENCES tenants(id) ON DELETE RESTRICT,
  active_epoch_id TEXT NOT NULL,
  business_date DATE NOT NULL,
  cob_date DATE NOT NULL,
  date_epoch INT NOT NULL DEFAULT 1 CHECK (date_epoch >= 1),
  day_status TEXT NOT NULL DEFAULT 'OPEN' CHECK (day_status IN ('OPEN', 'EOD_RUNNING')),
  eod_lease_expires_at TIMESTAMPTZ NULL,
  allow_neutral_comparison_mode BOOLEAN NOT NULL DEFAULT false,
  version INT NOT NULL DEFAULT 1,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 21. Maker-Checker Policies (50 Canonical Command Keys + BWMP Tier)
CREATE TABLE maker_checker_configs (
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  epoch_id TEXT NOT NULL,
  command_key TEXT NOT NULL,
  domain TEXT NOT NULL,
  execution_mode TEXT NOT NULL CHECK (execution_mode IN ('SINGLE_TX_HANDLER', 'MULTI_TX_ORCHESTRATOR')),
  policy_mode TEXT NOT NULL CHECK (policy_mode IN ('DISABLED', 'ALWAYS_REQUIRED', 'THRESHOLD_GATED')),
  threshold_minor BIGINT NOT NULL DEFAULT 0 CHECK (threshold_minor >= 0),
  threshold_asset TEXT NOT NULL DEFAULT 'USD' CHECK (threshold_asset IN ('USD', 'GOLD_G', 'SPEC_UNIT')),
  bwmp_required_tier TEXT NULL,
  updated_by_actor_id TEXT NOT NULL,
  version INT NOT NULL DEFAULT 1,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (tenant_id, epoch_id, command_key),
  FOREIGN KEY (tenant_id, epoch_id) REFERENCES epochs(tenant_id, epoch_id) ON DELETE RESTRICT
);

-- 22. Command Sources (Zero Physical DELETE + SQL-Level 4-Eyes Guard)
CREATE TABLE command_sources (
  command_id TEXT PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  epoch_id TEXT NOT NULL,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  idempotency_key TEXT NOT NULL,
  command_key TEXT NOT NULL,
  payload_json JSONB NOT NULL,
  payload_sha256 CHAR(64) NOT NULL,
  maker_id TEXT NOT NULL,
  checker_id TEXT NULL,
  status TEXT NOT NULL CHECK (status IN ('AWAITING_APPROVAL', 'EXECUTING', 'PROCESSED', 'REJECTED', 'ERROR')),
  business_date DATE NOT NULL,
  amount_minor BIGINT NULL CHECK (amount_minor IS NULL OR amount_minor >= 0),
  asset_code TEXT NULL CHECK (asset_code IS NULL OR asset_code IN ('USD', 'GOLD_G', 'SPEC_UNIT')),
  expected_version INT NULL,
  result_body_json JSONB NULL,
  rejection_reason TEXT NULL,
  error_code TEXT NULL,
  error_message TEXT NULL,
  submitted_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  resolved_at TIMESTAMPTZ NULL,
  version INT NOT NULL DEFAULT 1,
  -- GUARD 4: Hard 4-Eyes Segregation of Duties enforced inside PostgreSQL
  CONSTRAINT chk_four_eyes_separation CHECK (checker_id IS NULL OR checker_id <> maker_id),
  FOREIGN KEY (tenant_id, epoch_id) REFERENCES epochs(tenant_id, epoch_id) ON DELETE RESTRICT
);

CREATE INDEX idx_command_sources_status ON command_sources(tenant_id, epoch_id, status, submitted_at DESC);

-- 23. Idempotency Claims (STRICTLY separated from permanent audit trail)
CREATE TABLE idempotency_claims (
  claim_key CHAR(64) PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  epoch_id TEXT NOT NULL,
  idempotency_key TEXT NOT NULL,
  command_key TEXT NOT NULL,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  request_sha256 CHAR(64) NOT NULL,
  state TEXT NOT NULL CHECK (state IN ('PROCESSING', 'COMPLETED', 'FAILED_RECOVERABLE')),
  command_id TEXT NOT NULL REFERENCES command_sources(command_id) ON DELETE RESTRICT,
  response_status INT NULL,
  response_body_json JSONB NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 24. Immutable Cryptographic Hash-Chained Audit Log (BIGSERIAL replaces meta/audit_head contention)
CREATE TABLE command_audit_logs (
  audit_seq BIGSERIAL NOT NULL UNIQUE,
  audit_id TEXT PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  epoch_id TEXT NOT NULL,
  command_id TEXT NOT NULL REFERENCES command_sources(command_id) ON DELETE RESTRICT,
  command_key TEXT NOT NULL,
  event_type TEXT NOT NULL CHECK (
    event_type IN ('DIRECT_EXECUTED', 'STAGED_FOR_APPROVAL', 'APPROVED_AND_EXECUTED', 'REJECTED', 'ORCHESTRATOR_COMPLETED', 'FAILED')
  ),
  actor_id TEXT NOT NULL,
  maker_id TEXT NOT NULL,
  checker_id TEXT NULL,
  office_id TEXT NOT NULL REFERENCES offices(id) ON DELETE RESTRICT,
  business_date DATE NOT NULL,
  payload_sha256 CHAR(64) NOT NULL,
  prev_hash TEXT NOT NULL,
  entry_hash CHAR(64) NOT NULL,
  recorded_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_audit_logs_seq ON command_audit_logs(tenant_id, epoch_id, audit_seq DESC);

CREATE TRIGGER trg_immutable_audit_logs
BEFORE UPDATE OR DELETE ON command_audit_logs
FOR EACH ROW EXECUTE FUNCTION fn_forbid_mutation();

-- Prevent physical deletion of command_sources (fixes Fineract PurgeProcessedCommandsTasklet defect)
CREATE OR REPLACE FUNCTION fn_forbid_command_delete()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  RAISE EXCEPTION 'AUDIT_INTEGRITY_VIOLATION: DELETE on command_sources is strictly forbidden.';
END;
$$;

CREATE TRIGGER trg_no_delete_command_sources
BEFORE DELETE ON command_sources
FOR EACH ROW EXECUTE FUNCTION fn_forbid_command_delete();

-- 25. Close-of-Business (COB) Runs (Fineract M03 fixed with mandatory TTL lease)
CREATE TABLE cob_runs (
  run_id TEXT PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE RESTRICT,
  epoch_id TEXT NOT NULL,
  cob_date DATE NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('RUNNING', 'COMPLETED', 'FAILED')),
  worker_id TEXT NOT NULL,
  lease_expires_at TIMESTAMPTZ NOT NULL,
  started_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  finished_at TIMESTAMPTZ NULL,
  FOREIGN KEY (tenant_id, epoch_id) REFERENCES epochs(tenant_id, epoch_id) ON DELETE RESTRICT
);

-- 26. COB Step Execution Checkpoints (resumable cursor batching, O(C) not O(C^2))
CREATE TABLE cob_step_executions (
  id BIGSERIAL PRIMARY KEY,
  run_id TEXT NOT NULL REFERENCES cob_runs(run_id) ON DELETE RESTRICT,
  step_name TEXT NOT NULL,
  cursor_last_id TEXT NULL,
  processed_count INT NOT NULL DEFAULT 0 CHECK (processed_count >= 0),
  status TEXT NOT NULL CHECK (status IN ('RUNNING', 'COMPLETED', 'FAILED')),
  error_message TEXT NULL,
  started_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  finished_at TIMESTAMPTZ NULL
);

-- 27. Lease-Protected Contract Locks (eliminates Fineract M03 zombie locks)
CREATE TABLE contract_locks (
  contract_type TEXT NOT NULL CHECK (contract_type IN ('MURABAHA', 'SALAM', 'DEPOSIT', 'POOL')),
  contract_id TEXT NOT NULL,
  locked_by_run_id TEXT NOT NULL REFERENCES cob_runs(run_id) ON DELETE CASCADE,
  locked_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  lease_expires_at TIMESTAMPTZ NOT NULL,
  PRIMARY KEY (contract_type, contract_id),
  CHECK (lease_expires_at > locked_at)
);

-- Force RLS on Command Sources & Audit Logs
ALTER TABLE command_sources ENABLE ROW LEVEL SECURITY;
ALTER TABLE command_sources FORCE ROW LEVEL SECURITY;
CREATE POLICY p_command_sources_isolation ON command_sources
  USING (
    tenant_id = current_setting('app.tenant_id', true)
    AND (
      current_setting('app.scope_mode', true) = 'INSTITUTION_WIDE'
      OR office_id = ANY(string_to_array(COALESCE(current_setting('app.allowed_office_ids', true), ''), ','))
    )
  );

ALTER TABLE command_audit_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE command_audit_logs FORCE ROW LEVEL SECURITY;
CREATE POLICY p_audit_logs_isolation ON command_audit_logs
  USING (
    tenant_id = current_setting('app.tenant_id', true)
    AND (
      current_setting('app.scope_mode', true) = 'INSTITUTION_WIDE'
      OR office_id = ANY(string_to_array(COALESCE(current_setting('app.allowed_office_ids', true), ''), ','))
    )
  );

-- >>> END 0003_u3_governance_commands_audit_cob.sql <<<

-- >>> BEGIN 0004_u4_procurement_murabaha_salam_collateral.sql <<<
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

-- >>> END 0004_u4_procurement_murabaha_salam_collateral.sql <<<

-- >>> BEGIN 0005_u5_u6_deposits_teller_pools_views.sql <<<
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

-- >>> END 0005_u5_u6_deposits_teller_pools_views.sql <<<
