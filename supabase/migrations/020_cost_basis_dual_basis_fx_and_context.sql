-- ============================================================================
-- SLICE 020: WAVE 2A-2 (P04 + P09)
--   Cost-Basis Lots (FIFO / WEIGHTED_AVERAGE / SPECIFIC_ID — NO LIFO/HIFO)
--   + Dual-Basis Accrual/Cash P&L (Fatwa DSN-MUI 14/2000 & 15/2000 Bagi Hasil)
--   + T24 Position & Equivalence Spot FX Settlement (Sharf — DSN-MUI 28/2002)
--   + MtM Valuation Snapshots + Zero-Tolerance Balance Assertions
--   + Module-Scoped Period Locks (Subordinate to Hard gl_closures)
--   + Before -> Delta -> After Batch Context & Inline Journal Drawer
--
-- Table budget: 260 -> 266 base tables (+6 in `accounting` ONLY;
--   `platform_ops` = 16 unchanged; `reporting` = 0 new tables)
-- DAG law: Physical FKs from `accounting` point ONLY to (`accounting`, `ref_data`).
--   Logical refs (`price_quote_id`) are trigger-validated with zero upward FK.
-- COA law: 240 -> 243 accounts (+711400, +831100, +831200) with 1:1 handbook,
--   EN/AR/ID translations, and `reporting.dim_gl_account` parity (`003_verify`).
-- Terminology law: Account `262100` is ALWAYS `صندوق الأموال الخيرية (Dana Kebajikan)`.
-- Sharia laws:
--   - NO LIFO / HIFO / NONE cost booking (PSAK 202 / IAS 2 compliance).
--   - NO Beancount-style `pad` synthetic plug entries.
--   - NO short-selling (`bai' ma'dum`) or `SelfReduxError`.
--   - NO `SOCIAL_BAITUL_MAAL` (`262100`, `262200`) or CKPN (`721100–721400`)
--     in commercial `CASH` realization events or `Mudharabah` pool.
--   - Spot FX (`Sharf`) enforces `value_date = posting_date` (`Taqabudh`).
-- ============================================================================

BEGIN;
SET LOCAL search_path = accounting, ref_data, market_intel, security_iam, reporting, extensions, public, pg_catalog;

-- ============================================================================
-- SECTION 1: DEFERRED BALANCING DEFINER, ACCOUNT LIFECYCLE/COST COLUMNS,
--            3 FX DETAIL ACCOUNTS (711400, 831100, 831200),
--            AND TABLE 1/6 `accounting.gl_module_period_locks`
-- ============================================================================

-- 1A. Upgrade `accounting.fn_assert_gl_batch_balanced()` to SECURITY DEFINER
--     so deferred commit-time validation succeeds cleanly for `service_role`.
CREATE OR REPLACE FUNCTION accounting.fn_assert_gl_batch_balanced()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = accounting, extensions, pg_catalog
AS $$
DECLARE
    v_line_count  INT;
    v_imbalanced  RECORD;
    v_has_social  BOOLEAN;
    v_bad_social  RECORD;
    v_obs_imbal   RECORD;
BEGIN
    SELECT COUNT(*) INTO v_line_count
    FROM accounting.gl_journal_lines
    WHERE batch_id = NEW.batch_id;

    IF v_line_count < 2 THEN
        RAISE EXCEPTION 'DOUBLE_ENTRY_VIOLATION: batch_id % requires at least 2 journal lines (found %).',
            NEW.batch_id, v_line_count;
    END IF;

    -- 1. Zero-sum per (office_code, currency_code) -> enforces Hub-and-Spoke RAK automatically
    SELECT office_code, currency_code,
           SUM(amount_minor)     AS net_orig,
           SUM(lcy_amount_minor) AS net_lcy
    INTO v_imbalanced
    FROM accounting.gl_journal_lines
    WHERE batch_id = NEW.batch_id
    GROUP BY office_code, currency_code
    HAVING SUM(amount_minor) <> 0 OR SUM(lcy_amount_minor) <> 0
    LIMIT 1;

    IF FOUND THEN
        RAISE EXCEPTION 'DOUBLE_ENTRY_VIOLATION: batch_id % unbalanced for office % currency % (net_orig=%, net_lcy=%).',
            NEW.batch_id, v_imbalanced.office_code, v_imbalanced.currency_code,
            v_imbalanced.net_orig, v_imbalanced.net_lcy;
    END IF;

    -- 2. Fatwa DSN-MUI 123/2018 STRICT SETTLEMENT WHITELIST
    SELECT BOOL_OR(a.fund_class = 'SOCIAL_BAITUL_MAAL')
    INTO v_has_social
    FROM accounting.gl_journal_lines l
    JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
    WHERE l.batch_id = NEW.batch_id;

    IF COALESCE(v_has_social, FALSE) THEN
        SELECT a.gl_code, a.account_class, a.fund_class, l.amount_minor
        INTO v_bad_social
        FROM accounting.gl_journal_lines l
        JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
        WHERE l.batch_id = NEW.batch_id
          AND a.fund_class <> 'SOCIAL_BAITUL_MAAL'
          AND NOT (
              a.gl_code IN (
                  '101100', '101200', '102100', '103100', '157100', '294100',
                  '211100', '211200', '211300', '211400', '213100'
              )
              OR a.gl_code LIKE '8%'
              OR (a.gl_code = '252100' AND l.amount_minor > 0)
          )
        LIMIT 1;

        IF FOUND THEN
            RAISE EXCEPTION 'SHARIA_FUND_COMMINGLING_VIOLATION: batch_id % mixes SOCIAL_BAITUL_MAAL with non-whitelisted account % (class=%, fund_class=%, amt=%). Violates Fatwa DSN-MUI 123/2018.',
                NEW.batch_id, v_bad_social.gl_code, v_bad_social.account_class, v_bad_social.fund_class, v_bad_social.amount_minor;
        END IF;
    END IF;

    -- 3. POJK 17/2024 Pasal 17 Off-Balance-Sheet Isolation: OFF_BS_ADMIN (9xxx) self-balances independently
    SELECT l.office_code, l.currency_code,
           SUM(l.amount_minor)     AS net_orig,
           SUM(l.lcy_amount_minor) AS net_lcy
    INTO v_obs_imbal
    FROM accounting.gl_journal_lines l
    JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
    WHERE l.batch_id = NEW.batch_id
      AND a.fund_class = 'OFF_BS_ADMIN'
    GROUP BY l.office_code, l.currency_code
    HAVING SUM(l.amount_minor) <> 0 OR SUM(l.lcy_amount_minor) <> 0
    LIMIT 1;

    IF FOUND THEN
        RAISE EXCEPTION 'OBS_MEMO_ISOLATION_VIOLATION: batch_id % OFF_BS_ADMIN legs do not self-balance for office % currency % (net_orig=%, net_lcy=%).',
            NEW.batch_id, v_obs_imbal.office_code, v_obs_imbal.currency_code,
            v_obs_imbal.net_orig, v_obs_imbal.net_lcy;
    END IF;

    RETURN NULL;
END;
$$;

REVOKE ALL ON FUNCTION accounting.fn_assert_gl_batch_balanced()
    FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
GRANT EXECUTE ON FUNCTION accounting.fn_assert_gl_batch_balanced()
    TO postgres, service_role;

-- Upgrade the remaining 4 deferrable GL constraint triggers to SECURITY DEFINER
-- (all 4 already have pinned search_path) so `service_role` deferred commits via RPCs
-- never fail with 42501 on commit-time invariant checks.
ALTER FUNCTION accounting.fn_assert_reversed_batch_has_reversal() SECURITY DEFINER;
REVOKE ALL ON FUNCTION accounting.fn_assert_reversed_batch_has_reversal()
    FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
GRANT EXECUTE ON FUNCTION accounting.fn_assert_reversed_batch_has_reversal()
    TO postgres, service_role;

ALTER FUNCTION accounting.fn_trg_enforce_triple_entry_on_gl() SECURITY DEFINER;
REVOKE ALL ON FUNCTION accounting.fn_trg_enforce_triple_entry_on_gl()
    FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
GRANT EXECUTE ON FUNCTION accounting.fn_trg_enforce_triple_entry_on_gl()
    TO postgres, service_role;

ALTER FUNCTION accounting.fn_trg_gl_batch_post_apply_lineage() SECURITY DEFINER;
REVOKE ALL ON FUNCTION accounting.fn_trg_gl_batch_post_apply_lineage()
    FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
GRANT EXECUTE ON FUNCTION accounting.fn_trg_gl_batch_post_apply_lineage()
    TO postgres, service_role;

ALTER FUNCTION accounting.fn_trg_gl_line_apply_lineage() SECURITY DEFINER;
REVOKE ALL ON FUNCTION accounting.fn_trg_gl_line_apply_lineage()
    FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
GRANT EXECUTE ON FUNCTION accounting.fn_trg_gl_line_apply_lineage()
    TO postgres, service_role;

ALTER FUNCTION accounting.fn_assert_gl_volume_floors() SECURITY DEFINER;
REVOKE ALL ON FUNCTION accounting.fn_assert_gl_volume_floors()
    FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
GRANT EXECUTE ON FUNCTION accounting.fn_assert_gl_volume_floors()
    TO postgres, service_role;

-- 1B. Add account lifecycle, currency restriction, and cost-booking columns on `accounting.gl_accounts`
ALTER TABLE accounting.gl_accounts
    ADD COLUMN IF NOT EXISTS cost_booking_method TEXT NOT NULL DEFAULT 'NONE',
    ADD COLUMN IF NOT EXISTS opened_date         DATE,
    ADD COLUMN IF NOT EXISTS closed_date         DATE,
    ADD COLUMN IF NOT EXISTS allowed_currencies  TEXT[];

ALTER TABLE accounting.gl_accounts
    DROP CONSTRAINT IF EXISTS gl_accounts_cost_booking_method_check;
ALTER TABLE accounting.gl_accounts
    ADD CONSTRAINT gl_accounts_cost_booking_method_check
    CHECK (cost_booking_method IN ('NONE', 'FIFO', 'WEIGHTED_AVERAGE', 'SPECIFIC_ID'));

ALTER TABLE accounting.gl_accounts
    DROP CONSTRAINT IF EXISTS gl_accounts_open_close_date_check;
ALTER TABLE accounting.gl_accounts
    ADD CONSTRAINT gl_accounts_open_close_date_check
    CHECK (closed_date IS NULL OR opened_date IS NULL OR closed_date >= opened_date);

-- Seed cost-booking methods on inventory, marketable securities, and physical gold bullion accounts
UPDATE accounting.gl_accounts SET cost_booking_method = 'FIFO'
WHERE gl_code IN ('141100', '141200', '141300', '141400');

UPDATE accounting.gl_accounts SET cost_booking_method = 'WEIGHTED_AVERAGE'
WHERE gl_code IN ('111100', '111200', '111300', '111400', '111500');

UPDATE accounting.gl_accounts SET cost_booking_method = 'SPECIFIC_ID'
WHERE gl_code = '142100';

-- 1C. Insert 3 atomic FX DETAIL accounts (711400, 831100, 831200)
--     with 1:1 handbook, EN/AR/ID translations, and `reporting.dim_gl_account` rows
DO $$
DECLARE
    v_parent_700 BIGINT;
    v_parent_800 BIGINT;
    v_id_711400  BIGINT;
    v_id_831100  BIGINT;
    v_id_831200  BIGINT;
BEGIN
    SELECT id INTO v_parent_700 FROM accounting.gl_accounts WHERE gl_code = '700000';
    SELECT id INTO v_parent_800 FROM accounting.gl_accounts WHERE gl_code = '800000';

    INSERT INTO accounting.gl_accounts (
        gl_code, name, parent_id, hierarchy, account_class, account_usage,
        normal_balance, fund_class, sharia_contract_tag, delta_capable,
        manual_entries_allowed, disabled, description
    ) VALUES (
        '711400', 'Foreign Exchange Spot Trading Losses (Sharf)', v_parent_700, '700000.711400'::ltree,
        'EXPENSE', 'DETAIL', 'DR', 'COMMERCIAL', 'SHARF', FALSE, FALSE, FALSE,
        'Realized loss on Sharia-compliant spot FX (Sharf) settlement. Mirror of 524100.'
    )
    ON CONFLICT (gl_code) DO UPDATE SET name = EXCLUDED.name
    RETURNING id INTO v_id_711400;

    INSERT INTO accounting.gl_accounts (
        gl_code, name, parent_id, hierarchy, account_class, account_usage,
        normal_balance, fund_class, sharia_contract_tag, delta_capable,
        manual_entries_allowed, disabled, description
    ) VALUES (
        '831100', 'FX Position Account (T24 Spot Sharf)', v_parent_800, '800000.831100'::ltree,
        'INTERBRANCH_ASSET', 'DETAIL', 'DR', 'COMMERCIAL', 'SHARF', FALSE, FALSE, FALSE,
        'Foreign-currency side clearing leg bridging multi-currency Sharf spot settlements per (office, currency).'
    )
    ON CONFLICT (gl_code) DO UPDATE SET name = EXCLUDED.name
    RETURNING id INTO v_id_831100;

    INSERT INTO accounting.gl_accounts (
        gl_code, name, parent_id, hierarchy, account_class, account_usage,
        normal_balance, fund_class, sharia_contract_tag, delta_capable,
        manual_entries_allowed, disabled, description
    ) VALUES (
        '831200', 'FX Equivalence Account (T24 Spot Sharf)', v_parent_800, '800000.831200'::ltree,
        'INTERBRANCH_LIABILITY', 'DETAIL', 'CR', 'COMMERCIAL', 'SHARF', FALSE, FALSE, FALSE,
        'Local-currency equivalence clearing leg pairing with 831100 on Sharf spot settlements.'
    )
    ON CONFLICT (gl_code) DO UPDATE SET name = EXCLUDED.name
    RETURNING id INTO v_id_831200;

    -- 1:1 Handbook rows
    INSERT INTO accounting.gl_account_handbook (
        gl_account_id, source_basis, fiqh_contract_nature, applicable_jurisdictions, local_market_notes
    ) VALUES
        (v_id_711400, 'DSN-MUI 28/2002 / AAOIFI SS 1 / Temenos T24 FX', 'SPOT_FX', ARRAY['ID','AAOIFI','MY','SA'],
         'Realized spot FX loss (Taqabudh same-day settlement only; no forward/NDF/swap).'),
        (v_id_831100, 'Temenos T24 Position Accounting / DSN-MUI 28/2002 / AAOIFI SS 1', 'SPOT_FX_POSITION', ARRAY['ID','AAOIFI','MY','SA'],
         'System-generated FCY currency position leg ensuring exact zero-sum per (office_code, currency_code).'),
        (v_id_831200, 'Temenos T24 Equivalence Accounting / DSN-MUI 28/2002 / AAOIFI SS 1', 'SPOT_FX_EQUIVALENCE', ARRAY['ID','AAOIFI','MY','SA'],
         'System-generated LCY equivalence leg paired against 831100; FX gain/loss posts to 524100/711400.')
    ON CONFLICT (gl_account_id) DO NOTHING;

    -- 1:1 EN/AR/ID Translations
    INSERT INTO accounting.gl_account_translations (
        gl_account_id, lang_code, display_name, plain_explanation, journal_example
    ) VALUES
        (v_id_711400, 'en', 'Foreign Exchange Spot Trading Losses (Sharf)',
         'Records realized losses incurred when settling spot foreign-exchange transactions (Sharf) at an unfavorable rate compared to book/spot value.',
         'DR 711400 FX Spot Loss / CR 101100 Cash (LCY)'),
        (v_id_711400, 'ar', 'خسائر تداول العملات الأجنبية الفوري (الصرف)',
         'يسجّل الخسارة المحققة عند تسوية عمليات الصرف الأجنبي الفوري (التقابض) بسعر أقل من القيمة الدفترية أو الفورية.',
         'مدين 711400 خسائر صرف فوري / دائن 101100 النقدية بالعملة المحلية'),
        (v_id_711400, 'id', 'Kerugian Transaksi Valuta Asing Spot (Sharf)',
         'Mencatat kerugian terealisasi atas penyelesaian transaksi valuta asing spot (Sharf) dengan prinsip Taqabudh.',
         'DR 711400 Kerugian Valas Spot / CR 101100 Kas Rupiah'),

        (v_id_831100, 'en', 'FX Position Account (T24 Spot Sharf)',
         'Bridges the foreign-currency leg of a spot Sharf settlement so each (office, currency) sub-ledger balances strictly to zero.',
         'DR 101100 Cash USD / CR 831100 FX Position USD'),
        (v_id_831100, 'ar', 'حساب مركز العملات الأجنبية (الصرف الفوري)',
         'حساب وسيط للجانب بالعملة الأجنبية عند تسوية الصرف الفوري لضمان توازن كل (فرع، عملة) إلى الصفر التام.',
         'مدين 101100 نقدية دولار / دائن 831100 مركز صرف دولار'),
        (v_id_831100, 'id', 'Rekening Posisi Valuta Asing (Sharf Spot)',
         'Akun perantara sisi valuta asing pada penyelesaian Sharf spot agar saldo per (kantor, mata uang) tepat nol.',
         'DR 101100 Kas USD / CR 831100 Posisi Valas USD'),

        (v_id_831200, 'en', 'FX Equivalence Account (T24 Spot Sharf)',
         'Pairs with 831100 on the local-currency side of a spot Sharf settlement; difference versus settled LCY posts to 524100 or 711400.',
         'DR 831200 FX Equivalence IDR / CR 101100 Cash IDR / CR 524100 FX Gain'),
        (v_id_831200, 'ar', 'حساب معادل العملة المحلية للصرف الفوري',
         'يقابل حساب 831100 على جانب العملة المحلية في تسوية الصرف الفوري، ويُرحَّل الفرق إلى 524100 أو 711400.',
         'مدين 831200 معادل صرف روبية / دائن 101100 نقدية روبية / دائن 524100 أرباح صرف'),
        (v_id_831200, 'id', 'Rekening Ekuivalen Mata Uang Lokal (Sharf Spot)',
         'Pasangan akun 831100 pada sisi mata uang lokal; selisih terhadap kas lokal dicatat ke 524100 atau 711400.',
         'DR 831200 Ekuivalen Valas IDR / CR 101100 Kas IDR / CR 524100 Keuntungan Valas')
    ON CONFLICT (gl_account_id, lang_code) DO NOTHING;

    -- 1:1 reporting.dim_gl_account rows (SCD2 current)
    INSERT INTO reporting.dim_gl_account (
        account_code, account_name, normal_balance, account_class, fund_class,
        sharia_contract, is_off_bs, valid_range, is_current
    )
    SELECT a.gl_code, a.name, a.normal_balance, a.account_class, a.fund_class,
           a.sharia_contract_tag, (a.fund_class = 'OFF_BS_ADMIN'),
           daterange(DATE '2020-01-01', NULL, '[)'), TRUE
    FROM accounting.gl_accounts a
    WHERE a.gl_code IN ('711400', '831100', '831200')
      AND NOT EXISTS (
          SELECT 1 FROM reporting.dim_gl_account d
          WHERE d.account_code = a.gl_code AND d.is_current = TRUE
      );
END;
$$;

-- 1D. Table 1/6: `accounting.gl_module_period_locks`
--     Subordinate to hard `accounting.gl_closures`: overrides can NEVER bypass `gl_closures`.
CREATE TABLE IF NOT EXISTS accounting.gl_module_period_locks (
    lock_id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    office_code              TEXT NOT NULL REFERENCES ref_data.offices(office_code),
    home_org_path            ltree NOT NULL,
    source_module            TEXT NOT NULL CHECK (char_length(btrim(source_module)) > 0),
    locked_through_date      DATE NOT NULL,
    is_active                BOOLEAN NOT NULL DEFAULT TRUE,
    lock_reason              TEXT NOT NULL CHECK (char_length(btrim(lock_reason)) > 0),
    locked_by                TEXT NOT NULL CHECK (char_length(btrim(locked_by)) > 0),
    locked_at                TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    override_ticket_ref      TEXT,
    override_maker_id        TEXT,
    override_checker_id      TEXT,
    override_allow_from_date DATE,
    override_expires_at      TIMESTAMPTZ,
    override_reason          TEXT,
    updated_at               TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT uq_module_period_lock_office_mod UNIQUE (office_code, source_module),
    CONSTRAINT chk_mpl_override_ticket_exp CHECK ((override_ticket_ref IS NULL) = (override_expires_at IS NULL)),
    CONSTRAINT chk_mpl_override_pair CHECK ((override_maker_id IS NULL) = (override_checker_id IS NULL)),
    CONSTRAINT chk_mpl_override_4eyes CHECK (override_checker_id IS NULL OR override_checker_id <> override_maker_id),
    CONSTRAINT chk_mpl_override_complete CHECK (
        override_ticket_ref IS NULL OR (
            NULLIF(btrim(override_ticket_ref), '') IS NOT NULL
            AND NULLIF(btrim(override_maker_id), '') IS NOT NULL
            AND NULLIF(btrim(override_checker_id), '') IS NOT NULL
            AND NULLIF(btrim(override_reason), '') IS NOT NULL
        )
    ),
    CONSTRAINT chk_mpl_override_from_le_lock CHECK (
        override_allow_from_date IS NULL OR override_allow_from_date <= locked_through_date
    )
);

CREATE INDEX IF NOT EXISTS idx_mpl_org_path ON accounting.gl_module_period_locks USING GIST (home_org_path);
CREATE INDEX IF NOT EXISTS idx_mpl_lookup ON accounting.gl_module_period_locks (office_code, source_module, is_active);

CREATE OR REPLACE FUNCTION accounting.fn_guard_module_period_lock()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, ref_data, pg_catalog
AS $$
BEGIN
    SELECT o.org_path INTO NEW.home_org_path
    FROM ref_data.offices o
    WHERE o.office_code = NEW.office_code;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', NEW.office_code;
    END IF;

    IF NEW.override_ticket_ref IS NOT NULL THEN
        IF TG_OP = 'INSERT'
           OR NEW.override_ticket_ref IS DISTINCT FROM OLD.override_ticket_ref
           OR NEW.override_expires_at IS DISTINCT FROM OLD.override_expires_at THEN
            IF NEW.override_expires_at <= clock_timestamp() THEN
                RAISE EXCEPTION 'OVERRIDE_ALREADY_EXPIRED: override_expires_at (%) must be in the future.', NEW.override_expires_at;
            END IF;
            IF NEW.override_expires_at > clock_timestamp() + interval '72 hours' THEN
                RAISE EXCEPTION 'OVERRIDE_TTL_TOO_LONG: module period override ticket % cannot exceed 72 hours.', NEW.override_ticket_ref;
            END IF;
        END IF;
    END IF;

    NEW.updated_at := clock_timestamp();
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_mpl_guard ON accounting.gl_module_period_locks;
CREATE TRIGGER trg_mpl_guard
    BEFORE INSERT OR UPDATE ON accounting.gl_module_period_locks
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_guard_module_period_lock();

-- 1E. Upgrade `accounting.fn_validate_gl_line_insert()` with opened_date, closed_date,
--     allowed_currencies, and module-scoped period lock gate (subordinate to hard gl_closures)
CREATE OR REPLACE FUNCTION accounting.fn_validate_gl_line_insert()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, extensions, pg_catalog
AS $$
DECLARE
    v_acc    RECORD;
    v_batch  RECORD;
    v_closed DATE;
    v_mpl    RECORD;
BEGIN
    SELECT batch_id, ledger_code, posting_date, source_module, is_manual, status
    INTO v_batch
    FROM accounting.gl_journal_batches
    WHERE batch_id = NEW.batch_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'BATCH_NOT_FOUND: batch_id % does not exist.', NEW.batch_id;
    END IF;
    IF v_batch.status = 'REVERSED' THEN
        RAISE EXCEPTION 'BATCH_REVERSED: cannot add lines to reversed batch_id %.', NEW.batch_id;
    END IF;

    SELECT gl_code, account_class, fund_class, account_usage, disabled,
           manual_entries_allowed, delta_capable, requires_juristic_triple_entry,
           opened_date, closed_date, allowed_currencies
    INTO v_acc
    FROM accounting.gl_accounts
    WHERE id = NEW.gl_account_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'GL_ACCOUNT_NOT_FOUND: gl_account_id % does not exist.', NEW.gl_account_id;
    END IF;
    IF v_acc.account_usage <> 'DETAIL' THEN
        RAISE EXCEPTION 'HEADER_ACCOUNT_NOT_POSTABLE: account % is HEADER; only DETAIL accounts accept journal lines.', v_acc.gl_code;
    END IF;
    IF v_acc.disabled THEN
        RAISE EXCEPTION 'GL_ACCOUNT_DISABLED: account % is disabled.', v_acc.gl_code;
    END IF;
    IF v_acc.opened_date IS NOT NULL AND v_batch.posting_date < v_acc.opened_date THEN
        RAISE EXCEPTION 'ACCOUNT_NOT_YET_OPEN: account % opened on %, cannot post on %.',
            v_acc.gl_code, v_acc.opened_date, v_batch.posting_date;
    END IF;
    IF v_acc.closed_date IS NOT NULL AND v_batch.posting_date > v_acc.closed_date THEN
        RAISE EXCEPTION 'ACCOUNT_CLOSED: account % closed on %, cannot post on %.',
            v_acc.gl_code, v_acc.closed_date, v_batch.posting_date;
    END IF;
    IF v_acc.allowed_currencies IS NOT NULL
       AND array_length(v_acc.allowed_currencies, 1) > 0
       AND NOT (NEW.currency_code = ANY (v_acc.allowed_currencies)) THEN
        RAISE EXCEPTION 'ACCOUNT_CURRENCY_NOT_ALLOWED: account % does not permit currency % (allowed=%).',
            v_acc.gl_code, NEW.currency_code, v_acc.allowed_currencies;
    END IF;

    IF v_batch.ledger_code <> 'BASE_0L' AND NOT v_acc.delta_capable THEN
        IF COALESCE(v_acc.requires_juristic_triple_entry, FALSE) THEN
            RAISE EXCEPTION 'DELTA_LEDGER_TRIPLE_ENTRY_FORBIDDEN: EXT_LEDGER_REQUIRES_DELTA_CAPABLE: account % (delta_capable=false, triple-entry) cannot post to overlay ledger %.',
                v_acc.gl_code, v_batch.ledger_code;
        END IF;
        RAISE EXCEPTION 'EXT_LEDGER_REQUIRES_DELTA_CAPABLE: account % (delta_capable=false) cannot post to overlay ledger %.',
            v_acc.gl_code, v_batch.ledger_code;
    END IF;
    IF v_batch.is_manual AND NOT v_acc.manual_entries_allowed THEN
        RAISE EXCEPTION 'MANUAL_ENTRY_NOT_ALLOWED: account % does not allow manual journal entries.', v_acc.gl_code;
    END IF;

    IF NEW.fund_pool_code = 'SOCIAL_FUND'
       AND v_acc.fund_class = 'COMMERCIAL'
       AND v_acc.account_class IN ('REVENUE', 'EXPENSE', 'EXPENSE_OR_ATTRIBUTION', 'ZAKAT_EXPENSE', 'TAX_EXPENSE') THEN
        RAISE EXCEPTION 'SHARIA_FUND_COMMINGLING_VIOLATION: SOCIAL_FUND cannot post to commercial P&L account %.', v_acc.gl_code;
    END IF;

    -- Gate 1 (SUPREME): Hard `gl_closures` — module overrides can NEVER bypass this!
    SELECT MAX(closing_date) INTO v_closed
    FROM accounting.gl_closures
    WHERE office_code = NEW.office_code;

    IF v_closed IS NOT NULL AND v_batch.posting_date <= v_closed THEN
        RAISE EXCEPTION 'ACCOUNTING_CLOSED: cannot post on % for office % (closed through %).',
            v_batch.posting_date, NEW.office_code, v_closed;
    END IF;

    -- Gate 2 (SUBORDINATE): Module-scoped period locks with expiring 4-eyes override tickets
    SELECT m.* INTO v_mpl
    FROM accounting.gl_module_period_locks m
    WHERE m.office_code = NEW.office_code
      AND m.is_active = TRUE
      AND m.source_module IN (v_batch.source_module, 'ALL')
      AND v_batch.posting_date <= m.locked_through_date
      AND NOT (
          m.override_ticket_ref IS NOT NULL
          AND m.override_checker_id IS NOT NULL
          AND m.override_checker_id <> m.override_maker_id
          AND m.override_expires_at > clock_timestamp()
          AND (m.override_allow_from_date IS NULL OR v_batch.posting_date >= m.override_allow_from_date)
      )
    LIMIT 1;

    IF FOUND THEN
        RAISE EXCEPTION 'MODULE_PERIOD_LOCKED: module % locked through % for office % (lock_module=%, reason=%).',
            v_batch.source_module, v_mpl.locked_through_date, NEW.office_code,
            v_mpl.source_module, v_mpl.lock_reason;
    END IF;

    RETURN NEW;
END;
$$;

-- ============================================================================
-- SECTION 2: TABLE 2/6 `gl_inventory_cost_lots`,
--            TABLE 3/6 `gl_inventory_lot_movements`,
--            COST-METHOD LOCK, AND `fn_book_inventory_lot_movement(...)`
-- ============================================================================

CREATE TABLE IF NOT EXISTS accounting.gl_inventory_cost_lots (
    lot_id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    ledger_code          TEXT NOT NULL REFERENCES accounting.gl_ledgers(ledger_code),
    office_code          TEXT NOT NULL REFERENCES ref_data.offices(office_code),
    home_org_path        ltree NOT NULL,
    gl_account_id        BIGINT NOT NULL REFERENCES accounting.gl_accounts(id),
    asset_class_code     TEXT NOT NULL REFERENCES ref_data.sharia_asset_classifications(asset_class_code),
    lot_ref_code         TEXT NOT NULL CHECK (char_length(btrim(lot_ref_code)) > 0),
    cost_method          TEXT NOT NULL CHECK (cost_method IN ('FIFO', 'WEIGHTED_AVERAGE', 'SPECIFIC_ID')),
    currency_code        TEXT NOT NULL REFERENCES ref_data.currencies(currency_code),
    qty_scale_exponent   SMALLINT NOT NULL DEFAULT 0 CHECK (qty_scale_exponent BETWEEN 0 AND 6),
    unit_code            TEXT NOT NULL CHECK (unit_code IN ('GRAM','TROY_OZ','KG','METRIC_TON','BARREL','SHARE_UNIT','PAR_100','CURRENCY_UNIT','UNIT')),
    acquired_date        DATE NOT NULL,
    origin_batch_id      BIGINT REFERENCES accounting.gl_journal_batches(batch_id),
    origin_line_id       BIGINT REFERENCES accounting.gl_journal_lines(line_id),
    original_qty_minor   BIGINT NOT NULL CHECK (original_qty_minor > 0),
    remaining_qty_minor  BIGINT NOT NULL CHECK (remaining_qty_minor >= 0),
    original_cost_minor  BIGINT NOT NULL CHECK (original_cost_minor > 0),
    remaining_cost_minor BIGINT NOT NULL CHECK (remaining_cost_minor >= 0),
    realized_pnl_minor   BIGINT NOT NULL DEFAULT 0,
    lot_status           TEXT NOT NULL DEFAULT 'OPEN' CHECK (lot_status IN ('OPEN', 'PARTIALLY_CONSUMED', 'CLOSED')),
    created_at           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT uq_inv_cost_lot_key UNIQUE (ledger_code, office_code, gl_account_id, asset_class_code, lot_ref_code),
    CONSTRAINT chk_inv_lot_qty_bounds CHECK (remaining_qty_minor <= original_qty_minor),
    CONSTRAINT chk_inv_lot_cost_bounds CHECK (remaining_cost_minor <= original_cost_minor),
    CONSTRAINT chk_inv_lot_zero_stranded_cost CHECK (NOT (remaining_qty_minor = 0 AND remaining_cost_minor <> 0)),
    CONSTRAINT chk_inv_lot_closed_matches_qty CHECK ((lot_status = 'CLOSED') = (remaining_qty_minor = 0))
);

CREATE INDEX IF NOT EXISTS idx_inv_lots_org_path ON accounting.gl_inventory_cost_lots USING GIST (home_org_path);
CREATE INDEX IF NOT EXISTS idx_inv_lots_fifo ON accounting.gl_inventory_cost_lots (ledger_code, office_code, gl_account_id, asset_class_code, acquired_date, created_at)
    WHERE remaining_qty_minor > 0;

CREATE TABLE IF NOT EXISTS accounting.gl_inventory_lot_movements (
    movement_id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    lot_id                 UUID NOT NULL REFERENCES accounting.gl_inventory_cost_lots(lot_id),
    batch_id               BIGINT REFERENCES accounting.gl_journal_batches(batch_id),
    line_id                BIGINT REFERENCES accounting.gl_journal_lines(line_id),
    movement_type          TEXT NOT NULL CHECK (movement_type IN ('ACQUIRE', 'REDUCE_SALE', 'REDUCE_IMPAIRMENT', 'REVERSAL_RESTORE', 'REVERSAL_CANCEL')),
    movement_date          DATE NOT NULL,
    qty_delta_minor        BIGINT NOT NULL CHECK (qty_delta_minor <> 0),
    cost_basis_delta_minor BIGINT NOT NULL CHECK (cost_basis_delta_minor <> 0),
    proceeds_minor         BIGINT CHECK (proceeds_minor IS NULL OR proceeds_minor >= 0),
    realized_pnl_minor     BIGINT,
    qty_after_minor        BIGINT NOT NULL CHECK (qty_after_minor >= 0),
    cost_after_minor       BIGINT NOT NULL CHECK (cost_after_minor >= 0),
    maker_id               TEXT NOT NULL CHECK (char_length(btrim(maker_id)) > 0),
    idempotency_key        TEXT NOT NULL CHECK (char_length(btrim(idempotency_key)) > 0),
    memo                   TEXT,
    created_at             TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT uq_inv_lot_movement_idem UNIQUE (idempotency_key, lot_id)
);

CREATE INDEX IF NOT EXISTS idx_inv_lot_mov_lot ON accounting.gl_inventory_lot_movements (lot_id, movement_date);
CREATE INDEX IF NOT EXISTS idx_inv_lot_mov_batch ON accounting.gl_inventory_lot_movements (batch_id) WHERE batch_id IS NOT NULL;

-- Guard `gl_inventory_cost_lots`: block direct UPDATE/DELETE outside RPC
CREATE OR REPLACE FUNCTION accounting.fn_guard_inventory_cost_lot()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, ref_data, pg_catalog
AS $$
DECLARE
    v_acct_method TEXT;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: deleting gl_inventory_cost_lots (lot_id=%) is forbidden.', OLD.lot_id;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF COALESCE(current_setting('bss.inv_lot_internal_write', true), '0') <> '1' THEN
            RAISE EXCEPTION 'INV_LOT_DIRECT_UPDATE_FORBIDDEN: update lot % exclusively via accounting.fn_book_inventory_lot_movement().', OLD.lot_id;
        END IF;
        IF NEW.lot_id <> OLD.lot_id
           OR NEW.ledger_code <> OLD.ledger_code
           OR NEW.office_code <> OLD.office_code
           OR NEW.gl_account_id <> OLD.gl_account_id
           OR NEW.asset_class_code <> OLD.asset_class_code
           OR NEW.lot_ref_code <> OLD.lot_ref_code
           OR NEW.cost_method <> OLD.cost_method
           OR NEW.currency_code <> OLD.currency_code
           OR NEW.qty_scale_exponent <> OLD.qty_scale_exponent
           OR NEW.unit_code <> OLD.unit_code THEN
            RAISE EXCEPTION 'INV_LOT_IMMUTABLE_IDENTITY: immutable identity columns on lot % cannot be altered.', OLD.lot_id;
        END IF;
        NEW.updated_at := clock_timestamp();
        RETURN NEW;
    END IF;

    -- INSERT validations
    SELECT o.org_path INTO NEW.home_org_path
    FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', NEW.office_code;
    END IF;

    SELECT a.cost_booking_method INTO v_acct_method
    FROM accounting.gl_accounts a WHERE a.id = NEW.gl_account_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'GL_ACCOUNT_NOT_FOUND: gl_account_id % does not exist.', NEW.gl_account_id;
    END IF;
    IF v_acct_method = 'NONE' THEN
        RAISE EXCEPTION 'COST_LOT_METHOD_DISABLED: gl_account_id % has cost_booking_method=NONE.', NEW.gl_account_id;
    END IF;
    IF NEW.cost_method <> v_acct_method THEN
        RAISE EXCEPTION 'COST_METHOD_MISMATCH: lot cost_method % does not match account cost_booking_method %.',
            NEW.cost_method, v_acct_method;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_inv_lot_guard ON accounting.gl_inventory_cost_lots;
CREATE TRIGGER trg_inv_lot_guard
    BEFORE INSERT OR UPDATE OR DELETE ON accounting.gl_inventory_cost_lots
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_guard_inventory_cost_lot();

-- Append-only guard for `gl_inventory_lot_movements`
CREATE OR REPLACE FUNCTION accounting.fn_block_inv_lot_movement_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, pg_catalog
AS $$
BEGIN
    RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: gl_inventory_lot_movements is immutable (% on movement_id=% forbidden).',
        TG_OP, OLD.movement_id;
END;
$$;

DROP TRIGGER IF EXISTS trg_inv_lot_mov_immutable ON accounting.gl_inventory_lot_movements;
CREATE TRIGGER trg_inv_lot_mov_immutable
    BEFORE UPDATE OR DELETE ON accounting.gl_inventory_lot_movements
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_block_inv_lot_movement_mutation();

-- Lock `cost_booking_method` alongside `lineage_policy` once activity exists
CREATE OR REPLACE FUNCTION accounting.fn_guard_gl_account_lineage_policy()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, pg_catalog
AS $$
BEGIN
    IF OLD.gl_code = '263100' AND NEW.lineage_policy <> 'LOCKED_CORPUS' THEN
        RAISE EXCEPTION 'WAQF_CORPUS_POLICY_LOCKED: Perpetual Cash Waqf account 263100 must remain LOCKED_CORPUS.';
    END IF;

    IF NEW.lineage_policy IS DISTINCT FROM OLD.lineage_policy THEN
        IF EXISTS (SELECT 1 FROM accounting.gl_fund_lots WHERE gl_account_id = OLD.id)
           OR EXISTS (
               SELECT 1 FROM accounting.gl_account_volumes
               WHERE gl_account_id = OLD.id AND (dr_volume_minor > 0 OR cr_volume_minor > 0)
           ) THEN
            RAISE EXCEPTION 'LINEAGE_POLICY_LOCKED_AFTER_ACTIVITY: cannot change lineage_policy on account % once lots or posted volume exist.', OLD.gl_code;
        END IF;
    END IF;

    IF NEW.cost_booking_method IS DISTINCT FROM OLD.cost_booking_method THEN
        IF EXISTS (SELECT 1 FROM accounting.gl_inventory_cost_lots WHERE gl_account_id = OLD.id) THEN
            RAISE EXCEPTION 'COST_METHOD_LOCKED_AFTER_LOTS: cannot change cost_booking_method on account % once cost lots exist.', OLD.gl_code;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_gl_acct_guard_lineage_policy ON accounting.gl_accounts;
CREATE TRIGGER trg_gl_acct_guard_lineage_policy
    BEFORE UPDATE OF lineage_policy, cost_booking_method ON accounting.gl_accounts
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_guard_gl_account_lineage_policy();

-- Helper: exact half-even integer division `(p_num / p_den)` using NUMERIC (zero IEEE-754 float!)
CREATE OR REPLACE FUNCTION accounting.fn_div_round_half_even(
    p_num NUMERIC,
    p_den NUMERIC
)
RETURNS BIGINT
LANGUAGE plpgsql
IMMUTABLE
SET search_path = pg_catalog
AS $$
DECLARE
    v_sign INT := 1;
    v_an   NUMERIC;
    v_ad   NUMERIC;
    v_q    NUMERIC;
    v_r    NUMERIC;
BEGIN
    IF p_den = 0 THEN
        RAISE EXCEPTION 'DIVISION_BY_ZERO: denominator cannot be zero.';
    END IF;
    IF p_num = 0 THEN
        RETURN 0;
    END IF;
    IF (p_num < 0) <> (p_den < 0) THEN
        v_sign := -1;
    END IF;
    v_an := abs(p_num);
    v_ad := abs(p_den);
    v_q  := pg_catalog.div(v_an, v_ad);
    v_r  := pg_catalog.mod(v_an, v_ad);
    IF (v_r * 2 > v_ad) OR (v_r * 2 = v_ad AND pg_catalog.mod(v_q, 2) = 1) THEN
        v_q := v_q + 1;
    END IF;
    RETURN (v_sign * v_q)::bigint;
END;
$$;

-- RPC: Book inventory cost-lot movement (`ACQUIRE`, `REDUCE_SALE`, `REDUCE_IMPAIRMENT`)
--      Enforces: NO LIFO/HIFO, NO short-selling (`bai' ma'dum`), NO `SelfReduxError`,
--      exact half-even + final-unit penny sweep, and exact Hamilton proceeds allocation.
CREATE OR REPLACE FUNCTION accounting.fn_book_inventory_lot_movement(
    p_ledger_code      TEXT,
    p_office_code      TEXT,
    p_gl_account_code  TEXT,
    p_asset_class_code TEXT,
    p_currency_code    TEXT,
    p_unit_code        TEXT,
    p_qty_scale_exp    SMALLINT,
    p_movement_type    TEXT,
    p_movement_date    DATE,
    p_qty_minor        BIGINT,
    p_total_cost_minor BIGINT,      -- required (>0) for ACQUIRE; ignored for REDUCE_*
    p_proceeds_minor   BIGINT,      -- optional (>=0) for REDUCE_SALE
    p_lot_ref_code     TEXT,        -- required for SPECIFIC_ID; optional for FIFO / WAC
    p_batch_id         BIGINT,
    p_line_id          BIGINT,
    p_idempotency_key  TEXT,
    p_maker_id         TEXT,
    p_memo             TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = accounting, ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_acc          RECORD;
    v_lot          RECORD;
    v_lot_ref      TEXT;
    v_avail_qty    BIGINT;
    v_rem_qty      BIGINT;
    v_take         BIGINT;
    v_cost_rel     BIGINT;
    v_new_qty      BIGINT;
    v_new_cost     BIGINT;
    v_new_status   TEXT;
    v_alloc_rows   JSONB := '[]'::jsonb;
    v_lots_arr     UUID[] := ARRAY[]::UUID[];
    v_qtys_arr     BIGINT[] := ARRAY[]::BIGINT[];
    v_costs_arr    BIGINT[] := ARRAY[]::BIGINT[];
    v_afterq_arr   BIGINT[] := ARRAY[]::BIGINT[];
    v_afterc_arr   BIGINT[] := ARRAY[]::BIGINT[];
    v_procs_arr    BIGINT[] := ARRAY[]::BIGINT[];
    v_rem_arr      NUMERIC[] := ARRAY[]::NUMERIC[];
    v_tot_proc_q   BIGINT := 0;
    v_deficit      BIGINT := 0;
    v_i            INT;
    v_n            INT;
    v_best_idx     INT;
    v_best_rem     NUMERIC;
    v_q_proc       NUMERIC;
    v_r_proc       NUMERIC;
    v_pnl          BIGINT;
    v_tot_cost_rel BIGINT := 0;
BEGIN
    IF p_movement_type NOT IN ('ACQUIRE', 'REDUCE_SALE', 'REDUCE_IMPAIRMENT') THEN
        RAISE EXCEPTION 'INVALID_MOVEMENT_TYPE: % (expected ACQUIRE, REDUCE_SALE, or REDUCE_IMPAIRMENT).', p_movement_type;
    END IF;
    IF p_qty_minor IS NULL OR p_qty_minor <= 0 THEN
        RAISE EXCEPTION 'INVALID_QTY: p_qty_minor must be > 0 (got %).', p_qty_minor;
    END IF;
    IF NULLIF(btrim(p_idempotency_key), '') IS NULL OR NULLIF(btrim(p_maker_id), '') IS NULL THEN
        RAISE EXCEPTION 'MISSING_AUDIT_FIELDS: idempotency_key and maker_id are required.';
    END IF;

    SELECT id, gl_code, cost_booking_method INTO v_acc
    FROM accounting.gl_accounts
    WHERE gl_code = p_gl_account_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'GL_ACCOUNT_NOT_FOUND: %', p_gl_account_code;
    END IF;
    IF v_acc.cost_booking_method = 'NONE' THEN
        RAISE EXCEPTION 'COST_LOT_METHOD_DISABLED: account % does not track cost-basis lots.', p_gl_account_code;
    END IF;

    -- Idempotency short-circuit
    IF EXISTS (SELECT 1 FROM accounting.gl_inventory_lot_movements WHERE idempotency_key = p_idempotency_key) THEN
        SELECT jsonb_build_object(
            'idempotent_replay', TRUE,
            'movements', jsonb_agg(jsonb_build_object(
                'lot_id', m.lot_id,
                'movement_type', m.movement_type,
                'qty_delta_minor', m.qty_delta_minor,
                'cost_basis_delta_minor', m.cost_basis_delta_minor,
                'proceeds_minor', m.proceeds_minor,
                'realized_pnl_minor', m.realized_pnl_minor
            ) ORDER BY m.created_at, m.lot_id)
        )
        INTO v_alloc_rows
        FROM accounting.gl_inventory_lot_movements m
        WHERE m.idempotency_key = p_idempotency_key;
        RETURN v_alloc_rows;
    END IF;

    IF v_acc.cost_booking_method = 'SPECIFIC_ID' AND NULLIF(btrim(p_lot_ref_code), '') IS NULL THEN
        RAISE EXCEPTION 'SPECIFIC_ID_REQUIRES_LOT_REF: account % requires explicit p_lot_ref_code.', p_gl_account_code;
    END IF;

    PERFORM set_config('bss.inv_lot_internal_write', '1', true);

    IF p_movement_type = 'ACQUIRE' THEN
        IF p_total_cost_minor IS NULL OR p_total_cost_minor <= 0 THEN
            PERFORM set_config('bss.inv_lot_internal_write', '0', true);
            RAISE EXCEPTION 'INVALID_COST: ACQUIRE requires p_total_cost_minor > 0.';
        END IF;

        IF v_acc.cost_booking_method = 'WEIGHTED_AVERAGE' THEN
            v_lot_ref := COALESCE(NULLIF(btrim(p_lot_ref_code), ''), 'WAC_POOL::' || p_asset_class_code || '::' || p_currency_code);
        ELSE
            v_lot_ref := COALESCE(NULLIF(btrim(p_lot_ref_code), ''), 'LOT::' || p_idempotency_key);
        END IF;

        -- SelfReduxError guard: cannot acquire and reduce the same lot_ref inside the same batch
        IF p_batch_id IS NOT NULL AND EXISTS (
            SELECT 1
            FROM accounting.gl_inventory_lot_movements m
            JOIN accounting.gl_inventory_cost_lots l ON l.lot_id = m.lot_id
            WHERE m.batch_id = p_batch_id
              AND l.ledger_code = p_ledger_code
              AND l.office_code = p_office_code
              AND l.gl_account_id = v_acc.id
              AND l.asset_class_code = p_asset_class_code
              AND l.lot_ref_code = v_lot_ref
              AND m.movement_type IN ('REDUCE_SALE', 'REDUCE_IMPAIRMENT')
        ) THEN
            PERFORM set_config('bss.inv_lot_internal_write', '0', true);
            RAISE EXCEPTION 'SELF_REDUX_ERROR: cannot acquire and reduce lot % in the same batch_id %.', v_lot_ref, p_batch_id;
        END IF;

        SELECT * INTO v_lot
        FROM accounting.gl_inventory_cost_lots
        WHERE ledger_code = p_ledger_code
          AND office_code = p_office_code
          AND gl_account_id = v_acc.id
          AND asset_class_code = p_asset_class_code
          AND lot_ref_code = v_lot_ref
        FOR UPDATE;

        IF FOUND AND v_acc.cost_booking_method = 'WEIGHTED_AVERAGE' THEN
            v_new_qty  := v_lot.remaining_qty_minor + p_qty_minor;
            v_new_cost := v_lot.remaining_cost_minor + p_total_cost_minor;
            UPDATE accounting.gl_inventory_cost_lots
            SET original_qty_minor   = original_qty_minor + p_qty_minor,
                remaining_qty_minor  = v_new_qty,
                original_cost_minor  = original_cost_minor + p_total_cost_minor,
                remaining_cost_minor = v_new_cost,
                lot_status           = CASE WHEN (original_qty_minor + p_qty_minor) = v_new_qty THEN 'OPEN' ELSE 'PARTIALLY_CONSUMED' END
            WHERE lot_id = v_lot.lot_id;
        ELSIF FOUND THEN
            PERFORM set_config('bss.inv_lot_internal_write', '0', true);
            RAISE EXCEPTION 'DUPLICATE_LOT_REF: lot_ref_code % already exists for % account %.',
                v_lot_ref, v_acc.cost_booking_method, p_gl_account_code;
        ELSE
            INSERT INTO accounting.gl_inventory_cost_lots (
                ledger_code, office_code, gl_account_id, asset_class_code, lot_ref_code,
                cost_method, currency_code, qty_scale_exponent, unit_code, acquired_date,
                origin_batch_id, origin_line_id, original_qty_minor, remaining_qty_minor,
                original_cost_minor, remaining_cost_minor, lot_status
            ) VALUES (
                p_ledger_code, p_office_code, v_acc.id, p_asset_class_code, v_lot_ref,
                v_acc.cost_booking_method, p_currency_code, p_qty_scale_exp, p_unit_code, p_movement_date,
                p_batch_id, p_line_id, p_qty_minor, p_qty_minor,
                p_total_cost_minor, p_total_cost_minor, 'OPEN'
            ) RETURNING * INTO v_lot;
            v_new_qty  := p_qty_minor;
            v_new_cost := p_total_cost_minor;
        END IF;

        INSERT INTO accounting.gl_inventory_lot_movements (
            lot_id, batch_id, line_id, movement_type, movement_date,
            qty_delta_minor, cost_basis_delta_minor, qty_after_minor, cost_after_minor,
            maker_id, idempotency_key, memo
        ) VALUES (
            v_lot.lot_id, p_batch_id, p_line_id, 'ACQUIRE', p_movement_date,
            p_qty_minor, p_total_cost_minor, v_new_qty, v_new_cost,
            btrim(p_maker_id), p_idempotency_key, p_memo
        );

        PERFORM set_config('bss.inv_lot_internal_write', '0', true);
        RETURN jsonb_build_object(
            'idempotent_replay', FALSE,
            'cost_method', v_acc.cost_booking_method,
            'lot_id', v_lot.lot_id,
            'lot_ref_code', v_lot_ref,
            'qty_after_minor', v_new_qty,
            'cost_after_minor', v_new_cost
        );
    END IF;

    -- REDUCE_SALE / REDUCE_IMPAIRMENT
    IF p_movement_type = 'REDUCE_SALE' AND p_proceeds_minor IS NOT NULL AND p_proceeds_minor < 0 THEN
        PERFORM set_config('bss.inv_lot_internal_write', '0', true);
        RAISE EXCEPTION 'INVALID_PROCEEDS: p_proceeds_minor cannot be negative.';
    END IF;

    SELECT COALESCE(SUM(l.remaining_qty_minor), 0)::bigint INTO v_avail_qty
    FROM accounting.gl_inventory_cost_lots l
    WHERE l.ledger_code = p_ledger_code
      AND l.office_code = p_office_code
      AND l.gl_account_id = v_acc.id
      AND l.asset_class_code = p_asset_class_code
      AND l.currency_code = p_currency_code
      AND l.remaining_qty_minor > 0
      AND (
          (v_acc.cost_booking_method = 'SPECIFIC_ID' AND l.lot_ref_code = btrim(p_lot_ref_code))
          OR (v_acc.cost_booking_method <> 'SPECIFIC_ID' AND (NULLIF(btrim(p_lot_ref_code), '') IS NULL OR l.lot_ref_code = btrim(p_lot_ref_code)))
      );

    IF v_avail_qty < p_qty_minor THEN
        PERFORM set_config('bss.inv_lot_internal_write', '0', true);
        RAISE EXCEPTION 'SHORT_SELLING_FORBIDDEN: available qty % < requested reduction % on account % asset % (bai'' ma''dum prohibited).',
            v_avail_qty, p_qty_minor, p_gl_account_code, p_asset_class_code;
    END IF;

    v_rem_qty := p_qty_minor;
    FOR v_lot IN
        SELECT *
        FROM accounting.gl_inventory_cost_lots l
        WHERE l.ledger_code = p_ledger_code
          AND l.office_code = p_office_code
          AND l.gl_account_id = v_acc.id
          AND l.asset_class_code = p_asset_class_code
          AND l.currency_code = p_currency_code
          AND l.remaining_qty_minor > 0
          AND (
              (v_acc.cost_booking_method = 'SPECIFIC_ID' AND l.lot_ref_code = btrim(p_lot_ref_code))
              OR (v_acc.cost_booking_method <> 'SPECIFIC_ID' AND (NULLIF(btrim(p_lot_ref_code), '') IS NULL OR l.lot_ref_code = btrim(p_lot_ref_code)))
          )
        ORDER BY l.acquired_date ASC, l.created_at ASC, l.lot_id ASC
        FOR UPDATE
    LOOP
        EXIT WHEN v_rem_qty = 0;

        -- SelfReduxError guard: cannot reduce a lot acquired inside the same batch
        IF p_batch_id IS NOT NULL AND EXISTS (
            SELECT 1 FROM accounting.gl_inventory_lot_movements m
            WHERE m.batch_id = p_batch_id AND m.lot_id = v_lot.lot_id AND m.movement_type = 'ACQUIRE'
        ) THEN
            PERFORM set_config('bss.inv_lot_internal_write', '0', true);
            RAISE EXCEPTION 'SELF_REDUX_ERROR: cannot acquire and reduce lot % in the same batch_id %.', v_lot.lot_ref_code, p_batch_id;
        END IF;

        v_take := LEAST(v_rem_qty, v_lot.remaining_qty_minor);

        -- Final-unit penny sweep guarantees zero stranded cost when remaining_qty_minor reaches 0
        IF v_take = v_lot.remaining_qty_minor THEN
            v_cost_rel := v_lot.remaining_cost_minor;
        ELSE
            v_cost_rel := accounting.fn_div_round_half_even(
                v_lot.remaining_cost_minor::numeric * v_take::numeric,
                v_lot.remaining_qty_minor::numeric
            );
            v_cost_rel := LEAST(v_cost_rel, v_lot.remaining_cost_minor);
        END IF;

        v_new_qty  := v_lot.remaining_qty_minor - v_take;
        v_new_cost := v_lot.remaining_cost_minor - v_cost_rel;
        v_lots_arr   := array_append(v_lots_arr, v_lot.lot_id);
        v_qtys_arr   := array_append(v_qtys_arr, v_take);
        v_costs_arr  := array_append(v_costs_arr, v_cost_rel);
        v_afterq_arr := array_append(v_afterq_arr, v_new_qty);
        v_afterc_arr := array_append(v_afterc_arr, v_new_cost);
        v_tot_cost_rel := v_tot_cost_rel + v_cost_rel;
        v_rem_qty := v_rem_qty - v_take;
    END LOOP;

    -- Exact Hamilton largest-remainder proceeds allocation across all matched lots
    v_n := COALESCE(array_length(v_lots_arr, 1), 0);
    IF p_movement_type = 'REDUCE_SALE' AND p_proceeds_minor IS NOT NULL THEN
        FOR v_i IN 1..v_n LOOP
            v_q_proc := pg_catalog.div(p_proceeds_minor::numeric * v_qtys_arr[v_i]::numeric, p_qty_minor::numeric);
            v_r_proc := pg_catalog.mod(p_proceeds_minor::numeric * v_qtys_arr[v_i]::numeric, p_qty_minor::numeric);
            v_procs_arr := array_append(v_procs_arr, v_q_proc::bigint);
            v_rem_arr   := array_append(v_rem_arr, v_r_proc);
            v_tot_proc_q := v_tot_proc_q + v_q_proc::bigint;
        END LOOP;
        v_deficit := p_proceeds_minor - v_tot_proc_q;
        WHILE v_deficit > 0 LOOP
            v_best_idx := 1;
            v_best_rem := -1;
            FOR v_i IN 1..v_n LOOP
                IF v_rem_arr[v_i] > v_best_rem THEN
                    v_best_rem := v_rem_arr[v_i];
                    v_best_idx := v_i;
                END IF;
            END LOOP;
            v_procs_arr[v_best_idx] := v_procs_arr[v_best_idx] + 1;
            v_rem_arr[v_best_idx]   := -1;
            v_deficit := v_deficit - 1;
        END LOOP;
    END IF;

    -- Apply lot updates + append movement rows
    FOR v_i IN 1..v_n LOOP
        v_pnl := CASE
            WHEN p_movement_type = 'REDUCE_SALE' AND p_proceeds_minor IS NOT NULL
                THEN v_procs_arr[v_i] - v_costs_arr[v_i]
            WHEN p_movement_type = 'REDUCE_IMPAIRMENT'
                THEN -v_costs_arr[v_i]
            ELSE NULL
        END;

        v_new_status := CASE WHEN v_afterq_arr[v_i] = 0 THEN 'CLOSED' ELSE 'PARTIALLY_CONSUMED' END;

        UPDATE accounting.gl_inventory_cost_lots
        SET remaining_qty_minor  = v_afterq_arr[v_i],
            remaining_cost_minor = v_afterc_arr[v_i],
            realized_pnl_minor   = realized_pnl_minor + COALESCE(v_pnl, 0),
            lot_status           = v_new_status
        WHERE lot_id = v_lots_arr[v_i];

        INSERT INTO accounting.gl_inventory_lot_movements (
            lot_id, batch_id, line_id, movement_type, movement_date,
            qty_delta_minor, cost_basis_delta_minor, proceeds_minor, realized_pnl_minor,
            qty_after_minor, cost_after_minor, maker_id, idempotency_key, memo
        ) VALUES (
            v_lots_arr[v_i], p_batch_id, p_line_id, p_movement_type, p_movement_date,
            -v_qtys_arr[v_i], -v_costs_arr[v_i],
            CASE WHEN p_movement_type = 'REDUCE_SALE' AND p_proceeds_minor IS NOT NULL THEN v_procs_arr[v_i] ELSE NULL END,
            v_pnl, v_afterq_arr[v_i], v_afterc_arr[v_i],
            btrim(p_maker_id), p_idempotency_key, p_memo
        );

        v_alloc_rows := v_alloc_rows || jsonb_build_array(jsonb_build_object(
            'lot_id', v_lots_arr[v_i],
            'qty_moved_minor', v_qtys_arr[v_i],
            'cost_relieved_minor', v_costs_arr[v_i],
            'proceeds_allocated_minor', CASE WHEN p_movement_type = 'REDUCE_SALE' AND p_proceeds_minor IS NOT NULL THEN v_procs_arr[v_i] ELSE NULL END,
            'realized_pnl_minor', v_pnl,
            'remaining_qty_minor', v_afterq_arr[v_i],
            'remaining_cost_minor', v_afterc_arr[v_i],
            'lot_status', v_new_status
        ));
    END LOOP;

    PERFORM set_config('bss.inv_lot_internal_write', '0', true);
    RETURN jsonb_build_object(
        'idempotent_replay', FALSE,
        'cost_method', v_acc.cost_booking_method,
        'total_qty_moved_minor', p_qty_minor,
        'total_cost_relieved_minor', v_tot_cost_rel,
        'total_proceeds_minor', p_proceeds_minor,
        'allocations', v_alloc_rows
    );
END;
$$;

-- ============================================================================
-- SECTION 3: TABLE 4/6 `gl_valuation_snapshots` (MtM, 4-EYES IMMUTABLE)
--            TABLE 5/6 `gl_balance_assertions` (0-TOLERANCE LEAF / SUBTREE)
-- ============================================================================

CREATE TABLE IF NOT EXISTS accounting.gl_valuation_snapshots (
    snapshot_id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    ledger_code                TEXT NOT NULL REFERENCES accounting.gl_ledgers(ledger_code),
    office_code                TEXT NOT NULL REFERENCES ref_data.offices(office_code),
    home_org_path              ltree NOT NULL,
    gl_account_id              BIGINT NOT NULL REFERENCES accounting.gl_accounts(id),
    asset_class_code           TEXT NOT NULL REFERENCES ref_data.sharia_asset_classifications(asset_class_code),
    lot_id                     UUID REFERENCES accounting.gl_inventory_cost_lots(lot_id),
    valuation_date             DATE NOT NULL,
    price_quote_id             BIGINT, -- logical ref to market_intel.price_quotes (no upward FK!)
    currency_code              TEXT NOT NULL REFERENCES ref_data.currencies(currency_code),
    qty_minor                  BIGINT NOT NULL CHECK (qty_minor >= 0),
    carrying_cost_minor        BIGINT NOT NULL CHECK (carrying_cost_minor >= 0),
    market_value_minor         BIGINT NOT NULL CHECK (market_value_minor >= 0),
    unrealized_gain_loss_minor BIGINT GENERATED ALWAYS AS (market_value_minor - carrying_cost_minor) STORED,
    valuation_basis            TEXT NOT NULL CHECK (valuation_basis IN ('FAIR_VALUE_FVTPL', 'FAIR_VALUE_FVOCI', 'LOWER_OF_COST_OR_NRV', 'MARK_TO_MARKET_INFO')),
    supersedes_snapshot_id     UUID REFERENCES accounting.gl_valuation_snapshots(snapshot_id),
    maker_id                   TEXT NOT NULL CHECK (char_length(btrim(maker_id)) > 0),
    checker_id                 TEXT NOT NULL CHECK (char_length(btrim(checker_id)) > 0),
    posted_batch_id            BIGINT REFERENCES accounting.gl_journal_batches(batch_id),
    created_at                 TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_val_snap_4eyes CHECK (checker_id <> maker_id),
    CONSTRAINT chk_val_snap_no_self_supersede CHECK (supersedes_snapshot_id IS NULL OR supersedes_snapshot_id <> snapshot_id)
);

CREATE INDEX IF NOT EXISTS idx_val_snap_org_path ON accounting.gl_valuation_snapshots USING GIST (home_org_path);
CREATE INDEX IF NOT EXISTS idx_val_snap_lookup ON accounting.gl_valuation_snapshots (ledger_code, office_code, valuation_date);

CREATE OR REPLACE FUNCTION accounting.fn_guard_valuation_snapshot()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = accounting, ref_data, market_intel, pg_catalog
AS $$
DECLARE
    v_lot RECORD;
BEGIN
    IF TG_OP IN ('UPDATE', 'DELETE') THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: gl_valuation_snapshots is immutable (% forbidden); insert a superseding snapshot instead.', TG_OP;
    END IF;

    SELECT o.org_path INTO NEW.home_org_path
    FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', NEW.office_code;
    END IF;

    IF NEW.price_quote_id IS NOT NULL THEN
        IF NOT EXISTS (SELECT 1 FROM market_intel.price_quotes pq WHERE pq.quote_id = NEW.price_quote_id) THEN
            RAISE EXCEPTION 'PRICE_QUOTE_NOT_FOUND: market_intel.price_quotes.quote_id % does not exist.', NEW.price_quote_id;
        END IF;
    END IF;

    IF NEW.lot_id IS NOT NULL THEN
        SELECT ledger_code, office_code, gl_account_id, asset_class_code, currency_code
        INTO v_lot
        FROM accounting.gl_inventory_cost_lots
        WHERE lot_id = NEW.lot_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'COST_LOT_NOT_FOUND: lot_id % does not exist.', NEW.lot_id;
        END IF;
        IF v_lot.ledger_code <> NEW.ledger_code
           OR v_lot.office_code <> NEW.office_code
           OR v_lot.gl_account_id <> NEW.gl_account_id
           OR v_lot.asset_class_code <> NEW.asset_class_code
           OR v_lot.currency_code <> NEW.currency_code THEN
            RAISE EXCEPTION 'VALUATION_LOT_MISMATCH: snapshot dimensions do not match lot_id %.', NEW.lot_id;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_val_snap_guard ON accounting.gl_valuation_snapshots;
CREATE TRIGGER trg_val_snap_guard
    BEFORE INSERT OR UPDATE OR DELETE ON accounting.gl_valuation_snapshots
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_guard_valuation_snapshot();

-- Table 5/6: `accounting.gl_balance_assertions` (Zero-Tolerance Beancount `balance` directive)
CREATE TABLE IF NOT EXISTS accounting.gl_balance_assertions (
    assertion_id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    ledger_code           TEXT NOT NULL REFERENCES accounting.gl_ledgers(ledger_code),
    office_code           TEXT NOT NULL REFERENCES ref_data.offices(office_code),
    home_org_path         ltree NOT NULL,
    gl_account_id         BIGINT NOT NULL REFERENCES accounting.gl_accounts(id),
    currency_code         TEXT NOT NULL REFERENCES ref_data.currencies(currency_code),
    fund_pool_code        TEXT CHECK (fund_pool_code IS NULL OR fund_pool_code IN ('OWN_EQUITY','DEPOSIT_POOL','QUASI_EQUITY_POOL','RIA_OBS_POOL','SOCIAL_FUND')),
    as_of_date            DATE NOT NULL,
    include_subtree       BOOLEAN NOT NULL DEFAULT FALSE,
    expected_signed_minor BIGINT NOT NULL,
    actual_signed_minor   BIGINT NOT NULL,
    variance_minor        BIGINT GENERATED ALWAYS AS (actual_signed_minor - expected_signed_minor) STORED,
    assertion_status      TEXT NOT NULL CHECK (assertion_status IN ('PASS', 'FAIL')),
    tolerance_minor       BIGINT NOT NULL DEFAULT 0 CHECK (tolerance_minor = 0),
    asserted_by           TEXT NOT NULL CHECK (char_length(btrim(asserted_by)) > 0),
    notes                 TEXT,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_bal_assert_status_exact CHECK ((assertion_status = 'PASS') = (actual_signed_minor = expected_signed_minor))
);

CREATE INDEX IF NOT EXISTS idx_bal_assert_org_path ON accounting.gl_balance_assertions USING GIST (home_org_path);
CREATE INDEX IF NOT EXISTS idx_bal_assert_lookup ON accounting.gl_balance_assertions (ledger_code, office_code, gl_account_id, as_of_date);

CREATE OR REPLACE FUNCTION accounting.fn_guard_balance_assertion()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, ref_data, pg_catalog
AS $$
BEGIN
    IF TG_OP IN ('UPDATE', 'DELETE') THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: gl_balance_assertions is immutable (% forbidden).', TG_OP;
    END IF;
    SELECT o.org_path INTO NEW.home_org_path
    FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', NEW.office_code;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_bal_assert_guard ON accounting.gl_balance_assertions;
CREATE TRIGGER trg_bal_assert_guard
    BEFORE INSERT OR UPDATE OR DELETE ON accounting.gl_balance_assertions
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_guard_balance_assertion();

-- RPC: Zero-tolerance leaf or `ltree` subtree GL balance assertion
CREATE OR REPLACE FUNCTION accounting.fn_assert_gl_account_balance(
    p_ledger_code           TEXT,
    p_office_code           TEXT,
    p_gl_account_code       TEXT,
    p_currency_code         TEXT,
    p_as_of_date            DATE,
    p_expected_signed_minor BIGINT,
    p_asserted_by           TEXT,
    p_include_subtree       BOOLEAN DEFAULT FALSE,
    p_fund_pool_code        TEXT DEFAULT NULL,
    p_notes                 TEXT DEFAULT NULL,
    p_raise_on_fail         BOOLEAN DEFAULT TRUE
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = accounting, ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_acc          RECORD;
    v_actual       BIGINT;
    v_status       TEXT;
    v_assertion_id UUID;
BEGIN
    SELECT id, gl_code, hierarchy INTO v_acc
    FROM accounting.gl_accounts
    WHERE gl_code = p_gl_account_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'GL_ACCOUNT_NOT_FOUND: %', p_gl_account_code;
    END IF;

    SELECT COALESCE(SUM(l.amount_minor), 0)::bigint
    INTO v_actual
    FROM accounting.gl_journal_lines l
    JOIN accounting.gl_journal_batches b ON b.batch_id = l.batch_id
    JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
    WHERE b.status IN ('POSTED', 'REVERSED')
      AND b.posting_date <= p_as_of_date
      AND (
          (p_ledger_code = 'BASE_0L' AND b.ledger_code = 'BASE_0L')
          OR (p_ledger_code <> 'BASE_0L' AND b.ledger_code IN ('BASE_0L', p_ledger_code))
      )
      AND l.office_code = p_office_code
      AND l.currency_code = p_currency_code
      AND (p_fund_pool_code IS NULL OR l.fund_pool_code = p_fund_pool_code)
      AND (
          (p_include_subtree AND a.hierarchy <@ v_acc.hierarchy)
          OR (NOT p_include_subtree AND a.id = v_acc.id)
      );

    v_status := CASE WHEN v_actual = p_expected_signed_minor THEN 'PASS' ELSE 'FAIL' END;

    IF v_status = 'FAIL' AND p_raise_on_fail THEN
        RAISE EXCEPTION 'BALANCE_ASSERTION_FAILED: ledger=% office=% acct=% (subtree=%) ccy=% as_of=% expected=% actual=% variance=% (zero tolerance).',
            p_ledger_code, p_office_code, p_gl_account_code, p_include_subtree, p_currency_code,
            p_as_of_date, p_expected_signed_minor, v_actual, (v_actual - p_expected_signed_minor);
    END IF;

    INSERT INTO accounting.gl_balance_assertions (
        ledger_code, office_code, gl_account_id, currency_code, fund_pool_code,
        as_of_date, include_subtree, expected_signed_minor, actual_signed_minor,
        assertion_status, tolerance_minor, asserted_by, notes
    ) VALUES (
        p_ledger_code, p_office_code, v_acc.id, p_currency_code, p_fund_pool_code,
        p_as_of_date, p_include_subtree, p_expected_signed_minor, v_actual,
        v_status, 0, btrim(p_asserted_by), p_notes
    ) RETURNING assertion_id INTO v_assertion_id;

    RETURN jsonb_build_object(
        'assertion_id', v_assertion_id,
        'assertion_status', v_status,
        'expected_signed_minor', p_expected_signed_minor,
        'actual_signed_minor', v_actual,
        'variance_minor', (v_actual - p_expected_signed_minor),
        'include_subtree', p_include_subtree
    );
END;
$$;

-- ============================================================================
-- SECTION 4: TABLE 6/6 `gl_cash_realization_events` (DUAL-BASIS ACCRUAL/CASH),
--            AUTO-NEGATION IN `fn_reverse_gl_batch`,
--            AND `fn_post_fcy_settlement_with_fx` (T24 POSITION/EQUIVALENCE)
-- ============================================================================

CREATE TABLE IF NOT EXISTS accounting.gl_cash_realization_events (
    realization_id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    ledger_code             TEXT NOT NULL REFERENCES accounting.gl_ledgers(ledger_code),
    office_code             TEXT NOT NULL REFERENCES ref_data.offices(office_code),
    home_org_path           ltree NOT NULL,
    accrual_batch_id        BIGINT NOT NULL REFERENCES accounting.gl_journal_batches(batch_id),
    accrual_line_id         BIGINT NOT NULL REFERENCES accounting.gl_journal_lines(line_id),
    settlement_batch_id     BIGINT REFERENCES accounting.gl_journal_batches(batch_id),
    gl_account_id           BIGINT NOT NULL REFERENCES accounting.gl_accounts(id),
    currency_code           TEXT NOT NULL REFERENCES ref_data.currencies(currency_code),
    fund_pool_code          TEXT NOT NULL CHECK (fund_pool_code IN ('OWN_EQUITY','DEPOSIT_POOL','QUASI_EQUITY_POOL','RIA_OBS_POOL','SOCIAL_FUND')),
    event_kind              TEXT NOT NULL CHECK (event_kind IN ('COLLECT', 'PAY', 'REVERSAL_NEGATE')),
    realization_date        DATE NOT NULL,
    realized_amount_minor   BIGINT NOT NULL CHECK (realized_amount_minor <> 0),
    realized_lcy_minor      BIGINT NOT NULL CHECK (realized_lcy_minor <> 0),
    reverses_realization_id UUID REFERENCES accounting.gl_cash_realization_events(realization_id),
    idempotency_key         TEXT NOT NULL UNIQUE CHECK (char_length(btrim(idempotency_key)) > 0),
    maker_id                TEXT NOT NULL CHECK (char_length(btrim(maker_id)) > 0),
    memo                    TEXT,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_cash_real_no_social_pool CHECK (fund_pool_code <> 'SOCIAL_FUND'),
    CONSTRAINT chk_cash_real_rev_pair CHECK ((event_kind = 'REVERSAL_NEGATE') = (reverses_realization_id IS NOT NULL))
);

CREATE INDEX IF NOT EXISTS idx_cash_real_org_path ON accounting.gl_cash_realization_events USING GIST (home_org_path);
CREATE INDEX IF NOT EXISTS idx_cash_real_report ON accounting.gl_cash_realization_events (ledger_code, office_code, realization_date);
CREATE INDEX IF NOT EXISTS idx_cash_real_accrual ON accounting.gl_cash_realization_events (accrual_batch_id, accrual_line_id);
CREATE INDEX IF NOT EXISTS idx_cash_real_settle ON accounting.gl_cash_realization_events (settlement_batch_id) WHERE settlement_batch_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS uq_cash_real_single_reversal
    ON accounting.gl_cash_realization_events (reverses_realization_id)
    WHERE reverses_realization_id IS NOT NULL;

CREATE OR REPLACE FUNCTION accounting.fn_guard_cash_realization_event()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = accounting, ref_data, pg_catalog
AS $$
DECLARE
    v_acc  RECORD;
    v_line RECORD;
BEGIN
    IF TG_OP IN ('UPDATE', 'DELETE') THEN
        RAISE EXCEPTION 'STRICTLY_APPEND_ONLY: gl_cash_realization_events is immutable (% forbidden).', TG_OP;
    END IF;

    SELECT o.org_path INTO NEW.home_org_path
    FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', NEW.office_code;
    END IF;

    SELECT gl_code, account_class, fund_class INTO v_acc
    FROM accounting.gl_accounts WHERE id = NEW.gl_account_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'GL_ACCOUNT_NOT_FOUND: gl_account_id % does not exist.', NEW.gl_account_id;
    END IF;
    IF v_acc.fund_class = 'SOCIAL_BAITUL_MAAL' OR v_acc.gl_code IN ('262100', '262200') THEN
        RAISE EXCEPTION 'SOCIAL_FUND_CASH_REALIZATION_FORBIDDEN: SOCIAL_BAITUL_MAAL account % cannot enter commercial cash-basis realization / Mudharabah pool.', v_acc.gl_code;
    END IF;
    IF v_acc.gl_code IN ('721100', '721200', '721300', '721400') THEN
        RAISE EXCEPTION 'CKPN_NON_CASH_FORBIDDEN: impairment/CKPN provision account % is non-cash and excluded from cash-basis P&L.', v_acc.gl_code;
    END IF;
    IF v_acc.account_class NOT IN ('REVENUE', 'EXPENSE', 'EXPENSE_OR_ATTRIBUTION', 'ZAKAT_EXPENSE', 'TAX_EXPENSE') THEN
        RAISE EXCEPTION 'NON_PL_CASH_REALIZATION_FORBIDDEN: account % (class=%) is not a P&L account.', v_acc.gl_code, v_acc.account_class;
    END IF;

    SELECT batch_id, gl_account_id, office_code, currency_code, fund_pool_code
    INTO v_line
    FROM accounting.gl_journal_lines
    WHERE line_id = NEW.accrual_line_id;
    IF NOT FOUND OR v_line.batch_id <> NEW.accrual_batch_id THEN
        RAISE EXCEPTION 'ACCRUAL_LINE_MISMATCH: accrual_line_id % does not belong to accrual_batch_id %.',
            NEW.accrual_line_id, NEW.accrual_batch_id;
    END IF;
    IF v_line.gl_account_id <> NEW.gl_account_id
       OR v_line.office_code <> NEW.office_code
       OR v_line.currency_code <> NEW.currency_code
       OR v_line.fund_pool_code <> NEW.fund_pool_code THEN
        RAISE EXCEPTION 'ACCRUAL_LINE_DIM_MISMATCH: event dimensions do not match accrual_line_id %.', NEW.accrual_line_id;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_cash_real_guard ON accounting.gl_cash_realization_events;
CREATE TRIGGER trg_cash_real_guard
    BEFORE INSERT OR UPDATE OR DELETE ON accounting.gl_cash_realization_events
    FOR EACH ROW EXECUTE FUNCTION accounting.fn_guard_cash_realization_event();

-- RPC: Record proportional cash realization against eligible P&L lines of an accrual batch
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
BEGIN
    IF p_collected_fraction_num IS NULL OR p_collected_fraction_den IS NULL
       OR p_collected_fraction_num <= 0 OR p_collected_fraction_den <= 0
       OR p_collected_fraction_num > p_collected_fraction_den THEN
        RAISE EXCEPTION 'INVALID_FRACTION: require 0 < num <= den (got %/%).', p_collected_fraction_num, p_collected_fraction_den;
    END IF;
    IF NULLIF(btrim(p_idempotency_key), '') IS NULL OR NULLIF(btrim(p_maker_id), '') IS NULL THEN
        RAISE EXCEPTION 'MISSING_AUDIT_FIELDS: idempotency_key and maker_id are required.';
    END IF;

    SELECT * INTO v_batch FROM accounting.gl_journal_batches WHERE batch_id = p_accrual_batch_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'BATCH_NOT_FOUND: accrual_batch_id % does not exist.', p_accrual_batch_id;
    END IF;
    IF v_batch.status <> 'POSTED' THEN
        RAISE EXCEPTION 'BATCH_NOT_POSTED: accrual_batch_id % is in status %.', p_accrual_batch_id, v_batch.status;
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
        'accrual_batch_id', p_accrual_batch_id,
        'events_created', v_cnt,
        'events', v_rows
    );
END;
$$;

-- Upgrade `accounting.fn_reverse_gl_batch(...)` to auto-negate `gl_cash_realization_events`
-- whenever an accrual or settlement batch (or its EXT_* children) is reversed.
CREATE OR REPLACE FUNCTION accounting.fn_reverse_gl_batch(
    p_batch_id          BIGINT,
    p_idempotency_key   TEXT,
    p_maker_id          TEXT,
    p_checker_id        TEXT,
    p_reason            TEXT,
    p_at_effective_date BOOLEAN DEFAULT TRUE
)
RETURNS BIGINT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = accounting, ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_orig           accounting.gl_journal_batches%ROWTYPE;
    v_child          accounting.gl_journal_batches%ROWTYPE;
    v_max_closed     DATE;
    v_jurisdiction   TEXT;
    v_rev_post_date  DATE;
    v_rev_biz_date   DATE;
    v_ppa            BOOLEAN := FALSE;
    v_rev_base_id    BIGINT;
    v_rev_child_id   BIGINT;
    v_ln             RECORD;
    v_ln_no          INT;
    v_ev             RECORD;
BEGIN
    IF NULLIF(btrim(p_maker_id), '') IS NULL
       OR NULLIF(btrim(p_checker_id), '') IS NULL
       OR btrim(p_checker_id) = btrim(p_maker_id) THEN
        RAISE EXCEPTION 'REVERSAL_4EYES_REQUIRED: reversing GL batch % requires distinct non-blank maker_id and checker_id.', p_batch_id;
    END IF;

    SELECT * INTO v_orig FROM accounting.gl_journal_batches WHERE batch_id = p_batch_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'BATCH_NOT_FOUND: batch_id % does not exist.', p_batch_id;
    END IF;
    IF v_orig.parent_base_batch_id IS NOT NULL THEN
        RAISE EXCEPTION 'STANDALONE_OVERLAY_REVERSAL_FORBIDDEN: reverse parent BASE_0L batch % instead of overlay child %.',
            v_orig.parent_base_batch_id, p_batch_id;
    END IF;
    IF v_orig.status <> 'POSTED' THEN
        RAISE EXCEPTION 'INVALID_REVERSAL_STATE: batch_id % is in status % (expected POSTED).', p_batch_id, v_orig.status;
    END IF;
    IF v_orig.reverses_batch_id IS NOT NULL THEN
        RAISE EXCEPTION 'REVERSAL_OF_REVERSAL_FORBIDDEN: batch_id % is already a reversal batch.', p_batch_id;
    END IF;

    SELECT MAX(c.closing_date), MIN(o.jurisdiction_code)
    INTO v_max_closed, v_jurisdiction
    FROM accounting.gl_journal_lines l
    JOIN accounting.gl_journal_batches b ON b.batch_id = l.batch_id
    JOIN ref_data.offices o ON o.office_code = l.office_code
    LEFT JOIN accounting.gl_closures c ON c.office_code = l.office_code
    WHERE b.batch_id = p_batch_id
       OR (b.parent_base_batch_id = p_batch_id AND b.status = 'POSTED');

    v_rev_biz_date := ref_data.fn_current_business_date(COALESCE(v_jurisdiction, 'ID'));

    IF v_max_closed IS NOT NULL AND v_orig.posting_date <= v_max_closed THEN
        IF p_at_effective_date THEN
            RAISE EXCEPTION 'CLOSED_PERIOD_REVERSAL_REQUIRES_CURRENT_DATE: batch % posting_date % is in closed period (through %); pass p_at_effective_date = FALSE to post prior-period adjustment on open date %.',
                p_batch_id, v_orig.posting_date, v_max_closed, v_rev_biz_date;
        END IF;
        v_rev_post_date := v_rev_biz_date;
        v_ppa := TRUE;
    ELSE
        v_rev_post_date := CASE WHEN p_at_effective_date THEN v_orig.posting_date ELSE v_rev_biz_date END;
        v_ppa := FALSE;
    END IF;

    INSERT INTO accounting.gl_journal_batches (
        ledger_code, posting_date, value_date, business_date, effective_at,
        idempotency_key, source_module, source_ref_id, status, is_manual,
        maker_id, checker_id, reverses_batch_id, posting_rule_code,
        gl_posting_template_code, prior_period_adjustment, description
    ) VALUES (
        v_orig.ledger_code, v_rev_post_date, v_orig.value_date, v_rev_biz_date, clock_timestamp(),
        p_idempotency_key, v_orig.source_module, v_orig.source_ref_id, 'POSTED', FALSE,
        btrim(p_maker_id), btrim(p_checker_id), v_orig.batch_id, v_orig.posting_rule_code,
        v_orig.gl_posting_template_code, v_ppa, COALESCE(p_reason, 'Reversal of batch ' || p_batch_id)
    ) RETURNING batch_id INTO v_rev_base_id;

    v_ln_no := 0;
    FOR v_ln IN
        SELECT * FROM accounting.gl_journal_lines
        WHERE batch_id = v_orig.batch_id
        ORDER BY gl_account_id ASC, office_code ASC, currency_code ASC, fund_pool_code ASC, line_no ASC
    LOOP
        v_ln_no := v_ln_no + 1;
        INSERT INTO accounting.gl_journal_lines (
            batch_id, line_no, office_code, counterparty_office_code,
            gl_account_id, currency_code, amount_minor, lcy_amount_minor,
            fund_pool_code, external_owner_id, open_item_ref, memo
        ) VALUES (
            v_rev_base_id, v_ln_no, v_ln.office_code, v_ln.counterparty_office_code,
            v_ln.gl_account_id, v_ln.currency_code, -v_ln.amount_minor, -v_ln.lcy_amount_minor,
            v_ln.fund_pool_code, v_ln.external_owner_id, v_ln.open_item_ref, 'REV: ' || COALESCE(v_ln.memo, '')
        );
    END LOOP;

    UPDATE accounting.gl_journal_batches SET status = 'REVERSED' WHERE batch_id = v_orig.batch_id;

    -- Auto-negate any linked un-reversed cash realization events on the base batch
    FOR v_ev IN
        SELECT e.* FROM accounting.gl_cash_realization_events e
        WHERE (e.accrual_batch_id = v_orig.batch_id OR e.settlement_batch_id = v_orig.batch_id)
          AND e.event_kind IN ('COLLECT', 'PAY')
          AND NOT EXISTS (
              SELECT 1 FROM accounting.gl_cash_realization_events r
              WHERE r.reverses_realization_id = e.realization_id
          )
        ORDER BY e.created_at ASC, e.realization_id ASC
    LOOP
        INSERT INTO accounting.gl_cash_realization_events (
            ledger_code, office_code, accrual_batch_id, accrual_line_id,
            settlement_batch_id, gl_account_id, currency_code, fund_pool_code,
            event_kind, realization_date, realized_amount_minor, realized_lcy_minor,
            reverses_realization_id, idempotency_key, maker_id, memo
        ) VALUES (
            v_ev.ledger_code, v_ev.office_code, v_ev.accrual_batch_id, v_ev.accrual_line_id,
            v_rev_base_id, v_ev.gl_account_id, v_ev.currency_code, v_ev.fund_pool_code,
            'REVERSAL_NEGATE', v_rev_post_date, -v_ev.realized_amount_minor, -v_ev.realized_lcy_minor,
            v_ev.realization_id, p_idempotency_key || '::REV_CASH::' || v_ev.realization_id::text,
            btrim(p_maker_id), 'Auto-negated by reversal of batch ' || v_orig.batch_id
        );
    END LOOP;

    FOR v_child IN
        SELECT * FROM accounting.gl_journal_batches
        WHERE parent_base_batch_id = v_orig.batch_id AND status = 'POSTED'
        ORDER BY batch_id ASC
        FOR UPDATE
    LOOP
        INSERT INTO accounting.gl_journal_batches (
            ledger_code, posting_date, value_date, business_date, effective_at,
            idempotency_key, source_module, source_ref_id, status, is_manual,
            maker_id, checker_id, reverses_batch_id, parent_base_batch_id,
            posting_rule_code, gl_posting_template_code, prior_period_adjustment, description
        ) VALUES (
            v_child.ledger_code, v_rev_post_date, v_child.value_date, v_rev_biz_date, clock_timestamp(),
            p_idempotency_key || '::' || v_child.ledger_code, v_child.source_module, v_child.source_ref_id, 'POSTED', FALSE,
            btrim(p_maker_id), btrim(p_checker_id), v_child.batch_id, v_rev_base_id,
            v_child.posting_rule_code, v_child.gl_posting_template_code, v_ppa,
            'Overlay reversal of batch ' || v_child.batch_id
        ) RETURNING batch_id INTO v_rev_child_id;

        v_ln_no := 0;
        FOR v_ln IN
            SELECT * FROM accounting.gl_journal_lines
            WHERE batch_id = v_child.batch_id
            ORDER BY gl_account_id ASC, office_code ASC, currency_code ASC, fund_pool_code ASC, line_no ASC
        LOOP
            v_ln_no := v_ln_no + 1;
            INSERT INTO accounting.gl_journal_lines (
                batch_id, line_no, office_code, counterparty_office_code,
                gl_account_id, currency_code, amount_minor, lcy_amount_minor,
                fund_pool_code, external_owner_id, open_item_ref, memo
            ) VALUES (
                v_rev_child_id, v_ln_no, v_ln.office_code, v_ln.counterparty_office_code,
                v_ln.gl_account_id, v_ln.currency_code, -v_ln.amount_minor, -v_ln.lcy_amount_minor,
                v_ln.fund_pool_code, v_ln.external_owner_id, v_ln.open_item_ref, 'REV: ' || COALESCE(v_ln.memo, '')
            );
        END LOOP;

        UPDATE accounting.gl_journal_batches SET status = 'REVERSED' WHERE batch_id = v_child.batch_id;

        FOR v_ev IN
            SELECT e.* FROM accounting.gl_cash_realization_events e
            WHERE (e.accrual_batch_id = v_child.batch_id OR e.settlement_batch_id = v_child.batch_id)
              AND e.event_kind IN ('COLLECT', 'PAY')
              AND NOT EXISTS (
                  SELECT 1 FROM accounting.gl_cash_realization_events r
                  WHERE r.reverses_realization_id = e.realization_id
              )
            ORDER BY e.created_at ASC, e.realization_id ASC
        LOOP
            INSERT INTO accounting.gl_cash_realization_events (
                ledger_code, office_code, accrual_batch_id, accrual_line_id,
                settlement_batch_id, gl_account_id, currency_code, fund_pool_code,
                event_kind, realization_date, realized_amount_minor, realized_lcy_minor,
                reverses_realization_id, idempotency_key, maker_id, memo
            ) VALUES (
                v_ev.ledger_code, v_ev.office_code, v_ev.accrual_batch_id, v_ev.accrual_line_id,
                v_rev_child_id, v_ev.gl_account_id, v_ev.currency_code, v_ev.fund_pool_code,
                'REVERSAL_NEGATE', v_rev_post_date, -v_ev.realized_amount_minor, -v_ev.realized_lcy_minor,
                v_ev.realization_id, p_idempotency_key || '::REV_CASH::' || v_ev.realization_id::text,
                btrim(p_maker_id), 'Auto-negated by overlay reversal of batch ' || v_child.batch_id
            );
        END LOOP;
    END LOOP;

    RETURN v_rev_base_id;
END;
$$;

-- RPC: T24 Position (`831100`) & Equivalence (`831200`) Spot FX (`Sharf`) Settlement
--      Enforces DSN-MUI 28/2002 `Taqabudh` (`p_value_date = p_posting_date`),
--      realized FX gain (`524100`) / loss (`711400`), and exact `0/0` per `(office, currency)`.
CREATE OR REPLACE FUNCTION accounting.fn_post_fcy_settlement_with_fx(
    p_office_code          TEXT,
    p_posting_date         DATE,
    p_value_date           DATE,
    p_direction            TEXT,         -- 'BUY_FCY' or 'SELL_FCY'
    p_fcy_account_code     TEXT,
    p_fcy_currency_code    TEXT,
    p_fcy_amount_minor     BIGINT,
    p_lcy_account_code     TEXT,
    p_lcy_currency_code    TEXT,
    p_spot_lcy_minor       BIGINT,       -- LCY carrying/spot value of FCY leg
    p_settlement_lcy_minor BIGINT,       -- actual LCY cash paid/received
    p_fund_pool_code       TEXT,
    p_fx_pair_ref          TEXT,
    p_idempotency_key      TEXT,
    p_maker_id             TEXT,
    p_checker_id           TEXT,
    p_memo                 TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = accounting, ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_batch_id  BIGINT;
    v_fcy_id    BIGINT;
    v_lcy_id    BIGINT;
    v_pos_id    BIGINT;
    v_eq_id     BIGINT;
    v_gain_id   BIGINT;
    v_loss_id   BIGINT;
    v_fcy_fc    TEXT;
    v_lcy_fc    TEXT;
    v_pnl       BIGINT;
    v_pnl_code  TEXT;
    v_ln_no     INT := 0;
BEGIN
    IF p_direction NOT IN ('BUY_FCY', 'SELL_FCY') THEN
        RAISE EXCEPTION 'INVALID_FX_DIRECTION: % (expected BUY_FCY or SELL_FCY).', p_direction;
    END IF;
    IF p_value_date <> p_posting_date THEN
        RAISE EXCEPTION 'SHARF_TAQABUDH_VIOLATION: DSN-MUI 28/2002 requires spot FX value_date (%) = posting_date (%). Forward/NDF prohibited.',
            p_value_date, p_posting_date;
    END IF;
    IF p_fcy_currency_code = p_lcy_currency_code THEN
        RAISE EXCEPTION 'INVALID_FX_PAIR: FCY (%) and LCY (%) must differ.', p_fcy_currency_code, p_lcy_currency_code;
    END IF;
    IF p_fcy_amount_minor <= 0 OR p_spot_lcy_minor <= 0 OR p_settlement_lcy_minor <= 0 THEN
        RAISE EXCEPTION 'INVALID_FX_AMOUNT: all FX amounts must be > 0.';
    END IF;
    IF p_fund_pool_code = 'SOCIAL_FUND' THEN
        RAISE EXCEPTION 'SOCIAL_FUND_FX_FORBIDDEN: SOCIAL_FUND cannot execute commercial FX spot trading.';
    END IF;
    IF NULLIF(btrim(p_maker_id), '') IS NULL
       OR NULLIF(btrim(p_checker_id), '') IS NULL
       OR btrim(p_checker_id) = btrim(p_maker_id) THEN
        RAISE EXCEPTION 'FX_4EYES_REQUIRED: distinct non-blank maker_id and checker_id required.';
    END IF;

    SELECT id, fund_class INTO v_fcy_id, v_fcy_fc FROM accounting.gl_accounts WHERE gl_code = p_fcy_account_code;
    SELECT id, fund_class INTO v_lcy_id, v_lcy_fc FROM accounting.gl_accounts WHERE gl_code = p_lcy_account_code;
    SELECT id INTO v_pos_id  FROM accounting.gl_accounts WHERE gl_code = '831100';
    SELECT id INTO v_eq_id   FROM accounting.gl_accounts WHERE gl_code = '831200';
    SELECT id INTO v_gain_id FROM accounting.gl_accounts WHERE gl_code = '524100';
    SELECT id INTO v_loss_id FROM accounting.gl_accounts WHERE gl_code = '711400';

    IF v_fcy_id IS NULL OR v_lcy_id IS NULL THEN
        RAISE EXCEPTION 'GL_ACCOUNT_NOT_FOUND: FCY (%) or LCY (%) account missing.', p_fcy_account_code, p_lcy_account_code;
    END IF;
    IF v_fcy_fc IN ('SOCIAL_BAITUL_MAAL', 'OFF_BS_ADMIN') OR v_lcy_fc IN ('SOCIAL_BAITUL_MAAL', 'OFF_BS_ADMIN') THEN
        RAISE EXCEPTION 'FX_FUND_CLASS_FORBIDDEN: FX settlement accounts must be commercial on-BS.';
    END IF;

    -- Positive v_pnl = GAIN (CR 524100), Negative v_pnl = LOSS (DR 711400)
    IF p_direction = 'BUY_FCY' THEN
        v_pnl := p_spot_lcy_minor - p_settlement_lcy_minor;
    ELSE
        v_pnl := p_settlement_lcy_minor - p_spot_lcy_minor;
    END IF;

    INSERT INTO accounting.gl_journal_batches (
        ledger_code, posting_date, value_date, business_date,
        idempotency_key, source_module, source_ref_id, status, is_manual,
        maker_id, checker_id, description
    ) VALUES (
        'BASE_0L', p_posting_date, p_value_date, p_posting_date,
        p_idempotency_key, 'TREASURY', p_fx_pair_ref, 'POSTED', FALSE,
        btrim(p_maker_id), btrim(p_checker_id),
        COALESCE(p_memo, 'T24 Spot Sharf FX ' || p_direction || ' ' || p_fcy_currency_code || '/' || p_lcy_currency_code)
    ) RETURNING batch_id INTO v_batch_id;

    IF p_direction = 'BUY_FCY' THEN
        -- FCY leg (exact 0/0 in FCY & LCY)
        v_ln_no := v_ln_no + 1;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref, memo)
        VALUES (v_batch_id, v_ln_no, p_office_code, v_fcy_id, p_fcy_currency_code,  p_fcy_amount_minor,  p_spot_lcy_minor, p_fund_pool_code, p_fx_pair_ref, 'BUY FCY received');
        v_ln_no := v_ln_no + 1;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref, memo)
        VALUES (v_batch_id, v_ln_no, p_office_code, v_pos_id, p_fcy_currency_code, -p_fcy_amount_minor, -p_spot_lcy_minor, p_fund_pool_code, p_fx_pair_ref, 'T24 FX Position');

        -- LCY leg (exact 0/0 in LCY)
        v_ln_no := v_ln_no + 1;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref, memo)
        VALUES (v_batch_id, v_ln_no, p_office_code, v_eq_id,  p_lcy_currency_code,  p_spot_lcy_minor,       p_spot_lcy_minor,       p_fund_pool_code, p_fx_pair_ref, 'T24 FX Equivalence');
        v_ln_no := v_ln_no + 1;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref, memo)
        VALUES (v_batch_id, v_ln_no, p_office_code, v_lcy_id, p_lcy_currency_code, -p_settlement_lcy_minor, -p_settlement_lcy_minor, p_fund_pool_code, p_fx_pair_ref, 'BUY FCY LCY paid');
    ELSE
        -- FCY leg (exact 0/0 in FCY & LCY)
        v_ln_no := v_ln_no + 1;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref, memo)
        VALUES (v_batch_id, v_ln_no, p_office_code, v_fcy_id, p_fcy_currency_code, -p_fcy_amount_minor, -p_spot_lcy_minor, p_fund_pool_code, p_fx_pair_ref, 'SELL FCY delivered');
        v_ln_no := v_ln_no + 1;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref, memo)
        VALUES (v_batch_id, v_ln_no, p_office_code, v_pos_id, p_fcy_currency_code,  p_fcy_amount_minor,  p_spot_lcy_minor, p_fund_pool_code, p_fx_pair_ref, 'T24 FX Position');

        -- LCY leg (exact 0/0 in LCY)
        v_ln_no := v_ln_no + 1;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref, memo)
        VALUES (v_batch_id, v_ln_no, p_office_code, v_eq_id,  p_lcy_currency_code, -p_spot_lcy_minor,      -p_spot_lcy_minor,       p_fund_pool_code, p_fx_pair_ref, 'T24 FX Equivalence');
        v_ln_no := v_ln_no + 1;
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref, memo)
        VALUES (v_batch_id, v_ln_no, p_office_code, v_lcy_id, p_lcy_currency_code,  p_settlement_lcy_minor, p_settlement_lcy_minor, p_fund_pool_code, p_fx_pair_ref, 'SELL FCY LCY received');
    END IF;

    IF v_pnl > 0 THEN
        v_ln_no := v_ln_no + 1;
        v_pnl_code := '524100';
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref, memo)
        VALUES (v_batch_id, v_ln_no, p_office_code, v_gain_id, p_lcy_currency_code, -v_pnl, -v_pnl, p_fund_pool_code, p_fx_pair_ref, 'Realized Sharf FX gain');
    ELSIF v_pnl < 0 THEN
        v_ln_no := v_ln_no + 1;
        v_pnl_code := '711400';
        INSERT INTO accounting.gl_journal_lines (batch_id, line_no, office_code, gl_account_id, currency_code, amount_minor, lcy_amount_minor, fund_pool_code, open_item_ref, memo)
        VALUES (v_batch_id, v_ln_no, p_office_code, v_loss_id, p_lcy_currency_code, abs(v_pnl), abs(v_pnl), p_fund_pool_code, p_fx_pair_ref, 'Realized Sharf FX loss');
    END IF;

    RETURN jsonb_build_object(
        'batch_id', v_batch_id,
        'direction', p_direction,
        'fx_pnl_minor', v_pnl,
        'fx_pnl_gl_code', v_pnl_code,
        'lines_posted', v_ln_no
    );
END;
$$;

-- ============================================================================
-- SECTION 5: REPORTING VIEW & RPCs (`0` NEW TABLES IN `reporting`!)
--   1. `reporting.v_inventory_lot_mtm_valuation` (security_invoker = true)
--   2. `reporting.fn_report_profit_and_loss(...)` (ACCRUAL vs CASH)
--   3. `reporting.fn_report_mudharabah_cash_pool(...)` (REVENUE vs PROFIT sharing)
--   4. `reporting.fn_get_batch_impact_context(p_batch_id)` (Before -> Delta -> After)
--   5. `reporting.fn_get_journal_by_reference(...)` (Inline Journal Drawer)
-- ============================================================================

CREATE OR REPLACE VIEW reporting.v_inventory_lot_mtm_valuation
WITH (security_invoker = true)
AS
SELECT
    l.lot_id,
    l.ledger_code,
    l.office_code,
    l.home_org_path,
    a.gl_code,
    a.name AS gl_name,
    l.asset_class_code,
    l.lot_ref_code,
    l.cost_method,
    l.currency_code,
    l.unit_code,
    l.qty_scale_exponent,
    l.acquired_date,
    l.remaining_qty_minor,
    l.remaining_cost_minor,
    l.lot_status,
    q.quote_id,
    q.source_code AS quote_source_code,
    q.quote_side,
    q.quote_date,
    q.price_minor AS quote_price_minor,
    q.unit_scale_exponent AS quote_unit_scale_exponent,
    CASE
        WHEN q.quote_id IS NULL THEN NULL::bigint
        ELSE ROUND(
            l.remaining_qty_minor::numeric
            * q.price_minor::numeric
            * power(10::numeric, q.unit_scale_exponent - l.qty_scale_exponent),
            0
        )::bigint
    END AS market_value_minor,
    CASE
        WHEN q.quote_id IS NULL THEN NULL::bigint
        ELSE (
            ROUND(
                l.remaining_qty_minor::numeric
                * q.price_minor::numeric
                * power(10::numeric, q.unit_scale_exponent - l.qty_scale_exponent),
                0
            )::bigint - l.remaining_cost_minor
        )
    END AS unrealized_gain_loss_minor
FROM accounting.gl_inventory_cost_lots l
JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
LEFT JOIN LATERAL (
    SELECT pq.quote_id, pq.source_code, pq.quote_side, pq.quote_date,
           pq.price_minor, pq.unit_scale_exponent
    FROM market_intel.price_quotes pq
    WHERE pq.asset_class_code = l.asset_class_code
      AND pq.quote_currency_code = l.currency_code
      AND pq.quote_side IN ('OFFICIAL_FIXING', 'MID', 'BID')
    ORDER BY pq.quote_date DESC, pq.effective_ts DESC, pq.quote_id DESC
    LIMIT 1
) q ON TRUE;

-- Dual-Basis P&L (`ACCRUAL` vs `CASH`) — SECURITY INVOKER (branch-scoped via FORCE RLS!)
CREATE OR REPLACE FUNCTION reporting.fn_report_profit_and_loss(
    p_ledger_code TEXT,
    p_office_code TEXT,
    p_from_date   DATE,
    p_to_date     DATE,
    p_basis       TEXT DEFAULT 'ACCRUAL'
)
RETURNS TABLE (
    gl_code              TEXT,
    account_name         TEXT,
    account_class        TEXT,
    fund_pool_code       TEXT,
    currency_code        TEXT,
    basis_used           TEXT,
    amount_signed_minor  BIGINT,
    display_amount_minor BIGINT
)
LANGUAGE plpgsql
STABLE
SECURITY INVOKER
SET search_path = reporting, accounting, ref_data, pg_catalog
AS $$
BEGIN
    IF p_basis NOT IN ('ACCRUAL', 'CASH') THEN
        RAISE EXCEPTION 'INVALID_PNL_BASIS: % (expected ACCRUAL or CASH).', p_basis;
    END IF;
    IF p_from_date > p_to_date THEN
        RAISE EXCEPTION 'INVALID_DATE_RANGE: p_from_date (%) > p_to_date (%).', p_from_date, p_to_date;
    END IF;

    IF p_basis = 'ACCRUAL' THEN
        RETURN QUERY
        SELECT a.gl_code, a.name, a.account_class, l.fund_pool_code, l.currency_code,
               'ACCRUAL'::text,
               SUM(l.amount_minor)::bigint,
               (CASE WHEN a.account_class = 'REVENUE' THEN -SUM(l.amount_minor) ELSE SUM(l.amount_minor) END)::bigint
        FROM accounting.gl_journal_lines l
        JOIN accounting.gl_journal_batches b ON b.batch_id = l.batch_id
        JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
        WHERE b.status IN ('POSTED', 'REVERSED')
          AND b.posting_date BETWEEN p_from_date AND p_to_date
          AND (
              (p_ledger_code = 'BASE_0L' AND b.ledger_code = 'BASE_0L')
              OR (p_ledger_code <> 'BASE_0L' AND b.ledger_code IN ('BASE_0L', p_ledger_code))
          )
          AND (p_office_code IS NULL OR l.office_code = p_office_code)
          AND a.account_class IN ('REVENUE', 'EXPENSE', 'EXPENSE_OR_ATTRIBUTION', 'ZAKAT_EXPENSE', 'TAX_EXPENSE')
          AND a.fund_class <> 'SOCIAL_BAITUL_MAAL'
        GROUP BY a.gl_code, a.name, a.account_class, l.fund_pool_code, l.currency_code
        HAVING SUM(l.amount_minor) <> 0
        ORDER BY a.gl_code, l.currency_code, l.fund_pool_code;
    ELSE
        RETURN QUERY
        SELECT a.gl_code, a.name, a.account_class, e.fund_pool_code, e.currency_code,
               'CASH'::text,
               SUM(e.realized_amount_minor)::bigint,
               (CASE WHEN a.account_class = 'REVENUE' THEN -SUM(e.realized_amount_minor) ELSE SUM(e.realized_amount_minor) END)::bigint
        FROM accounting.gl_cash_realization_events e
        JOIN accounting.gl_accounts a ON a.id = e.gl_account_id
        WHERE e.realization_date BETWEEN p_from_date AND p_to_date
          AND (
              (p_ledger_code = 'BASE_0L' AND e.ledger_code = 'BASE_0L')
              OR (p_ledger_code <> 'BASE_0L' AND e.ledger_code IN ('BASE_0L', p_ledger_code))
          )
          AND (p_office_code IS NULL OR e.office_code = p_office_code)
          AND a.fund_class <> 'SOCIAL_BAITUL_MAAL'
          AND a.gl_code NOT IN ('721100', '721200', '721300', '721400')
        GROUP BY a.gl_code, a.name, a.account_class, e.fund_pool_code, e.currency_code
        HAVING SUM(e.realized_amount_minor) <> 0
        ORDER BY a.gl_code, e.currency_code, e.fund_pool_code;
    END IF;
END;
$$;

-- Mudharabah Cash-Basis Distributable Pool (Fatwa DSN-MUI 14/2000 & 15/2000)
CREATE OR REPLACE FUNCTION reporting.fn_report_mudharabah_cash_pool(
    p_ledger_code   TEXT,
    p_office_code   TEXT,
    p_from_date     DATE,
    p_to_date       DATE,
    p_sharing_basis TEXT DEFAULT 'REVENUE_SHARING'
)
RETURNS TABLE (
    currency_code             TEXT,
    sharing_basis             TEXT,
    cash_revenue_minor        BIGINT,
    cash_direct_expense_minor BIGINT,
    distributable_pool_minor  BIGINT,
    sharia_basis_note         TEXT
)
LANGUAGE plpgsql
STABLE
SECURITY INVOKER
SET search_path = reporting, accounting, pg_catalog
AS $$
BEGIN
    IF p_sharing_basis NOT IN ('REVENUE_SHARING', 'PROFIT_SHARING') THEN
        RAISE EXCEPTION 'INVALID_SHARING_BASIS: % (expected REVENUE_SHARING or PROFIT_SHARING).', p_sharing_basis;
    END IF;

    RETURN QUERY
    WITH cash_agg AS (
        SELECT e.currency_code,
               COALESCE(SUM(CASE WHEN a.account_class = 'REVENUE' THEN -e.realized_amount_minor ELSE 0 END), 0)::bigint AS rev_cash,
               COALESCE(SUM(CASE WHEN a.account_class IN ('EXPENSE', 'EXPENSE_OR_ATTRIBUTION') THEN e.realized_amount_minor ELSE 0 END), 0)::bigint AS exp_cash
        FROM accounting.gl_cash_realization_events e
        JOIN accounting.gl_accounts a ON a.id = e.gl_account_id
        WHERE e.realization_date BETWEEN p_from_date AND p_to_date
          AND (
              (p_ledger_code = 'BASE_0L' AND e.ledger_code = 'BASE_0L')
              OR (p_ledger_code <> 'BASE_0L' AND e.ledger_code IN ('BASE_0L', p_ledger_code))
          )
          AND (p_office_code IS NULL OR e.office_code = p_office_code)
          AND a.fund_class <> 'SOCIAL_BAITUL_MAAL'
          AND a.gl_code NOT IN ('721100', '721200', '721300', '721400')
        GROUP BY e.currency_code
    )
    SELECT c.currency_code,
           p_sharing_basis,
           c.rev_cash,
           c.exp_cash,
           CASE WHEN p_sharing_basis = 'REVENUE_SHARING' THEN c.rev_cash ELSE (c.rev_cash - c.exp_cash) END,
           'Fatwa DSN-MUI 14/2000 & 15/2000: cash-basis realization only; CKPN & SOCIAL_BAITUL_MAAL excluded.'::text
    FROM cash_agg c
    ORDER BY c.currency_code;
END;
$$;

-- Fava `Before -> Delta -> After` Batch Impact Context (SECURITY INVOKER)
CREATE OR REPLACE FUNCTION reporting.fn_get_batch_impact_context(
    p_batch_id BIGINT
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY INVOKER
SET search_path = reporting, accounting, pg_catalog
AS $$
DECLARE
    v_batch  RECORD;
    v_scopes JSONB;
BEGIN
    SELECT batch_id, ledger_code, posting_date, value_date, business_date,
           recorded_at, approved_at, status, source_module, source_ref_id,
           gl_posting_template_code, reverses_batch_id, parent_base_batch_id, description
    INTO v_batch
    FROM accounting.gl_journal_batches
    WHERE batch_id = p_batch_id;

    IF NOT FOUND THEN
        RETURN NULL;
    END IF;

    WITH batch_delta AS (
        SELECT l.office_code, l.gl_account_id, a.gl_code, a.name AS account_name,
               l.currency_code, l.fund_pool_code,
               SUM(l.amount_minor)::bigint AS delta_signed_minor
        FROM accounting.gl_journal_lines l
        JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
        WHERE l.batch_id = p_batch_id
        GROUP BY l.office_code, l.gl_account_id, a.gl_code, a.name, l.currency_code, l.fund_pool_code
    ),
    prior_bal AS (
        SELECT d.office_code, d.gl_account_id, d.currency_code, d.fund_pool_code,
               COALESCE((
                   SELECT SUM(l2.amount_minor)::bigint
                   FROM accounting.gl_journal_lines l2
                   JOIN accounting.gl_journal_batches b2 ON b2.batch_id = l2.batch_id
                   WHERE l2.office_code = d.office_code
                     AND l2.gl_account_id = d.gl_account_id
                     AND l2.currency_code = d.currency_code
                     AND l2.fund_pool_code = d.fund_pool_code
                     AND b2.status IN ('POSTED', 'REVERSED')
                     AND (
                         (v_batch.ledger_code = 'BASE_0L' AND b2.ledger_code = 'BASE_0L')
                         OR (v_batch.ledger_code <> 'BASE_0L' AND b2.ledger_code IN ('BASE_0L', v_batch.ledger_code))
                     )
                     AND (
                         b2.posting_date < v_batch.posting_date
                         OR (b2.posting_date = v_batch.posting_date AND b2.batch_id < p_batch_id)
                     )
               ), 0)::bigint AS before_signed_minor
        FROM batch_delta d
    )
    SELECT COALESCE(jsonb_agg(jsonb_build_object(
        'office_code', d.office_code,
        'gl_code', d.gl_code,
        'account_name', d.account_name,
        'currency_code', d.currency_code,
        'fund_pool_code', d.fund_pool_code,
        'before_signed_minor', p.before_signed_minor,
        'delta_signed_minor', d.delta_signed_minor,
        'after_signed_minor', (p.before_signed_minor + d.delta_signed_minor)
    ) ORDER BY d.office_code, d.gl_code, d.currency_code, d.fund_pool_code), '[]'::jsonb)
    INTO v_scopes
    FROM batch_delta d
    JOIN prior_bal p
      ON p.office_code = d.office_code
     AND p.gl_account_id = d.gl_account_id
     AND p.currency_code = d.currency_code
     AND p.fund_pool_code = d.fund_pool_code;

    RETURN jsonb_build_object(
        'batch_id', v_batch.batch_id,
        'ledger_code', v_batch.ledger_code,
        'posting_date', v_batch.posting_date,
        'value_date', v_batch.value_date,
        'business_date', v_batch.business_date,
        'recorded_at', v_batch.recorded_at,
        'approved_at', v_batch.approved_at,
        'status', v_batch.status,
        'source_module', v_batch.source_module,
        'source_ref_id', v_batch.source_ref_id,
        'gl_posting_template_code', v_batch.gl_posting_template_code,
        'reverses_batch_id', v_batch.reverses_batch_id,
        'parent_base_batch_id', v_batch.parent_base_batch_id,
        'description', v_batch.description,
        'impacts', v_scopes
    );
END;
$$;

-- Inline Journal Drawer: returns BASE_0L + all linked EXT_* overlay batches & cash realizations
CREATE OR REPLACE FUNCTION reporting.fn_get_journal_by_reference(
    p_source_module TEXT,
    p_source_ref_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY INVOKER
SET search_path = reporting, accounting, pg_catalog
AS $$
DECLARE
    v_batches JSONB;
BEGIN
    SELECT COALESCE(jsonb_agg(jsonb_build_object(
        'batch_id', b.batch_id,
        'ledger_code', b.ledger_code,
        'posting_date', b.posting_date,
        'value_date', b.value_date,
        'business_date', b.business_date,
        'status', b.status,
        'parent_base_batch_id', b.parent_base_batch_id,
        'reverses_batch_id', b.reverses_batch_id,
        'description', b.description,
        'lines', (
            SELECT COALESCE(jsonb_agg(jsonb_build_object(
                'line_no', l.line_no,
                'office_code', l.office_code,
                'gl_code', a.gl_code,
                'account_name', a.name,
                'currency_code', l.currency_code,
                'amount_minor', l.amount_minor,
                'lcy_amount_minor', l.lcy_amount_minor,
                'fund_pool_code', l.fund_pool_code,
                'open_item_ref', l.open_item_ref,
                'memo', l.memo
            ) ORDER BY l.line_no), '[]'::jsonb)
            FROM accounting.gl_journal_lines l
            JOIN accounting.gl_accounts a ON a.id = l.gl_account_id
            WHERE l.batch_id = b.batch_id
        ),
        'cash_realization_count', (
            SELECT COUNT(*)::int FROM accounting.gl_cash_realization_events e
            WHERE e.accrual_batch_id = b.batch_id OR e.settlement_batch_id = b.batch_id
        )
    ) ORDER BY (b.ledger_code <> 'BASE_0L'), b.batch_id), '[]'::jsonb)
    INTO v_batches
    FROM accounting.gl_journal_batches b
    WHERE b.source_module = p_source_module
      AND b.source_ref_id = p_source_ref_id;

    RETURN jsonb_build_object(
        'source_module', p_source_module,
        'source_ref_id', p_source_ref_id,
        'batch_count', jsonb_array_length(v_batches),
        'batches', v_batches
    );
END;
$$;

-- ============================================================================
-- SECTION 6: ENABLE + FORCE RLS, POLICIES, GRANTS, & BILINGUAL COMMENTS
-- ============================================================================

DO $$
DECLARE
    v_tbl TEXT;
BEGIN
    FOREACH v_tbl IN ARRAY ARRAY[
        'gl_module_period_locks',
        'gl_inventory_cost_lots',
        'gl_inventory_lot_movements',
        'gl_valuation_snapshots',
        'gl_balance_assertions',
        'gl_cash_realization_events'
    ] LOOP
        EXECUTE format('ALTER TABLE accounting.%I ENABLE ROW LEVEL SECURITY', v_tbl);
        EXECUTE format('ALTER TABLE accounting.%I FORCE ROW LEVEL SECURITY', v_tbl);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON accounting.%I', v_tbl);
        EXECUTE format(
            'CREATE POLICY backend_full_access ON accounting.%I AS PERMISSIVE FOR ALL TO postgres, service_role USING (true) WITH CHECK (true)',
            v_tbl
        );
        EXECUTE format('REVOKE ALL ON accounting.%I FROM PUBLIC, anon, authenticated, dba_maint_group', v_tbl);
        EXECUTE format('GRANT ALL ON accounting.%I TO postgres, service_role', v_tbl);
        EXECUTE format('GRANT SELECT ON accounting.%I TO app_core_runtime', v_tbl);
    END LOOP;
END;
$$;

-- Office-scoped SELECT policies for the 5 parent tables carrying `office_code` + `home_org_path`
DO $$
DECLARE
    v_tbl TEXT;
BEGIN
    FOREACH v_tbl IN ARRAY ARRAY[
        'gl_module_period_locks',
        'gl_inventory_cost_lots',
        'gl_valuation_snapshots',
        'gl_balance_assertions',
        'gl_cash_realization_events'
    ] LOOP
        EXECUTE format('DROP POLICY IF EXISTS p_%s_select ON accounting.%I', v_tbl, v_tbl);
        EXECUTE format($p$
            CREATE POLICY p_%s_select ON accounting.%I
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
        $p$, v_tbl, v_tbl, v_tbl, v_tbl, v_tbl);
    END LOOP;
END;
$$;

-- Child table `gl_inventory_lot_movements` inherits scope from parent lot + RESTRICTIVE active actor
DROP POLICY IF EXISTS p_inv_lot_mov_select ON accounting.gl_inventory_lot_movements;
CREATE POLICY p_inv_lot_mov_select ON accounting.gl_inventory_lot_movements
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING (EXISTS (
        SELECT 1 FROM accounting.gl_inventory_cost_lots l
        WHERE l.lot_id = gl_inventory_lot_movements.lot_id
    ));

DROP POLICY IF EXISTS p_restrict_active_actor ON accounting.gl_inventory_lot_movements;
CREATE POLICY p_restrict_active_actor ON accounting.gl_inventory_lot_movements
    AS RESTRICTIVE FOR SELECT TO app_core_runtime
    USING ((SELECT security_iam.fn_current_actor_is_active()));

-- Read-only office-scoped SELECT policies on `gl_journal_lines` & `gl_journal_batches`
-- (powers SECURITY INVOKER reporting RPCs without widening write access!)
GRANT SELECT ON accounting.gl_journal_lines, accounting.gl_journal_batches TO app_core_runtime;

DROP POLICY IF EXISTS p_gl_lines_runtime_select ON accounting.gl_journal_lines;
CREATE POLICY p_gl_lines_runtime_select ON accounting.gl_journal_lines
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING (
        (SELECT security_iam.fn_current_actor_is_active())
        AND NOT (SELECT security_iam.fn_actor_denied_office(gl_journal_lines.office_code))
        AND EXISTS (
            SELECT 1
            FROM ref_data.offices eo
            JOIN security_iam.user_role_assignments ura
              ON ura.user_id = (SELECT security_iam.current_actor_id())
             AND ura.role_code = (SELECT security_iam.current_active_role())
             AND ura.status = 'ACTIVE'
             AND now() <@ ura.valid_period
            JOIN security_iam.roles r ON r.role_code = ura.role_code
            JOIN ref_data.offices ou ON ou.office_code = ura.scoped_office_code
            WHERE eo.office_code = gl_journal_lines.office_code
              AND (
                  r.default_scope = 'INSTITUTION_WIDE'
                  OR (r.default_scope = 'SUBTREE'      AND eo.org_path <@ ou.org_path)
                  OR (r.default_scope = 'EXACT_OFFICE' AND eo.org_path =  ou.org_path)
              )
        )
    );

DROP POLICY IF EXISTS p_gl_batches_runtime_select ON accounting.gl_journal_batches;
CREATE POLICY p_gl_batches_runtime_select ON accounting.gl_journal_batches
    AS PERMISSIVE FOR SELECT TO app_core_runtime
    USING (
        (SELECT security_iam.fn_current_actor_is_active())
        AND EXISTS (
            SELECT 1 FROM accounting.gl_journal_lines l
            WHERE l.batch_id = gl_journal_batches.batch_id
        )
    );

-- Function EXECUTE grants (strict least-privilege!)
REVOKE ALL ON FUNCTION accounting.fn_guard_module_period_lock() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION accounting.fn_guard_inventory_cost_lot() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION accounting.fn_block_inv_lot_movement_mutation() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION accounting.fn_guard_valuation_snapshot() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION accounting.fn_guard_balance_assertion() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
REVOKE ALL ON FUNCTION accounting.fn_guard_cash_realization_event() FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;

REVOKE ALL ON FUNCTION accounting.fn_div_round_half_even(NUMERIC, NUMERIC) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION accounting.fn_div_round_half_even(NUMERIC, NUMERIC) TO postgres, service_role;

REVOKE ALL ON FUNCTION accounting.fn_book_inventory_lot_movement(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, SMALLINT, TEXT, DATE, BIGINT, BIGINT, BIGINT, TEXT, BIGINT, BIGINT, TEXT, TEXT, TEXT)
    FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
GRANT EXECUTE ON FUNCTION accounting.fn_book_inventory_lot_movement(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, SMALLINT, TEXT, DATE, BIGINT, BIGINT, BIGINT, TEXT, BIGINT, BIGINT, TEXT, TEXT, TEXT)
    TO postgres, service_role;

REVOKE ALL ON FUNCTION accounting.fn_assert_gl_account_balance(TEXT, TEXT, TEXT, TEXT, DATE, BIGINT, TEXT, BOOLEAN, TEXT, TEXT, BOOLEAN)
    FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
GRANT EXECUTE ON FUNCTION accounting.fn_assert_gl_account_balance(TEXT, TEXT, TEXT, TEXT, DATE, BIGINT, TEXT, BOOLEAN, TEXT, TEXT, BOOLEAN)
    TO postgres, service_role;

REVOKE ALL ON FUNCTION accounting.fn_record_cash_realization(BIGINT, BIGINT, DATE, BIGINT, BIGINT, TEXT, TEXT, TEXT)
    FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
GRANT EXECUTE ON FUNCTION accounting.fn_record_cash_realization(BIGINT, BIGINT, DATE, BIGINT, BIGINT, TEXT, TEXT, TEXT)
    TO postgres, service_role;

REVOKE ALL ON FUNCTION accounting.fn_reverse_gl_batch(BIGINT, TEXT, TEXT, TEXT, TEXT, BOOLEAN)
    FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
GRANT EXECUTE ON FUNCTION accounting.fn_reverse_gl_batch(BIGINT, TEXT, TEXT, TEXT, TEXT, BOOLEAN)
    TO postgres, service_role;

REVOKE ALL ON FUNCTION accounting.fn_post_fcy_settlement_with_fx(TEXT, DATE, DATE, TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT, BIGINT, BIGINT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT)
    FROM PUBLIC, anon, authenticated, dba_maint_group, app_core_runtime;
GRANT EXECUTE ON FUNCTION accounting.fn_post_fcy_settlement_with_fx(TEXT, DATE, DATE, TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT, BIGINT, BIGINT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT)
    TO postgres, service_role;

-- Read-only reporting view & RPCs -> app_core_runtime, service_role, postgres
REVOKE ALL ON reporting.v_inventory_lot_mtm_valuation FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT SELECT ON reporting.v_inventory_lot_mtm_valuation TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION reporting.fn_report_profit_and_loss(TEXT, TEXT, DATE, DATE, TEXT) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION reporting.fn_report_profit_and_loss(TEXT, TEXT, DATE, DATE, TEXT) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION reporting.fn_report_mudharabah_cash_pool(TEXT, TEXT, DATE, DATE, TEXT) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION reporting.fn_report_mudharabah_cash_pool(TEXT, TEXT, DATE, DATE, TEXT) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION reporting.fn_get_batch_impact_context(BIGINT) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION reporting.fn_get_batch_impact_context(BIGINT) TO app_core_runtime, service_role, postgres;

REVOKE ALL ON FUNCTION reporting.fn_get_journal_by_reference(TEXT, TEXT) FROM PUBLIC, anon, authenticated, dba_maint_group;
GRANT EXECUTE ON FUNCTION reporting.fn_get_journal_by_reference(TEXT, TEXT) TO app_core_runtime, service_role, postgres;

-- Bilingual Arabic/English table comments
COMMENT ON TABLE accounting.gl_module_period_locks IS
    'أقفال الفترات المحاسبية على مستوى الوحدة (تابعة للإقفال الصلب gl_closures ولا يمكن تجاوز الإقفال الصلب أبداً) مع تذاكر استثناء بأربع أعين ومنتهية الصلاحية | Module-scoped accounting period locks subordinate to hard gl_closures with expiring 4-eyes override tickets.';
COMMENT ON TABLE accounting.gl_inventory_cost_lots IS
    'شرائح تكلفة المخزون والأوراق المالية والذهب (FIFO و WEIGHTED_AVERAGE و SPECIFIC_ID فقط — يُمنع LIFO و HIFO والبيع على المكشوف) | Exact-integer cost-basis lots (FIFO/WEIGHTED_AVERAGE/SPECIFIC_ID; LIFO/HIFO and short-selling prohibited).';
COMMENT ON TABLE accounting.gl_inventory_lot_movements IS
    'دفتر الحركات غير القابل للتعديل لشرائح تكلفة المخزون (شراء، بيع، هبوط قيمة، عكس) | Append-only movement ledger for inventory cost-basis lots.';
COMMENT ON TABLE accounting.gl_valuation_snapshots IS
    'لقطات التقييم بالسعر السوقي (MtM) غير القابلة للتعديل وبموافقة أربع أعين (ترتبط منطقياً بأسعار market_intel.price_quotes دون مفتاح خارجي صاعد) | Immutable 4-eyes mark-to-market valuation snapshots referencing market_intel.price_quotes logically.';
COMMENT ON TABLE accounting.gl_balance_assertions IS
    'تأكيدات الأرصدة الصفرية (صفر تسامح) على مستوى الحساب الفرعي أو الشجرة الفرعية ltree | Zero-tolerance balance assertions on leaf GL accounts or ltree subtrees.';
COMMENT ON TABLE accounting.gl_cash_realization_events IS
    'أحداث التحقق النقدي للأرباح والمصروفات لدعم الأساس المزدوج (استحقاق/نقدي) وتوزيع أرباح المضاربة وفق فتاوى DSN-MUI 14/2000 و15/2000 مع استبعاد صندوق الأموال الخيرية (262100/262200) ومخصصات CKPN | Append-only cash realization events powering Dual-Basis P&L and Mudharabah Bagi Hasil pools.';

COMMIT;
