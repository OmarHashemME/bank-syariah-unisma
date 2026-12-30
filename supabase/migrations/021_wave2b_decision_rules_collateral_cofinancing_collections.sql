-- ============================================================================
-- SLICE 021: WAVE 2B
--   1. Versioned Decision-Rule Graphs & Evaluation Traces (`product_factory`, +2)
--   2. Collateral Shortfalls & Fatwa DSN-MUI 25/2002 Rahn Surplus Liquidation (`collateral`, +2)
--   3. Syndicated Co-Financing Partners & Hamilton Waterfall Splits (`financing`, +2)
--   4. Sharia Collections (`Mu'sir` vs `Mumatil`) & Promise-to-Pay (`financing`, +2)
--   5. Live Radar View `reporting.v_collection_and_shortfall_radar` (`security_invoker = true`)
--   6. 3 Non-Blocking `020b` Hygiene Polishes (`NEW-P2-01`, `NEW-P2-02`, `NEW-P3-01`)
--
-- Table budget: 266 -> 274 base tables (+8 total; `platform_ops` = 16 unchanged;
--   `reporting` = 0 new tables).
-- Acyclic DAG law:
--   - `accounting` FKs point ONLY to (`accounting`, `ref_data`).
--   - `collateral` is strictly BELOW `financing` and `accounting`:
--     `source_contract_ref` and `gl_batch_ref` are trigger-validated logical refs!
--   - `price_quote_id` is a trigger-validated logical ref to `market_intel.price_quotes`.
-- Terminology law: Account `262100` is ALWAYS `صندوق الأموال الخيرية (Dana Kebajikan)`.
-- ============================================================================

BEGIN;
SET LOCAL search_path = product_factory, collateral, financing, accounting, ref_data, market_intel, doc_registry, party, security_iam, reporting, extensions, public, pg_catalog;

-- ============================================================================
-- SECTION 1: DECISION RULES GOVERNANCE & TRACES (`product_factory`, +2 tables)
-- ============================================================================

CREATE TABLE IF NOT EXISTS product_factory.decision_rule_versions (
    rule_version_id  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    rule_code        TEXT NOT NULL CHECK (char_length(btrim(rule_code)) >= 3),
    version_no       INT NOT NULL CHECK (version_no >= 1),
    jurisdiction_code TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code),
    rule_domain      TEXT NOT NULL CHECK (rule_domain IN (
        'UNDERWRITING','SHARIA_SCREENING','PRICING_NISBAH',
        'COLLATERAL_LTV','COLLECTIONS_DUNNING','ZAKAT_ELIGIBILITY','CO_FINANCING_SPLIT'
    )),
    sharia_impact    BOOLEAN NOT NULL DEFAULT FALSE,
    dps_fatwa_doc_id UUID REFERENCES doc_registry.documents(document_id),
    graph_json       JSONB NOT NULL,
    content_sha256   CHAR(64) NOT NULL,
    status           TEXT NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT','PUBLISHED','SUPERSEDED','RETIRED')),
    effective_from   DATE,
    effective_to     DATE,
    maker_id         TEXT NOT NULL CHECK (char_length(btrim(maker_id)) > 0),
    checker_id       TEXT,
    published_at     TIMESTAMPTZ,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at       TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT uq_drv_code_jur_ver UNIQUE (rule_code, jurisdiction_code, version_no),
    CONSTRAINT chk_drv_4eyes CHECK (checker_id IS NULL OR btrim(checker_id) <> btrim(maker_id)),
    CONSTRAINT chk_drv_published_req CHECK (status <> 'PUBLISHED' OR (checker_id IS NOT NULL AND effective_from IS NOT NULL)),
    CONSTRAINT chk_drv_sharia_fatwa CHECK (NOT (status = 'PUBLISHED' AND sharia_impact = TRUE AND dps_fatwa_doc_id IS NULL)),
    CONSTRAINT chk_drv_eff_dates CHECK (effective_to IS NULL OR effective_from IS NULL OR effective_to >= effective_from)
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_drv_single_published
    ON product_factory.decision_rule_versions (rule_code, jurisdiction_code)
    WHERE status = 'PUBLISHED';

CREATE TABLE IF NOT EXISTS product_factory.decision_evaluation_traces (
    trace_id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    rule_version_id  UUID NOT NULL REFERENCES product_factory.decision_rule_versions(rule_version_id),
    office_code      TEXT NOT NULL REFERENCES ref_data.offices(office_code),
    home_org_path    ltree NOT NULL,
    entity_schema    TEXT NOT NULL CHECK (char_length(btrim(entity_schema)) > 0),
    entity_ref_id    TEXT NOT NULL CHECK (char_length(btrim(entity_ref_id)) > 0),
    execution_engine TEXT NOT NULL CHECK (execution_engine IN ('PG_NATIVE_TABLE','EXTERNAL_RUNTIME')),
    input_payload    JSONB NOT NULL,
    input_sha256     CHAR(64) NOT NULL,
    output_payload   JSONB NOT NULL,
    matched_rule_ids TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    trace_nodes      JSONB NOT NULL DEFAULT '[]'::jsonb,
    latency_us       INT NOT NULL DEFAULT 0 CHECK (latency_us >= 0),
    evaluated_by     TEXT NOT NULL CHECK (char_length(btrim(evaluated_by)) > 0),
    evaluated_at     TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

CREATE INDEX IF NOT EXISTS idx_det_org_path ON product_factory.decision_evaluation_traces USING GIST (home_org_path);
CREATE INDEX IF NOT EXISTS idx_det_entity ON product_factory.decision_evaluation_traces (entity_schema, entity_ref_id, evaluated_at DESC);

-- Guard: validates exact 1 inputNode, acyclic DAG via recursive CTE, SHA-256 hash, FSM, & immutability
CREATE OR REPLACE FUNCTION product_factory.fn_guard_decision_rule_version()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = product_factory, pg_catalog
AS $$
DECLARE
    v_input_cnt INT;
    v_has_cycle BOOLEAN;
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
               OR NEW.maker_id IS DISTINCT FROM OLD.maker_id THEN
                RAISE EXCEPTION 'DECISION_RULE_IMMUTABLE: rule_version_id % in status % cannot alter definition fields.', OLD.rule_version_id, OLD.status;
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

    -- Validate graph_json envelope & DAG on INSERT or DRAFT edit
    IF TG_OP = 'INSERT' OR OLD.status = 'DRAFT' THEN
        IF jsonb_typeof(NEW.graph_json) <> 'object'
           OR jsonb_typeof(NEW.graph_json->'nodes') <> 'array'
           OR jsonb_typeof(NEW.graph_json->'edges') <> 'array' THEN
            RAISE EXCEPTION 'DECISION_GRAPH_INVALID_SHAPE: graph_json requires nodes[] and edges[] arrays.';
        END IF;

        SELECT COUNT(*)::int INTO v_input_cnt
        FROM jsonb_array_elements(NEW.graph_json->'nodes') n
        WHERE n->>'type' = 'inputNode';

        IF v_input_cnt <> 1 THEN
            RAISE EXCEPTION 'DECISION_GRAPH_INVALID_INPUT_COUNT: graph must contain exactly 1 inputNode (found %).', v_input_cnt;
        END IF;

        WITH RECURSIVE edge_list AS (
            SELECT e->>'sourceId' AS src, e->>'targetId' AS dst
            FROM jsonb_array_elements(NEW.graph_json->'edges') e
            WHERE NULLIF(e->>'sourceId', '') IS NOT NULL AND NULLIF(e->>'targetId', '') IS NOT NULL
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
        SELECT EXISTS (SELECT 1 FROM walk WHERE is_cycle) INTO v_has_cycle;

        IF v_has_cycle THEN
            RAISE EXCEPTION 'DECISION_GRAPH_CYCLIC: decision graph for rule % v% contains a cycle.', NEW.rule_code, NEW.version_no;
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

DROP TRIGGER IF EXISTS trg_drv_guard ON product_factory.decision_rule_versions;
CREATE TRIGGER trg_drv_guard
    BEFORE INSERT OR UPDATE OR DELETE ON product_factory.decision_rule_versions
    FOR EACH ROW EXECUTE FUNCTION product_factory.fn_guard_decision_rule_version();

CREATE OR REPLACE FUNCTION product_factory.fn_guard_decision_eval_trace()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = product_factory, ref_data, pg_catalog
AS $$
DECLARE
    v_status TEXT;
BEGIN
    IF TG_OP IN ('UPDATE', 'DELETE') THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: decision_evaluation_traces is immutable (% forbidden).', TG_OP;
    END IF;

    SELECT o.org_path INTO NEW.home_org_path
    FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', NEW.office_code;
    END IF;

    SELECT status INTO v_status
    FROM product_factory.decision_rule_versions
    WHERE rule_version_id = NEW.rule_version_id;
    IF NOT FOUND OR v_status <> 'PUBLISHED' THEN
        RAISE EXCEPTION 'DECISION_RULE_NOT_PUBLISHED: rule_version_id % must be PUBLISHED for new evaluations (found %).',
            NEW.rule_version_id, COALESCE(v_status, 'MISSING');
    END IF;

    NEW.input_sha256 := encode(pg_catalog.sha256(convert_to(NEW.input_payload::text, 'UTF8')), 'hex');
    NEW.evaluated_by := btrim(NEW.evaluated_by);
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_det_guard ON product_factory.decision_evaluation_traces;
CREATE TRIGGER trg_det_guard
    BEFORE INSERT OR UPDATE OR DELETE ON product_factory.decision_evaluation_traces
    FOR EACH ROW EXECUTE FUNCTION product_factory.fn_guard_decision_eval_trace();

-- RPC: Deterministic native PostgreSQL decision-table evaluator (`FIRST` / `COLLECT`)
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
    SELECT * INTO v_rv
    FROM product_factory.decision_rule_versions
    WHERE rule_code = btrim(p_rule_code)
      AND jurisdiction_code = p_jurisdiction_code
      AND status = 'PUBLISHED'
    LIMIT 1;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'DECISION_RULE_NOT_FOUND: no PUBLISHED version for rule % in %.', p_rule_code, p_jurisdiction_code;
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

                IF v_actual IS NULL THEN
                    v_matched := FALSE;
                ELSIF v_op = '=' THEN
                    v_matched := (v_actual = v_expected);
                ELSIF v_op = '!=' THEN
                    v_matched := (v_actual <> v_expected);
                ELSIF v_op = '>' THEN
                    v_matched := ((v_actual#>>'{}')::numeric > (v_expected#>>'{}')::numeric);
                ELSIF v_op = '>=' THEN
                    v_matched := ((v_actual#>>'{}')::numeric >= (v_expected#>>'{}')::numeric);
                ELSIF v_op = '<' THEN
                    v_matched := ((v_actual#>>'{}')::numeric < (v_expected#>>'{}')::numeric);
                ELSIF v_op = '<=' THEN
                    v_matched := ((v_actual#>>'{}')::numeric <= (v_expected#>>'{}')::numeric);
                ELSIF v_op = 'in' THEN
                    v_matched := EXISTS (
                        SELECT 1 FROM jsonb_array_elements(v_expected) elem WHERE elem = v_actual
                    );
                ELSE
                    RAISE EXCEPTION 'UNSUPPORTED_OPERATOR: operator % in rule %.', v_op, v_rule_id;
                END IF;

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
-- SECTION 2: COLLATERAL SHORTFALL & RAHN LIQUIDATION SURPLUS (`collateral`, +2)
--            (Fatwa DSN-MUI 25/2002 & 26/2002 — NO upward FK to `financing`!)
-- ============================================================================

CREATE TABLE IF NOT EXISTS collateral.collateral_shortfalls (
    shortfall_id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    source_contract_ref           UUID NOT NULL, -- logical ref to financing.contracts (DAG-safe!)
    collateral_id                 UUID NOT NULL REFERENCES collateral.collateral_assets(collateral_id),
    office_code                   TEXT NOT NULL REFERENCES ref_data.offices(office_code),
    home_org_path                 ltree NOT NULL,
    currency_code                 TEXT NOT NULL REFERENCES ref_data.currencies(currency_code),
    shortfall_date                DATE NOT NULL,
    price_quote_id                BIGINT,        -- logical ref to market_intel.price_quotes
    outstanding_exposure_minor    BIGINT NOT NULL CHECK (outstanding_exposure_minor > 0),
    collateral_market_value_minor BIGINT NOT NULL CHECK (collateral_market_value_minor >= 0),
    max_ltv_bps                   INT NOT NULL CHECK (max_ltv_bps BETWEEN 1 AND 10000),
    required_collateral_minor     BIGINT NOT NULL CHECK (required_collateral_minor > 0),
    shortfall_amount_minor        BIGINT GENERATED ALWAYS AS (GREATEST(required_collateral_minor - collateral_market_value_minor, 0)) STORED,
    cure_deadline_date            DATE NOT NULL,
    status                        TEXT NOT NULL DEFAULT 'OPEN' CHECK (status IN ('OPEN','PARTIALLY_CURED','CURED','ESCALATED_TO_LIQUIDATION','WAIVED')),
    cured_amount_minor            BIGINT NOT NULL DEFAULT 0 CHECK (cured_amount_minor >= 0),
    maker_id                      TEXT NOT NULL CHECK (char_length(btrim(maker_id)) > 0),
    checker_id                    TEXT,
    notes                         TEXT,
    created_at                    TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                    TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_cs_waive_4eyes CHECK (checker_id IS NULL OR btrim(checker_id) <> btrim(maker_id)),
    CONSTRAINT chk_cs_waive_req CHECK (status <> 'WAIVED' OR checker_id IS NOT NULL),
    CONSTRAINT chk_cs_deadline CHECK (cure_deadline_date >= shortfall_date)
);

CREATE INDEX IF NOT EXISTS idx_col_sf_org_path ON collateral.collateral_shortfalls USING GIST (home_org_path);
CREATE INDEX IF NOT EXISTS idx_col_sf_open ON collateral.collateral_shortfalls (source_contract_ref, status);

CREATE TABLE IF NOT EXISTS collateral.collateral_liquidations (
    liquidation_id                 UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    source_contract_ref            UUID NOT NULL, -- logical ref to financing.contracts (DAG-safe!)
    collateral_id                  UUID NOT NULL REFERENCES collateral.collateral_assets(collateral_id),
    shortfall_id                   UUID REFERENCES collateral.collateral_shortfalls(shortfall_id),
    office_code                    TEXT NOT NULL REFERENCES ref_data.offices(office_code),
    home_org_path                  ltree NOT NULL,
    currency_code                  TEXT NOT NULL REFERENCES ref_data.currencies(currency_code),
    liquidation_date               DATE NOT NULL,
    outstanding_debt_minor         BIGINT NOT NULL CHECK (outstanding_debt_minor > 0),
    gross_sale_proceeds_minor      BIGINT NOT NULL CHECK (gross_sale_proceeds_minor > 0),
    actual_liquidation_cost_minor  BIGINT NOT NULL DEFAULT 0 CHECK (actual_liquidation_cost_minor >= 0),
    applied_to_debt_minor          BIGINT NOT NULL CHECK (applied_to_debt_minor >= 0),
    surplus_due_to_customer_minor  BIGINT GENERATED ALWAYS AS (GREATEST(gross_sale_proceeds_minor - actual_liquidation_cost_minor - applied_to_debt_minor, 0)) STORED,
    residual_unsecured_debt_minor  BIGINT GENERATED ALWAYS AS (GREATEST(outstanding_debt_minor - applied_to_debt_minor, 0)) STORED,
    surplus_payout_status          TEXT NOT NULL CHECK (surplus_payout_status IN ('NONE_DUE','PENDING_RETURN','RETURNED_TO_RAHIN')),
    surplus_returned_at            TIMESTAMPTZ,
    gl_batch_ref                   BIGINT, -- logical ref to accounting.gl_journal_batches
    auction_doc_id                 UUID REFERENCES doc_registry.documents(document_id),
    maker_id                       TEXT NOT NULL CHECK (char_length(btrim(maker_id)) > 0),
    checker_id                     TEXT NOT NULL CHECK (char_length(btrim(checker_id)) > 0),
    created_at                     TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                     TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_cliq_4eyes CHECK (btrim(checker_id) <> btrim(maker_id)),
    CONSTRAINT chk_cliq_cost_le_gross CHECK (actual_liquidation_cost_minor <= gross_sale_proceeds_minor),
    CONSTRAINT chk_cliq_exact_waterfall CHECK (
        applied_to_debt_minor = LEAST(outstanding_debt_minor, gross_sale_proceeds_minor - actual_liquidation_cost_minor)
    ),
    CONSTRAINT chk_cliq_surplus_status CHECK (
        ((gross_sale_proceeds_minor - actual_liquidation_cost_minor - applied_to_debt_minor) = 0 AND surplus_payout_status = 'NONE_DUE')
        OR ((gross_sale_proceeds_minor - actual_liquidation_cost_minor - applied_to_debt_minor) > 0 AND surplus_payout_status IN ('PENDING_RETURN','RETURNED_TO_RAHIN'))
    )
);

CREATE INDEX IF NOT EXISTS idx_col_liq_org_path ON collateral.collateral_liquidations USING GIST (home_org_path);
CREATE INDEX IF NOT EXISTS idx_col_liq_contract ON collateral.collateral_liquidations (source_contract_ref, liquidation_date DESC);

CREATE OR REPLACE FUNCTION collateral.fn_guard_collateral_shortfall()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = collateral, financing, ref_data, market_intel, pg_catalog
AS $$
DECLARE
    v_cnt_office TEXT;
    v_src_code   TEXT;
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

        SELECT c.office_code INTO v_cnt_office
        FROM financing.contracts c WHERE c.contract_id = NEW.source_contract_ref;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'CONTRACT_NOT_FOUND: source_contract_ref % does not exist in financing.contracts.', NEW.source_contract_ref;
        END IF;
        IF v_cnt_office <> NEW.office_code AND NOT EXISTS (
            SELECT 1 FROM financing.contract_collateral_links l
            WHERE l.contract_id = NEW.source_contract_ref AND l.collateral_id = NEW.collateral_id
        ) THEN
            RAISE EXCEPTION 'CONTRACT_COLLATERAL_SCOPE_MISMATCH: collateral % not linked to contract %.', NEW.collateral_id, NEW.source_contract_ref;
        END IF;

        IF NEW.price_quote_id IS NOT NULL THEN
            SELECT source_code INTO v_src_code
            FROM market_intel.price_quotes WHERE quote_id = NEW.price_quote_id;
            IF NOT FOUND THEN
                RAISE EXCEPTION 'PRICE_QUOTE_NOT_FOUND: quote_id % missing.', NEW.price_quote_id;
            END IF;
            IF NOT market_intel.fn_source_allowed_for_runtime(v_src_code) THEN
                RAISE EXCEPTION 'PRICE_QUOTE_UNTRUSTED: source % is inactive or DEMO_SYNTHETIC.', v_src_code;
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

DROP TRIGGER IF EXISTS trg_col_sf_guard ON collateral.collateral_shortfalls;
CREATE TRIGGER trg_col_sf_guard
    BEFORE INSERT OR UPDATE OR DELETE ON collateral.collateral_shortfalls
    FOR EACH ROW EXECUTE FUNCTION collateral.fn_guard_collateral_shortfall();

CREATE OR REPLACE FUNCTION collateral.fn_guard_collateral_liquidation()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = collateral, financing, accounting, ref_data, pg_catalog
AS $$
DECLARE
    v_b_status TEXT;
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
        IF NOT EXISTS (SELECT 1 FROM financing.contracts WHERE contract_id = NEW.source_contract_ref) THEN
            RAISE EXCEPTION 'CONTRACT_NOT_FOUND: source_contract_ref % does not exist.', NEW.source_contract_ref;
        END IF;
        IF NEW.gl_batch_ref IS NOT NULL THEN
            SELECT status INTO v_b_status FROM accounting.gl_journal_batches WHERE batch_id = NEW.gl_batch_ref;
            IF NOT FOUND OR v_b_status <> 'POSTED' THEN
                RAISE EXCEPTION 'LIQUIDATION_GL_BATCH_INVALID: gl_batch_ref % must be POSTED.', NEW.gl_batch_ref;
            END IF;
        END IF;
        IF NEW.surplus_payout_status = 'RETURNED_TO_RAHIN' AND NEW.surplus_returned_at IS NULL THEN
            NEW.surplus_returned_at := clock_timestamp();
        END IF;
    ELSE
        IF NEW.source_contract_ref <> OLD.source_contract_ref
           OR NEW.collateral_id <> OLD.collateral_id
           OR NEW.outstanding_debt_minor <> OLD.outstanding_debt_minor
           OR NEW.gross_sale_proceeds_minor <> OLD.gross_sale_proceeds_minor
           OR NEW.actual_liquidation_cost_minor <> OLD.actual_liquidation_cost_minor
           OR NEW.applied_to_debt_minor <> OLD.applied_to_debt_minor
           OR NEW.office_code <> OLD.office_code
           OR NEW.currency_code <> OLD.currency_code THEN
            RAISE EXCEPTION 'LIQUIDATION_IMMUTABLE_FINANCIALS: financial waterfall fields cannot be altered.';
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

DROP TRIGGER IF EXISTS trg_col_liq_guard ON collateral.collateral_liquidations;
CREATE TRIGGER trg_col_liq_guard
    BEFORE INSERT OR UPDATE OR DELETE ON collateral.collateral_liquidations
    FOR EACH ROW EXECUTE FUNCTION collateral.fn_guard_collateral_liquidation();

CREATE OR REPLACE FUNCTION collateral.fn_evaluate_contract_collateral_shortfall(
    p_contract_id              UUID,
    p_collateral_id            UUID,
    p_shortfall_date           DATE,
    p_exposure_minor           BIGINT,
    p_market_value_minor       BIGINT,
    p_max_ltv_bps              INT,
    p_cure_days                INT,
    p_maker_id                 TEXT,
    p_price_quote_id           BIGINT DEFAULT NULL,
    p_notes                    TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = collateral, financing, ref_data, market_intel, pg_catalog
AS $$
DECLARE
    v_cnt      RECORD;
    v_req      BIGINT;
    v_sf_amt   BIGINT;
    v_sf_id    UUID;
BEGIN
    IF p_exposure_minor IS NULL OR p_exposure_minor <= 0 THEN
        RAISE EXCEPTION 'INVALID_EXPOSURE: p_exposure_minor must be > 0.';
    END IF;
    IF p_market_value_minor IS NULL OR p_market_value_minor < 0 THEN
        RAISE EXCEPTION 'INVALID_MARKET_VALUE: p_market_value_minor must be >= 0.';
    END IF;
    IF p_max_ltv_bps IS NULL OR p_max_ltv_bps NOT BETWEEN 1 AND 10000 THEN
        RAISE EXCEPTION 'INVALID_LTV: p_max_ltv_bps must be between 1 and 10000.';
    END IF;

    SELECT office_code, currency_code INTO v_cnt
    FROM financing.contracts WHERE contract_id = p_contract_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'CONTRACT_NOT_FOUND: contract_id % does not exist.', p_contract_id;
    END IF;

    -- Exact integer ceiling: ceil(exposure * 10000 / max_ltv_bps)
    v_req := pg_catalog.div(p_exposure_minor::numeric * 10000 + p_max_ltv_bps - 1, p_max_ltv_bps::numeric)::bigint;
    v_sf_amt := GREATEST(v_req - p_market_value_minor, 0);

    IF v_sf_amt > 0 THEN
        INSERT INTO collateral.collateral_shortfalls (
            source_contract_ref, collateral_id, office_code, currency_code,
            shortfall_date, price_quote_id, outstanding_exposure_minor,
            collateral_market_value_minor, max_ltv_bps, required_collateral_minor,
            cure_deadline_date, maker_id, notes
        ) VALUES (
            p_contract_id, p_collateral_id, v_cnt.office_code, v_cnt.currency_code,
            p_shortfall_date, p_price_quote_id, p_exposure_minor,
            p_market_value_minor, p_max_ltv_bps, v_req,
            p_shortfall_date + GREATEST(COALESCE(p_cure_days, 7), 0),
            btrim(p_maker_id), p_notes
        ) RETURNING shortfall_id INTO v_sf_id;
    END IF;

    RETURN jsonb_build_object(
        'shortfall_detected', (v_sf_amt > 0),
        'shortfall_id', v_sf_id,
        'required_collateral_minor', v_req,
        'collateral_market_value_minor', p_market_value_minor,
        'shortfall_amount_minor', v_sf_amt
    );
END;
$$;

-- ============================================================================
-- SECTION 3: SYNDICATED CO-FINANCING (`financing`, +2 tables)
-- ============================================================================

CREATE TABLE IF NOT EXISTS financing.cofinancing_partners (
    partner_id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    partner_code                 TEXT NOT NULL UNIQUE CHECK (char_length(btrim(partner_code)) >= 2),
    partner_party_id             UUID NOT NULL REFERENCES party.parties(party_id),
    jurisdiction_code            TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code),
    partnership_mode             TEXT NOT NULL CHECK (partnership_mode IN ('SYNDICATION_MUSHARAKAH','EXECUTING_MUDHARABAH','CHANNELING_WAKALAH')),
    default_bank_share_bps       INT NOT NULL CHECK (default_bank_share_bps BETWEEN 0 AND 10000),
    default_partner_share_bps    INT NOT NULL CHECK (default_partner_share_bps BETWEEN 1 AND 10000),
    default_wakalah_fee_bps      INT NOT NULL DEFAULT 0 CHECK (default_wakalah_fee_bps BETWEEN 0 AND 2000),
    sharia_risk_sharing_enforced BOOLEAN NOT NULL DEFAULT TRUE CHECK (sharia_risk_sharing_enforced = TRUE),
    is_active                    BOOLEAN NOT NULL DEFAULT TRUE,
    created_at                   TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                   TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_cfp_bps_sum CHECK (default_bank_share_bps + default_partner_share_bps = 10000)
);

CREATE TABLE IF NOT EXISTS financing.contract_cofinancing_splits (
    split_id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id             UUID NOT NULL REFERENCES financing.contracts(contract_id),
    partner_id              UUID NOT NULL REFERENCES financing.cofinancing_partners(partner_id),
    office_code             TEXT NOT NULL REFERENCES ref_data.offices(office_code),
    home_org_path           ltree NOT NULL,
    currency_code           TEXT NOT NULL REFERENCES ref_data.currencies(currency_code),
    bank_share_bps          INT NOT NULL CHECK (bank_share_bps BETWEEN 0 AND 10000),
    partner_share_bps       INT NOT NULL CHECK (partner_share_bps BETWEEN 1 AND 10000),
    partner_principal_minor BIGINT NOT NULL CHECK (partner_principal_minor > 0),
    wakalah_fee_bps         INT NOT NULL DEFAULT 0 CHECK (wakalah_fee_bps BETWEEN 0 AND 2000),
    status                  TEXT NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT','ACTIVE','SETTLED','CANCELLED')),
    maker_id                TEXT NOT NULL CHECK (char_length(btrim(maker_id)) > 0),
    checker_id              TEXT,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at              TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT uq_ccs_contract_partner UNIQUE (contract_id, partner_id),
    CONSTRAINT chk_ccs_bps_sum CHECK (bank_share_bps + partner_share_bps = 10000),
    CONSTRAINT chk_ccs_4eyes CHECK (checker_id IS NULL OR btrim(checker_id) <> btrim(maker_id)),
    CONSTRAINT chk_ccs_active_checker CHECK (status <> 'ACTIVE' OR checker_id IS NOT NULL)
);

CREATE INDEX IF NOT EXISTS idx_ccs_org_path ON financing.contract_cofinancing_splits USING GIST (home_org_path);

CREATE OR REPLACE FUNCTION financing.fn_guard_cofinancing_split()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, pg_catalog
AS $$
DECLARE
    v_cnt        RECORD;
    v_other_bps  INT;
    v_other_prin BIGINT;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: deleting contract_cofinancing_splits is forbidden; cancel instead.';
    END IF;

    NEW.maker_id := btrim(NEW.maker_id);
    IF NEW.checker_id IS NOT NULL THEN
        NEW.checker_id := btrim(NEW.checker_id);
        IF NEW.checker_id = NEW.maker_id THEN
            RAISE EXCEPTION 'COFIN_4EYES_REQUIRED: maker_id and checker_id must be distinct.'
                USING ERRCODE = '23514';
        END IF;
    END IF;

    SELECT office_code, home_org_path, currency_code, principal_minor
    INTO v_cnt
    FROM financing.contracts
    WHERE contract_id = NEW.contract_id
    FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'CONTRACT_NOT_FOUND: contract_id % missing.', NEW.contract_id;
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
    END IF;

    NEW.updated_at := clock_timestamp();
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_ccs_guard ON financing.contract_cofinancing_splits;
CREATE TRIGGER trg_ccs_guard
    BEFORE INSERT OR UPDATE OR DELETE ON financing.contract_cofinancing_splits
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_cofinancing_split();

-- RPC: Exact Hamilton integer waterfall across active co-financing partners + bank residual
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
-- SECTION 4: SHARIA COLLECTIONS (`Mu'sir` vs `Mumatil`) & PTP (`financing`, +2)
-- ============================================================================

CREATE TABLE IF NOT EXISTS financing.collection_cases (
    case_id                      UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id                  UUID NOT NULL REFERENCES financing.contracts(contract_id),
    office_code                  TEXT NOT NULL REFERENCES ref_data.offices(office_code),
    home_org_path                ltree NOT NULL,
    opened_date                  DATE NOT NULL,
    dpd_at_open                  INT NOT NULL CHECK (dpd_at_open >= 1),
    kol_at_open                  SMALLINT NOT NULL CHECK (kol_at_open BETWEEN 1 AND 5),
    debtor_ability_class         TEXT NOT NULL DEFAULT 'UNASSESSED' CHECK (debtor_ability_class IN ('UNASSESSED','MUSIR_GENUINE_HARDSHIP','MUMATIL_WILLFUL_DELAY')),
    tazir_allowed                BOOLEAN GENERATED ALWAYS AS (debtor_ability_class = 'MUMATIL_WILLFUL_DELAY') STORED,
    case_status                  TEXT NOT NULL DEFAULT 'OPEN' CHECK (case_status IN ('OPEN','CONTACTED','PTP_ACTIVE','HARDSHIP_REVIEW','LEGAL_LIQUIDATION','CURED','WRITTEN_OFF','CLOSED')),
    assigned_officer_staff_id    UUID REFERENCES security_iam.staff(staff_id),
    last_dunning_rule_version_id UUID REFERENCES product_factory.decision_rule_versions(rule_version_id),
    closed_date                  DATE,
    notes                        TEXT,
    created_at                   TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                   TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_cc_closed_date CHECK (closed_date IS NULL OR closed_date >= opened_date)
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_coll_case_single_open
    ON financing.collection_cases (contract_id)
    WHERE case_status NOT IN ('CURED','WRITTEN_OFF','CLOSED');

CREATE INDEX IF NOT EXISTS idx_coll_case_org_path ON financing.collection_cases USING GIST (home_org_path);

CREATE TABLE IF NOT EXISTS financing.collection_promises_to_pay (
    ptp_id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id                  UUID NOT NULL REFERENCES financing.collection_cases(case_id),
    contract_id              UUID NOT NULL REFERENCES financing.contracts(contract_id),
    office_code              TEXT NOT NULL REFERENCES ref_data.offices(office_code),
    home_org_path            ltree NOT NULL,
    channel                  TEXT NOT NULL CHECK (channel IN ('CALL','WHATSAPP','BRANCH_VISIT','FIELD_VISIT','LETTER','SOMASI')),
    promised_date            DATE NOT NULL,
    promised_amount_minor    BIGINT NOT NULL CHECK (promised_amount_minor > 0),
    actual_paid_minor        BIGINT NOT NULL DEFAULT 0 CHECK (actual_paid_minor >= 0),
    ptp_status               TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (ptp_status IN ('ACTIVE','KEPT','PARTIALLY_KEPT','BROKEN','CANCELLED')),
    hardship_evidence_doc_id UUID REFERENCES doc_registry.documents(document_id),
    recorded_by_staff_id     UUID NOT NULL REFERENCES security_iam.staff(staff_id),
    notes                    TEXT,
    created_at               TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at               TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_ptp_kept_paid CHECK (ptp_status <> 'KEPT' OR actual_paid_minor >= promised_amount_minor)
);

CREATE INDEX IF NOT EXISTS idx_ptp_org_path ON financing.collection_promises_to_pay USING GIST (home_org_path);

CREATE OR REPLACE FUNCTION financing.fn_guard_collection_case()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, pg_catalog
AS $$
DECLARE
    v_cnt RECORD;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: deleting collection_cases is forbidden.';
    END IF;

    IF TG_OP = 'INSERT' THEN
        SELECT office_code, home_org_path INTO v_cnt
        FROM financing.contracts WHERE contract_id = NEW.contract_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'CONTRACT_NOT_FOUND: contract_id % missing.', NEW.contract_id;
        END IF;
        NEW.office_code   := v_cnt.office_code;
        NEW.home_org_path := v_cnt.home_org_path;
    ELSE
        IF OLD.case_status IN ('CURED','WRITTEN_OFF','CLOSED') AND NEW.case_status <> OLD.case_status THEN
            RAISE EXCEPTION 'COLLECTION_CASE_CLOSED: cannot reopen terminal case % in status %.', OLD.case_id, OLD.case_status;
        END IF;
        IF NEW.debtor_ability_class = 'MUSIR_GENUINE_HARDSHIP'
           AND NEW.case_status = 'LEGAL_LIQUIDATION'
           AND OLD.case_status <> 'HARDSHIP_REVIEW' THEN
            RAISE EXCEPTION 'MUSIR_HARDSHIP_REVIEW_REQUIRED: genuine hardship (Mu''sir) cannot jump directly to LEGAL_LIQUIDATION without HARDSHIP_REVIEW.';
        END IF;
        IF NEW.case_status IN ('CURED','WRITTEN_OFF','CLOSED') AND NEW.closed_date IS NULL THEN
            NEW.closed_date := GREATEST(CURRENT_DATE, OLD.opened_date);
        END IF;
    END IF;

    NEW.updated_at := clock_timestamp();
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_coll_case_guard ON financing.collection_cases;
CREATE TRIGGER trg_coll_case_guard
    BEFORE INSERT OR UPDATE OR DELETE ON financing.collection_cases
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_collection_case();

CREATE OR REPLACE FUNCTION financing.fn_guard_collection_ptp()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, pg_catalog
AS $$
DECLARE
    v_cs RECORD;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: deleting collection_promises_to_pay is forbidden.';
    END IF;

    IF TG_OP = 'INSERT' THEN
        SELECT contract_id, office_code, home_org_path INTO v_cs
        FROM financing.collection_cases WHERE case_id = NEW.case_id;
        IF NOT FOUND OR v_cs.contract_id <> NEW.contract_id THEN
            RAISE EXCEPTION 'PTP_CASE_CONTRACT_MISMATCH: case_id % does not belong to contract_id %.', NEW.case_id, NEW.contract_id;
        END IF;
        NEW.office_code   := v_cs.office_code;
        NEW.home_org_path := v_cs.home_org_path;
    ELSE
        IF OLD.ptp_status <> 'ACTIVE' AND NEW.ptp_status IS DISTINCT FROM OLD.ptp_status THEN
            RAISE EXCEPTION 'INVALID_PTP_TRANSITION: terminal PTP status % cannot change to %.', OLD.ptp_status, NEW.ptp_status;
        END IF;
    END IF;

    NEW.updated_at := clock_timestamp();
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_ptp_guard ON financing.collection_promises_to_pay;
CREATE TRIGGER trg_ptp_guard
    BEFORE INSERT OR UPDATE OR DELETE ON financing.collection_promises_to_pay
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_collection_ptp();

-- ============================================================================
-- SECTION 5: LIVE RADAR VIEW (`0` new tables in `reporting`!)
--            + 3 NON-BLOCKING `020b` HYGIENE POLISHES
-- ============================================================================

CREATE OR REPLACE VIEW reporting.v_collection_and_shortfall_radar
WITH (security_invoker = true)
AS
SELECT
    c.case_id,
    c.contract_id,
    c.office_code,
    c.home_org_path,
    c.case_status,
    c.debtor_ability_class,
    c.tazir_allowed,
    c.dpd_at_open,
    c.kol_at_open,
    COALESCE((
        SELECT COUNT(*)::int FROM financing.collection_promises_to_pay p
        WHERE p.case_id = c.case_id AND p.ptp_status = 'ACTIVE'
    ), 0) AS active_ptp_count,
    sf.shortfall_id,
    sf.shortfall_amount_minor,
    sf.cure_deadline_date,
    sf.status AS shortfall_status
FROM financing.collection_cases c
LEFT JOIN collateral.collateral_shortfalls sf
  ON sf.source_contract_ref = c.contract_id
 AND sf.status IN ('OPEN', 'PARTIALLY_CURED')
WHERE c.case_status NOT IN ('CURED','WRITTEN_OFF','CLOSED');

-- [020b NEW-P2-01] Exact prefix match (no LIKE `_`/`%` wildcard collision) in `fn_record_cash_realization`
CREATE OR REPLACE FUNCTION accounting.fn_record_cash_realization(
    p_accrual_batch_id       BIGINT,
    p_settlement_batch_id    BIGINT,
    p_realization_date       DATE,
    p_collected_fraction_num BIGINT,
    p_collected_fraction_den BIGINT,
    p_idempotency_key        TEXT,
    p_maker_id               TEXT,
    p_memo                   TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = accounting, ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_batch      RECORD;
    v_ln         RECORD;
    v_already    BIGINT;
    v_already_lc BIGINT;
    v_delta      BIGINT;
    v_delta_lc   BIGINT;
    v_kind       TEXT;
    v_cnt        INT := 0;
    v_rows       JSONB := '[]'::jsonb;
    v_ev_id      UUID;
    v_rep_batch  BIGINT;
    v_rep_cnt    INT;
BEGIN
    IF p_collected_fraction_num IS NULL OR p_collected_fraction_den IS NULL
       OR p_collected_fraction_num <= 0 OR p_collected_fraction_den <= 0
       OR p_collected_fraction_num > p_collected_fraction_den THEN
        RAISE EXCEPTION 'INVALID_FRACTION: require 0 < num <= den (got %/%).', p_collected_fraction_num, p_collected_fraction_den;
    END IF;
    IF NULLIF(btrim(p_idempotency_key), '') IS NULL OR NULLIF(btrim(p_maker_id), '') IS NULL THEN
        RAISE EXCEPTION 'MISSING_AUDIT_FIELDS: idempotency_key and maker_id are required.';
    END IF;

    SELECT MIN(e.accrual_batch_id), COUNT(*)::int
    INTO v_rep_batch, v_rep_cnt
    FROM accounting.gl_cash_realization_events e
    WHERE starts_with(e.idempotency_key, p_idempotency_key || '::L')
      AND substring(e.idempotency_key FROM char_length(p_idempotency_key) + 4) ~ '^[0-9]+$';

    IF v_rep_cnt > 0 THEN
        IF v_rep_batch <> p_accrual_batch_id THEN
            RAISE EXCEPTION 'IDEMPOTENCY_CONFLICT: idempotency_key % already used for accrual_batch_id %.', p_idempotency_key, v_rep_batch;
        END IF;
        SELECT COALESCE(jsonb_agg(jsonb_build_object(
            'realization_id', e.realization_id,
            'gl_code', a.gl_code,
            'event_kind', e.event_kind,
            'realized_amount_minor', e.realized_amount_minor,
            'realized_lcy_minor', e.realized_lcy_minor
        ) ORDER BY e.created_at, e.realization_id), '[]'::jsonb)
        INTO v_rows
        FROM accounting.gl_cash_realization_events e
        JOIN accounting.gl_accounts a ON a.id = e.gl_account_id
        WHERE starts_with(e.idempotency_key, p_idempotency_key || '::L')
          AND substring(e.idempotency_key FROM char_length(p_idempotency_key) + 4) ~ '^[0-9]+$';
        RETURN jsonb_build_object(
            'idempotent_replay', TRUE,
            'accrual_batch_id', p_accrual_batch_id,
            'events_created', v_rep_cnt,
            'events', v_rows
        );
    END IF;

    SELECT * INTO v_batch FROM accounting.gl_journal_batches WHERE batch_id = p_accrual_batch_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'BATCH_NOT_FOUND: accrual_batch_id % does not exist.', p_accrual_batch_id;
    END IF;
    IF v_batch.status <> 'POSTED' THEN
        RAISE EXCEPTION 'BATCH_NOT_POSTED: accrual_batch_id % is in status %.', p_accrual_batch_id, v_batch.status;
    END IF;
    IF v_batch.reverses_batch_id IS NOT NULL THEN
        RAISE EXCEPTION 'REVERSAL_BATCH_CASH_REALIZATION_FORBIDDEN: cannot realize cash against reversing batch %.', p_accrual_batch_id;
    END IF;

    FOR v_ln IN
        SELECT l.*, a.gl_code, a.account_class, a.fund_class
        FROM accounting.gl_journal_lines l
        JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
        WHERE l.batch_id = p_accrual_batch_id
          AND a.account_class IN ('REVENUE', 'EXPENSE', 'EXPENSE_OR_ATTRIBUTION', 'ZAKAT_EXPENSE', 'TAX_EXPENSE')
          AND a.fund_class <> 'SOCIAL_BAITUL_MAAL'
          AND a.gl_code NOT IN ('262100', '262200', '721100', '721200', '721300', '721400')
          AND l.fund_pool_code <> 'SOCIAL_FUND'
        ORDER BY l.line_no ASC
    LOOP
        SELECT COALESCE(SUM(realized_amount_minor), 0)::bigint,
               COALESCE(SUM(realized_lcy_minor), 0)::bigint
        INTO v_already, v_already_lc
        FROM accounting.gl_cash_realization_events
        WHERE accrual_line_id = v_ln.line_id;

        IF p_collected_fraction_num = p_collected_fraction_den THEN
            v_delta    := v_ln.amount_minor - v_already;
            v_delta_lc := v_ln.lcy_amount_minor - v_already_lc;
        ELSE
            v_delta    := accounting.fn_div_round_half_even(v_ln.amount_minor::numeric * p_collected_fraction_num::numeric, p_collected_fraction_den::numeric);
            v_delta_lc := accounting.fn_div_round_half_even(v_ln.lcy_amount_minor::numeric * p_collected_fraction_num::numeric, p_collected_fraction_den::numeric);
        END IF;

        IF abs(v_already + v_delta) > abs(v_ln.amount_minor)
           OR abs(v_already_lc + v_delta_lc) > abs(v_ln.lcy_amount_minor) THEN
            RAISE EXCEPTION 'OVER_REALIZATION_FORBIDDEN: accrual_line_id % (amount=%) already realized % + delta % exceeds accrual.',
                v_ln.line_id, v_ln.amount_minor, v_already, v_delta;
        END IF;

        CONTINUE WHEN v_delta = 0 OR v_delta_lc = 0;

        v_kind := CASE WHEN v_ln.account_class = 'REVENUE' THEN 'COLLECT' ELSE 'PAY' END;

        INSERT INTO accounting.gl_cash_realization_events (
            ledger_code, office_code, accrual_batch_id, accrual_line_id,
            settlement_batch_id, gl_account_id, currency_code, fund_pool_code,
            event_kind, realization_date, realized_amount_minor, realized_lcy_minor,
            idempotency_key, maker_id, memo
        ) VALUES (
            v_batch.ledger_code, v_ln.office_code, p_accrual_batch_id, v_ln.line_id,
            p_settlement_batch_id, v_ln.gl_account_id, v_ln.currency_code, v_ln.fund_pool_code,
            v_kind, p_realization_date, v_delta, v_delta_lc,
            p_idempotency_key || '::L' || v_ln.line_no, btrim(p_maker_id), p_memo
        ) RETURNING realization_id INTO v_ev_id;

        v_cnt := v_cnt + 1;
        v_rows := v_rows || jsonb_build_array(jsonb_build_object(
            'realization_id', v_ev_id,
            'gl_code', v_ln.gl_code,
            'event_kind', v_kind,
            'realized_amount_minor', v_delta,
            'realized_lcy_minor', v_delta_lc
        ));
    END LOOP;

    IF v_cnt = 0 THEN
        RAISE EXCEPTION 'NO_ELIGIBLE_PL_LINES: accrual_batch_id % has no un-realized eligible commercial P&L lines.', p_accrual_batch_id;
    END IF;

    RETURN jsonb_build_object(
        'idempotent_replay', FALSE,
        'accrual_batch_id', p_accrual_batch_id,
        'events_created', v_cnt,
        'events', v_rows
    );
END;
$$;

-- [020b NEW-P2-02] Emit clean domain error INV_LOT_ALREADY_CONSUMED on blended WAC reversal
DO $$
DECLARE
    v_def TEXT;
    v_new TEXT;
BEGIN
    SELECT pg_get_functiondef('accounting.fn_reverse_gl_batch(bigint,text,text,text,text,boolean)'::regprocedure) INTO v_def;
    v_new := replace(
        v_def,
        'OR v_lot.remaining_cost_minor < v_mv.cost_basis_delta_minor THEN',
        'OR v_lot.remaining_cost_minor < v_mv.cost_basis_delta_minor OR ((v_lot.remaining_qty_minor - v_mv.qty_delta_minor) = 0 AND (v_lot.remaining_cost_minor - v_mv.cost_basis_delta_minor) <> 0) THEN'
    );
    IF v_new <> v_def THEN
        EXECUTE v_new;
    END IF;
END;
$$;

-- [020b NEW-P3-01] Verify ledger_code & non-REVERSED status when p_batch_id is passed to `fn_book_inventory_lot_movement`
DO $$
DECLARE
    v_def TEXT;
    v_new TEXT;
BEGIN
    SELECT pg_get_functiondef('accounting.fn_book_inventory_lot_movement(text,text,text,text,text,text,smallint,text,date,bigint,bigint,bigint,text,bigint,bigint,text,text,text)'::regprocedure) INTO v_def;
    v_new := replace(
        v_def,
        'IF NOT EXISTS (SELECT 1 FROM accounting.gl_journal_batches WHERE batch_id = p_batch_id) THEN',
        'IF NOT EXISTS (SELECT 1 FROM accounting.gl_journal_batches WHERE batch_id = p_batch_id AND ledger_code = p_ledger_code AND status <> ''REVERSED'') THEN'
    );
    IF v_new <> v_def THEN
        EXECUTE v_new;
    END IF;
END;
$$;

-- ============================================================================
-- SECTION 6: ENABLE + FORCE RLS, RESTRICTIVE POLICIES, GRANTS & COMMENTS
-- ============================================================================

DO $$
DECLARE
    v_pair TEXT[];
    v_sch  TEXT;
    v_tbl  TEXT;
BEGIN
    FOREACH v_pair SLICE 1 IN ARRAY ARRAY[
        ARRAY['product_factory','decision_rule_versions'],
        ARRAY['product_factory','decision_evaluation_traces'],
        ARRAY['collateral','collateral_shortfalls'],
        ARRAY['collateral','collateral_liquidations'],
        ARRAY['financing','cofinancing_partners'],
        ARRAY['financing','contract_cofinancing_splits'],
        ARRAY['financing','collection_cases'],
        ARRAY['financing','collection_promises_to_pay']
    ] LOOP
        v_sch := v_pair[1];
        v_tbl := v_pair[2];
        EXECUTE format('ALTER TABLE %I.%I ENABLE ROW LEVEL SECURITY', v_sch, v_tbl);
        EXECUTE format('ALTER TABLE %I.%I FORCE ROW LEVEL SECURITY', v_sch, v_tbl);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON %I.%I', v_sch, v_tbl);
        EXECUTE format('CREATE POLICY backend_full_access ON %I.%I AS PERMISSIVE FOR ALL TO postgres, service_role USING (true) WITH CHECK (true)', v_sch, v_tbl);
        EXECUTE format('REVOKE ALL ON %I.%I FROM PUBLIC, anon, authenticated, dba_maint_group', v_sch, v_tbl);
        EXECUTE format('GRANT ALL ON %I.%I TO postgres, service_role', v_sch, v_tbl);
        EXECUTE format('GRANT SELECT ON %I.%I TO app_core_runtime', v_sch, v_tbl);
        EXECUTE format('DROP POLICY IF EXISTS p_restrict_active_actor ON %I.%I', v_sch, v_tbl);
        EXECUTE format('CREATE POLICY p_restrict_active_actor ON %I.%I AS RESTRICTIVE FOR SELECT TO app_core_runtime USING ((SELECT security_iam.fn_current_actor_is_active()))', v_sch, v_tbl);
    END LOOP;

    -- Catalog read policies (2 tables)
    FOREACH v_pair SLICE 1 IN ARRAY ARRAY[
        ARRAY['product_factory','decision_rule_versions'],
        ARRAY['financing','cofinancing_partners']
    ] LOOP
        v_sch := v_pair[1];
        v_tbl := v_pair[2];
        EXECUTE format('DROP POLICY IF EXISTS p_%s_select ON %I.%I', v_tbl, v_sch, v_tbl);
        EXECUTE format('CREATE POLICY p_%s_select ON %I.%I AS PERMISSIVE FOR SELECT TO app_core_runtime USING ((SELECT security_iam.fn_current_actor_is_active()))', v_tbl, v_sch, v_tbl);
    END LOOP;

    -- Office-scoped read + RESTRICTIVE deny-office policies (6 tables)
    FOREACH v_pair SLICE 1 IN ARRAY ARRAY[
        ARRAY['product_factory','decision_evaluation_traces'],
        ARRAY['collateral','collateral_shortfalls'],
        ARRAY['collateral','collateral_liquidations'],
        ARRAY['financing','contract_cofinancing_splits'],
        ARRAY['financing','collection_cases'],
        ARRAY['financing','collection_promises_to_pay']
    ] LOOP
        v_sch := v_pair[1];
        v_tbl := v_pair[2];
        EXECUTE format('DROP POLICY IF EXISTS p_restrict_deny_office ON %I.%I', v_sch, v_tbl);
        EXECUTE format('CREATE POLICY p_restrict_deny_office ON %I.%I AS RESTRICTIVE FOR SELECT TO app_core_runtime USING (NOT (SELECT security_iam.fn_actor_denied_office(office_code)))', v_sch, v_tbl);
        EXECUTE format('DROP POLICY IF EXISTS p_%s_select ON %I.%I', v_tbl, v_sch, v_tbl);
        EXECUTE format($p$
            CREATE POLICY p_%s_select ON %I.%I
                AS PERMISSIVE FOR SELECT TO app_core_runtime
                USING (
                    (SELECT security_iam.fn_current_actor_is_active())
                    AND NOT (SELECT security_iam.fn_actor_denied_office(%I.office_code))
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
                              OR (r.default_scope = 'SUBTREE'      AND %I.home_org_path <@ ou.org_path)
                              OR (r.default_scope = 'EXACT_OFFICE' AND %I.home_org_path =  ou.org_path)
                          )
                    )
                )
        $p$, v_tbl, v_sch, v_tbl, v_tbl, v_tbl, v_tbl);
    END LOOP;
END;
$$;

-- Strict least-privilege RPC / View grants
REVOKE ALL ON FUNCTION product_factory.fn_guard_decision_rule_version() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION product_factory.fn_guard_decision_eval_trace() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION collateral.fn_guard_collateral_shortfall() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION collateral.fn_guard_collateral_liquidation() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION financing.fn_guard_cofinancing_split() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION financing.fn_guard_collection_case() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION financing.fn_guard_collection_ptp() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;

REVOKE ALL ON FUNCTION product_factory.fn_evaluate_decision_table(TEXT, TEXT, TEXT, TEXT, TEXT, JSONB, TEXT) FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
GRANT EXECUTE ON FUNCTION product_factory.fn_evaluate_decision_table(TEXT, TEXT, TEXT, TEXT, TEXT, JSONB, TEXT) TO postgres, service_role;

REVOKE ALL ON FUNCTION collateral.fn_evaluate_contract_collateral_shortfall(UUID, UUID, DATE, BIGINT, BIGINT, INT, INT, TEXT, BIGINT, TEXT) FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
GRANT EXECUTE ON FUNCTION collateral.fn_evaluate_contract_collateral_shortfall(UUID, UUID, DATE, BIGINT, BIGINT, INT, INT, TEXT, BIGINT, TEXT) TO postgres, service_role;

REVOKE ALL ON FUNCTION financing.fn_compute_cofinancing_waterfall(UUID, BIGINT) FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
GRANT EXECUTE ON FUNCTION financing.fn_compute_cofinancing_waterfall(UUID, BIGINT) TO postgres, service_role;

REVOKE ALL ON FUNCTION accounting.fn_record_cash_realization(BIGINT, BIGINT, DATE, BIGINT, BIGINT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
GRANT EXECUTE ON FUNCTION accounting.fn_record_cash_realization(BIGINT, BIGINT, DATE, BIGINT, BIGINT, TEXT, TEXT, TEXT) TO postgres, service_role;

REVOKE ALL ON reporting.v_collection_and_shortfall_radar FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT SELECT ON reporting.v_collection_and_shortfall_radar TO app_core_runtime, service_role, postgres;

-- Bilingual Arabic/English table comments
COMMENT ON TABLE product_factory.decision_rule_versions IS
    'إصدارات أشجار وقواعد القرار البنكي والشرعي مع تحقق DAG وتوقيع SHA-256 واشتراط فتوى الهيئة الشرعية للقواعد ذات الأثر الشرعي | Versioned decision-graph rules with DAG validation, SHA-256 integrity, and mandatory DPS fatwa gate.';
COMMENT ON TABLE product_factory.decision_evaluation_traces IS
    'سجل تدقيق غير قابل للتعديل لكل تقييم قاعدة قرار (المدخلات، المخرجات، القواعد المطابقة) | Immutable audit trace for every decision-rule evaluation.';
COMMENT ON TABLE collateral.collateral_shortfalls IS
    'سجل عجز الضمانات ومراقبة نسبة LTV مع ربط منطقي بالعقود (دون مفتاح خارجي صاعد) | Collateral LTV shortfall records logically linked to financing contracts (DAG-safe).';
COMMENT ON TABLE collateral.collateral_liquidations IS
    'تصفية الضمانات والرهون مع إلزام إعادة الفائض للراهن وفق فتاوى DSN-MUI 25/2002 و26/2002 | Collateral/Rahn liquidation waterfall enforcing mandatory surplus return to the pledgor.';
COMMENT ON TABLE financing.cofinancing_partners IS
    'شركاء التمويل المشترك والوكالة والمشاركة المتوافقة مع تقاسم المخاطر | Sharia-compliant co-financing/syndication partners enforcing risk-sharing.';
COMMENT ON TABLE financing.contract_cofinancing_splits IS
    'توزيع حصص التمويل المشترك على مستوى العقد مع توزيع عوائد دقيق بطريقة هاملتون | Per-contract co-financing share splits allocated via exact Hamilton arithmetic.';
COMMENT ON TABLE financing.collection_cases IS
    'حالات التحصيل مع التمييز الفقهي بين المُعسر (يُحظر التعزير) والمماطل (يجوز التعزير لصالح صندوق الأموال الخيرية) | Sharia collections cases distinguishing genuine hardship (Mu''sir) from willful delay (Mumatil).';
COMMENT ON TABLE financing.collection_promises_to_pay IS
    'وعود السداد وسجل قنوات التواصل مع العميل المتعثر | Immutable customer Promise-to-Pay (PTP) and hardship outreach records.';

COMMIT;
