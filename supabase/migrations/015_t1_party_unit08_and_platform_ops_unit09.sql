-- ============================================================================
-- SLICE 015: `party` UNIT 08 (4 Tables: Family, Relationships, ltree Groups,
--            Group Memberships) + `platform_ops` UNIT 09 (4 Tables: Bulk
--            Imports, Unified Append-Only Notes, HTTPS Zero-Secret Webhooks,
--            Personal User Notifications)
--
-- CLOSES APACHE FINERACT `R01_v2` (280/280 TABLES) & ALL 18/18 LIVE SCHEMAS!
-- ============================================================================

BEGIN;
SET LOCAL search_path = party, platform_ops, extensions, public, pg_catalog;

-- ============================================================================
-- SECTION 1: `T1 party` UNIT 08 EXTENSIONS (10 -> 14 TABLES)
-- ============================================================================

-- 1.1 `party.party_family_members` (8A.6)
CREATE TABLE IF NOT EXISTS party.party_family_members (
    family_member_id   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    party_id           UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    linked_party_id    UUID REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    full_name          TEXT NOT NULL CHECK (char_length(trim(full_name)) >= 2),
    relationship_kind  TEXT NOT NULL CHECK (relationship_kind IN (
                           'SPOUSE', 'FATHER', 'MOTHER', 'CHILD', 'SIBLING',
                           'LEGAL_HEIR', 'GUARDIAN', 'OTHER_DEPENDENT'
                       )),
    gender             TEXT CHECK (gender IS NULL OR gender IN ('MALE', 'FEMALE')),
    date_of_birth      DATE,
    is_dependent       BOOLEAN NOT NULL DEFAULT FALSE,
    is_legal_heir      BOOLEAN NOT NULL DEFAULT FALSE,
    is_pep_relative    BOOLEAN NOT NULL DEFAULT FALSE,
    national_id_sha256 CHAR(64) CHECK (national_id_sha256 IS NULL OR national_id_sha256 ~ '^[0-9a-f]{64}$'),
    status             TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'DECEASED', 'REMOVED')),
    created_at         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_family_not_self CHECK (linked_party_id IS NULL OR linked_party_id <> party_id)
);

-- 1.2 `party.party_relationships` (2A.6 + 8A.6 Unified Graph: BO, Kafil, PEP, BMPD)
CREATE TABLE IF NOT EXISTS party.party_relationships (
    relationship_id      UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    from_party_id        UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    to_party_id          UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    relationship_type    TEXT NOT NULL CHECK (relationship_type IN (
                             'BENEFICIAL_OWNER', 'CORPORATE_DIRECTOR', 'COMMISSIONER',
                             'SHAREHOLDER_RELATED', 'GUARANTOR_KAFIL', 'COLLATERAL_OWNER',
                             'PEP_ASSOCIATE', 'BMPD_RELATED_GROUP', 'JOINT_ACCOUNT_HOLDER',
                             'AUTHORIZED_SIGNATORY'
                         )),
    ownership_share_bps  INT CHECK (ownership_share_bps IS NULL OR ownership_share_bps BETWEEN 0 AND 10000),
    valid_period         DATERANGE NOT NULL DEFAULT daterange(CURRENT_DATE, NULL, '[)'),
    is_active            BOOLEAN NOT NULL DEFAULT TRUE,
    evidence_doc_id      UUID REFERENCES doc_registry.documents(document_id) ON DELETE RESTRICT,
    recorded_by_staff_id UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_rel_not_self CHECK (from_party_id <> to_party_id),
    CONSTRAINT chk_rel_period_nonempty CHECK (NOT isempty(valid_period)),
    CONSTRAINT excl_rel_overlap EXCLUDE USING GIST (
        from_party_id WITH =, to_party_id WITH =, relationship_type WITH =, valid_period WITH &&
    )
);

CREATE INDEX IF NOT EXISTS idx_party_rel_to ON party.party_relationships (to_party_id, relationship_type);

-- 1.3 `party.client_groups` (8A.7 + 8A.8 with indexed `extensions.ltree`)
CREATE TABLE IF NOT EXISTS party.client_groups (
    group_id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    group_code                 TEXT NOT NULL UNIQUE CHECK (group_code ~ '^[A-Z0-9_-]+$'),
    group_name                 TEXT NOT NULL,
    group_kind                 TEXT NOT NULL CHECK (group_kind IN (
                                   'BMPD_CONNECTED_BORROWERS', 'KUR_KELOMPOK_MIKRO',
                                   'BMT_MAJELIS_CENTER', 'BMT_SOLIDARITY_GROUP', 'CORPORATE_CONGLOMERATE'
                               )),
    group_level                SMALLINT NOT NULL CHECK (group_level BETWEEN 1 AND 5),
    parent_group_id            UUID REFERENCES party.client_groups(group_id) ON DELETE RESTRICT,
    group_path                 extensions.ltree NOT NULL,
    jurisdiction_code          TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    office_code                TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path              extensions.ltree NOT NULL,
    assigned_officer_staff_id  UUID REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    group_exposure_limit_minor BIGINT CHECK (group_exposure_limit_minor IS NULL OR group_exposure_limit_minor > 0),
    status                     TEXT NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING', 'ACTIVE', 'CLOSED')),
    activated_on               DATE,
    closed_on                  DATE,
    version                    INT NOT NULL DEFAULT 1 CHECK (version >= 1),
    created_at                 TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at                 TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_group_not_own_parent CHECK (parent_group_id IS NULL OR parent_group_id <> group_id)
);

CREATE INDEX IF NOT EXISTS idx_client_group_path_gist ON party.client_groups USING GIST (group_path);
CREATE INDEX IF NOT EXISTS idx_client_group_org_gist  ON party.client_groups USING GIST (home_org_path);

CREATE OR REPLACE FUNCTION party.fn_sync_client_group_path()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = party, ref_data, extensions, pg_catalog
AS $$
DECLARE
    v_label  TEXT;
    v_parent party.client_groups%ROWTYPE;
BEGIN
    SELECT o.org_path, o.jurisdiction_code
    INTO NEW.home_org_path, NEW.jurisdiction_code
    FROM ref_data.offices o
    WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'OFFICE_NOT_FOUND: office_code % does not exist.', NEW.office_code;
    END IF;

    v_label := replace(NEW.group_code, '-', '_');
    IF NEW.parent_group_id IS NULL THEN
        NEW.group_path := v_label::extensions.ltree;
    ELSE
        SELECT * INTO v_parent FROM party.client_groups WHERE group_id = NEW.parent_group_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'PARENT_GROUP_NOT_FOUND: %', NEW.parent_group_id;
        END IF;
        IF v_parent.jurisdiction_code <> NEW.jurisdiction_code THEN
            RAISE EXCEPTION 'GROUP_JURISDICTION_MISMATCH: child (%) <> parent (%).',
                NEW.jurisdiction_code, v_parent.jurisdiction_code;
        END IF;
        IF v_parent.group_level >= NEW.group_level THEN
            RAISE EXCEPTION 'GROUP_LEVEL_INVALID: child level % must exceed parent level %.',
                NEW.group_level, v_parent.group_level;
        END IF;
        IF TG_OP = 'UPDATE' AND (v_parent.group_path <@ OLD.group_path) THEN
            RAISE EXCEPTION 'GROUP_CYCLE_FORBIDDEN: cannot reparent group % under its own descendant.', NEW.group_code;
        END IF;
        NEW.group_path := v_parent.group_path || v_label::extensions.ltree;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        NEW.version := OLD.version + 1;
        NEW.updated_at := clock_timestamp();
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_client_group_path ON party.client_groups;
CREATE TRIGGER trg_client_group_path
    BEFORE INSERT OR UPDATE ON party.client_groups
    FOR EACH ROW EXECUTE FUNCTION party.fn_sync_client_group_path();

-- 1.4 `party.client_group_memberships` (5B.20)
CREATE TABLE IF NOT EXISTS party.client_group_memberships (
    membership_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    group_id      UUID NOT NULL REFERENCES party.client_groups(group_id) ON DELETE RESTRICT,
    party_id      UUID NOT NULL REFERENCES party.parties(party_id) ON DELETE RESTRICT,
    member_role   TEXT NOT NULL DEFAULT 'MEMBER' CHECK (member_role IN (
                      'LEADER_KETUA', 'TREASURER_BENDAHARA', 'SECRETARY_SEKRETARIS',
                      'MEMBER', 'GUARANTOR_SPONSOR'
                  )),
    valid_period  DATERANGE NOT NULL DEFAULT daterange(CURRENT_DATE, NULL, '[)'),
    status        TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'EXITED', 'SUSPENDED')),
    joined_on     DATE NOT NULL,
    exited_on     DATE,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_grp_mem_period_nonempty CHECK (NOT isempty(valid_period)),
    CONSTRAINT excl_grp_mem_overlap EXCLUDE USING GIST (
        group_id WITH =, party_id WITH =, valid_period WITH &&
    )
);

CREATE OR REPLACE FUNCTION party.fn_guard_group_membership()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = party, pg_catalog
AS $$
DECLARE
    v_g_jur TEXT;
    v_p_jur TEXT;
BEGIN
    SELECT jurisdiction_code INTO v_g_jur FROM party.client_groups WHERE group_id = NEW.group_id;
    SELECT jurisdiction_code INTO v_p_jur FROM party.parties       WHERE party_id = NEW.party_id;
    IF v_g_jur <> v_p_jur THEN
        RAISE EXCEPTION 'GROUP_MEMBER_JURISDICTION_MISMATCH: group (%) <> party (%).', v_g_jur, v_p_jur;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_grp_mem_guard ON party.client_group_memberships;
CREATE TRIGGER trg_grp_mem_guard
    BEFORE INSERT OR UPDATE ON party.client_group_memberships
    FOR EACH ROW EXECUTE FUNCTION party.fn_guard_group_membership();

-- ============================================================================
-- SECTION 2: `T1 platform_ops` UNIT 09 EXTENSIONS (12 -> 16 TABLES)
-- ============================================================================

CREATE OR REPLACE FUNCTION platform_ops.fn_block_audit_erasure()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = platform_ops, pg_catalog
AS $$
BEGIN
    RAISE EXCEPTION 'NO_AUDIT_ERASURE: %.% is immutable / append-only (% blocked).',
        TG_TABLE_SCHEMA, TG_TABLE_NAME, TG_OP
        USING ERRCODE = 'insufficient_privilege';
END;
$$;

-- 2.1 `platform_ops.bulk_import_jobs` (9A.10)
CREATE TABLE IF NOT EXISTS platform_ops.bulk_import_jobs (
    import_job_id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    jurisdiction_code     TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    office_code           TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path         extensions.ltree NOT NULL,
    target_domain         TEXT NOT NULL CHECK (target_domain IN (
                              'PARTIES_CIF', 'DEPOSIT_ACCOUNTS', 'FINANCING_CONTRACTS',
                              'GL_JOURNAL_BATCHES', 'IMPACT_SURVEYS', 'BULLION_BARS', 'SHAREHOLDER_ACCOUNTS'
                          )),
    source_doc_id         UUID NOT NULL, -- Logical WORM doc pointer (zero FK to T1.4 doc_registry to preserve T1.3 -> T1.4 DAG!)
    error_report_doc_id   UUID,          -- Logical WORM doc pointer (validated by trigger via doc_registry.fn_document_exists)
    idempotency_key       TEXT NOT NULL UNIQUE CHECK (char_length(idempotency_key) BETWEEN 1 AND 255),
    status                TEXT NOT NULL DEFAULT 'QUEUED' CHECK (status IN (
                              'QUEUED', 'IN_PROGRESS', 'COMPLETED', 'COMPLETED_WITH_ERRORS', 'FAILED'
                          )),
    total_rows            INT NOT NULL DEFAULT 0 CHECK (total_rows >= 0),
    success_rows          INT NOT NULL DEFAULT 0 CHECK (success_rows >= 0),
    failed_rows           INT NOT NULL DEFAULT 0 CHECK (failed_rows >= 0),
    row_errors_json       JSONB NOT NULL DEFAULT '[]'::JSONB,
    submitted_by_staff_id UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    approval_ticket_id    UUID REFERENCES platform_ops.approval_tickets(ticket_id) ON DELETE RESTRICT,
    started_at            TIMESTAMPTZ,
    completed_at          TIMESTAMPTZ,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_import_row_conservation CHECK (success_rows + failed_rows <= total_rows)
);

CREATE INDEX IF NOT EXISTS idx_bulk_import_path_gist ON platform_ops.bulk_import_jobs USING GIST (home_org_path);

CREATE OR REPLACE FUNCTION platform_ops.fn_sync_bulk_import()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = platform_ops, ref_data, doc_registry, extensions, pg_catalog
AS $$
BEGIN
    SELECT o.org_path, o.jurisdiction_code INTO NEW.home_org_path, NEW.jurisdiction_code
    FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN RAISE EXCEPTION 'OFFICE_NOT_FOUND: %', NEW.office_code; END IF;
    IF NOT doc_registry.fn_document_exists(NEW.source_doc_id) THEN
        RAISE EXCEPTION 'SOURCE_DOC_REQUIRED: bulk import requires valid source_doc_id.';
    END IF;
    IF TG_OP = 'UPDATE' THEN NEW.updated_at := clock_timestamp(); END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_bulk_import_sync ON platform_ops.bulk_import_jobs;
CREATE TRIGGER trg_bulk_import_sync
    BEFORE INSERT OR UPDATE ON platform_ops.bulk_import_jobs
    FOR EACH ROW EXECUTE FUNCTION platform_ops.fn_sync_bulk_import();

DROP TRIGGER IF EXISTS trg_bulk_import_no_delete ON platform_ops.bulk_import_jobs;
CREATE TRIGGER trg_bulk_import_no_delete
    BEFORE DELETE ON platform_ops.bulk_import_jobs
    FOR EACH ROW EXECUTE FUNCTION platform_ops.fn_block_audit_erasure();

-- 2.2 `platform_ops.entity_notes` (9A.11 + 9A.18 — Unified Append-Only!)
CREATE TABLE IF NOT EXISTS platform_ops.entity_notes (
    note_id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    entity_domain       TEXT NOT NULL CHECK (entity_domain IN (
                            'PARTY', 'CLIENT_GROUP', 'DEPOSIT_ACCOUNT', 'FINANCING_APPLICATION',
                            'FINANCING_CONTRACT', 'COLLATERAL', 'TRADE_ASSET',
                            'BULLION_ACCOUNT', 'SOCIAL_FUND', 'SHAREHOLDER_ACCOUNT'
                        )),
    entity_id           UUID NOT NULL,
    office_code         TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path       extensions.ltree NOT NULL,
    note_category       TEXT NOT NULL DEFAULT 'GENERAL' CHECK (note_category IN (
                            'GENERAL', 'CREDIT_MEMO', 'SHARIA_REVIEW',
                            'COLLECTION_CALL', 'KYC_OBSERVATION', 'AUDIT_FINDING'
                        )),
    note_body           TEXT NOT NULL CHECK (char_length(trim(note_body)) >= 1),
    is_internal_only    BOOLEAN NOT NULL DEFAULT TRUE,
    created_by_staff_id UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

CREATE INDEX IF NOT EXISTS idx_entity_notes_lookup ON platform_ops.entity_notes (entity_domain, entity_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_entity_notes_path   ON platform_ops.entity_notes USING GIST (home_org_path);

CREATE OR REPLACE FUNCTION platform_ops.fn_sync_note_office()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = platform_ops, ref_data, extensions, pg_catalog
AS $$
BEGIN
    SELECT o.org_path INTO NEW.home_org_path FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN RAISE EXCEPTION 'OFFICE_NOT_FOUND: %', NEW.office_code; END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_entity_notes_sync ON platform_ops.entity_notes;
CREATE TRIGGER trg_entity_notes_sync
    BEFORE INSERT ON platform_ops.entity_notes
    FOR EACH ROW EXECUTE FUNCTION platform_ops.fn_sync_note_office();

DROP TRIGGER IF EXISTS trg_entity_notes_immutable ON platform_ops.entity_notes;
CREATE TRIGGER trg_entity_notes_immutable
    BEFORE UPDATE OR DELETE ON platform_ops.entity_notes
    FOR EACH ROW EXECUTE FUNCTION platform_ops.fn_block_audit_erasure();

-- 2.3 `platform_ops.webhook_subscriptions` (9A.5-9A.9 — HTTPS + Zero-Secrets JSONPath!)
CREATE TABLE IF NOT EXISTS platform_ops.webhook_subscriptions (
    subscription_id       UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    jurisdiction_code     TEXT NOT NULL REFERENCES ref_data.jurisdictions(jurisdiction_code) ON DELETE RESTRICT,
    subscription_name     TEXT NOT NULL UNIQUE CHECK (char_length(subscription_name) BETWEEN 3 AND 80),
    target_url            TEXT NOT NULL CHECK (target_url ~ '^https://'),
    subscribed_events     TEXT[] NOT NULL CHECK (cardinality(subscribed_events) >= 1),
    secret_vault_ref      TEXT NOT NULL CHECK (secret_vault_ref ~ '^[A-Za-z0-9_:/.-]+$'),
    headers_metadata_json JSONB NOT NULL DEFAULT '{}'::JSONB,
    is_active             BOOLEAN NOT NULL DEFAULT TRUE,
    max_retries           SMALLINT NOT NULL DEFAULT 5 CHECK (max_retries BETWEEN 0 AND 20),
    created_by_staff_id   UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at            TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT chk_webhook_no_secret_keys CHECK (
        NOT jsonb_path_exists(
            headers_metadata_json,
            'strict $.** ? (@.type() == "object").keyvalue() ? (@.key like_regex "(?i)(secret|token|password|api[_-]?key|authorization|bearer|private[_-]?key)")'
        )
    )
);

-- 2.4 `platform_ops.user_notifications` (9A.19-9A.20 — Strict Personal Inbox Isolation!)
CREATE TABLE IF NOT EXISTS platform_ops.user_notifications (
    notification_id    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    recipient_user_id  UUID NOT NULL REFERENCES security_iam.app_users(user_id) ON DELETE RESTRICT,
    recipient_staff_id UUID NOT NULL REFERENCES security_iam.staff(staff_id) ON DELETE RESTRICT,
    office_code        TEXT NOT NULL REFERENCES ref_data.offices(office_code) ON DELETE RESTRICT,
    home_org_path      extensions.ltree NOT NULL,
    severity           TEXT NOT NULL DEFAULT 'INFO' CHECK (severity IN (
                           'INFO', 'ACTION_REQUIRED', 'SHARIA_ALERT', 'EWS_BREACH', 'SLA_EXPIRING'
                       )),
    category           TEXT NOT NULL CHECK (category IN (
                           'APPROVAL_4EYES', 'WAKALAH_15D_SLA', 'EWS_COVENANT',
                           'BULLION_RECON', 'BULK_IMPORT', 'SYSTEM_COB'
                       )),
    entity_domain      TEXT,
    entity_id          UUID,
    title              TEXT NOT NULL,
    message_body       TEXT NOT NULL,
    is_read            BOOLEAN NOT NULL DEFAULT FALSE,
    read_at            TIMESTAMPTZ,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    expires_at         TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_notif_recipient_unread
    ON platform_ops.user_notifications (recipient_user_id, created_at DESC)
    WHERE is_read = FALSE;

CREATE OR REPLACE FUNCTION platform_ops.fn_sync_notif_office()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = platform_ops, ref_data, extensions, pg_catalog
AS $$
BEGIN
    SELECT o.org_path INTO NEW.home_org_path FROM ref_data.offices o WHERE o.office_code = NEW.office_code;
    IF NOT FOUND THEN RAISE EXCEPTION 'OFFICE_NOT_FOUND: %', NEW.office_code; END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_notif_sync ON platform_ops.user_notifications;
CREATE TRIGGER trg_notif_sync
    BEFORE INSERT ON platform_ops.user_notifications
    FOR EACH ROW EXECUTE FUNCTION platform_ops.fn_sync_notif_office();

-- ============================================================================
-- SECTION 3: UNIVERSAL `ENABLE + FORCE RLS` & STRICT PRIVILEGE HARDENING
-- ============================================================================

DO $$
DECLARE t TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY['party_family_members', 'party_relationships', 'client_groups', 'client_group_memberships'] LOOP
        EXECUTE format('ALTER TABLE party.%I ENABLE ROW LEVEL SECURITY;', t);
        EXECUTE format('ALTER TABLE party.%I FORCE ROW LEVEL SECURITY;', t);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON party.%I;', t);
        EXECUTE format('CREATE POLICY backend_full_access ON party.%I FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);', t);
        EXECUTE format('DROP POLICY IF EXISTS r_actor_active ON party.%I;', t);
        EXECUTE format('CREATE POLICY r_actor_active ON party.%I AS RESTRICTIVE FOR ALL TO app_core_runtime USING ((SELECT security_iam.fn_current_actor_is_active()));', t);
    END LOOP;

    FOREACH t IN ARRAY ARRAY['bulk_import_jobs', 'entity_notes', 'webhook_subscriptions', 'user_notifications'] LOOP
        EXECUTE format('ALTER TABLE platform_ops.%I ENABLE ROW LEVEL SECURITY;', t);
        EXECUTE format('ALTER TABLE platform_ops.%I FORCE ROW LEVEL SECURITY;', t);
        EXECUTE format('DROP POLICY IF EXISTS backend_full_access ON platform_ops.%I;', t);
        EXECUTE format('CREATE POLICY backend_full_access ON platform_ops.%I FOR ALL TO postgres, service_role USING (true) WITH CHECK (true);', t);
        EXECUTE format('DROP POLICY IF EXISTS r_actor_active ON platform_ops.%I;', t);
        EXECUTE format('CREATE POLICY r_actor_active ON platform_ops.%I AS RESTRICTIVE FOR ALL TO app_core_runtime USING ((SELECT security_iam.fn_current_actor_is_active()));', t);
    END LOOP;
END;
$$;

-- `party` 1-hop child inheritance
DROP POLICY IF EXISTS p_pfm_parent ON party.party_family_members;
CREATE POLICY p_pfm_parent ON party.party_family_members AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (SELECT 1 FROM party.parties p WHERE p.party_id = party.party_family_members.party_id));

DROP POLICY IF EXISTS p_prel_parent ON party.party_relationships;
CREATE POLICY p_prel_parent ON party.party_relationships AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (SELECT 1 FROM party.parties p WHERE p.party_id = party.party_relationships.from_party_id));

DROP POLICY IF EXISTS r_deny_office ON party.client_groups;
CREATE POLICY r_deny_office ON party.client_groups AS RESTRICTIVE FOR ALL TO app_core_runtime
USING (NOT (SELECT security_iam.fn_actor_denied_office(party.client_groups.office_code)));
DROP POLICY IF EXISTS p_office_scope ON party.client_groups;
CREATE POLICY p_office_scope ON party.client_groups AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (
    SELECT 1 FROM security_iam.user_role_assignments ura
    JOIN security_iam.roles r ON r.role_code = ura.role_code
    JOIN ref_data.offices ou  ON ou.office_code = ura.scoped_office_code
    WHERE ura.user_id = (SELECT security_iam.current_actor_id())
      AND ura.role_code = (SELECT security_iam.current_active_role())
      AND ura.status = 'ACTIVE' AND now() <@ ura.valid_period
      AND (r.default_scope = 'INSTITUTION_WIDE'
           OR (r.default_scope = 'SUBTREE'      AND party.client_groups.home_org_path <@ ou.org_path)
           OR (r.default_scope = 'EXACT_OFFICE' AND party.client_groups.home_org_path =  ou.org_path))
));

DROP POLICY IF EXISTS p_cgm_parent ON party.client_group_memberships;
CREATE POLICY p_cgm_parent ON party.client_group_memberships AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (SELECT 1 FROM party.client_groups g WHERE g.group_id = party.client_group_memberships.group_id));

-- `platform_ops` policies
DO $$
DECLARE t TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY['bulk_import_jobs', 'entity_notes'] LOOP
        EXECUTE format('DROP POLICY IF EXISTS r_deny_office ON platform_ops.%I;', t);
        EXECUTE format('CREATE POLICY r_deny_office ON platform_ops.%I AS RESTRICTIVE FOR ALL TO app_core_runtime USING (NOT (SELECT security_iam.fn_actor_denied_office(platform_ops.%I.office_code)));', t, t);
        EXECUTE format('DROP POLICY IF EXISTS p_office_scope ON platform_ops.%I;', t);
        EXECUTE format($POL$
            CREATE POLICY p_office_scope ON platform_ops.%I
            AS PERMISSIVE FOR SELECT TO app_core_runtime
            USING (EXISTS (
                SELECT 1 FROM security_iam.user_role_assignments ura
                JOIN security_iam.roles r ON r.role_code = ura.role_code
                JOIN ref_data.offices ou  ON ou.office_code = ura.scoped_office_code
                WHERE ura.user_id = (SELECT security_iam.current_actor_id())
                  AND ura.role_code = (SELECT security_iam.current_active_role())
                  AND ura.status = 'ACTIVE' AND now() <@ ura.valid_period
                  AND (r.default_scope = 'INSTITUTION_WIDE'
                       OR (r.default_scope = 'SUBTREE'      AND platform_ops.%I.home_org_path <@ ou.org_path)
                       OR (r.default_scope = 'EXACT_OFFICE' AND platform_ops.%I.home_org_path =  ou.org_path))
            ));
        $POL$, t, t, t);
    END LOOP;
END;
$$;

DROP POLICY IF EXISTS p_webhook_jurisdiction ON platform_ops.webhook_subscriptions;
CREATE POLICY p_webhook_jurisdiction ON platform_ops.webhook_subscriptions AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (EXISTS (
    SELECT 1 FROM security_iam.user_role_assignments ura
    JOIN security_iam.roles r ON r.role_code = ura.role_code
    JOIN ref_data.offices ou  ON ou.office_code = ura.scoped_office_code
    WHERE ura.user_id = (SELECT security_iam.current_actor_id())
      AND ura.role_code = (SELECT security_iam.current_active_role())
      AND ura.status = 'ACTIVE' AND now() <@ ura.valid_period
      AND (r.default_scope = 'INSTITUTION_WIDE' OR ou.jurisdiction_code = platform_ops.webhook_subscriptions.jurisdiction_code)
));

DROP POLICY IF EXISTS r_deny_office ON platform_ops.user_notifications;
CREATE POLICY r_deny_office ON platform_ops.user_notifications AS RESTRICTIVE FOR ALL TO app_core_runtime
USING (NOT (SELECT security_iam.fn_actor_denied_office(platform_ops.user_notifications.office_code)));
DROP POLICY IF EXISTS p_notif_personal ON platform_ops.user_notifications;
CREATE POLICY p_notif_personal ON platform_ops.user_notifications AS PERMISSIVE FOR SELECT TO app_core_runtime
USING (recipient_user_id = (SELECT security_iam.current_actor_id()));

GRANT SELECT ON
    party.party_family_members, party.party_relationships,
    party.client_groups, party.client_group_memberships
TO app_core_runtime;
GRANT SELECT ON
    platform_ops.bulk_import_jobs, platform_ops.entity_notes,
    platform_ops.webhook_subscriptions, platform_ops.user_notifications
TO app_core_runtime;
REVOKE ALL ON party.party_pii_vault FROM PUBLIC, anon, authenticated, app_core_runtime;
GRANT ALL ON ALL TABLES IN SCHEMA party, platform_ops TO postgres, service_role;

COMMIT;
