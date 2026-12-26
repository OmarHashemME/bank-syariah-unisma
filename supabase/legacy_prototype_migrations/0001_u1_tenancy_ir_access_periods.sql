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
