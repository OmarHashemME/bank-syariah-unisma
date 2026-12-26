-- ============================================================================
-- SLICE 007: UNIT 04 — CASH, VAULT (KHAZANAH), TELLER WINDOWS & CIT TRANSFERS
--            (PostgreSQL 17.12 | Schema: `cash_payment`, Tier T4)
--
-- Source Decisions: docs/FINERACT_TO_SUPABASE_DECISIONS.md (Unit 04: 3/3 + 2A.2)
-- Fixes ALL critical hazards verified directly against raw Apache Fineract:
--   1. ELIMINATES `ON DELETE CASCADE` on `m_cashier_transactions -> m_cashiers`
--      (`0001_initial_schema.xml:8422-8427` + `TellerWritePlatformServiceJpaImpl.java:339-344`).
--   2. DROPS unused backward-compat `debit_account_id` / `credit_account_id`
--      (`Teller.java:53-59`); uses clean GL code pointers (ZERO FKs to `accounting`).
--   3. ADDS Dual-Custody Branch Vaults (`Khazanah`: `custodian_a <> custodian_b`).
--   4. REPLACES fragile string `' '` shift times with bounded `TSTZRANGE` +
--      `EXCLUDE USING GIST` non-overlap + 4-eyes open/close + generated `variance_minor`.
--   5. SYNCS `security_iam.staff.has_open_cash_batch` LIVE via trigger so Slice 004's
--      `BATCH_LOCK` automatically blocks cross-branch `Plt` deputation during open shifts!
--   6. ENFORCES append-only `cash_movements` with row-locked shift balance checks,
--      `CASHIER_INSUFFICIENT_CASH`, `TELLER_LIMIT_OVERRIDE_REQUIRED`, & `DRAWER_LIMIT_EXCEEDED`.
--   7. REPLACES `m_office_transaction` (2A.2) with dual-custody `vault_cash_transfers_cit`
--      (`101200 Cash in Transit` + `rak_open_item_ref UNIQUE`).
--
-- Strict Acyclic DAG:
--   T4 `cash_payment` -> T0 `ref_data`, T1.2 `security_iam`, T1.3 `platform_ops` ONLY.
--   ZERO physical FKs to `accounting` or `reporting`. ZERO FLOAT. ENABLE + FORCE RLS.
-- ============================================================================

BEGIN;

GRANT USAGE ON SCHEMA cash_payment TO app_core_runtime, postgres, service_role;

-- ----------------------------------------------------------------------------
-- 0. SHARED APPEND-ONLY / NO-DELETE GUARD
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION cash_payment.fn_block_audit_erasure()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = cash_payment, pg_catalog
AS $$
BEGIN
    RAISE EXCEPTION 'NO_AUDIT_ERASURE: % on cash_payment.% is strictly forbidden.', TG_OP, TG_TABLE_NAME;
END;
$$;

-- ----------------------------------------------------------------------------
-- 1. `cash_payment.branch_vaults_khazanah` (Dual-Custody Branch Cash Vault)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS cash_payment.branch_vaults_khazanah (
    vault_id                 UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    office_code              TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    vault_code               TEXT NOT NULL CHECK (vault_code ~ '^[A-Z0-9][A-Z0-9_-]*$'),
    vault_name               TEXT NOT NULL,
    currency_code            TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    vault_gl_code            TEXT NOT NULL DEFAULT '101100', -- Logical GL pointer (zero FK to accounting!)
    custodian_a_staff_id     UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    custodian_b_staff_id     UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    max_vault_limit_minor    BIGINT NOT NULL CHECK (max_vault_limit_minor > 0),
    status                   TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'MAINTENANCE', 'CLOSED')),
    created_at               TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at               TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (office_code, vault_code),
    CONSTRAINT chk_vault_dual_custody CHECK (custodian_a_staff_id <> custodian_b_staff_id)
);

COMMENT ON TABLE cash_payment.branch_vaults_khazanah IS
    'خزينة الفرع الرئيسية (Khazanah): غير موجودة أصلاً في Fineract. تفرض مفتاحَين منفصلَين (custodian_a <> custodian_b) وسقفاً نقدياً محدداً لكل فرع وعملة.';
COMMENT ON COLUMN cash_payment.branch_vaults_khazanah.vault_gl_code IS
    'رمز حساب دفتر الأستاذ النصّي (101100 افتراضياً) للحفاظ على استقلال cash_payment عن accounting بلا مفتاح أجنبي دائري.';

-- ----------------------------------------------------------------------------
-- 2. `cash_payment.teller_windows` (Replaces `m_tellers` cleanly)
--    Drops dead `debit_account_id` / `credit_account_id` (Teller.java:53-59)!
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS cash_payment.teller_windows (
    teller_window_id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    office_code               TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    vault_id                  UUID NOT NULL REFERENCES cash_payment.branch_vaults_khazanah(vault_id) ON DELETE RESTRICT,
    window_code               TEXT NOT NULL CHECK (window_code ~ '^[A-Z0-9][A-Z0-9_-]*$'),
    window_name               TEXT NOT NULL,
    currency_code             TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    teller_gl_code            TEXT NOT NULL DEFAULT '101100', -- Logical GL pointer
    single_txn_limit_minor    BIGINT NOT NULL CHECK (single_txn_limit_minor > 0),
    daily_drawer_limit_minor  BIGINT NOT NULL CHECK (daily_drawer_limit_minor > 0),
    valid_range               DATERANGE NOT NULL CHECK (NOT isempty(valid_range)),
    status                    TEXT NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING', 'ACTIVE', 'INACTIVE', 'CLOSED')),
    description               TEXT,
    created_at                TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    UNIQUE (office_code, window_code),
    CONSTRAINT chk_teller_drawer_gte_single CHECK (daily_drawer_limit_minor >= single_txn_limit_minor)
);

COMMENT ON TABLE cash_payment.teller_windows IS
    'شباك الصراف (بديل Fineract m_tellers): يحذف العمودين الميتين debit_account_id/credit_account_id، ويربط كل شباك بخزينة الفرع، ويفرض سقف الحركة الواحدة وسقف الدرج اليومي وحالة CLOSED نهائية.';

CREATE OR REPLACE FUNCTION cash_payment.fn_guard_teller_window()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = cash_payment, pg_catalog
AS $$
DECLARE
    v_vault RECORD;
BEGIN
    SELECT office_code, currency_code INTO v_vault
    FROM cash_payment.branch_vaults_khazanah
    WHERE vault_id = NEW.vault_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'VAULT_NOT_FOUND: vault_id % does not exist.', NEW.vault_id;
    END IF;
    IF v_vault.office_code <> NEW.office_code OR v_vault.currency_code <> NEW.currency_code THEN
        RAISE EXCEPTION 'VAULT_MISMATCH: teller window (%, %) must match vault (%, %).',
            NEW.office_code, NEW.currency_code, v_vault.office_code, v_vault.currency_code;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF OLD.status = 'CLOSED' AND NEW.status <> 'CLOSED' THEN
            RAISE EXCEPTION 'TERMINAL_TELLER_CLOSED: teller window % is permanently CLOSED and cannot be reopened.', OLD.window_code;
        END IF;
        NEW.updated_at := clock_timestamp();
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_teller_windows_guard ON cash_payment.teller_windows;
CREATE TRIGGER trg_teller_windows_guard
    BEFORE INSERT OR UPDATE ON cash_payment.teller_windows
    FOR EACH ROW EXECUTE FUNCTION cash_payment.fn_guard_teller_window();

-- ----------------------------------------------------------------------------
-- 3. `cash_payment.cashier_shifts` (Replaces `m_cashiers` — ZERO CASCADE DELETE!)
--    Bounded TSTZRANGE + GIST non-overlap + 4-eyes open/close + generated variance
--    + LIVE cross-schema sync to `security_iam.staff.has_open_cash_batch`!
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS cash_payment.cashier_shifts (
    shift_id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    office_code               TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    teller_window_id          UUID NOT NULL REFERENCES cash_payment.teller_windows(teller_window_id) ON DELETE RESTRICT,
    cashier_staff_id          UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    currency_code             TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    business_date             DATE NOT NULL,
    shift_window              TSTZRANGE NOT NULL CHECK (
                                  NOT isempty(shift_window)
                                  AND NOT lower_inf(shift_window)
                                  AND NOT upper_inf(shift_window)
                              ),
    status                    TEXT NOT NULL DEFAULT 'PLANNED'
                                  CHECK (status IN ('PLANNED', 'OPEN', 'SUSPENDED', 'CLOSED', 'CANCELLED')),
    opening_float_minor       BIGINT NOT NULL DEFAULT 0 CHECK (opening_float_minor >= 0),
    opened_by_staff_id        UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    opened_at                 TIMESTAMPTZ,
    closing_expected_minor    BIGINT CHECK (closing_expected_minor IS NULL OR closing_expected_minor >= 0),
    closing_counted_minor     BIGINT CHECK (closing_counted_minor IS NULL OR closing_counted_minor >= 0),
    variance_minor            BIGINT GENERATED ALWAYS AS (closing_counted_minor - closing_expected_minor) STORED,
    denomination_json         JSONB NOT NULL DEFAULT '{}'::JSONB,
    closed_by_staff_id        UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    closed_at                 TIMESTAMPTZ,
    shift_note                TEXT,
    created_at                TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_shift_open_supervisor CHECK (
        opened_by_staff_id IS NULL OR opened_by_staff_id <> cashier_staff_id
    ),
    CONSTRAINT chk_shift_close_supervisor CHECK (
        closed_by_staff_id IS NULL OR closed_by_staff_id <> cashier_staff_id
    ),
    CONSTRAINT chk_shift_open_fields CHECK (
        status <> 'OPEN' OR (opened_by_staff_id IS NOT NULL AND opened_at IS NOT NULL)
    ),
    CONSTRAINT chk_shift_close_fields CHECK (
        status <> 'CLOSED' OR (
            closed_by_staff_id IS NOT NULL
            AND closed_at IS NOT NULL
            AND closing_expected_minor IS NOT NULL
            AND closing_counted_minor IS NOT NULL
        )
    ),
    -- Prevent double-booking the SAME teller window during overlapping shift hours
    EXCLUDE USING GIST (
        teller_window_id WITH =,
        shift_window WITH &&
    ) WHERE (status <> 'CANCELLED'),
    -- Prevent one cashier holding two overlapping shifts simultaneously
    EXCLUDE USING GIST (
        cashier_staff_id WITH =,
        shift_window WITH &&
    ) WHERE (status <> 'CANCELLED')
);

COMMENT ON TABLE cash_payment.cashier_shifts IS
    'وردية الصراف (بديل m_cashiers): تمنع الحذف المتسلسل الكارثي، تمنع تداخل الورديات بـ EXCLUDE USING GIST، تفرض إشراف مشرف مختلف عند الفتح والإغلاق، تحسب فرق الجرد تلقائياً (variance_minor)، وتزامن has_open_cash_batch لمنع ندب الصراف أثناء فتح درج النقد.';
COMMENT ON COLUMN cash_payment.cashier_shifts.variance_minor IS
    'عمود محسوب تلقائياً: (الفعلي المعدود − الدفتري المتوقع). صفر = مطابق، سالب = عجز نقدي، موجب = فائض.';

DROP TRIGGER IF EXISTS trg_cashier_shifts_no_delete ON cash_payment.cashier_shifts;
CREATE TRIGGER trg_cashier_shifts_no_delete
    BEFORE DELETE ON cash_payment.cashier_shifts
    FOR EACH ROW EXECUTE FUNCTION cash_payment.fn_block_audit_erasure();

CREATE OR REPLACE FUNCTION cash_payment.fn_guard_cashier_shift()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = cash_payment, pg_catalog
AS $$
DECLARE
    v_win RECORD;
BEGIN
    SELECT office_code, currency_code, status INTO v_win
    FROM cash_payment.teller_windows
    WHERE teller_window_id = NEW.teller_window_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'TELLER_WINDOW_NOT_FOUND: teller_window_id % does not exist.', NEW.teller_window_id;
    END IF;
    IF v_win.office_code <> NEW.office_code OR v_win.currency_code <> NEW.currency_code THEN
        RAISE EXCEPTION 'SHIFT_WINDOW_MISMATCH: shift (%, %) must match teller window (%, %).',
            NEW.office_code, NEW.currency_code, v_win.office_code, v_win.currency_code;
    END IF;
    IF NEW.status IN ('PLANNED', 'OPEN') AND v_win.status <> 'ACTIVE' THEN
        RAISE EXCEPTION 'TELLER_WINDOW_NOT_ACTIVE: teller window % is in status %.', NEW.teller_window_id, v_win.status;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF OLD.status IN ('CLOSED', 'CANCELLED') THEN
            RAISE EXCEPTION 'TERMINAL_SHIFT_IMMUTABLE: shift % is already % and cannot be modified.', OLD.shift_id, OLD.status;
        END IF;
        NEW.updated_at := clock_timestamp();
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_cashier_shifts_guard ON cash_payment.cashier_shifts;
CREATE TRIGGER trg_cashier_shifts_guard
    BEFORE INSERT OR UPDATE ON cash_payment.cashier_shifts
    FOR EACH ROW EXECUTE FUNCTION cash_payment.fn_guard_cashier_shift();

-- LIVE Cross-Schema Sync -> `security_iam.staff.has_open_cash_batch` (triggers Slice 004 `BATCH_LOCK`!)
CREATE OR REPLACE FUNCTION cash_payment.fn_sync_staff_open_cash_batch()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = cash_payment, security_iam, pg_catalog
AS $$
BEGIN
    UPDATE security_iam.staff s
    SET has_open_cash_batch = EXISTS (
        SELECT 1
        FROM cash_payment.cashier_shifts cs
        WHERE cs.cashier_staff_id = s.staff_id
          AND cs.status = 'OPEN'
    )
    WHERE s.staff_id = NEW.cashier_staff_id;

    IF TG_OP = 'UPDATE' AND OLD.cashier_staff_id <> NEW.cashier_staff_id THEN
        UPDATE security_iam.staff s
        SET has_open_cash_batch = EXISTS (
            SELECT 1
            FROM cash_payment.cashier_shifts cs
            WHERE cs.cashier_staff_id = s.staff_id
              AND cs.status = 'OPEN'
        )
        WHERE s.staff_id = OLD.cashier_staff_id;
    END IF;

    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION cash_payment.fn_sync_staff_open_cash_batch() FROM PUBLIC, anon, dba_maint_group;

DROP TRIGGER IF EXISTS trg_cashier_shifts_sync_staff_lock ON cash_payment.cashier_shifts;
CREATE TRIGGER trg_cashier_shifts_sync_staff_lock
    AFTER INSERT OR UPDATE OF status, cashier_staff_id ON cash_payment.cashier_shifts
    FOR EACH ROW EXECUTE FUNCTION cash_payment.fn_sync_staff_open_cash_batch();

-- ----------------------------------------------------------------------------
-- 4. `cash_payment.cash_movements` (Replaces `m_cashier_transactions`)
--    STRICTLY APPEND-ONLY | ZERO CASCADE DELETE | ROW-LOCKED BALANCE & LIMITS
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS cash_payment.cash_movements (
    movement_id                     UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    shift_id                        UUID NOT NULL REFERENCES cash_payment.cashier_shifts(shift_id) ON DELETE RESTRICT,
    office_code                     TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    currency_code                   TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    movement_type                   TEXT NOT NULL CHECK (movement_type IN (
                                        'ALLOCATE_FROM_VAULT',
                                        'SETTLE_TO_VAULT',
                                        'INWARD_CUSTOMER_CASH',
                                        'OUTWARD_CUSTOMER_CASH',
                                        'ADJUSTMENT_OVERAGE',
                                        'ADJUSTMENT_SHORTAGE'
                                    )),
    amount_minor                    BIGINT NOT NULL CHECK (amount_minor > 0),
    business_date                   DATE NOT NULL,
    idempotency_key                 TEXT NOT NULL UNIQUE CHECK (char_length(idempotency_key) BETWEEN 1 AND 255),
    external_entity_schema          TEXT,
    external_entity_ref_id          TEXT,
    gl_batch_ref_id                 BIGINT, -- Logical link to accounting.gl_journal_batches (zero FK!)
    approval_ticket_id              UUID REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    recorded_by_staff_id            UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    override_approved_by_staff_id   UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    note                            TEXT,
    created_at                      TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE cash_payment.cash_movements IS
    'حركات النقد الفعلية داخل درج الصراف (بديل m_cashier_transactions): إلحاق فقط (ممنوع UPDATE/DELETE بلا أي ON DELETE CASCADE)، مبالغ BIGINT موجبة صارمة، idempotency_key فريد، وفحص رصيد الدرج وسقف الصراف وموافقة المشرف لحظياً تحت قفل FOR UPDATE.';

CREATE INDEX IF NOT EXISTS idx_cash_movements_shift ON cash_payment.cash_movements (shift_id, created_at);

-- Compute exact net physical cash currently inside a cashier's drawer (strict BIGINT!)
CREATE OR REPLACE FUNCTION cash_payment.fn_get_shift_net_cash(p_shift_id UUID)
RETURNS BIGINT
LANGUAGE sql
STABLE
SET search_path = cash_payment, pg_catalog
AS $$
    SELECT COALESCE(
        SUM(
            CASE
                WHEN movement_type IN ('ALLOCATE_FROM_VAULT', 'INWARD_CUSTOMER_CASH', 'ADJUSTMENT_OVERAGE')
                    THEN amount_minor
                ELSE -amount_minor
            END
        ),
        0
    )::BIGINT
    FROM cash_payment.cash_movements
    WHERE shift_id = p_shift_id;
$$;

DROP TRIGGER IF EXISTS trg_cash_movements_immutable ON cash_payment.cash_movements;
CREATE TRIGGER trg_cash_movements_immutable
    BEFORE UPDATE OR DELETE ON cash_payment.cash_movements
    FOR EACH ROW EXECUTE FUNCTION cash_payment.fn_block_audit_erasure();

CREATE OR REPLACE FUNCTION cash_payment.fn_guard_cash_movement_insert()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = cash_payment, pg_catalog
AS $$
DECLARE
    v_shift       cash_payment.cashier_shifts%ROWTYPE;
    v_win         cash_payment.teller_windows%ROWTYPE;
    v_current_bal BIGINT;
    v_delta       BIGINT;
    v_proj_bal    BIGINT;
BEGIN
    -- Serialize concurrent cash postings on the SAME drawer shift!
    SELECT * INTO v_shift
    FROM cash_payment.cashier_shifts
    WHERE shift_id = NEW.shift_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'SHIFT_NOT_FOUND: shift_id % does not exist.', NEW.shift_id;
    END IF;
    IF v_shift.status <> 'OPEN' THEN
        RAISE EXCEPTION 'SHIFT_NOT_OPEN: cannot post cash movement on shift % in status %.', NEW.shift_id, v_shift.status;
    END IF;
    IF v_shift.office_code <> NEW.office_code OR v_shift.currency_code <> NEW.currency_code THEN
        RAISE EXCEPTION 'MOVEMENT_SHIFT_MISMATCH: movement (%, %) must match shift (%, %).',
            NEW.office_code, NEW.currency_code, v_shift.office_code, v_shift.currency_code;
    END IF;

    SELECT * INTO v_win
    FROM cash_payment.teller_windows
    WHERE teller_window_id = v_shift.teller_window_id;

    -- Single transaction limit requires distinct supervisor override (4-Eyes!)
    IF NEW.override_approved_by_staff_id IS NOT NULL AND NEW.override_approved_by_staff_id = v_shift.cashier_staff_id THEN
        RAISE EXCEPTION 'SELF_OVERRIDE_BLOCKED: cashier % cannot approve their own limit override.', v_shift.cashier_staff_id;
    END IF;

    IF NEW.movement_type IN ('INWARD_CUSTOMER_CASH', 'OUTWARD_CUSTOMER_CASH')
       AND NEW.amount_minor > v_win.single_txn_limit_minor
       AND NEW.override_approved_by_staff_id IS NULL THEN
        RAISE EXCEPTION 'TELLER_LIMIT_OVERRIDE_REQUIRED: amount % exceeds window single_txn_limit_minor % without supervisor override.',
            NEW.amount_minor, v_win.single_txn_limit_minor;
    END IF;

    v_current_bal := cash_payment.fn_get_shift_net_cash(NEW.shift_id);
    v_delta := CASE
        WHEN NEW.movement_type IN ('ALLOCATE_FROM_VAULT', 'INWARD_CUSTOMER_CASH', 'ADJUSTMENT_OVERAGE')
            THEN NEW.amount_minor
        ELSE -NEW.amount_minor
    END;
    v_proj_bal := v_current_bal + v_delta;

    IF v_proj_bal < 0 THEN
        RAISE EXCEPTION 'CASHIER_INSUFFICIENT_CASH: shift % balance (%) cannot cover outward movement (%).',
            NEW.shift_id, v_current_bal, NEW.amount_minor;
    END IF;

    IF v_proj_bal > v_win.daily_drawer_limit_minor AND NEW.override_approved_by_staff_id IS NULL THEN
        RAISE EXCEPTION 'DRAWER_LIMIT_EXCEEDED: projected balance (%) exceeds window daily_drawer_limit_minor (%).',
            v_proj_bal, v_win.daily_drawer_limit_minor;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_cash_movements_guard ON cash_payment.cash_movements;
CREATE TRIGGER trg_cash_movements_guard
    BEFORE INSERT ON cash_payment.cash_movements
    FOR EACH ROW EXECUTE FUNCTION cash_payment.fn_guard_cash_movement_insert();

-- ----------------------------------------------------------------------------
-- 5. `cash_payment.vault_cash_transfers_cit` (Replaces Fineract `m_office_transaction`, 2A.2!)
--    Inter-branch Cash-in-Transit (`101200`) + `RAK (8xxx)` unique reference + dual custody
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS cash_payment.vault_cash_transfers_cit (
    transfer_id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    from_vault_id             UUID NOT NULL REFERENCES cash_payment.branch_vaults_khazanah(vault_id) ON DELETE RESTRICT,
    to_vault_id               UUID NOT NULL REFERENCES cash_payment.branch_vaults_khazanah(vault_id) ON DELETE RESTRICT,
    currency_code             TEXT NOT NULL REFERENCES ref_data.currencies(currency_code) ON DELETE RESTRICT,
    amount_minor              BIGINT NOT NULL CHECK (amount_minor > 0),
    transit_gl_code           TEXT NOT NULL DEFAULT '101200', -- Cash in Transit GL pointer
    rak_open_item_ref         TEXT NOT NULL UNIQUE CHECK (char_length(rak_open_item_ref) BETWEEN 3 AND 128),
    business_date             DATE NOT NULL,
    status                    TEXT NOT NULL DEFAULT 'IN_TRANSIT' CHECK (status IN ('IN_TRANSIT', 'RECEIVED', 'DISCREPANCY', 'CANCELLED')),
    dispatched_by_a_staff_id  UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    dispatched_by_b_staff_id  UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    dispatched_at             TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    received_by_a_staff_id    UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    received_by_b_staff_id    UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    received_amount_minor     BIGINT CHECK (received_amount_minor IS NULL OR received_amount_minor >= 0),
    received_at               TIMESTAMPTZ,
    courier_seal_no           TEXT NOT NULL,
    transfer_note             TEXT,
    CONSTRAINT chk_cit_distinct_vaults CHECK (from_vault_id <> to_vault_id),
    CONSTRAINT chk_cit_dual_dispatch CHECK (dispatched_by_a_staff_id <> dispatched_by_b_staff_id),
    CONSTRAINT chk_cit_dual_receive CHECK (
        received_by_a_staff_id IS NULL
        OR (received_by_b_staff_id IS NOT NULL AND received_by_a_staff_id <> received_by_b_staff_id)
    ),
    CONSTRAINT chk_cit_received_fields CHECK (
        status <> 'RECEIVED' OR (
            received_by_a_staff_id IS NOT NULL
            AND received_by_b_staff_id IS NOT NULL
            AND received_amount_minor = amount_minor
            AND received_at IS NOT NULL
        )
    )
);

COMMENT ON TABLE cash_payment.vault_cash_transfers_cit IS
    'نقل النقد بين خزائن الفروع (Cash in Transit — بديل Fineract m_office_transaction من الوحدة 02 بند 2A.2): يفرض مفتاحَين عند الإرسال ومفتاحَين عند الاستلام، ورقم ختم شركة النقل، ومرجع تسوية فريد rak_open_item_ref للربط مع حسابات RAK.';

DROP TRIGGER IF EXISTS trg_cit_no_delete ON cash_payment.vault_cash_transfers_cit;
CREATE TRIGGER trg_cit_no_delete
    BEFORE DELETE ON cash_payment.vault_cash_transfers_cit
    FOR EACH ROW EXECUTE FUNCTION cash_payment.fn_block_audit_erasure();

-- ----------------------------------------------------------------------------
-- 6. ENABLE + FORCE RLS + OFFICE-SCOPED INITPLAN POLICIES
-- ----------------------------------------------------------------------------
DO $$
DECLARE
    t TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY[
        'branch_vaults_khazanah',
        'teller_windows',
        'cashier_shifts',
        'cash_movements',
        'vault_cash_transfers_cit'
    ] LOOP
        EXECUTE format('ALTER TABLE cash_payment.%I ENABLE ROW LEVEL SECURITY;', t);
        EXECUTE format('ALTER TABLE cash_payment.%I FORCE ROW LEVEL SECURITY;', t);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON cash_payment.%I;', t);
        EXECUTE format(
            'CREATE POLICY backend_full_access ON cash_payment.%I FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);',
            t
        );
    END LOOP;
END;
$$;

GRANT SELECT ON ALL TABLES IN SCHEMA cash_payment TO app_core_runtime;
GRANT EXECUTE ON FUNCTION cash_payment.fn_get_shift_net_cash(UUID) TO app_core_runtime, postgres, service_role;

-- Office-scoped runtime SELECT policies (InitPlan wrapped!)
DO $$
DECLARE
    t TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY['branch_vaults_khazanah', 'teller_windows', 'cashier_shifts', 'cash_movements'] LOOP
        EXECUTE format('DROP POLICY IF EXISTS r_cash_actor_active ON cash_payment.%I;', t);
        EXECUTE format(
            'CREATE POLICY r_cash_actor_active ON cash_payment.%I AS RESTRICTIVE FOR ALL TO app_core_runtime USING ((SELECT security_iam.fn_current_actor_is_active()));',
            t
        );
        EXECUTE format('DROP POLICY IF EXISTS p_cash_office_scope ON cash_payment.%I;', t);
        EXECUTE format($p$
            CREATE POLICY p_cash_office_scope ON cash_payment.%I
            AS PERMISSIVE FOR SELECT TO app_core_runtime
            USING (
                EXISTS (
                    SELECT 1
                    FROM security_iam.user_role_assignments ura
                    JOIN security_iam.roles r    ON r.role_code = ura.role_code
                    JOIN ref_data.offices ou     ON ou.office_code = ura.scoped_office_code
                    JOIN ref_data.offices target ON target.office_code = cash_payment.%I.office_code
                    WHERE ura.user_id = (SELECT security_iam.current_actor_id())
                      AND ura.role_code = (SELECT security_iam.current_active_role())
                      AND ura.status = 'ACTIVE'
                      AND now() <@ ura.valid_period
                      AND (
                          r.default_scope = 'INSTITUTION_WIDE'
                          OR (r.default_scope = 'SUBTREE'      AND target.org_path <@ ou.org_path)
                          OR (r.default_scope = 'EXACT_OFFICE' AND target.org_path =  ou.org_path)
                      )
                )
            );
        $p$, t, t);
    END LOOP;
END;
$$;

DROP POLICY IF EXISTS r_cit_actor_active ON cash_payment.vault_cash_transfers_cit;
CREATE POLICY r_cit_actor_active ON cash_payment.vault_cash_transfers_cit
AS RESTRICTIVE FOR ALL TO app_core_runtime
USING ((SELECT security_iam.fn_current_actor_is_active()));

DROP POLICY IF EXISTS p_cit_office_scope ON cash_payment.vault_cash_transfers_cit;
CREATE POLICY p_cit_office_scope ON cash_payment.vault_cash_transfers_cit
AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (
    EXISTS (
        SELECT 1
        FROM security_iam.user_role_assignments ura
        JOIN security_iam.roles r ON r.role_code = ura.role_code
        JOIN ref_data.offices ou  ON ou.office_code = ura.scoped_office_code
        WHERE ura.user_id = (SELECT security_iam.current_actor_id())
          AND ura.role_code = (SELECT security_iam.current_active_role())
          AND ura.status = 'ACTIVE'
          AND now() <@ ura.valid_period
          AND (
              r.default_scope = 'INSTITUTION_WIDE'
              OR EXISTS (
                  SELECT 1
                  FROM cash_payment.branch_vaults_khazanah v
                  JOIN ref_data.offices target ON target.office_code = v.office_code
                  WHERE v.vault_id IN (cash_payment.vault_cash_transfers_cit.from_vault_id, cash_payment.vault_cash_transfers_cit.to_vault_id)
                    AND (
                        (r.default_scope = 'SUBTREE'      AND target.org_path <@ ou.org_path)
                        OR (r.default_scope = 'EXACT_OFFICE' AND target.org_path =  ou.org_path)
                    )
              )
          )
    )
);

COMMIT;
