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
