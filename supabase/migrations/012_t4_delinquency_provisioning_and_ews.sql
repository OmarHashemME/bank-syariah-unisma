-- ============================================================================
-- SLICE 012: UNIT 06 FINAL SLICE — DELINQUENCY (`POJK 40/2019 Kolektibilitas`),
--            MULTI-GAAP PARALLEL PROVISIONING (`PSAK 413 / OJK PPKA / AAOIFI FAS 30
--            / MY MFRS 9 / SA SAMA IFRS 9`), & `EWS` FINANCIAL COVENANTS
--            (PostgreSQL 17.12 | 6-Eyes Neon + Carbon Red-Team Audited)
--
-- Adds:
--   - 8 tables in `T4 financing` (30 -> 38 tables; total live tables 203 -> 211)
--   - 4 deterministic / trigger-only functions (ZERO FLOAT, overflow-proof NUMERIC)
--   - 2 `WITH (security_invoker = true)` views in `T5 reporting`
--
-- Strict Acyclic DAG & Compatibility Laws:
--   - ZERO FKs leaving `financing` toward `accounting`, `market_intel`, or `reporting`.
--   - ZERO inserts into `platform_ops.batch_jobs` / `cob_business_steps` (006_verify = 3/15).
--   - ZERO new tables in `product_factory`, `collateral`, `party`, `funding`, `origination`.
--   - `262100` is ALWAYS `صندوق الأموال الخيرية (Dana Kebajikan)` — non-revenue.
--   - Social Qardhul Hasan (`124200`) is ALWAYS backed by `262400` (NEVER `124900`/`721100`).
-- ============================================================================

BEGIN;
SET LOCAL search_path = financing, reporting, extensions, public, pg_catalog;

-- ============================================================================
-- SECTION 1: DETERMINISTIC PURE HELPERS & TRIGGER-ONLY `SECURITY DEFINER`
-- ============================================================================

-- 1.1 Cross-branch POJK 40/2019 collateral haircut evaluator (trigger-only!)
CREATE OR REPLACE FUNCTION collateral.fn_trg_get_max_eligible_collateral_minor(
    p_collateral_ids UUID[],
    p_lien_ids       UUID[],
    p_allocs_minor   BIGINT[],
    p_valuation_date DATE,
    p_currency_code  TEXT
)
RETURNS BIGINT
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = collateral, pg_catalog
AS $$
DECLARE
    v_total BIGINT := 0;
    v_i     INT;
    v_cap   BIGINT;
BEGIN
    IF pg_catalog.pg_trigger_depth() = 0 THEN
        RAISE EXCEPTION 'DIRECT_CALL_FORBIDDEN: fn_trg_get_max_eligible_collateral_minor is trigger-only.'
            USING ERRCODE = 'insufficient_privilege';
    END IF;
    IF p_collateral_ids IS NULL OR cardinality(p_collateral_ids) = 0 THEN
        RETURN 0;
    END IF;

    FOR v_i IN 1..cardinality(p_collateral_ids) LOOP
        SELECT COALESCE(
            LEAST(
                p_allocs_minor[v_i],
                cl.pledged_amount_minor,
                ap.liquidation_value_minor,
                pg_catalog.floor(
                    (ap.market_value_minor::NUMERIC * (10000 - GREATEST(
                        ap.haircut_bps,
                        CASE ca.collateral_kind
                            WHEN 'CASH_DEPOSIT_LIEN'   THEN 0
                            WHEN 'GOLD_BULLION'        THEN 500
                            WHEN 'SUKUK_SECURITIES'    THEN 1000
                            WHEN 'CORPORATE_GUARANTEE' THEN 10000 -- 0% physical deduction
                            ELSE 3000                             -- POJK 40/2019 <=70% cap
                        END
                    ))::NUMERIC) / 10000::NUMERIC
                )::BIGINT
            ), 0)
        INTO v_cap
        FROM collateral.collateral_assets ca
        JOIN collateral.collateral_liens cl
          ON cl.collateral_id = ca.collateral_id AND cl.lien_id = p_lien_ids[v_i]
        JOIN LATERAL (
            SELECT a.market_value_minor, a.liquidation_value_minor, a.haircut_bps
            FROM collateral.collateral_appraisals a
            WHERE a.collateral_id = ca.collateral_id
              AND a.appraisal_date <= p_valuation_date
              AND a.valid_until_date >= p_valuation_date
            ORDER BY a.appraisal_date DESC, a.created_at DESC
            LIMIT 1
        ) ap ON TRUE
        WHERE ca.collateral_id = p_collateral_ids[v_i]
          AND ca.status IN ('ACTIVE', 'PLEDGED')
          AND ca.currency_code = p_currency_code
          AND cl.status = 'PERFECTED_ACTIVE';

        v_total := v_total + COALESCE(v_cap, 0);
    END LOOP;
    RETURN v_total;
END;
$$;

-- 1.2 Ordinal KOL rank helper (KOL_1..KOL_5 -> 1..5)
CREATE OR REPLACE FUNCTION financing.fn_kol_rank(p_kol_code TEXT)
RETURNS INT
LANGUAGE plpgsql
IMMUTABLE
SET search_path = financing, pg_catalog
AS $$
BEGIN
    CASE p_kol_code
        WHEN 'KOL_1' THEN RETURN 1;
        WHEN 'KOL_2' THEN RETURN 2;
        WHEN 'KOL_3' THEN RETURN 3;
        WHEN 'KOL_4' THEN RETURN 4;
        WHEN 'KOL_5' THEN RETURN 5;
        ELSE
            RAISE EXCEPTION 'INVALID_KOL_CODE: % (expected KOL_1..KOL_5).', p_kol_code
                USING ERRCODE = 'invalid_parameter_value';
    END CASE;
END;
$$;

-- 1.3 Verified `003` COA Contra-Asset / Social Pool Resolver (ALL 11 contracts + sub-cases!)
CREATE OR REPLACE FUNCTION financing.fn_resolve_contract_contra_asset_gl(
    p_sharia_contract_type    TEXT,
    p_is_social_qardhul_hasan BOOLEAN DEFAULT FALSE,
    p_currency_code           TEXT DEFAULT 'IDR',
    p_partnership_mode        TEXT DEFAULT 'MUSYARAKAH_MMQ'
)
RETURNS TEXT
LANGUAGE plpgsql
IMMUTABLE
SET search_path = financing, pg_catalog
AS $$
BEGIN
    IF COALESCE(p_is_social_qardhul_hasan, FALSE) THEN
        IF p_sharia_contract_type <> 'QARDH' OR COALESCE(p_currency_code, 'IDR') = 'GOLD_G' THEN
            RAISE EXCEPTION 'SHARIA_SOCIAL_QH_CONTRACT_MISMATCH: social Qardhul Hasan (124200) requires fiat QARDH (got % / %).',
                p_sharia_contract_type, p_currency_code;
        END IF;
        -- 003 L157 & L241: Social Qardhul Hasan (124200) backed strictly by Baitul Maal pool 262400 (NEVER 124900 / 721100!)
        RETURN '262400';
    END IF;

    CASE p_sharia_contract_type
        WHEN 'MURABAHA'             THEN RETURN '121900';
        WHEN 'MUTAJARA'             THEN RETURN '125900';
        WHEN 'TAWARRUQ'             THEN RETURN '126900';
        WHEN 'ISTISHNA'             THEN RETURN '122900';
        WHEN 'SALAM'                THEN RETURN '127900';
        WHEN 'IJARAH'               THEN RETURN '131900';
        WHEN 'IMBT'                 THEN RETURN '132900';
        WHEN 'IJARAH_MULTIJASA'     THEN RETURN '133900';
        WHEN 'MUDHARABAH_FINANCING' THEN RETURN '123700';
        WHEN 'MUSYARAKAH_MMQ'       THEN
            RETURN CASE WHEN p_partnership_mode = 'MUSYARAKAH_PERMANENT' THEN '123900' ELSE '123800' END;
        WHEN 'QARDH'                THEN
            RETURN CASE WHEN p_currency_code = 'GOLD_G' THEN '142900' ELSE '124900' END;
        ELSE
            RAISE EXCEPTION 'UNKNOWN_SHARIA_CONTRACT_TYPE: %', p_sharia_contract_type;
    END CASE;
END;
$$;

-- 1.4 Overflow-proof pure NUMERIC->CEIL->BIGINT Multi-GAAP provisioning calculator (ZERO FLOAT!)
CREATE OR REPLACE FUNCTION financing.fn_compute_provision_amount_minor(
    p_reporting_standard      TEXT,
    p_uses_tvm_discounting    BOOLEAN,
    p_net_exposure_minor      BIGINT,
    p_pd_bps                  INT DEFAULT NULL,
    p_lgd_bps                 INT DEFAULT NULL,
    p_statutory_rate_bps      INT DEFAULT NULL,
    p_tvm_discount_factor_bps INT DEFAULT 10000
)
RETURNS BIGINT
LANGUAGE plpgsql
IMMUTABLE
SET search_path = financing, pg_catalog
AS $$
BEGIN
    IF p_net_exposure_minor IS NULL OR p_net_exposure_minor < 0 THEN
        RAISE EXCEPTION 'INVALID_NET_EXPOSURE: p_net_exposure_minor (%) must be >= 0.', p_net_exposure_minor;
    END IF;

    IF p_reporting_standard IN ('ID_PSAK_413_ECL', 'ID_OJK_PPKA', 'AAOIFI_FAS_30') THEN
        IF COALESCE(p_uses_tvm_discounting, FALSE) OR COALESCE(p_tvm_discount_factor_bps, 10000) <> 10000 THEN
            RAISE EXCEPTION 'SHARIA_PSAK413_TVM_DISCOUNTING_FORBIDDEN: % forbids TVM discounting (uses_tvm=%, factor_bps=%).',
                p_reporting_standard, p_uses_tvm_discounting, p_tvm_discount_factor_bps;
        END IF;
    ELSIF p_reporting_standard IN ('MY_MFRS_9_ECL', 'SA_SAMA_IFRS_9_ECL') THEN
        IF NOT COALESCE(p_uses_tvm_discounting, FALSE)
           OR p_tvm_discount_factor_bps IS NULL
           OR p_tvm_discount_factor_bps NOT BETWEEN 1 AND 10000 THEN
            RAISE EXCEPTION 'IFRS9_TVM_FACTOR_INVALID: % requires uses_tvm_discounting=TRUE and factor_bps in 1..10000 (got %).',
                p_reporting_standard, p_tvm_discount_factor_bps;
        END IF;
    ELSE
        RAISE EXCEPTION 'UNSUPPORTED_REPORTING_STANDARD: %', p_reporting_standard;
    END IF;

    IF p_net_exposure_minor = 0 THEN
        RETURN 0;
    END IF;

    IF p_reporting_standard = 'ID_OJK_PPKA' THEN
        IF p_statutory_rate_bps IS NULL OR p_statutory_rate_bps NOT BETWEEN 0 AND 10000 THEN
            RAISE EXCEPTION 'PPKA_STATUTORY_RATE_INVALID: %', p_statutory_rate_bps;
        END IF;
        RETURN pg_catalog.ceil(
            (p_net_exposure_minor::NUMERIC * p_statutory_rate_bps::NUMERIC) / 10000::NUMERIC
        )::BIGINT;
    END IF;

    IF p_pd_bps IS NULL OR p_pd_bps NOT BETWEEN 0 AND 10000
       OR p_lgd_bps IS NULL OR p_lgd_bps NOT BETWEEN 0 AND 10000 THEN
        RAISE EXCEPTION 'ECL_PD_LGD_INVALID: pd_bps=%, lgd_bps=%', p_pd_bps, p_lgd_bps;
    END IF;

    RETURN pg_catalog.ceil(
        (p_net_exposure_minor::NUMERIC
         * p_pd_bps::NUMERIC
         * p_lgd_bps::NUMERIC
         * COALESCE(p_tvm_discount_factor_bps, 10000)::NUMERIC)
        / 1000000000000::NUMERIC
    )::BIGINT;
END;
$$;

-- ============================================================================
-- SECTION 2: 8 NEW TABLES IN `T4 financing` (30 -> 38 TABLES)
-- ============================================================================

-- 2.1 `financing.delinquency_pauses` (6C.5 — replaces `m_loan_delinquency_action`)
CREATE TABLE IF NOT EXISTS financing.delinquency_pauses (
    pause_id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id         UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    pause_kind          TEXT NOT NULL CHECK (pause_kind IN (
                            'NATURAL_DISASTER_OJK', 'MUSIR_PROVEN_INSOLVENCY',
                            'REGULATORY_RELIEF', 'SHARIA_MEDIATION'
                        )),
    solvency_basis      TEXT NOT NULL CHECK (solvency_basis IN (
                            'MUSIR_PROVEN_INSOLVENCY', 'FORCE_MAJEURE_REGULATORY', 'COURT_STAY'
                        )),
    pause_period        DATERANGE NOT NULL,
    resumed_early_on    DATE,
    status              TEXT NOT NULL DEFAULT 'DRAFT' CHECK (status IN (
                            'DRAFT', 'ACTIVE', 'RESUMED_EARLY', 'EXPIRED', 'CANCELLED'
                        )),
    approval_ticket_id  UUID REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    supporting_doc_id   UUID NOT NULL REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    created_by_staff_id UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_pause_bounded CHECK (
        NOT isempty(pause_period)
        AND NOT lower_inf(pause_period)
        AND NOT upper_inf(pause_period)
        AND (upper(pause_period) - lower(pause_period)) BETWEEN 1 AND 366
    ),
    EXCLUDE USING GIST (contract_id WITH =, pause_period WITH &&) WHERE (status IN ('ACTIVE', 'RESUMED_EARLY'))
);

COMMENT ON TABLE financing.delinquency_pauses IS
    'تجميد عدّاد التعثّر المؤقت (بديل m_loan_delinquency_action): يغطي إمهال الكوارث وإثبات إعسار المدين (Mu''sir) بموافقة 4-Eyes ومستند رسمي ومدة محددة <= 366 يوماً لمنع التجميد المفتوح أو إساءة الاستخدام.';

DROP TRIGGER IF EXISTS trg_dp_no_del ON financing.delinquency_pauses;
CREATE TRIGGER trg_dp_no_del
    BEFORE DELETE ON financing.delinquency_pauses
    FOR EACH ROW EXECUTE FUNCTION financing.fn_block_audit_erasure();

-- 2.2 `financing.contract_arrears_snapshots` (6C.4 — POJK 40/2019 One-Obligor & 3-Pillar!)
CREATE TABLE IF NOT EXISTS financing.contract_arrears_snapshots (
    snapshot_id                            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id                            UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    business_date                          DATE NOT NULL,
    bucket_id                              UUID,
    range_id                               UUID,
    raw_dpd_days                           INT NOT NULL,
    paused_days                            INT NOT NULL DEFAULT 0,
    effective_dpd_days                     INT NOT NULL,
    principal_overdue_minor                BIGINT NOT NULL DEFAULT 0,
    margin_or_ujrah_overdue_minor          BIGINT NOT NULL DEFAULT 0,
    fee_overdue_minor                      BIGINT NOT NULL DEFAULT 0,
    tawidh_overdue_minor                   BIGINT NOT NULL DEFAULT 0,
    tazir_charity_overdue_minor            BIGINT NOT NULL DEFAULT 0,
    total_overdue_minor                    BIGINT NOT NULL,
    kol_code                               TEXT NOT NULL,
    is_npa                                 BOOLEAN NOT NULL DEFAULT FALSE,
    three_pillar_override_flag             BOOLEAN NOT NULL DEFAULT FALSE,
    one_obligor_downgraded_from_contract_id UUID REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    created_at                             TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (contract_id, business_date),
    FOREIGN KEY (bucket_id, range_id)
        REFERENCES product_factory.delinquency_bucket_ranges (bucket_id, range_id) ON DELETE RESTRICT,
    CONSTRAINT chk_cas_range_needs_bucket CHECK (range_id IS NULL OR bucket_id IS NOT NULL),
    CONSTRAINT chk_cas_overdue_conservation CHECK (
        principal_overdue_minor >= 0 AND margin_or_ujrah_overdue_minor >= 0
        AND fee_overdue_minor >= 0 AND tawidh_overdue_minor >= 0 AND tazir_charity_overdue_minor >= 0
        AND total_overdue_minor = (
            principal_overdue_minor + margin_or_ujrah_overdue_minor
            + fee_overdue_minor + tawidh_overdue_minor + tazir_charity_overdue_minor
        )
    ),
    CONSTRAINT chk_cas_dpd_conservation CHECK (
        raw_dpd_days >= 0
        AND paused_days >= 0
        AND paused_days <= raw_dpd_days
        AND effective_dpd_days = (raw_dpd_days - paused_days)
        AND ((raw_dpd_days = 0 AND total_overdue_minor = 0) OR (raw_dpd_days > 0 AND total_overdue_minor > 0))
    ),
    CONSTRAINT chk_cas_kol_allowed CHECK (kol_code IN ('KOL_1', 'KOL_2', 'KOL_3', 'KOL_4', 'KOL_5')),
    CONSTRAINT chk_cas_npa_precedence CHECK (
        (kol_code IN ('KOL_3', 'KOL_4', 'KOL_5') AND is_npa = TRUE)
        OR (kol_code IN ('KOL_1', 'KOL_2'))
    ),
    CONSTRAINT chk_cas_no_self_obligor CHECK (
        one_obligor_downgraded_from_contract_id IS NULL
        OR one_obligor_downgraded_from_contract_id <> contract_id
    )
);

COMMENT ON TABLE financing.contract_arrears_snapshots IS
    'لقطات المتأخرات وتصنيف POJK 40/2019 Kolektibilitas 1–5 (بديل m_loan_arrears_aging): تحفظ توازن مكونات المتأخر بمبالغ BIGINT، وتطبّق قاعدة الطرف الواحد (One-Obligor) والأعمدة الثلاثة (> Rp 5B) وأسبقية NPA الصارمة.';

CREATE INDEX IF NOT EXISTS idx_cas_bdate_kol ON financing.contract_arrears_snapshots (business_date, kol_code);

DROP TRIGGER IF EXISTS trg_cas_no_del ON financing.contract_arrears_snapshots;
CREATE TRIGGER trg_cas_no_del
    BEFORE DELETE ON financing.contract_arrears_snapshots
    FOR EACH ROW EXECUTE FUNCTION financing.fn_block_audit_erasure();

-- 2.3 `financing.delinquency_tag_history` (6C.6 — Append-Only Markov Transition Log!)
CREATE TABLE IF NOT EXISTS financing.delinquency_tag_history (
    tag_history_id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id                     UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    business_date                   DATE NOT NULL,
    from_range_id                   UUID REFERENCES product_factory.delinquency_ranges(range_id) ON DELETE RESTRICT,
    to_range_id                     UUID REFERENCES product_factory.delinquency_ranges(range_id) ON DELETE RESTRICT,
    from_kol_code                   TEXT NOT NULL CHECK (from_kol_code IN ('KOL_1', 'KOL_2', 'KOL_3', 'KOL_4', 'KOL_5')),
    to_kol_code                     TEXT NOT NULL CHECK (to_kol_code IN ('KOL_1', 'KOL_2', 'KOL_3', 'KOL_4', 'KOL_5')),
    effective_dpd_days              INT NOT NULL CHECK (effective_dpd_days >= 0),
    trigger_reason                  TEXT NOT NULL CHECK (trigger_reason IN (
                                        'COB_AGING', 'ONE_OBLIGOR_SYNC', 'THREE_PILLAR_DOWNGRADE',
                                        'RESTRUCTURE_CURE', 'MANUAL_OVERRIDE_4EYES'
                                    )),
    consecutive_timely_installments INT NOT NULL DEFAULT 0 CHECK (consecutive_timely_installments >= 0),
    approval_ticket_id              UUID REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    recorded_by_staff_id            UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    recorded_at                     TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_dth_not_noop CHECK (from_kol_code IS DISTINCT FROM to_kol_code OR from_range_id IS DISTINCT FROM to_range_id)
);

COMMENT ON TABLE financing.delinquency_tag_history IS
    'سجل انتقالات التعثّر الإلحاقي (بديل m_loan_delinquency_tag_history): يطبّق شرط POJK 40/2019 Pasal 53 (عدم رفع KOL المعاد هيكلته فوق KOL_3 قبل 3 أقساط منتظمة متتالية) وموافقة 4-Eyes للتجاوز اليدوي.';

DROP TRIGGER IF EXISTS trg_dth_ao ON financing.delinquency_tag_history;
CREATE TRIGGER trg_dth_ao
    BEFORE UPDATE OR DELETE ON financing.delinquency_tag_history
    FOR EACH ROW EXECUTE FUNCTION financing.fn_block_audit_erasure();

-- 2.4 `financing.installment_delinquency_tags` (6C.7 — Unified `grace_days`, closes U03 B.4.1!)
CREATE TABLE IF NOT EXISTS financing.installment_delinquency_tags (
    tag_id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id          UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    schedule_id          UUID NOT NULL,
    business_date        DATE NOT NULL,
    bucket_id            UUID NOT NULL,
    range_id             UUID NOT NULL,
    installment_dpd_days INT NOT NULL CHECK (installment_dpd_days >= 0),
    overdue_amount_minor BIGINT NOT NULL CHECK (overdue_amount_minor > 0),
    created_at           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (schedule_id, business_date),
    FOREIGN KEY (contract_id, schedule_id)
        REFERENCES financing.repayment_schedules (contract_id, schedule_id) ON DELETE RESTRICT,
    FOREIGN KEY (bucket_id, range_id)
        REFERENCES product_factory.delinquency_bucket_ranges (bucket_id, range_id) ON DELETE RESTRICT
);

COMMENT ON TABLE financing.installment_delinquency_tags IS
    'وسم تعثّر القسط الفردي (بديل m_loan_installment_delinquency_tag): يوحّد أيام السماح (grace_days) من سلة المنتج ويمنع وسم قسط مسدّد أو قديم أو من عقد مختلف.';

DROP TRIGGER IF EXISTS trg_idt_no_del ON financing.installment_delinquency_tags;
CREATE TRIGGER trg_idt_no_del
    BEFORE DELETE ON financing.installment_delinquency_tags
    FOR EACH ROW EXECUTE FUNCTION financing.fn_block_audit_erasure();

-- 2.5 `financing.provisioning_runs` (1C.1 Multi-GAAP Parallel Provisioning Header)
CREATE TABLE IF NOT EXISTS financing.provisioning_runs (
    run_id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    jurisdiction_code     TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    reporting_standard    TEXT NOT NULL CHECK (reporting_standard IN (
                              'ID_PSAK_413_ECL', 'ID_OJK_PPKA', 'AAOIFI_FAS_30',
                              'MY_MFRS_9_ECL', 'SA_SAMA_IFRS_9_ECL'
                          )),
    valuation_date        DATE NOT NULL,
    run_seq               INT NOT NULL CHECK (run_seq >= 1),
    currency_code         TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    uses_tvm_discounting  BOOLEAN NOT NULL,
    total_ead_minor       BIGINT NOT NULL DEFAULT 0 CHECK (total_ead_minor >= 0),
    total_provision_minor BIGINT NOT NULL DEFAULT 0 CHECK (total_provision_minor >= 0),
    gl_batch_ref          BIGINT, -- Logical pointer ONLY (ZERO FK to accounting!)
    approval_ticket_id    UUID REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    created_by_staff_id   UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    status                TEXT NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT', 'COMPUTED', 'APPROVED_POSTED', 'SUPERSEDED')),
    created_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (jurisdiction_code, reporting_standard, valuation_date, run_seq),
    CONSTRAINT chk_prov_run_tvm_firewall CHECK (
        (reporting_standard IN ('ID_PSAK_413_ECL', 'ID_OJK_PPKA', 'AAOIFI_FAS_30') AND uses_tvm_discounting = FALSE)
        OR (reporting_standard IN ('MY_MFRS_9_ECL', 'SA_SAMA_IFRS_9_ECL')          AND uses_tvm_discounting = TRUE)
    ),
    CONSTRAINT chk_prov_run_jurisdiction_matrix CHECK (
        (reporting_standard IN ('ID_PSAK_413_ECL', 'ID_OJK_PPKA') AND jurisdiction_code = 'ID')
        OR (reporting_standard = 'AAOIFI_FAS_30'                  AND jurisdiction_code IN ('BH', 'ID'))
        OR (reporting_standard = 'MY_MFRS_9_ECL'                  AND jurisdiction_code IN ('MY', 'ID'))
        OR (reporting_standard = 'SA_SAMA_IFRS_9_ECL'             AND jurisdiction_code IN ('SA', 'ID'))
    )
);

COMMENT ON TABLE financing.provisioning_runs IS
    'تشغيلات مخصصات خسائر التمويل المتوازية متعددة المعايير (PSAK 413 CKPN / OJK PPKA / AAOIFI FAS 30 / MFRS 9 / SAMA IFRS 9): تحظر خصم القيمة الزمنية للنقود TVM في المعايير الإسلامية وتختم الإجماليات قبل الاعتماد.';

DROP TRIGGER IF EXISTS trg_pr_no_del ON financing.provisioning_runs;
CREATE TRIGGER trg_pr_no_del
    BEFORE DELETE ON financing.provisioning_runs
    FOR EACH ROW EXECUTE FUNCTION financing.fn_block_audit_erasure();

-- 2.6 `financing.provisioning_entries` (1C.1 — Strictly Append-Only per-contract lines!)
CREATE TABLE IF NOT EXISTS financing.provisioning_entries (
    entry_id                           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    run_id                             UUID NOT NULL REFERENCES financing.provisioning_runs(run_id) ON DELETE RESTRICT,
    contract_id                        UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    ifrs_stage                         SMALLINT NOT NULL CHECK (ifrs_stage IN (1, 2, 3)),
    kol_code                           TEXT NOT NULL CHECK (kol_code IN ('KOL_1', 'KOL_2', 'KOL_3', 'KOL_4', 'KOL_5')),
    ead_minor                          BIGINT NOT NULL CHECK (ead_minor >= 0),
    eligible_collateral_deduction_minor BIGINT NOT NULL DEFAULT 0 CHECK (eligible_collateral_deduction_minor >= 0),
    net_exposure_minor                 BIGINT NOT NULL CHECK (net_exposure_minor >= 0),
    pd_bps                             INT CHECK (pd_bps IS NULL OR pd_bps BETWEEN 0 AND 10000),
    lgd_bps                            INT CHECK (lgd_bps IS NULL OR lgd_bps BETWEEN 0 AND 10000),
    statutory_rate_bps                 INT CHECK (statutory_rate_bps IS NULL OR statutory_rate_bps BETWEEN 0 AND 10000),
    tvm_discount_factor_bps            INT NOT NULL DEFAULT 10000 CHECK (tvm_discount_factor_bps BETWEEN 1 AND 10000),
    provision_amount_minor             BIGINT NOT NULL CHECK (provision_amount_minor >= 0),
    profit_in_suspense_minor           BIGINT NOT NULL DEFAULT 0 CHECK (profit_in_suspense_minor >= 0),
    contra_asset_gl_code               TEXT NOT NULL,
    suspense_gl_code                   TEXT,
    created_at                         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (run_id, contract_id),
    CONSTRAINT chk_pe_exposure_conservation CHECK (
        eligible_collateral_deduction_minor <= ead_minor
        AND net_exposure_minor = (ead_minor - eligible_collateral_deduction_minor)
    )
);

COMMENT ON TABLE financing.provisioning_entries IS
    'تفاصيل مخصص كل عقد (إلحاق فقط): تطابق حسابات Contra-Asset الحقيقية في 003، تعزل القرض الحسن الاجتماعي 124200 إلى 262400 (حظر 721100)، وتطبّق خصم الضمان القانوني POJK 40/2019 (بلا خصم في KOL_1) وأرباح FAS 30 المعلّقة.';

DROP TRIGGER IF EXISTS trg_pe_ao ON financing.provisioning_entries;
CREATE TRIGGER trg_pe_ao
    BEFORE UPDATE OR DELETE ON financing.provisioning_entries
    FOR EACH ROW EXECUTE FUNCTION financing.fn_block_audit_erasure();

-- 2.6b Widen `product_factory.covenant_breach_rules` thresholds to allow DSCR > 1.00x (e.g. 1.20x = 12000 bps!)
ALTER TABLE product_factory.covenant_breach_rules
    DROP CONSTRAINT IF EXISTS covenant_breach_rules_near_breach_threshold_bps_check,
    DROP CONSTRAINT IF EXISTS covenant_breach_rules_breach_threshold_bps_check,
    ADD CONSTRAINT covenant_breach_rules_near_breach_threshold_bps_check CHECK (near_breach_threshold_bps BETWEEN 0 AND 1000000),
    ADD CONSTRAINT covenant_breach_rules_breach_threshold_bps_check CHECK (breach_threshold_bps BETWEEN 0 AND 1000000);

-- 2.7 `financing.covenant_monitoring_schedules` (6D EWS — ZERO Ribawi Rate Hikes!)
CREATE TABLE IF NOT EXISTS financing.covenant_monitoring_schedules (
    schedule_id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id           UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    rule_id               UUID NOT NULL REFERENCES product_factory.covenant_breach_rules(rule_id) ON DELETE RESTRICT,
    eval_period           DATERANGE NOT NULL,
    actual_metric_bps     INT CHECK (actual_metric_bps IS NULL OR actual_metric_bps BETWEEN -1000000 AND 10000000),
    health_state          TEXT NOT NULL DEFAULT 'HEALTHY' CHECK (health_state IN ('HEALTHY', 'NEAR_BREACH', 'BREACH', 'CURED', 'WAIVED')),
    zakat_hawl_base_minor BIGINT NOT NULL DEFAULT 0 CHECK (zakat_hawl_base_minor >= 0),
    zakat_hawl_due_minor  BIGINT NOT NULL DEFAULT 0 CHECK (zakat_hawl_due_minor >= 0),
    evaluated_on          DATE,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (contract_id, schedule_id),
    CONSTRAINT chk_cms_bounded CHECK (
        NOT isempty(eval_period) AND NOT lower_inf(eval_period) AND NOT upper_inf(eval_period)
    ),
    CONSTRAINT chk_cms_zakat_bounds CHECK (zakat_hawl_due_minor <= zakat_hawl_base_minor),
    EXCLUDE USING GIST (contract_id WITH =, rule_id WITH =, eval_period WITH &&)
);

COMMENT ON TABLE financing.covenant_monitoring_schedules IS
    'جدول مراقبة العهود المالية والإنذار المبكر EWS (بديل جداول m_wc_loan_breach*): يدعم قيم DSCR السالبة والفائقة 100% وخطاف حول الزكاة بتقريب CEIL دون أي زيادة ربوية في السعر.';

DROP TRIGGER IF EXISTS trg_cms_no_del ON financing.covenant_monitoring_schedules;
CREATE TRIGGER trg_cms_no_del
    BEFORE DELETE ON financing.covenant_monitoring_schedules
    FOR EACH ROW EXECUTE FUNCTION financing.fn_block_audit_erasure();

-- 2.8 `financing.covenant_breach_events` (6D — Strictly Append-Only EWS Event Log!)
CREATE TABLE IF NOT EXISTS financing.covenant_breach_events (
    event_id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    contract_id             UUID NOT NULL REFERENCES financing.contracts(contract_id) ON DELETE RESTRICT,
    schedule_id             UUID NOT NULL,
    from_state              TEXT NOT NULL CHECK (from_state IN ('HEALTHY', 'NEAR_BREACH', 'BREACH', 'CURED', 'WAIVED')),
    to_state                TEXT NOT NULL CHECK (to_state IN ('HEALTHY', 'NEAR_BREACH', 'BREACH', 'CURED', 'WAIVED')),
    remediation_action_kind TEXT NOT NULL CHECK (remediation_action_kind IN (
                                'RM_CALL_VISIT', 'CASH_SWEEP_ESCROW', 'COLLATERAL_TOPUP_REQUEST',
                                'LIMIT_FREEZE_DRAWDOWN', 'RESTRUCTURING_REVIEW',
                                'SHARIA_AUDIT_ESCALATION', 'WAIVER_APPROVED_4EYES'
                            )),
    approval_ticket_id      UUID REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    evidence_doc_id         UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    recorded_by_staff_id    UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    notes                   TEXT,
    recorded_at             TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    FOREIGN KEY (contract_id, schedule_id)
        REFERENCES financing.covenant_monitoring_schedules (contract_id, schedule_id) ON DELETE RESTRICT,
    CONSTRAINT chk_cbe_no_breach_teleport CHECK (NOT (from_state = 'BREACH' AND to_state = 'HEALTHY')),
    CONSTRAINT chk_cbe_waived_action CHECK (to_state <> 'WAIVED' OR remediation_action_kind = 'WAIVER_APPROVED_4EYES')
);

COMMENT ON TABLE financing.covenant_breach_events IS
    'سجل أحداث الإخلال بالعهود المالية وإجراءات المعالجة الشرعية (إلحاق فقط — صفر غرامات فائدة): يمنع القفز من BREACH إلى HEALTHY مباشرةً ويشترط موافقة 4-Eyes ومستنداً رسمياً للإعفاء.';

DROP TRIGGER IF EXISTS trg_cbe_ao ON financing.covenant_breach_events;
CREATE TRIGGER trg_cbe_ao
    BEFORE UPDATE OR DELETE ON financing.covenant_breach_events
    FOR EACH ROW EXECUTE FUNCTION financing.fn_block_audit_erasure();

-- ============================================================================
-- SECTION 3: CORE DOMAIN TRIGGERS FOR `Slice 012`
-- ============================================================================

-- 3.1 `delinquency_pauses` guard
CREATE OR REPLACE FUNCTION financing.fn_guard_delinquency_pause()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, party, security_iam, platform_ops, doc_registry, pg_catalog
AS $$
DECLARE
    v_c financing.contracts%ROWTYPE;
    v_p RECORD;
BEGIN
    SELECT * INTO v_c FROM financing.contracts WHERE contract_id = NEW.contract_id;
    IF v_c.lifecycle_status NOT IN ('ACTIVE', 'RESTRUCTURED_ACTIVE') THEN
        RAISE EXCEPTION 'PAUSE_INVALID_CONTRACT_STATUS: contract % is % (ACTIVE required).', v_c.contract_no, v_c.lifecycle_status;
    END IF;
    IF lower(NEW.pause_period) < v_c.akad_date THEN
        RAISE EXCEPTION 'PAUSE_BEFORE_AKAD_DATE: pause starts % before akad_date %.', lower(NEW.pause_period), v_c.akad_date;
    END IF;
    IF security_iam.fn_staff_is_self_dealing_party(NEW.created_by_staff_id, v_c.customer_party_id) THEN
        RAISE EXCEPTION 'SELF_DEALING_CIF_BLOCKED: staff % cannot create delinquency pause on own/related CIF.', NEW.created_by_staff_id;
    END IF;
    IF NOT doc_registry.fn_document_exists(NEW.supporting_doc_id) THEN
        RAISE EXCEPTION 'SUPPORTING_DOC_REQUIRED: valid supporting_doc_id required for delinquency pause.';
    END IF;
    IF NEW.status IN ('ACTIVE', 'RESUMED_EARLY') THEN
        IF NEW.approval_ticket_id IS NULL OR NOT platform_ops.fn_approval_ticket_is_approved(NEW.approval_ticket_id) THEN
            RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: active delinquency pause requires approved approval_ticket_id.';
        END IF;
    END IF;
    IF NEW.solvency_basis = 'MUSIR_PROVEN_INSOLVENCY' THEN
        SELECT * INTO v_p FROM party.fn_trg_get_party_compliance(v_c.customer_party_id);
        IF COALESCE(v_p.solvency_status, 'UNKNOWN') <> 'INSOLVENT_DISTRESSED' THEN
            RAISE EXCEPTION 'MUSIR_SOLVENCY_MISMATCH: party % solvency_status is % (INSOLVENT_DISTRESSED required).',
                v_c.customer_party_id, COALESCE(v_p.solvency_status, 'UNKNOWN');
        END IF;
    END IF;
    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_dp_guard ON financing.delinquency_pauses;
CREATE TRIGGER trg_dp_guard
    BEFORE INSERT OR UPDATE ON financing.delinquency_pauses
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_delinquency_pause();

-- 3.2 `contract_arrears_snapshots` guard (POJK 40/2019 3-Pillar & One-Obligor!)
CREATE OR REPLACE FUNCTION financing.fn_guard_contract_arrears_snapshot()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, product_factory, pg_catalog
AS $$
DECLARE
    v_c         financing.contracts%ROWTYPE;
    v_src_c     financing.contracts%ROWTYPE;
    v_bucket    product_factory.delinquency_buckets%ROWTYPE;
    v_range     product_factory.delinquency_ranges%ROWTYPE;
    v_dbr_range INT4RANGE;
    v_agg_exp   BIGINT := 0;
    v_src_kol   TEXT;
    v_exp_npa   BOOLEAN;
BEGIN
    SELECT * INTO v_c FROM financing.contracts WHERE contract_id = NEW.contract_id;

    IF NEW.bucket_id IS NOT NULL THEN
        SELECT * INTO v_bucket FROM product_factory.delinquency_buckets WHERE bucket_id = NEW.bucket_id;
        IF v_bucket.jurisdiction_code <> v_c.jurisdiction_code THEN
            RAISE EXCEPTION 'DELINQUENCY_JURISDICTION_MISMATCH: bucket (%) <> contract (%).',
                v_bucket.jurisdiction_code, v_c.jurisdiction_code;
        END IF;
    END IF;

    IF NEW.range_id IS NOT NULL THEN
        SELECT dbr.dpd_range INTO v_dbr_range
        FROM product_factory.delinquency_bucket_ranges dbr
        WHERE dbr.bucket_id = NEW.bucket_id AND dbr.range_id = NEW.range_id;
        SELECT * INTO v_range FROM product_factory.delinquency_ranges WHERE range_id = NEW.range_id;

        IF NOT (NEW.effective_dpd_days <@ v_dbr_range) THEN
            RAISE EXCEPTION 'SNAPSHOT_DPD_OUT_OF_RANGE: effective_dpd % not in range %.',
                NEW.effective_dpd_days, v_dbr_range;
        END IF;
        v_exp_npa := ((NEW.kol_code IN ('KOL_3', 'KOL_4', 'KOL_5')) OR v_range.is_npa_trigger);
        IF NEW.is_npa <> v_exp_npa THEN
            RAISE EXCEPTION 'SNAPSHOT_NPA_FLAG_MISMATCH: expected is_npa=% for kol=% / range_trigger=%.',
                v_exp_npa, NEW.kol_code, v_range.is_npa_trigger;
        END IF;
        IF financing.fn_kol_rank(NEW.kol_code) < financing.fn_kol_rank(COALESCE(v_range.kol_code, 'KOL_1')) THEN
            RAISE EXCEPTION 'SNAPSHOT_KOL_UPGRADE_FORBIDDEN: cannot upgrade % above range floor %.',
                NEW.kol_code, v_range.kol_code;
        END IF;
    END IF;

    IF NEW.three_pillar_override_flag AND v_c.jurisdiction_code = 'ID' THEN
        SELECT COALESCE(SUM(GREATEST(c.principal_minor, c.outstanding_principal_minor)), 0)
        INTO v_agg_exp
        FROM financing.contracts c
        WHERE c.customer_party_id = v_c.customer_party_id
          AND c.jurisdiction_code = 'ID'
          AND c.lifecycle_status IN ('ACTIVE', 'RESTRUCTURED_ACTIVE');
        IF v_agg_exp <= 500000000000 THEN
            RAISE EXCEPTION 'POJK40_THREE_PILLAR_BELOW_5B_FORBIDDEN: aggregate ID exposure % <= Rp 5B (500,000,000,000 minor units).',
                v_agg_exp;
        END IF;
    END IF;

    IF NEW.one_obligor_downgraded_from_contract_id IS NOT NULL THEN
        SELECT * INTO v_src_c FROM financing.contracts WHERE contract_id = NEW.one_obligor_downgraded_from_contract_id;
        IF NOT FOUND OR v_src_c.customer_party_id <> v_c.customer_party_id THEN
            RAISE EXCEPTION 'ONE_OBLIGOR_PARTY_MISMATCH: source contract does not belong to same customer_party_id.';
        END IF;
        IF v_src_c.lifecycle_status NOT IN ('ACTIVE', 'RESTRUCTURED_ACTIVE') THEN
            RAISE EXCEPTION 'ONE_OBLIGOR_SOURCE_INACTIVE: source contract % is %.', v_src_c.contract_no, v_src_c.lifecycle_status;
        END IF;
        SELECT s.kol_code INTO v_src_kol
        FROM financing.contract_arrears_snapshots s
        WHERE s.contract_id = v_src_c.contract_id AND s.business_date = NEW.business_date;
        IF v_src_kol IS NOT NULL AND financing.fn_kol_rank(NEW.kol_code) < financing.fn_kol_rank(v_src_kol) THEN
            RAISE EXCEPTION 'ONE_OBLIGOR_KOL_MISMATCH: downgraded KOL % must be >= source contract KOL %.', NEW.kol_code, v_src_kol;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_cas_guard ON financing.contract_arrears_snapshots;
CREATE TRIGGER trg_cas_guard
    BEFORE INSERT OR UPDATE ON financing.contract_arrears_snapshots
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_contract_arrears_snapshot();

-- 3.3 `delinquency_tag_history` guard (POJK 40/2019 Pasal 53 cure cap!)
CREATE OR REPLACE FUNCTION financing.fn_guard_delinquency_tag_history()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, platform_ops, pg_catalog
AS $$
DECLARE v_jur TEXT;
BEGIN
    SELECT jurisdiction_code INTO v_jur FROM financing.contracts WHERE contract_id = NEW.contract_id;
    IF NEW.trigger_reason = 'MANUAL_OVERRIDE_4EYES' THEN
        IF NEW.approval_ticket_id IS NULL OR NOT platform_ops.fn_approval_ticket_is_approved(NEW.approval_ticket_id) THEN
            RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: MANUAL_OVERRIDE_4EYES requires approved approval_ticket_id.';
        END IF;
    END IF;
    IF NEW.trigger_reason = 'RESTRUCTURE_CURE'
       AND v_jur = 'ID'
       AND NEW.from_kol_code IN ('KOL_3', 'KOL_4', 'KOL_5')
       AND NEW.to_kol_code IN ('KOL_1', 'KOL_2')
       AND NEW.consecutive_timely_installments < 3 THEN
        RAISE EXCEPTION 'POJK40_PASAL53_CURE_CAP: restructured NPF (%) cannot cure to % with only % timely installment(s) (min 3 required).',
            NEW.from_kol_code, NEW.to_kol_code, NEW.consecutive_timely_installments;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_dth_guard ON financing.delinquency_tag_history;
CREATE TRIGGER trg_dth_guard
    BEFORE INSERT ON financing.delinquency_tag_history
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_delinquency_tag_history();

-- 3.4 `installment_delinquency_tags` guard (unified `grace_days`!)
CREATE OR REPLACE FUNCTION financing.fn_guard_installment_delinquency_tag()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, product_factory, pg_catalog
AS $$
DECLARE
    v_c         financing.contracts%ROWTYPE;
    v_sched     financing.repayment_schedules%ROWTYPE;
    v_is_cur    BOOLEAN;
    v_bucket    product_factory.delinquency_buckets%ROWTYPE;
    v_range     product_factory.delinquency_ranges%ROWTYPE;
    v_dbr_range INT4RANGE;
    v_rem       BIGINT;
BEGIN
    SELECT * INTO v_c FROM financing.contracts WHERE contract_id = NEW.contract_id;
    SELECT * INTO v_bucket FROM product_factory.delinquency_buckets WHERE bucket_id = NEW.bucket_id;
    IF v_bucket.jurisdiction_code <> v_c.jurisdiction_code THEN
        RAISE EXCEPTION 'DELINQUENCY_JURISDICTION_MISMATCH: bucket (%) <> contract (%).',
            v_bucket.jurisdiction_code, v_c.jurisdiction_code;
    END IF;

    SELECT * INTO v_sched FROM financing.repayment_schedules WHERE schedule_id = NEW.schedule_id;
    SELECT is_current INTO v_is_cur FROM financing.schedule_versions WHERE version_id = v_sched.version_id;
    IF NOT COALESCE(v_is_cur, FALSE) THEN
        RAISE EXCEPTION 'SUPERSEDED_SCHEDULE_TAG_FORBIDDEN: schedule % belongs to a non-current version.', NEW.schedule_id;
    END IF;
    IF v_sched.is_fully_paid THEN
        RAISE EXCEPTION 'PAID_INSTALLMENT_TAG_FORBIDDEN: schedule % is already fully paid.', NEW.schedule_id;
    END IF;

    SELECT dbr.dpd_range INTO v_dbr_range
    FROM product_factory.delinquency_bucket_ranges dbr
    WHERE dbr.bucket_id = NEW.bucket_id AND dbr.range_id = NEW.range_id;
    SELECT * INTO v_range FROM product_factory.delinquency_ranges WHERE range_id = NEW.range_id;

    IF v_range.min_age_days > 0 AND NEW.installment_dpd_days <= v_bucket.grace_days THEN
        RAISE EXCEPTION 'GRACE_DAYS_NOT_EXCEEDED: installment_dpd % <= bucket grace_days %.',
            NEW.installment_dpd_days, v_bucket.grace_days;
    END IF;
    IF NOT (NEW.installment_dpd_days <@ v_dbr_range) THEN
        RAISE EXCEPTION 'INSTALLMENT_DPD_OUT_OF_RANGE: % not in %.', NEW.installment_dpd_days, v_dbr_range;
    END IF;

    v_rem := (v_sched.principal_due_minor - v_sched.principal_paid_minor)
           + (v_sched.margin_or_ujrah_due_minor - v_sched.margin_or_ujrah_paid_minor - v_sched.ibra_waived_margin_minor)
           + (v_sched.fee_due_minor - v_sched.fee_paid_minor);
    IF NEW.overdue_amount_minor > v_rem THEN
        RAISE EXCEPTION 'INSTALLMENT_OVERDUE_EXCEEDS_REMAINING: % > %.', NEW.overdue_amount_minor, v_rem;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_idt_guard ON financing.installment_delinquency_tags;
CREATE TRIGGER trg_idt_guard
    BEFORE INSERT OR UPDATE ON financing.installment_delinquency_tags
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_installment_delinquency_tag();

-- 3.5 `provisioning_runs` & `provisioning_entries` guards
CREATE OR REPLACE FUNCTION financing.fn_guard_provisioning_run()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, platform_ops, pg_catalog
AS $$
DECLARE
    v_cnt      INT;
    v_sum_ead  BIGINT;
    v_sum_prov BIGINT;
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NEW.status <> 'DRAFT' OR NEW.total_ead_minor <> 0 OR NEW.total_provision_minor <> 0 THEN
            RAISE EXCEPTION 'PROVISIONING_RUN_GENESIS_INVALID: new run must start in DRAFT with zero totals.';
        END IF;
        RETURN NEW;
    END IF;

    IF NEW.jurisdiction_code <> OLD.jurisdiction_code
       OR NEW.reporting_standard <> OLD.reporting_standard
       OR NEW.valuation_date <> OLD.valuation_date
       OR NEW.run_seq <> OLD.run_seq
       OR NEW.currency_code <> OLD.currency_code
       OR NEW.uses_tvm_discounting <> OLD.uses_tvm_discounting THEN
        RAISE EXCEPTION 'PROVISIONING_RUN_IDENTITY_IMMUTABLE: run header identity cannot change.';
    END IF;

    IF OLD.status = 'SUPERSEDED'
       OR (OLD.status = 'APPROVED_POSTED' AND NEW.status NOT IN ('APPROVED_POSTED', 'SUPERSEDED'))
       OR (OLD.status = 'COMPUTED' AND NEW.status NOT IN ('COMPUTED', 'APPROVED_POSTED', 'SUPERSEDED'))
       OR (OLD.status = 'DRAFT' AND NEW.status NOT IN ('DRAFT', 'COMPUTED')) THEN
        RAISE EXCEPTION 'PROVISIONING_RUN_FSM_VIOLATION: illegal transition % -> %.', OLD.status, NEW.status;
    END IF;

    IF NEW.status IN ('COMPUTED', 'APPROVED_POSTED') THEN
        SELECT COUNT(*), COALESCE(SUM(ead_minor), 0), COALESCE(SUM(provision_amount_minor), 0)
        INTO v_cnt, v_sum_ead, v_sum_prov
        FROM financing.provisioning_entries
        WHERE run_id = NEW.run_id;

        IF v_cnt < 1 THEN
            RAISE EXCEPTION 'PROVISIONING_RUN_EMPTY: cannot seal run % with 0 entries.', NEW.run_id;
        END IF;
        IF NEW.total_ead_minor <> v_sum_ead OR NEW.total_provision_minor <> v_sum_prov THEN
            RAISE EXCEPTION 'PROVISIONING_RUN_HEADER_DRIFT: header (ead=%, prov=%) <> sum(entries) (ead=%, prov=%).',
                NEW.total_ead_minor, NEW.total_provision_minor, v_sum_ead, v_sum_prov;
        END IF;
    END IF;

    IF NEW.status = 'APPROVED_POSTED' AND OLD.status <> 'APPROVED_POSTED' THEN
        IF NEW.approval_ticket_id IS NULL OR NOT platform_ops.fn_approval_ticket_is_approved(NEW.approval_ticket_id) THEN
            RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: APPROVED_POSTED run requires approved approval_ticket_id.';
        END IF;
        IF NEW.reporting_standard <> 'ID_OJK_PPKA' AND NEW.gl_batch_ref IS NULL THEN
            RAISE EXCEPTION 'GL_BATCH_REF_REQUIRED: GAAP standard % requires gl_batch_ref when APPROVED_POSTED.', NEW.reporting_standard;
        END IF;
    END IF;

    NEW.updated_at := clock_timestamp();
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_pr_guard ON financing.provisioning_runs;
CREATE TRIGGER trg_pr_guard
    BEFORE INSERT OR UPDATE ON financing.provisioning_runs
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_provisioning_run();

CREATE OR REPLACE FUNCTION financing.fn_guard_provisioning_entry()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, product_factory, collateral, pg_catalog
AS $$
DECLARE
    v_run         financing.provisioning_runs%ROWTYPE;
    v_c           financing.contracts%ROWTYPE;
    v_ctrl_gl     TEXT;
    v_part_mode   TEXT;
    v_is_social   BOOLEAN := FALSE;
    v_exp_gl      TEXT;
    v_exp_prov    BIGINT;
    v_col_ids     UUID[];
    v_lien_ids    UUID[];
    v_allocs      BIGINT[];
    v_max_col     BIGINT := 0;
    v_min_rate    INT;
    v_exp_susp_gl TEXT;
BEGIN
    SELECT * INTO v_run FROM financing.provisioning_runs WHERE run_id = NEW.run_id FOR UPDATE;
    IF NOT FOUND OR v_run.status <> 'DRAFT' THEN
        RAISE EXCEPTION 'PROVISIONING_RUN_SEALED: cannot insert entries into run % (status=%).', NEW.run_id, COALESCE(v_run.status, 'MISSING');
    END IF;

    SELECT * INTO v_c FROM financing.contracts WHERE contract_id = NEW.contract_id;
    IF v_c.currency_code <> v_run.currency_code THEN
        RAISE EXCEPTION 'PROVISIONING_CURRENCY_MISMATCH: contract % (%) <> run (%).',
            v_c.contract_no, v_c.currency_code, v_run.currency_code;
    END IF;

    SELECT control_gl_code INTO v_ctrl_gl FROM product_factory.financing_products WHERE product_id = v_c.product_id;
    SELECT partnership_mode INTO v_part_mode FROM financing.partnership_terms WHERE contract_id = v_c.contract_id;
    v_is_social := (v_ctrl_gl = '124200');

    v_exp_gl := financing.fn_resolve_contract_contra_asset_gl(
        v_c.sharia_contract_type, v_is_social, v_c.currency_code, COALESCE(v_part_mode, 'MUSYARAKAH_MMQ')
    );
    IF NEW.contra_asset_gl_code <> v_exp_gl THEN
        RAISE EXCEPTION 'CONTRA_ASSET_GL_MISMATCH: expected % for % (social=%, ccy=%), got %.',
            v_exp_gl, v_c.sharia_contract_type, v_is_social, v_c.currency_code, NEW.contra_asset_gl_code;
    END IF;

    -- POJK 40/2019 PPKA collateral deduction & statutory floors
    IF v_run.reporting_standard = 'ID_OJK_PPKA' THEN
        v_min_rate := CASE NEW.kol_code
            WHEN 'KOL_1' THEN 100
            WHEN 'KOL_2' THEN 500
            WHEN 'KOL_3' THEN 1500
            WHEN 'KOL_4' THEN 5000
            ELSE 10000
        END;
        IF COALESCE(NEW.statutory_rate_bps, -1) < v_min_rate THEN
            RAISE EXCEPTION 'POJK40_PPKA_RATE_BELOW_FLOOR: % requires >= % bps (got %).',
                NEW.kol_code, v_min_rate, NEW.statutory_rate_bps;
        END IF;
        IF NEW.kol_code = 'KOL_1' AND NEW.eligible_collateral_deduction_minor <> 0 THEN
            RAISE EXCEPTION 'POJK40_PPKA_UMUM_NO_COLLATERAL_DEDUCTION: KOL_1 PPKA Umum cannot deduct collateral.';
        END IF;
        IF NEW.kol_code <> 'KOL_1' AND NEW.eligible_collateral_deduction_minor > 0 THEN
            SELECT array_agg(cl.collateral_id), array_agg(cl.lien_id), array_agg(cl.allocated_coverage_minor)
            INTO v_col_ids, v_lien_ids, v_allocs
            FROM financing.contract_collateral_links cl
            WHERE cl.contract_id = v_c.contract_id AND cl.status = 'ACTIVE';

            v_max_col := collateral.fn_trg_get_max_eligible_collateral_minor(
                v_col_ids, v_lien_ids, v_allocs, v_run.valuation_date, v_run.currency_code
            );
            IF NEW.eligible_collateral_deduction_minor > LEAST(NEW.ead_minor, v_max_col) THEN
                RAISE EXCEPTION 'POJK40_COLLATERAL_DEDUCTION_EXCEEDS_CAP: deduction % > max eligible %.',
                    NEW.eligible_collateral_deduction_minor, LEAST(NEW.ead_minor, v_max_col);
            END IF;
        END IF;
    END IF;

    -- Exact BIGINT provision calculation check
    v_exp_prov := financing.fn_compute_provision_amount_minor(
        v_run.reporting_standard, v_run.uses_tvm_discounting, NEW.net_exposure_minor,
        NEW.pd_bps, NEW.lgd_bps, NEW.statutory_rate_bps, NEW.tvm_discount_factor_bps
    );
    IF NEW.provision_amount_minor <> v_exp_prov THEN
        RAISE EXCEPTION 'PROVISION_AMOUNT_MISMATCH: expected % minor units, got %.', v_exp_prov, NEW.provision_amount_minor;
    END IF;

    -- AAOIFI FAS 30 Stage-3 Profit-in-Suspense rules (exact 003 *400 accounts ONLY!)
    IF v_c.sharia_contract_type = 'QARDH' THEN
        IF NEW.profit_in_suspense_minor <> 0 OR NEW.suspense_gl_code IS NOT NULL THEN
            RAISE EXCEPTION 'SHARIA_QARDH_SUSPENSE_PROFIT_FORBIDDEN: Qardh cannot carry profit in suspense.';
        END IF;
    ELSIF v_run.reporting_standard <> 'AAOIFI_FAS_30' OR NEW.ifrs_stage IN (1, 2) THEN
        IF NEW.profit_in_suspense_minor <> 0 OR NEW.suspense_gl_code IS NOT NULL THEN
            RAISE EXCEPTION 'SUSPENSE_ONLY_ON_FAS30_STAGE3: profit_in_suspense_minor/suspense_gl_code forbidden on % Stage %.',
                v_run.reporting_standard, NEW.ifrs_stage;
        END IF;
    ELSE
        v_exp_susp_gl := CASE v_c.sharia_contract_type
            WHEN 'MURABAHA' THEN '121400'
            WHEN 'MUTAJARA' THEN '125400'
            WHEN 'TAWARRUQ' THEN '126400'
            ELSE NULL
        END;
        IF v_exp_susp_gl IS NULL THEN
            IF NEW.profit_in_suspense_minor <> 0 OR NEW.suspense_gl_code IS NOT NULL THEN
                RAISE EXCEPTION 'OBS_SUSPENSE_ONLY_FOR_CONTRACT: % uses off-BS 914100/924100, not on-BS suspense GL.',
                    v_c.sharia_contract_type;
            END IF;
        ELSIF NEW.profit_in_suspense_minor > 0 AND NEW.suspense_gl_code IS DISTINCT FROM v_exp_susp_gl THEN
            RAISE EXCEPTION 'SUSPENSE_GL_MISMATCH: expected % for % Stage 3, got %.',
                v_exp_susp_gl, v_c.sharia_contract_type, NEW.suspense_gl_code;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_pe_guard ON financing.provisioning_entries;
CREATE TRIGGER trg_pe_guard
    BEFORE INSERT ON financing.provisioning_entries
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_provisioning_entry();

-- 3.6 `covenant_monitoring_schedules` & `covenant_breach_events` guards
CREATE OR REPLACE FUNCTION financing.fn_guard_covenant_schedule()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, product_factory, ref_data, pg_catalog
AS $$
DECLARE
    v_c       financing.contracts%ROWTYPE;
    v_rule    product_factory.covenant_breach_rules%ROWTYPE;
    v_exp_zkt BIGINT;
BEGIN
    SELECT * INTO v_c FROM financing.contracts WHERE contract_id = NEW.contract_id;
    SELECT * INTO v_rule FROM product_factory.covenant_breach_rules WHERE rule_id = NEW.rule_id;
    IF v_rule.jurisdiction_code <> v_c.jurisdiction_code THEN
        RAISE EXCEPTION 'COVENANT_JURISDICTION_MISMATCH: rule (%) <> contract (%).',
            v_rule.jurisdiction_code, v_c.jurisdiction_code;
    END IF;

    IF TG_OP = 'UPDATE' AND OLD.health_state = 'BREACH' AND NEW.health_state = 'HEALTHY' THEN
        RAISE EXCEPTION 'EWS_ILLEGAL_STATE_TRANSITION: BREACH must transition via CURED or WAIVED, never directly to HEALTHY.';
    END IF;

    IF v_rule.metric_kind IN ('MIN_CASH_COLLECTION_BPS', 'SALES_VOLUME_RATIO_BPS', 'DSCR_FLOOR_BPS')
       AND NEW.actual_metric_bps IS NOT NULL
       AND NEW.actual_metric_bps < v_rule.breach_threshold_bps
       AND NEW.health_state = 'HEALTHY' THEN
        RAISE EXCEPTION 'EWS_HEALTHY_BELOW_THRESHOLD: actual_metric_bps % < breach_threshold_bps %.',
            NEW.actual_metric_bps, v_rule.breach_threshold_bps;
    END IF;

    IF v_rule.metric_kind = 'ZAKAT_HAWL_AUDIT' AND NEW.zakat_hawl_base_minor > 0 THEN
        v_exp_zkt := ref_data.fn_compute_zakat_due_minor(
            NEW.zakat_hawl_base_minor, 250, TRUE, TRUE, 365.25, 354, 'CEIL_AHABBU_LIL_FUQARA', 0
        );
        IF NEW.zakat_hawl_due_minor <> v_exp_zkt THEN
            RAISE EXCEPTION 'EWS_ZAKAT_DUE_MISMATCH: expected CEIL solar Zakat % minor units, got %.',
                v_exp_zkt, NEW.zakat_hawl_due_minor;
        END IF;
    END IF;

    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_cms_guard ON financing.covenant_monitoring_schedules;
CREATE TRIGGER trg_cms_guard
    BEFORE INSERT OR UPDATE ON financing.covenant_monitoring_schedules
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_covenant_schedule();

CREATE OR REPLACE FUNCTION financing.fn_guard_covenant_breach_event()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = financing, security_iam, platform_ops, doc_registry, pg_catalog
AS $$
DECLARE v_cust UUID;
BEGIN
    SELECT customer_party_id INTO v_cust FROM financing.contracts WHERE contract_id = NEW.contract_id;
    IF security_iam.fn_staff_is_self_dealing_party(NEW.recorded_by_staff_id, v_cust) THEN
        RAISE EXCEPTION 'SELF_DEALING_CIF_BLOCKED: staff % cannot record EWS event on own/related CIF.', NEW.recorded_by_staff_id;
    END IF;
    IF NEW.remediation_action_kind = 'WAIVER_APPROVED_4EYES' OR NEW.to_state = 'WAIVED' THEN
        IF NEW.approval_ticket_id IS NULL OR NOT platform_ops.fn_approval_ticket_is_approved(NEW.approval_ticket_id) THEN
            RAISE EXCEPTION 'APPROVAL_TICKET_REQUIRED: EWS waiver requires approved approval_ticket_id.';
        END IF;
        IF NEW.evidence_doc_id IS NULL OR NOT doc_registry.fn_document_exists(NEW.evidence_doc_id) THEN
            RAISE EXCEPTION 'EVIDENCE_DOC_REQUIRED: EWS waiver requires valid evidence_doc_id.';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_cbe_guard ON financing.covenant_breach_events;
CREATE TRIGGER trg_cbe_guard
    BEFORE INSERT ON financing.covenant_breach_events
    FOR EACH ROW EXECUTE FUNCTION financing.fn_guard_covenant_breach_event();

-- ============================================================================
-- SECTION 4: TWO `WITH (security_invoker = true)` REPORTING VIEWS
-- ============================================================================

-- 4.1 True Markov Transition Matrix (includes diagonal KOL_i -> KOL_i retention!)
CREATE OR REPLACE VIEW reporting.v_financing_delinquency_transition_matrix
WITH (security_invoker = true) AS
WITH ordered_snaps AS (
    SELECT
        c.jurisdiction_code,
        c.office_code,
        s.contract_id,
        s.business_date,
        s.kol_code AS to_kol_code,
        LAG(s.kol_code) OVER (PARTITION BY s.contract_id ORDER BY s.business_date) AS from_kol_code
    FROM financing.contract_arrears_snapshots s
    JOIN financing.contracts c ON c.contract_id = s.contract_id
),
pairs AS (
    SELECT
        jurisdiction_code,
        from_kol_code,
        to_kol_code,
        COUNT(*)::BIGINT AS transition_count
    FROM ordered_snaps
    WHERE from_kol_code IS NOT NULL
    GROUP BY jurisdiction_code, from_kol_code, to_kol_code
)
SELECT
    p.jurisdiction_code,
    p.from_kol_code,
    p.to_kol_code,
    p.transition_count,
    SUM(p.transition_count) OVER (PARTITION BY p.jurisdiction_code, p.from_kol_code)::BIGINT AS cohort_total,
    ROUND(
        (p.transition_count::NUMERIC * 10000::NUMERIC)
        / NULLIF(SUM(p.transition_count) OVER (PARTITION BY p.jurisdiction_code, p.from_kol_code)::NUMERIC, 0)
    )::INT AS transition_prob_bps
FROM pairs p;

-- 4.2 Branch-Safe Multi-GAAP Provisioning Summary (NO institution-wide header leaks!)
CREATE OR REPLACE VIEW reporting.v_financing_multi_gaap_provisioning
WITH (security_invoker = true) AS
SELECT
    pr.run_id,
    pr.jurisdiction_code,
    pr.reporting_standard,
    pr.valuation_date,
    pr.status AS run_status,
    c.office_code,
    c.sharia_contract_type,
    pe.ifrs_stage,
    pe.kol_code,
    pe.contra_asset_gl_code,
    COUNT(pe.entry_id)::BIGINT             AS contract_count,
    SUM(pe.ead_minor)::BIGINT              AS total_ead_minor,
    SUM(pe.net_exposure_minor)::BIGINT     AS total_net_exposure_minor,
    SUM(pe.provision_amount_minor)::BIGINT AS total_provision_minor,
    SUM(pe.profit_in_suspense_minor)::BIGINT AS total_profit_in_suspense_minor
FROM financing.provisioning_runs pr
JOIN financing.provisioning_entries pe ON pe.run_id = pr.run_id
JOIN financing.contracts c             ON c.contract_id = pe.contract_id
GROUP BY
    pr.run_id, pr.jurisdiction_code, pr.reporting_standard, pr.valuation_date, pr.status,
    c.office_code, c.sharia_contract_type, pe.ifrs_stage, pe.kol_code, pe.contra_asset_gl_code;

-- ============================================================================
-- SECTION 5: UNIVERSAL `ENABLE + FORCE RLS` & STRICT PRIVILEGE HARDENING
-- ============================================================================

DO $$
DECLARE t TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY[
        'delinquency_pauses', 'contract_arrears_snapshots',
        'delinquency_tag_history', 'installment_delinquency_tags',
        'provisioning_runs', 'provisioning_entries',
        'covenant_monitoring_schedules', 'covenant_breach_events'
    ] LOOP
        EXECUTE format('ALTER TABLE financing.%I ENABLE ROW LEVEL SECURITY;', t);
        EXECUTE format('ALTER TABLE financing.%I FORCE ROW LEVEL SECURITY;', t);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON financing.%I;', t);
        EXECUTE format('CREATE POLICY backend_full_access ON financing.%I FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);', t);
        EXECUTE format('DROP POLICY IF EXISTS r_actor_active ON financing.%I;', t);
        EXECUTE format('CREATE POLICY r_actor_active ON financing.%I AS RESTRICTIVE FOR ALL TO app_core_runtime USING ((SELECT security_iam.fn_current_actor_is_active()));', t);
    END LOOP;

    -- 7 contract-scoped tables inherit office/subtree/DENY OFFICE via 1-hop `financing.contracts`
    FOREACH t IN ARRAY ARRAY[
        'delinquency_pauses', 'contract_arrears_snapshots',
        'delinquency_tag_history', 'installment_delinquency_tags',
        'provisioning_entries',
        'covenant_monitoring_schedules', 'covenant_breach_events'
    ] LOOP
        EXECUTE format('DROP POLICY IF EXISTS p_child_scope ON financing.%I;', t);
        EXECUTE format(
            'CREATE POLICY p_child_scope ON financing.%I AS PERMISSIVE FOR SELECT TO app_core_runtime USING (EXISTS (SELECT 1 FROM financing.contracts c WHERE c.contract_id = financing.%I.contract_id));',
            t, t
        );
    END LOOP;
END;
$$;

-- Jurisdiction-scoped PERMISSIVE read policy on `financing.provisioning_runs`
DROP POLICY IF EXISTS p_prov_runs_scope ON financing.provisioning_runs;
CREATE POLICY p_prov_runs_scope ON financing.provisioning_runs
AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (
    SELECT 1
    FROM security_iam.user_role_assignments ura
    JOIN security_iam.roles rl ON rl.role_code = ura.role_code
    JOIN ref_data.offices ou   ON ou.office_code = ura.scoped_office_code
    WHERE ura.user_id = (SELECT security_iam.current_actor_id())
      AND ura.role_code = (SELECT security_iam.current_active_role())
      AND ura.status = 'ACTIVE'
      AND now() <@ ura.valid_period
      AND (
          rl.default_scope = 'INSTITUTION_WIDE'
          OR ou.jurisdiction_code = financing.provisioning_runs.jurisdiction_code
      )
));

GRANT SELECT ON ALL TABLES IN SCHEMA financing TO app_core_runtime;
GRANT ALL ON ALL TABLES IN SCHEMA financing TO postgres, service_role;
GRANT SELECT ON reporting.v_financing_delinquency_transition_matrix TO app_core_runtime, service_role, postgres;
GRANT SELECT ON reporting.v_financing_multi_gaap_provisioning        TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION collateral.fn_trg_get_max_eligible_collateral_minor(UUID[], UUID[], BIGINT[], DATE, TEXT) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION collateral.fn_trg_get_max_eligible_collateral_minor(UUID[], UUID[], BIGINT[], DATE, TEXT) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION financing.fn_kol_rank(TEXT) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION financing.fn_kol_rank(TEXT) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION financing.fn_resolve_contract_contra_asset_gl(TEXT, BOOLEAN, TEXT, TEXT) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION financing.fn_resolve_contract_contra_asset_gl(TEXT, BOOLEAN, TEXT, TEXT) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION financing.fn_compute_provision_amount_minor(TEXT, BOOLEAN, BIGINT, INT, INT, INT, INT) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION financing.fn_compute_provision_amount_minor(TEXT, BOOLEAN, BIGINT, INT, INT, INT, INT) TO app_core_runtime, service_role, postgres;

COMMIT;
