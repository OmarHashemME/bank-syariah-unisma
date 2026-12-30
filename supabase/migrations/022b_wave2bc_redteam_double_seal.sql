-- ============================================================================
-- SLICE 022b: WAVE 2B (`021`) + WAVE 2C (`022`) RED-TEAM DOUBLE-SEAL CLOSURE
-- Closes ALL 11 verified findings from Combined Adversarial Audit `96e927e1`
--   (`2 P0 + 4 P1 + 4 P2 + 1 P3` -> targeting final pre-Odoo `SEAL`):
--   - `P0-01`: `v_ui_branch_executive_kpis` & `v_ui_maker_checker_inbox` scope & DENY OFFICE isolation
--   - `P0-02`: `fn_evaluate_decision_table` JSON null bypass, type guards, & effective date window
--   - `P1-01`: `fn_execute_safe_dataset_preview` fail-closed `allowed_roles` + `party` PII/FORCE RLS guard
--   - `P1-02`: Collateral shortfall 4-eyes/amount cure, same-office check, & single active/liquidation uniqueness
--   - `P1-03`: Multi-partner co-financing `bank_share_bps` reconciliation, FSM, immutability, & active partner gate
--   - `P1-04`: *Mu'sir* hardship protection on direct `INSERT` & single-`UPDATE` flip
--   - `P2-01`: Safe preview `IS NULL`/`IS NOT NULL` semantics, published saved-question freeze, & deny-office policy
--   - `P2-02`: Decision-graph unique node IDs, dangling-edge ban, depth-128 fail-closed, & post-publish freeze
--   - `P2-03`: PTP open-case / `PARTIALLY_KEPT` / terminal freeze, business-date `closed_date`, & waterfall contract check
--   - `P2-04`: Independent `p_batch_id` validation when `p_line_id IS NOT NULL` + symmetric WAC zero-cost guard
--   - `P3-01`: Shortfall quote currency match, active staff checks, active partner & `HO-00` draft rule policies
--
-- Table budget: ZERO new base tables (`278` base tables, `18` schemas, `platform_ops = 16` unchanged).
-- Acyclic DAG law: `accounting` FKs ONLY to `('accounting','ref_data')`; `collateral` ZERO FKs to `financing`/`accounting`.
-- Terminology law: Account `262100` is ALWAYS `صندوق الأموال الخيرية (Dana Kebajikan)`.
-- ============================================================================

BEGIN;
SET LOCAL search_path = reporting, product_factory, collateral, financing, accounting, security_iam, ref_data, market_intel, extensions, public, pg_catalog;

-- ============================================================================
-- SECTION 1: [P0-01 + P1-01 + P3-01c] SHARED IAM SCOPE HELPERS
-- ============================================================================

CREATE OR REPLACE FUNCTION security_iam.fn_actor_has_active_role(p_role_code TEXT)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = security_iam, pg_catalog
AS $$
    SELECT CASE
        WHEN security_iam.current_actor_id() IS NULL
          OR NULLIF(btrim(p_role_code), '') IS NULL THEN FALSE
        ELSE EXISTS (
            SELECT 1
            FROM security_iam.user_role_assignments ura
            WHERE ura.user_id = security_iam.current_actor_id()
              AND ura.role_code = btrim(p_role_code)
              AND ura.status = 'ACTIVE'
              AND now() <@ ura.valid_period
        )
    END;
$$;

CREATE OR REPLACE FUNCTION security_iam.fn_actor_can_access_office(p_office_code TEXT)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = security_iam, ref_data, extensions, pg_catalog
AS $$
    SELECT CASE
        WHEN p_office_code IS NULL THEN FALSE
        WHEN NOT security_iam.fn_current_actor_is_active() THEN FALSE
        WHEN security_iam.fn_actor_denied_office(p_office_code) THEN FALSE
        ELSE EXISTS (
            SELECT 1
            FROM security_iam.user_role_assignments ura
            JOIN security_iam.roles r ON r.role_code = ura.role_code
            JOIN ref_data.offices ou ON ou.office_code = ura.scoped_office_code
            JOIN ref_data.offices ot ON ot.office_code = p_office_code
            WHERE ura.user_id = security_iam.current_actor_id()
              AND ura.role_code = security_iam.current_active_role()
              AND ura.status = 'ACTIVE'
              AND now() <@ ura.valid_period
              AND (
                  r.default_scope = 'INSTITUTION_WIDE'
                  OR (r.default_scope = 'SUBTREE'      AND ot.org_path <@ ou.org_path)
                  OR (r.default_scope = 'EXACT_OFFICE' AND ot.org_path =  ou.org_path)
              )
        )
    END;
$$;

CREATE OR REPLACE FUNCTION accounting.fn_gl_batch_inbox_visible(p_batch_id BIGINT)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = accounting, security_iam, ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_line_cnt INT;
    v_all_ok   BOOLEAN;
BEGIN
    SELECT COUNT(*)::int,
           BOOL_AND(security_iam.fn_actor_can_access_office(l.office_code))
    INTO v_line_cnt, v_all_ok
    FROM accounting.gl_journal_lines l
    WHERE l.batch_id = p_batch_id;

    IF v_line_cnt = 0 THEN
        RETURN security_iam.fn_actor_can_access_office('HO-00');
    END IF;
    RETURN COALESCE(v_all_ok, FALSE);
END;
$$;

-- [P0-01] Scope-filtered `reporting.v_ui_branch_executive_kpis`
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
) sf ON sf.office_code = o.office_code
WHERE current_user IN ('postgres', 'service_role')
   OR (
       (SELECT security_iam.fn_current_actor_is_active())
       AND NOT (SELECT security_iam.fn_actor_denied_office(o.office_code))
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
                 OR (r.default_scope = 'SUBTREE'      AND o.org_path <@ ou.org_path)
                 OR (r.default_scope = 'EXACT_OFFICE' AND o.org_path =  ou.org_path)
             )
       )
   );

-- [P0-01] Scope-filtered `reporting.v_ui_maker_checker_inbox`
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
  AND (
      current_user IN ('postgres', 'service_role')
      OR accounting.fn_gl_batch_inbox_visible(b.batch_id)
  )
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
  AND (
      current_user IN ('postgres', 'service_role')
      OR (SELECT security_iam.fn_actor_can_access_office('HO-00'))
  )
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
-- SECTION 2: [P0-02 + P2-02] DECISION RULE GUARD & EVALUATOR HARDENING
-- ============================================================================

CREATE OR REPLACE FUNCTION product_factory.fn_guard_decision_rule_version()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = product_factory, pg_catalog
AS $$
DECLARE
    v_input_cnt     INT;
    v_node_cnt      INT;
    v_uniq_node_cnt INT;
    v_has_cycle     BOOLEAN;
    v_hit_depth     BOOLEAN;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: deleting decision_rule_versions is forbidden; retire or supersede instead.';
    END IF;

    NEW.rule_code := btrim(NEW.rule_code);
    NEW.maker_id  := btrim(NEW.maker_id);
    IF NEW.checker_id IS NOT NULL THEN
        NEW.checker_id := btrim(NEW.checker_id);
        IF NEW.checker_id = NEW.maker_id THEN
            RAISE EXCEPTION 'DECISION_RULE_4EYES_REQUIRED: maker_id and checker_id must be distinct after trimming.'
                USING ERRCODE = '23514';
        END IF;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF OLD.status <> 'DRAFT' THEN
            IF NEW.rule_code IS DISTINCT FROM OLD.rule_code
               OR NEW.version_no IS DISTINCT FROM OLD.version_no
               OR NEW.jurisdiction_code IS DISTINCT FROM OLD.jurisdiction_code
               OR NEW.rule_domain IS DISTINCT FROM OLD.rule_domain
               OR NEW.sharia_impact IS DISTINCT FROM OLD.sharia_impact
               OR NEW.dps_fatwa_doc_id IS DISTINCT FROM OLD.dps_fatwa_doc_id
               OR NEW.graph_json IS DISTINCT FROM OLD.graph_json
               OR NEW.content_sha256 IS DISTINCT FROM OLD.content_sha256
               OR NEW.maker_id IS DISTINCT FROM OLD.maker_id
               OR NEW.checker_id IS DISTINCT FROM OLD.checker_id
               OR NEW.published_at IS DISTINCT FROM OLD.published_at
               OR NEW.effective_from IS DISTINCT FROM OLD.effective_from
               OR (NEW.effective_to IS NOT NULL AND OLD.effective_from IS NOT NULL AND NEW.effective_to < OLD.effective_from) THEN
                RAISE EXCEPTION 'DECISION_RULE_IMMUTABLE: rule_version_id % in status % cannot alter definition or approval fields.', OLD.rule_version_id, OLD.status;
            END IF;
        END IF;

        IF NEW.status IS DISTINCT FROM OLD.status THEN
            IF NOT (
                (OLD.status = 'DRAFT'      AND NEW.status IN ('PUBLISHED','RETIRED'))
                OR (OLD.status = 'PUBLISHED'  AND NEW.status IN ('SUPERSEDED','RETIRED'))
                OR (OLD.status = 'SUPERSEDED' AND NEW.status = 'RETIRED')
            ) THEN
                RAISE EXCEPTION 'INVALID_DECISION_RULE_TRANSITION: cannot move from % to %.', OLD.status, NEW.status;
            END IF;
        END IF;

        IF OLD.status = 'DRAFT' AND NEW.status = 'PUBLISHED' THEN
            NEW.published_at := clock_timestamp();
        END IF;
    END IF;

    -- Validate graph_json envelope, unique node IDs, non-dangling edges, & cycle/depth guard
    IF TG_OP = 'INSERT' OR OLD.status = 'DRAFT' THEN
        IF jsonb_typeof(NEW.graph_json) <> 'object'
           OR jsonb_typeof(NEW.graph_json->'nodes') <> 'array'
           OR jsonb_typeof(NEW.graph_json->'edges') <> 'array' THEN
            RAISE EXCEPTION 'DECISION_GRAPH_INVALID_SHAPE: graph_json requires nodes[] and edges[] arrays.';
        END IF;

        SELECT COUNT(*)::int,
               COUNT(DISTINCT NULLIF(btrim(n->>'id'), ''))::int
        INTO v_node_cnt, v_uniq_node_cnt
        FROM jsonb_array_elements(NEW.graph_json->'nodes') n;

        IF v_uniq_node_cnt <> v_node_cnt THEN
            RAISE EXCEPTION 'DECISION_GRAPH_INVALID_NODE_IDS: every node must have a unique non-empty id.';
        END IF;

        SELECT COUNT(*)::int INTO v_input_cnt
        FROM jsonb_array_elements(NEW.graph_json->'nodes') n
        WHERE n->>'type' = 'inputNode';

        IF v_input_cnt <> 1 THEN
            RAISE EXCEPTION 'DECISION_GRAPH_INVALID_INPUT_COUNT: graph must contain exactly 1 inputNode (found %).', v_input_cnt;
        END IF;

        IF EXISTS (
            SELECT 1
            FROM jsonb_array_elements(NEW.graph_json->'edges') e
            WHERE NULLIF(btrim(e->>'sourceId'), '') IS NULL
               OR NULLIF(btrim(e->>'targetId'), '') IS NULL
               OR NOT EXISTS (
                   SELECT 1 FROM jsonb_array_elements(NEW.graph_json->'nodes') ns
                   WHERE btrim(ns->>'id') = btrim(e->>'sourceId')
               )
               OR NOT EXISTS (
                   SELECT 1 FROM jsonb_array_elements(NEW.graph_json->'nodes') nt
                   WHERE btrim(nt->>'id') = btrim(e->>'targetId')
               )
        ) THEN
            RAISE EXCEPTION 'DECISION_GRAPH_DANGLING_EDGE: every edge must reference existing non-empty node ids.';
        END IF;

        WITH RECURSIVE edge_list AS (
            SELECT btrim(e->>'sourceId') AS src, btrim(e->>'targetId') AS dst
            FROM jsonb_array_elements(NEW.graph_json->'edges') e
        ),
        walk AS (
            SELECT src, dst, ARRAY[src, dst] AS path, (src = dst) AS is_cycle
            FROM edge_list
            UNION ALL
            SELECT w.src, e.dst, w.path || e.dst, (e.dst = ANY(w.path))
            FROM walk w
            JOIN edge_list e ON e.src = w.dst
            WHERE NOT w.is_cycle AND array_length(w.path, 1) < 128
        )
        SELECT EXISTS (SELECT 1 FROM walk WHERE is_cycle),
               EXISTS (SELECT 1 FROM walk WHERE NOT is_cycle AND array_length(path, 1) >= 128)
        INTO v_has_cycle, v_hit_depth;

        IF v_has_cycle THEN
            RAISE EXCEPTION 'DECISION_GRAPH_CYCLIC: decision graph for rule % v% contains a cycle.', NEW.rule_code, NEW.version_no;
        END IF;
        IF v_hit_depth THEN
            RAISE EXCEPTION 'DECISION_GRAPH_MAX_DEPTH_OR_CYCLE: decision graph for rule % v% exceeds max safe depth 128.', NEW.rule_code, NEW.version_no;
        END IF;

        NEW.content_sha256 := encode(pg_catalog.sha256(convert_to(NEW.graph_json::text, 'UTF8')), 'hex');
    END IF;

    IF TG_OP = 'INSERT' AND NEW.status = 'PUBLISHED' AND NEW.published_at IS NULL THEN
        NEW.published_at := clock_timestamp();
    END IF;

    NEW.updated_at := clock_timestamp();
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION product_factory.fn_evaluate_decision_table(
    p_rule_code         TEXT,
    p_jurisdiction_code TEXT,
    p_office_code       TEXT,
    p_entity_schema     TEXT,
    p_entity_ref_id     TEXT,
    p_input_payload     JSONB,
    p_evaluated_by      TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = product_factory, ref_data, pg_catalog
AS $$
DECLARE
    v_start       TIMESTAMPTZ := clock_timestamp();
    v_b_date      DATE;
    v_rv          RECORD;
    v_table       JSONB;
    v_hit_policy  TEXT;
    v_rule        JSONB;
    v_cond_key    TEXT;
    v_cond        JSONB;
    v_op          TEXT;
    v_expected    JSONB;
    v_actual      JSONB;
    v_matched     BOOLEAN;
    v_rule_id     TEXT;
    v_matched_ids TEXT[] := ARRAY[]::TEXT[];
    v_outputs     JSONB := '[]'::jsonb;
    v_final_out   JSONB := 'null'::jsonb;
    v_trace_id    UUID;
    v_latency_us  INT;
BEGIN
    IF p_input_payload IS NULL OR jsonb_typeof(p_input_payload) <> 'object' THEN
        RAISE EXCEPTION 'DECISION_INVALID_INPUT_PAYLOAD: p_input_payload must be a non-null JSON object.';
    END IF;

    SELECT * INTO v_rv
    FROM product_factory.decision_rule_versions
    WHERE rule_code = btrim(p_rule_code)
      AND jurisdiction_code = p_jurisdiction_code
      AND status = 'PUBLISHED'
    LIMIT 1;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'DECISION_RULE_NOT_FOUND: no PUBLISHED version for rule % in %.', p_rule_code, p_jurisdiction_code;
    END IF;

    v_b_date := ref_data.fn_current_business_date(p_jurisdiction_code);
    IF v_rv.effective_from IS NULL
       OR v_rv.effective_from > v_b_date
       OR (v_rv.effective_to IS NOT NULL AND v_rv.effective_to < v_b_date) THEN
        RAISE EXCEPTION 'DECISION_RULE_NOT_EFFECTIVE: rule % v% (valid %..%) is not effective on business date %.',
            v_rv.rule_code, v_rv.version_no, v_rv.effective_from, v_rv.effective_to, v_b_date;
    END IF;

    SELECT n INTO v_table
    FROM jsonb_array_elements(v_rv.graph_json->'nodes') n
    WHERE n->>'type' = 'decisionTableNode'
    LIMIT 1;

    IF v_table IS NULL OR jsonb_typeof(v_table->'content'->'rules') <> 'array' THEN
        RAISE EXCEPTION 'DECISION_TABLE_NOT_FOUND: rule % v% has no decisionTableNode with content.rules[].',
            v_rv.rule_code, v_rv.version_no;
    END IF;

    v_hit_policy := LOWER(COALESCE(v_table->'content'->>'hitPolicy', 'first'));
    IF v_hit_policy NOT IN ('first', 'collect') THEN
        RAISE EXCEPTION 'UNSUPPORTED_HIT_POLICY: % (expected first or collect).', v_hit_policy;
    END IF;

    FOR v_rule IN SELECT * FROM jsonb_array_elements(v_table->'content'->'rules')
    LOOP
        v_matched := TRUE;
        v_rule_id := COALESCE(v_rule->>'id', 'unnamed');

        IF jsonb_typeof(v_rule->'when') = 'object' THEN
            FOR v_cond_key, v_cond IN SELECT key, value FROM jsonb_each(v_rule->'when')
            LOOP
                CONTINUE WHEN v_cond IS NULL OR jsonb_typeof(v_cond) = 'null';
                v_actual   := p_input_payload->v_cond_key;
                v_op       := LOWER(COALESCE(v_cond->>'op', '='));
                v_expected := v_cond->'value';

                IF v_op IN ('>', '>=', '<', '<=') THEN
                    IF v_expected IS NULL OR jsonb_typeof(v_expected) <> 'number' THEN
                        RAISE EXCEPTION 'DECISION_RULE_INVALID_NUMERIC_LITERAL: rule % key % requires numeric expected value.', v_rule_id, v_cond_key;
                    END IF;
                    IF v_actual IS NULL OR jsonb_typeof(v_actual) <> 'number' THEN
                        v_matched := FALSE;
                    ELSIF v_op = '>' THEN
                        v_matched := ((v_actual#>>'{}')::numeric > (v_expected#>>'{}')::numeric);
                    ELSIF v_op = '>=' THEN
                        v_matched := ((v_actual#>>'{}')::numeric >= (v_expected#>>'{}')::numeric);
                    ELSIF v_op = '<' THEN
                        v_matched := ((v_actual#>>'{}')::numeric < (v_expected#>>'{}')::numeric);
                    ELSE
                        v_matched := ((v_actual#>>'{}')::numeric <= (v_expected#>>'{}')::numeric);
                    END IF;
                ELSIF v_op = 'in' THEN
                    IF v_expected IS NULL OR jsonb_typeof(v_expected) <> 'array' THEN
                        RAISE EXCEPTION 'DECISION_RULE_INVALID_IN_ARRAY: rule % key % requires array expected value.', v_rule_id, v_cond_key;
                    END IF;
                    IF v_actual IS NULL OR jsonb_typeof(v_actual) = 'null' THEN
                        v_matched := FALSE;
                    ELSE
                        v_matched := EXISTS (
                            SELECT 1 FROM jsonb_array_elements(v_expected) elem WHERE elem = v_actual
                        );
                    END IF;
                ELSIF v_op = '=' THEN
                    IF v_actual IS NULL OR jsonb_typeof(v_actual) = 'null' THEN
                        v_matched := FALSE;
                    ELSE
                        v_matched := (v_actual = v_expected);
                    END IF;
                ELSIF v_op = '!=' THEN
                    IF v_actual IS NULL OR jsonb_typeof(v_actual) = 'null' THEN
                        v_matched := FALSE;
                    ELSE
                        v_matched := (v_actual <> v_expected);
                    END IF;
                ELSE
                    RAISE EXCEPTION 'UNSUPPORTED_OPERATOR: operator % in rule %.', v_op, v_rule_id;
                END IF;

                v_matched := COALESCE(v_matched, FALSE);
                EXIT WHEN NOT v_matched;
            END LOOP;
        END IF;

        IF v_matched THEN
            v_matched_ids := array_append(v_matched_ids, v_rule_id);
            v_outputs     := v_outputs || jsonb_build_array(COALESCE(v_rule->'then', '{}'::jsonb));
            IF v_hit_policy = 'first' THEN
                EXIT;
            END IF;
        END IF;
    END LOOP;

    IF v_hit_policy = 'first' THEN
        v_final_out := CASE WHEN array_length(v_matched_ids, 1) > 0 THEN v_outputs->0 ELSE 'null'::jsonb END;
    ELSE
        v_final_out := v_outputs;
    END IF;

    v_latency_us := GREATEST(0, (EXTRACT(EPOCH FROM (clock_timestamp() - v_start)) * 1000000)::int);

    INSERT INTO product_factory.decision_evaluation_traces (
        rule_version_id, office_code, entity_schema, entity_ref_id,
        execution_engine, input_payload, input_sha256, output_payload,
        matched_rule_ids, trace_nodes, latency_us, evaluated_by
    ) VALUES (
        v_rv.rule_version_id, p_office_code, p_entity_schema, p_entity_ref_id,
        'PG_NATIVE_TABLE', p_input_payload, repeat('0', 64), v_final_out,
        v_matched_ids,
        jsonb_build_array(jsonb_build_object(
            'node_id', v_table->>'id',
            'hit_policy', v_hit_policy,
            'matched_rule_ids', v_matched_ids
        )),
        v_latency_us, p_evaluated_by
    ) RETURNING trace_id INTO v_trace_id;

    RETURN jsonb_build_object(
        'trace_id', v_trace_id,
        'rule_version_id', v_rv.rule_version_id,
        'rule_code', v_rv.rule_code,
        'version_no', v_rv.version_no,
        'hit_policy', v_hit_policy,
        'matched_rule_ids', v_matched_ids,
        'output', v_final_out
    );
END;
$$;

-- ============================================================================
-- SECTION 3: [P1-01 + P2-01] BI SEMANTIC GUARD, SAVED QUESTION FREEZE,
--            & SAFE PREVIEW HARDENING
-- ============================================================================

CREATE OR REPLACE FUNCTION reporting.fn_guard_bi_semantic_dataset()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = reporting, pg_catalog
AS $$
DECLARE
    v_rel_kind  CHAR;
    v_rel_opts  TEXT[];
    v_rls       BOOLEAN;
    v_force_rls BOOLEAN;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: deleting bi_semantic_datasets is forbidden; set is_active = FALSE.';
    END IF;

    NEW.source_schema   := lower(btrim(NEW.source_schema));
    NEW.source_relation := lower(btrim(NEW.source_relation));

    IF NEW.source_relation ILIKE '%pii_vault%'
       OR NEW.source_relation IN (
           'app_users','staff_pii_vault','party_pii_vault','party_family_pii_vault',
           'party_pii_access_audit','party_addresses','party_family_members'
       ) THEN
        RAISE EXCEPTION 'BI_PII_VAULT_FORBIDDEN: table %.% is strictly excluded from BI semantic datasets.',
            NEW.source_schema, NEW.source_relation;
    END IF;

    IF NEW.source_relation IN ('party_identifiers','party_corporate_profiles')
       AND NEW.pii_exposure_tier <> 'MASKED_ONLY' THEN
        RAISE EXCEPTION 'BI_PII_MASKING_REQUIRED: table %.% requires pii_exposure_tier = MASKED_ONLY.',
            NEW.source_schema, NEW.source_relation;
    END IF;

    IF NEW.source_schema NOT IN (
        'reporting','ref_data','accounting','financing','funding','collateral',
        'product_factory','social_finance','bullion','treasury','market_intel',
        'cash_payment','trade_asset','origination','party'
    ) THEN
        RAISE EXCEPTION 'BI_SCHEMA_FORBIDDEN: schema % is not whitelisted for BI semantic datasets.', NEW.source_schema;
    END IF;

    SELECT c.relkind, c.reloptions, c.relrowsecurity, c.relforcerowsecurity
    INTO v_rel_kind, v_rel_opts, v_rls, v_force_rls
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = NEW.source_schema
      AND c.relname = NEW.source_relation
      AND c.relkind IN ('r', 'v', 'p');

    IF NOT FOUND THEN
        RAISE EXCEPTION 'BI_RELATION_NOT_FOUND: %.% does not exist.', NEW.source_schema, NEW.source_relation;
    END IF;

    IF v_rel_kind IN ('r', 'p') AND NOT (COALESCE(v_rls, FALSE) AND COALESCE(v_force_rls, FALSE)) THEN
        RAISE EXCEPTION 'BI_TABLE_REQUIRES_FORCE_RLS: base table %.% must enable and force RLS.',
            NEW.source_schema, NEW.source_relation;
    END IF;

    IF v_rel_kind = 'v' AND NOT EXISTS (
        SELECT 1
        FROM unnest(COALESCE(v_rel_opts, ARRAY[]::text[])) opt
        WHERE lower(btrim(opt)) IN ('security_invoker=true', 'security_invoker=on', 'security_invoker=1')
    ) THEN
        RAISE EXCEPTION 'BI_VIEW_REQUIRES_SECURITY_INVOKER: view %.% must declare security_invoker=true.',
            NEW.source_schema, NEW.source_relation;
    END IF;

    NEW.updated_at := clock_timestamp();
    RETURN NEW;
END;
$$;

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

    IF TG_OP = 'UPDATE' AND OLD.is_published = TRUE THEN
        IF NEW.question_code IS DISTINCT FROM OLD.question_code
           OR NEW.dataset_id IS DISTINCT FROM OLD.dataset_id
           OR NEW.jurisdiction_code IS DISTINCT FROM OLD.jurisdiction_code
           OR NEW.office_code IS DISTINCT FROM OLD.office_code
           OR NEW.query_ast_json IS DISTINCT FROM OLD.query_ast_json
           OR NEW.parameter_schema_json IS DISTINCT FROM OLD.parameter_schema_json
           OR NEW.maker_id IS DISTINCT FROM OLD.maker_id
           OR NEW.checker_id IS DISTINCT FROM OLD.checker_id THEN
            RAISE EXCEPTION 'BI_QUESTION_IMMUTABLE_PUBLISHED: published question % cannot alter definition or approval fields; create a new question.',
                OLD.question_code;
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

DROP POLICY IF EXISTS p_restrict_deny_office ON reporting.bi_saved_questions;
CREATE POLICY p_restrict_deny_office ON reporting.bi_saved_questions
    AS RESTRICTIVE FOR SELECT TO app_core_runtime
    USING (office_code IS NULL OR NOT (SELECT security_iam.fn_actor_denied_office(office_code)));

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
    v_val_json   JSONB;
    v_val_txt    TEXT;
    v_sql        TEXT;
    v_rows       JSONB;
BEGIN
    SELECT * INTO v_ds
    FROM reporting.bi_semantic_datasets
    WHERE dataset_code = btrim(p_dataset_code) AND is_active = TRUE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'BI_DATASET_NOT_FOUND: dataset_code % does not exist or is inactive.', p_dataset_code;
    END IF;

    v_role := NULLIF(btrim(security_iam.current_active_role()), '');
    IF v_ds.allowed_roles IS NOT NULL
       AND array_length(v_ds.allowed_roles, 1) > 0
       AND current_user NOT IN ('postgres', 'service_role') THEN
        IF v_role IS NULL
           OR NOT (v_role = ANY(v_ds.allowed_roles))
           OR NOT security_iam.fn_actor_has_active_role(v_role) THEN
            RAISE EXCEPTION 'BI_ROLE_DENIED: role % cannot query dataset %.', COALESCE(v_role, 'NONE'), p_dataset_code;
        END IF;
    END IF;

    v_capped    := (COALESCE(p_limit, 100) > v_ds.default_row_limit);
    v_eff_limit := LEAST(GREATEST(COALESCE(p_limit, 100), 1), v_ds.default_row_limit);

    IF p_filters IS NOT NULL AND jsonb_typeof(p_filters) <> 'array' THEN
        RAISE EXCEPTION 'BI_INVALID_FILTERS: p_filters must be a JSON array.';
    END IF;

    IF p_filters IS NOT NULL THEN
        FOR v_flt IN SELECT * FROM jsonb_array_elements(p_filters)
        LOOP
            IF jsonb_typeof(v_flt) <> 'object' THEN
                RAISE EXCEPTION 'BI_INVALID_FILTERS: each filter entry must be a JSON object.';
            END IF;

            v_col := v_flt->>'column';
            v_op  := v_flt->>'op';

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

            IF NOT (v_flt ? 'value') OR jsonb_typeof(v_flt->'value') = 'null' THEN
                IF v_op = '=' THEN
                    v_where_sql := v_where_sql || format(' AND %I IS NULL', v_col);
                ELSIF v_op = '!=' THEN
                    v_where_sql := v_where_sql || format(' AND %I IS NOT NULL', v_col);
                ELSE
                    RAISE EXCEPTION 'BI_INVALID_FILTER_NULL_OP: operator % cannot compare against NULL on column %.', v_op, v_col;
                END IF;
            ELSE
                v_val_json := v_flt->'value';
                IF jsonb_typeof(v_val_json) IN ('object', 'array') THEN
                    RAISE EXCEPTION 'BI_INVALID_FILTER_VALUE: filter value for column % must be a scalar.', v_col;
                END IF;
                v_val_txt := v_val_json #>> '{}';
                v_where_sql := v_where_sql || format(' AND %I %s %L', v_col, v_op, v_val_txt);
            END IF;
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
-- SECTION 4: [P1-02 + P3-01a] COLLATERAL SHORTFALL & LIQUIDATION HARDENING
-- ============================================================================

ALTER TABLE collateral.collateral_shortfalls
    DROP CONSTRAINT IF EXISTS chk_cs_cured_amounts;
ALTER TABLE collateral.collateral_shortfalls
    ADD CONSTRAINT chk_cs_cured_amounts CHECK (
        (status <> 'CURED' OR cured_amount_minor >= shortfall_amount_minor)
        AND (status <> 'PARTIALLY_CURED' OR (cured_amount_minor > 0 AND cured_amount_minor < shortfall_amount_minor))
    );

CREATE UNIQUE INDEX IF NOT EXISTS uq_col_sf_single_active
    ON collateral.collateral_shortfalls (source_contract_ref, collateral_id)
    WHERE status IN ('OPEN', 'PARTIALLY_CURED');

CREATE UNIQUE INDEX IF NOT EXISTS uq_col_liq_single_asset
    ON collateral.collateral_liquidations (collateral_id);

CREATE OR REPLACE FUNCTION collateral.fn_guard_collateral_shortfall()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = collateral, financing, ref_data, market_intel, pg_catalog
AS $$
DECLARE
    v_cnt        RECORD;
    v_ca         RECORD;
    v_pq         RECORD;
    v_has_links  BOOLEAN;
    v_linked_ok  BOOLEAN;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: deleting collateral_shortfalls is forbidden.';
    END IF;

    NEW.maker_id := btrim(NEW.maker_id);
    IF NEW.checker_id IS NOT NULL THEN
        NEW.checker_id := btrim(NEW.checker_id);
        IF NEW.checker_id = NEW.maker_id THEN
            RAISE EXCEPTION 'SHORTFALL_4EYES_REQUIRED: maker_id and checker_id must be distinct.'
                USING ERRCODE = '23514';
        END IF;
    END IF;

    IF TG_OP = 'INSERT' THEN
        SELECT o.org_path INTO NEW.home_org_path
        FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', NEW.office_code;
        END IF;

        SELECT c.office_code, c.currency_code, c.customer_party_id
        INTO v_cnt
        FROM financing.contracts c WHERE c.contract_id = NEW.source_contract_ref;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'CONTRACT_NOT_FOUND: source_contract_ref % does not exist in financing.contracts.', NEW.source_contract_ref;
        END IF;

        IF v_cnt.office_code <> NEW.office_code OR v_cnt.currency_code <> NEW.currency_code THEN
            RAISE EXCEPTION 'CONTRACT_COLLATERAL_SCOPE_MISMATCH: shortfall (% / %) must match contract (% / %).',
                NEW.office_code, NEW.currency_code, v_cnt.office_code, v_cnt.currency_code;
        END IF;

        SELECT ca.office_code, ca.currency_code, ca.owner_party_id, ca.status
        INTO v_ca
        FROM collateral.collateral_assets ca
        WHERE ca.collateral_id = NEW.collateral_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'COLLATERAL_NOT_FOUND: collateral_id % does not exist.', NEW.collateral_id;
        END IF;
        IF v_ca.currency_code <> NEW.currency_code THEN
            RAISE EXCEPTION 'CONTRACT_COLLATERAL_CURRENCY_MISMATCH: collateral currency % <> shortfall currency %.',
                v_ca.currency_code, NEW.currency_code;
        END IF;
        IF v_ca.status IN ('LIQUIDATED', 'RELEASED') THEN
            RAISE EXCEPTION 'COLLATERAL_NOT_ACTIVE: collateral % in status % cannot be linked to a new shortfall.',
                NEW.collateral_id, v_ca.status;
        END IF;

        SELECT EXISTS (
            SELECT 1 FROM financing.contract_collateral_links l
            WHERE l.contract_id = NEW.source_contract_ref AND l.collateral_id = NEW.collateral_id AND l.status = 'ACTIVE'
        ), EXISTS (
            SELECT 1 FROM financing.contract_collateral_links l2
            WHERE l2.contract_id = NEW.source_contract_ref AND l2.status = 'ACTIVE'
        )
        INTO v_linked_ok, v_has_links;

        IF NOT v_linked_ok THEN
            IF v_has_links OR v_ca.office_code <> v_cnt.office_code OR v_ca.owner_party_id <> v_cnt.customer_party_id THEN
                RAISE EXCEPTION 'CONTRACT_COLLATERAL_SCOPE_MISMATCH: collateral % is not validly linked or owned for contract %.',
                    NEW.collateral_id, NEW.source_contract_ref;
            END IF;
        END IF;

        IF NEW.price_quote_id IS NOT NULL THEN
            SELECT source_code, quote_currency_code
            INTO v_pq
            FROM market_intel.price_quotes WHERE quote_id = NEW.price_quote_id;
            IF NOT FOUND THEN
                RAISE EXCEPTION 'PRICE_QUOTE_NOT_FOUND: quote_id % missing.', NEW.price_quote_id;
            END IF;
            IF NOT market_intel.fn_source_allowed_for_runtime(v_pq.source_code) THEN
                RAISE EXCEPTION 'PRICE_QUOTE_UNTRUSTED: source % is inactive or DEMO_SYNTHETIC.', v_pq.source_code;
            END IF;
            IF v_pq.quote_currency_code <> NEW.currency_code THEN
                RAISE EXCEPTION 'PRICE_QUOTE_CURRENCY_MISMATCH: quote currency % <> shortfall currency %.',
                    v_pq.quote_currency_code, NEW.currency_code;
            END IF;
        END IF;
    ELSE
        IF NEW.source_contract_ref <> OLD.source_contract_ref
           OR NEW.collateral_id <> OLD.collateral_id
           OR NEW.office_code <> OLD.office_code
           OR NEW.currency_code <> OLD.currency_code
           OR NEW.required_collateral_minor <> OLD.required_collateral_minor
           OR NEW.collateral_market_value_minor <> OLD.collateral_market_value_minor THEN
            RAISE EXCEPTION 'SHORTFALL_IMMUTABLE_CORE: core valuation fields cannot be edited.';
        END IF;
        IF NEW.status IS DISTINCT FROM OLD.status THEN
            IF NOT (
                (OLD.status = 'OPEN' AND NEW.status IN ('PARTIALLY_CURED','CURED','ESCALATED_TO_LIQUIDATION','WAIVED'))
                OR (OLD.status = 'PARTIALLY_CURED' AND NEW.status IN ('CURED','ESCALATED_TO_LIQUIDATION','WAIVED'))
            ) THEN
                RAISE EXCEPTION 'INVALID_SHORTFALL_TRANSITION: cannot move from % to %.', OLD.status, NEW.status;
            END IF;
        END IF;
    END IF;

    NEW.updated_at := clock_timestamp();
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION collateral.fn_guard_collateral_liquidation()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = collateral, financing, accounting, ref_data, pg_catalog
AS $$
DECLARE
    v_cnt   RECORD;
    v_ca    RECORD;
    v_sf    RECORD;
    v_batch RECORD;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: deleting collateral_liquidations is forbidden.';
    END IF;

    NEW.maker_id   := btrim(NEW.maker_id);
    NEW.checker_id := btrim(NEW.checker_id);
    IF NEW.checker_id = NEW.maker_id THEN
        RAISE EXCEPTION 'LIQUIDATION_4EYES_REQUIRED: maker_id and checker_id must be distinct.'
            USING ERRCODE = '23514';
    END IF;

    IF TG_OP = 'INSERT' THEN
        SELECT o.org_path INTO NEW.home_org_path
        FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', NEW.office_code;
        END IF;

        SELECT office_code, currency_code INTO v_cnt
        FROM financing.contracts WHERE contract_id = NEW.source_contract_ref;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'CONTRACT_NOT_FOUND: source_contract_ref % does not exist.', NEW.source_contract_ref;
        END IF;
        IF v_cnt.office_code <> NEW.office_code OR v_cnt.currency_code <> NEW.currency_code THEN
            RAISE EXCEPTION 'LIQUIDATION_SCOPE_MISMATCH: liquidation (% / %) must match contract (% / %).',
                NEW.office_code, NEW.currency_code, v_cnt.office_code, v_cnt.currency_code;
        END IF;

        SELECT office_code, currency_code, status INTO v_ca
        FROM collateral.collateral_assets WHERE collateral_id = NEW.collateral_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'COLLATERAL_NOT_FOUND: collateral_id % does not exist.', NEW.collateral_id;
        END IF;
        IF v_ca.office_code <> NEW.office_code OR v_ca.currency_code <> NEW.currency_code THEN
            RAISE EXCEPTION 'LIQUIDATION_COLLATERAL_SCOPE_MISMATCH: collateral (% / %) must match liquidation (% / %).',
                v_ca.office_code, v_ca.currency_code, NEW.office_code, NEW.currency_code;
        END IF;
        IF v_ca.status IN ('LIQUIDATED', 'RELEASED') THEN
            RAISE EXCEPTION 'COLLATERAL_NOT_ACTIVE: collateral % in status % cannot be liquidated.',
                NEW.collateral_id, v_ca.status;
        END IF;

        IF NEW.shortfall_id IS NOT NULL THEN
            SELECT source_contract_ref, collateral_id INTO v_sf
            FROM collateral.collateral_shortfalls WHERE shortfall_id = NEW.shortfall_id;
            IF NOT FOUND
               OR v_sf.source_contract_ref <> NEW.source_contract_ref
               OR v_sf.collateral_id <> NEW.collateral_id THEN
                RAISE EXCEPTION 'LIQUIDATION_SHORTFALL_MISMATCH: shortfall_id % does not match (contract, collateral).',
                    NEW.shortfall_id;
            END IF;
        END IF;

        IF NEW.gl_batch_ref IS NOT NULL THEN
            SELECT status, ledger_code INTO v_batch
            FROM accounting.gl_journal_batches WHERE batch_id = NEW.gl_batch_ref;
            IF NOT FOUND OR v_batch.status <> 'POSTED' OR v_batch.ledger_code <> 'BASE_0L' THEN
                RAISE EXCEPTION 'LIQUIDATION_GL_BATCH_INVALID: gl_batch_ref % must be POSTED on BASE_0L.', NEW.gl_batch_ref;
            END IF;
        END IF;
        IF NEW.surplus_payout_status = 'RETURNED_TO_RAHIN' AND NEW.surplus_returned_at IS NULL THEN
            NEW.surplus_returned_at := clock_timestamp();
        END IF;
    ELSE
        IF NEW.source_contract_ref <> OLD.source_contract_ref
           OR NEW.collateral_id <> OLD.collateral_id
           OR NEW.shortfall_id IS DISTINCT FROM OLD.shortfall_id
           OR NEW.liquidation_date <> OLD.liquidation_date
           OR NEW.outstanding_debt_minor <> OLD.outstanding_debt_minor
           OR NEW.gross_sale_proceeds_minor <> OLD.gross_sale_proceeds_minor
           OR NEW.actual_liquidation_cost_minor <> OLD.actual_liquidation_cost_minor
           OR NEW.applied_to_debt_minor <> OLD.applied_to_debt_minor
           OR NEW.office_code <> OLD.office_code
           OR NEW.currency_code <> OLD.currency_code
           OR (OLD.gl_batch_ref IS NOT NULL AND NEW.gl_batch_ref IS DISTINCT FROM OLD.gl_batch_ref)
           OR (OLD.surplus_returned_at IS NOT NULL AND NEW.surplus_returned_at IS DISTINCT FROM OLD.surplus_returned_at) THEN
            RAISE EXCEPTION 'LIQUIDATION_IMMUTABLE_FINANCIALS: financial waterfall fields cannot be altered.';
        END IF;

        IF OLD.gl_batch_ref IS NULL AND NEW.gl_batch_ref IS NOT NULL THEN
            SELECT status, ledger_code INTO v_batch
            FROM accounting.gl_journal_batches WHERE batch_id = NEW.gl_batch_ref;
            IF NOT FOUND OR v_batch.status <> 'POSTED' OR v_batch.ledger_code <> 'BASE_0L' THEN
                RAISE EXCEPTION 'LIQUIDATION_GL_BATCH_INVALID: gl_batch_ref % must be POSTED on BASE_0L.', NEW.gl_batch_ref;
            END IF;
        END IF;

        IF NEW.surplus_payout_status IS DISTINCT FROM OLD.surplus_payout_status THEN
            IF NOT (OLD.surplus_payout_status = 'PENDING_RETURN' AND NEW.surplus_payout_status = 'RETURNED_TO_RAHIN') THEN
                RAISE EXCEPTION 'INVALID_SURPLUS_TRANSITION: cannot move from % to %.', OLD.surplus_payout_status, NEW.surplus_payout_status;
            END IF;
            NEW.surplus_returned_at := clock_timestamp();
        END IF;
    END IF;

    NEW.updated_at := clock_timestamp();
    RETURN NEW;
END;
$$;

-- ============================================================================
-- SECTION 5: [P1-03 + P2-03c] SYNDICATED CO-FINANCING RECONCILIATION & FSM
-- ============================================================================

ALTER TABLE financing.contract_cofinancing_splits
    DROP CONSTRAINT IF EXISTS chk_ccs_bps_sum;
ALTER TABLE financing.contract_cofinancing_splits
    ADD CONSTRAINT chk_ccs_bps_sum CHECK (
        bank_share_bps >= 0
        AND partner_share_bps BETWEEN 1 AND 10000
        AND bank_share_bps + partner_share_bps <= 10000
    );

CREATE OR REPLACE FUNCTION financing.fn_guard_cofinancing_split()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, pg_catalog
AS $$
DECLARE
    v_cnt        RECORD;
    v_ptn        RECORD;
    v_other_bps  INT;
    v_other_prin BIGINT;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: deleting contract_cofinancing_splits is forbidden; cancel instead.';
    END IF;

    -- Allow internal sibling `bank_share_bps` reconciliation ONLY
    IF TG_OP = 'UPDATE' AND COALESCE(current_setting('bss.cofin_sync', true), '0') = '1' THEN
        IF NEW.contract_id = OLD.contract_id
           AND NEW.partner_id = OLD.partner_id
           AND NEW.partner_share_bps = OLD.partner_share_bps
           AND NEW.partner_principal_minor = OLD.partner_principal_minor
           AND NEW.wakalah_fee_bps = OLD.wakalah_fee_bps
           AND NEW.status = OLD.status
           AND NEW.maker_id = OLD.maker_id
           AND NEW.checker_id IS NOT DISTINCT FROM OLD.checker_id THEN
            NEW.updated_at := clock_timestamp();
            RETURN NEW;
        END IF;
    END IF;

    NEW.maker_id := btrim(NEW.maker_id);
    IF NEW.checker_id IS NOT NULL THEN
        NEW.checker_id := btrim(NEW.checker_id);
        IF NEW.checker_id = NEW.maker_id THEN
            RAISE EXCEPTION 'COFIN_4EYES_REQUIRED: maker_id and checker_id must be distinct.'
                USING ERRCODE = '23514';
        END IF;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NEW.status IS DISTINCT FROM OLD.status THEN
            IF NOT (
                (OLD.status = 'DRAFT'  AND NEW.status IN ('ACTIVE','CANCELLED'))
                OR (OLD.status = 'ACTIVE' AND NEW.status IN ('SETTLED','CANCELLED'))
            ) THEN
                RAISE EXCEPTION 'INVALID_COFIN_TRANSITION: cannot move split % from % to %.',
                    OLD.split_id, OLD.status, NEW.status;
            END IF;
        END IF;

        IF OLD.status <> 'DRAFT' THEN
            IF NEW.contract_id <> OLD.contract_id
               OR NEW.partner_id <> OLD.partner_id
               OR NEW.partner_share_bps <> OLD.partner_share_bps
               OR NEW.partner_principal_minor <> OLD.partner_principal_minor
               OR NEW.wakalah_fee_bps <> OLD.wakalah_fee_bps
               OR NEW.maker_id <> OLD.maker_id
               OR NEW.checker_id IS DISTINCT FROM OLD.checker_id THEN
                RAISE EXCEPTION 'COFIN_SPLIT_IMMUTABLE: split % in status % cannot mutate terms or approval fields.',
                    OLD.split_id, OLD.status;
            END IF;
        END IF;
    END IF;

    SELECT office_code, home_org_path, currency_code, jurisdiction_code, principal_minor
    INTO v_cnt
    FROM financing.contracts
    WHERE contract_id = NEW.contract_id
    FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'CONTRACT_NOT_FOUND: contract_id % missing.', NEW.contract_id;
    END IF;

    SELECT is_active, jurisdiction_code INTO v_ptn
    FROM financing.cofinancing_partners
    WHERE partner_id = NEW.partner_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'COFIN_PARTNER_NOT_FOUND: partner_id % missing.', NEW.partner_id;
    END IF;
    IF (TG_OP = 'INSERT' OR (TG_OP = 'UPDATE' AND OLD.status = 'DRAFT' AND NEW.status = 'ACTIVE')) AND NOT v_ptn.is_active THEN
        RAISE EXCEPTION 'COFIN_PARTNER_INACTIVE: partner_id % is inactive.', NEW.partner_id;
    END IF;
    IF v_ptn.jurisdiction_code <> v_cnt.jurisdiction_code THEN
        RAISE EXCEPTION 'COFIN_JURISDICTION_MISMATCH: partner jurisdiction % <> contract jurisdiction %.',
            v_ptn.jurisdiction_code, v_cnt.jurisdiction_code;
    END IF;

    NEW.office_code   := v_cnt.office_code;
    NEW.home_org_path := v_cnt.home_org_path;
    NEW.currency_code := v_cnt.currency_code;

    IF NEW.status IN ('DRAFT', 'ACTIVE') THEN
        SELECT COALESCE(SUM(partner_share_bps), 0)::int,
               COALESCE(SUM(partner_principal_minor), 0)::bigint
        INTO v_other_bps, v_other_prin
        FROM financing.contract_cofinancing_splits
        WHERE contract_id = NEW.contract_id
          AND status IN ('DRAFT', 'ACTIVE')
          AND (TG_OP = 'INSERT' OR split_id <> OLD.split_id);

        IF (v_other_bps + NEW.partner_share_bps) > 10000 THEN
            RAISE EXCEPTION 'COFIN_SHARE_OVERFLOW: total partner share bps % + % exceeds 10000.',
                v_other_bps, NEW.partner_share_bps;
        END IF;
        IF (v_other_prin + NEW.partner_principal_minor) > v_cnt.principal_minor THEN
            RAISE EXCEPTION 'COFIN_PRINCIPAL_OVERFLOW: total partner principal % + % exceeds contract principal %.',
                v_other_prin, NEW.partner_principal_minor, v_cnt.principal_minor;
        END IF;

        NEW.bank_share_bps := 10000 - (v_other_bps + NEW.partner_share_bps);
    END IF;

    NEW.updated_at := clock_timestamp();
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION financing.fn_sync_cofinancing_bank_bps()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, pg_catalog
AS $$
DECLARE
    v_tot_bps  INT;
    v_bank_bps INT;
BEGIN
    SELECT COALESCE(SUM(partner_share_bps), 0)::int
    INTO v_tot_bps
    FROM financing.contract_cofinancing_splits
    WHERE contract_id = NEW.contract_id
      AND status IN ('DRAFT', 'ACTIVE');

    v_bank_bps := GREATEST(10000 - v_tot_bps, 0);

    PERFORM set_config('bss.cofin_sync', '1', true);
    UPDATE financing.contract_cofinancing_splits
    SET bank_share_bps = v_bank_bps
    WHERE contract_id = NEW.contract_id
      AND status IN ('DRAFT', 'ACTIVE')
      AND bank_share_bps <> v_bank_bps;
    PERFORM set_config('bss.cofin_sync', '0', true);

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_ccs_sync_bank_bps ON financing.contract_cofinancing_splits;
CREATE TRIGGER trg_ccs_sync_bank_bps
    AFTER INSERT OR UPDATE ON financing.contract_cofinancing_splits
    FOR EACH ROW
    WHEN (COALESCE(current_setting('bss.cofin_sync', true), '0') <> '1')
    EXECUTE FUNCTION financing.fn_sync_cofinancing_bank_bps();

CREATE OR REPLACE FUNCTION financing.fn_compute_cofinancing_waterfall(
    p_contract_id     UUID,
    p_collected_minor BIGINT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = financing, accounting, pg_catalog
AS $$
DECLARE
    v_legs       JSONB := '[]'::jsonb;
    v_labels     TEXT[] := ARRAY[]::TEXT[];
    v_sp         RECORD;
    v_idx        INT := 0;
    v_sum_bps    INT := 0;
    v_bank_bps   INT;
    v_result     JSONB;
BEGIN
    IF p_collected_minor IS NULL OR p_collected_minor < 0 THEN
        RAISE EXCEPTION 'INVALID_COLLECTED_AMOUNT: p_collected_minor must be >= 0.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM financing.contracts WHERE contract_id = p_contract_id) THEN
        RAISE EXCEPTION 'CONTRACT_NOT_FOUND: contract_id % does not exist.', p_contract_id;
    END IF;

    FOR v_sp IN
        SELECT s.split_id, p.partner_code, s.partner_share_bps
        FROM financing.contract_cofinancing_splits s
        JOIN financing.cofinancing_partners p ON p.partner_id = s.partner_id
        WHERE s.contract_id = p_contract_id AND s.status = 'ACTIVE'
        ORDER BY p.partner_code ASC
    LOOP
        v_idx := v_idx + 1;
        v_sum_bps := v_sum_bps + v_sp.partner_share_bps;
        v_labels := array_append(v_labels, v_sp.partner_code);
        v_legs := v_legs || jsonb_build_array(jsonb_build_object(
            'leg_no', v_idx,
            'ratio_num', v_sp.partner_share_bps,
            'ratio_denom', 10000
        ));
    END LOOP;

    IF v_sum_bps > 10000 THEN
        RAISE EXCEPTION 'COFIN_SHARE_OVERFLOW: active partner shares sum to % > 10000.', v_sum_bps;
    END IF;

    v_bank_bps := 10000 - v_sum_bps;
    IF v_bank_bps > 0 THEN
        v_idx := v_idx + 1;
        v_labels := array_append(v_labels, 'BANK_RESIDUAL');
        v_legs := v_legs || jsonb_build_array(jsonb_build_object(
            'leg_no', v_idx,
            'ratio_num', v_bank_bps,
            'ratio_denom', 10000
        ));
    END IF;

    SELECT jsonb_agg(jsonb_build_object(
        'party_label', v_labels[h.leg_no],
        'allocated_minor', h.allocated_minor
    ) ORDER BY h.leg_no ASC)
    INTO v_result
    FROM accounting.fn_allocate_rational_hamilton(p_collected_minor, v_legs) h;

    RETURN jsonb_build_object(
        'contract_id', p_contract_id,
        'collected_minor', p_collected_minor,
        'partner_share_bps_total', v_sum_bps,
        'bank_residual_bps', v_bank_bps,
        'allocations', v_result
    );
END;
$$;

-- ============================================================================
-- SECTION 6: [P1-04 + P2-03a/b + P3-01b] SHARIA COLLECTIONS & PTP HARDENING
-- ============================================================================

ALTER TABLE financing.collection_promises_to_pay
    DROP CONSTRAINT IF EXISTS chk_ptp_partial_paid;
ALTER TABLE financing.collection_promises_to_pay
    ADD CONSTRAINT chk_ptp_partial_paid CHECK (
        ptp_status <> 'PARTIALLY_KEPT'
        OR (actual_paid_minor > 0 AND actual_paid_minor < promised_amount_minor)
    );

ALTER TABLE financing.collection_cases
    DROP CONSTRAINT IF EXISTS chk_cc_closed_status_sync;
ALTER TABLE financing.collection_cases
    ADD CONSTRAINT chk_cc_closed_status_sync CHECK (
        (case_status IN ('CURED','WRITTEN_OFF','CLOSED')) = (closed_date IS NOT NULL)
    );

CREATE OR REPLACE FUNCTION financing.fn_guard_collection_case()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, ref_data, security_iam, pg_catalog
AS $$
DECLARE
    v_cnt   RECORD;
    v_st_ok BOOLEAN;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: deleting collection_cases is forbidden.';
    END IF;

    IF TG_OP = 'INSERT' THEN
        SELECT office_code, home_org_path, jurisdiction_code INTO v_cnt
        FROM financing.contracts WHERE contract_id = NEW.contract_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'CONTRACT_NOT_FOUND: contract_id % missing.', NEW.contract_id;
        END IF;
        NEW.office_code   := v_cnt.office_code;
        NEW.home_org_path := v_cnt.home_org_path;

        IF NEW.debtor_ability_class IN ('UNASSESSED', 'MUSIR_GENUINE_HARDSHIP')
           AND NEW.case_status = 'LEGAL_LIQUIDATION' THEN
            RAISE EXCEPTION 'MUSIR_HARDSHIP_REVIEW_REQUIRED: cannot insert % case directly into LEGAL_LIQUIDATION without HARDSHIP_REVIEW.',
                NEW.debtor_ability_class;
        END IF;

        IF NEW.assigned_officer_staff_id IS NOT NULL THEN
            SELECT EXISTS (
                SELECT 1 FROM security_iam.staff
                WHERE staff_id = NEW.assigned_officer_staff_id
                  AND employment_status IN ('PROBATION_L1','PROBATION_L2','ACTIVE')
            ) INTO v_st_ok;
            IF NOT v_st_ok THEN
                RAISE EXCEPTION 'COLLECTION_STAFF_INACTIVE: assigned_officer_staff_id % is not active.',
                    NEW.assigned_officer_staff_id;
            END IF;
        END IF;

        IF NEW.case_status IN ('CURED','WRITTEN_OFF','CLOSED') AND NEW.closed_date IS NULL THEN
            NEW.closed_date := GREATEST(ref_data.fn_current_business_date(v_cnt.jurisdiction_code), NEW.opened_date);
        END IF;
    ELSE
        IF NEW.contract_id <> OLD.contract_id OR NEW.opened_date <> OLD.opened_date THEN
            RAISE EXCEPTION 'COLLECTION_CASE_IMMUTABLE: contract_id and opened_date cannot be altered on case %.', OLD.case_id;
        END IF;

        IF OLD.case_status IN ('CURED','WRITTEN_OFF','CLOSED') THEN
            IF NEW.case_status <> OLD.case_status
               OR NEW.debtor_ability_class <> OLD.debtor_ability_class
               OR NEW.closed_date IS DISTINCT FROM OLD.closed_date
               OR NEW.dpd_at_open <> OLD.dpd_at_open
               OR NEW.kol_at_open <> OLD.kol_at_open
               OR NEW.assigned_officer_staff_id IS DISTINCT FROM OLD.assigned_officer_staff_id
               OR NEW.last_dunning_rule_version_id IS DISTINCT FROM OLD.last_dunning_rule_version_id THEN
                RAISE EXCEPTION 'COLLECTION_CASE_CLOSED: cannot alter terminal case % in status %.', OLD.case_id, OLD.case_status;
            END IF;
        END IF;

        IF (OLD.debtor_ability_class IN ('UNASSESSED','MUSIR_GENUINE_HARDSHIP')
            OR NEW.debtor_ability_class IN ('UNASSESSED','MUSIR_GENUINE_HARDSHIP'))
           AND NEW.case_status = 'LEGAL_LIQUIDATION'
           AND OLD.case_status <> 'HARDSHIP_REVIEW' THEN
            RAISE EXCEPTION 'MUSIR_HARDSHIP_REVIEW_REQUIRED: % cannot jump directly to LEGAL_LIQUIDATION without HARDSHIP_REVIEW.',
                OLD.debtor_ability_class;
        END IF;

        IF OLD.debtor_ability_class = 'MUSIR_GENUINE_HARDSHIP'
           AND NEW.debtor_ability_class = 'MUMATIL_WILLFUL_DELAY'
           AND (OLD.case_status <> 'HARDSHIP_REVIEW' OR NULLIF(btrim(NEW.notes), '') IS NULL) THEN
            RAISE EXCEPTION 'MUSIR_HARDSHIP_REVIEW_REQUIRED: reclassifying Mu''sir to Mumatil requires HARDSHIP_REVIEW and documented notes.';
        END IF;

        IF NEW.assigned_officer_staff_id IS NOT NULL
           AND NEW.assigned_officer_staff_id IS DISTINCT FROM OLD.assigned_officer_staff_id THEN
            SELECT EXISTS (
                SELECT 1 FROM security_iam.staff
                WHERE staff_id = NEW.assigned_officer_staff_id
                  AND employment_status IN ('PROBATION_L1','PROBATION_L2','ACTIVE')
            ) INTO v_st_ok;
            IF NOT v_st_ok THEN
                RAISE EXCEPTION 'COLLECTION_STAFF_INACTIVE: assigned_officer_staff_id % is not active.',
                    NEW.assigned_officer_staff_id;
            END IF;
        END IF;

        IF NEW.case_status IN ('CURED','WRITTEN_OFF','CLOSED') AND NEW.closed_date IS NULL THEN
            SELECT jurisdiction_code INTO v_cnt FROM financing.contracts WHERE contract_id = OLD.contract_id;
            NEW.closed_date := GREATEST(ref_data.fn_current_business_date(v_cnt.jurisdiction_code), OLD.opened_date);
        END IF;
    END IF;

    NEW.updated_at := clock_timestamp();
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION financing.fn_guard_collection_ptp()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, security_iam, pg_catalog
AS $$
DECLARE
    v_cs    RECORD;
    v_st_ok BOOLEAN;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: deleting collection_promises_to_pay is forbidden.';
    END IF;

    IF TG_OP = 'INSERT' THEN
        SELECT contract_id, office_code, home_org_path, case_status, opened_date
        INTO v_cs
        FROM financing.collection_cases WHERE case_id = NEW.case_id;
        IF NOT FOUND OR v_cs.contract_id <> NEW.contract_id THEN
            RAISE EXCEPTION 'PTP_CASE_CONTRACT_MISMATCH: case_id % does not belong to contract_id %.', NEW.case_id, NEW.contract_id;
        END IF;
        IF v_cs.case_status IN ('CURED','WRITTEN_OFF','CLOSED') THEN
            RAISE EXCEPTION 'PTP_PARENT_CASE_CLOSED: cannot insert PTP on closed case % (%).', NEW.case_id, v_cs.case_status;
        END IF;
        IF NEW.promised_date < v_cs.opened_date THEN
            RAISE EXCEPTION 'PTP_INVALID_PROMISED_DATE: promised_date % precedes case opened_date %.', NEW.promised_date, v_cs.opened_date;
        END IF;

        SELECT EXISTS (
            SELECT 1 FROM security_iam.staff
            WHERE staff_id = NEW.recorded_by_staff_id
              AND employment_status IN ('PROBATION_L1','PROBATION_L2','ACTIVE')
        ) INTO v_st_ok;
        IF NOT v_st_ok THEN
            RAISE EXCEPTION 'PTP_STAFF_INACTIVE: recorded_by_staff_id % is not active.', NEW.recorded_by_staff_id;
        END IF;

        NEW.office_code   := v_cs.office_code;
        NEW.home_org_path := v_cs.home_org_path;
    ELSE
        IF NEW.case_id <> OLD.case_id OR NEW.contract_id <> OLD.contract_id THEN
            RAISE EXCEPTION 'PTP_IMMUTABLE: case_id and contract_id cannot be altered on ptp_id %.', OLD.ptp_id;
        END IF;
        IF OLD.ptp_status <> 'ACTIVE' THEN
            IF NEW.ptp_status IS DISTINCT FROM OLD.ptp_status
               OR NEW.channel <> OLD.channel
               OR NEW.promised_date <> OLD.promised_date
               OR NEW.promised_amount_minor <> OLD.promised_amount_minor
               OR NEW.actual_paid_minor <> OLD.actual_paid_minor
               OR NEW.hardship_evidence_doc_id IS DISTINCT FROM OLD.hardship_evidence_doc_id
               OR NEW.recorded_by_staff_id <> OLD.recorded_by_staff_id THEN
                RAISE EXCEPTION 'INVALID_PTP_TRANSITION: terminal PTP % in status % cannot be modified.', OLD.ptp_id, OLD.ptp_status;
            END IF;
        END IF;
    END IF;

    NEW.updated_at := clock_timestamp();
    RETURN NEW;
END;
$$;

-- ============================================================================
-- SECTION 7: [P3-01c] ACTIVE PARTNER & `HO-00` DRAFT RULE POLICIES
-- ============================================================================

DROP POLICY IF EXISTS p_cofinancing_partners_select ON financing.cofinancing_partners;
CREATE POLICY p_cofinancing_partners_select ON financing.cofinancing_partners
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING ((SELECT security_iam.fn_current_actor_is_active()) AND is_active = TRUE);

DROP POLICY IF EXISTS p_decision_rule_versions_select ON product_factory.decision_rule_versions;
CREATE POLICY p_decision_rule_versions_select ON product_factory.decision_rule_versions
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING (
        (SELECT security_iam.fn_current_actor_is_active())
        AND (
            status <> 'DRAFT'
            OR (SELECT security_iam.fn_actor_can_access_office('HO-00'))
        )
    );

-- ============================================================================
-- SECTION 8: [P2-04] FIX `NEW-P3-01` `ELSIF` BYPASS & `NEW-P2-02` SYMMETRIC WAC
-- ============================================================================

DO $$
DECLARE
    v_def TEXT;
    v_old TEXT;
    v_new TEXT;
BEGIN
    SELECT pg_get_functiondef('accounting.fn_book_inventory_lot_movement(text,text,text,text,text,text,smallint,text,date,bigint,bigint,bigint,text,bigint,bigint,text,text,text)'::regprocedure)
    INTO v_def;

    v_old := $q$IF NOT EXISTS (SELECT 1 FROM accounting.gl_journal_lines WHERE line_id = p_line_id AND batch_id = p_batch_id) THEN
            RAISE EXCEPTION 'BATCH_LINE_MISMATCH: line_id % does not belong to batch_id %.', p_line_id, p_batch_id;
        END IF;
    ELSIF p_batch_id IS NOT NULL THEN$q$;

    v_new := $q$IF NOT EXISTS (SELECT 1 FROM accounting.gl_journal_lines WHERE line_id = p_line_id AND batch_id = p_batch_id AND office_code = p_office_code) THEN
            RAISE EXCEPTION 'BATCH_LINE_MISMATCH: line_id % does not belong to batch_id % and office %.', p_line_id, p_batch_id, p_office_code;
        END IF;
    END IF;
    IF p_batch_id IS NOT NULL THEN$q$;

    IF position(v_old IN v_def) = 0 THEN
        RAISE EXCEPTION 'PATCH_FAIL_P2_04A: expected ELSIF pattern not found in fn_book_inventory_lot_movement.';
    END IF;
    EXECUTE replace(v_def, v_old, v_new);
END;
$$;

DO $$
DECLARE
    v_def TEXT;
    v_old TEXT;
    v_new TEXT;
BEGIN
    SELECT pg_get_functiondef('accounting.fn_reverse_gl_batch(bigint,text,text,text,text,boolean)'::regprocedure)
    INTO v_def;

    v_old := 'OR ((v_lot.remaining_qty_minor - v_mv.qty_delta_minor) = 0 AND (v_lot.remaining_cost_minor - v_mv.cost_basis_delta_minor) <> 0) THEN';
    v_new := 'OR ((v_lot.remaining_qty_minor - v_mv.qty_delta_minor) = 0 AND (v_lot.remaining_cost_minor - v_mv.cost_basis_delta_minor) <> 0) OR ((v_lot.remaining_qty_minor - v_mv.qty_delta_minor) > 0 AND (v_lot.remaining_cost_minor - v_mv.cost_basis_delta_minor) = 0) THEN';

    IF position(v_old IN v_def) = 0 THEN
        RAISE EXCEPTION 'PATCH_FAIL_P2_04B: expected NEW-P2-02 pattern not found in fn_reverse_gl_batch.';
    END IF;
    EXECUTE replace(v_def, v_old, v_new);
END;
$$;

-- ============================================================================
-- SECTION 9: LEAST-PRIVILEGE GRANTS RE-AFFIRMATION
-- ============================================================================

REVOKE ALL ON FUNCTION security_iam.fn_actor_has_active_role(TEXT) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION security_iam.fn_actor_has_active_role(TEXT) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION security_iam.fn_actor_can_access_office(TEXT) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION security_iam.fn_actor_can_access_office(TEXT) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION accounting.fn_gl_batch_inbox_visible(BIGINT) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION accounting.fn_gl_batch_inbox_visible(BIGINT) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION product_factory.fn_guard_decision_rule_version() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION reporting.fn_guard_bi_semantic_dataset() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION reporting.fn_guard_bi_saved_question() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION collateral.fn_guard_collateral_shortfall() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION collateral.fn_guard_collateral_liquidation() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION financing.fn_guard_cofinancing_split() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION financing.fn_sync_cofinancing_bank_bps() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION financing.fn_guard_collection_case() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION financing.fn_guard_collection_ptp() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;

REVOKE ALL ON FUNCTION product_factory.fn_evaluate_decision_table(TEXT, TEXT, TEXT, TEXT, TEXT, JSONB, TEXT) FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
GRANT EXECUTE ON FUNCTION product_factory.fn_evaluate_decision_table(TEXT, TEXT, TEXT, TEXT, TEXT, JSONB, TEXT) TO postgres, service_role;

REVOKE ALL ON FUNCTION financing.fn_compute_cofinancing_waterfall(UUID, BIGINT) FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
GRANT EXECUTE ON FUNCTION financing.fn_compute_cofinancing_waterfall(UUID, BIGINT) TO postgres, service_role;

REVOKE ALL ON FUNCTION reporting.fn_execute_safe_dataset_preview(TEXT, JSONB, INT) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION reporting.fn_execute_safe_dataset_preview(TEXT, JSONB, INT) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON reporting.v_ui_branch_executive_kpis FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT SELECT ON reporting.v_ui_branch_executive_kpis TO app_core_runtime, service_role, postgres;

REVOKE ALL ON reporting.v_ui_maker_checker_inbox FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT SELECT ON reporting.v_ui_maker_checker_inbox TO app_core_runtime, service_role, postgres;

COMMIT;
