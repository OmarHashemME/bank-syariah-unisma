-- ============================================================================
-- SLICE 006: UNIT 03 — CLOSE-OF-BUSINESS (COB) & BATCH ENGINE (PostgreSQL 17.12)
--
-- Source Decisions: docs/FINERACT_TO_SUPABASE_DECISIONS.md (Unit 03: 11/11)
-- Fixes ALL critical hazards from `03_cob_batch_engine_carbon_critique.md`:
--   1. Replaces zombie no-TTL locks with lease-based TTL + monotonic `fencing_token`.
--   2. Unifies Loan/WC/Savings/Bullion/Social locks into ONE `cob_account_leases` table.
--   3. Adds `QUARANTINED_DLQ` cutoff after `max_failures` (no infinite retry storms).
--   4. Adds `UNIQUE (job_code, step_order)` & `UNIQUE (job_code, step_code)` and
--      replaces ribawi interest steps with 15 pure Islamic EOD/COB steps.
--   5. Adds idempotent `cob_step_execution_log` preventing double accruals.
--   6. Adds atomic `fn_rollover_business_date()` fenced by `epoch_no` & open leases
--      (kills Fineract's catastrophic double-COB-date jump!).
--   7. Stores `run_params JSONB` inline (eliminates `batch_custom_job_parameters` bloat).
--
-- Schema: `platform_ops` (T1.3 — FKs strictly to `ref_data` & `security_iam` ONLY).
-- 100% standard open-source PostgreSQL 17 SQL | ZERO FLOAT | FORCE RLS.
-- ============================================================================

BEGIN;

-- ----------------------------------------------------------------------------
-- 1. `platform_ops.batch_jobs` (replaces `job` + `job_parameters`)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS platform_ops.batch_jobs (
    job_code             TEXT PRIMARY KEY CHECK (job_code ~ '^[A-Z0-9_]+$'),
    jurisdiction_code    TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    display_name_en      TEXT NOT NULL,
    display_name_ar      TEXT NOT NULL,
    display_name_id      TEXT NOT NULL,
    job_category         TEXT NOT NULL CHECK (job_category IN ('FINANCING_COB', 'FUNDING_COB', 'BULLION_SOCIAL_GL_COB', 'MAINTENANCE')),
    execution_order      SMALLINT NOT NULL CHECK (execution_order >= 1),
    cron_expression      TEXT,
    is_active            BOOLEAN NOT NULL DEFAULT TRUE,
    default_params       JSONB NOT NULL DEFAULT '{}'::JSONB,
    lease_owner          TEXT,
    lease_fencing_token  BIGINT NOT NULL DEFAULT 0 CHECK (lease_fencing_token >= 0),
    lease_expires_at     TIMESTAMPTZ,
    heartbeat_at         TIMESTAMPTZ,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (jurisdiction_code, execution_order)
);

COMMENT ON TABLE platform_ops.batch_jobs IS
    'سجل وظائف الإغلاق الليلي المجدولة (بديل Fineract job + job_parameters) مع عقد إيجار زمني (lease_expires_at) يمنع تجمّد النظام لو انهار الخادم.';
COMMENT ON COLUMN platform_ops.batch_jobs.lease_fencing_token IS
    'رقم ختم متصاعد يمنع أي خادم قديم متأخر من الكتابة فوق تشغيل خادم جديد.';
COMMENT ON COLUMN platform_ops.batch_jobs.default_params IS
    'معاملات افتراضية بصيغة JSONB (تُغني عن جدول job_parameters المنفصل).';

INSERT INTO platform_ops.batch_jobs (
    job_code, jurisdiction_code, display_name_en, display_name_ar, display_name_id,
    job_category, execution_order, cron_expression, default_params
) VALUES
    ('ID_FINANCING_COB',         'ID', 'Financing Close of Business',                  'إغلاق يوم التمويل الإسلامي (COB)',             'COB Pembiayaan Syariah',         'FINANCING_COB',         10, '0 0 * * *', '{"chunk_size": 100, "max_failures": 3, "lease_ttl_seconds": 300}'::JSONB),
    ('ID_FUNDING_COB',           'ID', 'Funding & Investment Accounts Close of Day',   'إغلاق يوم الودائع والحسابات الاستثمارية (COB)','COB Simpanan & Dana Investasi',  'FUNDING_COB',           20, '30 0 * * *','{"chunk_size": 100, "max_failures": 3, "lease_ttl_seconds": 300}'::JSONB),
    ('ID_BULLION_SOCIAL_GL_COB', 'ID', 'Bullion, Baitul Maal, GL & Calendar Rollover', 'إغلاق السبائك وبيت المال والأستاذ وتدوير اليوم','COB Bulion, Sosial, GL & Tanggal','BULLION_SOCIAL_GL_COB', 30, '0 1 * * *', '{"require_zero_dlq": true, "verify_rak_180d": true}'::JSONB)
ON CONFLICT (job_code) DO UPDATE SET
    display_name_en = EXCLUDED.display_name_en,
    display_name_ar = EXCLUDED.display_name_ar,
    display_name_id = EXCLUDED.display_name_id,
    execution_order = EXCLUDED.execution_order,
    default_params  = EXCLUDED.default_params;

-- ----------------------------------------------------------------------------
-- 2. `platform_ops.cob_business_steps` (replaces `m_batch_business_steps`)
--    Enforces UNIQUE (job_code, step_order) & UNIQUE (job_code, step_code)!
--    15 Pure Islamic EOD/COB steps (ZERO ribawi interest calculation steps!)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS platform_ops.cob_business_steps (
    step_id        BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    job_code       TEXT NOT NULL REFERENCES platform_ops.batch_jobs(job_code) ON DELETE RESTRICT,
    step_code      TEXT NOT NULL CHECK (step_code ~ '^[A-Z0-9_]+$'),
    step_order     SMALLINT NOT NULL CHECK (step_order >= 1),
    step_name_en   TEXT NOT NULL,
    step_name_ar   TEXT NOT NULL,
    step_name_id   TEXT NOT NULL,
    sharia_basis   TEXT NOT NULL,
    is_enabled     BOOLEAN NOT NULL DEFAULT TRUE,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (job_code, step_order),
    UNIQUE (job_code, step_code)
);

COMMENT ON TABLE platform_ops.cob_business_steps IS
    'ترتيب خطوات الإغلاق الليلي الشرعية (بديل m_batch_business_steps) مع قيود UNIQUE تمنع تكرار الترتيب أو اسم الخطوة الذي كان يُسقط Fineract.';

INSERT INTO platform_ops.cob_business_steps (
    job_code, step_code, step_order, step_name_en, step_name_ar, step_name_id, sharia_basis
) VALUES
    -- ID_FINANCING_COB (6 steps)
    ('ID_FINANCING_COB', 'OJK_WAKALAH_SLA_CHECK',          1, '15-Day Murabahah Wakalah Proof Check',   'فحص مهلة إثبات الوكالة (15 يوماً) للمرابحة',        'Cek SLA Wakalah Murabahah 15 Hari',          'OJK Pedoman Murabahah / DSN-MUI 111/2017'),
    ('ID_FINANCING_COB', 'FINANCING_DPD_KOL_CLASSIFY',     2, 'DPD Aging & Kolektibilitas 1-5 Update',  'تحديث أيام التأخر وتصنيف الجودة (Kol 1–5)',        'Pembaruan DPD & Kolektibilitas 1-5',         'POJK Kualitas Aset / PSAK 413'),
    ('ID_FINANCING_COB', 'TAZIR_TO_BAITUL_MAAL',           3, 'Solvent Overdue Ta''zir to Dana Kebajikan','رصد غرامة التأخر الشرعية (Ta''zir) لبيت المال',    'Pencatatan Ta''zir ke Dana Kebajikan (262100)','Fatwa DSN-MUI 123/2018 (NEVER bank revenue!)'),
    ('ID_FINANCING_COB', 'CHECK_INSTALLMENT_DUE_OVERDUE',  4, 'Due & Overdue Installment Event Check',  'فحص وإصدار تنبيهات الأقساط المستحقة والمتأخرة',     'Cek Angsuran Jatuh Tempo & Tunggakan',       'Operational Outbox Notification'),
    ('ID_FINANCING_COB', 'AMORTIZE_MARGIN_AND_IJARAH_DEPR',5, 'Deferred Margin & Ijarah/IMBT Depr.',    'إطفاء هامش المرابحة وإهلاك أصول الإجارة/IMBT',      'Amortisasi Margin Tangguhan & Penyusutan Ijarah','PSAK 402 / PSAK 407 + Multi-GAAP Delta'),
    ('ID_FINANCING_COB', 'WORKING_CAPITAL_BREACH_CHECK',   6, 'Working Capital & Productive Zakat Check','مراقبة رأس المال العامل ومشاريع الزكاة الإنتاجية', 'Cek Pelanggaran Modal Kerja & Zakat Produktif','AAOIFI FAS 39 / Omar 2E.5 Mandate'),

    -- ID_FUNDING_COB (4 steps)
    ('ID_FUNDING_COB', 'SNAPSHOT_WEIGHTED_DAILY_BAL',      1, 'Daily Weighted Balance Snapshot (PDS)',  'لقطة الرصيد اليومي الموزون لتوزيع الأرباح (PDS)',   'Snapshot Saldo Rata-Rata Harian (PDS)',      'Fatwa DSN-MUI 15/2000 (Revenue/Profit Sharing)'),
    ('ID_FUNDING_COB', 'APPLY_DUE_UJRAH_FEES',             2, 'Collect Due Actual Service Ujrah Fees',  'تحصيل رسوم الخدمات الفعلية المستحقة (Ujrah)',       'Tagih Biaya Ujrah Layanan Aktual',           'Fee-for-service only (NO ribawi interest!)'),
    ('ID_FUNDING_COB', 'UPDATE_DORMANT_STATUS',            3, 'Update Inactive / Dormant Deposit Status','تحديث حالة الحسابات الراكدة والمنتهية',             'Pembaruan Status Rekening Pasif / Dormant',  'OJK Anti-Fraud / Customer Protection'),
    ('ID_FUNDING_COB', 'PROCESS_DEPOSIT_MATURITY_ARO',     4, 'Process Term Deposit Maturity & ARO',    'معالجة استحقاق وتجديد الودائع لأجل (ARO)',          'Proses Jatuh Tempo & Perpanjangan Deposito', 'Mudharabah Mutlaqah / PSAK 401 Rev.2025'),

    -- ID_BULLION_SOCIAL_GL_COB (5 steps)
    ('ID_BULLION_SOCIAL_GL_COB', 'BULLION_VAULT_1TO1_AND_LTV_CHECK', 1, 'Bullion 1:1 Vault & Margin Call Check', 'مطابقة تغطية الذهب 1:1 ونداء الهامش',          'Cek Cadangan Emas 1:1 & Margin Call LTV',   'OJK POJK 17/2024 Pasal 8 & 17; Fatwa 166/2026'),
    ('ID_BULLION_SOCIAL_GL_COB', 'ZAKAT_HAWL_AND_WAQF_CHECK',        2, 'Zakat Hawl/Nisab & Cash Waqf Check',    'فحص الحَول الهجري للزكاة وعوائد الوقف النقدي',  'Cek Haul/Nisab Zakat & Hasil Wakaf Uang',   'PSAK 409 / PSAK 412 / AAOIFI FAS 39'),
    ('ID_BULLION_SOCIAL_GL_COB', 'REFRESH_REPORTING_DAILY_FACT',     3, 'Refresh Daily GL Star Schema Fact',     'تحديث جدول الأرصدة اليومية للتقارير (MERGE)',   'Refresh Fakta Saldo GL Harian (Star Schema)','PG 17 MERGE...RETURNING (PSAK 401/IFRS/AAOIFI)'),
    ('ID_BULLION_SOCIAL_GL_COB', 'VERIFY_RAK_180D_AGING',            4, 'Verify Inter-Branch RAK Net=0 & Aging', 'التحقق من تصفير RAK وتقادم الـ 180 يوماً',     'Verifikasi RAK Bersih=0 & Aging 180 Hari',  'POJK 2/2022 Pasal 43'),
    ('ID_BULLION_SOCIAL_GL_COB', 'ATOMIC_ROLLOVER_BUSINESS_DATE',    5, 'Atomic Business Date Rollover (D->D+1)','الترحيل الذرّي لتاريخ عمل البنك (D→D+1)',       'Rollover Tanggal Bisnis Atomik (D ke D+1)', 'Single-row atomic epoch lock (NO double jump!)')
ON CONFLICT (job_code, step_code) DO UPDATE SET
    step_order   = EXCLUDED.step_order,
    step_name_en = EXCLUDED.step_name_en,
    step_name_ar = EXCLUDED.step_name_ar,
    step_name_id = EXCLUDED.step_name_id,
    sharia_basis = EXCLUDED.sharia_basis;

-- ----------------------------------------------------------------------------
-- 3. `platform_ops.cob_run_executions` (replaces `job_run_history` + `batch_custom_job_parameters`)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS platform_ops.cob_run_executions (
    run_id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    job_code              TEXT NOT NULL REFERENCES platform_ops.batch_jobs(job_code) ON DELETE RESTRICT,
    jurisdiction_code     TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    cob_business_date     DATE NOT NULL,
    epoch_no              BIGINT NOT NULL CHECK (epoch_no >= 1),
    trigger_type          TEXT NOT NULL CHECK (trigger_type IN ('SCHEDULED_CRON', 'MANUAL_OPERATOR', 'CATCH_UP', 'INLINE_SINGLE_ACCOUNT')),
    triggered_by_uid      UUID REFERENCES security_iam.app_users(user_id) ON DELETE RESTRICT,
    run_params            JSONB NOT NULL DEFAULT '{}'::JSONB,
    partition_count       INT NOT NULL DEFAULT 1 CHECK (partition_count >= 1),
    status                TEXT NOT NULL DEFAULT 'RUNNING' CHECK (status IN ('RUNNING', 'COMPLETED', 'FAILED', 'PARTIAL_QUARANTINED')),
    accounts_processed    INT NOT NULL DEFAULT 0 CHECK (accounts_processed >= 0),
    accounts_quarantined  INT NOT NULL DEFAULT 0 CHECK (accounts_quarantined >= 0),
    started_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    finished_at           TIMESTAMPTZ,
    error_summary         TEXT
);

COMMENT ON TABLE platform_ops.cob_run_executions IS
    'سجل كل تشغيل لـ COB (غير قابل للحذف) ويدمج معاملات التشغيل في run_params JSONB بدلاً من جدول batch_custom_job_parameters الذي كان ينتفخ بلا تنظيف.';

CREATE INDEX IF NOT EXISTS idx_cob_runs_job_date ON platform_ops.cob_run_executions (job_code, cob_business_date DESC);

DROP TRIGGER IF EXISTS trg_cob_run_executions_no_delete ON platform_ops.cob_run_executions;
CREATE TRIGGER trg_cob_run_executions_no_delete
    BEFORE DELETE ON platform_ops.cob_run_executions
    FOR EACH ROW EXECUTE FUNCTION platform_ops.fn_block_ticket_delete();

-- ----------------------------------------------------------------------------
-- 4. `platform_ops.cob_account_leases`
--    Unifies `m_loan_account_locks` + `m_wc_loan_account_locks` + future savings locks!
--    Adds TTL lease expiry, monotonic `fencing_token`, & `QUARANTINED_DLQ`!
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS platform_ops.cob_account_leases (
    account_domain     TEXT NOT NULL CHECK (account_domain IN ('FINANCING', 'WORKING_CAPITAL', 'FUNDING', 'BULLION', 'SOCIAL_FINANCE')),
    account_id         TEXT NOT NULL,
    lease_owner        TEXT NOT NULL,
    fencing_token      BIGINT NOT NULL DEFAULT 1 CHECK (fencing_token >= 1),
    target_cob_date    DATE NOT NULL,
    lease_expires_at   TIMESTAMPTZ NOT NULL,
    heartbeat_at       TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    failure_count      INT NOT NULL DEFAULT 0 CHECK (failure_count >= 0),
    max_failures       INT NOT NULL DEFAULT 3 CHECK (max_failures >= 1),
    quarantine_status  TEXT NOT NULL DEFAULT 'NONE' CHECK (quarantine_status IN ('NONE', 'QUARANTINED_DLQ', 'RELEASED_BY_OPS')),
    last_error         TEXT,
    last_stacktrace    TEXT,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (account_domain, account_id)
);

COMMENT ON TABLE platform_ops.cob_account_leases IS
    'جدول الأقفال الموحّد لكل مجالات البنك (بديل m_loan_account_locks و m_wc_loan_account_locks) بمفتاح مؤقت (TTL) وختم متصاعد (fencing_token) وغرفة عزل (QUARANTINED_DLQ) بعد 3 إخفاقات.';

CREATE INDEX IF NOT EXISTS idx_cob_leases_active
    ON platform_ops.cob_account_leases (target_cob_date, lease_expires_at)
    WHERE quarantine_status = 'NONE';
CREATE INDEX IF NOT EXISTS idx_cob_leases_dlq
    ON platform_ops.cob_account_leases (account_domain, target_cob_date)
    WHERE quarantine_status = 'QUARANTINED_DLQ';

-- Atomic lease acquisition (eliminates TOCTOU batch INSERT failures & zombie hard-locks!)
CREATE OR REPLACE FUNCTION platform_ops.fn_acquire_cob_lease(
    p_domain       TEXT,
    p_account_id   TEXT,
    p_owner        TEXT,
    p_cob_date     DATE,
    p_ttl_seconds  INT DEFAULT 300
)
RETURNS BIGINT
LANGUAGE plpgsql
SET search_path = platform_ops, pg_catalog
AS $$
DECLARE
    v_token BIGINT;
BEGIN
    IF p_ttl_seconds < 1 THEN
        RAISE EXCEPTION 'INVALID_LEASE_TTL: p_ttl_seconds must be >= 1.';
    END IF;

    INSERT INTO platform_ops.cob_account_leases (
        account_domain, account_id, lease_owner, fencing_token,
        target_cob_date, lease_expires_at, heartbeat_at, updated_at
    ) VALUES (
        p_domain, p_account_id, p_owner, 1,
        p_cob_date, clock_timestamp() + make_interval(secs => p_ttl_seconds),
        clock_timestamp(), clock_timestamp()
    )
    ON CONFLICT (account_domain, account_id) DO UPDATE SET
        lease_owner      = EXCLUDED.lease_owner,
        fencing_token    = cob_account_leases.fencing_token + 1,
        target_cob_date  = EXCLUDED.target_cob_date,
        lease_expires_at = EXCLUDED.lease_expires_at,
        heartbeat_at     = clock_timestamp(),
        updated_at       = clock_timestamp()
    WHERE cob_account_leases.quarantine_status = 'NONE'
      AND cob_account_leases.lease_expires_at <= clock_timestamp()
    RETURNING fencing_token INTO v_token;

    RETURN v_token; -- NULL means actively leased by another worker OR quarantined in DLQ
END;
$$;

-- Safe failure recording: checks fencing_token, auto-quarantines at `max_failures`!
CREATE OR REPLACE FUNCTION platform_ops.fn_record_cob_lease_failure(
    p_domain         TEXT,
    p_account_id     TEXT,
    p_fencing_token  BIGINT,
    p_error          TEXT,
    p_stacktrace     TEXT DEFAULT NULL
)
RETURNS TEXT
LANGUAGE plpgsql
SET search_path = platform_ops, pg_catalog
AS $$
DECLARE
    v_status TEXT;
BEGIN
    UPDATE platform_ops.cob_account_leases
    SET
        failure_count     = failure_count + 1,
        quarantine_status = CASE
                                WHEN (failure_count + 1) >= max_failures THEN 'QUARANTINED_DLQ'
                                ELSE 'NONE'
                            END,
        lease_expires_at  = clock_timestamp(), -- release immediately for retry unless quarantined
        last_error        = left(COALESCE(p_error, 'UNKNOWN_COB_ERROR'), 2000),
        last_stacktrace   = p_stacktrace,
        updated_at        = clock_timestamp()
    WHERE account_domain = p_domain
      AND account_id     = p_account_id
      AND fencing_token  = p_fencing_token
      AND quarantine_status = 'NONE'
    RETURNING quarantine_status INTO v_status;

    RETURN v_status; -- NULL if fencing_token is stale (blocks zombie worker overwrite!)
END;
$$;

-- Safe release: ONLY the holder of the current fencing_token may release!
CREATE OR REPLACE FUNCTION platform_ops.fn_release_cob_lease(
    p_domain         TEXT,
    p_account_id     TEXT,
    p_fencing_token  BIGINT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SET search_path = platform_ops, pg_catalog
AS $$
DECLARE
    v_rows INT;
BEGIN
    DELETE FROM platform_ops.cob_account_leases
    WHERE account_domain = p_domain
      AND account_id     = p_account_id
      AND fencing_token  = p_fencing_token
      AND quarantine_status = 'NONE';
    GET DIAGNOSTICS v_rows = ROW_COUNT;
    RETURN (v_rows = 1);
END;
$$;

-- ----------------------------------------------------------------------------
-- 5. `platform_ops.cob_step_execution_log` (Idempotent Per-Step Execution Ledger)
--    Guarantees a SUCCEEDED step NEVER runs twice on the same account & day!
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS platform_ops.cob_step_execution_log (
    exec_id            BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    run_id             UUID NOT NULL REFERENCES platform_ops.cob_run_executions(run_id) ON DELETE RESTRICT,
    account_domain     TEXT NOT NULL CHECK (account_domain IN ('FINANCING', 'WORKING_CAPITAL', 'FUNDING', 'BULLION', 'SOCIAL_FINANCE')),
    account_id         TEXT NOT NULL,
    cob_business_date  DATE NOT NULL,
    step_code          TEXT NOT NULL,
    status             TEXT NOT NULL CHECK (status IN ('SUCCEEDED', 'SKIPPED_NOOP', 'FAILED')),
    gl_batch_id        BIGINT, -- Logical link to accounting.gl_journal_batches
    executed_at        TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE platform_ops.cob_step_execution_log IS
    'سجل ختم إتمام كل خطوة لكل حساب ولكل يوم (إلحاق فقط): يمنع نهائياً خصم القسط أو إطفاء هامش المرابحة مرتين حتى لو أُعيد تشغيل المهمة!';

CREATE UNIQUE INDEX IF NOT EXISTS uq_cob_step_succeeded_once
    ON platform_ops.cob_step_execution_log (account_domain, account_id, cob_business_date, step_code)
    WHERE status = 'SUCCEEDED';

DROP TRIGGER IF EXISTS trg_cob_step_log_immutable ON platform_ops.cob_step_execution_log;
CREATE TRIGGER trg_cob_step_log_immutable
    BEFORE UPDATE OR DELETE ON platform_ops.cob_step_execution_log
    FOR EACH ROW EXECUTE FUNCTION platform_ops.fn_block_ticket_delete();

-- ----------------------------------------------------------------------------
-- 6. ATOMIC `platform_ops.fn_rollover_business_date()`
--    Closes Fineract's catastrophic double-COB-date jump bug permanently!
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION platform_ops.fn_rollover_business_date(
    p_jurisdiction_code  TEXT,
    p_expected_epoch     BIGINT,
    p_actor_uid          UUID DEFAULT NULL
)
RETURNS TABLE(new_business_date DATE, new_cob_date DATE, new_epoch_no BIGINT)
LANGUAGE plpgsql
SET search_path = platform_ops, ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_bd        ref_data.business_dates%ROWTYPE;
    v_open_cnt  INT;
    v_dlq_cnt   INT;
    v_new_biz   DATE;
    v_new_cob   DATE;
    v_new_epoch BIGINT;
BEGIN
    -- Lock jurisdiction business date row atomically
    SELECT * INTO v_bd
    FROM ref_data.business_dates
    WHERE jurisdiction_code = p_jurisdiction_code
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'JURISDICTION_NOT_FOUND: business_dates row missing for %.', p_jurisdiction_code;
    END IF;
    IF v_bd.epoch_no <> p_expected_epoch THEN
        RAISE EXCEPTION 'EPOCH_MISMATCH: expected epoch %, actual epoch % for %.',
            p_expected_epoch, v_bd.epoch_no, p_jurisdiction_code;
    END IF;

    -- Block rollover while ANY active lease exists for <= current_business_date
    SELECT COUNT(*) INTO v_open_cnt
    FROM platform_ops.cob_account_leases
    WHERE quarantine_status = 'NONE'
      AND lease_expires_at > clock_timestamp()
      AND target_cob_date <= v_bd.current_business_date;

    IF v_open_cnt > 0 THEN
        RAISE EXCEPTION 'ACTIVE_COB_LEASES_EXIST: cannot rollover % while % account lease(s) remain active.',
            p_jurisdiction_code, v_open_cnt;
    END IF;

    -- Block rollover while ANY account is quarantined in DLQ for <= current_business_date
    SELECT COUNT(*) INTO v_dlq_cnt
    FROM platform_ops.cob_account_leases
    WHERE quarantine_status = 'QUARANTINED_DLQ'
      AND target_cob_date <= v_bd.current_business_date;

    IF v_dlq_cnt > 0 THEN
        RAISE EXCEPTION 'QUARANTINED_ACCOUNTS_EXIST: cannot rollover % while % account(s) remain in QUARANTINED_DLQ.',
            p_jurisdiction_code, v_dlq_cnt;
    END IF;

    v_new_cob   := v_bd.current_business_date;
    v_new_biz   := v_bd.current_business_date + 1;
    v_new_epoch := v_bd.epoch_no + 1;

    UPDATE ref_data.business_dates
    SET
        last_completed_cob_date = v_new_cob,
        current_business_date   = v_new_biz,
        epoch_no                = v_new_epoch,
        is_eod_rolling_over     = FALSE,
        updated_at              = clock_timestamp()
    WHERE jurisdiction_code = p_jurisdiction_code;

    -- Tamper-evident SHA-256 audit entry inside `platform_ops.command_audit_log`
    PERFORM platform_ops.fn_append_command_audit(
        'GLOBAL_COB_' || p_jurisdiction_code,
        NULL,
        p_actor_uid,
        NULL,
        'ATOMIC_ROLLOVER_BUSINESS_DATE',
        'ref_data',
        'business_dates',
        p_jurisdiction_code,
        v_new_biz,
        jsonb_build_object('business_date', v_bd.current_business_date, 'cob_date', v_bd.last_completed_cob_date, 'epoch_no', v_bd.epoch_no),
        jsonb_build_object('business_date', v_new_biz, 'cob_date', v_new_cob, 'epoch_no', v_new_epoch)
    );

    RETURN QUERY SELECT v_new_biz, v_new_cob, v_new_epoch;
END;
$$;

-- ----------------------------------------------------------------------------
-- 7. ENABLE + FORCE RLS ON ALL 5 NEW `platform_ops` TABLES
-- ----------------------------------------------------------------------------
DO $$
DECLARE
    t TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY[
        'batch_jobs',
        'cob_business_steps',
        'cob_run_executions',
        'cob_account_leases',
        'cob_step_execution_log'
    ] LOOP
        EXECUTE format('ALTER TABLE platform_ops.%I ENABLE ROW LEVEL SECURITY;', t);
        EXECUTE format('ALTER TABLE platform_ops.%I FORCE ROW LEVEL SECURITY;', t);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON platform_ops.%I;', t);
        EXECUTE format(
            'CREATE POLICY backend_full_access ON platform_ops.%I FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);',
            t
        );
    END LOOP;
END;
$$;

-- Read-only catalog visibility for runtime inspection
GRANT SELECT ON platform_ops.batch_jobs, platform_ops.cob_business_steps TO app_core_runtime;
DROP POLICY IF EXISTS runtime_read_cob_catalog ON platform_ops.batch_jobs;
CREATE POLICY runtime_read_cob_catalog ON platform_ops.batch_jobs FOR SELECT TO app_core_runtime USING (true);
DROP POLICY IF EXISTS runtime_read_cob_catalog ON platform_ops.cob_business_steps;
CREATE POLICY runtime_read_cob_catalog ON platform_ops.cob_business_steps FOR SELECT TO app_core_runtime USING (true);

COMMIT;
