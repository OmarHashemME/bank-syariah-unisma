-- ============================================================================
-- SLICE 022: WAVE 2C (FINAL PRE-ODOO DATABASE SLICE)
--   1. BI Semantic Layer (`reporting`, +4 base tables: 274 -> 278):
--      - `reporting.bi_semantic_datasets`
--      - `reporting.bi_semantic_metrics`
--      - `reporting.bi_saved_questions`
--      - `reporting.bi_query_execution_audit`
--   2. 3 Production `security_invoker = true` UI / Executive Views:
--      - `reporting.v_ui_branch_executive_kpis`
--      - `reporting.v_ui_coa_tree_trilingual`
--      - `reporting.v_ui_maker_checker_inbox`
--   3. Safe Sandboxed Dataset Preview RPC (`SECURITY INVOKER`):
--      - `reporting.fn_execute_safe_dataset_preview(...)`
--   4. 6 Seeded Semantic Datasets + 4 Canonical Islamic Banking KPIs
--
-- Table budget: 274 -> 278 base tables (+4 in `reporting` ONLY;
--   `platform_ops` = 16 unchanged; `accounting` & `collateral` untouched).
-- PII Firewall: `bi_semantic_datasets` hard-blocks PII vaults & system schemas,
--   and requires `security_invoker=true` on every registered view.
-- Terminology law: Account `262100` is ALWAYS `صندوق الأموال الخيرية (Dana Kebajikan)`.
-- ============================================================================

BEGIN;
SET LOCAL search_path = reporting, accounting, ref_data, financing, funding, collateral, product_factory, security_iam, extensions, public, pg_catalog;

-- ============================================================================
-- SECTION 1: 4 BI SEMANTIC CATALOG & AUDIT TABLES (`reporting`, +4)
-- ============================================================================

CREATE TABLE IF NOT EXISTS reporting.bi_semantic_datasets (
    dataset_id        UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    dataset_code      TEXT NOT NULL UNIQUE CHECK (char_length(btrim(dataset_code)) >= 3),
    source_schema     TEXT NOT NULL,
    source_relation   TEXT NOT NULL,
    display_name_en   TEXT NOT NULL CHECK (char_length(btrim(display_name_en)) > 0),
    display_name_ar   TEXT NOT NULL CHECK (char_length(btrim(display_name_ar)) > 0),
    display_name_id   TEXT NOT NULL CHECK (char_length(btrim(display_name_id)) > 0),
    rls_enforced      BOOLEAN NOT NULL DEFAULT TRUE CHECK (rls_enforced = TRUE),
    pii_exposure_tier TEXT NOT NULL DEFAULT 'NONE' CHECK (pii_exposure_tier IN ('NONE','MASKED_ONLY')),
    default_row_limit INT NOT NULL DEFAULT 500 CHECK (default_row_limit BETWEEN 1 AND 10000),
    allowed_roles     TEXT[],
    is_active         BOOLEAN NOT NULL DEFAULT TRUE,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT uq_bi_ds_source UNIQUE (source_schema, source_relation)
);

CREATE TABLE IF NOT EXISTS reporting.bi_semantic_metrics (
    metric_id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    metric_code        TEXT NOT NULL UNIQUE CHECK (char_length(btrim(metric_code)) >= 3),
    dataset_id         UUID NOT NULL REFERENCES reporting.bi_semantic_datasets(dataset_id),
    metric_label_en    TEXT NOT NULL CHECK (char_length(btrim(metric_label_en)) > 0),
    metric_label_ar    TEXT NOT NULL CHECK (char_length(btrim(metric_label_ar)) > 0),
    metric_label_id    TEXT NOT NULL CHECK (char_length(btrim(metric_label_id)) > 0),
    aggregation_kind   TEXT NOT NULL CHECK (aggregation_kind IN ('SUM','COUNT','COUNT_DISTINCT','AVG','MIN','MAX','RATIO_BPS')),
    target_column      TEXT NOT NULL CHECK (char_length(btrim(target_column)) > 0),
    denominator_column TEXT,
    filter_spec_json   JSONB NOT NULL DEFAULT '{}'::jsonb,
    sharia_standard_ref TEXT,
    unit_format        TEXT NOT NULL CHECK (unit_format IN ('MINOR_CURRENCY','BPS','COUNT','PERCENT','GRAM_MICRO')),
    is_active          BOOLEAN NOT NULL DEFAULT TRUE,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_bi_metric_ratio_denom CHECK ((aggregation_kind = 'RATIO_BPS') = (denominator_column IS NOT NULL))
);

CREATE TABLE IF NOT EXISTS reporting.bi_saved_questions (
    question_id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    question_code         TEXT NOT NULL UNIQUE CHECK (char_length(btrim(question_code)) >= 3),
    dataset_id            UUID NOT NULL REFERENCES reporting.bi_semantic_datasets(dataset_id),
    jurisdiction_code     TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code),
    office_code           TEXT REFERENCES ref_data.offices(office_code),
    home_org_path         ltree,
    title_en              TEXT NOT NULL CHECK (char_length(btrim(title_en)) > 0),
    title_ar              TEXT NOT NULL CHECK (char_length(btrim(title_ar)) > 0),
    title_id              TEXT NOT NULL CHECK (char_length(btrim(title_id)) > 0),
    query_ast_json        JSONB NOT NULL,
    parameter_schema_json JSONB NOT NULL DEFAULT '[]'::jsonb,
    visualization_kind    TEXT NOT NULL CHECK (visualization_kind IN ('TABLE','KPI_CARD','LINE','BAR','PIE','PIVOT','WATERFALL')),
    is_published          BOOLEAN NOT NULL DEFAULT FALSE,
    maker_id              TEXT NOT NULL CHECK (char_length(btrim(maker_id)) > 0),
    checker_id            TEXT,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_bi_sq_4eyes CHECK (checker_id IS NULL OR btrim(checker_id) <> btrim(maker_id)),
    CONSTRAINT chk_bi_sq_pub_checker CHECK (NOT is_published OR checker_id IS NOT NULL)
);

CREATE INDEX IF NOT EXISTS idx_bi_sq_org_path ON reporting.bi_saved_questions USING GIST (home_org_path) WHERE home_org_path IS NOT NULL;

CREATE TABLE IF NOT EXISTS reporting.bi_query_execution_audit (
    execution_id     UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    question_id      UUID REFERENCES reporting.bi_saved_questions(question_id),
    dataset_id       UUID NOT NULL REFERENCES reporting.bi_semantic_datasets(dataset_id),
    office_code      TEXT NOT NULL REFERENCES ref_data.offices(office_code),
    home_org_path    ltree NOT NULL,
    actor_user_id    UUID,
    actor_role_code  TEXT,
    parameters_json  JSONB NOT NULL DEFAULT '{}'::jsonb,
    row_count        INT NOT NULL DEFAULT 0 CHECK (row_count >= 0),
    execution_ms     INT NOT NULL DEFAULT 0 CHECK (execution_ms >= 0),
    execution_status TEXT NOT NULL CHECK (execution_status IN ('SUCCESS','DENIED','ROW_LIMIT_CAPPED','ERROR')),
    executed_at      TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

CREATE INDEX IF NOT EXISTS idx_bi_exec_org_path ON reporting.bi_query_execution_audit USING GIST (home_org_path);
CREATE INDEX IF NOT EXISTS idx_bi_exec_ds_time ON reporting.bi_query_execution_audit (dataset_id, executed_at DESC);

-- Triggers / Guards
CREATE OR REPLACE FUNCTION reporting.fn_guard_bi_semantic_dataset()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = reporting, pg_catalog
AS $$
DECLARE
    v_rel_kind CHAR;
    v_rel_opts TEXT[];
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: deleting bi_semantic_datasets is forbidden; set is_active = FALSE.';
    END IF;

    NEW.source_schema   := lower(btrim(NEW.source_schema));
    NEW.source_relation := lower(btrim(NEW.source_relation));

    IF NEW.source_relation ILIKE '%pii_vault%'
       OR NEW.source_relation IN ('app_users','staff_pii_vault','party_pii_vault','party_family_pii_vault') THEN
        RAISE EXCEPTION 'BI_PII_VAULT_FORBIDDEN: table %.% is strictly excluded from BI semantic datasets.',
            NEW.source_schema, NEW.source_relation;
    END IF;

    IF NEW.source_schema NOT IN (
        'reporting','ref_data','accounting','financing','funding','collateral',
        'product_factory','social_finance','bullion','treasury','market_intel',
        'cash_payment','trade_asset','origination','party'
    ) THEN
        RAISE EXCEPTION 'BI_SCHEMA_FORBIDDEN: schema % is not whitelisted for BI semantic datasets.', NEW.source_schema;
    END IF;

    SELECT c.relkind, c.reloptions
    INTO v_rel_kind, v_rel_opts
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = NEW.source_schema
      AND c.relname = NEW.source_relation
      AND c.relkind IN ('r', 'v', 'p');

    IF NOT FOUND THEN
        RAISE EXCEPTION 'BI_RELATION_NOT_FOUND: %.% does not exist.', NEW.source_schema, NEW.source_relation;
    END IF;

    IF v_rel_kind = 'v' AND NOT COALESCE('security_invoker=true' = ANY(v_rel_opts), FALSE) THEN
        RAISE EXCEPTION 'BI_VIEW_REQUIRES_SECURITY_INVOKER: view %.% must declare security_invoker=true.',
            NEW.source_schema, NEW.source_relation;
    END IF;

    NEW.updated_at := clock_timestamp();
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_bi_ds_guard ON reporting.bi_semantic_datasets;
CREATE TRIGGER trg_bi_ds_guard
    BEFORE INSERT OR UPDATE OR DELETE ON reporting.bi_semantic_datasets
    FOR EACH ROW EXECUTE FUNCTION reporting.fn_guard_bi_semantic_dataset();

CREATE OR REPLACE FUNCTION reporting.fn_guard_bi_semantic_metric()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = reporting, information_schema, pg_catalog
AS $$
DECLARE
    v_ds RECORD;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: deleting bi_semantic_metrics is forbidden; set is_active = FALSE.';
    END IF;

    SELECT source_schema, source_relation INTO v_ds
    FROM reporting.bi_semantic_datasets
    WHERE dataset_id = NEW.dataset_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'BI_DATASET_NOT_FOUND: dataset_id % missing.', NEW.dataset_id;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = v_ds.source_schema
          AND table_name   = v_ds.source_relation
          AND column_name  = NEW.target_column
    ) THEN
        RAISE EXCEPTION 'BI_COLUMN_NOT_FOUND: column % missing on %.%.',
            NEW.target_column, v_ds.source_schema, v_ds.source_relation;
    END IF;

    IF NEW.denominator_column IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = v_ds.source_schema
          AND table_name   = v_ds.source_relation
          AND column_name  = NEW.denominator_column
    ) THEN
        RAISE EXCEPTION 'BI_COLUMN_NOT_FOUND: denominator_column % missing on %.%.',
            NEW.denominator_column, v_ds.source_schema, v_ds.source_relation;
    END IF;

    NEW.updated_at := clock_timestamp();
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_bi_metric_guard ON reporting.bi_semantic_metrics;
CREATE TRIGGER trg_bi_metric_guard
    BEFORE INSERT OR UPDATE OR DELETE ON reporting.bi_semantic_metrics
    FOR EACH ROW EXECUTE FUNCTION reporting.fn_guard_bi_semantic_metric();

CREATE OR REPLACE FUNCTION reporting.fn_guard_bi_saved_question()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = reporting, ref_data, pg_catalog
AS $$
DECLARE
    v_ast_txt TEXT;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: deleting bi_saved_questions is forbidden.';
    END IF;

    NEW.maker_id := btrim(NEW.maker_id);
    IF NEW.checker_id IS NOT NULL THEN
        NEW.checker_id := btrim(NEW.checker_id);
        IF NEW.checker_id = NEW.maker_id THEN
            RAISE EXCEPTION 'BI_QUESTION_4EYES_REQUIRED: maker_id and checker_id must be distinct after trimming.'
                USING ERRCODE = '23514';
        END IF;
    END IF;

    IF jsonb_typeof(NEW.query_ast_json) <> 'object' THEN
        RAISE EXCEPTION 'BI_QUERY_AST_UNSAFE: query_ast_json must be a JSON object.';
    END IF;
    v_ast_txt := UPPER(NEW.query_ast_json::text);
    IF v_ast_txt ~ '(DROP\s+TABLE|DELETE\s+FROM|TRUNCATE\s+|ALTER\s+TABLE|GRANT\s+|REVOKE\s+|;--)' THEN
        RAISE EXCEPTION 'BI_QUERY_AST_UNSAFE: forbidden SQL token detected in query_ast_json.';
    END IF;

    IF NEW.office_code IS NOT NULL THEN
        SELECT o.org_path INTO NEW.home_org_path
        FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % missing.', NEW.office_code;
        END IF;
    ELSE
        NEW.home_org_path := NULL;
    END IF;

    NEW.updated_at := clock_timestamp();
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_bi_sq_guard ON reporting.bi_saved_questions;
CREATE TRIGGER trg_bi_sq_guard
    BEFORE INSERT OR UPDATE OR DELETE ON reporting.bi_saved_questions
    FOR EACH ROW EXECUTE FUNCTION reporting.fn_guard_bi_saved_question();

CREATE OR REPLACE FUNCTION reporting.fn_guard_bi_query_exec_audit()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = reporting, ref_data, pg_catalog
AS $$
BEGIN
    IF TG_OP IN ('UPDATE', 'DELETE') THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: bi_query_execution_audit is immutable (% forbidden).', TG_OP;
    END IF;
    SELECT o.org_path INTO NEW.home_org_path
    FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % missing.', NEW.office_code;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_bi_exec_guard ON reporting.bi_query_execution_audit;
CREATE TRIGGER trg_bi_exec_guard
    BEFORE INSERT OR UPDATE OR DELETE ON reporting.bi_query_execution_audit
    FOR EACH ROW EXECUTE FUNCTION reporting.fn_guard_bi_query_exec_audit();

-- ============================================================================
-- SECTION 2: 3 PRODUCTION `security_invoker = true` UI / EXECUTIVE VIEWS
-- ============================================================================

CREATE OR REPLACE VIEW reporting.v_ui_branch_executive_kpis
WITH (security_invoker = true)
AS
SELECT
    o.office_code,
    o.office_name,
    o.office_tier,
    o.jurisdiction_code,
    o.org_path AS home_org_path,
    COALESCE(fin.contract_count, 0)::int AS financing_contract_count,
    COALESCE(fin.total_principal_minor, 0)::bigint AS total_principal_minor,
    COALESCE(fin.total_outstanding_principal_minor, 0)::bigint AS total_outstanding_principal_minor,
    COALESCE(dep.active_deposit_count, 0)::int AS active_deposit_count,
    COALESCE(col.open_collection_cases, 0)::int AS open_collection_cases,
    COALESCE(col.musir_cases, 0)::int AS musir_case_count,
    COALESCE(col.mumatil_cases, 0)::int AS mumatil_case_count,
    COALESCE(sf.open_shortfalls, 0)::int AS open_shortfall_count,
    COALESCE(sf.total_shortfall_minor, 0)::bigint AS total_shortfall_minor
FROM ref_data.offices o
LEFT JOIN (
    SELECT office_code,
           COUNT(*) AS contract_count,
           SUM(principal_minor) AS total_principal_minor,
           SUM(outstanding_principal_minor) AS total_outstanding_principal_minor
    FROM financing.contracts
    GROUP BY office_code
) fin ON fin.office_code = o.office_code
LEFT JOIN (
    SELECT office_code, COUNT(*) AS active_deposit_count
    FROM funding.deposit_accounts
    WHERE status = 'ACTIVE'
    GROUP BY office_code
) dep ON dep.office_code = o.office_code
LEFT JOIN (
    SELECT office_code,
           COUNT(*) AS open_collection_cases,
           COUNT(*) FILTER (WHERE debtor_ability_class = 'MUSIR_GENUINE_HARDSHIP') AS musir_cases,
           COUNT(*) FILTER (WHERE debtor_ability_class = 'MUMATIL_WILLFUL_DELAY') AS mumatil_cases
    FROM financing.collection_cases
    WHERE case_status NOT IN ('CURED','WRITTEN_OFF','CLOSED')
    GROUP BY office_code
) col ON col.office_code = o.office_code
LEFT JOIN (
    SELECT office_code,
           COUNT(*) AS open_shortfalls,
           SUM(shortfall_amount_minor) AS total_shortfall_minor
    FROM collateral.collateral_shortfalls
    WHERE status IN ('OPEN','PARTIALLY_CURED')
    GROUP BY office_code
) sf ON sf.office_code = o.office_code;

CREATE OR REPLACE VIEW reporting.v_ui_coa_tree_trilingual
WITH (security_invoker = true)
AS
SELECT
    a.id AS gl_account_id,
    a.gl_code,
    a.parent_id,
    a.hierarchy,
    a.account_class,
    a.account_usage,
    a.normal_balance,
    a.fund_class,
    a.sharia_contract_tag,
    a.cost_booking_method,
    a.lineage_policy,
    a.disabled,
    t_en.display_name AS name_en,
    t_ar.display_name AS name_ar,
    t_id.display_name AS name_id,
    h.source_basis,
    h.fiqh_contract_nature
FROM accounting.gl_accounts a
LEFT JOIN accounting.gl_account_handbook h ON h.gl_account_id = a.id
LEFT JOIN accounting.gl_account_translations t_en ON t_en.gl_account_id = a.id AND t_en.lang_code = 'en'
LEFT JOIN accounting.gl_account_translations t_ar ON t_ar.gl_account_id = a.id AND t_ar.lang_code = 'ar'
LEFT JOIN accounting.gl_account_translations t_id ON t_id.gl_account_id = a.id AND t_id.lang_code = 'id';

CREATE OR REPLACE VIEW reporting.v_ui_maker_checker_inbox
WITH (security_invoker = true)
AS
SELECT
    'GL_BATCH_INAU'::text AS item_kind,
    b.batch_id::text AS item_ref_id,
    COALESCE((SELECT MIN(l.office_code) FROM accounting.gl_journal_lines l WHERE l.batch_id = b.batch_id), 'HO-00') AS office_code,
    b.description AS title,
    b.maker_id,
    b.created_at
FROM accounting.gl_journal_batches b
WHERE b.status = 'INAU'
UNION ALL
SELECT
    'DECISION_RULE_DRAFT'::text,
    r.rule_version_id::text,
    'HO-00'::text,
    r.rule_code || ' v' || r.version_no || ' (' || r.jurisdiction_code || ')',
    r.maker_id,
    r.created_at
FROM product_factory.decision_rule_versions r
WHERE r.status = 'DRAFT'
UNION ALL
SELECT
    'COFINANCING_SPLIT_DRAFT'::text,
    s.split_id::text,
    s.office_code,
    'Contract ' || s.contract_id::text || ' (' || s.partner_share_bps || ' bps)',
    s.maker_id,
    s.created_at
FROM financing.contract_cofinancing_splits s
WHERE s.status = 'DRAFT';

-- ============================================================================
-- SECTION 3: SAFE SANDBOXED DATASET PREVIEW RPC (`SECURITY INVOKER`)
-- ============================================================================

CREATE OR REPLACE FUNCTION reporting.fn_execute_safe_dataset_preview(
    p_dataset_code TEXT,
    p_filters      JSONB DEFAULT '[]'::jsonb,
    p_limit        INT DEFAULT 100
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY INVOKER
SET search_path = reporting, security_iam, information_schema, pg_catalog
AS $$
DECLARE
    v_ds         RECORD;
    v_role       TEXT;
    v_eff_limit  INT;
    v_capped     BOOLEAN;
    v_where_sql  TEXT := '';
    v_flt        JSONB;
    v_col        TEXT;
    v_op         TEXT;
    v_val        TEXT;
    v_sql        TEXT;
    v_rows       JSONB;
BEGIN
    SELECT * INTO v_ds
    FROM reporting.bi_semantic_datasets
    WHERE dataset_code = btrim(p_dataset_code) AND is_active = TRUE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'BI_DATASET_NOT_FOUND: dataset_code % does not exist or is inactive.', p_dataset_code;
    END IF;

    v_role := security_iam.current_active_role();
    IF v_ds.allowed_roles IS NOT NULL
       AND array_length(v_ds.allowed_roles, 1) > 0
       AND v_role IS NOT NULL
       AND NOT (v_role = ANY(v_ds.allowed_roles)) THEN
        RAISE EXCEPTION 'BI_ROLE_DENIED: role % cannot query dataset %.', v_role, p_dataset_code;
    END IF;

    v_capped    := (COALESCE(p_limit, 100) > v_ds.default_row_limit);
    v_eff_limit := LEAST(GREATEST(COALESCE(p_limit, 100), 1), v_ds.default_row_limit);

    IF p_filters IS NOT NULL AND jsonb_typeof(p_filters) <> 'array' THEN
        RAISE EXCEPTION 'BI_INVALID_FILTERS: p_filters must be a JSON array.';
    END IF;

    IF p_filters IS NOT NULL THEN
        FOR v_flt IN SELECT * FROM jsonb_array_elements(p_filters)
        LOOP
            v_col := v_flt->>'column';
            v_op  := v_flt->>'op';
            v_val := v_flt->>'value';

            IF v_op IS NULL OR v_op NOT IN ('=','!=','>','>=','<','<=') THEN
                RAISE EXCEPTION 'BI_INVALID_FILTER_OP: operator % is not allowed.', COALESCE(v_op, 'NULL');
            END IF;

            IF v_col IS NULL OR NOT EXISTS (
                SELECT 1 FROM information_schema.columns
                WHERE table_schema = v_ds.source_schema
                  AND table_name   = v_ds.source_relation
                  AND column_name  = v_col
            ) THEN
                RAISE EXCEPTION 'BI_INVALID_FILTER_COLUMN: column % does not exist on %.%.',
                    COALESCE(v_col, 'NULL'), v_ds.source_schema, v_ds.source_relation;
            END IF;

            v_where_sql := v_where_sql || format(' AND %I %s %L', v_col, v_op, v_val);
        END LOOP;
    END IF;

    v_sql := format(
        'SELECT COALESCE(jsonb_agg(row_to_json(t)), ''[]''::jsonb) FROM (SELECT * FROM %I.%I WHERE TRUE %s LIMIT %s) t',
        v_ds.source_schema, v_ds.source_relation, v_where_sql, v_eff_limit
    );
    EXECUTE v_sql INTO v_rows;

    RETURN jsonb_build_object(
        'dataset_code', v_ds.dataset_code,
        'row_limit_applied', v_eff_limit,
        'row_limit_capped', v_capped,
        'row_count', jsonb_array_length(v_rows),
        'rows', v_rows
    );
END;
$$;

-- ============================================================================
-- SECTION 4: SEED 6 CORE SEMANTIC DATASETS + 4 CANONICAL ISLAMIC BANKING KPIs
-- ============================================================================

INSERT INTO reporting.bi_semantic_datasets (
    dataset_code, source_schema, source_relation,
    display_name_en, display_name_ar, display_name_id,
    default_row_limit
) VALUES
    ('DS_EXEC_BRANCH_KPI',  'reporting', 'v_ui_branch_executive_kpis',       'Executive Branch KPIs',        'مؤشرات الأداء التنفيذية للفروع',      'KPI Eksekutif Cabang',                200),
    ('DS_COA_TREE_I18N',    'reporting', 'v_ui_coa_tree_trilingual',         'Trilingual Chart of Accounts', 'شجرة الحسابات ثلاثية اللغة',          'Bagan Akun Tiga Bahasa',              500),
    ('DS_COLLECTION_RADAR', 'reporting', 'v_collection_and_shortfall_radar', 'Collection & Shortfall Radar', 'رادار التحصيل وعجز الضمانات',         'Radar Penagihan dan Kekurangan Agunan', 500),
    ('DS_INVENTORY_MTM',    'reporting', 'v_inventory_lot_mtm_valuation',    'Inventory Lot MtM Valuation',  'تقييم شرائح المخزون بالسعر السوقي',   'Valuasi MtM Lot Persediaan',          500),
    ('DS_FUND_LINEAGE',     'reporting', 'v_fund_lineage_pool_attribution',  'Fund Lineage & Haul Pool',     'سلالة الأموال وحَوْل الزكاة',         'Silsilah Dana dan Haul',              500),
    ('DS_SOCIAL_CIBEST',    'reporting', 'v_social_finance_cibest_impact',   'Social Finance CIBEST Impact', 'أثر التمويل الاجتماعي (CIBEST)',      'Dampak Keuangan Sosial CIBEST',       500)
ON CONFLICT (dataset_code) DO NOTHING;

INSERT INTO reporting.bi_semantic_metrics (
    metric_code, dataset_id, metric_label_en, metric_label_ar, metric_label_id,
    aggregation_kind, target_column, sharia_standard_ref, unit_format
)
SELECT v.m_code, d.dataset_id, v.lbl_en, v.lbl_ar, v.lbl_id, v.agg, v.col, v.std, v.unit
FROM (VALUES
    ('KPI_TOTAL_OUTSTANDING_FIN', 'DS_EXEC_BRANCH_KPI', 'Total Outstanding Financing', 'إجمالي أرصدة التمويل القائمة',     'Total Pembiayaan Beredar',          'SUM', 'total_outstanding_principal_minor', 'PSAK 401/402',     'MINOR_CURRENCY'),
    ('KPI_OPEN_SHORTFALL_TOTAL',  'DS_EXEC_BRANCH_KPI', 'Total Collateral Shortfall',  'إجمالي عجز الضمانات المفتوحة',     'Total Kekurangan Agunan Terbuka',   'SUM', 'total_shortfall_minor',             'DSN-MUI 25/2002',  'MINOR_CURRENCY'),
    ('KPI_OPEN_COLLECTION_CASES', 'DS_EXEC_BRANCH_KPI', 'Open Collection Cases',       'عدد حالات التحصيل المفتوحة',       'Jumlah Kasus Penagihan Terbuka',    'SUM', 'open_collection_cases',             'POJK 40/2019',     'COUNT'),
    ('KPI_MTM_UNREALIZED_PNL',    'DS_INVENTORY_MTM',   'Unrealized MtM Gain / Loss',  'الأرباح/الخسائر السوقية غير المحققة', 'Laba/Rugi MtM Belum Terealisasi', 'SUM', 'unrealized_gain_loss_minor',        'PSAK 413 / AAOIFI', 'MINOR_CURRENCY')
) AS v(m_code, ds_code, lbl_en, lbl_ar, lbl_id, agg, col, std, unit)
JOIN reporting.bi_semantic_datasets d ON d.dataset_code = v.ds_code
ON CONFLICT (metric_code) DO NOTHING;

-- ============================================================================
-- SECTION 5: ENABLE + FORCE RLS, RESTRICTIVE POLICIES, GRANTS & COMMENTS
-- ============================================================================

-- Grant read access on COA handbook & translations so `v_ui_coa_tree_trilingual` works under `app_core_runtime`
GRANT SELECT ON accounting.gl_account_handbook, accounting.gl_account_translations TO app_core_runtime;

DROP POLICY IF EXISTS p_gl_handbook_read ON accounting.gl_account_handbook;
CREATE POLICY p_gl_handbook_read ON accounting.gl_account_handbook
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING ((SELECT security_iam.fn_current_actor_is_active()));
DROP POLICY IF EXISTS p_restrict_active_actor ON accounting.gl_account_handbook;
CREATE POLICY p_restrict_active_actor ON accounting.gl_account_handbook
    AS RESTRICTIVE FOR SELECT TO app_core_runtime
    USING ((SELECT security_iam.fn_current_actor_is_active()));

DROP POLICY IF EXISTS p_gl_translations_read ON accounting.gl_account_translations;
CREATE POLICY p_gl_translations_read ON accounting.gl_account_translations
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING ((SELECT security_iam.fn_current_actor_is_active()));
DROP POLICY IF EXISTS p_restrict_active_actor ON accounting.gl_account_translations;
CREATE POLICY p_restrict_active_actor ON accounting.gl_account_translations
    AS RESTRICTIVE FOR SELECT TO app_core_runtime
    USING ((SELECT security_iam.fn_current_actor_is_active()));

DO $$
DECLARE
    v_tbl TEXT;
BEGIN
    FOREACH v_tbl IN ARRAY ARRAY[
        'bi_semantic_datasets',
        'bi_semantic_metrics',
        'bi_saved_questions',
        'bi_query_execution_audit'
    ] LOOP
        EXECUTE format('ALTER TABLE reporting.%I ENABLE ROW LEVEL SECURITY', v_tbl);
        EXECUTE format('ALTER TABLE reporting.%I FORCE ROW LEVEL SECURITY', v_tbl);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON reporting.%I', v_tbl);
        EXECUTE format('CREATE POLICY backend_full_access ON reporting.%I AS PERMISSIVE FOR ALL TO postgres, service_role USING (true) WITH CHECK (true)', v_tbl);
        EXECUTE format('REVOKE ALL ON reporting.%I FROM PUBLIC, anon, authenticated, dba_maint_group', v_tbl);
        EXECUTE format('GRANT ALL ON reporting.%I TO postgres, service_role', v_tbl);
        EXECUTE format('GRANT SELECT ON reporting.%I TO app_core_runtime', v_tbl);
        EXECUTE format('DROP POLICY IF EXISTS p_restrict_active_actor ON reporting.%I', v_tbl);
        EXECUTE format('CREATE POLICY p_restrict_active_actor ON reporting.%I AS RESTRICTIVE FOR SELECT TO app_core_runtime USING ((SELECT security_iam.fn_current_actor_is_active()))', v_tbl);
    END LOOP;
END;
$$;

-- Catalog read policies (active entries only for runtime)
DROP POLICY IF EXISTS p_bi_ds_select ON reporting.bi_semantic_datasets;
CREATE POLICY p_bi_ds_select ON reporting.bi_semantic_datasets
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING ((SELECT security_iam.fn_current_actor_is_active()) AND is_active = TRUE);

DROP POLICY IF EXISTS p_bi_metric_select ON reporting.bi_semantic_metrics;
CREATE POLICY p_bi_metric_select ON reporting.bi_semantic_metrics
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING ((SELECT security_iam.fn_current_actor_is_active()) AND is_active = TRUE);

-- Saved questions: global published templates (`office_code IS NULL`) OR caller office subtree
DROP POLICY IF EXISTS p_bi_sq_select ON reporting.bi_saved_questions;
CREATE POLICY p_bi_sq_select ON reporting.bi_saved_questions
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING (
        (SELECT security_iam.fn_current_actor_is_active())
        AND (
            (office_code IS NULL AND is_published = TRUE)
            OR (
                office_code IS NOT NULL
                AND NOT (SELECT security_iam.fn_actor_denied_office(bi_saved_questions.office_code))
                AND EXISTS (
                    SELECT 1
                    FROM security_iam.user_role_assignments ura
                    JOIN security_iam.roles r ON r.role_code = ura.role_code
                    JOIN ref_data.offices ou ON ou.office_code = ura.scoped_office_code
                    WHERE ura.user_id = (SELECT security_iam.current_actor_id())
                      AND ura.role_code = (SELECT security_iam.current_active_role())
                      AND ura.status = 'ACTIVE'
                      AND now() <@ ura.valid_period
                      AND (
                          r.default_scope = 'INSTITUTION_WIDE'
                          OR (r.default_scope = 'SUBTREE'      AND bi_saved_questions.home_org_path <@ ou.org_path)
                          OR (r.default_scope = 'EXACT_OFFICE' AND bi_saved_questions.home_org_path =  ou.org_path)
                      )
                )
            )
        )
    );

-- Query execution audit: strict office scope + RESTRICTIVE deny-office
DROP POLICY IF EXISTS p_restrict_deny_office ON reporting.bi_query_execution_audit;
CREATE POLICY p_restrict_deny_office ON reporting.bi_query_execution_audit
    AS RESTRICTIVE FOR SELECT TO app_core_runtime
    USING (NOT (SELECT security_iam.fn_actor_denied_office(office_code)));

DROP POLICY IF EXISTS p_bi_exec_select ON reporting.bi_query_execution_audit;
CREATE POLICY p_bi_exec_select ON reporting.bi_query_execution_audit
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING (
        (SELECT security_iam.fn_current_actor_is_active())
        AND NOT (SELECT security_iam.fn_actor_denied_office(bi_query_execution_audit.office_code))
        AND EXISTS (
            SELECT 1
            FROM security_iam.user_role_assignments ura
            JOIN security_iam.roles r ON r.role_code = ura.role_code
            JOIN ref_data.offices ou ON ou.office_code = ura.scoped_office_code
            WHERE ura.user_id = (SELECT security_iam.current_actor_id())
              AND ura.role_code = (SELECT security_iam.current_active_role())
              AND ura.status = 'ACTIVE'
              AND now() <@ ura.valid_period
              AND (
                  r.default_scope = 'INSTITUTION_WIDE'
                  OR (r.default_scope = 'SUBTREE'      AND bi_query_execution_audit.home_org_path <@ ou.org_path)
                  OR (r.default_scope = 'EXACT_OFFICE' AND bi_query_execution_audit.home_org_path =  ou.org_path)
              )
        )
    );

-- Function / View grants
REVOKE ALL ON FUNCTION reporting.fn_guard_bi_semantic_dataset() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION reporting.fn_guard_bi_semantic_metric() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION reporting.fn_guard_bi_saved_question() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION reporting.fn_guard_bi_query_exec_audit() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;

REVOKE ALL ON reporting.v_ui_branch_executive_kpis FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT SELECT ON reporting.v_ui_branch_executive_kpis TO app_core_runtime, service_role, postgres;

REVOKE ALL ON reporting.v_ui_coa_tree_trilingual FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT SELECT ON reporting.v_ui_coa_tree_trilingual TO app_core_runtime, service_role, postgres;

REVOKE ALL ON reporting.v_ui_maker_checker_inbox FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT SELECT ON reporting.v_ui_maker_checker_inbox TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION reporting.fn_execute_safe_dataset_preview(TEXT, JSONB, INT) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION reporting.fn_execute_safe_dataset_preview(TEXT, JSONB, INT) TO app_core_runtime, service_role, postgres;

-- Bilingual Arabic/English table comments
COMMENT ON TABLE reporting.bi_semantic_datasets IS
    'كتالوج مصادر بيانات التحليلات الآمنة (يحظر خزائن البيانات الشخصية ويشترط security_invoker=true للعروض) | BI semantic dataset catalog with strict PII-vault ban and security_invoker enforcement.';
COMMENT ON TABLE reporting.bi_semantic_metrics IS
    'تعريف المؤشرات البنكية والشرعية القياسية المرتبطة بأعمدة محقَّقة في الكتالوج | Canonical Islamic banking & executive KPI metric definitions validated against live catalog columns.';
COMMENT ON TABLE reporting.bi_saved_questions IS
    'الاستعلامات والتقارير المحفوظة المعتمدة بأربع أعين مع فحص أمان ضد حقن SQL | 4-eyes approved parameterized saved reports guarded against unsafe SQL tokens.';
COMMENT ON TABLE reporting.bi_query_execution_audit IS
    'سجل تدقيق غير قابل للتعديل لكل تنفيذ استعلام تحليلي مع الفرع والدور وعدد الصفوف | Immutable execution audit trail for BI dataset queries.';

COMMIT;
